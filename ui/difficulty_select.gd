class_name DifficultySelect
extends Control
## ============================================================================
##  DifficultySelect — écran de choix de difficulté réutilisable.
## ============================================================================
##  Extrait des mini-jeux Goose Army / Faux Choix. À utiliser ainsi :
##
##      var index := await choose_difficulty(options, 1, 8.0)   # MinigameBase
##
##  ou directement :
##
##      var select := DifficultySelect.new()
##      add_child(select)
##      select.open(options, 1, 8.0)
##      var index: int = await select.selected
##
##  options = [{"title": "FACILE", "details": "+40 or · 6 cœurs",
##              "color": Color(0.29,0.87,0.50)}, ...]
##  Chaque option accepte aussi "badge" (1 caractère) ; par défaut la 1re
##  lettre du titre est utilisée.
## ============================================================================

signal selected(index: int)

var _options: Array = []
var _default_index: int = 0
var _auto_seconds: float = 0.0
var _countdown: float = 0.0
var _is_open: bool = false
var _chosen: bool = false

var _panel: PanelContainer
var _title_label: Label
var _subtitle_label: Label
var _cards_box: VBoxContainer
var _auto_label: Label
var _buttons: Array[Button] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 60
	visible = false
	_build()
	set_process(false)


## Ouvre le panneau et attend un choix.
func open(
	options: Array,
	default_index: int = 0,
	auto_seconds: float = 8.0,
	title: String = "CHOISIS TA DIFFICULTÉ",
	subtitle: String = ""
) -> void:
	_options = options
	_chosen = false
	_is_open = true
	_default_index = clampi(default_index, 0, maxi(0, options.size() - 1))
	_auto_seconds = maxf(0.0, auto_seconds)
	_countdown = _auto_seconds
	_auto_label.visible = _auto_seconds > 0.0

	_title_label.text = title
	_subtitle_label.text = subtitle
	_subtitle_label.visible = subtitle != ""

	for child in _cards_box.get_children():
		child.queue_free()
	_buttons.clear()
	for i in options.size():
		_cards_box.add_child(_make_card(options[i], i))

	visible = true
	modulate.a = 0.0
	set_process(_auto_seconds > 0.0)
	var fade := create_tween()
	fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(self, "modulate:a", 1.0, 0.15)
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.94, 0.94)
	var pop := create_tween()
	pop.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	pop.tween_property(_panel, "scale", Vector2.ONE, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_update_auto_label()


func close() -> void:
	_is_open = false
	set_process(false)
	visible = false


func _process(delta: float) -> void:
	if not _is_open:
		return
	_countdown = maxf(0.0, _countdown - delta)
	_update_auto_label()
	if _countdown <= 0.0:
		_choose(_default_index)


func _update_auto_label() -> void:
	if _auto_label == null:
		return
	_auto_label.text = "Choix automatique dans %.1f s" % _countdown


func _choose(index: int) -> void:
	if not _is_open or _chosen:
		return
	if index < 0 or index >= _options.size():
		return
	_chosen = true
	_is_open = false
	set_process(false)
	visible = false
	selected.emit(index)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.012, 0.05, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(640, 0)
	_panel.add_theme_stylebox_override("panel", ShittyStyle.panel_style(ShittyStyle.PANEL, 32))
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 22)
	_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	_title_label = ShittyStyle.make_label(
		"CHOISIS TA DIFFICULTÉ", 32, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true
	)
	vbox.add_child(_title_label)

	_subtitle_label = ShittyStyle.make_label("", 18, ShittyStyle.MUTED)
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_subtitle_label)

	_cards_box = VBoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 10)
	vbox.add_child(_cards_box)

	_auto_label = ShittyStyle.make_label("", 17, ShittyStyle.MUTED)
	vbox.add_child(_auto_label)


func _make_card(option: Dictionary, index: int) -> Button:
	var accent: Color = option.get("color", ShittyStyle.YELLOW)
	var title := String(option.get("title", "DIFFICULTÉ"))
	var details := String(option.get("details", ""))
	var badge := String(option.get("badge", title.substr(0, 1)))

	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 142)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	button.add_theme_stylebox_override("normal",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT, 22, accent, 2))
	button.add_theme_stylebox_override("hover",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT.lightened(0.06), 22, accent, 3))
	button.add_theme_stylebox_override("pressed",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT.darkened(0.12), 22, accent, 3))
	button.pressed.connect(_choose.bind(index))

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	button.add_child(margin)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	margin.add_child(row)

	var circle := PanelContainer.new()
	circle.custom_minimum_size = Vector2(74, 74)
	circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var circle_style := ShittyStyle.flat_style(Color(accent.r, accent.g, accent.b, 0.22), 37)
	circle_style.set_border_width_all(2)
	circle_style.border_color = accent
	circle.add_theme_stylebox_override("panel", circle_style)
	var badge_label := ShittyStyle.make_label(badge, 30, accent, HORIZONTAL_ALIGNMENT_CENTER, true)
	badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	circle.add_child(badge_label)
	row.add_child(circle)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_constant_override("separation", 4)
	row.add_child(info)

	var title_label := ShittyStyle.make_label(title, 28, accent, HORIZONTAL_ALIGNMENT_LEFT, true)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(title_label)

	var details_label := ShittyStyle.make_label(details, 17, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	details_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(details_label)

	_buttons.append(button)
	return button
