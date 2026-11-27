class_name MazeSolver
extends RefCounted
## ============================================================================
##  MazeSolver — solveur de niveaux "Maze Escape" (logique pure).
## ============================================================================
##
##  Deux usages :
##   1. INDICE : retrouver un premier coup utile quand le joueur hésite,
##   2. VÉRIFICATION : confirmer qu'un niveau (notamment ceux avec pièces
##      gelées/vissées) reste résolvable.
##
##  Les taps (glace, vis) sont considérés gratuits : le solveur les pré-casse
##  sur son clone, comme le joueur pourrait le faire. Les serrures gardent
##  leur sémantique réelle : la clé doit sortir avant que la pièce bouge.
##
##  Stratégie : BFS pour l'indice (premier coup d'une solution), DFS avec
##  empreintes d'états et budget de nœuds pour la résolution complète.
## ============================================================================

const NODE_BUDGET := 40_000
const MAX_DEPTH := 48
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]


## Cherche une suite de coups qui vide le plateau (hors bloqueurs).
## Retourne [{id, dir, dist, exit:bool}] ou [] si rien trouvé dans le budget.
func solve(board: MazeBoard) -> Array:
	var start := _prepare(board)
	var visited := {}
	var nodes := 0
	var stack: Array = [{"board": start, "moves": [], "depth": 0}]

	while not stack.is_empty():
		var frame: Dictionary = stack.pop_back()
		var current: MazeBoard = frame["board"]
		var moves: Array = frame["moves"]
		var depth: int = frame["depth"]

		if current.is_won():
			return moves
		if depth >= MAX_DEPTH:
			continue

		var key := current.state_key()
		if visited.has(key):
			continue
		visited[key] = true

		nodes += 1
		if nodes > NODE_BUDGET:
			return []

		var candidates := _legal_moves(current)
		# Pile LIFO : on empile les coups "sortie" en DERNIER pour qu'ils
		# soient dépilés en premier (solutions courtes trouvées vite).
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return bool(b["exit"]) and not bool(a["exit"]))
		for move: Dictionary in candidates:
			var next: MazeBoard = current.clone()
			_apply_move(next, move)
			var next_moves := moves.duplicate()
			next_moves.append(move)
			stack.append({"board": next, "moves": next_moves, "depth": depth + 1})
	return []


## Premier coup d'une solution (indice), ou {} si le budget est épuisé.
## Réutilise le DFS borné de solve() : un BFS garde toute la file en mémoire
## (des dizaines de milliers de clones de plateau) et faisait exploser le
## temps de calcul ; le DFS ne garde que la pile active.
func find_hint(board: MazeBoard) -> Dictionary:
	var start := _prepare(board)
	# Priorité absolue : un coup qui sort immédiatement une pièce.
	for move: Dictionary in _legal_moves(start):
		if bool(move["exit"]):
			return move
	var solution := solve(start)
	if solution.is_empty():
		return {}
	return solution[0]


# ---------------------------------------------------------------------------
#  INTERNE
# ---------------------------------------------------------------------------
## Clone "jouable" : glace et vis pré-cassées (un tap est gratuit pour le
##  solveur comme pour le joueur).
func _prepare(board: MazeBoard) -> MazeBoard:
	var start := board.clone()
	var ids := start.pieces.keys()
	ids.sort()
	for id in ids:
		var piece: MazeBoard.Piece = start.pieces[id]
		piece.flags &= ~(MazeBoard.PieceFlag.ICE | MazeBoard.PieceFlag.SCREWED)
		if piece.has(MazeBoard.PieceFlag.MYSTERY) and not piece.revealed:
			piece.revealed = true
	# Les sorties gelées se dégèlent aussi d'un tap : gratuites pour le solveur.
	for exit in start.exits:
		exit.frozen = false
	# Les caisses se brisent d'un tap (gratuit) : le solveur les retire pour
	# ne pas déclarer insoluble un niveau où une caisse barre le passage.
	for y in start.height:
		for x in start.width:
			if start.tiles[y][x] == MazeBoard.Tile.CRATE:
				start.tiles[y][x] = MazeBoard.Tile.EMPTY
	return start


## Applique un coup sur un clone : glisse, puis sort la pièce si demandé.
func _apply_move(board: MazeBoard, move: Dictionary) -> void:
	var piece: MazeBoard.Piece = board.pieces.get(int(move["id"]))
	if piece == null:
		return
	board.move_piece(piece, move["dir"], int(move["dist"]))
	if bool(move["exit"]):
		board.exit_piece(piece)
	board.spawn_from_generators()


## Tous les coups légaux d'un plateau.
## Le joueur peut s'arrêter à n'importe quelle distance de glissement : le
## solveur explore donc tous les paliers (1..distance), plus le franchissement
## de sortie quand une porte est engagée.
func _legal_moves(board: MazeBoard) -> Array:
	var moves: Array = []
	var ids := board.pieces.keys()
	ids.sort()
	for id in ids:
		var piece: MazeBoard.Piece = board.pieces[id]
		if piece.has(MazeBoard.PieceFlag.BLOCKER) \
				or piece.has(MazeBoard.PieceFlag.ICE) \
				or piece.has(MazeBoard.PieceFlag.SCREWED) \
				or piece.has(MazeBoard.PieceFlag.LOCKED):
			continue
		for dir: Vector2i in DIRS:
			var probe := board.slide_probe(piece, dir)
			var distance: int = probe[0]
			var engaged: MazeBoard.Exit = probe[1]
			if distance <= 0:
				continue
			if engaged != null:
				moves.append({"id": id, "dir": dir, "dist": distance, "exit": true})
			else:
				for step in range(1, distance + 1):
					moves.append({"id": id, "dir": dir, "dist": step, "exit": false})
	return moves
