class_name BuildCard
extends Button
## ============================================================================
##  BuildCard — une carte de la barre de construction (bas de l'écran).
## ============================================================================
##  Affiche une oie achetable : icône dessinée en code, nom, coût en or et
##  mini-stats (dégâts / cadence / portée). Le bouton passe en "désactivé"
##  quand le joueur n'a pas assez d'or, mais le coût reste lisible.
## ============================================================================

const CARD_HEIGHT := 84.0

var tower_id: StringName = &"recrue"

var _icon: TowerIcon
var _name_label: Label
var _cost_label: Label
var _stats_label: Label


func _ready() -> void:
	custom_minimum_size = Vector2(0.0, CARD_HEIGHT)
	focus_mode = Control.FOCUS_NONE
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = false

	_icon = TowerIcon.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.position = Vector2(10.0, 12.0)
	_icon.size = Vector2(60.0, 60.0)
	add_child(_icon)

	_name_label = ShittyStyle.make_label("", 17, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.position = Vector2(78.0, 6.0)
	_name_label.size = Vector2(220.0, 26.0)
	add_child(_name_label)

	_cost_label = ShittyStyle.make_label("", 17, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_LEFT)
	_cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cost_label.position = Vector2(78.0, 32.0)
	_cost_label.size = Vector2(220.0, 26.0)
	add_child(_cost_label)

	_stats_label = ShittyStyle.make_label("", 11, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	_stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_label.position = Vector2(78.0, 58.0)
	_stats_label.size = Vector2(230.0, 20.0)
	add_child(_stats_label)

	resized.connect(_on_resized)


func _on_resized() -> void:
	_name_label.size = Vector2(maxf(40.0, size.x - 90.0), 26.0)
	_cost_label.size = Vector2(maxf(40.0, size.x - 90.0), 26.0)
	_stats_label.size = Vector2(maxf(60.0, size.x - 84.0), 20.0)


## Configure la carte à partir des stats d'un type d'oie.
func setup(p_tower_id: StringName, data: Dictionary) -> void:
	tower_id = p_tower_id
	_name_label.text = String(data.get("name", "OIE"))
	_stats_label.text = "DGT %d  ·  CAD %0.2fs  ·  %d px" % [
		int(data.get("damage", 1)),
		float(data.get("fire_rate", 1.0)),
		int(data.get("range", 200.0))
	]
	var accent: Color = data.get("accent", ShittyStyle.YELLOW)
	_icon.tower_id = p_tower_id
	_icon.accent = accent
	_apply_styles(accent)
	queue_redraw()


func _apply_styles(accent: Color) -> void:
	var border := Color(accent.r, accent.g, accent.b, 0.75)
	add_theme_stylebox_override("normal",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT, 16, border, 2))
	add_theme_stylebox_override("hover",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT.lightened(0.10), 16, accent, 3))
	add_theme_stylebox_override("pressed",
		ShittyStyle.panel_style(ShittyStyle.PANEL, 16, accent, 4))
	add_theme_stylebox_override("focus",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT, 16, border, 2))
	add_theme_stylebox_override("disabled",
		ShittyStyle.panel_style(ShittyStyle.PANEL, 16, Color(accent.r, accent.g, accent.b, 0.25), 2))


## Affiche le coût (0 => "OFFERTE", la 1re recrue est gratuite).
func set_cost(cost: int) -> void:
	_cost_label.text = "OFFERTE" if cost <= 0 else "%d OR" % cost
	_cost_label.add_theme_color_override(
		"font_color",
		ShittyStyle.GREEN if cost <= 0 else ShittyStyle.YELLOW
	)


## Active/désactive la carte selon l'or disponible.
func set_affordable(affordable: bool) -> void:
	disabled = not affordable
	modulate = Color.WHITE if affordable else Color(1.0, 1.0, 1.0, 0.72)


# ============================================================================
#  ICÔNE DE L'OIE DESSINÉE EN CODE
# ============================================================================
class TowerIcon extends Control:
	var tower_id: StringName = &"recrue"
	var accent: Color = Color(1.0, 0.82, 0.4)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var center := Vector2(w * 0.5, h * 0.5)
		# Halo coloré.
		draw_circle(center, minf(w, h) * 0.48, Color(accent.r, accent.g, accent.b, 0.16))

		var body_center := center + Vector2(-2.0, 4.0)
		# Ombre.
		draw_circle(body_center + Vector2(0.0, 18.0), 14.0, Color(0.0, 0.0, 0.0, 0.30))
		# Corps blanc.
		draw_circle(body_center, 13.0, Color(0.10, 0.08, 0.14))
		draw_circle(body_center, 11.0, Color(0.97, 0.97, 1.0))
		# Tête.
		draw_circle(body_center + Vector2(8.0, -13.0), 7.0, Color(0.10, 0.08, 0.14))
		draw_circle(body_center + Vector2(8.0, -13.0), 6.0, Color(0.97, 0.97, 1.0))
		# Bec.
		draw_colored_polygon(PackedVector2Array([
			body_center + Vector2(13.0, -14.0),
			body_center + Vector2(20.0, -11.0),
			body_center + Vector2(13.0, -9.0),
		]), Color(1.0, 0.62, 0.15))
		# Casque coloré.
		draw_circle(body_center + Vector2(8.0, -17.0), 5.5, accent)
		# Œil.
		draw_circle(body_center + Vector2(10.0, -14.0), 1.8, Color(0.07, 0.04, 0.10))

		# Arme distincte par type.
		match tower_id:
			&"mitrailleuse":
				draw_line(body_center + Vector2(2.0, 0.0), body_center + Vector2(24.0, -2.0),
					Color(0.13, 0.12, 0.16), 4.0)
				draw_line(body_center + Vector2(2.0, 4.0), body_center + Vector2(24.0, 2.0),
					Color(0.13, 0.12, 0.16), 4.0)
			&"sniper":
				draw_line(body_center + Vector2(-10.0, 2.0), body_center + Vector2(26.0, -4.0),
					Color(0.13, 0.12, 0.16), 3.5)
				draw_circle(body_center + Vector2(8.0, -2.0), 3.0, Color(0.55, 0.95, 1.0))
			&"bombe":
				draw_circle(body_center + Vector2(-2.0, 8.0), 7.0, Color(0.14, 0.12, 0.16))
				draw_circle(body_center + Vector2(-2.0, 8.0), 3.5, accent)
				draw_line(body_center + Vector2(3.0, 2.0), body_center + Vector2(10.0, -6.0),
					Color(0.60, 0.50, 0.30), 2.0)
			_:
				draw_line(body_center + Vector2(0.0, 2.0), body_center + Vector2(22.0, -2.0),
					Color(0.13, 0.12, 0.16), 4.0)
