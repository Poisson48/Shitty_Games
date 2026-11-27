class_name UpgradeCard
extends Button
## ============================================================================
##  UpgradeCard — une carte d'amélioration proposée entre deux vagues.
## ============================================================================
##  Gros bouton tactile (>= 64 px de haut) avec :
##    - une icône dessinée en code à gauche (aucune texture, aucun emoji),
##    - un titre lisible,
##    - une description courte,
##    - une couleur d'accent propre à l'amélioration.
##
##  Le mini-jeu appelle setup_choice(option) pour configurer la carte puis
##  connecte le signal pressed() à sa propre logique.
## ============================================================================

const CARD_HEIGHT := 150.0

## Dictionnaire de l'option affichée (id, title, desc, icon, accent).
var option: Dictionary = {}

var _icon: UpgradeIcon
var _title: Label
var _desc: Label


func _ready() -> void:
	custom_minimum_size = Vector2(0.0, CARD_HEIGHT)
	focus_mode = Control.FOCUS_NONE
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = false

	_icon = UpgradeIcon.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.position = Vector2(24.0, 27.0)
	_icon.size = Vector2(96.0, 96.0)
	add_child(_icon)

	_title = ShittyStyle.make_label("", 29, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.position = Vector2(136.0, 22.0)
	_title.size = Vector2(470.0, 44.0)
	add_child(_title)

	_desc = ShittyStyle.make_label("", 19, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc.position = Vector2(136.0, 68.0)
	_desc.size = Vector2(470.0, 62.0)
	add_child(_desc)


## Configure la carte avec une option du pool d'améliorations.
func setup_choice(choice: Dictionary) -> void:
	option = choice
	var accent: Color = choice.get("accent", ShittyStyle.YELLOW)
	_title.text = String(choice.get("title", "AMÉLIORATION"))
	_desc.text = String(choice.get("desc", ""))
	_icon.kind = String(choice.get("icon", "points"))
	_icon.accent = accent
	_apply_styles(accent)


func _apply_styles(accent: Color) -> void:
	var border := Color(accent.r, accent.g, accent.b, 0.85)
	add_theme_stylebox_override("normal",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT, 22, border, 3))
	add_theme_stylebox_override("hover",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT.lightened(0.10), 22, accent, 4))
	add_theme_stylebox_override("pressed",
		ShittyStyle.panel_style(ShittyStyle.PANEL, 22, accent, 5))
	add_theme_stylebox_override("focus",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT, 22, border, 3))


# ============================================================================
#  ICÔNE DESSINÉE EN CODE
# ============================================================================
class UpgradeIcon extends Control:
	## Type d'icône ("damage", "cadence", "goose", "heart", "dino",
	## "double", "points").
	var kind: String = "points"
	var accent: Color = Color(1.0, 0.82, 0.4)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var center := Vector2(w * 0.5, h * 0.5)
		# Halo de fond coloré.
		draw_circle(center, minf(w, h) * 0.48, Color(accent.r, accent.g, accent.b, 0.14))
		draw_circle(center, minf(w, h) * 0.32, Color(accent.r, accent.g, accent.b, 0.10))

		match kind:
			"damage":
				_paint_damage(center)
			"cadence":
				_paint_cadence(center)
			"goose":
				_paint_goose(center)
			"heart":
				_paint_heart(center)
			"dino":
				_paint_dino(center)
			"double":
				_paint_double(center)
			"range":
				_paint_range(center)
			_:
				_paint_coin(center)

	# --- Balle renforcée ---------------------------------------------------
	func _paint_damage(center: Vector2) -> void:
		draw_line(center + Vector2(-24.0, 26.0), center + Vector2(14.0, -16.0),
			Color(0.10, 0.08, 0.14), 12.0)
		draw_line(center + Vector2(-22.0, 24.0), center + Vector2(12.0, -14.0),
			accent, 7.0)
		draw_circle(center + Vector2(16.0, -20.0), 8.0, Color(1.0, 0.97, 0.85))
		# Petit "+" blanc.
		draw_line(center + Vector2(24.0, 22.0), center + Vector2(40.0, 22.0), Color.WHITE, 5.0)
		draw_line(center + Vector2(32.0, 14.0), center + Vector2(32.0, 30.0), Color.WHITE, 5.0)

	# --- Cadence : chevrons de vitesse + éclair ---------------------------
	func _paint_cadence(center: Vector2) -> void:
		for i in 3:
			var x := center.x - 24.0 + float(i) * 18.0
			draw_line(Vector2(x, center.y - 18.0), Vector2(x + 14.0, center.y),
				Color(accent.r, accent.g, accent.b, 0.45 + 0.18 * float(i)), 6.0)
			draw_line(Vector2(x + 14.0, center.y), Vector2(x, center.y + 18.0),
				Color(accent.r, accent.g, accent.b, 0.45 + 0.18 * float(i)), 6.0)
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(22.0, -26.0),
			center + Vector2(38.0, -26.0),
			center + Vector2(22.0, -2.0),
			center + Vector2(32.0, -2.0),
			center + Vector2(14.0, 28.0),
			center + Vector2(22.0, 2.0),
			center + Vector2(10.0, 2.0),
		]), Color(1.0, 1.0, 0.88))

	# --- Deux oies --------------------------------------------------------
	func _paint_goose(center: Vector2) -> void:
		_goose_blob(center + Vector2(-16.0, 6.0), 1.0)
		_goose_blob(center + Vector2(16.0, -8.0), 0.85)

	func _goose_blob(origin: Vector2, factor: float) -> void:
		draw_circle(origin + Vector2(0.0, 6.0), 17.0 * factor, Color(0.10, 0.08, 0.14))
		draw_circle(origin + Vector2(0.0, 6.0), 14.0 * factor, Color(0.97, 0.97, 1.0))
		draw_circle(origin + Vector2(9.0, -6.0) * factor, 8.0 * factor, Color(0.10, 0.08, 0.14))
		draw_circle(origin + Vector2(9.0, -6.0) * factor, 7.0 * factor, Color(0.97, 0.97, 1.0))
		draw_colored_polygon(PackedVector2Array([
			origin + Vector2(15.0, -9.0) * factor,
			origin + Vector2(25.0, -5.0) * factor,
			origin + Vector2(15.0, -2.0) * factor,
		]), Color(1.0, 0.62, 0.15))

	# --- Cœur -------------------------------------------------------------
	func _paint_heart(center: Vector2) -> void:
		_heart_shape(center, 34.0, Color(0.10, 0.05, 0.08))
		_heart_shape(center, 28.0, ShittyStyle.PINK)
		draw_circle(center + Vector2(-9.0, -10.0), 5.0, Color(1.0, 0.85, 0.90, 0.85))

	func _heart_shape(center: Vector2, s: float, color: Color) -> void:
		draw_circle(center + Vector2(-s * 0.30, -s * 0.12), s * 0.36, color)
		draw_circle(center + Vector2(s * 0.30, -s * 0.12), s * 0.36, color)
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(-s * 0.62, s * 0.02),
			center + Vector2(s * 0.62, s * 0.02),
			center + Vector2(0.0, s * 0.78),
		]), color)

	# --- Tête de dinosaure ------------------------------------------------
	func _paint_dino(center: Vector2) -> void:
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(-30.0, 8.0),
			center + Vector2(-22.0, -26.0),
			center + Vector2(18.0, -30.0),
			center + Vector2(32.0, 0.0),
			center + Vector2(18.0, 12.0),
			center + Vector2(20.0, 30.0),
			center + Vector2(-18.0, 30.0),
		]), Color(0.30, 0.72, 0.34))
		# Mâchoire / dents.
		draw_line(center + Vector2(-14.0, 18.0), center + Vector2(26.0, 14.0),
			Color(0.98, 0.97, 0.90), 6.0)
		for i in 3:
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-4.0 + float(i) * 10.0, 8.0),
				center + Vector2(2.0 + float(i) * 10.0, 18.0),
				center + Vector2(8.0 + float(i) * 10.0, 8.0),
			]), Color(0.98, 0.97, 0.90))
		# Œil.
		draw_circle(center + Vector2(8.0, -12.0), 7.0, Color(1.0, 0.86, 0.25))
		draw_circle(center + Vector2(10.0, -11.0), 3.0, Color(0.05, 0.10, 0.06))
		# Petites épines.
		for i in 3:
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-22.0 + float(i) * 14.0, -24.0),
				center + Vector2(-16.0 + float(i) * 14.0, -36.0),
				center + Vector2(-10.0 + float(i) * 14.0, -24.0),
			]), Color(0.17, 0.46, 0.22))

	# --- Double tir -------------------------------------------------------
	func _paint_double(center: Vector2) -> void:
		_bullet_shape(center + Vector2(-14.0, 0.0))
		_bullet_shape(center + Vector2(14.0, 0.0))

	func _bullet_shape(origin: Vector2) -> void:
		draw_line(origin + Vector2(-18.0, 24.0), origin + Vector2(8.0, -18.0),
			Color(0.10, 0.08, 0.14), 11.0)
		draw_line(origin + Vector2(-16.0, 22.0), origin + Vector2(6.0, -16.0),
			accent, 6.0)
		draw_circle(origin + Vector2(9.0, -20.0), 7.0, Color(1.0, 0.97, 0.85))

	# --- Portée : ondes concentriques -------------------------------------
	func _paint_range(center: Vector2) -> void:
		for i in 3:
			var radius := 14.0 + float(i) * 11.0
			draw_arc(center + Vector2(-4.0, 26.0), radius, -1.35, -0.20, 18,
				Color(accent.r, accent.g, accent.b, 0.90 - float(i) * 0.22), 4.0)
		# Petite flèche vers la droite.
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(20.0, -18.0),
			center + Vector2(38.0, -8.0),
			center + Vector2(20.0, 2.0),
		]), Color(1.0, 1.0, 0.90))
		draw_circle(center + Vector2(-4.0, 26.0), 5.0, Color(1.0, 0.97, 0.85))

	# --- Pièce / points ---------------------------------------------------
	func _paint_coin(center: Vector2) -> void:
		draw_circle(center + Vector2(0.0, 3.0), 32.0, Color(0.45, 0.28, 0.05))
		draw_circle(center, 32.0, ShittyStyle.YELLOW)
		draw_circle(center, 25.0, ShittyStyle.YELLOW.darkened(0.10))
		var font := ThemeDB.fallback_font
		if font != null:
			draw_string(font, center + Vector2(-12.0, 14.0), "$",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(0.22, 0.13, 0.02))
		else:
			draw_rect(Rect2(center + Vector2(-8.0, -8.0), Vector2(16.0, 26.0)),
				Color(0.22, 0.13, 0.02))
