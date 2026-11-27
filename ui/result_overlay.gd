class_name ResultOverlay
extends Control
## ============================================================================
##  ResultOverlay — écran de résultat (construit en code, aucun .tscn requis).
## ============================================================================
##  Affiche le score, les étoiles, le record et propose : suivant / rejouer /
##  menu. Il ne décide RIEN : il émet des signaux que le GameManager écoute.
## ============================================================================

signal retry_pressed()
signal next_pressed()
signal menu_pressed()

var _panel: PanelContainer
var _headline: Label
var _title_label: Label
var _stars_label: Label
var _score_label: Label
var _best_label: Label
var _message: Label
var _tip: Label
var _next_button: Button
var _retry_button: Button
var _menu_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


# ===========================================================================
#  API
# ===========================================================================
func show_result(data: Dictionary) -> void:
	visible = true

	var success: bool = bool(data.get("success", true))
	_headline.text = "PARFAIT !" if success else "RATÉ..."
	_headline.add_theme_color_override(
		"font_color", ShittyStyle.GREEN if success else ShittyStyle.RED
	)

	_title_label.text = String(data.get("title", "MINI-JEU"))
	_stars_label.text = ShittyStyle.stars_text(int(data.get("stars", 0)))
	_score_label.text = "SCORE  %s" % ShittyStyle.format_score(int(data.get("score", 0)))

	if bool(data.get("is_record", false)):
		_best_label.text = "NOUVEAU RECORD !"
		_best_label.add_theme_color_override("font_color", ShittyStyle.YELLOW)
	else:
		_best_label.text = "Meilleur score : %s" % ShittyStyle.format_score(int(data.get("best", 0)))
		_best_label.add_theme_color_override("font_color", ShittyStyle.MUTED)

	if success:
		_message.text = "La pub n'a rien vu. Continue comme ça."
	else:
		_message.text = "La pub gagne cette manche. Mais tu peux rejouer."

	var tip := String(data.get("tip", ""))
	_tip.text = tip
	_tip.visible = not tip.is_empty()

	_next_button.text = (
		"MINI-JEU SUIVANT" if bool(data.get("has_next", false)) else "RETOUR AU MENU"
	)
	_retry_button.text = "REJOUER"
	_menu_button.text = "MENU"

	# Après un échec, on met REJOUER en avant (relance immédiate) ; après une
	# victoire, on propose la suite. La recherche : relance < 3 s.
	if success:
		_next_button.grab_focus()
	else:
		_retry_button.grab_focus()

	# Juice d'apparition : fondu + pop du panneau.
	modulate.a = 0.0
	var fade := create_tween()
	fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(self, "modulate:a", 1.0, 0.18)
	fade.tween_callback(_animate_panel_pop)


func hide_result() -> void:
	visible = false


func _animate_panel_pop() -> void:
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.9, 0.9)
	var pop := create_tween()
	pop.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	pop.tween_property(_panel, "scale", Vector2.ONE, 0.38) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ===========================================================================
#  CONSTRUCTION
# ===========================================================================
func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.012, 0.05, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(620, 0)
	_panel.add_theme_stylebox_override("panel", ShittyStyle.panel_style(ShittyStyle.PANEL, 36))
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 24)
	_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	_headline = ShittyStyle.make_label("PARFAIT !", 54, ShittyStyle.GREEN, HORIZONTAL_ALIGNMENT_CENTER, true)
	vbox.add_child(_headline)

	_title_label = ShittyStyle.make_label("MINI-JEU", 24, ShittyStyle.MUTED)
	vbox.add_child(_title_label)

	_stars_label = ShittyStyle.make_label("★★★", 58, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true)
	vbox.add_child(_stars_label)

	_score_label = ShittyStyle.make_label("SCORE  0", 42, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	vbox.add_child(_score_label)

	_best_label = ShittyStyle.make_label("Meilleur score : 0", 22, ShittyStyle.MUTED)
	vbox.add_child(_best_label)

	_message = ShittyStyle.make_label("", 20, ShittyStyle.MUTED)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(0, 52)
	vbox.add_child(_message)

	_tip = ShittyStyle.make_label("", 17, ShittyStyle.YELLOW)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.visible = false
	vbox.add_child(_tip)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(spacer)

	_next_button = ShittyStyle.make_button("MINI-JEU SUIVANT", ShittyStyle.YELLOW, ShittyStyle.DARK_INK, 28)
	vbox.add_child(_next_button)

	_retry_button = ShittyStyle.make_button("REJOUER", ShittyStyle.PANEL_LIGHT, ShittyStyle.INK, 26)
	vbox.add_child(_retry_button)

	_menu_button = ShittyStyle.make_button("MENU", ShittyStyle.PANEL_LIGHT, ShittyStyle.MUTED, 24)
	vbox.add_child(_menu_button)

	_next_button.pressed.connect(func() -> void: next_pressed.emit())
	_retry_button.pressed.connect(func() -> void: retry_pressed.emit())
	_menu_button.pressed.connect(func() -> void: menu_pressed.emit())
