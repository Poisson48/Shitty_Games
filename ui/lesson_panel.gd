class_name LessonPanel
extends Control
## ============================================================================
##  LessonPanel — panneau d'explication après une erreur (réutilisable).
## ============================================================================
##  Extrait de Faux Choix 3.0 (leçon + bonne réponse + ton choix). Convient à
##  tous les jeux de quiz / choix / déduction.
##
##      await show_lesson({
##          "title": "RATÉ !",
##          "correct_header": "LA BONNE RÉPONSE ÉTAIT :",
##          "correct_text": "LE POISSON — 12 € · 25 cm · vivant · BLEU",
##          "chosen_header": "TON CHOIX :",
##          "chosen_text": "LA PIZZA — 18 € · 30 cm",
##          "note": "Cette leçon est ajoutée au carnet.",
##      })
##
##  Clés optionnelles : title_color, correct_color, chosen_color, extra_text
##  (bouton supplémentaire, ex. CARNET), auto_seconds.
## ============================================================================

signal continued()
signal extra_pressed()

var _title: Label
var _correct_header: Label
var _correct: Label
var _chosen_header: Label
var _chosen: Label
var _note: Label
var _continue_button: Button
var _extra_button: Button
var _countdown: float = 0.0
var _auto_seconds: float = 0.0
var _auto_paused: bool = false
var _is_open: bool = false
var _closed: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 75
	visible = false
	_build()
	set_process(false)


func open(data: Dictionary, auto_seconds: float = 8.0) -> void:
	_title.text = String(data.get("title", "RATÉ !"))
	_title.add_theme_color_override("font_color", data.get("title_color", ShittyStyle.RED))
	_correct_header.text = String(data.get("correct_header", "LA BONNE RÉPONSE ÉTAIT :"))
	_correct.text = String(data.get("correct_text", ""))
	_correct.add_theme_color_override("font_color", data.get("correct_color", ShittyStyle.GREEN))
	_chosen_header.text = String(data.get("chosen_header", "TON CHOIX :"))
	_chosen.text = String(data.get("chosen_text", ""))
	_chosen.add_theme_color_override("font_color", data.get("chosen_color", ShittyStyle.PINK))
	_note.text = String(data.get("note", ""))

	var extra_text := String(data.get("extra_text", ""))
	_extra_button.visible = extra_text != ""
	_extra_button.text = extra_text

	_auto_seconds = maxf(0.0, auto_seconds)
	_countdown = _auto_seconds
	_auto_paused = false
	_is_open = true
	_closed = false
	visible = true
	set_process(_auto_seconds > 0.0)
	modulate.a = 0.0
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(self, "modulate:a", 1.0, 0.15)


func close() -> void:
	_is_open = false
	set_process(false)
	visible = false


func pause_auto() -> void:
	_auto_paused = true


func resume_auto() -> void:
	_auto_paused = false


func _process(delta: float) -> void:
	if not _is_open or _auto_paused:
		return
	_countdown -= delta
	if _countdown <= 0.0:
		_continue()


func _continue() -> void:
	if not _is_open or _closed:
		return
	_closed = true
	close()
	continued.emit()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.012, 0.05, 0.75)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel",
		ShittyStyle.panel_style(Color(0.16, 0.06, 0.13), 30, ShittyStyle.RED, 2))
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	_title = ShittyStyle.make_label("RATÉ !", 34, ShittyStyle.RED, HORIZONTAL_ALIGNMENT_CENTER, true)
	vbox.add_child(_title)

	_correct_header = ShittyStyle.make_label(
		"LA BONNE RÉPONSE ÉTAIT :", 17, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER
	)
	vbox.add_child(_correct_header)

	_correct = ShittyStyle.make_label("", 20, ShittyStyle.GREEN, HORIZONTAL_ALIGNMENT_CENTER)
	_correct.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_correct)

	_chosen_header = ShittyStyle.make_label("TON CHOIX :", 17, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	vbox.add_child(_chosen_header)

	_chosen = ShittyStyle.make_label("", 20, ShittyStyle.PINK, HORIZONTAL_ALIGNMENT_CENTER)
	_chosen.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_chosen)

	_note = ShittyStyle.make_label("", 15, ShittyStyle.MUTED)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_note)

	_extra_button = ShittyStyle.make_button("CARNET", ShittyStyle.PANEL_LIGHT, ShittyStyle.YELLOW, 17, 52)
	_extra_button.custom_minimum_size = Vector2(0, 52)
	_extra_button.visible = false
	_extra_button.pressed.connect(func() -> void: extra_pressed.emit())
	vbox.add_child(_extra_button)

	_continue_button = ShittyStyle.make_button("CONTINUER", ShittyStyle.YELLOW, ShittyStyle.DARK_INK, 24, 64)
	_continue_button.custom_minimum_size = Vector2(0, 64)
	_continue_button.pressed.connect(_continue)
	vbox.add_child(_continue_button)
