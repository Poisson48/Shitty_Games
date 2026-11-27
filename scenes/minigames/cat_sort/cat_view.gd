class_name CatView
extends Control
## ============================================================================
##  CatView — un chat de CAT SORT, entièrement dessiné en code.
## ============================================================================
##  Aucune texture, aucun emoji, aucune police d'icône : tout est fait de
##  cercles, de rectangles arrondis et de polygones.
##
##  Repère : le chat est dessiné "debout sur le bas" du Control. Ses pattes
##  touchent exactement `size.y`, ce qui permet de le poser sur une étagère et
##  de le faire rebondir (squash & stretch autour du pivot bas-centre) sans
##  jamais flotter au-dessus du bois.
##
##  v2.2 — TOUS LES CHATS SONT IDENTIQUES :
##    même robe crème, même pose, même queue, mêmes rayures, même ombre.
##    La SEULE différence visible est la COULEUR DE L'IRIS (5 teintes) :
##      0 = ambre, 1 = bleu, 2 = violet, 3 = vert, 4 = rose.
##    La logique de tri utilise `color_id`, qui désigne désormais la couleur
##    des yeux (et plus la robe).
##
##  États visuels :
##    - sélectionné : halo doré pulsé + étincelles,
##    - cible suggérée : petite étincelle verte (même couleur d'yeux),
##    - suggéré par un indice : anneau bleu glacé pulsé,
##    - mal rangé : contour rouge pulsé (retour de la validation),
##    - mystère : iris gris neutre + badge "?" tant que le chat n'a pas bougé.
## ============================================================================

# --- Les 5 couleurs d'yeux, volontairement très différentes -----------------
## Ordonnées pour être distinguables même en petit : teintes franches,
## luminances variées, jamais seulement rouge vs vert.
## Les iris sont posés sur un blanc d'œil pur et cerclés d'un liseré sombre,
## pour que la teinte reste lisible sur téléphone.
const EYE_COLORS := [
	Color(0.86, 0.44, 0.03),  # 0 — AMBRE (orange chaud)
	Color(0.05, 0.42, 0.98),  # 1 — BLEU (bleu saturé)
	Color(0.66, 0.18, 0.95),  # 2 — VIOLET (magenta froid)
	Color(0.05, 0.66, 0.30),  # 3 — VERT (vert moyen)
	Color(0.97, 0.12, 0.45),  # 4 — ROSE (magenta chaud)
]
const EYE_NAMES := ["AMBRE", "BLEU", "VIOLET", "VERT", "ROSE"]

## Robe unique, identique pour tous les chats (aucune variation de teinte).
const BODY := {
	"body": Color(0.98, 0.94, 0.87),
	"belly": Color(1.0, 1.0, 1.0),
	"stripe": Color(0.87, 0.80, 0.68),
	"pink": Color(0.98, 0.70, 0.72),
}

## Contour commun : donne le côté "dessin de pub" au chat crème.
const OUTLINE := Color(0.15, 0.12, 0.19)
## Blanc de l'œil et pupille : identiques pour tous.
const SCLERA := Color(1.0, 1.0, 0.99)
const PUPIL := Color(0.10, 0.08, 0.12)
## Iris gris neutre des chats mystère (la vraie couleur est cachée).
const MYSTERY_IRIS := Color(0.52, 0.55, 0.64)
## Contour doux du blanc de l'œil (pour le détacher de la robe crème).
const SCLERA_RIM := Color(0.62, 0.56, 0.50, 0.85)

# --- Proportions des yeux (agrandis pour rester lisibles sur téléphone) ----
## Rayon du blanc de l'œil (fraction de la largeur du chat).
const SCLERA_RADIUS := 0.105
## Rayon de l'iris coloré.
const IRIS_RADIUS := 0.075
## Rayon de la pupille.
const PUPIL_RADIUS := 0.034
## Écartement des yeux (fraction du rayon de la tête).
const EYE_DX := 0.52

# --- Données de jeu (remplies par CatSort) ---------------------------------
## Indice de COULEUR D'YEUX (0..4).
var color_id: int = 0
## Cellule courante, pour que le mini-jeu sache où renvoyer le chat.
var shelf: int = 0
var slot: int = 0

# --- États visuels ---------------------------------------------------------
var _selected: bool = false
var _hint: bool = false
var _wrong: bool = false
## Indice du jeu : anneau bleu clair qui pulse (propose un échange).
var _suggested: bool = false
## Chat mystère : iris gris neutre + "?" tant qu'il n'a pas bougé.
var mystery: bool = false
var _glow: float = 0.0
var _suggest_glow: float = 0.0
var _wrong_alpha: float = 0.0
var _glow_tween: Tween
var _suggest_tween: Tween
var _wrong_tween: Tween


# ============================================================================
#  CYCLE DE VIE
# ============================================================================
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_on_resized)
	_on_resized()


## Configure la couleur d'yeux du chat. À appeler juste après `new()`.
func setup(eye_index: int) -> void:
	color_id = clampi(eye_index, 0, EYE_COLORS.size() - 1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


## Couleur d'iris associée à l'index de tri courant.
func eye_color() -> Color:
	return EYE_COLORS[clampi(color_id, 0, EYE_COLORS.size() - 1)]


func _on_resized() -> void:
	# Pivot bas-centre : le squash garde les pattes collées à l'étagère.
	pivot_offset = Vector2(size.x * 0.5, size.y)
	queue_redraw()


# ============================================================================
#  ÉTATS VISUELS
# ============================================================================
func set_selected(value: bool) -> void:
	_selected = value
	if _glow_tween != null and _glow_tween.is_valid():
		_glow_tween.kill()
	_glow_tween = null
	if value:
		_glow = 0.4
		_glow_tween = create_tween().set_loops()
		_glow_tween.tween_method(_set_glow, 0.35, 1.0, 0.5).set_trans(Tween.TRANS_SINE)
		_glow_tween.tween_method(_set_glow, 1.0, 0.35, 0.5).set_trans(Tween.TRANS_SINE)
	else:
		_glow = 0.0
	queue_redraw()


func set_hint(value: bool) -> void:
	if _hint == value:
		return
	_hint = value
	queue_redraw()


## Indice : propose visuellement ce chat comme moitié d'un bon échange.
func set_suggested(value: bool) -> void:
	_suggested = value
	if _suggest_tween != null and _suggest_tween.is_valid():
		_suggest_tween.kill()
	_suggest_tween = null
	if value:
		_suggest_glow = 0.4
		_suggest_tween = create_tween().set_loops()
		_suggest_tween.tween_method(_set_suggest_glow, 0.35, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
		_suggest_tween.tween_method(_set_suggest_glow, 1.0, 0.35, 0.55).set_trans(Tween.TRANS_SINE)
	else:
		_suggest_glow = 0.0
	queue_redraw()


func _set_suggest_glow(value: float) -> void:
	_suggest_glow = value
	queue_redraw()


func set_wrong(value: bool) -> void:
	_wrong = value
	if _wrong_tween != null and _wrong_tween.is_valid():
		_wrong_tween.kill()
	_wrong_tween = null
	if value:
		_wrong_alpha = 1.0
		_wrong_tween = create_tween().set_loops()
		_wrong_tween.tween_method(_set_wrong_alpha, 0.35, 1.0, 0.35).set_trans(Tween.TRANS_SINE)
		_wrong_tween.tween_method(_set_wrong_alpha, 1.0, 0.35, 0.35).set_trans(Tween.TRANS_SINE)
	else:
		_wrong_alpha = 0.0
	queue_redraw()


## Passe le chat en mode "mystère" (iris gris + "?") ou le révèle.
func set_mystery(value: bool) -> void:
	if mystery == value:
		return
	mystery = value
	queue_redraw()


func is_mystery() -> bool:
	return mystery


func _set_glow(value: float) -> void:
	_glow = value
	queue_redraw()


func _set_wrong_alpha(value: float) -> void:
	_wrong_alpha = value
	queue_redraw()


# ============================================================================
#  DESSIN
# ============================================================================
func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 24.0 or h < 24.0:
		return

	var body: Color = BODY["body"]
	var belly: Color = BODY["belly"]
	var stripe: Color = BODY["stripe"]
	var pink: Color = BODY["pink"]

	_draw_body(w, h, body, belly, stripe, pink)
	# Le SEUL élément qui change d'un chat à l'autre : l'iris.
	_draw_eyes(w, h, MYSTERY_IRIS if mystery else eye_color())
	if mystery:
		_draw_mystery_badge(w, h)
	_draw_overlays(w, h)


# --- Le corps : strictement identique pour tous les chats -------------------
func _draw_body(w: float, h: float, body: Color, belly: Color, stripe: Color, pink: Color) -> void:
	var cx := w * 0.5
	var head_y := h * 0.36
	var head_r := w * 0.25

	# --- Ombre au sol (ellipse obtenue par transformation) ----------------
	draw_set_transform(Vector2(cx, h * 0.965), 0.0, Vector2(1.0, 0.30))
	draw_circle(Vector2.ZERO, w * 0.34, Color(0.06, 0.09, 0.16, 0.26))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# --- Queue (derrière le corps) ----------------------------------------
	var tail := PackedVector2Array([
		Vector2(w * 0.22, h * 0.80),
		Vector2(w * 0.05, h * 0.64),
		Vector2(w * 0.09, h * 0.46),
		Vector2(w * 0.21, h * 0.42),
	])
	draw_polyline(tail, OUTLINE, maxf(5.0, w * 0.085), true)
	draw_polyline(tail, stripe, maxf(3.0, w * 0.052), true)

	# --- Oreilles (derrière la tête) --------------------------------------
	_ear(cx, head_y, head_r, -1.0, body, pink)
	_ear(cx, head_y, head_r, 1.0, body, pink)

	# --- Corps ------------------------------------------------------------
	_box(
		Rect2(w * 0.14, h * 0.46, w * 0.72, h * 0.50),
		body,
		int(maxf(6.0, w * 0.15)),
		OUTLINE,
		maxi(2, int(w * 0.026))
	)
	# Ventre clair (donne du volume, sans contour).
	_box(
		Rect2(w * 0.31, h * 0.55, w * 0.38, h * 0.32),
		belly,
		int(maxf(5.0, w * 0.12))
	)
	# Rayures discrètes (identiques sur tous les chats).
	for k in 2:
		var sy := h * (0.60 + 0.09 * float(k))
		draw_line(
			Vector2(w * 0.19, sy),
			Vector2(w * 0.30, sy + h * 0.035),
			Color(stripe.r, stripe.g, stripe.b, 0.55),
			maxf(2.0, w * 0.022),
			true
		)
	# Pattes avant posées sur l'étagère.
	for side in [-1.0, 1.0]:
		var paw_x: float = cx + side * w * 0.17 - w * 0.085
		_box(
			Rect2(paw_x, h * 0.86, w * 0.17, h * 0.13),
			body,
			int(maxf(4.0, w * 0.06)),
			OUTLINE,
			2
		)
		for toe in 2:
			var toe_x := paw_x + w * (0.055 + 0.055 * float(toe))
			draw_line(
				Vector2(toe_x, h * 0.90),
				Vector2(toe_x, h * 0.965),
				Color(OUTLINE.r, OUTLINE.g, OUTLINE.b, 0.55),
				maxf(1.0, w * 0.012)
			)

	# --- Tête -------------------------------------------------------------
	draw_circle(Vector2(cx, head_y), head_r + maxf(2.0, w * 0.026), OUTLINE)
	draw_circle(Vector2(cx, head_y), head_r, body)
	# Museau clair.
	draw_circle(Vector2(cx, head_y + head_r * 0.34), head_r * 0.56, belly)
	# Rayures du front (identiques pour tous).
	for k in 3:
		var sx := cx + (float(k) - 1.0) * head_r * 0.30
		draw_line(
			Vector2(sx, head_y - head_r * 0.78),
			Vector2(sx, head_y - head_r * 0.34),
			Color(stripe.r, stripe.g, stripe.b, 0.70),
			maxf(2.0, w * 0.026),
			true
		)

	# --- Truffe, bouche, moustaches ---------------------------------------
	var nose_y := head_y + head_r * 0.40
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - w * 0.036, nose_y),
		Vector2(cx + w * 0.036, nose_y),
		Vector2(cx, nose_y + w * 0.040),
	]), pink)
	for mouth_side in [-1.0, 1.0]:
		draw_line(
			Vector2(cx, nose_y + w * 0.038),
			Vector2(cx + mouth_side * w * 0.050, nose_y + w * 0.078),
			Color(OUTLINE.r, OUTLINE.g, OUTLINE.b, 0.85),
			maxf(1.0, w * 0.014),
			true
		)
	for side in [-1.0, 1.0]:
		for k in 3:
			var whisker_y := nose_y + w * (0.004 + 0.030 * float(k))
			draw_line(
				Vector2(cx + side * head_r * 0.30, whisker_y),
				Vector2(cx + side * head_r * 1.02, whisker_y + w * (0.026 * float(k) - 0.012)),
				Color(1.0, 1.0, 1.0, 0.55),
				maxf(1.0, w * 0.011),
				true
			)
	# Joues roses.
	for side in [-1.0, 1.0]:
		draw_circle(
			Vector2(cx + side * head_r * 0.68, head_y + head_r * 0.40),
			w * 0.048,
			Color(pink.r, pink.g, pink.b, 0.35)
		)


# --- Les yeux : grands, blancs, iris très coloré (seul différenciateur) -----
func _draw_eyes(w: float, h: float, iris: Color) -> void:
	var cx := w * 0.5
	var head_y := h * 0.36
	var head_r := w * 0.25
	var eye_dx := head_r * EYE_DX
	var eye_y := head_y + head_r * 0.02
	var sclera_r := w * SCLERA_RADIUS
	var iris_r := w * IRIS_RADIUS
	var pupil_r := w * PUPIL_RADIUS

	for side in [-1.0, 1.0]:
		var eye_center := Vector2(cx + side * eye_dx, eye_y)
		# Liseré doux pour détacher le blanc de l'œil de la robe crème.
		draw_circle(eye_center, sclera_r + maxf(1.5, w * 0.012), SCLERA_RIM)
		draw_circle(eye_center, sclera_r, SCLERA)
		# Iris : gros, avec un fin liseré sombre pour bien lire la teinte.
		var iris_center := eye_center + Vector2(0.0, w * 0.004)
		draw_circle(iris_center, iris_r + maxf(1.0, w * 0.010), OUTLINE)
		draw_circle(iris_center, iris_r, iris)
		# Pupille + reflet.
		draw_circle(iris_center + Vector2(0.0, w * 0.006), pupil_r, PUPIL)
		draw_circle(
			eye_center + Vector2(-w * 0.024, -w * 0.026),
			w * 0.017,
			Color(1.0, 1.0, 1.0, 0.96)
		)


# --- Badge "?" des chats mystère (iris gris neutre, vraie couleur cachée) --
func _draw_mystery_badge(w: float, h: float) -> void:
	var cx := w * 0.5
	var badge_center := Vector2(cx, h * 0.705)
	draw_circle(badge_center, w * 0.145, OUTLINE)
	draw_circle(badge_center, w * 0.125, Color(0.80, 0.92, 1.0))
	var font: Font = ThemeDB.fallback_font
	var font_size := int(maxf(14.0, w * 0.27))
	draw_string(
		font,
		Vector2(0.0, badge_center.y + font_size * 0.36),
		"?",
		HORIZONTAL_ALIGNMENT_CENTER,
		w,
		font_size,
		Color(0.16, 0.22, 0.34)
	)
	_sparkle(Vector2(w * 0.22, h * 0.55), w * 0.035, Color(0.85, 0.96, 1.0, 0.85))
	_sparkle(Vector2(w * 0.78, h * 0.60), w * 0.030, Color(0.85, 0.96, 1.0, 0.85))


## Halo de sélection, marqueur de cible et contour d'erreur (communs à toutes
## les apparences : robe normale et chat mystère).
func _draw_overlays(w: float, h: float) -> void:
	# --- État : sélectionné (halo doré + étincelles) ----------------------
	if _selected and _glow > 0.02:
		var halo := StyleBoxFlat.new()
		halo.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		halo.set_corner_radius_all(18)
		halo.set_border_width_all(4)
		halo.border_color = Color(1.0, 0.82, 0.30, 0.30 + 0.60 * _glow)
		halo.shadow_color = Color(1.0, 0.82, 0.30, 0.22 * _glow)
		halo.shadow_size = int(10.0 + 8.0 * _glow)
		draw_style_box(halo, Rect2(3.0, 3.0, w - 6.0, h - 6.0))
		_sparkle(Vector2(w * 0.90, h * 0.12), w * 0.055 * (0.7 + 0.3 * _glow))
		_sparkle(Vector2(w * 0.09, h * 0.32), w * 0.040 * (0.7 + 0.3 * _glow))

	# --- État : suggéré par un indice (anneau bleu glacé) ------------------
	if _suggested and _suggest_glow > 0.02:
		var suggest := StyleBoxFlat.new()
		suggest.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		suggest.set_corner_radius_all(18)
		suggest.set_border_width_all(4)
		suggest.border_color = Color(0.55, 0.93, 1.0, 0.30 + 0.60 * _suggest_glow)
		suggest.shadow_color = Color(0.45, 0.88, 1.0, 0.30 * _suggest_glow)
		suggest.shadow_size = int(9.0 + 9.0 * _suggest_glow)
		draw_style_box(suggest, Rect2(2.0, 2.0, w - 4.0, h - 4.0))
		_sparkle(Vector2(w * 0.86, h * 0.86), w * 0.045, Color(0.70, 0.97, 1.0, 0.95))

	# --- État : cible suggérée (même couleur d'yeux) ----------------------
	if _hint:
		_sparkle(Vector2(w * 0.88, h * 0.10), w * 0.050, Color(0.45, 1.0, 0.55, 0.95))

	# --- État : mal rangé (contour rouge) ---------------------------------
	if _wrong and _wrong_alpha > 0.02:
		var bad := StyleBoxFlat.new()
		bad.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		bad.set_corner_radius_all(18)
		bad.set_border_width_all(4)
		bad.border_color = Color(1.0, 0.30, 0.30, 0.35 + 0.55 * _wrong_alpha)
		bad.shadow_color = Color(1.0, 0.20, 0.20, 0.25 * _wrong_alpha)
		bad.shadow_size = int(8.0 + 8.0 * _wrong_alpha)
		draw_style_box(bad, Rect2(3.0, 3.0, w - 6.0, h - 6.0))


# ============================================================================
#  PETITS UTILITAIRES DE DESSIN
# ============================================================================
## Rectangle arrondi (StyleBoxFlat à la volée), avec contour optionnel.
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


## Une oreille triangulaire (contour + garniture + intérieur rose).
func _ear(cx: float, head_y: float, head_r: float, side: float, body: Color, pink: Color) -> void:
	var outer := PackedVector2Array([
		Vector2(cx + side * head_r * 0.98, head_y - head_r * 0.10),
		Vector2(cx + side * head_r * 0.66, head_y - head_r * 1.22),
		Vector2(cx + side * head_r * 0.02, head_y - head_r * 0.46),
	])
	draw_colored_polygon(outer, OUTLINE)

	var centroid := (outer[0] + outer[1] + outer[2]) / 3.0
	var inner := PackedVector2Array()
	for point in outer:
		inner.append(point.lerp(centroid, 0.24))
	draw_colored_polygon(inner, body)

	var inner_pink := PackedVector2Array()
	for point in outer:
		inner_pink.append(point.lerp(centroid, 0.52))
	draw_colored_polygon(inner_pink, pink)


## Petite étoile à 4 branches (étincelle).
func _sparkle(center: Vector2, radius: float, color: Color = Color(1.0, 0.94, 0.66, 0.95)) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0.0, -radius),
		center + Vector2(radius * 0.24, -radius * 0.24),
		center + Vector2(radius, 0.0),
		center + Vector2(radius * 0.24, radius * 0.24),
		center + Vector2(0.0, radius),
		center + Vector2(-radius * 0.24, radius * 0.24),
		center + Vector2(-radius, 0.0),
		center + Vector2(-radius * 0.24, -radius * 0.24),
	]), color)
