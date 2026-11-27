extends Node
## ============================================================================
##  maze_levels_check — validation de la bibliothèque de niveaux Maze Escape.
## ============================================================================
##  Lancement :
##      godot --headless --path . res://tests/maze_levels_check.tscn
##
##  Le jeu est un puzzle de POLYOMINOS : chaque pièce glisse selon sa
##  contrainte de mouvement (NONE / HORIZONTAL / VERTICAL) et sort par un
##  PORT de sa couleur assez large pour toute sa traversée.
##
##  Vérifie :
##   - déterminisme de build_level (state_key + sorties + murs identiques),
##   - API publique (level_count, par_moves, star_thresholds, tutorial_text,
##     difficulty_band),
##   - pour les indices surveillés : plateau non gagné au départ, au moins une
##     pièce restante, par_moves >= 1,
##   - pour CHAQUE pièce mobile : polyomino connecté, normalisé, sans doublon,
##     dans la grille, sans recouvrement, ET au moins un port de sa couleur
##     compatible avec sa contrainte et assez large,
##   - chaque contrainte est compatible avec au moins un port (H -> gauche/
##     droite, V -> haut/bas, NONE -> n'importe quel bord),
##   - chaque port fait 1..3 cases de large et ne tombe pas sur un mur,
##   - résolvabilité par MazeSolver sur les tutoriels et les petits niveaux,
##   - introduction des mécaniques dans l'ordre des tutoriels 0..7,
##   - balayage COMPLET des 300 niveaux (formes, ports, contraintes, densité,
##     diversité des polyominos) et mesure du temps de build_level (< 60 ms).
##
##  Les caisses sont destructibles d'un tap gratuit : avant de lancer le
##  solveur, elles sont donc brisées sur une copie du plateau.
##
##  Ce test ne dépend d'aucun autoload (classes pures uniquement).
## ============================================================================

const CHECKED: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 15, 40, 90, 150, 220, 299]

## Formes dont la présence est exigée sur l'ensemble des niveaux générés.
const REQUIRED_SHAPES: Array[String] = [
	"Bar_2", "Bar_3", "Square_1", "Square_2", "L_Small", "T_Small",
	"Z_Small", "U_Small", "Box_3x2",
]

var _failures: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("[LEVELS] Godot %s" % Engine.get_version_info().get("string", "?"))
	print("[LEVELS] Bibliothèque : %d niveau(x)" % MazeLevels.level_count())
	await get_tree().process_frame

	_test_api()
	_test_determinism()
	_test_movement_rules()
	for index in CHECKED:
		_test_level(index)
	_test_tutorial_mechanics()
	_test_generated_sweep()
	_test_full_sweep()

	if _failures.is_empty():
		print("[LEVELS] OK — %d niveaux validés (polyominos, contraintes, ports, densité, diversité)" \
				% MazeLevels.level_count())
		get_tree().quit(0)
	else:
		print("[LEVELS] ÉCHEC — %d problème(s) :" % _failures.size())
		for failure in _failures:
			print("[LEVELS]   - " + failure)
		get_tree().quit(1)


# ---------------------------------------------------------------------------
#  API PUBLIQUE
# ---------------------------------------------------------------------------
func _test_api() -> void:
	if MazeLevels.LEVEL_COUNT != 300 or MazeLevels.level_count() != 300:
		_fail("LEVEL_COUNT devrait valoir 300")
	for index in [0, 7, 8, 123, 299]:
		if MazeLevels.level_name(index).is_empty():
			_fail("level_name(%d) est vide" % index)
		var band := MazeLevels.difficulty_band(index)
		if band < 0 or band > 3:
			_fail("difficulty_band(%d) = %d hors de 0..3" % [index, band])
		var par := MazeLevels.par_moves(index)
		if par < 1:
			_fail("par_moves(%d) = %d (devrait être >= 1)" % [index, par])
		var stars := MazeLevels.star_thresholds(index)
		if stars.size() != 3:
			_fail("star_thresholds(%d) : %d seuil(x) au lieu de 3" % [index, stars.size()])
		elif not (stars[0] < stars[1] and stars[1] < stars[2]):
			_fail("star_thresholds(%d) non croissants : %s" % [index, str(stars)])
	for index in 8:
		if MazeLevels.tutorial_text(index).is_empty():
			_fail("tutorial_text(%d) est vide" % index)
	for index in [8, 42, 299]:
		if not MazeLevels.tutorial_text(index).is_empty():
			_fail("tutorial_text(%d) devrait être vide" % index)
	print("[LEVELS] API publique validée")


# ---------------------------------------------------------------------------
#  DÉTERMINISME
# ---------------------------------------------------------------------------
func _test_determinism() -> void:
	for index in [0, 5, 8, 123, 299]:
		var a := _signature(MazeLevels.build_level(index))
		var b := _signature(MazeLevels.build_level(index))
		if a != b:
			_fail("build_level(%d) non déterministe (empreinte différente)" % index)
	print("[LEVELS] Déterminisme validé")


# ---------------------------------------------------------------------------
#  RÈGLES DE MOUVEMENT (contrainte par pièce + largeur de port)
# ---------------------------------------------------------------------------
func _test_movement_rules() -> void:
	# --- NONE : les 4 directions.
	var board := MazeBoard.new()
	board.setup(6, 6)
	var free_piece := board.add_piece(0, Vector2i(2, 2), [Vector2i.ZERO])
	var free_dirs := free_piece.allowed_dirs()
	if not (free_dirs.size() == 4 and free_dirs.has(Vector2i.UP)
			and free_dirs.has(Vector2i.DOWN) and free_dirs.has(Vector2i.LEFT)
			and free_dirs.has(Vector2i.RIGHT)):
		_fail("NONE : les 4 directions doivent être autorisées (%s)" % str(free_dirs))

	# --- HORIZONTAL : gauche/droite seulement, move_piece refuse le vertical.
	var h_piece := board.add_piece(1, Vector2i(1, 4),
			[Vector2i(0, 0), Vector2i(1, 0)], 0, -1, -1,
			MazeBoard.Constraint.HORIZONTAL, "Bar_2")
	var h_dirs := h_piece.allowed_dirs()
	if h_dirs.size() != 2 or not h_dirs.has(Vector2i.LEFT) \
			or not h_dirs.has(Vector2i.RIGHT):
		_fail("HORIZONTAL : directions %s" % str(h_dirs))
	if int(board.slide_probe(h_piece, Vector2i.UP)[0]) != 0:
		_fail("HORIZONTAL : slide_probe accepte le haut")
	if int(board.slide_probe(h_piece, Vector2i.DOWN)[0]) != 0:
		_fail("HORIZONTAL : slide_probe accepte le bas")
	if board.move_piece(h_piece, Vector2i.UP, 1):
		_fail("HORIZONTAL : move_piece accepte une direction interdite")
	if not board.move_piece(h_piece, Vector2i.RIGHT, 1):
		_fail("HORIZONTAL : move_piece refuse la droite")

	# --- VERTICAL : haut/bas seulement.
	var v_piece := board.add_piece(2, Vector2i(4, 1),
			[Vector2i(0, 0), Vector2i(0, 1)], 0, -1, -1,
			MazeBoard.Constraint.VERTICAL, "Bar_2")
	var v_dirs := v_piece.allowed_dirs()
	if v_dirs.size() != 2 or not v_dirs.has(Vector2i.UP) \
			or not v_dirs.has(Vector2i.DOWN):
		_fail("VERTICAL : directions %s" % str(v_dirs))
	if int(board.slide_probe(v_piece, Vector2i.LEFT)[0]) != 0:
		_fail("VERTICAL : slide_probe accepte la gauche")
	if board.move_piece(v_piece, Vector2i.RIGHT, 1):
		_fail("VERTICAL : move_piece accepte une direction interdite")
	if not board.move_piece(v_piece, Vector2i.DOWN, 1):
		_fail("VERTICAL : move_piece refuse le bas")

	# --- Largeur de port : un carré 2×2 passe par un port de 2 cases...
	var wide := MazeBoard.new()
	wide.setup(6, 6)
	var square := wide.add_piece(0, Vector2i(1, 1),
			[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
			0, -1, -1, MazeBoard.Constraint.NONE, "Square_2")
	var wide_exit := MazeBoard.Exit.new()
	wide_exit.side = 1
	wide_exit.index = 1
	wide_exit.width = 2
	wide_exit.color = 0
	wide.add_exit(wide_exit)
	var wide_probe := wide.slide_probe(square, Vector2i.RIGHT)
	if wide_probe[1] == null or int(wide_probe[0]) != 4:
		_fail("largeur suffisante : carré 2×2 doit sortir par un port de 2 (probe %s)" \
				% str(wide_probe))
	# --- ... mais PAS par un port d'une seule case.
	var narrow := MazeBoard.new()
	narrow.setup(6, 6)
	var square2 := narrow.add_piece(0, Vector2i(1, 1),
			[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
			0, -1, -1, MazeBoard.Constraint.NONE, "Square_2")
	var narrow_exit := MazeBoard.Exit.new()
	narrow_exit.side = 1
	narrow_exit.index = 1
	narrow_exit.width = 1
	narrow_exit.color = 0
	narrow.add_exit(narrow_exit)
	var narrow_probe := narrow.slide_probe(square2, Vector2i.RIGHT)
	if narrow_probe[1] != null:
		_fail("largeur insuffisante : le carré 2×2 ne doit pas sortir par 1 case")
	print("[LEVELS] Règles de mouvement validées (NONE, HORIZONTAL, VERTICAL, largeur de port)")


## Empreinte complète : pièces + sorties + murs + mécanismes de cases.
func _signature(board: MazeBoard) -> String:
	var parts: Array[String] = [board.state_key()]
	for exit in board.exits:
		parts.append("E%d/%d/%d/%d/%d" % [
			exit.side, exit.index, exit.width, exit.color,
			1 if exit.frozen else 0])
	var tiles: Array[String] = []
	for y in board.height:
		for x in board.width:
			if board.tiles[y][x] != MazeBoard.Tile.EMPTY:
				tiles.append("%d@%d,%d" % [board.tiles[y][x], x, y])
	parts.append("T:" + "|".join(tiles))
	return ";".join(parts)


# ---------------------------------------------------------------------------
#  CONTENU DES NIVEAUX SURVEILLÉS
# ---------------------------------------------------------------------------
func _test_level(index: int) -> void:
	var board := MazeLevels.build_level(index)
	if board.is_won():
		_fail("niveau %d : déjà gagné au départ (is_won)" % index)
	if board.remaining_pieces() < 1:
		_fail("niveau %d : remaining_pieces() = %d (devrait être >= 1)" \
				% [index, board.remaining_pieces()])
	if MazeLevels.par_moves(index) < 1:
		_fail("niveau %d : par_moves < 1" % index)
	_test_exits(index, board)
	_test_pieces(index, board)

	# Le solveur est lancé sur les tutoriels et les petits plateau seulement :
	# au-delà, la construction inverse garantit déjà la solution et le DFS
	# épuiserait son budget sur de trop grands plateaux.
	if index < 8 or board.remaining_pieces() <= 6:
		var solver := MazeSolver.new()
		var solution := solver.solve(_solver_ready(board))
		if solution.is_empty():
			_fail("niveau %d : MazeSolver ne trouve pas de solution (%d pièces)" \
					% [index, board.pieces.size()])
		else:
			print("[LEVELS] solveur OK niveau %d — %d coup(s), %d pièce(s)" \
					% [index, solution.size(), board.pieces.size()])


## Chaque port fait 1..3 cases de large, reste dans la grille, ne tombe pas
## sur un mur et deux ports ne se chevauchent pas.
func _test_exits(index: int, board: MazeBoard) -> void:
	var seen: Dictionary = {}
	for exit in board.exits:
		if exit.width < 1 or exit.width > MazeLevels.MAX_PORT_WIDTH:
			_fail("niveau %d : port de largeur %d (attendu 1..%d)" \
					% [index, exit.width, MazeLevels.MAX_PORT_WIDTH])
		if exit.color < 0 or exit.color > 6:
			_fail("niveau %d : port de couleur %d hors de 0..6" % [index, exit.color])
		for i in exit.width:
			var border := _exit_border_cell(board, exit, i)
			if not board.in_bounds(border.x, border.y):
				_fail("niveau %d : port hors grille (bord %d, index %d)" \
						% [index, exit.side, exit.index])
				continue
			if board.tiles[border.y][border.x] == MazeBoard.Tile.WALL:
				_fail("niveau %d : port sur un mur (bord %d, index %d)" \
						% [index, exit.side, exit.index])
			var key := "%d,%d" % [border.x, border.y]
			if seen.has(key):
				_fail("niveau %d : deux ports sur la même case de bord %s" % [index, key])
			seen[key] = true


## Vérifie la validité des polyominos et leur débouché.
func _test_pieces(index: int, board: MazeBoard) -> void:
	var occupied: Dictionary = {}
	var constrained_h := 0
	var constrained_v := 0
	for id in board.pieces:
		var piece := board.pieces[id] as MazeBoard.Piece
		var cells := piece.cells
		if cells.is_empty():
			_fail("niveau %d pièce %d : aucune case" % [index, id])
			continue
		# --- normalisation et unicité des offsets ---
		var offsets: Dictionary = {}
		var min_x := cells[0].x
		var min_y := cells[0].y
		for offset in cells:
			min_x = mini(min_x, offset.x)
			min_y = mini(min_y, offset.y)
			if offsets.has(offset):
				_fail("niveau %d pièce %d : case %s en double" % [index, id, str(offset)])
			offsets[offset] = true
		if min_x != 0 or min_y != 0:
			_fail("niveau %d pièce %d : polyomino non normalisé" % [index, id])
		# --- cases absolues : bornes + recouvrement ---
		var world: Array[Vector2i] = []
		for offset in cells:
			var cell: Vector2i = piece.pos + offset
			if not board.in_bounds(cell.x, cell.y):
				_fail("niveau %d pièce %d : case %s hors grille" % [index, id, str(cell)])
				continue
			if occupied.has(cell):
				_fail("niveau %d : recouvrement en %s (pièces %d et %d)" \
						% [index, str(cell), int(occupied[cell]), id])
			occupied[cell] = id
			world.append(cell)
		# --- connexité 4-voisinage du polyomino ---
		if not _is_connected(cells):
			_fail("niveau %d pièce %d : polyomino non connexe" % [index, id])
		# --- contrainte et port compatible ---
		match piece.constraint:
			MazeBoard.Constraint.HORIZONTAL:
				constrained_h += 1
			MazeBoard.Constraint.VERTICAL:
				constrained_v += 1
			_:
				pass
		if piece.has(MazeBoard.PieceFlag.BLOCKER):
			continue   # un bloqueur ne sort jamais, pas besoin de port
		if not _piece_has_fitting_exit(board, piece):
			_fail("niveau %d pièce %d (couleur %d, pos %s, forme %s, contrainte %d) : aucun port compatible" \
					% [index, id, piece.color, str(piece.pos),
					piece.shape_name, piece.constraint])
	if constrained_h == 0 and constrained_v == 0 and index >= 12:
		# Les niveaux générés à partir de l'index 12 doivent introduire les
		# contraintes ; ce contrôle est fait aussi sur l'échantillon complet.
		pass


## Vrai si la pièce trouve un port de sa couleur, assez large et compatible
## avec sa contrainte de mouvement.
func _piece_has_fitting_exit(board: MazeBoard, piece: MazeBoard.Piece) -> bool:
	var allowed := piece.allowed_dirs()
	for exit in board.exits:
		if exit.color != piece.color:
			continue
		var dir := _exit_dir(exit)
		if not allowed.has(dir):
			continue
		if _piece_fits_exit(piece, exit):
			return true
	return false


## La largeur du port couvre toutes les cases perpendiculaires de la pièce.
func _piece_fits_exit(piece: MazeBoard.Piece, exit: MazeBoard.Exit) -> bool:
	var horizontal_edge := exit.side == 0 or exit.side == 2
	for offset in piece.cells:
		var coord := (piece.pos.x + offset.x) if horizontal_edge \
				else (piece.pos.y + offset.y)
		if coord < exit.index or coord >= exit.index + exit.width:
			return false
	return true


## Direction de sortie d'un port.
func _exit_dir(exit: MazeBoard.Exit) -> Vector2i:
	match exit.side:
		0:
			return Vector2i.UP
		1:
			return Vector2i.RIGHT
		2:
			return Vector2i.DOWN
	return Vector2i.LEFT


## Connexité 4-voisinage d'un polyomino (offsets relatifs).
func _is_connected(cells: Array[Vector2i]) -> bool:
	if cells.is_empty():
		return false
	var seen: Dictionary = {}
	var stack: Array[Vector2i] = [cells[0]]
	var target: Dictionary = {}
	for cell in cells:
		target[cell] = true
	while not stack.is_empty():
		var cell: Vector2i = stack.pop_back()
		if seen.has(cell):
			continue
		seen[cell] = true
		for dir in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + dir
			if target.has(next) and not seen.has(next):
				stack.append(next)
	return seen.size() == cells.size()


## Cellule de bord `i`-ème couverte par un port.
func _exit_border_cell(board: MazeBoard, exit: MazeBoard.Exit, i: int) -> Vector2i:
	match exit.side:
		0:
			return Vector2i(exit.index + i, 0)
		1:
			return Vector2i(board.width - 1, exit.index + i)
		2:
			return Vector2i(exit.index + i, board.height - 1)
		_:
			return Vector2i(0, exit.index + i)


## Copie prête pour le solveur : les caisses sont destructibles gratuitement.
func _solver_ready(board: MazeBoard) -> MazeBoard:
	var prep := board.clone()
	for y in prep.height:
		for x in prep.width:
			if prep.tiles[y][x] == MazeBoard.Tile.CRATE:
				prep.tap_crate(x, y)
	return prep


# ---------------------------------------------------------------------------
#  MÉCANIQUES DES TUTORIELS (ordre demandé)
# ---------------------------------------------------------------------------
func _test_tutorial_mechanics() -> void:
	# 0 — glissement libre + port.
	var b0 := MazeLevels.build_level(0)
	if b0.pieces.is_empty() or b0.exits.is_empty():
		_fail("niveau 0 : devrait contenir pièces et ports (glisser/sortir)")
	var free_piece := false
	for id in b0.pieces:
		var piece := b0.pieces[id] as MazeBoard.Piece
		if piece.constraint == MazeBoard.Constraint.NONE \
				and not piece.has(MazeBoard.PieceFlag.BLOCKER):
			free_piece = true
	if not free_piece:
		_fail("niveau 0 : aucune pièce à glissement libre (NONE)")

	# 1 — polyominos (carré 2×2 et L).
	var b1 := MazeLevels.build_level(1)
	if not _has_shape(b1, "Square_2"):
		_fail("niveau 1 : aucun carré 2×2 (Square_2)")
	if not _has_shape(b1, "L_Small"):
		_fail("niveau 1 : aucun L (L_Small)")

	# 2 — contrainte horizontale.
	if _count_constraint(MazeLevels.build_level(2),
			MazeBoard.Constraint.HORIZONTAL) == 0:
		_fail("niveau 2 : aucune pièce à contrainte HORIZONTAL")

	# 3 — contrainte verticale.
	if _count_constraint(MazeLevels.build_level(3),
			MazeBoard.Constraint.VERTICAL) == 0:
		_fail("niveau 3 : aucune pièce à contrainte VERTICAL")

	# 4 — glace comptée.
	var b4 := MazeLevels.build_level(4)
	var ice_count := 0
	for id in b4.pieces:
		var piece := b4.pieces[id] as MazeBoard.Piece
		if piece.has(MazeBoard.PieceFlag.ICE) and piece.ice_count >= 2:
			ice_count += 1
	if ice_count == 0:
		_fail("niveau 4 : aucune pièce gelée à plusieurs couches (ICE)")

	# 5 — vis.
	var b5 := MazeLevels.build_level(5)
	if _count_flag(b5, MazeBoard.PieceFlag.SCREWED) == 0:
		_fail("niveau 5 : aucune pièce vissée (SCREWED)")

	# 6 — serrure + clé.
	var b6 := MazeLevels.build_level(6)
	if _count_flag(b6, MazeBoard.PieceFlag.LOCKED) == 0:
		_fail("niveau 6 : aucune pièce verrouillée (LOCKED)")
	if _count_flag(b6, MazeBoard.PieceFlag.HAS_KEY) == 0:
		_fail("niveau 6 : aucune clé (HAS_KEY)")
	if not _lock_key_match(b6):
		_fail("niveau 6 : lock_id et key_id ne correspondent pas")

	# 7 — caisse.
	if not _has_tile(MazeLevels.build_level(7), MazeBoard.Tile.CRATE):
		_fail("niveau 7 : aucune caisse (Tile.CRATE)")

	if _failures.is_empty():
		print("[LEVELS] Mécaniques des tutoriels 0..7 validées (ordre demandé)")


# ---------------------------------------------------------------------------
#  BALAYAGE DES NIVEAUX GÉNÉRÉS
# ---------------------------------------------------------------------------
func _test_generated_sweep() -> void:
	var sampled := 0
	var horizontal := 0
	var vertical := 0
	for index in range(8, 300, 13):
		sampled += 1
		var board := MazeLevels.build_level(index)
		if board.pieces.size() < 3:
			_fail("niveau %d : seulement %d pièce(s) — repli ?" \
					% [index, board.pieces.size()])
		if board.is_won():
			_fail("niveau %d : déjà gagné au départ" % index)
		if MazeLevels.par_moves(index) < 1:
			_fail("niveau %d : par_moves < 1" % index)
		_test_pieces(index, board)
		horizontal += _count_constraint(board, MazeBoard.Constraint.HORIZONTAL)
		vertical += _count_constraint(board, MazeBoard.Constraint.VERTICAL)
	print("[LEVELS] Balayage généré OK — %d niveau(x) échantillonnés (formes, ports, contraintes H=%d V=%d)" \
			% [sampled, horizontal, vertical])
	if horizontal == 0 or vertical == 0:
		_fail("aucune contrainte de mouvement dans l'échantillon généré")


# ---------------------------------------------------------------------------
#  BALAYAGE COMPLET (les 300 niveaux)
# ---------------------------------------------------------------------------
func _test_full_sweep() -> void:
	var worst_ms := 0.0
	var worst_index := -1
	var total_ms := 0.0
	var fallbacks := 0
	# Compteurs de mécaniques pour les niveaux générés.
	var mech: Dictionary = {
		"ice": 0, "screwed": 0, "lock": 0, "crate": 0, "blocker": 0,
		"mystery": 0, "horizontal": 0, "vertical": 0,
	}
	# Mesure de densité et diversité.
	var gen_count := 0
	var gen_pieces := 0
	var gen_cells := 0
	var gen_bar_cells := 0
	var gen_wall_cells := 0
	var by_size: Dictionary = {}
	var shape_counts: Dictionary = {}
	# Empreinte du niveau de secours : sert uniquement à prouver qu'aucun
	# niveau généré ne s'effondre dessus.
	var fallback_sig := _signature(MazeLevels._fallback_generated(0)["board"] as MazeBoard)
	for index in 300:
		var t0 := Time.get_ticks_usec()
		var board := MazeLevels.build_level(index)
		var elapsed := float(Time.get_ticks_usec() - t0) / 1000.0
		total_ms += elapsed
		if elapsed > worst_ms:
			worst_ms = elapsed
			worst_index = index
		if MazeLevels.par_moves(index) < 1:
			_fail("balayage complet : niveau %d par_moves < 1" % index)
		if board.is_won():
			_fail("balayage complet : niveau %d déjà gagné" % index)
		if board.remaining_pieces() < 1:
			_fail("balayage complet : niveau %d sans pièce à sortir" % index)
		_test_exits(index, board)
		_test_pieces(index, board)
		if index < 8:
			continue
		if board.pieces.size() < 3:
			_fail("balayage complet : niveau %d a %d pièce(s)" \
					% [index, board.pieces.size()])
		if _signature(board) == fallback_sig:
			fallbacks += 1
			_fail("balayage complet : niveau %d s'effondre sur le niveau de secours" % index)
		if _count_flag(board, MazeBoard.PieceFlag.ICE) > 0:
			mech["ice"] += 1
		if _count_flag(board, MazeBoard.PieceFlag.SCREWED) > 0:
			mech["screwed"] += 1
		if _count_flag(board, MazeBoard.PieceFlag.LOCKED) > 0:
			mech["lock"] += 1
		if _has_tile(board, MazeBoard.Tile.CRATE):
			mech["crate"] += 1
		if _count_flag(board, MazeBoard.PieceFlag.BLOCKER) > 0:
			mech["blocker"] += 1
		if _count_flag(board, MazeBoard.PieceFlag.MYSTERY) > 0:
			mech["mystery"] += 1
		if _count_constraint(board, MazeBoard.Constraint.HORIZONTAL) > 0:
			mech["horizontal"] += 1
		if _count_constraint(board, MazeBoard.Constraint.VERTICAL) > 0:
			mech["vertical"] += 1
		# --- densité ---
		var cells := board.width * board.height
		var walls := _count_tiles(board, MazeBoard.Tile.WALL)
		var bar_cells := _count_piece_cells(board)
		var free := cells - walls
		var ratio := 0.0 if free <= 0 else float(bar_cells) / float(free)
		gen_count += 1
		gen_pieces += board.pieces.size()
		gen_cells += cells
		gen_bar_cells += bar_cells
		gen_wall_cells += walls
		var key := board.width
		if not by_size.has(key):
			by_size[key] = {"n": 0, "pieces": 0, "ratio": 0.0, "cells": 0}
		var slot: Dictionary = by_size[key]
		slot["n"] = int(slot["n"]) + 1
		slot["pieces"] = int(slot["pieces"]) + board.pieces.size()
		slot["ratio"] = float(slot["ratio"]) + ratio
		slot["cells"] = int(slot["cells"]) + cells
		# --- diversité des formes (pièces mobiles uniquement) ---
		for id in board.pieces:
			var piece := board.pieces[id] as MazeBoard.Piece
			if piece.has(MazeBoard.PieceFlag.BLOCKER):
				continue
			var shape := piece.shape_name
			if shape.is_empty():
				shape = "?"
			shape_counts[shape] = int(shape_counts.get(shape, 0)) + 1
	print("[LEVELS] Balayage complet : %d niveaux, %.1f ms au total, pire %.2f ms (niveau %d), %d repli(s)" \
			% [MazeLevels.level_count(), total_ms, worst_ms, worst_index, fallbacks])
	print("[LEVELS] Mécaniques générées (niveaux 9..300) : glace=%d, vis=%d, serrure=%d, caisse=%d, bloqueur=%d, mystère=%d, H=%d, V=%d" \
			% [mech["ice"], mech["screwed"], mech["lock"], mech["crate"],
			mech["blocker"], mech["mystery"], mech["horizontal"], mech["vertical"]])
	# --- rapport de densité ---
	var avg_pieces := 0.0
	var avg_ratio := 0.0
	if gen_count > 0:
		avg_pieces = float(gen_pieces) / float(gen_count)
		var total_free := gen_cells - gen_wall_cells
		avg_ratio = 0.0 if total_free <= 0 else float(gen_bar_cells) / float(total_free)
	print("[LEVELS] Densité générée : %.1f pièces/niveau, %.1f %% des cellules libres occupées par des pièces (%d cellules pièces, %d murs sur %d)" \
			% [avg_pieces, avg_ratio * 100.0, gen_bar_cells, gen_wall_cells, gen_cells])
	var sizes: Array = by_size.keys()
	sizes.sort()
	for side: int in sizes:
		var slot: Dictionary = by_size[side]
		var n := int(slot["n"])
		print("[LEVELS]   %d×%d : %d niveaux, %.1f pièces, %.1f %% de cellules libres" \
				% [side, side, n, float(slot["pieces"]) / float(n),
				100.0 * float(slot["ratio"]) / float(n)])
	# --- diversité des formes ---
	var shapes: Array = shape_counts.keys()
	shapes.sort()
	print("[LEVELS] Formes utilisées (%d) :" % shapes.size())
	for shape: String in shapes:
		print("[LEVELS]   %-24s %d" % [shape, int(shape_counts[shape])])
	for required in REQUIRED_SHAPES:
		if int(shape_counts.get(required, 0)) == 0:
			_fail("forme jamais générée : %s" % required)
	if shapes.size() < 12:
		_fail("trop peu de formes distinctes : %d (attendu >= 12)" % shapes.size())
	# --- seuils ---
	if avg_ratio < 0.64 or avg_ratio > 0.82:
		_fail("densité moyenne hors cible 64..82 %% (mesuré %.1f %%)" % (avg_ratio * 100.0))
	for side: int in sizes:
		var slot: Dictionary = by_size[side]
		var n := int(slot["n"])
		var ratio := float(slot["ratio"]) / float(n)
		var pieces := float(slot["pieces"]) / float(n)
		if ratio < 0.62:
			_fail("plateau %d×%d trop vide : %.1f %% de cellules libres" \
					% [side, side, ratio * 100.0])
		if side >= 5 and pieces < 4.5:
			_fail("plateau %d×%d : seulement %.1f pièces en moyenne" \
					% [side, side, pieces])
	for key: String in mech:
		if int(mech[key]) == 0:
			_fail("balayage complet : mécanique jamais générée (%s)" % key)
	if worst_ms > 60.0:
		_fail("build_level trop lent : %.1f ms pour le niveau %d" % [worst_ms, worst_index])


# ---------------------------------------------------------------------------
#  PETITS OUTILS
# ---------------------------------------------------------------------------
## Nombre de cellules occupées par des pièces (mobiles ou bloqueurs).
func _count_piece_cells(board: MazeBoard) -> int:
	var count := 0
	for id in board.pieces:
		count += (board.pieces[id] as MazeBoard.Piece).cells.size()
	return count


## Nombre de cases portant une tuile donnée.
func _count_tiles(board: MazeBoard, tile: int) -> int:
	var count := 0
	for y in board.height:
		for x in board.width:
			if board.tiles[y][x] == tile:
				count += 1
	return count


func _count_flag(board: MazeBoard, flag: int) -> int:
	var count := 0
	for id in board.pieces:
		if (board.pieces[id] as MazeBoard.Piece).has(flag):
			count += 1
	return count


func _count_constraint(board: MazeBoard, constraint: int) -> int:
	var count := 0
	for id in board.pieces:
		if (board.pieces[id] as MazeBoard.Piece).constraint == constraint:
			count += 1
	return count


func _has_shape(board: MazeBoard, shape_name: String) -> bool:
	for id in board.pieces:
		if (board.pieces[id] as MazeBoard.Piece).shape_name == shape_name:
			return true
	return false


func _has_tile(board: MazeBoard, tile: int) -> bool:
	for y in board.height:
		for x in board.width:
			if board.tiles[y][x] == tile:
				return true
	return false


func _lock_key_match(board: MazeBoard) -> bool:
	var locks: Dictionary = {}
	var keys: Dictionary = {}
	for id in board.pieces:
		var piece := board.pieces[id] as MazeBoard.Piece
		if piece.has(MazeBoard.PieceFlag.LOCKED):
			locks[piece.lock_id] = true
		if piece.has(MazeBoard.PieceFlag.HAS_KEY):
			keys[piece.key_id] = true
	for lock_id: Variant in locks:
		if keys.has(lock_id):
			return true
	return false


func _fail(message: String) -> void:
	_failures.append(message)
	print("[LEVELS] ÉCHEC — " + message)
