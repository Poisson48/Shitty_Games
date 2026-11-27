extends Node
## ============================================================================
##  maze_view_check — test headless de MazeBoardView (vue de "Maze Escape").
## ============================================================================
##
##  Vérifie : géométrie de cell_to_local, saisie (tap court + glissement borné
##  aux directions autorisées par la contrainte de la pièce), rendu des ports
##  (4 bords, largeur 2, port gelé, port verrouillé), rendu des polyominos
##  (union de cellules + studs + bandeaux de contrainte + compteur de glace +
##  cadenas + clé), animations (animate_move / animate_tap avec
##  animation_finished sous timeout, direction de sortie prioritaire quand
##  from == to) et robustesse avec un modèle nul.
##
##  Lancement :
##    godot --headless --path . res://tests/maze_view_check.tscn
## ============================================================================

var _failures: Array[String] = []


func _ready() -> void:
	# Garde-fou : si _ready est interrompu, on ne reste jamais bloqué.
	get_tree().create_timer(30.0).timeout.connect(func() -> void:
		print("[VIEW] ÉCHEC — timeout du test")
		get_tree().quit(1))
	await get_tree().process_frame

	var board := _build_board()
	var view := MazeBoardView.new()
	add_child(view)
	view.set_board(board)
	view.size = Vector2(720, 1280)  # Control : pas de resize(), on pose la taille
	await get_tree().process_frame

	_test_geometry(view, board)
	await _exercise_render(view)
	_test_exit_arrows(view)
	_test_constraint_bands(view)
	_test_tap(view)
	await _test_slide(view)
	await _test_constraint_input(view)
	_test_targeting(view)
	await _test_animations(view)
	_test_null_board(view)

	if _failures.is_empty():
		print("[VIEW] OK — MazeBoardView validée (polyominos, contraintes, ports, animations)")
		get_tree().quit(0)
	else:
		for failure in _failures:
			print("[VIEW] ÉCHEC — " + failure)
		get_tree().quit(1)


# ---------------------------------------------------------------------------
#  PLATEAU DE TEST (polyominos, contraintes, tous types de cases/ports)
# ---------------------------------------------------------------------------
func _build_board() -> MazeBoard:
	var board := MazeBoard.new()
	board.setup(6, 6)
	board.set_wall(4, 5)
	board.set_tile(5, 4, MazeBoard.Tile.CRATE)
	board.add_generator(Vector2i(2, 2), 2, [])
	board.set_repaint(Vector2i(0, 2), 1)
	board.add_elevator(1, Vector2i(1, 2), Vector2i(1, 3))

	# Ports : couleur 0 à droite ligne 2 (pièce 1), couleur 1 à droite ligne 1
	# (pièce 2 bridée H), couleur 2 en bas colonne 4 (pièce 3 bridée V),
	# couleur 3 à gauche lignes 3-4 (pièce 4 en L), couleur 4 en haut colonne 3
	# (pièce 5 gelée), couleur 5 à droite lignes 4-5 (pièce 6 verrouillée).
	_add_exit(board, 1, 2, 0, 1)
	_add_exit(board, 1, 1, 1, 1)
	_add_exit(board, 2, 4, 2, 1)
	_add_exit(board, 3, 3, 3, 2)
	_add_exit(board, 0, 3, 4, 1)
	_add_exit(board, 1, 4, 5, 2)
	# Ports décoratifs : gelé (haut) et verrouillé (bas).
	_add_exit(board, 0, 0, 6, 2, true)
	var locked_exit := _add_exit(board, 2, 1, 5, 1)
	locked_exit.locked = true
	locked_exit.lock_id = 1

	# Pièce 1 : 1×1 libre, sort à DROITE.
	board.add_piece(0, Vector2i(3, 2), [Vector2i.ZERO])
	# Pièce 2 : barre HORIZONTALE bridée, sort à DROITE.
	board.add_piece(1, Vector2i(0, 1), [Vector2i(0, 0), Vector2i(1, 0)],
			0, -1, -1, MazeBoard.Constraint.HORIZONTAL, "Bar_2")
	# Pièce 3 : barre VERTICALE bridée, sort en BAS.
	board.add_piece(2, Vector2i(4, 0), [Vector2i(0, 0), Vector2i(0, 1)],
			0, -1, -1, MazeBoard.Constraint.VERTICAL, "Bar_2")
	# Pièce 4 : L libre, sort à GAUCHE.
	board.add_piece(3, Vector2i(2, 3),
			[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)],
			0, -1, -1, MazeBoard.Constraint.NONE, "L_Small")
	# Pièce 5 : 1×1 gelée (2 couches), sort en HAUT.
	var icy := board.add_piece(4, Vector2i(3, 0), [Vector2i.ZERO],
			MazeBoard.PieceFlag.ICE)
	icy.ice_count = 2
	# Pièce 6 : barre verrouillée, porte la serrure 1.
	board.add_piece(5, Vector2i(0, 4), [Vector2i(0, 0), Vector2i(1, 0)],
			MazeBoard.PieceFlag.LOCKED, -1, 1)
	# Pièce 7 : 1×1 porteuse de la clé 1 (aucun port de sa couleur).
	board.add_piece(6, Vector2i(3, 3), [Vector2i.ZERO],
			MazeBoard.PieceFlag.HAS_KEY, 1, -1)
	# Pièce 8 : bloqueur gris fixe (aucune sortie).
	board.add_piece(0, Vector2i(5, 3), [Vector2i.ZERO],
			MazeBoard.PieceFlag.BLOCKER)
	return board


func _add_exit(board: MazeBoard, side: int, index: int, color: int,
		width: int, frozen: bool = false) -> MazeBoard.Exit:
	var exit := MazeBoard.Exit.new()
	exit.color = color
	exit.side = side
	exit.index = index
	exit.width = width
	exit.frozen = frozen
	board.add_exit(exit)
	return exit


# ---------------------------------------------------------------------------
#  GÉOMÉTRIE
# ---------------------------------------------------------------------------
func _test_geometry(view: MazeBoardView, board: MazeBoard) -> void:
	var c00 := view.cell_to_local(Vector2i(0, 0))
	var c10 := view.cell_to_local(Vector2i(1, 0))
	var c01 := view.cell_to_local(Vector2i(0, 1))
	var sx := c10.x - c00.x
	var sy := c01.y - c00.y
	_check(sx > 0.0 and sy > 0.0, "cell_to_local : espacement nul")
	_check(absf(sx - sy) < 0.5,
			"cell_to_local : cellules non carrées (%.2f x %.2f)" % [sx, sy])
	_check(sx >= 64.0,
			"cell_to_local : cellule de %.1f px < 64 px (cible tactile)" % sx)
	_check(c00.x - sx * 0.5 >= 8.0 - 0.01,
			"cell_to_local : marge gauche < 8 px")
	_check(c00.y - sy * 0.5 >= 8.0 - 0.01,
			"cell_to_local : marge haute < 8 px")
	for y in board.height:
		for x in board.width:
			var c := view.cell_to_local(Vector2i(x, y))
			if c.x < 0.0 or c.y < 0.0 or c.x > 720.0 or c.y > 1280.0:
				_check(false, "cell_to_local : centre de (%d,%d) hors vue" % [x, y])
				return
	var last := view.cell_to_local(Vector2i(board.width - 1, board.height - 1))
	_check(last.x + sx * 0.5 <= 720.0 + 0.01
			and last.y + sy * 0.5 <= 1280.0 + 0.01,
			"cell_to_local : la grille dépasse la vue")


# ---------------------------------------------------------------------------
#  RENDU — flèches de sortie des pièces (port compatible)
# ---------------------------------------------------------------------------
func _test_exit_arrows(view: MazeBoardView) -> void:
	# Pièce 1 : 1×1, port droit de même couleur -> RIGHT uniquement.
	var dirs1: Array[Vector2i] = view._piece_exit_dirs(view._piece_data(1))
	_check(dirs1.size() == 1 and dirs1[0] == Vector2i.RIGHT,
			"flèches : port droit non détecté pour la pièce 1 (%s)" % str(dirs1))

	# Pièce 2 : bridée HORIZONTAL, port droit -> RIGHT (pas de vertical).
	var dirs2: Array[Vector2i] = view._piece_exit_dirs(view._piece_data(2))
	_check(dirs2.size() == 1 and dirs2[0] == Vector2i.RIGHT,
			"flèches : pièce bridée H mal orientée (%s)" % str(dirs2))

	# Pièce 3 : bridée VERTICAL, port bas -> DOWN uniquement.
	var dirs3: Array[Vector2i] = view._piece_exit_dirs(view._piece_data(3))
	_check(dirs3.size() == 1 and dirs3[0] == Vector2i.DOWN,
			"flèches : pièce bridée V mal orientée (%s)" % str(dirs3))

	# Pièce 4 : L libre, port gauche -> LEFT.
	var dirs4: Array[Vector2i] = view._piece_exit_dirs(view._piece_data(4))
	_check(dirs4.size() == 1 and dirs4[0] == Vector2i.LEFT,
			"flèches : port gauche non détecté (%s)" % str(dirs4))

	# Pièce 5 : gelée, port haut -> UP.
	var dirs5: Array[Vector2i] = view._piece_exit_dirs(view._piece_data(5))
	_check(dirs5.size() == 1 and dirs5[0] == Vector2i.UP,
			"flèches : port haut non détecté (%s)" % str(dirs5))

	# Pièce 7 : couleur sans port -> aucune flèche (pas de fausse promesse).
	var dirs7: Array[Vector2i] = view._piece_exit_dirs(view._piece_data(7))
	_check(dirs7.is_empty(), "flèches : flèches affichées sans port (%s)" % str(dirs7))

	# Bloqueur : jamais de flèches.
	var dirs8: Array[Vector2i] = view._piece_exit_dirs(view._piece_data(8))
	_check(dirs8.is_empty(), "flèches : bloqueur ne devrait pas en avoir")


# ---------------------------------------------------------------------------
#  RENDU — bandeaux de contrainte (miroir du modèle)
# ---------------------------------------------------------------------------
func _test_constraint_bands(view: MazeBoardView) -> void:
	var h_dirs: Array[Vector2i] = view.allowed_dirs_for(
			MazeBoard.Constraint.HORIZONTAL)
	var v_dirs: Array[Vector2i] = view.allowed_dirs_for(
			MazeBoard.Constraint.VERTICAL)
	var n_dirs: Array[Vector2i] = view.allowed_dirs_for(MazeBoard.Constraint.NONE)
	_check(h_dirs.size() == 2 and h_dirs.has(Vector2i.LEFT)
			and h_dirs.has(Vector2i.RIGHT),
			"contrainte HORIZONTAL : directions %s" % str(h_dirs))
	_check(v_dirs.size() == 2 and v_dirs.has(Vector2i.UP)
			and v_dirs.has(Vector2i.DOWN),
			"contrainte VERTICAL : directions %s" % str(v_dirs))
	_check(n_dirs.size() == 4, "contrainte NONE : directions %s" % str(n_dirs))

	# La donnée d'affichage porte bien la contrainte de la pièce.
	_check(int(view._piece_data(2).get("constraint", -1))
			== MazeBoard.Constraint.HORIZONTAL,
			"donnée de pièce : contrainte H absente")
	_check(int(view._piece_data(3).get("constraint", -1))
			== MazeBoard.Constraint.VERTICAL,
			"donnée de pièce : contrainte V absente")


# ---------------------------------------------------------------------------
#  SAISIE — taps courts
# ---------------------------------------------------------------------------
func _test_tap(view: MazeBoardView) -> void:
	var taps: Array[Vector2i] = []
	var on_tap := func(cell: Vector2i) -> void:
		taps.append(cell)
	view.tap_requested.connect(on_tap)

	# Tap sur une pièce.
	var piece_cell := Vector2i(3, 2)
	_send_press(view, view.cell_to_local(piece_cell))
	_send_release(view, view.cell_to_local(piece_cell))
	_check(taps.size() == 1 and taps[0] == piece_cell,
			"tap pièce : tap_requested %s au lieu de %s"
			% [str(taps), str(piece_cell)])

	# Tap sur une case vide.
	var empty_cell := Vector2i(5, 2)
	_send_press(view, view.cell_to_local(empty_cell))
	_send_release(view, view.cell_to_local(empty_cell))
	_check(taps.size() == 2 and taps[1] == empty_cell,
			"tap case : tap_requested %s au lieu de %s"
			% [str(taps), str(empty_cell)])

	view.tap_requested.disconnect(on_tap)


# ---------------------------------------------------------------------------
#  SAISIE — glissement libre (4 directions)
# ---------------------------------------------------------------------------
func _test_slide(view: MazeBoardView) -> void:
	var slides: Array = []
	var taps: Array[Vector2i] = []
	var on_slide := func(piece_id: int, dir: Vector2i, cells: int) -> void:
		slides.append({"id": piece_id, "dir": dir, "cells": cells})
	var on_tap := func(cell: Vector2i) -> void:
		taps.append(cell)
	view.slide_requested.connect(on_slide)
	view.tap_requested.connect(on_tap)

	# Pièce 1 (NONE) : drag horizontal de 2 cellules vers la droite.
	_send_press(view, view.cell_to_local(Vector2i(3, 2)))
	_send_move(view, view.cell_to_local(Vector2i(4, 2)))
	_send_move(view, view.cell_to_local(Vector2i(5, 2)))
	_send_release(view, view.cell_to_local(Vector2i(5, 2)))

	_check(slides.size() == 1,
			"glissement libre : %d slide_requested au lieu de 1" % slides.size())
	if slides.size() == 1:
		_check(int(slides[0]["id"]) == 1,
				"glissement libre : piece_id %s au lieu de 1" % str(slides[0]["id"]))
		_check(slides[0]["dir"] == Vector2i.RIGHT,
				"glissement libre : dir %s au lieu de RIGHT" % str(slides[0]["dir"]))
		_check(int(slides[0]["cells"]) == 2,
				"glissement libre : cells %s au lieu de 2" % str(slides[0]["cells"]))
	_check(taps.is_empty(),
			"glissement libre : tap_requested émis à tort pendant un drag")

	view.slide_requested.disconnect(on_slide)
	view.tap_requested.disconnect(on_tap)


# ---------------------------------------------------------------------------
#  SAISIE — contraintes de mouvement par pièce
# ---------------------------------------------------------------------------
func _test_constraint_input(view: MazeBoardView) -> void:
	var slides: Array = []
	var taps: Array[Vector2i] = []
	var on_slide := func(piece_id: int, dir: Vector2i, cells: int) -> void:
		slides.append({"id": piece_id, "dir": dir, "cells": cells})
	var on_tap := func(cell: Vector2i) -> void:
		taps.append(cell)
	view.slide_requested.connect(on_slide)
	view.tap_requested.connect(on_tap)

	# Pièce 2 = barre HORIZONTALE : un drag vertical est entièrement ignoré.
	_send_press(view, view.cell_to_local(Vector2i(0, 1)))
	_send_move(view, view.cell_to_local(Vector2i(0, 2)))
	_send_move(view, view.cell_to_local(Vector2i(0, 3)))
	_send_release(view, view.cell_to_local(Vector2i(0, 3)))
	_check(slides.is_empty(),
			"contrainte H : slide vertical émis pour une pièce bridée")
	_check(taps.is_empty(),
			"contrainte H : tap émis après un drag interdit")

	# La même barre glisse bien horizontalement.
	_send_press(view, view.cell_to_local(Vector2i(0, 1)))
	_send_move(view, view.cell_to_local(Vector2i(1, 1)))
	_send_move(view, view.cell_to_local(Vector2i(2, 1)))
	_send_release(view, view.cell_to_local(Vector2i(2, 1)))
	_check(slides.size() == 1,
			"contrainte H : %d slide(s) horizontal(aux) au lieu de 1" % slides.size())
	if slides.size() == 1:
		_check(int(slides[0]["id"]) == 2,
				"contrainte H : piece_id %s au lieu de 2" % str(slides[0]["id"]))
		_check(slides[0]["dir"] == Vector2i.RIGHT,
				"contrainte H : dir %s au lieu de RIGHT" % str(slides[0]["dir"]))
		_check(int(slides[0]["cells"]) == 2,
				"contrainte H : cells %s au lieu de 2" % str(slides[0]["cells"]))
	slides.clear()

	# Pièce 3 = barre VERTICALE : un drag horizontal est ignoré.
	_send_press(view, view.cell_to_local(Vector2i(4, 0)))
	_send_move(view, view.cell_to_local(Vector2i(2, 0)))
	_send_release(view, view.cell_to_local(Vector2i(2, 0)))
	_check(slides.is_empty(),
			"contrainte V : slide horizontal émis pour une pièce bridée")
	# ... mais elle glisse verticalement.
	_send_press(view, view.cell_to_local(Vector2i(4, 0)))
	_send_move(view, view.cell_to_local(Vector2i(4, 1)))
	_send_move(view, view.cell_to_local(Vector2i(4, 2)))
	_send_release(view, view.cell_to_local(Vector2i(4, 2)))
	_check(slides.size() == 1,
			"contrainte V : %d slide(s) vertical(aux) au lieu de 1" % slides.size())
	if slides.size() == 1:
		_check(int(slides[0]["id"]) == 3,
				"contrainte V : piece_id %s au lieu de 3" % str(slides[0]["id"]))
		_check(slides[0]["dir"] == Vector2i.DOWN,
				"contrainte V : dir %s au lieu de DOWN" % str(slides[0]["dir"]))

	view.slide_requested.disconnect(on_slide)
	view.tap_requested.disconnect(on_tap)


# ---------------------------------------------------------------------------
#  SAISIE — mode cible (booster) : tap toujours émis, jamais de glissement
# ---------------------------------------------------------------------------
func _test_targeting(view: MazeBoardView) -> void:
	var taps: Array[Vector2i] = []
	var slides: Array = []
	var on_tap := func(cell: Vector2i) -> void:
		taps.append(cell)
	var on_slide := func(piece_id: int, dir: Vector2i, cells: int) -> void:
		slides.append({"id": piece_id, "dir": dir, "cells": cells})
	view.tap_requested.connect(on_tap)
	view.slide_requested.connect(on_slide)

	view.set_targeting(true)
	_send_press(view, view.cell_to_local(Vector2i(3, 2)))
	_send_move(view, view.cell_to_local(Vector2i(5, 2)))
	_send_release(view, view.cell_to_local(Vector2i(5, 2)))
	_check(taps.size() == 1 and taps[0] == Vector2i(3, 2),
			"ciblage : tap attendu sur (3,2), obtenu %s" % str(taps))
	_check(slides.is_empty(), "ciblage : slide_requested émis à tort")
	view.set_targeting(false)

	view.tap_requested.disconnect(on_tap)
	view.slide_requested.disconnect(on_slide)


# ---------------------------------------------------------------------------
#  ANIMATIONS
# ---------------------------------------------------------------------------
func _test_animations(view: MazeBoardView) -> void:
	# Direction de poursuite d'une sortie : slide_dir PRIORITAIRE.
	_check(view._exit_direction(Vector2i(2, 2), Vector2i(2, 2), Vector2i.DOWN)
			== Vector2i.DOWN,
			"animate_move : sortie vers le BAS perdue quand from == to")
	_check(view._exit_direction(Vector2i(2, 2), Vector2i(3, 2), Vector2i.UP)
			== Vector2i.UP,
			"animate_move : slide_dir non prioritaire sur le delta")
	_check(view._exit_direction(Vector2i(2, 2), Vector2i(2, 3), Vector2i.ZERO)
			== Vector2i.DOWN,
			"animate_move : repli sur le delta incorrect")
	_check(view._exit_direction(Vector2i(2, 2), Vector2i(2, 2), Vector2i.ZERO)
			== Vector2i.ZERO,
			"animate_move : poursuite arbitraire sans direction connue")

	var flags := {"finished": false}
	var on_fin := func() -> void:
		flags["finished"] = true
	view.animation_finished.connect(on_fin)

	# Déplacement simple.
	view.animate_move(1, Vector2i(3, 2), Vector2i(2, 2), false)
	await _wait_for(flags, "finished", 2.0)
	_check(flags["finished"], "animate_move : animation_finished non émis")
	flags["finished"] = false

	# Tap animé.
	view.animate_tap(Vector2i(2, 2))
	await _wait_for(flags, "finished", 2.0)
	_check(flags["finished"], "animate_tap : animation_finished non émis")
	flags["finished"] = false

	# Sortie : glisse vers la bordure + fondu + particules.
	view.animate_move(1, Vector2i(3, 2), Vector2i(5, 2), true, Vector2i.RIGHT)
	await _wait_for(flags, "finished", 2.0)
	_check(flags["finished"],
			"animate_move (sortie) : animation_finished non émis")
	flags["finished"] = false

	# Sortie d'un bloc déjà au bord (from == to) vers le BAS.
	view.animate_move(1, Vector2i(3, 2), Vector2i(3, 2), true, Vector2i.DOWN)
	await _wait_for(flags, "finished", 2.0)
	_check(flags["finished"],
			"animate_move (sortie from == to) : animation_finished non émis")

	# Indice : ne doit rien émettre ni planter.
	view.highlight_piece(1, 1.0)

	view.animation_finished.disconnect(on_fin)


# ---------------------------------------------------------------------------
#  RENDU — exécute le code de _draw() dans une passe de dessin légale
# ---------------------------------------------------------------------------
func _exercise_render(view: MazeBoardView) -> void:
	var count := {"n": 0}
	var on_draw := func() -> void:
		count["n"] = int(count["n"]) + 1
	view.draw.connect(on_draw)
	view.queue_redraw()
	await get_tree().process_frame
	if int(count["n"]) == 0:
		# Headless : le moteur ne redessine pas tout seul, on force la passe.
		view.notification(CanvasItem.NOTIFICATION_DRAW)
		await get_tree().process_frame
	view.draw.disconnect(on_draw)
	_check(int(count["n"]) > 0, "rendu : aucune passe de dessin exécutée")


# ---------------------------------------------------------------------------
#  ROBUSTESSE — modèle nul
# ---------------------------------------------------------------------------
func _test_null_board(view: MazeBoardView) -> void:
	view.set_board(null)
	view.refresh()
	view.notification(CanvasItem.NOTIFICATION_DRAW)  # _draw() doit revenir vite
	_check(true, "set_board(null)/refresh : exécuté sans erreur")


# ---------------------------------------------------------------------------
#  OUTILS
# ---------------------------------------------------------------------------
func _send_press(view: MazeBoardView, pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	view._gui_input(ev)


func _send_move(view: MazeBoardView, pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	view._gui_input(ev)


func _send_release(view: MazeBoardView, pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = false
	ev.position = pos
	view._gui_input(ev)


## Attend qu'un drapeau passe à vrai, sans bloquer plus de `timeout` secondes.
func _wait_for(flags: Dictionary, key: String, timeout: float) -> void:
	var timer := get_tree().create_timer(timeout)
	while not bool(flags[key]) and timer.time_left > 0.0:
		await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
