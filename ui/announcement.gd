class_name Announcement
extends Control
## ============================================================================
##  Announcement — grande bannière de texte animée (vagues, tableaux, boss…).
## ============================================================================
##  Réutilisable par tous les mini-jeux. `announce()` peut être appelé en rafale :
##  l'ancien tween est tué et le texte est remplacé proprement.
##
##      announce("VAGUE 3", ShittyStyle.YELLOW, 46, 1.1)
##
##  Le contrôle ne capte aucun tap (MOUSE_FILTER_IGNORE).
## ============================================================================

var _label: Label
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 50
	visible = false

	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_constant_override("outline_size", 10)
	_label.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06, 0.9))
	add_child(_label)


func announce(
	text: String,
	color: Color = ShittyStyle.YELLOW,
	font_size: int = 44,
	hold: float = 1.0
) -> void:
	if not is_inside_tree():
		return
	_label.text = text
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_color", color)
	visible = true
	modulate.a = 0.0
	scale = Vector2(0.9, 0.9)
	pivot_offset = size * 0.5
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, 0.12)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.set_parallel(false)
	_tween.tween_interval(maxf(0.0, hold))
	_tween.tween_property(self, "modulate:a", 0.0, 0.22)
	_tween.tween_callback(func() -> void: visible = false)
