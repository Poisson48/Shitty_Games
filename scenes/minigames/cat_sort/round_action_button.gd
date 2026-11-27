class_name CatActionButton
extends Button
## ============================================================================
##  CatActionButton — les boutons ronds façon "pub mobile".
## ============================================================================
##  C'est un vrai Button (donc cliquable au doigt via emulate_mouse_from_touch,
##  accessible au clavier, avec les signaux pressed/button_down...), mais ses
##  stylebox sont vidées : tout le visuel est dessiné dans _draw().
##
##  Chaque bouton affiche :
##    - un disque glacé avec reflet,
##    - une icône dessinée (retour / étagère triée / chats qui grimpent / loupe),
##    - sa légende (ANNULER / TRIER / PERCHER / INDICE),
##    - une pastille avec le nombre de charges restantes.
## ============================================================================

const KIND_UNDO := 0
const KIND_SORT := 1
const KIND_PERCH := 2
const KIND_HINT := 3

const INK := Color(0.09, 0.07, 0.12)
const ICON_LIGHT := Color(1.0, 1.0, 1.0, 0.95)
const BADGE_BG := Color(0.06, 0.05, 0.09, 0.92)

var kind: int = KIND_UNDO
var charges: int = 1
var max_charges: int = 1

var _hover: bool = false
var _feedback_tween: Tween


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# On neutralise complètement le rendu par défaut de Button.
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 0.0))

	resized.connect(_on_resized)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	button_down.connect(_on_press_feedback.bind(true))
	button_up.connect(_on_press_feedback.bind(false))
	_on_resized()


## Change le nombre de charges affiché et redessine la pastille.
func set_charges(value: int) -> void:
	charges = maxi(0, value)
	queue_redraw()


func _on_resized() -> void:
	pivot_offset = size * 0.5
	queue_redraw()


func _on_hover(entering: bool) -> void:
	_hover = entering
	queue_redraw()


func _on_press_feedback(down: bool) -> void:
	if _feedback_tween != null and _feedback_tween.is_valid():
		_feedback_tween.kill()
	_feedback_tween = create_tween()
	_feedback_tween.tween_property(self, "scale", Vector2(0.93, 0.93) if down else Vector2.ONE, 0.08) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	queue_redraw()


# ============================================================================
#  DESSIN
# ============================================================================
func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 40.0 or h < 40.0:
		return

	var center := Vector2(w * 0.5, h * 0.5)
	var radius := minf(w, h) * 0.5 - 4.0
	var base := _base_color()
	if disabled:
		base = base.darkened(0.42)
	elif _hover:
		base = base.lightened(0.12)
	if button_pressed and not disabled:
		base = base.darkened(0.16)

	# Ombre portée.
	draw_circle(center + Vector2(0.0, 7.0), radius, Color(0.03, 0.05, 0.10, 0.42))
	# Anneau extérieur clair puis disque coloré.
	draw_circle(center, radius, Color(1.0, 1.0, 1.0, 0.20))
	draw_circle(center, radius - 5.0, base)
	# Reflet glacé en haut.
	draw_arc(
		center + Vector2(0.0, -radius * 0.08),
		radius * 0.68,
		PI * 1.10,
		PI * 1.92,
		26,
		Color(1.0, 1.0, 1.0, 0.30),
		maxf(2.0, radius * 0.10),
		true
	)

	# Icône.
	_draw_icon(center + Vector2(0.0, -radius * 0.16), radius * 0.46)

	# Légende.
	var font: Font = ThemeDB.fallback_font
	var caption := "ANNULER"
	match kind:
		KIND_SORT:
			caption = "TRIER"
		KIND_PERCH:
			caption = "PERCHER"
		KIND_HINT:
			caption = "INDICE"
	var font_size := int(clampf(radius * 0.27, 12.0, 18.0))
	var caption_color := Color(1.0, 1.0, 1.0, 0.95 if not disabled else 0.45)
	draw_string(
		font,
		Vector2(0.0, center.y + radius * 0.60 + font_size * 0.36),
		caption,
		HORIZONTAL_ALIGNMENT_CENTER,
		w,
		font_size,
		caption_color
	)

	# Pastille de charges (en haut à droite, comme une notification).
	var badge := Vector2(w * 0.79, h * 0.21)
	draw_circle(badge, radius * 0.30, BADGE_BG)
	draw_circle(badge, radius * 0.26, _badge_color())
	var badge_size := int(clampf(radius * 0.36, 13.0, 20.0))
	draw_string(
		font,
		Vector2(badge.x - radius * 0.32, badge.y + badge_size * 0.36),
		str(charges),
		HORIZONTAL_ALIGNMENT_CENTER,
		radius * 0.64,
		badge_size,
		INK
	)


# ============================================================================
#  ICÔNES
# ============================================================================
func _draw_icon(center: Vector2, r: float) -> void:
	match kind:
		KIND_UNDO:
			_draw_undo_icon(center, r)
		KIND_SORT:
			_draw_sort_icon(center, r)
		KIND_PERCH:
			_draw_perch_icon(center, r)
		KIND_HINT:
			_draw_hint_icon(center, r)


func _draw_undo_icon(center: Vector2, r: float) -> void:
	var icon_color := ICON_LIGHT
	var arc_radius := r * 0.78
	var start_angle := -0.40 * PI
	var end_angle := 1.30 * PI
	draw_arc(center, arc_radius, start_angle, end_angle, 30, icon_color, maxf(2.0, r * 0.18), true)

	# Pointe de flèche au DÉBUT de l'arc, orientée vers l'arrière (retour).
	var tip := center + Vector2(cos(start_angle), sin(start_angle)) * arc_radius
	var radial := Vector2(cos(start_angle), sin(start_angle))
	var tangent := Vector2(-sin(start_angle), cos(start_angle))
	var backward := -tangent
	draw_colored_polygon(PackedVector2Array([
		tip + backward * r * 0.46,
		tip + radial * r * 0.34,
		tip - radial * r * 0.34,
	]), icon_color)


func _draw_sort_icon(center: Vector2, r: float) -> void:
	# Une mini-étagère avec 4 couleurs d'yeux bien rangées.
	var shelf_y := center.y + r * 0.30
	var dot_radius := r * 0.21
	for k in 4:
		var eye_tint: Color = CatView.EYE_COLORS[k]
		var dot_center := Vector2(center.x + (float(k) - 1.5) * r * 0.54, shelf_y - dot_radius * 0.6)
		draw_circle(dot_center, dot_radius + 2.0, INK)
		draw_circle(dot_center, dot_radius, eye_tint)
	# Planche.
	draw_line(
		Vector2(center.x - r * 0.98, shelf_y + dot_radius * 0.5),
		Vector2(center.x + r * 0.98, shelf_y + dot_radius * 0.5),
		ICON_LIGHT,
		maxf(2.0, r * 0.15)
	)
	# Étincelle de réussite.
	draw_colored_polygon(PackedVector2Array([
		Vector2(center.x + r * 0.62, center.y - r * 0.92),
		Vector2(center.x + r * 0.74, center.y - r * 0.54),
		Vector2(center.x + r * 0.94, center.y - r * 0.44),
		Vector2(center.x + r * 0.72, center.y - r * 0.28),
		Vector2(center.x + r * 0.62, center.y - r * 0.02),
		Vector2(center.x + r * 0.52, center.y - r * 0.30),
		Vector2(center.x + r * 0.30, center.y - r * 0.42),
		Vector2(center.x + r * 0.50, center.y - r * 0.56),
	]), Color(1.0, 0.94, 0.66, 0.96))


func _draw_perch_icon(center: Vector2, r: float) -> void:
	# Trois chevrons qui montent : les chats grimpent sur leur étagère.
	for k in 3:
		var y := center.y + r * 0.42 - float(k) * r * 0.42
		var width := r * (0.55 - 0.08 * float(k))
		draw_polyline(PackedVector2Array([
			Vector2(center.x - width, y),
			Vector2(center.x, y - r * 0.30),
			Vector2(center.x + width, y),
		]), ICON_LIGHT, maxf(2.0, r * 0.15), true)


func _draw_hint_icon(center: Vector2, r: float) -> void:
	# Loupe : "regarde, l'indice est là".
	var lens_center := center + Vector2(-r * 0.14, -r * 0.16)
	var lens_radius := r * 0.58
	draw_circle(lens_center, lens_radius - r * 0.14, Color(1.0, 1.0, 1.0, 0.22))
	draw_arc(lens_center, lens_radius, 0.0, TAU, 26, ICON_LIGHT, maxf(2.0, r * 0.18), true)
	var handle_start := lens_center + Vector2(0.7071, 0.7071) * lens_radius
	draw_line(
		handle_start,
		handle_start + Vector2(r * 0.42, r * 0.42),
		ICON_LIGHT,
		maxf(2.0, r * 0.20),
		true
	)
	# Étincelle de bonne idée.
	draw_colored_polygon(PackedVector2Array([
		Vector2(center.x + r * 0.62, center.y - r * 0.88),
		Vector2(center.x + r * 0.72, center.y - r * 0.56),
		Vector2(center.x + r * 0.98, center.y - r * 0.46),
		Vector2(center.x + r * 0.72, center.y - r * 0.34),
		Vector2(center.x + r * 0.60, center.y - r * 0.04),
		Vector2(center.x + r * 0.50, center.y - r * 0.32),
		Vector2(center.x + r * 0.26, center.y - r * 0.44),
		Vector2(center.x + r * 0.48, center.y - r * 0.58),
	]), Color(1.0, 0.96, 0.72, 0.96))


func _base_color() -> Color:
	match kind:
		KIND_SORT:
			return Color(0.98, 0.80, 0.36)
		KIND_PERCH:
			return Color(0.96, 0.52, 0.68)
		KIND_HINT:
			return Color(0.34, 0.78, 0.94)
		_:
			return Color(0.40, 0.66, 0.92)


func _badge_color() -> Color:
	match kind:
		KIND_SORT:
			return Color(1.0, 0.94, 0.66)
		KIND_PERCH:
			return Color(1.0, 0.82, 0.90)
		KIND_HINT:
			return Color(0.78, 0.96, 1.0)
		_:
			return Color(0.74, 0.88, 1.0)
