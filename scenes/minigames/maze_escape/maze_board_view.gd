class_name MazeBoardView
extends Control
## ============================================================================
##  MazeBoardView — vue dessinée de "Maze Escape" (aucun asset, tout en code).
## ============================================================================
##
##  Responsabilités :
##   - dessiner le plateau (grille, cases, ports colorés, polyominos) via
##     _draw() : union de cellules arrondies + studs LEGO discrets,
##   - dessiner le BANDEAU DE FLÈCHES de contrainte uniquement sur les pièces
##     bridées (H = flèches gauche/droite, V = haut/bas), la glace avec son
##     compteur de couches, le cadenas des pièces verrouillées et la clé des
##     porteurs de clé,
##   - traduire la souris / le tactile en gestes : tap court ou glissement
##     borné aux directions de la pièce (piece.allowed_dirs() : 4 directions
##     par défaut, un axe unique si la pièce est contrainte),
##   - animer les déplacements, taps et indices demandés par le contrôleur.
##
##  La logique reste dans MazeBoard : cette vue ne fait QUE du rendu et de la
##  saisie. Contrat public :
##      slide_requested(piece_id, dir, cells) — glissement relâché sur une
##          pièce ; `dir` appartient toujours à piece.allowed_dirs() (un drag
##          dans une direction interdite par la contrainte est ignoré) ;
##          `cells` = max(1, round(drag_len / cell_size)), envoyé tel quel (le
##          contrôleur borne à la course possible)
##      tap_requested(cell)                  — tap court (pièce / caisse /
##          sortie / case ; émis aussi en mode cible)
##      animation_finished()                 — fin d'une animation demandée
##      set_board / refresh / cell_to_local / animate_move / animate_tap
##      highlight_piece / set_targeting
##      animate_move(piece_id, from, to, exiting, slide_dir = ZERO) — la
##          direction de poursuite vers la bordure vient de `slide_dir` en
##          priorité (indispensable quand from == to), puis du delta, puis
##          ZERO (aucune poursuite).
##
##  Référence projet : 720x1280 portrait, cibles tactiles >= 64 px, aucun
##  emoji (le "?" des pièces mystères est un glyphe texte, pas un emoji).
## ============================================================================

# ---------------------------------------------------------------------------
#  CONSTANTES
# ---------------------------------------------------------------------------
## Marge autour de la grille (contrat projet : >= 8 px).
const MARGIN := 18.0
## Seuil de déclenchement du glissement (fraction de la taille de cellule).
const DRAG_THRESHOLD := 0.35
## Tolérance du tap court (px), avec une borne basse pour les grandes cellules.
const TAP_SLOP_MIN := 20.0
## Chevauchement des cases d'un même polyomino : les cellules arrondies se
## soudent en UNE forme au lieu de rester des sous-blocs séparés.
const PIECE_SEAM := 1.8
## Soulèvement de la pièce pendant un glissement (fraction de cellule).
const LIFT_CELLS := 0.12
## Débordement extérieur d'un port, en fraction de cellule.
const PORT_OVERFLOW := 0.30
## Partie du port posée sur le bord du plateau, en fraction de cellule.
const PORT_INSET := 0.34
## Rayon des studs LEGO, en fraction de cellule.
const STUD_RADIUS := 0.075

## Palette de 7 couleurs vives, dans l'ordre de l'enum ElementColor du dump :
## Rouge, Bleu, Jaune, Vert, Violet, Orange, Rose.
const PIECE_COLORS: Array[Color] = [
	Color(1.00, 0.30, 0.36),  # rouge       (ElementColor.Red)
	Color(0.30, 0.68, 1.00),  # bleu        (ElementColor.Blue)
	Color(1.00, 0.82, 0.35),  # jaune       (ElementColor.Yellow)
	Color(0.30, 0.87, 0.50),  # vert        (ElementColor.Green)
	Color(0.72, 0.42, 1.00),  # violet      (ElementColor.Purple)
	Color(1.00, 0.58, 0.22),  # orange      (ElementColor.Orange)
	Color(1.00, 0.45, 0.70),  # rose        (ElementColor.Pink)
]

# ---------------------------------------------------------------------------
#  SIGNAUX (contrat du contrôleur)
# ---------------------------------------------------------------------------
## Glissement dominant relâché sur une pièce (pièce, direction, cellules).
signal slide_requested(piece_id: int, dir: Vector2i, cells: int)
## Tap court sur une pièce / caisse / sortie / case.
signal tap_requested(cell: Vector2i)
## Fin d'une animation demandée par le contrôleur.
signal animation_finished()

# ---------------------------------------------------------------------------
#  ÉTAT
# ---------------------------------------------------------------------------
var _board: MazeBoard = null
var _cell_size := 64.0
var _board_origin := Vector2.ZERO
var _layout_size := Vector2(-1, -1)

# --- saisie (souris + tactile émulé, uniquement _gui_input) ---
var _press_active := false
var _press_cell := Vector2i(-1, -1)
var _press_piece_id := -1
var _press_pos := Vector2.ZERO
var _press_allowed: Array[Vector2i] = []   # axes autorisés de la pièce pressée
var _dragging := false
var _drag_dir := Vector2i.ZERO
var _axis_blocked := false     # drag perpendiculaire à l'axe : geste ignoré
var _targeting := false        # mode cible (power-up)

# --- animations (offsets visuels en cellules) ---
var _anim_offsets: Dictionary = {}      # id -> Vector2
var _anim_snapshots: Dictionary = {}    # id -> Dictionary (instantané pièce)
var _anim_alpha: Dictionary = {}        # id -> float (fondu)
var _highlight_scales: Dictionary = {}  # id -> float (pulsation d'indice)
var _tap_cell := Vector2i(-1, -1)
var _tap_flash := 0.0

# ---------------------------------------------------------------------------
#  CYCLE DE VIE
# ---------------------------------------------------------------------------
func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_layout()
		queue_redraw()


# ---------------------------------------------------------------------------
#  CONTRAT PUBLIC
# ---------------------------------------------------------------------------
## Définit le modèle à représenter (peut être null) et redessine.
func set_board(new_board: MazeBoard) -> void:
	_board = new_board
	_clear_animations()
	_update_layout()
	queue_redraw()


## Redessine après un changement du modèle.
func refresh() -> void:
	queue_redraw()


## Centre d'une cellule en coordonnées locales de la vue.
func cell_to_local(cell: Vector2i) -> Vector2:
	_ensure_layout()
	return _board_origin + (Vector2(cell) + Vector2(0.5, 0.5)) * _cell_size


## Anime le déplacement d'une pièce de `from` vers `to`.
## Si `exiting` : poursuit vers la bordure, fondu + particules, puis émet
## `animation_finished`. `slide_dir` donne la direction de la sortie ; il est
## PRIORITAIRE sur le delta (from == to quand la pièce est déjà collée au
## bord). Sans `slide_dir` : repli sur le delta, puis ZERO = pas de poursuite.
## En headless : émission immédiate (différée).
func animate_move(piece_id: int, from: Vector2i, to: Vector2i, exiting: bool,
		slide_dir: Vector2i = Vector2i.ZERO) -> void:
	_snapshot_piece(piece_id, to)
	if _is_headless():
		_finish_move(piece_id)
		call_deferred("_emit_animation_finished")
		queue_redraw()
		return

	var basis: Vector2i = _anim_snapshots[piece_id]["pos"]
	var offset_from := Vector2(from - basis)
	var offset_to := Vector2(to - basis)
	_anim_offsets[piece_id] = offset_from
	_anim_alpha[piece_id] = 1.0

	# Direction de poursuite : slide_dir d'abord, sinon delta, sinon ZERO.
	var pursuit := Vector2(_exit_direction(from, to, slide_dir))

	var tween := create_tween()
	# Glissement principal, easing out-back léger.
	tween.tween_method(
			func(v: Vector2) -> void:
				_anim_offsets[piece_id] = v
				queue_redraw(),
			offset_from, offset_to, 0.22
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if exiting:
		# Poursuite vers la bordure (si la direction est connue), puis fondu.
		if pursuit != Vector2.ZERO:
			tween.tween_method(
					func(v: Vector2) -> void:
						_anim_offsets[piece_id] = v
						queue_redraw(),
					offset_to, offset_to + pursuit * 1.4, 0.14
				).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(func() -> void:
			_spawn_particles(_piece_visual_center(piece_id)))
		tween.tween_method(
				func(v: float) -> void:
					_anim_alpha[piece_id] = v
					queue_redraw(),
				1.0, 0.0, 0.18)
	tween.tween_callback(func() -> void:
		_finish_move(piece_id)
		_emit_animation_finished())


## Petit flash sur la case (wiggle visuel), émet `animation_finished`.
func animate_tap(cell: Vector2i) -> void:
	_tap_cell = cell
	if _is_headless():
		call_deferred("_emit_animation_finished")
		queue_redraw()
		return
	_tap_flash = 1.0
	var tween := create_tween()
	tween.tween_method(
			func(v: float) -> void:
				_tap_flash = v
				queue_redraw(),
			1.0, 0.0, 0.28)
	tween.tween_callback(_emit_animation_finished)


## Pulsation d'échelle sur la pièce (3 allers-retours) : geste d'indice.
func highlight_piece(piece_id: int, duration: float = 1.5) -> void:
	if _is_headless():
		queue_redraw()
		return
	_highlight_scales[piece_id] = 1.0
	var tween := create_tween()
	var half := maxf(0.05, duration / 6.0)
	for i in 3:
		tween.tween_method(_make_scale_setter(piece_id), 1.0, 1.14, half
			).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_method(_make_scale_setter(piece_id), 1.14, 1.0, half
			).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_highlight_scales.erase(piece_id)
		queue_redraw())


## Mode cible (power-up) : viseur visuel sur la case pressée. Le tap reste
## émis via `tap_requested` ; le glissement est supprimé dans ce mode.
func set_targeting(active: bool) -> void:
	_targeting = active
	queue_redraw()


# ---------------------------------------------------------------------------
#  SAISIE (souris ET tactile : uniquement _gui_input)
# ---------------------------------------------------------------------------
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_on_press(mb.position)
		else:
			_on_release(mb.position)
	elif event is InputEventMouseMotion:
		if _press_active:
			_on_drag((event as InputEventMouseMotion).position)


func _on_press(local: Vector2) -> void:
	if _board == null:
		return
	var cell := _local_to_cell(local)
	_press_active = true
	_dragging = false
	_axis_blocked = false
	_drag_dir = Vector2i.ZERO
	_press_pos = local
	_press_cell = cell
	_press_piece_id = -1
	_press_allowed = []
	if _board.in_bounds(cell.x, cell.y):
		_press_piece_id = _board.piece_at(cell.x, cell.y)
		var piece: MazeBoard.Piece = _board.pieces.get(_press_piece_id)
		if piece != null:
			_press_allowed = piece.allowed_dirs()
	queue_redraw()


func _on_drag(local: Vector2) -> void:
	if not _press_active:
		return
	var delta := local - _press_pos
	if _press_piece_id < 0:
		return
	# Retour exact sur le point de départ : on garde la direction déjà connue.
	if delta.length() < 0.001:
		return
	if not _dragging and delta.length() < DRAG_THRESHOLD * _cell_size:
		return
	var dir := _dominant_dir(delta)
	if not _press_allowed.has(dir):
		# Contrainte de mouvement : un drag dans une direction interdite est
		# ignoré, la pièce ne se soulève pas.
		_axis_blocked = true
		_dragging = false
		_drag_dir = Vector2i.ZERO
		queue_redraw()
		return
	_axis_blocked = false
	_dragging = true
	_drag_dir = dir
	queue_redraw()


func _on_release(local: Vector2) -> void:
	if not _press_active:
		return
	var delta := local - _press_pos
	var slop := maxf(TAP_SLOP_MIN, _cell_size * 0.3)
	if _targeting:
		# Mode cible : le tap est toujours émis, jamais de glissement.
		if _press_cell != Vector2i(-1, -1):
			tap_requested.emit(_press_cell)
	elif _press_piece_id >= 0 and _dragging and _drag_dir != Vector2i.ZERO \
			and _press_allowed.has(_drag_dir):
		# Glissement valide sur l'axe : distance libre, arrondie, projetée sur
		# l'axe de la pièce (un drag en diagonale ne gonfle pas la distance).
		var drag_len := absf(delta.dot(Vector2(_drag_dir)))
		var cells := maxi(1, roundi(drag_len / _cell_size))
		slide_requested.emit(_press_piece_id, _drag_dir, cells)
	elif _press_piece_id >= 0 and _axis_blocked:
		pass  # glissement perpendiculaire à l'axe : geste entièrement ignoré
	elif delta.length() < slop and _press_cell != Vector2i(-1, -1):
		tap_requested.emit(_press_cell)
	_reset_press()


## Remet l'état de saisie à zéro après un relâchement.
func _reset_press() -> void:
	_press_active = false
	_dragging = false
	_axis_blocked = false
	_drag_dir = Vector2i.ZERO
	_press_piece_id = -1
	_press_allowed = []
	queue_redraw()


## Direction dominante d'un vecteur de drag (4 directions).
func _dominant_dir(delta: Vector2) -> Vector2i:
	if absf(delta.x) >= absf(delta.y):
		return Vector2i.RIGHT if delta.x >= 0.0 else Vector2i.LEFT
	return Vector2i.DOWN if delta.y >= 0.0 else Vector2i.UP


## Cellule (grille) sous un point local ; (-1,-1) hors grille.
func _local_to_cell(local: Vector2) -> Vector2i:
	_ensure_layout()
	if _cell_size <= 0.0:
		return Vector2i(-1, -1)
	var rel := (local - _board_origin) / _cell_size
	var cell := Vector2i(floori(rel.x), floori(rel.y))
	if _board == null or not _board.in_bounds(cell.x, cell.y):
		return Vector2i(-1, -1)
	return cell


# ---------------------------------------------------------------------------
#  MISE EN PAGE
# ---------------------------------------------------------------------------
func _ensure_layout() -> void:
	if size != _layout_size:
		_update_layout()


func _update_layout() -> void:
	_layout_size = size
	var w := 7
	var h := 7
	if _board != null:
		w = maxi(1, _board.width)
		h = maxi(1, _board.height)
	var avail := Vector2(
			maxf(0.0, size.x - 2.0 * MARGIN),
			maxf(0.0, size.y - 2.0 * MARGIN))
	_cell_size = maxf(2.0, minf(avail.x / float(w), avail.y / float(h)))
	_board_origin = (size - Vector2(w, h) * _cell_size) * 0.5


func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(_board_origin + Vector2(cell) * _cell_size,
			Vector2(_cell_size, _cell_size))


# ---------------------------------------------------------------------------
#  RENDU — plateau
# ---------------------------------------------------------------------------
func _draw() -> void:
	if _board == null:
		return
	_ensure_layout()
	_draw_tiles()
	_draw_elevator_links()
	draw_rect(Rect2(_board_origin,
			Vector2(_board.width, _board.height) * _cell_size),
			Color(1, 1, 1, 0.08), false, 2.0)
	_draw_exits()
	_draw_pieces()
	_draw_input_overlays()


func _draw_tiles() -> void:
	for y in _board.height:
		for x in _board.width:
			var cell := Vector2i(x, y)
			var rect := _cell_rect(cell)
			var tile: int = _board.tiles[y][x]
			match tile:
				MazeBoard.Tile.EMPTY:
					_draw_empty(rect)
				MazeBoard.Tile.WALL:
					_draw_wall(rect)
				MazeBoard.Tile.CRATE:
					_draw_crate(rect)
				MazeBoard.Tile.GENERATOR:
					_draw_generator(rect)
				MazeBoard.Tile.ELEVATOR:
					_draw_elevator_tile(rect)
				MazeBoard.Tile.REPAINT:
					_draw_repaint(rect, cell)


## Case vide : cellule discrète, simple bord léger.
func _draw_empty(rect: Rect2) -> void:
	draw_rect(rect, Color(0.090, 0.071, 0.153, 0.35))
	draw_rect(rect.grow(-1.0), Color(1, 1, 1, 0.05), false, 1.0)


## Mur : bloc sombre à biseau (haut/gauche éclairés, bas/droite sombres).
func _draw_wall(rect: Rect2) -> void:
	var inner := rect.grow(-2.0)
	_rounded(inner, 4.0, Color(0.075, 0.058, 0.125))
	draw_line(inner.position + Vector2(2, 1),
			Vector2(inner.end.x - 2, inner.position.y + 1),
			Color(1, 1, 1, 0.12), 2.0)
	draw_line(inner.position + Vector2(1, 2),
			Vector2(inner.position.x + 1, inner.end.y - 2),
			Color(1, 1, 1, 0.12), 2.0)
	draw_line(Vector2(inner.position.x + 2, inner.end.y - 1),
			Vector2(inner.end.x - 2, inner.end.y - 1),
			Color(0, 0, 0, 0.45), 2.0)
	draw_line(Vector2(inner.end.x - 1, inner.position.y + 2),
			Vector2(inner.end.x - 1, inner.end.y - 2),
			Color(0, 0, 0, 0.45), 2.0)


## Caisse : carré "bois" arrondi avec croix.
func _draw_crate(rect: Rect2) -> void:
	var inner := rect.grow(-4.0)
	_rounded(inner, _cell_size * 0.10, Color(0.62, 0.42, 0.24))
	_rounded_outline(inner, _cell_size * 0.10, Color(0.38, 0.24, 0.12), 2.0)
	var cross := Color(0.38, 0.24, 0.12, 0.85)
	draw_line(inner.position + Vector2(6, 6), inner.end - Vector2(6, 6),
			cross, 2.5)
	draw_line(Vector2(inner.end.x - 6, inner.position.y + 6),
			Vector2(inner.position.x + 6, inner.end.y - 6), cross, 2.5)


## Générateur : cellule sombre + cercle / point central (statique).
func _draw_generator(rect: Rect2) -> void:
	var center := rect.get_center()
	_rounded(rect.grow(-2.0), 4.0, Color(0.06, 0.05, 0.11))
	draw_arc(center, _cell_size * 0.22, 0.0, TAU, 24,
			_alpha_color(ShittyStyle.YELLOW, 0.75), 2.0)
	draw_circle(center, _cell_size * 0.09, ShittyStyle.YELLOW)


## Case d'ascenseur (les flèches vers l'autre case sont dessinées à part).
func _draw_elevator_tile(rect: Rect2) -> void:
	_rounded(rect.grow(-2.0), 4.0, Color(0.11, 0.12, 0.24))
	_rounded_outline(rect.grow(-2.0), 4.0,
			_alpha_color(ShittyStyle.BLUE, 0.55), 2.0)
	draw_circle(rect.get_center(), _cell_size * 0.10,
			_alpha_color(ShittyStyle.BLUE, 0.65))


## Case repeintre : échantillon de la couleur cible.
func _draw_repaint(rect: Rect2, cell: Vector2i) -> void:
	var color := _color_for(int(_board.repaint_targets.get(cell, 0)))
	_rounded(rect.grow(-2.0), 4.0, Color(0.10, 0.09, 0.17))
	_rounded_outline(rect.grow(-2.0), 4.0, color, 2.0)
	draw_circle(rect.get_center(), _cell_size * 0.17, color)
	draw_arc(rect.get_center(), _cell_size * 0.24, 0.0, TAU, 20,
			_alpha_color(color, 0.55), 2.0)


## Flèches reliant les deux cases d'un ascenseur (vers l'autre case).
func _draw_elevator_links() -> void:
	for elevator in _board.elevators:
		var a := cell_to_local(elevator.a)
		var b := cell_to_local(elevator.b)
		if a.distance_to(b) < 1.0:
			continue
		var dir := (b - a).normalized()
		var line_color := _alpha_color(ShittyStyle.BLUE, 0.45)
		draw_line(a + dir * _cell_size * 0.30, b - dir * _cell_size * 0.30,
				line_color, 3.0)
		_draw_arrow(b - dir * _cell_size * 0.18, dir, _cell_size * 0.18, line_color)
		_draw_arrow(a + dir * _cell_size * 0.18, -dir, _cell_size * 0.18, line_color)


# ---------------------------------------------------------------------------
#  RENDU — sorties
# ---------------------------------------------------------------------------
func _draw_exits() -> void:
	for exit: MazeBoard.Exit in _board.exits:
		_draw_exit(exit)


func _draw_exit(exit: MazeBoard.Exit) -> void:
	var color := _color_for(exit.color)
	var along_start := 0.0
	var edge := 0.0
	var along_len := float(exit.width) * _cell_size
	var along_pad := _cell_size * 0.06
	# Onglet à cheval sur le bord : ~30 % de cellule à l'extérieur, le reste
	# posé sur la case de bord. La vue ne rogne pas ses dessins : la marge du
	# mini-jeu (22 px) laisse déborder le port sans le couper.
	var out := _cell_size * PORT_OVERFLOW
	var inset := _cell_size * PORT_INSET
	var out_dir := Vector2i.UP
	var tab := Rect2()
	var lane := Rect2()
	match exit.side:
		0:  # haut
			along_start = _board_origin.x + exit.index * _cell_size
			edge = _board_origin.y
			tab = Rect2(along_start + along_pad, edge - out,
					along_len - 2.0 * along_pad, out + inset)
			lane = Rect2(along_start, edge, along_len, _cell_size * 0.55)
			out_dir = Vector2i.UP
		1:  # droite
			along_start = _board_origin.y + exit.index * _cell_size
			edge = _board_origin.x + _board.width * _cell_size
			tab = Rect2(edge - inset, along_start + along_pad,
					out + inset, along_len - 2.0 * along_pad)
			lane = Rect2(edge - _cell_size * 0.55, along_start,
					_cell_size * 0.55, along_len)
			out_dir = Vector2i.RIGHT
		2:  # bas
			along_start = _board_origin.x + exit.index * _cell_size
			edge = _board_origin.y + _board.height * _cell_size
			tab = Rect2(along_start + along_pad, edge - inset,
					along_len - 2.0 * along_pad, out + inset)
			lane = Rect2(along_start, edge - _cell_size * 0.55,
					along_len, _cell_size * 0.55)
			out_dir = Vector2i.DOWN
		3:  # gauche
			along_start = _board_origin.y + exit.index * _cell_size
			edge = _board_origin.x
			tab = Rect2(edge - out, along_start + along_pad,
					out + inset, along_len - 2.0 * along_pad)
			lane = Rect2(edge, along_start, _cell_size * 0.55, along_len)
			out_dir = Vector2i.LEFT
	if tab.size.x <= 0.0 or tab.size.y <= 0.0:
		return

	# Couloir coloré translucide dans le plateau, puis onglet plein arrondi.
	_rounded(lane, _cell_size * 0.08, _alpha_color(color, 0.14))
	_rounded(Rect2(tab.position + Vector2(out_dir) * 2.5, tab.size),
			_cell_size * 0.12, Color(0, 0, 0, 0.28))
	_rounded(tab, _cell_size * 0.12, color)
	_rounded_outline(tab, _cell_size * 0.12, color.darkened(0.35), 2.5)
	# Reflet discret sur la lèvre intérieure.
	_rounded_outline(tab.grow(-2.0), _cell_size * 0.10,
			Color(1, 1, 1, 0.16), 1.5)

	# `exit.width` petits triangles blancs semi-transparents pointant dehors.
	var across_arrows := edge - out * 0.5
	if exit.side == 1 or exit.side == 2:
		across_arrows = edge + out * 0.5
	var arrow_size := maxf(2.0, minf(_cell_size * 0.18, out * 0.80))
	for i in exit.width:
		var along_center := along_start + (float(i) + 0.5) * _cell_size
		var center := Vector2.ZERO
		if exit.side == 0 or exit.side == 2:
			center = Vector2(along_center, across_arrows)
		else:
			center = Vector2(across_arrows, along_center)
		var tip := center + Vector2(out_dir) * (out * 0.35)
		_draw_arrow(tip, Vector2(out_dir), arrow_size, Color(1, 1, 1, 0.85))

	# Sortie gelée : voile cyan translucide + craquelures + glaçon visible.
	var inner_center := Vector2.ZERO
	if exit.side == 0 or exit.side == 2:
		inner_center = Vector2(along_start + along_len * 0.5,
				edge + inset * 0.80)
		if exit.side == 2:
			inner_center.y = edge - inset * 0.80
	else:
		inner_center = Vector2(edge + inset * 0.80,
				along_start + along_len * 0.5)
		if exit.side == 1:
			inner_center.x = edge - inset * 0.80
	if exit.frozen:
		_rounded(tab, _cell_size * 0.12, Color(0.55, 0.78, 1.0, 0.42))
		_rounded_outline(tab, _cell_size * 0.12, Color(0.72, 0.92, 1.0, 0.75), 2.0)
		_draw_cracks(tab, exit.index * 31 + exit.side * 17 + 7,
				Color(0.88, 0.96, 1.0, 0.70))
		if not exit.locked:
			_draw_ice_shard(inner_center, _cell_size * 0.36)
	# Sortie verrouillée : cadenas doré au centre du port.
	if exit.locked:
		var lock_size := minf(_cell_size * 0.36,
				minf(tab.size.x, tab.size.y) * 0.80)
		_draw_padlock(tab.get_center(), lock_size, ShittyStyle.YELLOW)


## Glaçon bien visible d'un port gelé : bloc de glace + reflets.
func _draw_ice_shard(center: Vector2, size: float) -> void:
	var half := size * 0.5
	var rect := Rect2(center - Vector2(half, half), Vector2(size, size))
	_rounded(rect, size * 0.24, Color(0.72, 0.90, 1.0, 0.92))
	_rounded_outline(rect, size * 0.24, Color(0.33, 0.62, 0.95, 0.95), 2.0)
	draw_line(center + Vector2(-size * 0.26, size * 0.30),
			center + Vector2(size * 0.28, -size * 0.32),
			Color(1, 1, 1, 0.85), 2.0)
	draw_line(center + Vector2(-size * 0.24, size * 0.02),
			center + Vector2(size * 0.06, -size * 0.24),
			Color(1, 1, 1, 0.60), 1.5)


# ---------------------------------------------------------------------------
#  RENDU — pièces
# ---------------------------------------------------------------------------
func _draw_pieces() -> void:
	if _board == null:
		return
	var ids := _board.pieces.keys()
	ids.sort()
	for id: int in ids:
		if _anim_snapshots.has(id):
			continue  # dessinée plus tard via son instantané animé
		_draw_piece_visual(id, _piece_data(id), Vector2.ZERO, 1.0,
				float(_highlight_scales.get(id, 1.0)))
	# Instantanés animés (y compris pièces déjà retirées du modèle).
	var snap_ids := _anim_snapshots.keys()
	snap_ids.sort()
	for id: int in snap_ids:
		_draw_piece_visual(id, _anim_snapshots[id],
				_anim_offsets.get(id, Vector2.ZERO),
				float(_anim_alpha.get(id, 1.0)),
				float(_highlight_scales.get(id, 1.0)))


## Dessine une pièce (instantané) : offset d'animation, fondu, échelle.
func _draw_piece_visual(piece_id: int, data: Dictionary, offset_cells: Vector2,
		alpha: float, scale_factor: float) -> void:
	if data.is_empty():
		return
	var lift := Vector2.ZERO
	if _dragging and piece_id == _press_piece_id:
		lift = Vector2(_drag_dir) * _cell_size * LIFT_CELLS

	var rects := _piece_rects(data, offset_cells)
	# Mise à l'échelle autour du centre (pulsation d'indice).
	if scale_factor != 1.0:
		var bounds := rects[0]
		for r in rects:
			bounds = bounds.merge(r)
		var center := bounds.get_center()
		for i in rects.size():
			var r: Rect2 = rects[i]
			rects[i] = Rect2(center + (r.position - center) * scale_factor,
					r.size * scale_factor)
	if lift != Vector2.ZERO:
		for i in rects.size():
			rects[i] = Rect2(rects[i].position + lift, rects[i].size)

	var fill := _alpha_color(_piece_base_color(data), alpha)
	var edge := fill.darkened(0.45)
	# Ombre portée, puis union des cellules arrondies (une seule pièce).
	for r in rects:
		_rounded(Rect2(r.position + Vector2(0, 3.0), r.size),
				_cell_size * 0.15, Color(0, 0, 0, 0.28 * alpha))
	for r in rects:
		_rounded(r, _cell_size * 0.15, fill)
	# Haut-light léger, seulement sur la rangée supérieure de la forme.
	var bounds := rects[0]
	for r in rects:
		bounds = bounds.merge(r)
	for r in rects:
		if absf(r.position.y - bounds.position.y) > 1.0:
			continue
		var hl := Rect2(r.position + Vector2(0, r.size.y * 0.06),
				Vector2(r.size.x, maxf(2.0, r.size.y * 0.34)))
		_rounded(hl, _cell_size * 0.10, Color(1, 1, 1, 0.14 * alpha))
	# Studs LEGO discrets (un par case).
	_draw_piece_studs(rects, alpha)
	# Bandeau de flèches de contrainte (uniquement sur les pièces bridées).
	_draw_constraint_band(rects, data, alpha)
	# Flèches de sortie : bande fine sur les bords alignés avec un port.
	_draw_piece_exit_arrows(rects, data, alpha)
	# Contour : uniquement les côtés non partagés (polyomino propre).
	_draw_piece_outline(rects, data, edge)
	# Drapeaux visibles (glace, vis, cadenas, clé, bloqueur, mystère).
	_draw_piece_flags(piece_id, data, rects, alpha)


## Rectangles des cellules de la pièce (offset d'animation appliqué).
## Les côtés partagés avec une autre cellule du MÊME polyomino débordent de
## PIECE_SEAM : les cellules arrondies se soudent en une seule forme.
func _piece_rects(data: Dictionary, offset_cells: Vector2) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var pos: Vector2i = data["pos"]
	var world := _piece_world(data)
	for offset in data["cells"]:
		var off: Vector2i = offset
		var cell := pos + off
		var rect := Rect2(
				_board_origin + (Vector2(pos + off) + offset_cells) * _cell_size,
				Vector2(_cell_size, _cell_size))
		if world.has(cell + Vector2i.LEFT):
			rect.position.x -= PIECE_SEAM
			rect.size.x += PIECE_SEAM
		if world.has(cell + Vector2i.RIGHT):
			rect.size.x += PIECE_SEAM
		if world.has(cell + Vector2i.UP):
			rect.position.y -= PIECE_SEAM
			rect.size.y += PIECE_SEAM
		if world.has(cell + Vector2i.DOWN):
			rect.size.y += PIECE_SEAM
		rects.append(rect)
	return rects


## Ensemble des cellules absolues de la pièce (clé : Vector2i).
func _piece_world(data: Dictionary) -> Dictionary:
	var world := {}
	var pos: Vector2i = data["pos"]
	for offset in data["cells"]:
		var off: Vector2i = offset
		world[pos + off] = true
	return world


## Instantané d'une pièce du modèle (ou {} si absente).
func _piece_data(piece_id: int) -> Dictionary:
	var piece: MazeBoard.Piece = _board.pieces.get(piece_id)
	if piece == null:
		return {}
	return {
		"cells": piece.cells.duplicate(),
		"color": piece.color,
		"flags": piece.flags,
		"revealed": piece.revealed,
		"pos": piece.pos,
		"constraint": piece.constraint,
		"ice_count": piece.ice_count,
		"screw_count": piece.screw_count,
	}


## Couleur de base : vive, ou grise pour bloqueur / mystère non révélé.
func _piece_base_color(data: Dictionary) -> Color:
	var flags: int = data["flags"]
	var revealed: bool = data["revealed"]
	if (flags & MazeBoard.PieceFlag.BLOCKER) != 0:
		return Color(0.42, 0.41, 0.48)
	if (flags & MazeBoard.PieceFlag.MYSTERY) != 0 and not revealed:
		return Color(0.42, 0.41, 0.48)
	return _color_for(int(data["color"]))


## Centre visuel courant d'une pièce animée (pour les particules).
func _piece_visual_center(piece_id: int) -> Vector2:
	var data: Dictionary = _anim_snapshots.get(piece_id, {})
	if data.is_empty():
		data = _piece_data(piece_id)
	if data.is_empty():
		return size * 0.5
	var rects := _piece_rects(data, _anim_offsets.get(piece_id, Vector2.ZERO))
	var bounds := rects[0]
	for r in rects:
		bounds = bounds.merge(r)
	return bounds.get_center()


## Studs LEGO discrets : un petit cercle plus clair au centre de chaque case.
func _draw_piece_studs(rects: Array[Rect2], alpha: float) -> void:
	var radius := maxf(1.5, _cell_size * STUD_RADIUS)
	for r in rects:
		var center := r.get_center()
		draw_circle(center, radius, Color(1, 1, 1, 0.20 * alpha))
		draw_circle(center - Vector2(0.0, radius * 0.22), radius * 0.56,
				Color(1, 1, 1, 0.18 * alpha))
		draw_arc(center, radius, 0.0, TAU, 16,
				Color(0, 0, 0, 0.16 * alpha), 1.0, true)


## Directions de sortie suggérées sur la pièce : uniquement les ports de MÊME
## COULEUR qui couvrent toutes ses cases perpendiculaires ET dont la direction
## est autorisée par sa contrainte de mouvement. Aucun repli : une pièce sans
## port aligné n'affiche pas de bande de sortie (pas de fausse promesse).
func _piece_exit_dirs(data: Dictionary) -> Array[Vector2i]:
	var dirs: Array[Vector2i] = []
	if _board == null:
		return dirs
	var flags: int = data["flags"]
	if (flags & MazeBoard.PieceFlag.BLOCKER) != 0:
		return dirs
	if (flags & MazeBoard.PieceFlag.MYSTERY) != 0 and not bool(data["revealed"]):
		return dirs
	var allowed := allowed_dirs_for(int(data.get("constraint", MazeBoard.Constraint.NONE)))
	var color := int(data["color"])
	for exit: MazeBoard.Exit in _board.exits:
		if exit.color != color:
			continue
		var dir := _exit_dir_of(exit)
		if not allowed.has(dir):
			continue
		if not _piece_data_fits_exit(data, exit):
			continue
		if not dirs.has(dir):
			dirs.append(dir)
	return dirs


## Directions autorisées par une contrainte (miroir de Piece.allowed_dirs()).
## Publique pour que les tests vérifient le contrat d'affichage.
func allowed_dirs_for(constraint: int) -> Array[Vector2i]:
	match constraint:
		MazeBoard.Constraint.HORIZONTAL:
			return [Vector2i.LEFT, Vector2i.RIGHT]
		MazeBoard.Constraint.VERTICAL:
			return [Vector2i.UP, Vector2i.DOWN]
	return [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]


## Direction de sortie associée à un port.
func _exit_dir_of(exit: MazeBoard.Exit) -> Vector2i:
	match exit.side:
		0:
			return Vector2i.UP
		1:
			return Vector2i.RIGHT
		2:
			return Vector2i.DOWN
	return Vector2i.LEFT


## Vrai si toutes les cases de la pièce tiennent dans la largeur du port.
func _piece_data_fits_exit(data: Dictionary, exit: MazeBoard.Exit) -> bool:
	var pos: Vector2i = data["pos"]
	var horizontal_edge := exit.side == 0 or exit.side == 2
	for offset: Vector2i in data["cells"]:
		var coord := (pos.x + offset.x) if horizontal_edge else (pos.y + offset.y)
		if coord < exit.index or coord >= exit.index + exit.width:
			return false
	return true


## Bande fine à chaque extrémité de sortie connue, avec de petits triangles
## indiquant la direction (blanc translucide, lisible sur la couleur vive).
func _draw_piece_exit_arrows(rects: Array[Rect2], data: Dictionary,
		alpha: float) -> void:
	if rects.is_empty():
		return
	# Un bloqueur ne glisse jamais ; une pièce mystère non révélée ne doit pas
	# trahir sa couleur par des flèches de port.
	var flags: int = data["flags"]
	if (flags & MazeBoard.PieceFlag.BLOCKER) != 0:
		return
	if (flags & MazeBoard.PieceFlag.MYSTERY) != 0 and not bool(data["revealed"]):
		return
	var bounds := rects[0]
	for r in rects:
		bounds = bounds.merge(r)
	var base := _piece_base_color(data)
	var band_color := _alpha_color(base.lightened(0.30), 0.42 * alpha)
	var arrow_color := Color(1, 1, 1, 0.80 * alpha)
	var inset := maxf(2.0, _cell_size * 0.09)
	for dir in _piece_exit_dirs(data):
		_draw_piece_exit_band(bounds, dir, inset, band_color, arrow_color)


## Une bande de sortie (dir cardinal) + ses triangles pointant vers l'extérieur.
func _draw_piece_exit_band(bounds: Rect2, dir: Vector2i, inset: float,
		band_color: Color, arrow_color: Color) -> void:
	var horizontal := dir.x != 0
	var thickness := 0.0
	if horizontal:
		thickness = minf(_cell_size * 0.24, bounds.size.x * 0.30)
	else:
		thickness = minf(_cell_size * 0.24, bounds.size.y * 0.30)
	thickness = maxf(thickness, 3.0)
	var band := Rect2()
	match dir:
		Vector2i.RIGHT:
			band = Rect2(bounds.end.x - inset - thickness,
					bounds.position.y + inset,
					thickness, bounds.size.y - 2.0 * inset)
		Vector2i.LEFT:
			band = Rect2(bounds.position.x + inset,
					bounds.position.y + inset,
					thickness, bounds.size.y - 2.0 * inset)
		Vector2i.DOWN:
			band = Rect2(bounds.position.x + inset,
					bounds.end.y - inset - thickness,
					bounds.size.x - 2.0 * inset, thickness)
		_:
			band = Rect2(bounds.position.x + inset,
					bounds.position.y + inset,
					bounds.size.x - 2.0 * inset, thickness)
	if band.size.x <= 2.0 or band.size.y <= 2.0:
		return
	_rounded(band, thickness * 0.45, band_color)
	var span := band.size.y if horizontal else band.size.x
	var count := 1 if span < _cell_size * 1.15 else 2
	var arrow_size := minf(thickness * 0.62, span / float(count) * 0.42)
	arrow_size = maxf(arrow_size, 2.0)
	var outward := Vector2(dir)
	for i in count:
		var center := band.get_center()
		var t := (float(i) + 0.5) / float(count)
		if horizontal:
			center.y = band.position.y + band.size.y * t
		else:
			center.x = band.position.x + band.size.x * t
		var tip := center + outward * (thickness * 0.5 - arrow_size * 0.35)
		_draw_arrow(tip, outward, arrow_size, arrow_color)


## Contour de la pièce : côtés libres uniquement.
func _draw_piece_outline(rects: Array[Rect2], data: Dictionary,
		color: Color) -> void:
	var pos: Vector2i = data["pos"]
	var world := _piece_world(data)
	for i in rects.size():
		var off: Vector2i = data["cells"][i]
		var cell := pos + off
		var r: Rect2 = rects[i]
		if not world.has(cell + Vector2i.UP):
			draw_line(r.position + Vector2(3.0, 0),
					Vector2(r.end.x - 3.0, r.position.y), color, 2.5)
		if not world.has(cell + Vector2i.DOWN):
			draw_line(Vector2(r.position.x + 3.0, r.end.y),
					Vector2(r.end.x - 3.0, r.end.y), color, 2.5)
		if not world.has(cell + Vector2i.LEFT):
			draw_line(r.position + Vector2(0, 3.0),
					Vector2(r.position.x, r.end.y - 3.0), color, 2.5)
		if not world.has(cell + Vector2i.RIGHT):
			draw_line(Vector2(r.end.x, r.position.y + 3.0),
					Vector2(r.end.x, r.end.y - 3.0), color, 2.5)


## Drapeaux visibles : glace, vis, cadenas, bloqueur, mystère.
func _draw_piece_flags(piece_id: int, data: Dictionary, rects: Array[Rect2],
		alpha: float) -> void:
	var flags: int = data["flags"]
	var revealed: bool = data["revealed"]
	var bounds := rects[0]
	for r in rects:
		bounds = bounds.merge(r)

	if (flags & MazeBoard.PieceFlag.ICE) != 0:
		# Voile bleuté craquelé par-dessus la pièce + compteur de couches.
		for r in rects:
			_rounded(r, _cell_size * 0.14, Color(0.55, 0.78, 1.0, 0.32 * alpha))
			_draw_cracks(r, piece_id * 97 + 13, Color(0.85, 0.95, 1.0, 0.55 * alpha))
		var ice_layers := maxi(1, int(data.get("ice_count", 1)))
		_draw_counter(bounds.get_center() + Vector2(0, _cell_size * 0.02),
				ice_layers, Color(0.72, 0.93, 1.0, 0.95 * alpha))
	if (flags & MazeBoard.PieceFlag.SCREWED) != 0:
		# Vis (cercle + fente) aux coins de chaque cellule.
		var sr := _cell_size * 0.07
		for r in rects:
			_draw_screw(r.position + Vector2(sr * 1.8, sr * 1.8), sr, alpha)
			_draw_screw(Vector2(r.end.x - sr * 1.8, r.position.y + sr * 1.8), sr, alpha)
			_draw_screw(Vector2(r.position.x + sr * 1.8, r.end.y - sr * 1.8), sr, alpha)
			_draw_screw(r.end - Vector2(sr * 1.8, sr * 1.8), sr, alpha)
		var screw_layers := int(data.get("screw_count", 0))
		if screw_layers > 1:
			_draw_counter(bounds.get_center() + Vector2(0, _cell_size * 0.02),
					screw_layers, Color(0.85, 0.88, 0.95, 0.95 * alpha))
	if (flags & MazeBoard.PieceFlag.LOCKED) != 0:
		# Cadenas dessiné au centre.
		_draw_padlock(bounds.get_center(), _cell_size * 0.55, ShittyStyle.YELLOW,
				alpha)
	if (flags & MazeBoard.PieceFlag.HAS_KEY) != 0:
		# Clé dorée : la pièce doit sortir pour déverrouiller la serrure.
		_draw_key(bounds.get_center() + Vector2(0, _cell_size * 0.05),
				_cell_size * 0.55, ShittyStyle.YELLOW, alpha)
	if (flags & MazeBoard.PieceFlag.BLOCKER) != 0:
		# Bolts aux coins : pièce grise fixe.
		var br := _cell_size * 0.09
		for r in rects:
			_draw_bolt(r.position + Vector2(br * 1.8, br * 1.8), br, alpha)
			_draw_bolt(Vector2(r.end.x - br * 1.8, r.position.y + br * 1.8), br, alpha)
			_draw_bolt(Vector2(r.position.x + br * 1.8, r.end.y - br * 1.8), br, alpha)
			_draw_bolt(r.end - Vector2(br * 1.8, br * 1.8), br, alpha)
	if (flags & MazeBoard.PieceFlag.MYSTERY) != 0 and not revealed:
		# Glyphe texte "?" (pas un emoji).
		_draw_question(bounds, alpha)


## Bandeau de flèches de contrainte : UNIQUEMENT sur les pièces bridées.
## HORIZONTAL = flèches gauche/droite, VERTICAL = flèches haut/bas.
func _draw_constraint_band(rects: Array[Rect2], data: Dictionary,
		alpha: float) -> void:
	if rects.is_empty():
		return
	var constraint := int(data.get("constraint", MazeBoard.Constraint.NONE))
	if constraint == MazeBoard.Constraint.NONE:
		return
	var flags: int = data["flags"]
	if (flags & MazeBoard.PieceFlag.BLOCKER) != 0:
		return
	if (flags & MazeBoard.PieceFlag.MYSTERY) != 0 and not bool(data["revealed"]):
		return
	var bounds := rects[0]
	for r in rects:
		bounds = bounds.merge(r)
	var base := _piece_base_color(data)
	var inset := maxf(2.0, _cell_size * 0.10)
	var thickness := maxf(3.0, _cell_size * 0.16)
	var arrow_color := Color(1, 1, 1, 0.82 * alpha)
	var band_color := _alpha_color(base.darkened(0.38), 0.86 * alpha)
	if constraint == MazeBoard.Constraint.HORIZONTAL:
		var band := Rect2(bounds.position.x + inset,
				bounds.get_center().y - thickness * 0.5,
				bounds.size.x - 2.0 * inset, thickness)
		if band.size.x <= 2.0:
			return
		_rounded(band, thickness * 0.5, band_color)
		var left_tip := Vector2(band.position.x + thickness * 0.55,
				band.get_center().y)
		var right_tip := Vector2(band.end.x - thickness * 0.55,
				band.get_center().y)
		_draw_arrow(left_tip, Vector2.LEFT, thickness * 0.85, arrow_color)
		_draw_arrow(right_tip, Vector2.RIGHT, thickness * 0.85, arrow_color)
	else:
		var band := Rect2(bounds.get_center().x - thickness * 0.5,
				bounds.position.y + inset, thickness,
				bounds.size.y - 2.0 * inset)
		if band.size.y <= 2.0:
			return
		_rounded(band, thickness * 0.5, band_color)
		var top_tip := Vector2(band.get_center().x,
				band.position.y + thickness * 0.55)
		var bottom_tip := Vector2(band.get_center().x,
				band.end.y - thickness * 0.55)
		_draw_arrow(top_tip, Vector2.UP, thickness * 0.85, arrow_color)
		_draw_arrow(bottom_tip, Vector2.DOWN, thickness * 0.85, arrow_color)


## Compteur lisible (glace / vis) au centre d'une pièce : chiffre texte, pas
## d'emoji. Un liseré sombre le rend lisible sur toutes les couleurs.
func _draw_counter(center: Vector2, value: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var font_size := maxi(10, int(_cell_size * 0.42))
	var text := str(value)
	var at := Vector2(center.x - _cell_size * 0.5,
			center.y + float(font_size) * 0.36)
	draw_string(font, at + Vector2(1.5, 1.5), text,
			HORIZONTAL_ALIGNMENT_CENTER, _cell_size, font_size,
			Color(0, 0, 0, color.a * 0.75))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, _cell_size,
			font_size, color)


## Clé dorée : anneau + tige + dents. Marque une pièce porteuse de clé.
func _draw_key(center: Vector2, size: float, color: Color,
		alpha: float) -> void:
	var key_color := _alpha_color(color, alpha)
	var line_width := maxf(1.5, size * 0.09)
	var ring_center := center + Vector2(-size * 0.24, 0)
	draw_arc(ring_center, size * 0.20, 0.0, TAU, 18, key_color, line_width)
	draw_line(ring_center + Vector2(size * 0.20, 0),
			center + Vector2(size * 0.32, 0), key_color, line_width)
	draw_line(center + Vector2(size * 0.24, 0),
			center + Vector2(size * 0.24, size * 0.18), key_color, line_width)
	draw_line(center + Vector2(size * 0.08, 0),
			center + Vector2(size * 0.08, size * 0.13), key_color, line_width)


## Glyphe "?" centré (texte, autorisé par le contrat projet).
func _draw_question(bounds: Rect2, alpha: float) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var font_size := int(_cell_size * 0.5)
	var center := bounds.get_center()
	draw_string(font,
			Vector2(bounds.position.x, center.y + font_size * 0.35),
			"?", HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, font_size,
			Color(1, 1, 1, 0.85 * alpha))


# ---------------------------------------------------------------------------
#  RENDU — retours de saisie
# ---------------------------------------------------------------------------
func _draw_input_overlays() -> void:
	if _board == null:
		return
	if _targeting and _press_active \
			and _board.in_bounds(_press_cell.x, _press_cell.y):
		_draw_targeting_reticle(_cell_rect(_press_cell))
	if _dragging and _press_piece_id >= 0:
		_draw_drag_arrow()
	if _tap_flash > 0.0 and _board.in_bounds(_tap_cell.x, _tap_cell.y):
		var rect := _cell_rect(_tap_cell)
		draw_rect(rect.grow(-3.0), Color(1, 1, 1, 0.28 * _tap_flash))
		draw_rect(rect.grow(-3.0),
				_alpha_color(ShittyStyle.YELLOW, 0.8 * _tap_flash), false, 3.0)


## Viseur du mode cible : croix + cadre sur la case pressée.
func _draw_targeting_reticle(rect: Rect2) -> void:
	var col := _alpha_color(ShittyStyle.YELLOW, 0.9)
	var c := rect.get_center()
	draw_rect(rect.grow(-2.0), col, false, 2.0)
	draw_line(c + Vector2(-rect.size.x * 0.32, 0),
			c + Vector2(rect.size.x * 0.32, 0), col, 3.0)
	draw_line(c + Vector2(0, -rect.size.y * 0.32),
			c + Vector2(0, rect.size.y * 0.32), col, 3.0)


## Flèche fantôme depuis la pièce, dans la direction du glissement.
func _draw_drag_arrow() -> void:
	var data: Dictionary = _anim_snapshots.get(_press_piece_id, {})
	if data.is_empty():
		data = _piece_data(_press_piece_id)
	if data.is_empty():
		return
	var center := _piece_visual_center(_press_piece_id)
	var dir := Vector2(_drag_dir)
	var start := center + dir * _cell_size * 0.55
	var end := start + dir * _cell_size * 0.75
	var col := Color(1, 1, 1, 0.55)
	draw_line(start, end, col, 4.0)
	_draw_arrow(end + dir * _cell_size * 0.22, dir, _cell_size * 0.22, col)


## Triangle-flèche de pointe `tip`, dirigé par `dir`.
func _draw_arrow(tip: Vector2, dir: Vector2, size: float, color: Color) -> void:
	if size <= 0.0:
		return
	var back := tip - dir * size
	var perp := Vector2(-dir.y, dir.x) * size * 0.6
	draw_colored_polygon(PackedVector2Array([tip, back + perp, back - perp]),
			color)


## Craquelures de glace (déterministes grâce à `seed_value`).
func _draw_cracks(rect: Rect2, seed_value: int, color: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 3:
		var start := rect.position + Vector2(
				rng.randf_range(0.2, 0.8), rng.randf_range(0.2, 0.8)) * rect.size
		var end := start + Vector2(
				rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)) * rect.size
		end.x = clampf(end.x, rect.position.x, rect.end.x)
		end.y = clampf(end.y, rect.position.y, rect.end.y)
		draw_line(start, end, color, 2.0)


## Vis : cercle métallique + fente.
func _draw_screw(center: Vector2, radius: float, alpha: float) -> void:
	draw_circle(center, radius, Color(0.72, 0.75, 0.84, alpha))
	draw_arc(center, radius, 0.0, TAU, 12, Color(0.15, 0.13, 0.22, alpha), 1.5)
	draw_line(center + Vector2(-radius * 0.6, 0),
			center + Vector2(radius * 0.6, 0),
			Color(0.15, 0.13, 0.22, alpha), 2.0)


## Boulon de bloqueur : disque sombre avec anneau.
func _draw_bolt(center: Vector2, radius: float, alpha: float) -> void:
	draw_circle(center, radius, Color(0.24, 0.23, 0.30, alpha))
	draw_arc(center, radius * 0.62, 0.0, TAU, 12,
			Color(0.10, 0.09, 0.16, alpha), 1.5)


## Petit cadenas dessiné : corps + anse (arc) + trou de serrure.
func _draw_padlock(center: Vector2, size: float, color: Color,
		alpha: float = 1.0) -> void:
	var body := Rect2(center + Vector2(-size * 0.32, -size * 0.05),
			Vector2(size * 0.64, size * 0.52))
	_rounded(body, size * 0.12, _alpha_color(color, alpha))
	_rounded_outline(body, size * 0.12,
			_alpha_color(color.darkened(0.5), alpha), 2.0)
	draw_arc(center + Vector2(0, -size * 0.06), size * 0.20, PI, TAU, 16,
			_alpha_color(color.darkened(0.2), alpha), 3.0)
	draw_circle(center + Vector2(0, size * 0.14), size * 0.06,
			_alpha_color(color.darkened(0.6), alpha))


# ---------------------------------------------------------------------------
#  RENDU — primitives géométriques
# ---------------------------------------------------------------------------
func _rounded(rect: Rect2, radius: float, color: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	draw_colored_polygon(_rounded_points(rect, radius), color)


func _rounded_outline(rect: Rect2, radius: float, color: Color,
		width: float) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var pts := _rounded_points(rect, radius)
	pts.append(pts[0])
	draw_polyline(pts, color, width, true)


## Points d'un rectangle à coins arrondis (parcours horaire).
func _rounded_points(rect: Rect2, radius: float,
		segments: int = 6) -> PackedVector2Array:
	var r := clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	var centers := [
		Vector2(rect.end.x - r, rect.position.y + r),      # haut-droite
		Vector2(rect.end.x - r, rect.end.y - r),           # bas-droite
		Vector2(rect.position.x + r, rect.end.y - r),      # bas-gauche
		Vector2(rect.position.x + r, rect.position.y + r), # haut-gauche
	]
	var starts := [-PI / 2.0, 0.0, PI / 2.0, PI]
	for i in 4:
		var c: Vector2 = centers[i]
		for s in segments + 1:
			var ang: float = starts[i] + (PI / 2.0) * float(s) / float(segments)
			pts.append(c + Vector2(cos(ang), sin(ang)) * r)
	return pts


# ---------------------------------------------------------------------------
#  ANIMATIONS
# ---------------------------------------------------------------------------
## Direction cardinale d'un delta de cellules ; ZERO si le delta est nul.
func _cardinal_dir(delta: Vector2i) -> Vector2i:
	if delta == Vector2i.ZERO:
		return Vector2i.ZERO
	if absi(delta.x) >= absi(delta.y):
		return Vector2i.RIGHT if delta.x > 0 else Vector2i.LEFT
	return Vector2i.DOWN if delta.y > 0 else Vector2i.UP


## Direction de poursuite vers la bordure lors d'une sortie.
##  - `slide_dir` en priorité : indispensable quand from == to (bloc déjà
##    collé au bord qui sort en un pas),
##  - repli sur le delta,
##  - ZERO si rien n'est connu : on ne poursuit pas (jamais de sortie
##    arbitraire vers la droite).
func _exit_direction(from: Vector2i, to: Vector2i, slide_dir: Vector2i) -> Vector2i:
	if slide_dir != Vector2i.ZERO:
		return slide_dir
	return _cardinal_dir(to - from)


## Capture un instantané de la pièce (dessinable même si le modèle la retire).
func _snapshot_piece(piece_id: int, fallback: Vector2i) -> void:
	if _board != null and _board.pieces.has(piece_id):
		var piece: MazeBoard.Piece = _board.pieces[piece_id]
		_anim_snapshots[piece_id] = {
			"cells": piece.cells.duplicate(),
			"color": piece.color,
			"flags": piece.flags,
			"revealed": piece.revealed,
			"pos": piece.pos,
			"constraint": piece.constraint,
			"ice_count": piece.ice_count,
			"screw_count": piece.screw_count,
		}
	elif not _anim_snapshots.has(piece_id):
		_anim_snapshots[piece_id] = {
			"cells": [Vector2i.ZERO],
			"color": piece_id % PIECE_COLORS.size(),
			"flags": 0,
			"revealed": true,
			"pos": fallback,
			"constraint": MazeBoard.Constraint.NONE,
			"ice_count": 0,
			"screw_count": 0,
		}


## Fin d'animation : remet les offsets à zéro et nettoie l'instantané.
func _finish_move(piece_id: int) -> void:
	_anim_offsets.erase(piece_id)
	_anim_alpha.erase(piece_id)
	_anim_snapshots.erase(piece_id)
	queue_redraw()


func _clear_animations() -> void:
	_anim_offsets.clear()
	_anim_snapshots.clear()
	_anim_alpha.clear()
	_highlight_scales.clear()
	_tap_flash = 0.0


func _emit_animation_finished() -> void:
	animation_finished.emit()


func _make_scale_setter(piece_id: int) -> Callable:
	return func(v: float) -> void:
		_highlight_scales[piece_id] = v
		queue_redraw()


## Poignée de particules auto-supprimée (jamais en headless).
func _spawn_particles(center: Vector2) -> void:
	if _is_headless():
		return
	var particles := CPUParticles2D.new()
	particles.position = center
	particles.amount = 12
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.lifetime = 0.55
	particles.direction = Vector2(0, -1)
	particles.spread = 180.0
	particles.initial_velocity_min = 80.0
	particles.initial_velocity_max = 180.0
	particles.gravity = Vector2(0, 260)
	particles.scale_amount_min = 2.0
	particles.scale_amount_max = 5.0
	particles.color = Color(1, 1, 1, 0.9)
	add_child(particles)
	particles.emitting = true
	particles.finished.connect(particles.queue_free)


# ---------------------------------------------------------------------------
#  DIVERS
# ---------------------------------------------------------------------------
## Vrai si le rendu est headless (aucun tween : émissions immédiates).
func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Couleur de la palette de pièces (index cyclique).
func _color_for(index: int) -> Color:
	var count := PIECE_COLORS.size()
	var i := index % count
	if i < 0:
		i += count
	return PIECE_COLORS[i]


## Copie une couleur en lui appliquant un facteur d'alpha.
func _alpha_color(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, color.a * alpha)
