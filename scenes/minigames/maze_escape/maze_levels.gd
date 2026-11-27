class_name MazeLevels
extends RefCounted
## ============================================================================
##  MazeLevels — bibliothèque des 300 niveaux de "Maze Escape".
## ============================================================================
##  GENRE : puzzle de glissement de POLYOMINOS colorés vers des ports.
##   - une pièce est un polyomino rigide (1 case, barre, carré 2×2, L, T, Z,
##     U, boîtes 3×2 / 2×3 / 4×2...) ; ses formes reprennent les noms de
##     l'énumération PieceShape du jeu d'origine (dump décompilé) :
##     Square_1/2/3, Bar_2/3, L_Small/Large/Extra_Large/XXL (et inversées),
##     T_Small/T_Large, Cross, Z_Small (et inversée), U_Small,
##     Box_3x2, Box_4x2, Box_4x3, Box_2x5.
##   - chaque couleur possède au moins un PORT sur un bord. Un port couvre
##     `width` cases de bord et son `index` est la COLONNE (bords haut/bas) ou
##     la LIGNE (bords gauche/droite) de départ.
##   - une pièce sort par un port de sa couleur si TOUTES ses cases tiennent
##     dans la largeur du port (règle de largeur suffisante) ; les grandes
##     pièces demandent donc des ports plus larges.
##   - la contrainte de mouvement (MovementConstraint) est portée par la
##     pièce : NONE = 4 directions, HORIZONTAL = gauche/droite, VERTICAL =
##     haut/bas.
##
##  RÔLE :
##   - 8 tutoriels faits main (index 0..7) qui introduisent dans l'ordre :
##     glissement libre + port, polyomino (carré/L), contrainte horizontale,
##     contrainte verticale, glace, vis, serrure + clé, caisse,
##   - 292 niveaux générés (index 8..299), déterministes (graine
##     index * 7919 + 424242), plateaux denses et de plus en plus grands
##     (5×5 -> 10×10), avec des contraintes de mouvement sur une minorité de
##     pièces et des mécaniques de plus en plus présentes.
##
##  SOLVABILITÉ GARANTIE PAR CONSTRUCTION INVERSE (aucun solveur pendant la
##  génération, donc build_level reste rapide) :
##   - les pièces sont posées dans un port, puis glissées de k cases vers
##     l'intérieur ; on exige que TOUTES les cases traversées (poignée de
##     sortie incluse) soient libres : pas de mur, pas de caisse, pas de
##     pièce déjà posée ;
##   - les pièces sont EMPILÉES dans un même port : la première posée est la
##     plus profonde, les suivantes se collent côté sortie. La plus proche du
##     bord sort la première ;
##   - la solution est l'ordre INVERSE des placements : la dernière pièce
##     posée sort la première, chacune refaisant son trajet à l'envers puis
##     franchissant son port (distance = k + 1 pas) ;
##   - la contrainte d'une pièce est TOUJOURS compatible avec son axe de
##     sortie (HORIZONTAL pour un port gauche/droite, VERTICAL pour un port
##     haut/bas), sinon la solution serait invalide ;
##   - un porteur de clé est toujours posé APRÈS la pièce verrouillée de même
##     lock_id : il sort donc avant elle et la déverrouille ;
##   - la solution complète est REJOUÉE sur un clone (slide_probe stricte à
##     chaque coup + exit_piece) et doit aboutir à is_won() ; sinon la
##     génération retente avec une graine d'essai différente.
##
##  DENSITÉ : les niveaux générés visent ~65-80 % des cases libres (hors
##  murs) occupées par des pièces. Le complément est assuré par des murs
##  (Maze) et, au besoin, par des bloqueurs fixes (BlockerPieces), deux
##  mécaniques réelles du jeu d'origine.
##
##  Les taps (glace, vis, mystère, caisse) sont gratuits : le rejeu les brise
##  d'avance, exactement comme le fait le solveur.
##
##  Aucun asset externe, aucun autoload : testable en headless.
## ============================================================================

const LEVEL_COUNT := 300

## Nombre de tentatives de génération avant le niveau de secours.
const GENERATION_ATTEMPTS := 8

## Largeur maximale d'un port (les plus grandes pièces demandent 3 cases).
const MAX_PORT_WIDTH := 3

## Bornes de densité acceptées pour un niveau généré (cases libres, hors
## murs, occupées par des pièces : mobiles ou bloqueurs).
const MIN_DENSITY := 0.54
const MAX_DENSITY := 0.85

const TUTORIAL_SUBTITLES: Array[String] = [
	"GLISSEMENT LIBRE",
	"POLYOMINOS",
	"CONTRAINTE HORIZONTALE",
	"CONTRAINTE VERTICALE",
	"GLACE",
	"VIS",
	"SERRURE ET CLÉ",
	"CAISSE",
]

const TUTORIAL_TEXTS: Array[String] = [
	"Chaque pièce glisse dans les 4 directions. Fais-la sortir par un port de sa couleur : le port doit être aligné avec la pièce.",
	"Les pièces sont des polyominos : un carré 2×2 demande un port de 2 cases de large, un L se glisse par un port de 2 cases.",
	"Cette pièce est bridée : le bandeau de flèches gauche/droite indique qu'elle ne glisse QUE horizontalement.",
	"Cette pièce est bridée : le bandeau de flèches haut/bas indique qu'elle ne glisse QUE verticalement.",
	"La pièce gelée est bloquée : tape dessus pour briser chaque couche de glace (le compteur indique les couches restantes).",
	"La pièce vissée est figée : tape dessus pour retirer la vis, puis glisse-la jusqu'à son port.",
	"La pièce verrouillée ne bouge pas : fais d'abord sortir la pièce qui porte la clé de même couleur de serrure.",
	"Une caisse barre la route : tape dessus pour la briser, puis dégage la voie.",
]

const GENERATED_SUBTITLES: Array[String] = [
	"EMBOUTEILLAGE", "PORTE LARGE", "COULOIR LATÉRAL", "CARREFOUR BLOQUÉ",
	"TRAVERSÉE", "VERROU NORD", "SAS OUVERT", "GLISSIÈRE",
	"QUAI DE CHARGEMENT", "AIRE DE REPOS", "SENS UNIQUE", "BARRIÈRE",
	"CONVOI", "PASSAGE CLOS", "TAMPON", "ENTONNOIR",
	"DÉFILÉ", "GARAGE", "PORTIQUE", "LIGNE DROITE",
	"COLONNE CREUSE", "TERMINUS", "DÉBLOCAGE", "CUL-DE-SAC",
	"PIÈGE À RETARDEMENT", "GOULOT", "TUNNEL", "SORTIE OBLIQUE",
]

## Longueur de la solution (par_moves) mémorisée par index.
static var _par_cache: Dictionary = {}

## Catalogue des formes : [{"name": String, "cells": Array[Vector2i]}].
static var _shape_defs: Array[Dictionary] = []

## Variantes orientées (rotations dédupliquées) : [{"name", "cells", "weight",
## "w", "h", "count"}]. Construites une seule fois.
static var _shape_variants: Array[Dictionary] = []
static var _shapes_ready := false

## Cache des variantes compatibles par (bord, largeur, hauteur) : évite de
## refiltrer les 90 rotations à chaque tentative de pose.
static var _variant_pools: Dictionary = {}


# ---------------------------------------------------------------------------
#  API PUBLIQUE
# ---------------------------------------------------------------------------
static func level_count() -> int:
	return LEVEL_COUNT


## Construit le plateau complet du niveau `index` (0-based, déterministe).
static func build_level(index: int) -> MazeBoard:
	var data := _construct(index)
	return data["board"] as MazeBoard


## Nom français du niveau, ex. "NIVEAU 3 — CONTRAINTE HORIZONTALE".
static func level_name(index: int) -> String:
	var idx := clampi(index, 0, LEVEL_COUNT - 1)
	if idx < TUTORIAL_SUBTITLES.size():
		return "NIVEAU %d — %s" % [idx + 1, TUTORIAL_SUBTITLES[idx]]
	var subtitle: String = GENERATED_SUBTITLES[(idx * 7 + 3) % GENERATED_SUBTITLES.size()]
	return "NIVEAU %d — %s" % [idx + 1, subtitle]


## Longueur (en coups de glissement) de la solution construite, >= 1.
static func par_moves(index: int) -> int:
	var idx := clampi(index, 0, LEVEL_COUNT - 1)
	if _par_cache.has(idx):
		return int(_par_cache[idx])
	var data := _construct(idx)
	return int(data["par"])


## Trois seuils de score strictement croissants.
static func star_thresholds(index: int) -> PackedInt32Array:
	var par := par_moves(index)
	var t1 := 300 + par * 60
	var t2 := t1 + 400 + par * 40
	var t3 := t2 + 500 + par * 40
	return PackedInt32Array([t1, t2, t3])


## Aide courte en français pour les 8 premiers niveaux, "" ensuite.
static func tutorial_text(index: int) -> String:
	if index >= 0 and index < TUTORIAL_TEXTS.size():
		return TUTORIAL_TEXTS[index]
	return ""


## Bande de difficulté 0..3 (0 = tutoriel/facile, 3 = expert).
static func difficulty_band(index: int) -> int:
	var idx := clampi(index, 0, LEVEL_COUNT - 1)
	if idx < 8:
		return 0
	var t := float(idx - 8) / 291.0
	if t < 0.25:
		return 0
	if t < 0.55:
		return 1
	if t < 0.80:
		return 2
	return 3


# ---------------------------------------------------------------------------
#  CATALOGUE DES FORMES (noms de l'enum PieceShape du dump)
# ---------------------------------------------------------------------------
## Construit la liste des formes de base, normalisées en (0,0).
static func _build_shapes() -> Array[Dictionary]:
	var shapes: Array[Dictionary] = []
	_add_def(shapes, "Square_1", [Vector2i(0, 0)])
	_add_def(shapes, "Square_2", [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)])
	_add_def(shapes, "Square_3", [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
		Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1),
		Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)])
	_add_def(shapes, "Bar_2", [Vector2i(0, 0), Vector2i(1, 0)])
	_add_def(shapes, "Bar_3", [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)])
	# --- L : petit (3 cases), large (4), extra-large (5), XXL (6) + inversés.
	_add_def(shapes, "L_Small", [
		Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)])
	_add_def(shapes, "L_Small_Inverted", [
		Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)])
	_add_def(shapes, "L_Large", [
		Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2)])
	_add_def(shapes, "L_Large_Inverted", [
		Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(0, 2)])
	_add_def(shapes, "L_Extra_Large", [
		Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3),
		Vector2i(1, 3)])
	_add_def(shapes, "L_Extra_Large_Inverted", [
		Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3),
		Vector2i(0, 3)])
	_add_def(shapes, "L_XXL", [
		Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3),
		Vector2i(1, 3), Vector2i(2, 3)])
	_add_def(shapes, "L_XXL_Inverted", [
		Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2), Vector2i(2, 3),
		Vector2i(1, 3), Vector2i(0, 3)])
	# --- T : petit (4 cases), large (5 cases).
	_add_def(shapes, "T_Small", [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)])
	_add_def(shapes, "T_Large", [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1),
		Vector2i(1, 2)])
	# --- Croix (5 cases, 3×3) ; la croix a une largeur de 3 cases.
	_add_def(shapes, "Cross", [
		Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1),
		Vector2i(1, 2)])
	# --- Z : petit (4 cases) + inversé.
	_add_def(shapes, "Z_Small", [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)])
	_add_def(shapes, "Z_Small_Inverted", [
		Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)])
	# --- U : petit (5 cases, 3 de large, bras de 2).
	_add_def(shapes, "U_Small", [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
		Vector2i(0, 1), Vector2i(2, 1)])
	# --- Boîtes.
	_add_def(shapes, "Box_3x2", [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
		Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)])
	_add_def(shapes, "Box_4x2", [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
		Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)])
	_add_def(shapes, "Box_4x3", [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
		Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1),
		Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2)])
	_add_def(shapes, "Box_2x5", [
		Vector2i(0, 0), Vector2i(1, 0),
		Vector2i(0, 1), Vector2i(1, 1),
		Vector2i(0, 2), Vector2i(1, 2),
		Vector2i(0, 3), Vector2i(1, 3),
		Vector2i(0, 4), Vector2i(1, 4)])
	return shapes


## Ajoute une forme de base (conversion explicite en Array[Vector2i]).
static func _add_def(shapes: Array[Dictionary], name: String, cells: Array) -> void:
	var typed: Array[Vector2i] = []
	for cell: Vector2i in cells:
		typed.append(cell)
	shapes.append({"name": name, "cells": _normalize(typed)})


## Construit (une seule fois) les variantes orientées et dédupliquées.
static func _ensure_shapes() -> void:
	if _shapes_ready:
		return
	_shapes_ready = true
	_shape_defs = _build_shapes()
	for def: Dictionary in _shape_defs:
		var base := _as_cells(def["cells"])
		var seen: Dictionary = {}
		var weight := _shape_weight(base.size())
		for rotation in 4:
			var cells := _rotate(base, rotation)
			var key := _cells_key(cells)
			if seen.has(key):
				continue
			seen[key] = true
			var ext := _extent(cells)
			_shape_variants.append({
				"name": String(def["name"]),
				"cells": cells,
				"weight": weight,
				"w": ext.x,
				"h": ext.y,
				"count": cells.size(),
			})


## Poids d'une forme : les petites formes sont fréquentes, les grosses rares.
static func _shape_weight(cell_count: int) -> int:
	if cell_count <= 2:
		return 4
	if cell_count <= 4:
		return 5
	if cell_count == 5:
		return 3
	if cell_count <= 6:
		return 2
	return 1


## Cellules de base d'une forme (pour les tutoriels).
static func _shape_cells(shape_name: String) -> Array[Vector2i]:
	_ensure_shapes()
	for def: Dictionary in _shape_defs:
		if String(def["name"]) == shape_name:
			return _as_cells(def["cells"])
	var single: Array[Vector2i] = [Vector2i.ZERO]
	return single


## Cellules d'une forme tournée de `rotation` × 90° (pour les tutoriels).
static func _shape_cells_rot(shape_name: String, rotation: int) -> Array[Vector2i]:
	return _rotate(_shape_cells(shape_name), rotation)


# ---------------------------------------------------------------------------
#  CONSTRUCTION — ENVELOPPE
# ---------------------------------------------------------------------------
## Retourne {"board": MazeBoard, "par": int}.
## Les tutoriels sont rejoués une fois de plus ici : un niveau fait main
## incohérent ne doit jamais bloquer la progression du joueur.
static func _construct(index: int) -> Dictionary:
	var idx := clampi(index, 0, LEVEL_COUNT - 1)
	var data: Dictionary
	if idx < 8:
		data = _tutorial_data(idx)
		if not _verify(data["board"] as MazeBoard, data["solution"] as Array):
			push_error("MazeLevels : tutoriel %d non rejouable, repli sur le niveau de secours" % idx)
			data = _fallback_generated(idx)
	else:
		data = _construct_generated(idx)
	var board := data["board"] as MazeBoard
	var solution: Array = data["solution"]
	# Compteurs remis à zéro : le niveau se joue depuis un plateau vierge.
	board.moves = 0
	board.pieces_exited = 0
	_par_cache[idx] = solution.size()
	return {"board": board, "par": solution.size()}


## Dispatch des 8 tutoriels faits main.
static func _tutorial_data(idx: int) -> Dictionary:
	match idx:
		0:
			return _tutorial_0()
		1:
			return _tutorial_1()
		2:
			return _tutorial_2()
		3:
			return _tutorial_3()
		4:
			return _tutorial_4()
		5:
			return _tutorial_5()
		6:
			return _tutorial_6()
		_:
			return _tutorial_7()


# ---------------------------------------------------------------------------
#  OUTILS COMMUNS AUX NIVEAUX FAITS MAIN
# ---------------------------------------------------------------------------
## Crée un port sur un bord (0=haut, 1=droite, 2=bas, 3=gauche).
## `index_` = colonne pour haut/bas, ligne pour gauche/droite.
static func _add_exit(board: MazeBoard, side: int, index_: int, color: int,
		width: int = 1, frozen: bool = false) -> MazeBoard.Exit:
	var exit := MazeBoard.Exit.new()
	exit.side = side
	exit.index = index_
	exit.width = width
	exit.color = color
	exit.frozen = frozen
	board.add_exit(exit)
	return exit


## Coup de solution « glisser puis franchir le port ».
static func _exit_move(cell: Vector2i, dir: Vector2i, dist: int) -> Dictionary:
	return {"cell": cell, "dir": dir, "dist": dist, "exit": true}


## Coup de solution rattaché à une pièce (cellule réellement occupée).
static func _exit_move_for(piece: MazeBoard.Piece, dir: Vector2i,
		dist: int) -> Dictionary:
	var cells := piece.world_cells()
	return _exit_move(cells[0], dir, dist)


## Ajoute une pièce polyomino nommée (tutoriels).
static func _add_shape(board: MazeBoard, color: int, pos: Vector2i,
		shape_name: String, rotation: int = 0, flags: int = 0,
		constraint: int = MazeBoard.Constraint.NONE,
		key_id: int = -1, lock_id: int = -1) -> MazeBoard.Piece:
	var cells := _shape_cells_rot(shape_name, rotation)
	return board.add_piece(color, pos, cells, flags, key_id, lock_id,
			constraint, shape_name)


# ---------------------------------------------------------------------------
#  CONSTRUCTION — TUTORIELS (faits main, grille <= 6x6, 2..3 pièces)
# ---------------------------------------------------------------------------
## Niveau 1 — glissement libre + port : une barre et une case, 4 directions.
static func _tutorial_0() -> Dictionary:
	var board := MazeBoard.new()
	board.setup(4, 4)
	_add_exit(board, 1, 1, 0, 1)   # droite, ligne 1
	_add_exit(board, 2, 2, 1, 1)   # bas, colonne 2
	var bar := _add_shape(board, 0, Vector2i(0, 1), "Bar_2")
	var square := _add_shape(board, 1, Vector2i(2, 0), "Square_1")
	var solution: Array = [
		_exit_move_for(bar, Vector2i.RIGHT, 3),
		_exit_move_for(square, Vector2i.DOWN, 4),
	]
	return {"board": board, "solution": solution}


## Niveau 2 — polyominos : carré 2×2 (port large) et L (port de 2 cases).
static func _tutorial_1() -> Dictionary:
	var board := MazeBoard.new()
	board.setup(5, 5)
	_add_exit(board, 1, 1, 0, 2)   # droite, lignes 1-2, largeur 2
	_add_exit(board, 2, 3, 1, 2)   # bas, colonnes 3-4, largeur 2
	var square := _add_shape(board, 0, Vector2i(1, 1), "Square_2")
	var small_l := _add_shape(board, 1, Vector2i(3, 1), "L_Small")
	var solution: Array = [
		# Le L bloque le carré : il sort d'abord.
		_exit_move_for(small_l, Vector2i.DOWN, 3),
		_exit_move_for(square, Vector2i.RIGHT, 3),
	]
	return {"board": board, "solution": solution}


## Niveau 3 — contrainte HORIZONTALE : la pièce ne glisse que gauche/droite.
static func _tutorial_2() -> Dictionary:
	var board := MazeBoard.new()
	board.setup(5, 5)
	_add_exit(board, 1, 2, 0, 1)   # droite, ligne 2
	_add_exit(board, 0, 3, 1, 1)   # haut, colonne 3
	var bar := _add_shape(board, 0, Vector2i(1, 2), "Bar_3", 0, 0,
			MazeBoard.Constraint.HORIZONTAL)
	var square := _add_shape(board, 1, Vector2i(3, 0), "Square_1")
	var solution: Array = [
		_exit_move_for(bar, Vector2i.RIGHT, 2),
		_exit_move_for(square, Vector2i.UP, 1),
	]
	return {"board": board, "solution": solution}


## Niveau 4 — contrainte VERTICALE : la pièce ne glisse que haut/bas.
static func _tutorial_3() -> Dictionary:
	var board := MazeBoard.new()
	board.setup(5, 5)
	_add_exit(board, 2, 2, 0, 1)   # bas, colonne 2
	_add_exit(board, 3, 3, 1, 1)   # gauche, ligne 3
	var bar := _add_shape(board, 0, Vector2i(2, 1), "Bar_3", 1, 0,
			MazeBoard.Constraint.VERTICAL)
	var square := _add_shape(board, 1, Vector2i(0, 3), "Square_1")
	var solution: Array = [
		_exit_move_for(bar, Vector2i.DOWN, 2),
		_exit_move_for(square, Vector2i.LEFT, 1),
	]
	return {"board": board, "solution": solution}


## Niveau 5 — glace comptée : deux couches à briser d'un tap chacune.
static func _tutorial_4() -> Dictionary:
	var board := MazeBoard.new()
	board.setup(4, 4)
	_add_exit(board, 0, 1, 0, 1)   # haut, colonne 1
	_add_exit(board, 1, 2, 1, 1)   # droite, ligne 2
	var frozen := _add_shape(board, 0, Vector2i(1, 1), "Bar_2", 1, 0, 0)
	frozen.flags |= MazeBoard.PieceFlag.ICE
	frozen.ice_count = 2
	var square := _add_shape(board, 1, Vector2i(2, 2), "Square_1")
	var solution: Array = [
		_exit_move_for(frozen, Vector2i.UP, 2),
		_exit_move_for(square, Vector2i.RIGHT, 2),
	]
	return {"board": board, "solution": solution}


## Niveau 6 — vis : un tap dévisse, ensuite la pièce glisse.
static func _tutorial_5() -> Dictionary:
	var board := MazeBoard.new()
	board.setup(4, 4)
	_add_exit(board, 2, 1, 0, 2)   # bas, colonnes 1-2, largeur 2
	_add_exit(board, 0, 3, 1, 1)   # haut, colonne 3
	var screwed := _add_shape(board, 0, Vector2i(1, 1), "L_Small", 0,
			MazeBoard.PieceFlag.SCREWED)
	screwed.screw_count = 1
	var square := _add_shape(board, 1, Vector2i(3, 0), "Square_1")
	var solution: Array = [
		_exit_move_for(screwed, Vector2i.DOWN, 2),
		_exit_move_for(square, Vector2i.UP, 1),
	]
	return {"board": board, "solution": solution}


## Niveau 7 — serrure + clé : la clé sort AVANT la pièce verrouillée.
static func _tutorial_6() -> Dictionary:
	var board := MazeBoard.new()
	board.setup(5, 5)
	_add_exit(board, 1, 1, 0, 1)   # droite, ligne 1
	_add_exit(board, 2, 3, 1, 1)   # bas, colonne 3
	var locked := _add_shape(board, 0, Vector2i(1, 1), "Bar_2", 0,
			MazeBoard.PieceFlag.LOCKED, MazeBoard.Constraint.NONE, -1, 1)
	var key := _add_shape(board, 1, Vector2i(3, 1), "Square_1", 0,
			MazeBoard.PieceFlag.HAS_KEY, MazeBoard.Constraint.NONE, 1, -1)
	var solution: Array = [
		# La clé est posée après la serrure : elle sort donc en premier.
		_exit_move_for(key, Vector2i.DOWN, 4),
		_exit_move_for(locked, Vector2i.RIGHT, 3),
	]
	return {"board": board, "solution": solution}


## Niveau 8 — caisse : un tap la brise, puis la barre se libère.
static func _tutorial_7() -> Dictionary:
	var board := MazeBoard.new()
	board.setup(5, 5)
	_add_exit(board, 1, 1, 0, 1)   # droite, ligne 1
	_add_exit(board, 2, 2, 1, 1)   # bas, colonne 2
	var bar := _add_shape(board, 0, Vector2i(0, 1), "Bar_2")
	board.set_tile(3, 1, MazeBoard.Tile.CRATE)
	var square := _add_shape(board, 1, Vector2i(2, 3), "Square_1")
	var solution: Array = [
		_exit_move_for(bar, Vector2i.RIGHT, 4),
		_exit_move_for(square, Vector2i.DOWN, 2),
	]
	return {"board": board, "solution": solution}


# ---------------------------------------------------------------------------
#  CONSTRUCTION — NIVEAUX GÉNÉRÉS (construction inverse)
# ---------------------------------------------------------------------------
## Contexte de génération d'un niveau (état de travail uniquement).
class GenCtx:
	var board: MazeBoard
	var rng: RandomNumberGenerator
	var t: float = 0.0
	var color_count: int = 2
	## Occupation des cases par les pièces (index y * width + x).
	var occupancy: Array[bool] = []
	## Toutes les cases traversées par un trajet (murs/caisses interdits).
	var reserved: Dictionary = {}
	## Cases de bord occupées par un port (un seul port par case).
	var port_cells: Dictionary = {}
	## Ports déjà créés, indexés par "bord:index:largeur".
	var exits: Dictionary = {}
	## Profondeur libre de chaque port : distance minimale (en cases depuis le
	## bord) de la pièce la plus proche de la sortie déjà empilée dedans.
	var port_depth: Dictionary = {}
	## Pièces dans l'ordre EXACT des placements (la solution est l'inverse).
	var placed: Array = []
	## Cellules occupées par des pièces (mobiles + bloqueurs), densité.
	var piece_cells: int = 0
	## Budget de cellules de pièces MOBILES à poser.
	var target_cells: int = 0


static func _construct_generated(index: int) -> Dictionary:
	for attempt in GENERATION_ATTEMPTS:
		var data := _try_generated(index, attempt)
		if not data.is_empty():
			return data
	# Repli déterministe : le niveau fixe est lui aussi rejoué avant emploi.
	var fallback := _fallback_generated(index)
	if not _verify(fallback["board"] as MazeBoard, fallback["solution"] as Array):
		push_error("MazeLevels : niveau de secours non rejouable")
	return fallback


## Une tentative complète de génération. Retourne {} si elle échoue.
static func _try_generated(index: int, attempt: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	# Graine officielle pour la tentative 0 ; les reprises la décalent.
	rng.seed = index * 7919 + 424242 + attempt * 104729
	var t := clampf(float(index - 8) / 291.0, 0.0, 1.0)
	var side := 5 + int(round(t * 5.0))   # 5×5 -> 10×10
	var board := MazeBoard.new()
	board.setup(side, side)
	var ctx := GenCtx.new()
	ctx.board = board
	ctx.rng = rng
	ctx.t = t
	ctx.color_count = clampi(2 + int(round(t * 5.0)), 2, 7)
	ctx.occupancy.resize(side * side)
	ctx.occupancy.fill(false)
	var total := side * side
	# Densité visée du plateau FINAL : pièces / cases libres (hors murs).
	# La cible baisse un peu à chaque tentative pour élargir la fenêtre des
	# plateaux réellement atteignables.
	var target_ratio := clampf(0.70 + 0.05 * t - 0.02 * float(attempt), 0.62, 0.78)
	# Part visée de pièces MOBILES : le reste de la densité est complété par
	# des murs (Maze) et, si nécessaire, des bloqueurs fixes (BlockerPieces),
	# deux mécaniques réelles du jeu d'origine.
	var movable_ratio := clampf(0.51 + 0.04 * t - 0.02 * float(attempt), 0.42, 0.57)
	ctx.target_cells = int(round(float(total) * movable_ratio))
	var budget := ctx.target_cells + 2
	var max_tries := int(float(total) * 2.0)
	var tries := 0
	while ctx.piece_cells < ctx.target_cells and tries < max_tries:
		tries += 1
		_try_place(ctx, budget)
	# Densité minimale : sinon on retente avec une autre graine.
	var min_cells := int(round(float(total) * 0.42))
	if ctx.piece_cells < min_cells or ctx.placed.size() < 3:
		return {}
	# Passe de remplissage des couloirs : chaque port encore ouvert reçoit des
	# pièces supplémentaires côté sortie, ce qui remplit les vides laissés par
	# la pose aléatoire.
	var fill_cap := int(round(float(total) * clampf(target_ratio, 0.60, 0.82)))
	_fill_corridors(ctx, fill_cap)
	_apply_constraints(ctx, index)
	_apply_piece_mechanics(ctx, index)
	_place_tiles(ctx, index, target_ratio)
	# Solution = ordre INVERSE des placements.
	var solution: Array = []
	for i in range(ctx.placed.size() - 1, -1, -1):
		solution.append((ctx.placed[i] as Dictionary)["move"])
	if solution.is_empty():
		return {}
	var walls := _count_tiles(board, MazeBoard.Tile.WALL)
	var free := total - walls
	if free <= 0:
		return {}
	var ratio := float(ctx.piece_cells) / float(free)
	if ratio < MIN_DENSITY or ratio > MAX_DENSITY:
		return {}
	if board.remaining_pieces() < 2:
		return {}
	if board.is_won():
		return {}
	if not _verify(board, solution):
		return {}
	return {"board": board, "solution": solution}


## Tente de poser UNE pièce en l'entrant par un port, puis en la glissant de
## k cases vers l'intérieur. Toutes les cases traversées sont vérifiées.
##
## Les pièces sont EMPILÉES par port : chaque nouveau passage se pose juste
## au-dessus (côté sortie) de la pièce la plus proche du bord déjà présente.
## La plus proche de la sortie est donc posée en dernier et sort en premier,
## ce qui remplit les couloirs et crée de vraies dépendances.
static func _try_place(ctx: GenCtx, budget: int) -> bool:
	var side := ctx.rng.randi_range(0, 3)
	var variant := _pick_variant(ctx, side, budget)
	if variant.is_empty():
		return false
	var board := ctx.board
	var w := board.width
	var h := board.height
	var cells := _as_cells(variant["cells"])
	var ext := Vector2i(int(variant["w"]), int(variant["h"]))
	var vertical := side == 0 or side == 2
	var cross := ext.x if vertical else ext.y
	var along := ext.y if vertical else ext.x
	var dim_cross := w if vertical else h
	var dim_along := h if vertical else w
	var max_available := dim_along - along
	if max_available < 1:
		return false

	# --- 1) Lister les ports possibles : ports existants assez larges (dont il
	#        reste de la profondeur) puis quelques nouveaux emplacements libres.
	var options: Array[Dictionary] = []
	for key in ctx.exits:
		var exit: MazeBoard.Exit = ctx.exits[key]
		if exit.side != side or exit.width < cross:
			continue
		var port_limit := int(ctx.port_depth.get(key, dim_along)) - along
		if port_limit < 1:
			continue
		options.append({
			"index": exit.index,
			"key": key,
			"color": exit.color,
			"limit": port_limit,
			"width": exit.width,
			"new": false,
		})
	var new_options := 0
	for attempt in 6:
		var candidate := ctx.rng.randi_range(0, dim_cross - cross)
		if not _border_is_free(ctx, side, candidate, cross, w, h):
			continue
		options.append({
			"index": candidate,
			"key": _port_key(side, candidate, cross),
			"color": -1,
			"limit": max_available,
			"width": cross,
			"new": true,
		})
		new_options += 1
		if new_options >= 3:
			break
	if options.is_empty():
		return false
	_shuffle(ctx.rng, options)
	# Garde-fou de performance : inutile d'essayer 20 ports à chaque tentative.
	if options.size() > 4:
		options.resize(4)

	# --- 2) Essayer chaque option (ordre mélangé) jusqu'à une pose valide.
	for option: Dictionary in options:
		var port_index := int(option["index"])
		var limit := int(option["limit"])
		var port_key := String(option["key"])
		var is_new := bool(option["new"])
		var color := int(option["color"])
		if is_new:
			var border := _port_cells_for(side, port_index, cross, w, h)
			var free := true
			for cell in border:
				if ctx.port_cells.has(cell):
					free = false
					break
			if not free:
				continue
			color = ctx.rng.randi_range(0, ctx.color_count - 1)
		var port_width := int(option["width"])
		for step in 3:
			var candidate_k := limit - step
			if candidate_k < 1:
				break
			if not _commit_placement(ctx, side, port_index, port_width, cells,
					along, color, String(variant["name"]), candidate_k):
				continue
			if is_new:
				var created := MazeBoard.Exit.new()
				created.side = side
				created.index = port_index
				created.width = cross
				created.color = color
				board.add_exit(created)
				ctx.exits[port_key] = created
				for cell in _port_cells_for(side, port_index, cross, w, h):
					ctx.port_cells[cell] = true
			return true
	return false


## Vrai si aucune case de bord du port candidat n'est déjà prise.
static func _border_is_free(ctx: GenCtx, side: int, port_index: int,
		cross: int, w: int, h: int) -> bool:
	for cell in _port_cells_for(side, port_index, cross, w, h):
		if ctx.port_cells.has(cell):
			return false
	return true


## Clé d'un port (le même port peut accueillir plusieurs pièces empilées).
static func _port_key(side: int, port_index: int, width: int) -> String:
	return "%d:%d:%d" % [side, port_index, width]


## Position de la pièce quand elle est collée à son port (avant de sortir).
static func _exit_pose(side: int, port_index: int, along: int, w: int,
		h: int) -> Vector2i:
	match side:
		0:  # haut
			return Vector2i(port_index, 0)
		2:  # bas
			return Vector2i(port_index, h - along)
		3:  # gauche
			return Vector2i(0, port_index)
		_:  # droite
			return Vector2i(w - along, port_index)


## Direction du glissement vers l'intérieur du plateau pour un bord donné.
static func _inward_for(side: int) -> Vector2i:
	match side:
		0:
			return Vector2i.DOWN
		2:
			return Vector2i.UP
		3:
			return Vector2i.RIGHT
	return Vector2i.LEFT


## Vrai si la pièce peut parcourir `k` pas vers l'intérieur depuis son port
## sans toucher une pièce déjà posée (toutes les cases du trajet).
static func _path_is_free(ctx: GenCtx, exit_pos: Vector2i, inward: Vector2i,
		cells: Array[Vector2i], k: int) -> bool:
	var w := ctx.board.width
	var h := ctx.board.height
	for step in range(0, k + 1):
		var base := exit_pos + inward * step
		for offset in cells:
			var cell := base + offset
			if not (cell.x >= 0 and cell.y >= 0 and cell.x < w and cell.y < h):
				return false
			if ctx.occupancy[cell.y * w + cell.x]:
				return false
	return true


## Valide et enregistre une pose complète (trajet vérifié, pièce, réservation
## du couloir et profondeur du port). Utilisé par la passe de remplissage.
static func _commit_placement(ctx: GenCtx, side: int, port_index: int,
		port_width: int, cells: Array[Vector2i], along: int, color: int,
		shape_name: String, k: int) -> bool:
	var w := ctx.board.width
	var h := ctx.board.height
	var exit_pos := _exit_pose(side, port_index, along, w, h)
	var inward := _inward_for(side)
	if not _path_is_free(ctx, exit_pos, inward, cells, k):
		return false
	var final_pos := exit_pos + inward * k
	var board := ctx.board
	var piece := board.add_piece(color, final_pos, cells, 0, -1, -1,
			MazeBoard.Constraint.NONE, shape_name)
	for step in range(0, k + 1):
		var base := exit_pos + inward * step
		for offset in cells:
			ctx.reserved[base + offset] = true
	for offset in cells:
		var cell := final_pos + offset
		ctx.occupancy[cell.y * w + cell.x] = true
	ctx.port_depth[_port_key(side, port_index, port_width)] = k
	ctx.piece_cells += cells.size()
	ctx.placed.append({
		"piece": piece,
		"side": side,
		"move": {
			"cell": piece.world_cells()[0],
			"dir": -inward,
			"dist": k + 1,
			"exit": true,
		},
	})
	return true


## Passe de REMPLISSAGE DES COULOIRS : chaque port ouvert peut encore
## accueillir des pièces du côté de la sortie. On les empile au plus près du
## bord, ce qui récupère les places que la pose aléatoire laisse vides.
static func _fill_corridors(ctx: GenCtx, cap_cells: int) -> void:
	var keys: Array = ctx.exits.keys()
	_shuffle(ctx.rng, keys)
	for raw_key in keys:
		var key := String(raw_key)
		var exit: MazeBoard.Exit = ctx.exits.get(key)
		if exit == null:
			continue
		var side := exit.side
		var guard := 0
		while ctx.piece_cells < cap_cells and guard < 16:
			guard += 1
			var depth := int(ctx.port_depth.get(key, 0))
			if depth <= 1:
				break
			# Plusieurs formes possibles : le couloir peut être encombré sur
			# une partie de sa largeur par des pièces venues d'autres ports.
			var placed := false
			for attempt in 6:
				var variant := _pick_corridor_variant(ctx, side, exit.width,
						depth, cap_cells)
				if variant.is_empty():
					break
				var cells := _as_cells(variant["cells"])
				var ext := Vector2i(int(variant["w"]), int(variant["h"]))
				var vertical := side == 0 or side == 2
				var cross := ext.x if vertical else ext.y
				var along := ext.y if vertical else ext.x
				if cross > exit.width:
					continue
				for step in 4:
					var k := depth - along - step
					if k < 1:
						break
					if _commit_placement(ctx, side, exit.index, exit.width,
							cells, along, exit.color,
							String(variant["name"]), k):
						placed = true
						break
				if placed:
					break
			if not placed:
				break


## Choisit une forme pour remplir un couloir de largeur et profondeur données :
## on privilégie les formes longues dans l'axe du couloir (remplissage rapide).
static func _pick_corridor_variant(ctx: GenCtx, side: int, port_width: int,
		depth: int, cap_cells: int) -> Dictionary:
	_ensure_shapes()
	var vertical := side == 0 or side == 2
	var pool: Array[Dictionary] = []
	var total_weight := 0
	for variant: Dictionary in _shape_variants:
		var ext_w := int(variant["w"])
		var ext_h := int(variant["h"])
		var cross := ext_w if vertical else ext_h
		var along := ext_h if vertical else ext_w
		if cross > port_width:
			continue
		if along >= depth:
			continue
		if ctx.piece_cells + int(variant["count"]) > cap_cells:
			continue
		# Les formes longues dans l'axe du couloir sont favorisées.
		var weight := int(variant["weight"]) * (1 + along)
		pool.append(variant)
		total_weight += weight
	if pool.is_empty():
		return {}
	var pick := ctx.rng.randi_range(1, total_weight)
	for variant: Dictionary in pool:
		var ext_w := int(variant["w"])
		var ext_h := int(variant["h"])
		var along := ext_h if vertical else ext_w
		pick -= int(variant["weight"]) * (1 + along)
		if pick <= 0:
			return variant
	return pool[pool.size() - 1]


## Variantes qui tiennent sur un plateau (bord + dimensions) : mise en cache.
static func _variant_pool(side: int, w: int, h: int) -> Array:
	var key := "%d:%d:%d" % [side, w, h]
	if _variant_pools.has(key):
		return _variant_pools[key]
	_ensure_shapes()
	var vertical := side == 0 or side == 2
	var dim_cross := w if vertical else h
	var dim_along := h if vertical else w
	var pool: Array = []
	for variant: Dictionary in _shape_variants:
		var ext_w := int(variant["w"])
		var ext_h := int(variant["h"])
		var cross := ext_w if vertical else ext_h
		var along := ext_h if vertical else ext_w
		if cross > MAX_PORT_WIDTH or cross > dim_cross:
			continue
		if along >= dim_along:
			continue
		pool.append(variant)
	_variant_pools[key] = pool
	return pool


## Choisit une variante de forme compatible avec `side` et le budget restant.
static func _pick_variant(ctx: GenCtx, side: int, budget: int) -> Dictionary:
	var pool: Array = _variant_pool(side, ctx.board.width, ctx.board.height)
	var total_weight := 0
	for variant: Dictionary in pool:
		if ctx.piece_cells + int(variant["count"]) > budget:
			continue
		total_weight += int(variant["weight"])
	if total_weight <= 0:
		return {}
	var pick := ctx.rng.randi_range(1, total_weight)
	for variant: Dictionary in pool:
		if ctx.piece_cells + int(variant["count"]) > budget:
			continue
		pick -= int(variant["weight"])
		if pick <= 0:
			return variant
	return {}


# ---------------------------------------------------------------------------
#  MÉCANIQUES DE PIÈCES
# ---------------------------------------------------------------------------
## Applique la contrainte de mouvement à une minorité de pièces, toujours en
## accord avec leur axe de sortie (sinon la solution construite serait fausse).
static func _apply_constraints(ctx: GenCtx, index: int) -> void:
	var chance := 0.18 + 0.12 * ctx.t
	var constrained := 0
	for rec: Dictionary in ctx.placed:
		if ctx.rng.randf() < chance:
			_constrain_piece(rec)
			constrained += 1
	# Garantit l'introduction des contraintes dans les niveaux générés.
	if constrained == 0 and index >= 12 and ctx.placed.size() >= 4:
		var idx := ctx.rng.randi_range(0, ctx.placed.size() - 1)
		_constrain_piece(ctx.placed[idx] as Dictionary)


static func _constrain_piece(rec: Dictionary) -> void:
	var piece: MazeBoard.Piece = rec["piece"]
	var side := int(rec["side"])
	if side == 1 or side == 3:
		piece.constraint = MazeBoard.Constraint.HORIZONTAL
	else:
		piece.constraint = MazeBoard.Constraint.VERTICAL


## Applique glace, vis, mystère, serrure + clé aux pièces déjà posées.
## L'ordre des placements n'est pas modifié : la solution reste valide.
static func _apply_piece_mechanics(ctx: GenCtx, index: int) -> void:
	var rng := ctx.rng
	var pieces: Array[MazeBoard.Piece] = []
	for rec: Dictionary in ctx.placed:
		pieces.append(rec["piece"] as MazeBoard.Piece)
	if pieces.is_empty():
		return
	# Glace / vis : à partir du niveau 9, avec compteurs (1 ou 2 couches).
	if index >= 8:
		var chance := 0.08 + 0.12 * ctx.t
		for piece: MazeBoard.Piece in pieces:
			if rng.randf() >= chance:
				continue
			if rng.randf() < 0.5:
				piece.flags |= MazeBoard.PieceFlag.ICE
				piece.ice_count = 1 + (1 if rng.randf() < 0.30 else 0)
			else:
				piece.flags |= MazeBoard.PieceFlag.SCREWED
				piece.screw_count = 1
	# Mystère : à partir du niveau 191 (une seule pièce, pour rester lisible).
	if index >= 190:
		var piece: MazeBoard.Piece = pieces[rng.randi_range(0, pieces.size() - 1)]
		piece.flags |= MazeBoard.PieceFlag.MYSTERY
		piece.revealed = false
	# Serrure + clé : la clé doit sortir AVANT la pièce verrouillée, donc elle
	# doit avoir été posée APRÈS elle dans l'ordre de construction.
	if index >= 40 and pieces.size() >= 5 and rng.randf() < 0.35:
		var last := pieces.size() - 1
		var li := rng.randi_range(0, maxi(0, int(float(last) * 0.6) - 1))
		var ki := rng.randi_range(li + 1, last)
		if ki > li:
			var locked := pieces[li]
			var key := pieces[ki]
			var lock_id := 1 + (index % 9)
			locked.flags |= MazeBoard.PieceFlag.LOCKED
			locked.lock_id = lock_id
			key.flags |= MazeBoard.PieceFlag.HAS_KEY
			key.key_id = lock_id


# ---------------------------------------------------------------------------
#  TUILES (murs, bloqueurs, caisses) — UNIQUEMENT HORS DES TRAJETS
# ---------------------------------------------------------------------------
## Complète la densité SANS jamais gêner la solution (la solution construite
## n'emprunte que des trajets réservés) :
##   1. des MURS dans les cases qu'aucun trajet ne traverse : ils réduisent le
##      nombre de cases libres et font monter la densité mesurée,
##   2. si cela ne suffit pas, des BLOQUEURS fixes (BlockerPieces) 1×1, qui
##      sont de vraies pièces mais n'ont pas besoin de sortir,
##   3. quelques CAISSES tapables à partir du niveau 41.
static func _place_tiles(ctx: GenCtx, index: int, target_ratio: float) -> void:
	var board := ctx.board
	var w := board.width
	var h := board.height
	var total := w * h
	var free: Array[Vector2i] = []
	for y in h:
		for x in w:
			var cell := Vector2i(x, y)
			if ctx.occupancy[y * w + x] or ctx.reserved.has(cell):
				continue
			if ctx.port_cells.has(cell):
				continue
			free.append(cell)
	_shuffle(ctx.rng, free)
	var cursor := 0
	# --- 1) Murs : combien en faut-il pour atteindre la densité visée ?
	if target_ratio > 0.0:
		var desired_free := int(ceil(float(ctx.piece_cells) / target_ratio))
		var walls_wanted := maxi(0, total - desired_free)
		var walls := 0
		while cursor < free.size() and walls < walls_wanted:
			var cell: Vector2i = free[cursor]
			cursor += 1
			board.set_wall(cell.x, cell.y)
			walls += 1
	# --- 2) Bloqueurs si la densité reste sous la cible (murs insuffisants).
	var walls_placed := _count_tiles(board, MazeBoard.Tile.WALL)
	var ratio := float(ctx.piece_cells) / float(maxi(1, total - walls_placed))
	if ratio < target_ratio:
		var blocker_need := int(ceil(target_ratio * float(total - walls_placed))) \
				- ctx.piece_cells
		while cursor < free.size() and blocker_need > 0:
			var cell: Vector2i = free[cursor]
			cursor += 1
			board.add_piece(0, cell, [], MazeBoard.PieceFlag.BLOCKER,
					-1, -1, MazeBoard.Constraint.NONE, "Square_1")
			ctx.piece_cells += 1
			blocker_need -= 1
	# --- 3) Caisses tapables à partir du niveau 41.
	if index >= 40 and cursor < free.size():
		var crate_count := 1 + int(round(ctx.t * 2.0))
		var placed_crates := 0
		while cursor < free.size() and placed_crates < crate_count:
			var cell: Vector2i = free[cursor]
			cursor += 1
			board.set_tile(cell.x, cell.y, MazeBoard.Tile.CRATE)
			placed_crates += 1


# ---------------------------------------------------------------------------
#  NIVEAU DE SECOURS
# ---------------------------------------------------------------------------
## Niveau de secours déterministe (si toutes les tentatives échouent) :
## 6×6, polyominos variés, deux pièces contraintes, dépendance simple.
static func _fallback_generated(_index: int) -> Dictionary:
	var board := MazeBoard.new()
	board.setup(6, 6)
	_add_exit(board, 1, 1, 0, 2)   # droite, lignes 1-2, largeur 2
	_add_exit(board, 0, 4, 1, 1)   # haut, colonne 4
	_add_exit(board, 2, 0, 2, 2)   # bas, colonnes 0-1, largeur 2
	_add_exit(board, 0, 3, 3, 1)   # haut, colonne 3
	var square := _add_shape(board, 0, Vector2i(1, 1), "Square_2", 0, 0,
			MazeBoard.Constraint.HORIZONTAL)
	var vertical_bar := _add_shape(board, 1, Vector2i(4, 2), "Bar_3", 1, 0,
			MazeBoard.Constraint.VERTICAL)
	var small_l := _add_shape(board, 2, Vector2i(0, 4), "L_Small")
	var single := _add_shape(board, 3, Vector2i(3, 0), "Square_1")
	var solution: Array = [
		# La barre verticale gêne le carré : elle sort d'abord.
		_exit_move_for(vertical_bar, Vector2i.UP, 3),
		_exit_move_for(square, Vector2i.RIGHT, 4),
		_exit_move_for(small_l, Vector2i.DOWN, 1),
		_exit_move_for(single, Vector2i.UP, 1),
	]
	return {"board": board, "solution": solution}


# ---------------------------------------------------------------------------
#  GÉOMÉTRIE / PORTS
# ---------------------------------------------------------------------------
## Cases de bord couvertes par un port.
static func _port_cells_for(side: int, index_: int, width: int, w: int,
		h: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	match side:
		0:  # haut
			for i in width:
				cells.append(Vector2i(index_ + i, 0))
		2:  # bas
			for i in width:
				cells.append(Vector2i(index_ + i, h - 1))
		1:  # droite
			for i in width:
				cells.append(Vector2i(w - 1, index_ + i))
		_:  # gauche
			for i in width:
				cells.append(Vector2i(0, index_ + i))
	return cells


# ---------------------------------------------------------------------------
#  VÉRIFICATION
# ---------------------------------------------------------------------------
## Rejoue strictement la solution sur un clone et exige la victoire.
## Les taps sont gratuits : glace, vis et mystère sont brisés d'avance, les
## ports gelés dégelés, et les caisses (destructibles d'un tap) éliminées,
## exactement comme un joueur ou le solveur le ferait.
static func _verify(board: MazeBoard, solution: Array) -> bool:
	if solution.is_empty() and board.remaining_pieces() > 0:
		return false
	var check := board.clone()
	var ids := check.pieces.keys()
	ids.sort()
	for id: int in ids:
		var piece: MazeBoard.Piece = check.pieces[id]
		while piece.has(MazeBoard.PieceFlag.ICE) \
				or piece.has(MazeBoard.PieceFlag.SCREWED):
			check.tap_piece(piece)
		if piece.has(MazeBoard.PieceFlag.MYSTERY) and not piece.revealed:
			check.tap_piece(piece)
	for exit in check.exits:
		if exit.frozen:
			check.tap_exit(exit)
	for y in check.height:
		for x in check.width:
			if check.tiles[y][x] == MazeBoard.Tile.CRATE:
				check.tap_crate(x, y)

	for move: Dictionary in solution:
		var cell: Vector2i = move["cell"]
		var id := check.piece_at(cell.x, cell.y)
		if id < 0:
			return false
		var piece: MazeBoard.Piece = check.pieces[id]
		var dir: Vector2i = move["dir"]
		var dist := int(move["dist"])
		var probe := check.slide_probe(piece, dir)
		var engaged: MazeBoard.Exit = probe[1]
		if bool(move["exit"]):
			# Le coup doit engager la sortie exactement à `dist`.
			if engaged == null or int(probe[0]) != dist:
				return false
		else:
			if dist < 1 or int(probe[0]) < dist:
				return false
			if engaged != null and int(probe[0]) <= dist:
				return false
		check.move_piece(piece, dir, dist)
		if bool(move["exit"]):
			check.exit_piece(piece)
		check.spawn_from_generators()
	return check.is_won()


# ---------------------------------------------------------------------------
#  DIVERS
# ---------------------------------------------------------------------------
## Nombre de cases portant une tuile donnée.
static func _count_tiles(board: MazeBoard, tile: int) -> int:
	var count := 0
	for y in board.height:
		for x in board.width:
			if board.tiles[y][x] == tile:
				count += 1
	return count


## Conversion explicite d'un Array quelconque en Array[Vector2i].
static func _as_cells(raw: Variant) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if raw is Array:
		for cell: Vector2i in raw as Array:
			cells.append(cell)
	return cells


## Boîte englobante d'un polyomino.
static func _extent(cells: Array[Vector2i]) -> Vector2i:
	if cells.is_empty():
		return Vector2i.ONE
	var min_x := cells[0].x
	var max_x := cells[0].x
	var min_y := cells[0].y
	var max_y := cells[0].y
	for cell in cells:
		min_x = mini(min_x, cell.x)
		max_x = maxi(max_x, cell.x)
		min_y = mini(min_y, cell.y)
		max_y = maxi(max_y, cell.y)
	return Vector2i(max_x - min_x + 1, max_y - min_y + 1)


## Ramène la boîte englobante d'un polyomino en (0,0).
static func _normalize(cells: Array[Vector2i]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if cells.is_empty():
		return result
	var min_x := cells[0].x
	var min_y := cells[0].y
	for cell in cells:
		min_x = mini(min_x, cell.x)
		min_y = mini(min_y, cell.y)
	for cell in cells:
		result.append(Vector2i(cell.x - min_x, cell.y - min_y))
	return result


## Rotation de `steps` × 90° puis normalisation.
static func _rotate(cells: Array[Vector2i], steps: int) -> Array[Vector2i]:
	var rotated: Array[Vector2i] = []
	for cell in cells:
		var value := cell
		for i in steps % 4:
			value = Vector2i(-value.y, value.x)
		rotated.append(value)
	return _normalize(rotated)


## Clé canonique d'un polyomino (déduplication des rotations symétriques).
static func _cells_key(cells: Array[Vector2i]) -> String:
	var sorted := cells.duplicate()
	sorted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else a.x < b.x)
	var parts: PackedStringArray = []
	for cell in sorted:
		parts.append("%d,%d" % [cell.x, cell.y])
	return "|".join(parts)


static func _shuffle(rng: RandomNumberGenerator, arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
