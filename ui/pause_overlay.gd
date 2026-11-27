class_name PauseOverlay
extends Control
## ============================================================================
##  PauseOverlay — menu pause minimaliste, actif même quand l'arbre est pausé.
## ============================================================================

signal resume_pressed()
signal restart_pressed()
signal menu_pressed()

var _panel: PanelContainer
var _music_button: Button
var _sfx_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func show_overlay() -> void:
	visible = true
	_refresh_audio_buttons()
	modulate.a = 0.0
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.92, 0.92)
	var tween := create_tween().set_parallel(true)
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(self, "modulate:a", 1.0, 0.15)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.012, 0.05, 0.8)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(540, 0)
	_panel.add_theme_stylebox_override("panel", ShittyStyle.panel_style(ShittyStyle.PANEL, 32))
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 26)
	_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	vbox.add_child(ShittyStyle.make_label("PAUSE", 56, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true))
	vbox.add_child(ShittyStyle.make_label(
		"Même les pubs font une pause.\n(Enfin, presque.)",
		22, ShittyStyle.MUTED
	))

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	vbox.add_child(spacer)

	# --- Réglages audio (persistés) ---
	vbox.add_child(ShittyStyle.make_label("SON", 18, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	var sound_row := HBoxContainer.new()
	sound_row.add_theme_constant_override("separation", 10)
	vbox.add_child(sound_row)

	_music_button = ShittyStyle.make_button("MUSIQUE : ON", ShittyStyle.PANEL_LIGHT, ShittyStyle.INK, 20, 58)
	_music_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sound_row.add_child(_music_button)

	_sfx_button = ShittyStyle.make_button("EFFETS : ON", ShittyStyle.PANEL_LIGHT, ShittyStyle.INK, 20, 58)
	_sfx_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sound_row.add_child(_sfx_button)

	_music_button.pressed.connect(_on_music_toggle)
	_sfx_button.pressed.connect(_on_sfx_toggle)
	_refresh_audio_buttons()

	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 6)
	vbox.add_child(spacer2)

	var resume_button := ShittyStyle.make_button("REPRENDRE", ShittyStyle.YELLOW, ShittyStyle.DARK_INK, 28)
	vbox.add_child(resume_button)

	var restart_button := ShittyStyle.make_button("RECOMMENCER", ShittyStyle.PANEL_LIGHT, ShittyStyle.INK, 26)
	vbox.add_child(restart_button)

	var menu_button := ShittyStyle.make_button("MENU PRINCIPAL", ShittyStyle.PANEL_LIGHT, ShittyStyle.MUTED, 24)
	vbox.add_child(menu_button)

	resume_button.pressed.connect(func() -> void: resume_pressed.emit())
	restart_button.pressed.connect(func() -> void: restart_pressed.emit())
	menu_button.pressed.connect(func() -> void: menu_pressed.emit())


func _on_music_toggle() -> void:
	AudioManager.set_music_enabled(not AudioManager.is_music_enabled())
	_refresh_audio_buttons()
	SignalBus.sfx_requested.emit(&"click", 0.0)


func _on_sfx_toggle() -> void:
	AudioManager.set_sfx_enabled(not AudioManager.is_sfx_enabled())
	_refresh_audio_buttons()


func _refresh_audio_buttons() -> void:
	if _music_button != null:
		_music_button.text = "MUSIQUE : ON" if AudioManager.is_music_enabled() else "MUSIQUE : OFF"
	if _sfx_button != null:
		_sfx_button.text = "EFFETS : ON" if AudioManager.is_sfx_enabled() else "EFFETS : OFF"
