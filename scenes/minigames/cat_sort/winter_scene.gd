class_name CatWinterScene
extends Control
## ============================================================================
##  CatWinterScene — le décor de CAT SORT, entièrement dessiné en code.
## ============================================================================
##  On y trouve, de bas en haut :
##    - le panneau de commandes du bas (bois sombre givré),
##    - la neige et ses congères,
##    - l'armoire à chats : cadre en bois + fond bleu nuit + 4 étagères,
##    - le carton en bois (avec un poisson qui dépasse) en haut à gauche,
##    - les 4 chats suspendus à des cordes (la palette des 4 couleurs).
##
##  Ce nœud ne gère AUCUNE règle de jeu : le CatSort lui passe simplement sa
##  géométrie (position des étagères, taille des chats, rect du carton...) via
##  setup(). Il sait aussi faire rebondir une étagère (bounce_shelf).
## ============================================================================

const CatViewScript := preload("res://scenes/minigames/cat_sort/cat_view.gd")

# --- Palette hivernale -----------------------------------------------------
const SKY_TOP := Color(0.54, 0.73, 0.94)
const SKY_MID := Color(0.74, 0.88, 0.99)
const SKY_LOW := Color(0.95, 0.98, 1.0)
const SNOW := Color(0.97, 0.99, 1.0)
const SNOW_SHADE := Color(0.80, 0.89, 0.98)
const WOOD := Color(0.67, 0.47, 0.29)
const WOOD_LIGHT := Color(0.82, 0.63, 0.42)
const WOOD_DARK := Color(0.38, 0.24, 0.14)
const FRAME_WOOD := Color(0.50, 0.34, 0.21)
const BOARD_BLUE := Color(0.16, 0.27, 0.41)
const BOARD_DARK := Color(0.09, 0.15, 0.24)
const METAL := Color(0.30, 0.35, 0.43)
const METAL_LIGHT := Color(0.52, 0.58, 0.67)
const PANEL_BG := Color(0.10, 0.15, 0.24, 0.97)
const INK := Color(0.10, 0.07, 0.13)

# --- Palette du grenier (niveau 4) ------------------------------------------
const GRENIER_TOP := Color(0.23, 0.16, 0.12)
const GRENIER_LOW := Color(0.46, 0.33, 0.21)
const GRENIER_BOARD := Color(0.25, 0.18, 0.14)
const GRENIER_BOARD_DARK := Color(0.12, 0.08, 0.06)
const GRENIER_WOOD := Color(0.55, 0.39, 0.24)
const GRENIER_WOOD_LIGHT := Color(0.70, 0.52, 0.33)
const GRENIER_FRAME := Color(0.35, 0.24, 0.15)
const DUST := Color(0.84, 0.72, 0.52)
const COBWEB := Color(0.86, 0.87, 0.82, 0.30)

# --- État -----------------------------------------------------------------
var _geom: Dictionary = {}
var _palette_cats: Array[CatView] = []
## Ambiance : "hiver" (neige) ou "grenier" (niveau 4, poussière et toiles).
var _theme: String = "hiver"
## Une valeur de rebond par étagère (le nombre d'étagères change selon le
## niveau : 3, 4 puis 5).
var _bounce: PackedFloat32Array = PackedFloat32Array()
var _bounce_tweens: Array = []


# ============================================================================
#  API
# ============================================================================
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


## Reçoit la géométrie calculée par CatSort (coordonnées locales du mini-jeu).
func setup(geometry: Dictionary) -> void:
	_geom = geometry
	_theme = String(geometry.get("theme", "hiver"))
	_resize_bounce()
	_sync_palette()
	queue_redraw()


## Adapte le tableau de rebonds au nombre d'étagères du niveau courant.
func _resize_bounce() -> void:
	var plank_y: PackedFloat32Array = _geom.get("plank_y", PackedFloat32Array())
	var shelf_count := plank_y.size()
	if _bounce.size() == shelf_count and _bounce_tweens.size() == shelf_count:
		return
	_bounce.resize(shelf_count)
	for i in shelf_count:
		_bounce[i] = 0.0
	_bounce_tweens.clear()
	for i in shelf_count:
		_bounce_tweens.append(null)


## Petit rebond élastique d'une étagère (quand on y pose un chat).
func bounce_shelf(index: int) -> void:
	if index < 0 or index >= _bounce.size():
		return
	if _bounce_tweens[index] != null and _bounce_tweens[index].is_valid():
		_bounce_tweens[index].kill()
	var tween := create_tween()
	tween.tween_method(_set_bounce.bind(index), 1.0, 0.0, 0.42) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_bounce_tweens[index] = tween


func _set_bounce(value: float, index: int) -> void:
	_bounce[index] = value
	queue_redraw()


## Crée / repositionne les 4 chats suspendus de la palette.
func _sync_palette() -> void:
	var palette: Array = _geom.get("palette", [])

	while _palette_cats.size() < palette.size():
		var cat := CatViewScript.new()
		cat.name = "PaletteCat%d" % _palette_cats.size()
		cat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(cat)
		_palette_cats.append(cat)

	for i in palette.size():
		var entry: Dictionary = palette[i]
		var cat: CatView = _palette_cats[i]
		cat.setup(int(entry.get("color", i)))
		cat.size = entry.get("size", Vector2(84.0, 80.0))
		cat.position = entry.get("pos", Vector2.ZERO)
		cat.pivot_offset = cat.size * 0.5
		cat.visible = true

	for i in range(palette.size(), _palette_cats.size()):
		_palette_cats[i].visible = false


# ============================================================================
#  DESSIN
# ============================================================================
func _draw() -> void:
	var area := size
	if area.x < 100.0 or area.y < 240.0:
		return

	var panel_top: float = float(_geom.get("panel_top", area.y - 356.0))
	var puzzle_top: float = float(_geom.get("puzzle_top", 312.0))
	var board: Rect2 = _geom.get("board", Rect2(26.0, 268.0, area.x - 52.0, panel_top - 276.0))
	var plank_y: PackedFloat32Array = _geom.get("plank_y", PackedFloat32Array())

	_draw_sky(area, panel_top)
	if _theme == "grenier":
		_draw_grenier_backdrop(area, panel_top, puzzle_top)
	else:
		_draw_hills(area, puzzle_top, panel_top)
	_draw_cabinet(board)
	_draw_shelves(board, plank_y)
	_draw_box(_geom.get("box", Rect2(area.x * 0.05, 166.0, 116.0, 96.0)))
	_draw_palette_ropes()
	_draw_bottom_panel(area, panel_top)


# --- Le grenier : toit en poutres, lumière de lucarne, poussière -----------
func _draw_grenier_backdrop(area: Vector2, panel_top: float, puzzle_top: float) -> void:
	var end_y := maxf(panel_top, 200.0)
	var bands := 24
	for i in bands:
		var t := float(i) / float(bands - 1)
		draw_rect(
			Rect2(0.0, t * end_y, area.x, end_y / float(bands) + 2.0),
			GRENIER_TOP.lerp(GRENIER_LOW, t)
		)

	# Mur en planches verticales.
	for i in 9:
		var px := area.x * (float(i) + 0.5) / 9.0
		draw_line(Vector2(px, 0.0), Vector2(px, end_y), Color(0.0, 0.0, 0.0, 0.10), 2.0)

	# Halo de lucarne.
	var light := Vector2(area.x * 0.5, end_y * 0.12)
	draw_circle(light, area.x * 0.44, Color(1.0, 0.88, 0.62, 0.05))
	draw_circle(light, area.x * 0.24, Color(1.0, 0.90, 0.66, 0.08))

	# Poutres du toit (deux diagonales qui encadrent l'armoire).
	var beam_color := Color(0.32, 0.22, 0.14)
	var apex := Vector2(area.x * 0.5, puzzle_top - 118.0)
	draw_line(Vector2(-24.0, 40.0), Vector2(area.x * 0.5, apex.y + 44.0), beam_color, 28.0)
	draw_line(Vector2(area.x + 24.0, 40.0), Vector2(area.x * 0.5, apex.y + 44.0), beam_color, 28.0)
	draw_line(Vector2(-24.0, 34.0), Vector2(area.x * 0.5, apex.y + 38.0), Color(0.52, 0.38, 0.24), 4.0)
	draw_line(Vector2(area.x + 24.0, 34.0), Vector2(area.x * 0.5, apex.y + 38.0), Color(0.52, 0.38, 0.24), 4.0)

	# Poussière statique "peinte" dans l'air.
	for i in 22:
		var fx := fmod(float(i) * 157.0 + 23.0, area.x)
		var fy := 40.0 + fmod(float(i) * 91.0, end_y * 0.6)
		draw_circle(Vector2(fx, fy), 1.6 + fmod(float(i) * 1.3, 2.2), Color(DUST.r, DUST.g, DUST.b, 0.18))

	# Sol du grenier (vieux parquet) au-dessus du panneau.
	var ground := Rect2(0.0, panel_top - 46.0, area.x, 46.0)
	draw_rect(ground, Color(0.30, 0.22, 0.15))
	for i in 12:
		var gx := area.x * float(i) / 12.0
		draw_line(Vector2(gx, ground.position.y), Vector2(gx, ground.position.y + ground.size.y), Color(0.16, 0.11, 0.07, 0.55), 2.0)
	draw_line(Vector2(0.0, ground.position.y), Vector2(area.x, ground.position.y), Color(0.55, 0.42, 0.28, 0.6), 3.0)


# --- Ciel dégradé + soleil d'hiver ----------------------------------------
func _draw_sky(area: Vector2, panel_top: float) -> void:
	var bands := 26
	var end_y := maxf(panel_top, 200.0)
	for i in bands:
		var t := float(i) / float(bands - 1)
		var color := SKY_TOP.lerp(SKY_MID, minf(1.0, t * 1.6)) if t < 0.62 else SKY_MID.lerp(SKY_LOW, (t - 0.62) / 0.38)
		draw_rect(
			Rect2(0.0, t * end_y, area.x, end_y / float(bands) + 2.0),
			color
		)

	# Halo de soleil bas sur l'horizon.
	var sun := Vector2(area.x * 0.82, end_y * 0.30)
	draw_circle(sun, area.x * 0.20, Color(1.0, 0.98, 0.86, 0.10))
	draw_circle(sun, area.x * 0.12, Color(1.0, 0.99, 0.92, 0.16))
	draw_circle(sun, area.x * 0.06, Color(1.0, 1.0, 0.96, 0.55))

	# Quelques flocons lointains "peints" dans le ciel.
	for i in 14:
		var fx := fmod(float(i) * 137.0 + 41.0, area.x)
		var fy := 40.0 + fmod(float(i) * 83.0, end_y * 0.55)
		draw_circle(Vector2(fx, fy), 2.0 + fmod(float(i) * 1.7, 2.4), Color(1.0, 1.0, 1.0, 0.28))


# --- Collines enneigées derrière l'armoire --------------------------------
func _draw_hills(area: Vector2, puzzle_top: float, panel_top: float) -> void:
	var crest := puzzle_top + 4.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, crest + 90.0),
		Vector2(0.0, crest + 26.0),
		Vector2(area.x * 0.20, crest - 16.0),
		Vector2(area.x * 0.42, crest + 18.0),
		Vector2(area.x * 0.64, crest - 22.0),
		Vector2(area.x * 0.84, crest + 12.0),
		Vector2(area.x, crest - 10.0),
		Vector2(area.x, crest + 90.0),
	]), SNOW_SHADE)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, crest + 100.0),
		Vector2(0.0, crest + 54.0),
		Vector2(area.x * 0.26, crest + 24.0),
		Vector2(area.x * 0.52, crest + 60.0),
		Vector2(area.x * 0.78, crest + 30.0),
		Vector2(area.x, crest + 56.0),
		Vector2(area.x, crest + 100.0),
	]), SNOW)

	# Congères juste au-dessus du panneau de commandes.
	for i in 9:
		var cx := area.x * (float(i) + 0.5) / 9.0
		var radius := 34.0 + 16.0 * sin(float(i) * 1.9)
		draw_circle(Vector2(cx, panel_top - 6.0), radius, SNOW)
	draw_rect(Rect2(0.0, panel_top - 34.0, area.x, 30.0), SNOW)


# --- L'armoire : cadre bois + fond (bleu nuit d'hiver ou bois du grenier) --
func _draw_cabinet(board: Rect2) -> void:
	var grenier := _theme == "grenier"
	var frame_color := GRENIER_FRAME if grenier else FRAME_WOOD
	var frame_light := GRENIER_WOOD_LIGHT if grenier else WOOD_LIGHT
	var board_color := GRENIER_BOARD if grenier else BOARD_BLUE
	var board_dark := GRENIER_BOARD_DARK if grenier else BOARD_DARK

	# Cadre en bois (légèrement plus grand que le fond).
	_box(board.grow(13.0), frame_color, 30, WOOD_DARK, 4)
	_box(board.grow(4.0), frame_light, 24, WOOD_DARK, 2)
	# Fond intérieur (contraste garanti pour les robes).
	_box(board, board_color, 18, board_dark, 3)

	# Dégradé : givré en haut l'hiver, poussiéreux l'été du grenier.
	var inset := 14.0
	var inner := Rect2(
		board.position + Vector2(inset, inset),
		board.size - Vector2(inset * 2.0, inset * 2.0)
	)
	var band_count := 12
	for i in band_count:
		var t := float(i) / float(band_count - 1)
		var alpha := 0.075 * (1.0 - t) + 0.012
		var tint := Color(0.78, 0.90, 1.0, alpha) if not grenier else Color(1.0, 0.86, 0.62, alpha * 0.9)
		draw_rect(
			Rect2(
				inner.position.x,
				inner.position.y + inner.size.y * t,
				inner.size.x,
				inner.size.y / float(band_count) + 2.0
			),
			tint
		)

	if grenier:
		# Toiles d'araignée dans les coins + poussière dorée.
		_draw_cobwebs(board)
		for i in 16:
			var dx := board.position.x + board.size.x * fmod(float(i) * 0.37 + 0.11, 1.0)
			var dy := board.position.y + board.size.y * fmod(float(i) * 0.23 + 0.07, 1.0)
			draw_circle(Vector2(dx, dy), 1.3 + fmod(float(i) * 0.9, 2.0), Color(DUST.r, DUST.g, DUST.b, 0.16))
	else:
		# Motifs de flocons peints sur le fond (très discrets).
		for row in 3:
			for col in 3:
				var pos := Vector2(
					board.position.x + board.size.x * (0.16 + 0.34 * float(col)),
					board.position.y + board.size.y * (0.16 + 0.30 * float(row))
				)
				_painted_snowflake(pos, 15.0, Color(1.0, 1.0, 1.0, 0.055))

	# Arête supérieure du cadre + petite neige (ou poussière) dessus.
	draw_line(
		Vector2(board.position.x + 12.0, board.position.y - 12.0),
		Vector2(board.position.x + board.size.x - 12.0, board.position.y - 12.0),
		Color(1.0, 0.94, 0.82, 0.30) if not grenier else Color(0.95, 0.84, 0.62, 0.35),
		2.0
	)
	if grenier:
		_box(
			Rect2(board.position.x + 8.0, board.position.y - 18.0, board.size.x - 16.0, 9.0),
			Color(0.62, 0.50, 0.34, 0.85),
			5
		)
	else:
		_box(Rect2(board.position.x + 8.0, board.position.y - 20.0, board.size.x - 16.0, 12.0), SNOW, 6)


## Quatre toiles d'araignée dans les coins intérieurs de l'armoire.
func _draw_cobwebs(board: Rect2) -> void:
	var size_web := 58.0
	var inset := 12.0
	var corners := [
		{"p": board.position + Vector2(inset, inset), "a0": 0.0, "a1": PI * 0.5},
		{"p": Vector2(board.position.x + board.size.x - inset, board.position.y + inset), "a0": PI * 0.5, "a1": PI},
		{"p": board.position + Vector2(inset, board.size.y - inset), "a0": -PI * 0.5, "a1": 0.0},
		{
			"p": board.position + Vector2(board.size.x - inset, board.size.y - inset),
			"a0": PI, "a1": PI * 1.5
		},
	]
	for corner in corners:
		var origin: Vector2 = corner["p"]
		var angle0: float = corner["a0"]
		var angle1: float = corner["a1"]
		for k in 4:
			var angle := lerpf(angle0, angle1, float(k) / 3.0)
			draw_line(origin, origin + Vector2(cos(angle), sin(angle)) * size_web, COBWEB, 1.2, true)
		for ring in 3:
			var radius := size_web * (0.26 + 0.24 * float(ring))
			draw_arc(origin, radius, angle0, angle1, 12, COBWEB, 1.0, true)


# --- Les étagères et leurs équerres ---------------------------------------
func _draw_shelves(board: Rect2, plank_y: PackedFloat32Array) -> void:
	var left := board.position.x + 12.0
	var usable := board.size.x - 24.0
	var grenier := _theme == "grenier"
	var plank_color := GRENIER_WOOD if grenier else WOOD
	var plank_light := GRENIER_WOOD_LIGHT if grenier else WOOD_LIGHT
	var plank_front := Color(0.38, 0.25, 0.15) if grenier else Color(0.45, 0.29, 0.17)

	for i in plank_y.size():
		var y: float = plank_y[i] + _bounce[i] * 10.0

		# Halo doré pendant le rebond : l'étagère "encaisse" le chat.
		if _bounce[i] > 0.02:
			draw_rect(
				Rect2(left - 12.0, y - 86.0, usable + 24.0, 128.0),
				Color(1.0, 0.82, 0.32, 0.10 * _bounce[i])
			)

		# Équerres métalliques sous la planche.
		_bracket(Vector2(left + usable * 0.10, y + 17.0))
		_bracket(Vector2(left + usable * 0.90 - 13.0, y + 17.0))

		# Ombre portée de la planche.
		_box(Rect2(left - 10.0, y + 20.0, usable + 20.0, 22.0), Color(0.02, 0.04, 0.07, 0.38), 10)

		# Planche : dessus clair, tranche avant sombre, contour.
		_box(Rect2(left - 8.0, y, usable + 16.0, 26.0), plank_color, 9, WOOD_DARK, 3)
		_box(Rect2(left - 6.0, y + 3.0, usable + 12.0, 9.0), plank_light, 5)
		_box(Rect2(left - 8.0, y + 17.0, usable + 16.0, 13.0), plank_front, 5, WOOD_DARK, 2)

		if grenier:
			# Fine couche de poussière sur le rebord, pas de neige.
			_box(Rect2(left - 4.0, y + 1.0, usable + 8.0, 6.0), Color(0.72, 0.60, 0.44, 0.55), 4)
			draw_circle(Vector2(left + 6.0, y + 2.0), 6.0, Color(0.70, 0.58, 0.42, 0.45))
			draw_circle(Vector2(left + usable - 6.0, y + 2.0), 5.0, Color(0.70, 0.58, 0.42, 0.40))
		else:
			# Neige posée sur le rebord (visible entre les chats).
			_box(Rect2(left - 4.0, y + 1.0, usable + 8.0, 7.0), Color(0.97, 0.99, 1.0, 0.94), 4)
			# Une ou deux congères décoratives aux extrémités.
			draw_circle(Vector2(left + 6.0, y + 2.0), 8.0, Color(0.97, 0.99, 1.0, 0.90))
			draw_circle(Vector2(left + usable - 6.0, y + 2.0), 7.0, Color(0.97, 0.99, 1.0, 0.90))


func _bracket(pos: Vector2) -> void:
	_box(Rect2(pos.x, pos.y, 13.0, 30.0), METAL, 3, Color(0.13, 0.16, 0.21), 2)
	_box(Rect2(pos.x, pos.y + 18.0, 26.0, 10.0), METAL, 3, Color(0.13, 0.16, 0.21), 2)
	draw_line(
		Vector2(pos.x + 3.0, pos.y + 3.0),
		Vector2(pos.x + 3.0, pos.y + 18.0),
		Color(METAL_LIGHT.r, METAL_LIGHT.g, METAL_LIGHT.b, 0.7),
		2.0
	)


# --- Le carton en bois (décoratif) avec son poisson -----------------------
func _draw_box(box: Rect2) -> void:
	# Ombre + caisse.
	_box(Rect2(box.position + Vector2(0.0, 7.0), box.size), Color(0.06, 0.09, 0.15, 0.28), 10)
	_box(box, Color(0.62, 0.43, 0.26), 9, WOOD_DARK, 3)
	# Planches.
	for k in 3:
		draw_line(
			Vector2(box.position.x + 6.0, box.position.y + box.size.y * (float(k) + 1.0) / 4.0),
			Vector2(box.position.x + box.size.x - 6.0, box.position.y + box.size.y * (float(k) + 1.0) / 4.0),
			Color(0.30, 0.19, 0.10, 0.55),
			2.0
		)
	# Coins métalliques.
	_box(Rect2(box.position.x - 2.0, box.position.y - 2.0, 16.0, 10.0), METAL, 3)
	_box(Rect2(box.position.x + box.size.x - 14.0, box.position.y - 2.0, 16.0, 10.0), METAL, 3)
	# Neige (ou poussière) sur le dessus.
	if _theme == "grenier":
		_box(Rect2(box.position.x - 5.0, box.position.y - 9.0, box.size.x + 10.0, 12.0), Color(0.70, 0.58, 0.42, 0.85), 6)
	else:
		_box(Rect2(box.position.x - 5.0, box.position.y - 9.0, box.size.x + 10.0, 14.0), SNOW, 7)

	# Le poisson qui dépasse (clin d'œil au chat qui attend son repas).
	var fish := box.position + Vector2(box.size.x * 0.72, -24.0)
	draw_set_transform(fish, -0.32, Vector2(1.0, 0.66))
	draw_circle(Vector2.ZERO, 16.0, Color(0.20, 0.15, 0.12))
	draw_circle(Vector2.ZERO, 14.0, Color(0.80, 0.88, 0.95))
	draw_circle(Vector2(-2.0, -2.0), 3.6, Color(0.72, 0.80, 0.88))
	draw_circle(Vector2(-5.0, -2.0), 2.2, Color(0.18, 0.24, 0.32))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([
		fish + Vector2(-12.0, -1.0),
		fish + Vector2(-24.0, -12.0),
		fish + Vector2(-24.0, 7.0),
	]), Color(0.20, 0.15, 0.12))
	draw_colored_polygon(PackedVector2Array([
		fish + Vector2(-13.0, -2.0),
		fish + Vector2(-21.0, -9.0),
		fish + Vector2(-21.0, 5.0),
	]), Color(0.72, 0.82, 0.91))
	# Arête qui dépasse de la gueule.
	draw_line(fish + Vector2(12.0, 2.0), fish + Vector2(21.0, 4.0), Color(0.92, 0.95, 0.98), 2.0)
	draw_line(fish + Vector2(17.0, 0.0), fish + Vector2(20.0, 6.0), Color(0.92, 0.95, 0.98), 1.5)
	_box(Rect2(box.position.x + 8.0, box.position.y + 12.0, box.size.x - 16.0, 18.0), Color(0.09, 0.07, 0.11, 0.85), 4)
	var font: Font = ThemeDB.fallback_font
	draw_string(
		font,
		box.position + Vector2(0.0, 25.0),
		"CHATS",
		HORIZONTAL_ALIGNMENT_CENTER,
		box.size.x,
		14,
		Color(1.0, 0.82, 0.40)
	)


# --- Les cordes et les pastilles des chats suspendus ---------------------
func _draw_palette_ropes() -> void:
	var palette: Array = _geom.get("palette", [])
	for i in palette.size():
		var entry: Dictionary = palette[i]
		var cat_pos: Vector2 = entry.get("pos", Vector2.ZERO)
		var cat_size: Vector2 = entry.get("size", Vector2(84.0, 80.0))
		var rope_top: float = float(entry.get("rope_top", 140.0))
		var center_x := cat_pos.x + cat_size.x * 0.5

		# Corde.
		draw_line(
			Vector2(center_x, rope_top),
			Vector2(center_x, cat_pos.y + 6.0),
			Color(0.42, 0.30, 0.19),
			3.0
		)
		draw_line(
			Vector2(center_x - 1.0, rope_top),
			Vector2(center_x - 1.0, cat_pos.y + 6.0),
			Color(0.62, 0.48, 0.32),
			1.0
		)
		# Nœud.
		draw_circle(Vector2(center_x, rope_top), 6.0, Color(0.36, 0.25, 0.15))
		draw_circle(Vector2(center_x, rope_top), 3.0, Color(0.56, 0.41, 0.26))

		# 4 pastilles = "il y a 4 chats de cette couleur d'yeux".
		var eye_index := clampi(int(entry.get("color", i)), 0, CatView.EYE_COLORS.size() - 1)
		var dot_color: Color = CatView.EYE_COLORS[eye_index]
		var dot_y := cat_pos.y + cat_size.y + 12.0
		for k in 4:
			draw_circle(
				Vector2(center_x + (float(k) - 1.5) * 13.0, dot_y),
				4.6,
				dot_color
			)
			draw_circle(
				Vector2(center_x + (float(k) - 1.5) * 13.0, dot_y),
				5.9,
				Color(0.15, 0.12, 0.19, 0.55),
				false,
				1.5
			)


# --- Panneau de commandes du bas ------------------------------------------
func _draw_bottom_panel(area: Vector2, panel_top: float) -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = PANEL_BG
	panel.corner_radius_top_left = 30
	panel.corner_radius_top_right = 30
	panel.border_width_top = 2
	panel.border_color = Color(1.0, 1.0, 1.0, 0.10)
	panel.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	panel.shadow_size = 18
	panel.shadow_offset = Vector2(0.0, -6.0)
	draw_style_box(panel, Rect2(0.0, panel_top, area.x, area.y - panel_top))

	# Liseré glacé sous la neige.
	draw_line(
		Vector2(0.0, panel_top + 12.0),
		Vector2(area.x, panel_top + 12.0),
		Color(0.55, 0.85, 1.0, 0.22),
		2.0
	)

	# Rebord : neige l'hiver, poussière dorée dans le grenier.
	if _theme == "grenier":
		for i in 17:
			var cx := area.x * (float(i) + 0.5) / 17.0
			var radius := 4.0 + 2.0 * sin(float(i) * 2.3)
			draw_circle(Vector2(cx, panel_top + 8.0), radius, Color(0.72, 0.60, 0.44, 0.55))
	else:
		for i in 17:
			var cx := area.x * (float(i) + 0.5) / 17.0
			var radius := 9.0 + 3.5 * sin(float(i) * 2.3)
			draw_circle(Vector2(cx, panel_top + 8.0), radius, Color(0.97, 0.99, 1.0, 0.95))


# --- Motif de flocon dessiné (6 branches) ---------------------------------
func _painted_snowflake(center: Vector2, radius: float, color: Color) -> void:
	for i in 3:
		var angle := PI * float(i) / 3.0
		var dir := Vector2(cos(angle), sin(angle)) * radius
		draw_line(center - dir, center + dir, color, 1.5, true)
	for i in 6:
		var angle := PI * float(i) / 3.0
		var tip := center + Vector2(cos(angle), sin(angle)) * radius
		draw_circle(tip, 1.6, color)


## Rectangle arrondi (raccourci pour ne pas répéter StyleBoxFlat).
func _box(
	rect: Rect2,
	fill: Color,
	radius: int,
	border: Color = Color(0.0, 0.0, 0.0, 0.0),
	border_width: int = 0
) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(maxi(0, radius))
	if border_width > 0:
		style.set_border_width_all(border_width)
		style.border_color = border
	draw_style_box(style, rect)
