class_name EndlessOffer
extends Control
## ============================================================================
##  EndlessOffer — panneau « TERMINER / CONTINUER EN SANS-FIN » réutilisable.
## ============================================================================
##  Extrait des fins de Goose Army et Cat Sort. Deux usages :
##
##      var keep_going := await show_endless_offer("VICTOIRE !", "...")
##
##  ou directement :
##
##      var offer := EndlessOffer.new()
##      add_child(offer)
##      offer.open("VICTOIRE !", "Le village est sauvé...")
##      var keep_going: bool = await offer.decided
##
##  Le panneau se ferme tout seul après `auto_seconds` en choisissant
##  « TERMINER » (banque le score, jamais de blocage).
## ============================================================================

signal decided(continue_run: bool)

const AUTO_SECONDS := 8.0

var _title: Label
var _subtitle: Label
var _continue_button: Button
var _bank_button: Button
var _auto_label: Label
var _countdown: float = AUTO_SECONDS
var _is_open: bool = false
var _chosen: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 70
	visible = false
	_build()
	set_process(false)


func open(
	title: String = "VICTOIRE !",
	subtitle: String = "",
	continue_text: String = "CONTINUER EN SANS-FIN",
	bank_text: String = "TERMINER",
	auto_seconds: float = AUTO_SECONDS
) -> void:
	_title.text = title
	_subtitle.text = subtitle
	_subtitle.visible = subtitle != ""
	_continue_button.text = continue_text
	_bank_button.text = bank_text
	_countdown = maxf(0.0, auto_seconds)
	_chosen = false
	_is_open = true
	_auto_label.visible = auto_seconds > 0.0
	visible = true
	set_process(auto_seconds > 0.0)
	modulate.a = 0.0
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(self, "modulate:a", 1.0, 0.2)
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
		_decide(false)


func _update_auto_label() -> void:
	if _auto_label:
		_auto_label.text = "Sans réponse : TERMINER dans %.1f s" % _countdown


func _decide(continue_run: bool) -> void:
	if not _is_open or _chosen:
		return
	_chosen = true
	close()
	decided.emit(continue_run)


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

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", ShittyStyle.panel_style(ShittyStyle.PANEL, 32))
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	_title = ShittyStyle.make_label("VICTOIRE !", 42, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true)
	vbox.add_child(_title)

	_subtitle = ShittyStyle.make_label("", 19, ShittyStyle.MUTED)
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_subtitle)

	_continue_button = ShittyStyle.make_button(
		"CONTINUER EN SANS-FIN", ShittyStyle.PINK, ShittyStyle.DARK_INK, 23, 78
	)
	_continue_button.custom_minimum_size = Vector2(0, 78)
	_continue_button.pressed.connect(_decide.bind(true))
	vbox.add_child(_continue_button)

	_bank_button = ShittyStyle.make_button(
		"TERMINER (BANQUE LE SCORE)", ShittyStyle.PANEL_LIGHT, ShittyStyle.INK, 19, 64
	)
	_bank_button.custom_minimum_size = Vector2(0, 64)
	_bank_button.pressed.connect(_decide.bind(false))
	vbox.add_child(_bank_button)

	_auto_label = ShittyStyle.make_label("", 16, ShittyStyle.MUTED)
	vbox.add_child(_auto_label)
