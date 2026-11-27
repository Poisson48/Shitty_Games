class_name MazeBoard
extends RefCounted
## ============================================================================
##  MazeBoard — modèle pur du plateau "Maze Escape" (aucun rendu, aucune scène).
## ============================================================================
##
##  RÈGLES DU JEU (réécrites intégralement pour Shitty Games) :
##   - le plateau est une grille de cellules ; certaines sont des MURS fixes,
##   - des PIÈCES colorées (polyominos de 1 à 9 cases) occupent la grille,
##   - on fait GLISSER une pièce dans une des 4 directions tant que le chemin
##     est libre ; une pièce qui s'engage dans une SORTIE de sa couleur sort du
##     plateau et disparaît,
##   - quand plus aucune pièce « à sortir » ne reste : le niveau est réussi.
##
##  MÉCANIQUES (noms retrouvés dans le dump décompilé, règles réécrites ici) :
##   - CONTRAINTE DE MOUVEMENT (GameMechanicType.MovementConstraint) :
##     NONE (les 4 directions), HORIZONTAL (gauche/droite seulement),
##     VERTICAL (haut/bas seulement) ; la contrainte appartient à la PIÈCE,
##   - VIS (Screws) : une pièce vissée ne bouge pas ; un tap dévisse une vis,
##   - GLACE (IceOnPiece) : une pièce gelée (ou une sortie gelée) est bloquée ;
##                un tap brise une couche de glace,
##   - SERRURE  : une pièce/sortie verrouillée exige sa CLÉ ; les clés sont
##                portées par d'autres pièces qui déverrouillent en sortant,
##   - CAISSE (Crate) : bloc destructible d'un tap (ou au marteau) qui encombre
##                une cellule,
##   - BLOQUEUR (BlockerPieces) : pièce fixe indestructible par glissement ;
##                elle n'a pas besoin d'être sortie pour gagner,
##   - MYSTÈRE  : pièce dont la couleur est cachée jusqu'au premier geste,
##   - GÉNÉRATEUR : case qui crée de nouvelles pièces tant qu'il n'est pas
##                épuisé,
##   - ASCENSEUR : deux cases liées ; y glisser une pièce la téléporte,
##   - REPEINTRE : case qui repeint la pièce qui la traverse.
##
##  BOOSTERS (enum PowerUpType du dump : Hammer = 0, Magnet = 1, Bomb = 2) :
##   - MARTEAU : brise une couche de glace / une vis, sinon détruit UNE CASE de
##               la pièce visée (une caisse se brise d'un coup),
##   - BOMBE   : détruit TOUTES les pièces de la même couleur que la cible,
##   - AIMANT  : sémantique non confirmée -> volontairement absent du modèle
##               (le contrôleur affiche un bouton désactivé + TODO).
##
##  Ce fichier ne dépend d'aucun autoload : il est testable en headless.
## ============================================================================

enum Tile { EMPTY, WALL, CRATE, GENERATOR, ELEVATOR, REPAINT }

## Contrainte de mouvement par pièce : valeurs et noms de l'enum du dump
## (SHE.Core.ScriptableObjects.MovementConstraint).
enum Constraint { NONE, HORIZONTAL, VERTICAL }

enum PieceFlag {
	ICE = 1,        # gelée : à briser d'un tap
	SCREWED = 2,    # vissée : à dévisser d'un tap
	LOCKED = 4,     # verrouillée : exige une clé de son lock_id
	BLOCKER = 8,    # pièce-bloqueur fixe (pas besoin de la sortir)
	MYSTERY = 16,   # couleur cachée jusqu'au premier geste
	HAS_KEY = 32,   # porte une clé (déverrouille en sortant)
}

signal piece_exited(piece_id: int)
signal piece_moved(piece_id: int, from: Vector2i, to: Vector2i)
signal board_changed()

# ---------------------------------------------------------------------------
#  STRUCTURES
# ---------------------------------------------------------------------------

## Une pièce : polyomino (cellules relatives normalisées), couleur, drapeaux.
class Piece:
	var id: int = -1
	var color: int = 0
	## Polyomino : offsets relatifs, boîte englobante normalisée en (0,0).
	var cells: Array[Vector2i] = []
	var pos: Vector2i = Vector2i.ZERO
	var flags: int = 0
	var key_id: int = -1
	var lock_id: int = -1
	var revealed: bool = true
	## Contrainte de mouvement (enum Constraint), NONE = les 4 directions.
	var constraint: int = Constraint.NONE
	## Couches de glace / vis restantes (0 = pas de glace / pas de vis).
	var ice_count: int = 0
	var screw_count: int = 0
	## Nom lisible de la forme d'origine ("Square_2", "L_Small"...), purement
	## informatif (rapport de test, pas utilisé par les règles).
	var shape_name: String = ""

	func duplicate_piece() -> Piece:
		var copy := Piece.new()
		copy.id = id
		copy.color = color
		copy.cells = cells.duplicate()
		copy.pos = pos
		copy.flags = flags
		copy.key_id = key_id
		copy.lock_id = lock_id
		copy.revealed = revealed
		copy.constraint = constraint
		copy.ice_count = ice_count
		copy.screw_count = screw_count
		copy.shape_name = shape_name
		return copy

	func has(flag: int) -> bool:
		return (flags & flag) != 0

	## Cellules absolues de la pièce.
	func world_cells() -> Array[Vector2i]:
		var result: Array[Vector2i] = []
		for offset in cells:
			result.append(pos + offset)
		return result

	## Boîte englobante du polyomino (largeur, hauteur).
	func extent() -> Vector2i:
		if cells.is_empty():
			return Vector2i.ONE
		var min_x := cells[0].x
		var max_x := cells[0].x
		var min_y := cells[0].y
		var max_y := cells[0].y
		for offset in cells:
			min_x = mini(min_x, offset.x)
			max_x = maxi(max_x, offset.x)
			min_y = mini(min_y, offset.y)
			max_y = maxi(max_y, offset.y)
		return Vector2i(max_x - min_x + 1, max_y - min_y + 1)

	## Directions autorisées pour cette pièce, dictées par sa CONTRAINTE :
	##   NONE       -> les 4 directions (glissement libre),
	##   HORIZONTAL -> gauche / droite seulement,
	##   VERTICAL   -> haut / bas seulement.
	func allowed_dirs() -> Array[Vector2i]:
		match constraint:
			Constraint.HORIZONTAL:
				return [Vector2i.LEFT, Vector2i.RIGHT]
			Constraint.VERTICAL:
				return [Vector2i.UP, Vector2i.DOWN]
		return [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

	## Vrai si la pièce est bridée sur un axe (bandeau de flèches visible).
	func is_constrained() -> bool:
		return constraint != Constraint.NONE


## Une sortie : porte dans un bord du plateau, d'une couleur, avec une largeur.
class Exit:
	var color: int = 0
	var side: int = 0          # 0=haut, 1=droite, 2=bas, 3=gauche
	var index: int = 0         # position le long du bord (colonne ou ligne)
	var width: int = 1         # largeur de la porte (1 ou 2 cellules)
	var frozen: bool = false   # gelée : à briser d'un tap
	var locked: bool = false   # verrouillée : exige une clé
	var lock_id: int = -1

	func is_usable() -> bool:
		return not frozen and not locked


## Un ascenseur : deux cases liées (id partagé).
class Elevator:
	var id: int = 0
	var a: Vector2i = Vector2i.ZERO
	var b: Vector2i = Vector2i.ZERO

	func other(cell: Vector2i) -> Vector2i:
		return b if cell == a else a


# ---------------------------------------------------------------------------
#  ÉTAT DU PLATEAU
# ---------------------------------------------------------------------------
var width: int = 7
var height: int = 7
var tiles: Array = []                 # [y][x] -> Tile
var pieces: Dictionary = {}           # id -> Piece
var exits: Array[Exit] = []
var elevators: Array[Elevator] = []
var repaint_targets: Dictionary = {}  # Vector2i -> couleur cible
var generator_queue: Dictionary = {}  # Vector2i -> Array[Dictionary]
var generator_left: Dictionary = {}   # Vector2i -> int

var moves: int = 0
var pieces_exited: int = 0
var total_pieces: int = 0
var next_piece_id: int = 1

# ---------------------------------------------------------------------------
#  CONSTRUCTION
# ---------------------------------------------------------------------------
func setup(w: int, h: int) -> void:
	width = w
	height = h
	tiles.clear()
	for y in height:
		var row: Array = []
		row.resize(width)
		row.fill(Tile.EMPTY)
		tiles.append(row)
	pieces.clear()
	exits.clear()
	elevators.clear()
	repaint_targets.clear()
	generator_queue.clear()
	generator_left.clear()
	moves = 0
	pieces_exited = 0
	total_pieces = 0
	next_piece_id = 1


func set_wall(x: int, y: int) -> void:
	if in_bounds(x, y):
		tiles[y][x] = Tile.WALL


func set_tile(x: int, y: int, tile: int) -> void:
	if in_bounds(x, y):
		tiles[y][x] = tile


func add_exit(exit: Exit) -> void:
	exits.append(exit)


func add_elevator(id: int, a: Vector2i, b: Vector2i) -> void:
	var elevator := Elevator.new()
	elevator.id = id
	elevator.a = a
	elevator.b = b
	elevators.append(elevator)
	set_tile(a.x, a.y, Tile.ELEVATOR)
	set_tile(b.x, b.y, Tile.ELEVATOR)


func set_repaint(cell: Vector2i, color: int) -> void:
	repaint_targets[cell] = color
	set_tile(cell.x, cell.y, Tile.REPAINT)


## Ajoute une pièce polyomino. `cells` en offsets relatifs (vide = une seule
## cellule). Les offsets sont normalisés (boîte englobante ramenée en (0,0)).
## `constraint` : Constraint.NONE / HORIZONTAL / VERTICAL.
func add_piece(color: int, pos: Vector2i, cells: Array[Vector2i] = [],
		flags: int = 0, key_id: int = -1, lock_id: int = -1,
		constraint: int = Constraint.NONE, shape_name: String = "") -> Piece:
	var piece := Piece.new()
	piece.id = next_piece_id
	next_piece_id += 1
	piece.color = color
	var shape: Array[Vector2i] = []
	if cells.is_empty():
		shape.append(Vector2i.ZERO)
	else:
		shape.assign(cells)
	var normalized := _normalize_cells(shape)
	# `pos` désigne la case de la boîte englobante en (0,0) après normalisation.
	var origin := _cells_origin(shape)
	piece.pos = pos + origin
	piece.cells = normalized
	piece.flags = flags
	piece.key_id = key_id
	piece.lock_id = lock_id
	piece.revealed = not piece.has(PieceFlag.MYSTERY)
	piece.constraint = constraint
	piece.shape_name = shape_name
	if piece.has(PieceFlag.ICE):
		piece.ice_count = 1
	if piece.has(PieceFlag.SCREWED):
		piece.screw_count = 1
	pieces[piece.id] = piece
	total_pieces += 1
	return piece


## Boîte englobante minimale d'un ensemble d'offsets.
static func _cells_origin(cells: Array[Vector2i]) -> Vector2i:
	if cells.is_empty():
		return Vector2i.ZERO
	var origin: Vector2i = cells[0]
	for offset in cells:
		origin.x = mini(origin.x, offset.x)
		origin.y = mini(origin.y, offset.y)
	return origin


## Offsets recopiés avec leur boîte englobante ramenée en (0,0).
static func _normalize_cells(cells: Array[Vector2i]) -> Array[Vector2i]:
	var origin := _cells_origin(cells)
	var result: Array[Vector2i] = []
	for offset in cells:
		result.append(offset - origin)
	return result


## Ajoute un générateur qui crée `count` pièces (une par case libre adjacente).
## Accepte un Array non typé (copié en interne) pour rester simple à appeler.
## Une file vide ne bloque pas la victoire (sinon le niveau serait invincible).
func add_generator(cell: Vector2i, count: int, queue: Array) -> void:
	var copied: Array[Dictionary] = []
	for entry in queue:
		if entry is Dictionary:
			copied.append((entry as Dictionary).duplicate(true))
	generator_queue[cell] = copied
	generator_left[cell] = count if not copied.is_empty() else 0
	set_tile(cell.x, cell.y, Tile.GENERATOR)


# ---------------------------------------------------------------------------
#  GÉOMÉTRIE
# ---------------------------------------------------------------------------
func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < width and y < height


func piece_at(x: int, y: int) -> int:
	for id in pieces:
		var piece: Piece = pieces[id]
		for offset in piece.cells:
			if piece.pos.x + offset.x == x and piece.pos.y + offset.y == y:
				return id
	return -1


## Cellule libre pour glisser une pièce `except_id` ?
func is_free(x: int, y: int, except_id: int = -1) -> bool:
	if not in_bounds(x, y):
		return false
	if tiles[y][x] == Tile.WALL or tiles[y][x] == Tile.CRATE:
		return false
	var occupant := piece_at(x, y)
	return occupant == -1 or occupant == except_id


## Sortie couvrant la cellule de bord `border` qu'on franchit en allant dans
## `dir` (la cellule franchie est la cellule de bord, encore dans la grille).
func exit_covering(dir: Vector2i, border: Vector2i) -> Exit:
	for exit in exits:
		match exit.side:
			0:
				if dir == Vector2i.UP and border.y == 0 \
						and border.x >= exit.index and border.x < exit.index + exit.width:
					return exit
			1:
				if dir == Vector2i.RIGHT and border.x == width - 1 \
						and border.y >= exit.index and border.y < exit.index + exit.width:
					return exit
			2:
				if dir == Vector2i.DOWN and border.y == height - 1 \
						and border.x >= exit.index and border.x < exit.index + exit.width:
					return exit
			3:
				if dir == Vector2i.LEFT and border.x == 0 \
						and border.y >= exit.index and border.y < exit.index + exit.width:
					return exit
	return null


# ---------------------------------------------------------------------------
#  MOUVEMENT
# ---------------------------------------------------------------------------
## Sonde le glissement d'une pièce dans une direction.
## Retourne [distance_à_parcourir, sortie_engagée_ou_null].
##  - si une sortie est engagée : distance = pas jusqu'à la porte, et la pièce
##    quitte le plateau en appliquant ce coup,
##  - sinon : distance maximale avant obstacle (0 = pièce bloquée).
func slide_probe(piece: Piece, dir: Vector2i) -> Array:
	if piece.has(PieceFlag.BLOCKER) or piece.has(PieceFlag.ICE) \
			or piece.has(PieceFlag.SCREWED) or piece.has(PieceFlag.LOCKED):
		return [0, null]
	# CONTRAINTE DE MOUVEMENT PAR PIÈCE : une pièce HORIZONTAL ne glisse que
	# gauche/droite, une VERTICAL que haut/bas, une NONE dans les 4 directions.
	var allowed := piece.allowed_dirs()
	if not allowed.has(dir):
		return [0, null]

	var distance := 0
	var current := piece.pos
	while true:
		var next := current + dir
		var crossing: Exit = null
		var outside_invalid := false

		# 1) Les cases qui franchissent le bord doivent TOUTES passer par une
		#    porte de la couleur de la pièce (et une seule porte).
		for offset in piece.cells:
			var target := next + offset
			if in_bounds(target.x, target.y):
				continue
			var border := current + offset
			var exit := exit_covering(dir, border)
			if exit == null or exit.color != piece.color or not exit.is_usable():
				outside_invalid = true
				break
			if crossing == null:
				crossing = exit
			elif crossing != exit:
				outside_invalid = true
				break

		# 2) Sortie engagée : la largeur de la pièce doit tenir dans la porte.
		#    Les cases encore sur le plateau n'ont plus à être libres : la
		#    pièce est déjà dans l'embrasure et quitte le plateau (un polyomino
		#    creux comme un L dégage des cases qui n'étaient pas les siennes).
		if not outside_invalid and crossing != null:
			if not _piece_fits_exit(piece, crossing):
				return [distance, null]
			return [distance + 1, crossing]

		# 3) Sinon glissement normal : tout doit être libre.
		var blocked := outside_invalid
		if not blocked:
			for offset in piece.cells:
				var target := next + offset
				if not in_bounds(target.x, target.y) \
						or not is_free(target.x, target.y, piece.id):
					blocked = true
					break
		if blocked:
			return [distance, null]

		distance += 1
		current = next
	return [distance, null]


## La largeur de la pièce (perpendiculaire au glissement) doit tenir dans la
## porte : une pièce de 2 cases de large ne passe pas par une porte d'1 case.
func _piece_fits_exit(piece: Piece, exit: Exit) -> bool:
	var door_on_horizontal_edge := exit.side == 0 or exit.side == 2
	for offset in piece.cells:
		var coord := (piece.pos.x + offset.x) if door_on_horizontal_edge \
				else (piece.pos.y + offset.y)
		if coord < exit.index or coord >= exit.index + exit.width:
			return false
	return true


## Glisse la pièce de `distance` cellules. Gère mystère, repeinture, ascenseur.
## La distance est bornée : la pièce ne peut pas finir hors grille ici (un
## franchissement de bord se conclut par exit_piece()).
func move_piece(piece: Piece, dir: Vector2i, distance: int) -> bool:
	if distance <= 0:
		return false
	# Contrainte défensive : même un appel direct ne peut pas faire glisser une
	# pièce dans une direction que sa contrainte interdit.
	if not piece.allowed_dirs().has(dir):
		return false
	var steps := distance
	while steps > 0 and not _can_stand(piece, piece.pos + dir * steps):
		steps -= 1
	if steps <= 0:
		return false
	var from := piece.pos
	piece.pos = from + dir * steps
	moves += 1
	if piece.has(PieceFlag.MYSTERY) and not piece.revealed:
		piece.revealed = true
	_apply_repaint(piece)
	_apply_elevator(piece)
	piece_moved.emit(piece.id, from, piece.pos)
	board_changed.emit()
	return true


## Retire la pièce du plateau (sortie réussie) et gère les clés.
func exit_piece(piece: Piece) -> void:
	if piece.has(PieceFlag.HAS_KEY):
		_unlock_with_key(piece.key_id)
	pieces.erase(piece.id)
	pieces_exited += 1
	piece_exited.emit(piece.id)
	board_changed.emit()


func _unlock_with_key(key_id: int) -> void:
	# Une clé ouvre TOUTES les cibles de son identifiant (pièces et ports).
	for id in pieces:
		var piece: Piece = pieces[id]
		if piece.has(PieceFlag.LOCKED) and piece.lock_id == key_id:
			piece.flags &= ~PieceFlag.LOCKED
	for exit in exits:
		if exit.locked and exit.lock_id == key_id:
			exit.locked = false


func _apply_repaint(piece: Piece) -> void:
	for offset in piece.cells:
		var cell := piece.pos + offset
		if repaint_targets.has(cell):
			piece.color = int(repaint_targets[cell])


func _apply_elevator(piece: Piece) -> void:
	for offset in piece.cells:
		var cell := piece.pos + offset
		for elevator in elevators:
			if cell == elevator.a or cell == elevator.b:
				var destination := elevator.other(cell)
				var new_pos := piece.pos + (destination - cell)
				if _can_stand(piece, new_pos):
					piece.pos = new_pos
				return  # une seule téléportation par mouvement (anti-boucle)


func _can_stand(piece: Piece, at: Vector2i) -> bool:
	for offset in piece.cells:
		var cell := at + offset
		if not is_free(cell.x, cell.y, piece.id):
			return false
	return true


# ---------------------------------------------------------------------------
#  INTERACTIONS "TAP" (vis, glace, mystère, caisses)
# ---------------------------------------------------------------------------
## Tap sur une pièce : brise une couche de glace, retire une vis, révèle le
## mystère. La glace et les vis sont COMPTÉES (comme iceCount/Screws du dump) :
## une pièce peut demander plusieurs taps.
func tap_piece(piece: Piece) -> bool:
	if piece.has(PieceFlag.ICE):
		piece.ice_count = maxi(0, piece.ice_count - 1)
		if piece.ice_count <= 0:
			piece.flags &= ~PieceFlag.ICE
		board_changed.emit()
		return true
	if piece.has(PieceFlag.SCREWED):
		piece.screw_count = maxi(0, piece.screw_count - 1)
		if piece.screw_count <= 0:
			piece.flags &= ~PieceFlag.SCREWED
		board_changed.emit()
		return true
	if piece.has(PieceFlag.MYSTERY) and not piece.revealed:
		piece.revealed = true
		board_changed.emit()
		return true
	return false


## Tap sur une sortie gelée : brise la glace.
func tap_exit(exit: Exit) -> bool:
	if exit.frozen:
		exit.frozen = false
		board_changed.emit()
		return true
	return false


## Tap sur une caisse : la détruit.
func tap_crate(x: int, y: int) -> bool:
	if in_bounds(x, y) and tiles[y][x] == Tile.CRATE:
		tiles[y][x] = Tile.EMPTY
		board_changed.emit()
		return true
	return false


# ---------------------------------------------------------------------------
#  POWER-UPS
# ---------------------------------------------------------------------------
## MARTEAU (PowerUpType.Hammer) : brise la glace / la vis visée, sinon détruit
## UNE CASE de la pièce ciblée (infobulle décompilée : « détruit une case de
## pièce ciblée »). Une caisse se brise d'un coup ; une pièce d'une seule case
## disparaît donc entièrement.
func power_hammer(x: int, y: int) -> bool:
	if not in_bounds(x, y):
		return false
	var id := piece_at(x, y)
	if id < 0:
		return tap_crate(x, y)
	var piece: Piece = pieces[id]
	# Glace / vis : le marteau fait le travail d'un tap (une couche à la fois).
	if piece.has(PieceFlag.ICE) or piece.has(PieceFlag.SCREWED):
		return tap_piece(piece)
	# Retire la case visée du polyomino (les autres cases restent solidaires).
	var kept: Array[Vector2i] = []
	for offset in piece.cells:
		if x == piece.pos.x + offset.x and y == piece.pos.y + offset.y:
			continue
		kept.append(offset)
	if kept.size() == piece.cells.size():
		return false
	if kept.is_empty():
		_destroy_piece(piece)
		board_changed.emit()
		return true
	# Re-normalisation : les cases absolues ne bougent pas, seule l'origine du
	# polyomino se décale (la pièce reste UN seul bloc rigide).
	var origin := _cells_origin(kept)
	piece.pos = piece.pos + origin
	piece.cells = _normalize_cells(kept)
	board_changed.emit()
	return true


## BOMBE (PowerUpType.Bomb) : détruit TOUTES les pièces de la même couleur que
## la cible (ElementColor), partout sur le plateau. Retourne le nombre de
## pièces détruites.
func power_bomb(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return 0
	var target_id := piece_at(x, y)
	if target_id < 0:
		return 0
	var color: int = (pieces[target_id] as Piece).color
	var doomed: Array[int] = []
	for id in pieces:
		if (pieces[id] as Piece).color == color:
			doomed.append(id)
	doomed.sort()
	var destroyed := 0
	for id: int in doomed:
		if not pieces.has(id):
			continue
		_destroy_piece(pieces[id] as Piece)
		destroyed += 1
	if destroyed > 0:
		board_changed.emit()
	return destroyed


## Retire une pièce du plateau (destruction par booster).
## Une clé détruite consomme son déverrouillage : sans cela la serrure
## resterait fermée pour toujours et le niveau deviendrait invaincable.
func _destroy_piece(piece: Piece) -> void:
	if piece.has(PieceFlag.HAS_KEY):
		_unlock_with_key(piece.key_id)
	pieces.erase(piece.id)
	if not piece.has(PieceFlag.BLOCKER):
		pieces_exited += 1
	piece_exited.emit(piece.id)


# ---------------------------------------------------------------------------
#  GÉNÉRATEURS
# ---------------------------------------------------------------------------
## Fait naître une pièce de chaque générateur prêt (case libre adjacente).
func spawn_from_generators() -> int:
	var spawned := 0
	var cells := generator_left.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else a.x < b.x)
	for cell: Vector2i in cells:
		if int(generator_left.get(cell, 0)) <= 0:
			continue
		var queue: Array = generator_queue.get(cell, [])
		if queue.is_empty():
			continue
		for dir: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var target := cell + dir
			if not in_bounds(target.x, target.y):
				continue
			var info: Dictionary = queue[0]
			var shape: Array[Vector2i] = []
			for offset in info.get("cells", []):
				shape.append(offset)
			# Toutes les cellules de la forme doivent tenir et être libres.
			var shape_ok := true
			for offset in shape:
				var sx := target.x + offset.x
				var sy := target.y + offset.y
				if not in_bounds(sx, sy) or not is_free(sx, sy):
					shape_ok = false
					break
			if not shape_ok:
				continue
			queue.pop_front()
			add_piece(int(info.get("color", 0)), target, shape,
					int(info.get("flags", 0)), int(info.get("key_id", -1)),
					int(info.get("lock_id", -1)))
			generator_left[cell] = int(generator_left[cell]) - 1
			spawned += 1
			break
	if spawned > 0:
		board_changed.emit()
	return spawned


# ---------------------------------------------------------------------------
#  ÉTAT DE JEU
# ---------------------------------------------------------------------------
## Vrai si toutes les pièces « à sortir » ont disparu (les bloqueurs restants
## et les générateurs vides n'empêchent pas la victoire).
func is_won() -> bool:
	for id in pieces:
		if not (pieces[id] as Piece).has(PieceFlag.BLOCKER):
			return false
	for cell: Vector2i in generator_left.keys():
		if int(generator_left[cell]) > 0:
			return false
	return true


## Aucun progrès possible ? (un tap peut encore débloquer => pas mortel).
func is_deadlocked() -> bool:
	if is_won():
		return false
	for id in pieces:
		var piece: Piece = pieces[id]
		if piece.has(PieceFlag.BLOCKER):
			continue
		if piece.has(PieceFlag.ICE) or piece.has(PieceFlag.SCREWED):
			return false
		for dir: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var probe := slide_probe(piece, dir)
			if int(probe[0]) > 0:
				return false
	for cell: Vector2i in generator_left.keys():
		if int(generator_left[cell]) > 0:
			return false
	return true


## Pièces restantes à sortir (hors bloqueurs).
func remaining_pieces() -> int:
	var count := 0
	for id in pieces:
		if not (pieces[id] as Piece).has(PieceFlag.BLOCKER):
			count += 1
	return count


# ---------------------------------------------------------------------------
#  CLONAGE (solveur)
# ---------------------------------------------------------------------------
func clone() -> MazeBoard:
	var copy := MazeBoard.new()
	copy.setup(width, height)
	for y in height:
		for x in width:
			copy.tiles[y][x] = tiles[y][x]
	var ids := pieces.keys()
	ids.sort()
	for id in ids:
		var piece: Piece = pieces[id]
		copy.pieces[id] = piece.duplicate_piece()
	for exit in exits:
		var exit_copy := Exit.new()
		exit_copy.color = exit.color
		exit_copy.side = exit.side
		exit_copy.index = exit.index
		exit_copy.width = exit.width
		exit_copy.frozen = exit.frozen
		exit_copy.locked = exit.locked
		exit_copy.lock_id = exit.lock_id
		copy.exits.append(exit_copy)
	for elevator in elevators:
		var elevator_copy := Elevator.new()
		elevator_copy.id = elevator.id
		elevator_copy.a = elevator.a
		elevator_copy.b = elevator.b
		copy.elevators.append(elevator_copy)
	copy.repaint_targets = repaint_targets.duplicate()
	copy.generator_queue = generator_queue.duplicate(true)
	copy.generator_left = generator_left.duplicate()
	copy.moves = moves
	copy.pieces_exited = pieces_exited
	copy.total_pieces = total_pieces
	copy.next_piece_id = next_piece_id
	return copy


## Retrouve la sortie équivalente de CE plateau (même bord et même index).
func _find_exit_like(other: Exit) -> Exit:
	for exit in exits:
		if exit.side == other.side and exit.index == other.index:
			return exit
	return null


## Empreinte d'état compacte (pièces triées + caisses + ports consommés).
func state_key() -> String:
	var parts: Array[String] = []
	var ids := pieces.keys()
	ids.sort()
	for id in ids:
		var piece: Piece = pieces[id]
		var cell_parts: Array[String] = []
		for cell in piece.world_cells():
			cell_parts.append("%d,%d" % [cell.x, cell.y])
		cell_parts.sort()
		# Note : piece.revealed est un booléen — %d refuse les booléens,
		# on l'encode en entier. La contrainte, la glace et les vis font
		# partie de l'état : sans elles le solveur fusionnerait des états
		# pourtant différents (une pièce dégelée ne bouge pas comme une autre).
		parts.append("%d|%d|%d|%d|%d|%d|%d;%s" % [
			id, piece.color, piece.flags, piece.constraint,
			piece.ice_count, piece.screw_count,
			1 if piece.revealed else 0, ";".join(cell_parts)])
	# Caisses détruites et ports consommés font partie de l'état : sans eux le
	# solveur fusionnerait des états différents et élaguerait des solutions.
	var crates: Array[String] = []
	for y in height:
		for x in width:
			if tiles[y][x] == Tile.CRATE:
				crates.append("%d,%d" % [x, y])
	crates.sort()
	var exit_parts: Array[String] = []
	for exit in exits:
		exit_parts.append("%d|%d|%d|%d|%d" % [
			exit.side, exit.index, 1 if exit.frozen else 0,
			1 if exit.locked else 0, exit.color])
	return "%s#%s#%s" % [";".join(parts), ";".join(crates), ";".join(exit_parts)]
