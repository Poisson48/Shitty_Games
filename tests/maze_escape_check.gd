extends "res://tests/minigame_harness.gd"
## ============================================================================
##  maze_escape_check — vérifie MAZE ESCAPE de bout en bout.
## ============================================================================
##  Lancement :
##      godot --headless --path . res://tests/maze_escape_check.tscn
##
##  Vérifie : chargement du niveau 1, résolution automatique par le solveur
##  (coups rejoués sur le vrai plateau), overlay « niveau réussi », niveau
##  suivant, BOOSTERS RÉELS (marteau = une case / glace / vis / caisse,
##  bombe = toutes les pièces de même couleur, aimant désactivé sans effet),
##  indice, annuler, puis finish() propre. Ne touche PAS à la sauvegarde
##  (MazeEscape.save_enabled est aussi désactivé).
## ============================================================================


func _ready() -> void:
	super()
	await get_tree().process_frame

	var base := await open_game(&"maze_escape")
	print("[CHECK] étape 1 — scène ouverte (base=%s)" % str(base != null))
	check(base != null, "scène maze_escape chargée")
	if base == null:
		finish_test()
		return
	var game := base as MazeEscape
	check(game != null, "script MazeEscape reconnu")
	if game == null:
		finish_test()
		return
	game.save_enabled = false

	await wait(0.3)
	check(game.phase == MinigameBase.Phase.RUNNING, "phase RUNNING attendue")
	check(game.board != null, "plateau construit")
	if game.board == null:
		finish_test()
		return
	check(game.board.remaining_pieces() >= 1, "au moins une pièce à sortir")
	check(not game.board.is_won(), "niveau 1 non déjà gagné")

	# --- Annuler sans historique : ne doit pas planter -----------------------
	print("[CHECK] étape 2 — annuler")
	game._on_undo_pressed()
	await wait(0.1)

	# --- Indice : doit proposer un coup ou avouer son impuissance ----------
	print("[CHECK] étape 3 — indice")
	game._on_hint_pressed()
	await wait(0.6)

	# --- Inventaire des boosters : trois icônes réelles ---------------------
	print("[CHECK] étape 4 — inventaire des boosters")
	check(game.POWERUPS.size() == 3, "trois icônes de booster attendues")
	var ids: Array = []
	for definition: Dictionary in game.POWERUPS:
		ids.append(definition["id"])
	check(ids.has(&"hammer") and ids.has(&"bomb") and ids.has(&"magnet"),
			"booster(s) manquant(s) : %s" % str(ids))
	check(not ids.has(&"vacuum"), "l'aspirateur inventé doit être retiré")
	check(not game.board.has_method("power_magnet"),
			"l'aimant inventé (tire vers les sorties) ne doit plus exister dans le modèle")
	check(not game.board.has_method("power_vacuum"),
			"l'aspirateur 35 % ne doit plus exister dans le modèle")

	# --- AIMANT : visible mais DÉSACTIVÉ, sans effet ------------------------
	print("[CHECK] étape 5 — aimant désactivé")
	game._load_level(8)
	await wait(0.2)
	var before_magnet := game.board.state_key()
	var magnet_definition: Dictionary = game._find_powerup(&"magnet")
	check(not bool(magnet_definition.get("enabled", true)),
			"l'aimant doit être désactivé (sémantique non confirmée)")
	var magnet_button: Button = game._powerup_buttons.get(&"magnet")
	check(magnet_button != null and magnet_button.disabled,
			"bouton AIMANT désactivé attendu")
	game._on_powerup_pressed(&"magnet")
	await wait(0.1)
	check(game.board.state_key() == before_magnet,
			"aimant désactivé : le plateau ne doit pas changer")

	# --- MARTEAU : une case / glace / vis ----------------------------------
	print("[CHECK] étape 6 — marteau")
	game._load_level(8)
	await wait(0.2)
	var target_id: int = int(game.board.pieces.keys()[0])
	var target := game.board.pieces[target_id] as MazeBoard.Piece
	var target_cell: Vector2i = target.world_cells()[0]
	var cells_before := _total_piece_cells(game.board)
	# Le marteau brise d'abord la glace (une couche à la fois).
	target.flags |= MazeBoard.PieceFlag.ICE
	target.ice_count = 2
	await game._apply_targeted_powerup(&"hammer", target_cell)
	check(game.board.pieces.has(target_id), "marteau : la pièce gelée survit au premier coup")
	check(target.ice_count == 1 and target.has(MazeBoard.PieceFlag.ICE),
			"marteau : une couche de glace doit partir (ice_count=%d)" % target.ice_count)
	await game._apply_targeted_powerup(&"hammer", target_cell)
	check(not target.has(MazeBoard.PieceFlag.ICE),
			"marteau : la seconde couche de glace doit partir")
	# Ensuite il détruit UNE case du polyomino.
	var cells_now := _total_piece_cells(game.board)
	await game._apply_targeted_powerup(&"hammer", target_cell)
	var cells_after := _total_piece_cells(game.board)
	check(cells_after < cells_now or cells_now < cells_before,
			"marteau : une case de la pièce doit être détruite (%d -> %d)" \
			% [cells_now, cells_after])

	# --- BOMBE : toutes les pièces de la même couleur ----------------------
	print("[CHECK] étape 7 — bombe couleur")
	game._load_level(8)
	await wait(0.2)
	var bomb_target_id: int = int(game.board.pieces.keys()[0])
	var bomb_target := game.board.pieces[bomb_target_id] as MazeBoard.Piece
	var bomb_color := bomb_target.color
	var bomb_cell: Vector2i = bomb_target.world_cells()[0]
	var same_color := 0
	for id in game.board.pieces:
		if (game.board.pieces[id] as MazeBoard.Piece).color == bomb_color:
			same_color += 1
	await game._apply_targeted_powerup(&"bomb", bomb_cell)
	var left_same_color := 0
	for id in game.board.pieces:
		if (game.board.pieces[id] as MazeBoard.Piece).color == bomb_color:
			left_same_color += 1
	check(left_same_color == 0,
			"bombe : les %d pièces de même couleur doivent disparaître (%d restantes)" \
			% [same_color, left_same_color])

	# --- Recharge le niveau 1 proprement ----------------------------------
	print("[CHECK] étape 8 — reload niveau 1")
	game._load_level(0)
	await wait(0.2)

	# --- Résolution automatique par le solveur -----------------------------
	print("[CHECK] étape 9 — solve")
	var solver := MazeSolver.new()
	var solution: Array = solver.solve(game.board)
	print("[CHECK] étape 9b — solution %d coups" % solution.size())
	check(not solution.is_empty(), "le solveur trouve une solution pour le niveau 1")
	if solution.is_empty():
		finish_test()
		return

	for move: Dictionary in solution:
		var piece: MazeBoard.Piece = game.board.pieces.get(int(move["id"]))
		if piece == null:
			continue
		game.board.move_piece(piece, move["dir"], int(move["dist"]))
		if bool(move["exit"]):
			game.board.exit_piece(piece)
		game.board.spawn_from_generators()
		game.board_view.refresh()
		await wait(0.02)

	check(game.board.is_won(), "plateau vidé après la solution du solveur")

	# Le flux de fin de niveau passe par _after_move -> _on_level_won.
	print("[CHECK] étape 10 — fin de niveau")
	game.level_moves = solution.size()
	await game._after_move()
	await wait(1.6)
	check(game.win_overlay_visible(), "overlay « niveau réussi » affiché")
	check(game.score > 0, "score positif après le niveau 1")

	# --- Niveau suivant ----------------------------------------------------
	print("[CHECK] étape 11 — niveau suivant")
	game._on_next_level()
	await wait(0.4)
	check(game.level_index == 1, "passage au niveau 2")
	check(game.board != null and game.board.remaining_pieces() >= 1, "niveau 2 chargé")

	# --- Quitter proprement ------------------------------------------------
	print("[CHECK] étape 12 — finish")
	game.finish(true, game.score, 0.0)
	await wait(0.4)
	check(game.phase == MinigameBase.Phase.ENDED, "phase ENDED après finish()")

	print("[MAZE] OK — score=%d niveau atteint=%d" % [game.score, game.level_index + 1])
	finish_test()


## Nombre total de cellules de pièces (pour mesurer le marteau).
func _total_piece_cells(board: MazeBoard) -> int:
	var total := 0
	for id in board.pieces:
		total += (board.pieces[id] as MazeBoard.Piece).cells.size()
	return total
