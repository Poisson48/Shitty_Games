class_name MazeEscape
extends MinigameBase
## ============================================================================
##  MAZE ESCAPE — glisse les blocs colorés vers la sortie de leur couleur.
## ============================================================================
##  Le puzzle « slide blocks » de la pub, réécrit intégralement pour Shitty
##  Games : modèle pur (maze_board.gd), niveaux (maze_levels.gd), solveur
##  d'indices (maze_solver.gd) et rendu tactile (maze_board_view.gd).
##
##  CAMPAGNE COMPLÈTE :
##   - 300 niveaux (8 tutoriels puis génération procédurale garantie soluble),
##   - progression sauvegardée (niveau courant + étoiles par niveau),
##   - mécaniques : contrainte de mouvement par pièce (H/V), vis, glace
##     (comptée), serrures/clés, caisses, bloqueurs, pièces mystère,
##     générateurs, ascenseurs, cases repeintures,
##   - boosters réels (enum PowerUpType du dump : Hammer=0, Magnet=1, Bomb=2) :
##       MARTEAU : brise glace/vis, sinon détruit UNE CASE de la pièce visée,
##       BOMBE   : détruit toutes les pièces de la même couleur que la cible,
##       AIMANT  : sémantique non confirmée -> bouton désactivé avec TODO,
##     + INDICE (solveur) et ANNULER (historique de 30 coups),
##   - aucun timer : « No Timer. No Pressure. », comme dans la pub, sauf que
##     c'est vrai.
##
##  CYCLE : le mini-jeu enchaîne les niveaux ; QUITTER (ou la fin des 300
##  niveaux) appelle finish(true, score de session) et le GameManager affiche
##  le résultat comme pour les autres mini-jeux.
## ============================================================================

const SAVE_PATH := "user://maze_escape_save.cfg"
const UNDO_DEPTH := 30
const MAP_COLUMNS := 6

## Trois icônes de booster, comme dans le jeu d'origine. L'AIMANT est réel
## (PowerUpType.Magnet = 1) mais sa sémantique n'est pas confirmée par le
## dump : on garde l'icône visible et DÉSACTIVÉE, sans inventer d'effet.
const POWERUPS := [
	{"id": &"hammer", "label": "MARTEAU", "color": ShittyStyle.YELLOW,
		"desc": "Détruit une case visée (glace, vis, caisse)", "target": true,
		"enabled": true},
	{"id": &"bomb", "label": "BOMBE", "color": ShittyStyle.RED,
		"desc": "Détruit les pièces de la couleur visée", "target": true,
		"enabled": true},
	{"id": &"magnet", "label": "AIMANT", "color": ShittyStyle.BLUE,
		"desc": "Indisponible (sémantique non confirmée)", "target": false,
		"enabled": false},
]

# ---------------------------------------------------------------------------
#  ÉTAT
# ---------------------------------------------------------------------------
var board: MazeBoard
var board_view: MazeBoardView
var solver := MazeSolver.new()

var level_index: int = 0
var level_moves: int = 0
var max_unlocked: int = 0
var stars_by_level: Dictionary = {}   # int -> int (1..3)
var powerup_left: Dictionary = {}     # StringName -> int
var targeting: StringName = &""       # power-up armé en attente de cible
var undo_stack: Array[MazeBoard] = []
var busy: bool = false
var save_enabled: bool = true

# ---------------------------------------------------------------------------
#  UI
# ---------------------------------------------------------------------------
var _level_label: Label
var _score_label: Label
var _moves_label: Label
var _status_label: Label
var _powerup_buttons: Dictionary = {}
var _undo_button: Button
var _hint_button: Button
var _map_overlay: Control
var _map_grid: GridContainer
var _win_overlay: Control
var _win_label: Label
var _win_stars: Label


# ===========================================================================
#  CYCLE DE VIE
# ===========================================================================
func _on_ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	score_cap = 999999
	star_thresholds = PackedInt32Array([1500, 4500, 9000])
	_load_progress()
	_build_ui()
	board_view.slide_requested.connect(_on_slide_requested)
	board_view.tap_requested.connect(_on_tap_requested)


func _start_game() -> void:
	level_index = clampi(level_index, 0, MazeLevels.level_count() - 1)
	_load_level(level_index)


func _end_game(_success: bool) -> void:
	busy = true
	if board_view != null:
		board_view.set_targeting(false)


# ===========================================================================
#  CHARGEMENT D'UN NIVEAU
# ===========================================================================
func _load_level(index: int) -> void:
	level_index = index
	level_moves = 0
	undo_stack.clear()
	targeting = &""
	busy = false
	board_view.set_targeting(false)

	board = MazeLevels.build_level(index)
	board_view.set_board(board)
	board_view.refresh()

	powerup_left.clear()
	for powerup in POWERUPS:
		var pid: StringName = powerup["id"]
		powerup_left[pid] = 1 if bool(powerup.get("enabled", true)) else 0
	powerup_left[&"hammer"] = 2
	# Coup de pouce après 2 échecs consécutifs (GameManager.assist_level).
	if assist_level > 0:
		powerup_left[&"hammer"] = 3
		powerup_left[&"bomb"] = 2

	max_unlocked = maxi(max_unlocked, index)
	_update_hud()
	_update_powerup_buttons()

	var tutorial := MazeLevels.tutorial_text(index)
	if not tutorial.is_empty():
		_status_label.text = tutorial
	else:
		_status_label.text = "Glisse les polyominos vers un port de leur couleur. Les flèches sur une pièce indiquent sa seule direction."
	sfx(&"spawn", 0.08)
	announce("NIVEAU %d" % (index + 1), ShittyStyle.GREEN, 40, 0.9)


func _update_hud() -> void:
	_level_label.text = "NIVEAU %d — %s" % [
		level_index + 1, MazeLevels.level_name(level_index)]
	_score_label.text = "SCORE %s" % ShittyStyle.format_score(score)
	var pieces_left := board.remaining_pieces() if board != null else 0
	_moves_label.text = "COUPS %d · PAR %d · PIÈCES %d" % [
		level_moves, MazeLevels.par_moves(level_index), pieces_left]


# ===========================================================================
#  ENTRÉES : GLISSEMENT
# ===========================================================================
func _on_slide_requested(piece_id: int, dir: Vector2i, cells: int) -> void:
	if busy or phase != Phase.RUNNING or targeting != &"":
		return
	if is_duplicate_click(&"slide", 120):
		return
	var piece: MazeBoard.Piece = board.pieces.get(piece_id)
	if piece == null:
		return

	var probe := board.slide_probe(piece, dir)
	var max_distance: int = probe[0]
	var exit: MazeBoard.Exit = probe[1]
	if max_distance <= 0:
		sfx(&"error", 0.12)
		return

	var distance := clampi(cells, 1, max_distance)
	_push_undo()
	var from := piece.pos

	if exit != null and distance >= max_distance:
		# Sortie complète : on glisse jusqu'à la bordure puis la pièce sort.
		busy = true
		board.move_piece(piece, dir, max_distance - 1)
		board_view.refresh()
		sfx(&"whoosh", 0.12)
		await _animate(piece_id, from, piece.pos, true, dir)
		var port_cell := _exit_port_cell(exit)
		var piece_color := _color_of(piece)
		board.exit_piece(piece)
		board_view.refresh()
		level_moves += 1
		add_score(_points_for_piece(), _view_to_local(port_cell))
		burst(_view_to_local(port_cell), piece_color, 12, 240.0)
		haptic(30)
	else:
		busy = true
		board.move_piece(piece, dir, distance)
		level_moves += 1
		sfx(&"click", 0.1)
		await _animate(piece_id, from, piece.pos, false, dir)

	board.spawn_from_generators()
	board_view.refresh()
	_update_hud()
	await _after_move()


# ===========================================================================
#  ENTRÉES : TAP (vis, glace, mystère, cible de power-up)
# ===========================================================================
func _on_tap_requested(cell: Vector2i) -> void:
	if busy or phase != Phase.RUNNING:
		return
	if is_duplicate_click(&"tap", 120):
		return

	# Power-up en attente de cible.
	if targeting != &"":
		_apply_targeted_powerup(targeting, cell)
		return

	# Tap sur une pièce (glace / vis / mystère).
	var piece_id := board.piece_at(cell.x, cell.y)
	if piece_id >= 0:
		var piece: MazeBoard.Piece = board.pieces[piece_id]
		_push_undo()
		if board.tap_piece(piece):
			sfx(&"pop", 0.15)
			haptic(25)
			board_view.animate_tap(cell)
			if piece.has(MazeBoard.PieceFlag.ICE):
				_status_label.text = "Glace : encore %d couche(s)." % piece.ice_count
			elif piece.has(MazeBoard.PieceFlag.SCREWED):
				_status_label.text = "Vis retirée, la pièce peut glisser."
			else:
				_status_label.text = "Bien ! Une pièce de plus libérée."
			_update_hud()
			await _after_move()
			return
		# Le tap n'a rien changé : l'historique ne doit pas être pollué.
		undo_stack.pop_back()
		if piece.is_constrained():
			_status_label.text = _constraint_text(piece.constraint)
			return

	# Tap sur une caisse : elle se brise (les boosters font pareil, en plus).
	if board.in_bounds(cell.x, cell.y) \
			and board.tiles[cell.y][cell.x] == MazeBoard.Tile.CRATE:
		_push_undo()
		board.tap_crate(cell.x, cell.y)
		sfx(&"hit", 0.15)
		haptic(20)
		board_view.animate_tap(cell)
		_status_label.text = "Caisse brisée, la voie est libre."
		_update_hud()
		await _after_move()
		return

	# Tap sur une sortie gelée.
	for exit in board.exits:
		if _exit_covers(exit, cell):
			if board.tap_exit(exit):
				_push_undo()
				sfx(&"star", 0.1)
				board_view.animate_tap(cell)
				_status_label.text = "Sortie dégelée !"
				await _after_move()
			return


## Texte d'aide associé à une contrainte de mouvement.
func _constraint_text(constraint: int) -> String:
	match constraint:
		MazeBoard.Constraint.HORIZONTAL:
			return "Pièce bridée : elle ne glisse que HORIZONTALEMENT (flèches gauche/droite)."
		MazeBoard.Constraint.VERTICAL:
			return "Pièce bridée : elle ne glisse que VERTICALEMENT (flèches haut/bas)."
	return "Cette pièce glisse dans les 4 directions."


func _exit_covers(exit: MazeBoard.Exit, cell: Vector2i) -> bool:
	match exit.side:
		0:
			return cell.y == 0 and cell.x >= exit.index and cell.x < exit.index + exit.width
		1:
			return cell.x == board.width - 1 and cell.y >= exit.index and cell.y < exit.index + exit.width
		2:
			return cell.y == board.height - 1 and cell.x >= exit.index and cell.x < exit.index + exit.width
		3:
			return cell.x == 0 and cell.y >= exit.index and cell.y < exit.index + exit.width
	return false


# ===========================================================================
#  POWER-UPS
# ===========================================================================
func _on_powerup_pressed(powerup_id: StringName) -> void:
	if busy or phase != Phase.RUNNING:
		return
	if is_duplicate_click(powerup_id):
		return
	var definition := _find_powerup(powerup_id)
	# AIMANT : icône réelle du jeu d'origine, mais sémantique non confirmée par
	# le dump. TODO : ne pas inventer d'effet tant que le comportement exact
	# (liste `piecesToApplyPowerUp` de StartMagnet) n'est pas établi.
	if not bool(definition.get("enabled", true)):
		sfx(&"error", 0.1)
		_status_label.text = "AIMANT : mécanique non confirmée, désactivé (TODO)."
		return
	if int(powerup_left.get(powerup_id, 0)) <= 0:
		sfx(&"error", 0.1)
		_status_label.text = "Plus de charge pour ce booster."
		return

	match powerup_id:
		&"hammer", &"bomb":
			if targeting == powerup_id:
				targeting = &""
				board_view.set_targeting(false)
				_status_label.text = "Booster annulé."
			else:
				targeting = powerup_id
				board_view.set_targeting(true)
				_status_label.text = "TOUCHE LA CIBLE !"
				sfx(&"click", 0.05)
	_update_powerup_buttons()


func _apply_targeted_powerup(powerup_id: StringName, cell: Vector2i) -> void:
	if not board.in_bounds(cell.x, cell.y):
		targeting = &""
		board_view.set_targeting(false)
		return
	_push_undo()
	targeting = &""
	board_view.set_targeting(false)
	var hit := false
	match powerup_id:
		&"hammer":
			hit = board.power_hammer(cell.x, cell.y)
			if hit:
				sfx(&"hit", 0.2)
				_status_label.text = "Marteau : case détruite."
			else:
				sfx(&"error", 0.1)
		&"bomb":
			var destroyed := board.power_bomb(cell.x, cell.y)
			hit = destroyed > 0
			if hit:
				sfx(&"boom", 0.25)
				shake(18.0, 0.32)
				flash_screen(ShittyStyle.YELLOW, 0.3, 0.28)
				_status_label.text = "Bombe : %d pièce(s) de la même couleur détruite(s)." % destroyed
			else:
				sfx(&"error", 0.1)
				_status_label.text = "Bombe : vise une pièce (elle détruit sa couleur)."
	if not hit:
		# Cible inutile : le booster n'est pas consommé.
		powerup_left[powerup_id] = int(powerup_left.get(powerup_id, 0)) + 1
		board = undo_stack.pop_back()
		board_view.set_board(board)
	else:
		_consume_powerup(powerup_id)
		board_view.animate_tap(cell)
	board_view.refresh()
	_update_powerup_buttons()
	_update_hud()
	if hit:
		await _after_move()


func _consume_powerup(powerup_id: StringName) -> void:
	powerup_left[powerup_id] = maxi(0, int(powerup_left.get(powerup_id, 0)) - 1)


func _update_powerup_buttons() -> void:
	for powerup_id in _powerup_buttons:
		var button: Button = _powerup_buttons[powerup_id]
		var left := int(powerup_left.get(powerup_id, 0))
		var definition: Dictionary = _find_powerup(powerup_id)
		var available := bool(definition.get("enabled", true))
		button.text = "%s ×%d" % [definition.get("label", "?"), left]
		button.tooltip_text = String(definition.get("desc", ""))
		button.disabled = left <= 0 or phase != Phase.RUNNING or not available


func _find_powerup(powerup_id: StringName) -> Dictionary:
	for powerup in POWERUPS:
		if powerup["id"] == powerup_id:
			return powerup
	return {}


# ===========================================================================
#  INDICE / ANNULER
# ===========================================================================
func _on_hint_pressed() -> void:
	if busy or phase != Phase.RUNNING:
		return
	if is_duplicate_click(&"hint"):
		return
	var hint := solver.find_hint(board)
	if hint.is_empty():
		_status_label.text = "Aucun coup évident… essaie un power-up !"
		sfx(&"error", 0.1)
		return
	var piece_id := int(hint.get("id", -1))
	if board.pieces.has(piece_id):
		board_view.highlight_piece(piece_id)
		var piece: MazeBoard.Piece = board.pieces[piece_id]
		_status_label.text = "Indice : essaie de glisser cette pièce (%s)." % _dir_label(hint.get("dir", Vector2i.ZERO))
		float_text("INDICE", _view_to_local(piece.pos), ShittyStyle.YELLOW, 30)
	sfx(&"star", 0.08)


func _on_undo_pressed() -> void:
	if busy or phase != Phase.RUNNING:
		return
	if is_duplicate_click(&"undo"):
		return
	if undo_stack.is_empty():
		sfx(&"error", 0.1)
		_status_label.text = "Rien à annuler."
		return
	board = undo_stack.pop_back()
	board_view.set_board(board)
	board_view.refresh()
	level_moves = maxi(0, level_moves - 1)
	sfx(&"whoosh", 0.15)
	_status_label.text = "Coup annulé."
	_update_hud()


func _push_undo() -> void:
	undo_stack.append(board.clone())
	if undo_stack.size() > UNDO_DEPTH:
		undo_stack.pop_front()


# ===========================================================================
#  FIN DE NIVEAU
# ===========================================================================
func _after_move() -> void:
	_update_hud()
	if board.is_won():
		await _on_level_won()
	elif board.is_deadlocked():
		_status_label.text = "BLOCAGE TOTAL — utilise un power-up, INDICE ou ANNULER."
		announce("BLOCAGE !", ShittyStyle.RED, 36, 1.0)
		sfx(&"lose", 0.1)
		shake(12.0, 0.3)
	# Referme la saisie (sauf pendant la célébration de fin de niveau).
	busy = _win_overlay.visible


func _on_level_won() -> void:
	busy = true
	var stars := _compute_stars()
	var par := MazeLevels.par_moves(level_index)
	var points := 100 + stars * 100 + (MazeLevels.difficulty_band(level_index) + 1) * 50
	points += maxi(0, par - level_moves) * 30

	stars_by_level[level_index] = maxi(int(stars_by_level.get(level_index, 0)), stars)
	max_unlocked = maxi(max_unlocked, level_index + 1)
	_save_progress()

	add_score(points)
	sfx(&"win", 0.0)
	haptic(60)
	announce("NIVEAU RÉUSSI %s" % ShittyStyle.stars_text(stars), ShittyStyle.GREEN, 42, 1.2)
	await get_tree().create_timer(0.9, true).timeout
	if not is_inside_tree() or phase != Phase.RUNNING:
		return
	_show_win_overlay(stars, points)


## Cellule de bord occupée par un port (pour le juice de sortie).
func _exit_port_cell(exit: MazeBoard.Exit) -> Vector2i:
	match exit.side:
		0:
			return Vector2i(exit.index, 0)
		1:
			return Vector2i(board.width - 1, exit.index)
		2:
			return Vector2i(exit.index, board.height - 1)
		_:
			return Vector2i(0, exit.index)


func _compute_stars() -> int:
	var par := MazeLevels.par_moves(level_index)
	if level_moves <= par:
		return 3
	if level_moves <= par + 4:
		return 2
	return 1


func _points_for_piece() -> int:
	return 40 + 10 * MazeLevels.difficulty_band(level_index)


## Palette de 7 couleurs, dans l'ordre de l'enum ElementColor du dump :
## Rouge, Bleu, Jaune, Vert, Violet, Orange, Rose.
func _color_of(piece: MazeBoard.Piece) -> Color:
	var palette := [
		ShittyStyle.RED, ShittyStyle.BLUE, ShittyStyle.YELLOW,
		ShittyStyle.GREEN, Color(0.72, 0.42, 1.00), Color(1.00, 0.58, 0.22),
		ShittyStyle.PINK]
	return palette[absi(piece.color) % palette.size()]


func _dir_label(dir: Vector2i) -> String:
	match dir:
		Vector2i.UP:
			return "vers le haut"
		Vector2i.DOWN:
			return "vers le bas"
		Vector2i.LEFT:
			return "vers la gauche"
		Vector2i.RIGHT:
			return "vers la droite"
	return "dans cette direction"


func _animate(piece_id: int, from: Vector2i, to: Vector2i, exiting: bool,
		slide_dir: Vector2i = Vector2i.ZERO) -> void:
	board_view.animate_move(piece_id, from, to, exiting, slide_dir)
	await board_view.animation_finished


## Convertit une cellule du plateau en coordonnées locales du mini-jeu
## (les helpers de juice de MinigameBase attendent ces coordonnées).
func _view_to_local(cell: Vector2i) -> Vector2:
	if board_view == null:
		return Vector2.ZERO
	return board_view.global_position - global_position + board_view.cell_to_local(cell)


# ===========================================================================
#  CONSTRUCTION DE L'UI
# ===========================================================================
func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = ShittyStyle.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 22)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	# --- Bandeau titre ---
	_level_label = ShittyStyle.make_label("MAZE ESCAPE", 26, ShittyStyle.GREEN, HORIZONTAL_ALIGNMENT_LEFT, true)
	_level_label.clip_text = true
	root.add_child(_level_label)

	var hud_row := HBoxContainer.new()
	hud_row.add_theme_constant_override("separation", 18)
	root.add_child(hud_row)
	_score_label = ShittyStyle.make_label("SCORE 0", 22, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_LEFT)
	_score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_score_label.clip_text = true
	hud_row.add_child(_score_label)
	_moves_label = ShittyStyle.make_label("COUPS 0", 18, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_moves_label.clip_text = true
	hud_row.add_child(_moves_label)

	# --- Barre d'outils (boutons compacts : 4 doivent tenir sur 720 px) ---
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	root.add_child(tools)

	var map_button := _compact_button("NIVEAUX", ShittyStyle.PANEL_LIGHT, ShittyStyle.INK)
	map_button.pressed.connect(_show_map)
	tools.add_child(map_button)

	_hint_button = _compact_button("INDICE", ShittyStyle.BLUE, ShittyStyle.DARK_INK)
	_hint_button.pressed.connect(_on_hint_pressed)
	tools.add_child(_hint_button)

	_undo_button = _compact_button("ANNULER", ShittyStyle.PANEL_LIGHT, ShittyStyle.INK)
	_undo_button.pressed.connect(_on_undo_pressed)
	tools.add_child(_undo_button)

	var quit_button := _compact_button("QUITTER", ShittyStyle.PINK, ShittyStyle.DARK_INK)
	quit_button.pressed.connect(_on_quit_pressed)
	tools.add_child(quit_button)

	# --- Plateau ---
	var board_host := Control.new()
	board_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_host.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(board_host)

	board_view = MazeBoardView.new()
	board_view.name = "BoardView"
	board_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board_host.add_child(board_view)

	# --- Statut ---
	_status_label = ShittyStyle.make_label("", 18, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_status_label.custom_minimum_size = Vector2(0, 52)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status_label)

	# --- Power-ups (4 boutons compacts sur une ligne) ---
	var powerups_row := HBoxContainer.new()
	powerups_row.add_theme_constant_override("separation", 8)
	root.add_child(powerups_row)
	for powerup in POWERUPS:
		var button := _compact_button(
			String(powerup["label"]), powerup["color"], ShittyStyle.DARK_INK, 13, 62)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var powerup_id: StringName = powerup["id"]
		button.pressed.connect(func() -> void: _on_powerup_pressed(powerup_id))
		_powerup_buttons[powerup_id] = button
		powerups_row.add_child(button)

	_build_win_overlay()
	_build_map_overlay()


func _on_quit_pressed() -> void:
	if is_duplicate_click(&"quit"):
		return
	finish(true, score, 0.25)


## Bouton compact (marges réduites) : 4 boutons doivent tenir sur 720 px.
func _compact_button(text: String, bg: Color, fg: Color,
		font_size: int = 14, height: int = 50) -> Button:
	var button := ShittyStyle.make_button(text, bg, fg, font_size, height)
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := ShittyStyle.button_style(bg, 14)
		match state:
			"hover":
				style.bg_color = bg.lightened(0.14)
			"pressed":
				style.bg_color = bg.darkened(0.12)
			"focus":
				style.bg_color = bg.lightened(0.06)
		style.content_margin_left = 8.0
		style.content_margin_right = 8.0
		style.content_margin_top = 6.0
		style.content_margin_bottom = 6.0
		button.add_theme_stylebox_override(state, style)
	return button


# ---------------------------------------------------------------------------
#  Overlay « niveau réussi »
# ---------------------------------------------------------------------------
func _build_win_overlay() -> void:
	_win_overlay = PanelContainer.new()
	_win_overlay.name = "WinOverlay"
	_win_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_win_overlay.add_theme_stylebox_override("panel", ShittyStyle.panel_style(ShittyStyle.PANEL, 30))
	_win_overlay.visible = false
	_win_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_win_overlay)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	_win_overlay.add_child(box)

	box.add_child(ShittyStyle.make_label("NIVEAU RÉUSSI !", 40, ShittyStyle.GREEN, HORIZONTAL_ALIGNMENT_CENTER, true))
	_win_stars = ShittyStyle.make_label("", 46, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_win_stars)
	_win_label = ShittyStyle.make_label("", 22, ShittyStyle.MUTED)
	box.add_child(_win_label)

	var next_button := ShittyStyle.make_button("NIVEAU SUIVANT", ShittyStyle.GREEN, ShittyStyle.DARK_INK, 24, 76)
	next_button.pressed.connect(_on_next_level)
	box.add_child(next_button)

	var replay_button := ShittyStyle.make_button("REJOUER CE NIVEAU", ShittyStyle.PANEL_LIGHT, ShittyStyle.INK, 18, 62)
	replay_button.pressed.connect(_on_replay_level)
	box.add_child(replay_button)

	var quit_button := ShittyStyle.make_button("QUITTER", ShittyStyle.PINK, ShittyStyle.DARK_INK, 18, 62)
	quit_button.pressed.connect(_on_quit_pressed)
	box.add_child(quit_button)


func _show_win_overlay(stars: int, points: int) -> void:
	_win_stars.text = ShittyStyle.stars_text(stars)
	_win_label.text = "+%s points · %d coups (par %d)" % [
		ShittyStyle.format_score(points), level_moves, MazeLevels.par_moves(level_index)]
	_win_overlay.visible = true
	_win_overlay.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_win_overlay, "modulate:a", 1.0, 0.25)
	sfx(&"star", 0.05)


## Vrai si l'overlay « niveau réussi » est affiché (utile aux tests).
func win_overlay_visible() -> bool:
	return _win_overlay != null and _win_overlay.visible


func _on_next_level() -> void:
	if is_duplicate_click(&"next"):
		return
	_win_overlay.visible = false
	busy = false
	if level_index + 1 >= MazeLevels.level_count():
		announce("CAMPAGNE TERMINÉE !", ShittyStyle.YELLOW, 44, 1.5)
		finish(true, score, 1.0)
		return
	_load_level(level_index + 1)


func _on_replay_level() -> void:
	if is_duplicate_click(&"replay"):
		return
	_win_overlay.visible = false
	busy = false
	_load_level(level_index)


# ---------------------------------------------------------------------------
#  Overlay « carte des niveaux »
# ---------------------------------------------------------------------------
func _build_map_overlay() -> void:
	_map_overlay = PanelContainer.new()
	_map_overlay.name = "MapOverlay"
	_map_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_overlay.add_theme_stylebox_override("panel", ShittyStyle.panel_style(ShittyStyle.PANEL, 30))
	_map_overlay.visible = false
	_map_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_map_overlay)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_map_overlay.add_child(box)

	box.add_child(ShittyStyle.make_label("CHOISIS TON NIVEAU", 32, ShittyStyle.GREEN, HORIZONTAL_ALIGNMENT_CENTER, true))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	_map_grid = GridContainer.new()
	_map_grid.columns = MAP_COLUMNS
	_map_grid.add_theme_constant_override("h_separation", 10)
	_map_grid.add_theme_constant_override("v_separation", 10)
	_map_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_map_grid)

	var close_button := ShittyStyle.make_button("RETOUR", ShittyStyle.PANEL_LIGHT, ShittyStyle.INK, 18, 62)
	close_button.pressed.connect(func() -> void:
		_map_overlay.visible = false)
	box.add_child(close_button)


func _show_map() -> void:
	if is_duplicate_click(&"map"):
		return
	for child in _map_grid.get_children():
		child.queue_free()

	for index in MazeLevels.level_count():
		var unlocked := index <= max_unlocked
		var stars := int(stars_by_level.get(index, 0))
		var text := "%d\n%s" % [index + 1, ShittyStyle.stars_text(stars, 3) if stars > 0 else "-"]
		var color := ShittyStyle.PANEL_LIGHT
		if index == level_index:
			color = ShittyStyle.GREEN
		elif stars >= 3:
			color = ShittyStyle.BLUE
		elif not unlocked:
			color = ShittyStyle.PANEL
		var button := ShittyStyle.make_button(text, color, ShittyStyle.INK, 13, 76)
		button.disabled = not unlocked
		if unlocked:
			var target := index
			button.pressed.connect(func() -> void:
				_map_overlay.visible = false
				busy = false
				_load_level(target))
		_map_grid.add_child(button)

	_map_overlay.visible = true
	sfx(&"click", 0.05)


# ===========================================================================
#  SAUVEGARDE (propre au mini-jeu, n'écrit qu'après un niveau réussi)
# ===========================================================================
func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	level_index = clampi(int(config.get_value("progress", "level", 0)), 0, MazeLevels.level_count() - 1)
	max_unlocked = clampi(int(config.get_value("progress", "unlocked", 0)), 0, MazeLevels.level_count() - 1)
	var saved_stars: Dictionary = config.get_value("progress", "stars", {})
	for key in saved_stars.keys():
		stars_by_level[int(key)] = clampi(int(saved_stars[key]), 0, 3)


func _save_progress() -> void:
	if not save_enabled:
		return
	var config := ConfigFile.new()
	config.set_value("progress", "level", clampi(level_index + 1, 0, MazeLevels.level_count() - 1))
	config.set_value("progress", "unlocked", max_unlocked)
	var stars := {}
	for key in stars_by_level.keys():
		stars[str(int(key))] = int(stars_by_level[key])
	config.set_value("progress", "stars", stars)
	var error := config.save(SAVE_PATH)
	if error != OK:
		push_warning("MazeEscape : sauvegarde impossible (erreur %d)." % error)
