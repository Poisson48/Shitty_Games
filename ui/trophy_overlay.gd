class_name TrophyOverlay
extends Control
## ============================================================================
##  TrophyOverlay — écran des trophées globaux (construit en code).
## ============================================================================

signal closed()

var _panel: PanelContainer
var _progress_label: Label
var _rows_box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func show_overlay(achievements: Array) -> void:
	visible = true
	var unlocked := 0
	for achievement in achievements:
		if bool(achievement.get("unlocked", false)):
			unlocked += 1
	_progress_label.text = "%d / %d TROPHÉES DÉBLOQUÉS" % [unlocked, achievements.size()]

	for child in _rows_box.get_children():
		child.queue_free()
	for achievement in achievements:
		_rows_box.add_child(_make_row(achievement))

	modulate.a = 0.0
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(self, "modulate:a", 1.0, 0.18)
	tween.tween_callback(_animate_panel)


func _animate_panel() -> void:
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.94, 0.94)
	var pop := create_tween()
	pop.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	pop.tween_property(_panel, "scale", Vector2.ONE, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.012, 0.05, 0.85)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(660, 0)
	_panel.add_theme_stylebox_override("panel", ShittyStyle.panel_style(ShittyStyle.PANEL, 34))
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

	vbox.add_child(ShittyStyle.make_label("TROPHÉES", 40, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true))
	_progress_label = ShittyStyle.make_label("0 / 0", 20, ShittyStyle.MUTED)
	vbox.add_child(_progress_label)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.custom_minimum_size = Vector2(0, 760)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows_box)

	var close_button := ShittyStyle.make_button("FERMER", ShittyStyle.PANEL_LIGHT, ShittyStyle.INK, 24, 62)
	vbox.add_child(close_button)
	close_button.pressed.connect(func() -> void: closed.emit())


func _make_row(achievement: Dictionary) -> PanelContainer:
	var unlocked := bool(achievement.get("unlocked", false))
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(
		"panel",
		ShittyStyle.panel_style(
			Color(0.10, 0.08, 0.17, 0.8) if unlocked else Color(0.07, 0.06, 0.11, 0.7),
			14,
			Color(1.0, 0.82, 0.4, 0.35) if unlocked else Color(1, 1, 1, 0.05),
			1
		)
	)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)

	var status := ShittyStyle.make_label(
		"DÉBLOQUÉ" if unlocked else "VERROUILLÉ",
		15,
		ShittyStyle.GREEN if unlocked else ShittyStyle.MUTED,
		HORIZONTAL_ALIGNMENT_LEFT
	)
	status.custom_minimum_size = Vector2(120, 0)
	row.add_child(status)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)
	info.add_child(ShittyStyle.make_label(
		String(achievement.get("title", "TROPHÉE")),
		21,
		ShittyStyle.YELLOW if unlocked else ShittyStyle.MUTED,
		HORIZONTAL_ALIGNMENT_LEFT
	))
	var tier := String(achievement.get("tier", "BRONZE"))
	var tier_color := ShittyStyle.MUTED
	if tier == "ARGENT":
		tier_color = Color(0.78, 0.82, 0.90)
	elif tier == "OR":
		tier_color = ShittyStyle.YELLOW
	info.add_child(ShittyStyle.make_label(
		"PALIER " + tier, 13, tier_color, HORIZONTAL_ALIGNMENT_LEFT
	))
	var desc := ShittyStyle.make_label(
		String(achievement.get("desc", "")), 15, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_LEFT
	)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(desc)
	return panel
