class_name MarathonOverlay
extends Control
## ============================================================================
##  MarathonOverlay — bilan du mode Marathon (3 mini-jeux d'affilée).
## ============================================================================
##  Construit en code, comme ResultOverlay. Affiche le score cumulé, le record,
##  une ligne par mini-jeu et le rang final. Émet rejouer / menu.
## ============================================================================

signal retry_pressed()
signal menu_pressed()

var _panel: PanelContainer
var _rank_label: Label
var _total_label: Label
var _best_label: Label
var _rows_box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func show_summary(data: Dictionary) -> void:
	visible = true
	_rank_label.text = String(data.get("rank", "FIGURANT DANS LA PUB"))
	_total_label.text = "SCORE MARATHON  %s" % ShittyStyle.format_score(int(data.get("total", 0)))
	_best_label.text = "NOUVEAU RECORD !" if bool(data.get("is_record", false)) \
		else "Meilleur marathon : %s" % ShittyStyle.format_score(int(data.get("best", 0)))
	_best_label.add_theme_color_override(
		"font_color", ShittyStyle.YELLOW if bool(data.get("is_record", false)) else ShittyStyle.MUTED
	)

	for child in _rows_box.get_children():
		child.queue_free()
	var results: Array = data.get("results", [])
	for result in results:
		_rows_box.add_child(_make_row(result))

	modulate.a = 0.0
	var fade := create_tween()
	fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(self, "modulate:a", 1.0, 0.2)
	fade.tween_callback(_animate_panel_pop)


func _animate_panel_pop() -> void:
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.9, 0.9)
	var pop := create_tween()
	pop.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	pop.tween_property(_panel, "scale", Vector2.ONE, 0.4) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.012, 0.05, 0.84)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(650, 0)
	_panel.add_theme_stylebox_override("panel", ShittyStyle.panel_style(ShittyStyle.PANEL, 36))
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 26)
	_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	vbox.add_child(ShittyStyle.make_label("MARATHON TERMINÉ", 34, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true))
	_rank_label = ShittyStyle.make_label("FIGURANT DANS LA PUB", 46, ShittyStyle.PINK, HORIZONTAL_ALIGNMENT_CENTER, true)
	vbox.add_child(_rank_label)
	_total_label = ShittyStyle.make_label("SCORE MARATHON  0", 36, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	vbox.add_child(_total_label)
	_best_label = ShittyStyle.make_label("Meilleur marathon : 0", 20, ShittyStyle.MUTED)
	vbox.add_child(_best_label)

	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_rows_box)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(spacer)

	var retry_button := ShittyStyle.make_button("REJOUER LE MARATHON", ShittyStyle.YELLOW, ShittyStyle.DARK_INK, 26)
	vbox.add_child(retry_button)
	var menu_button := ShittyStyle.make_button("MENU PRINCIPAL", ShittyStyle.PANEL_LIGHT, ShittyStyle.MUTED, 24)
	vbox.add_child(menu_button)

	retry_button.pressed.connect(func() -> void: retry_pressed.emit())
	menu_button.pressed.connect(func() -> void: menu_pressed.emit())


func _make_row(result: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var title := ShittyStyle.make_label(
		String(result.get("title", "MINI-JEU")), 19, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_LEFT
	)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)

	var stars := ShittyStyle.make_label(
		ShittyStyle.stars_text(int(result.get("stars", 0))), 20, ShittyStyle.YELLOW,
		HORIZONTAL_ALIGNMENT_RIGHT
	)
	row.add_child(stars)

	var score := ShittyStyle.make_label(
		ShittyStyle.format_score(int(result.get("score", 0))), 20, ShittyStyle.MUTED,
		HORIZONTAL_ALIGNMENT_RIGHT
	)
	score.custom_minimum_size = Vector2(120, 0)
	row.add_child(score)
	return row
