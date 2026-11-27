class_name MainMenu
extends Control
## ============================================================================
##  MainMenu — menu principal généré automatiquement depuis le registre.
## ============================================================================
##  Aucune liste codée en dur ici : ajouter une entrée dans
##  SceneManager.MINIGAMES suffit pour voir apparaître une nouvelle carte.
## ============================================================================

var _title_shitty: Label
var _title_games: Label
var _score_label: Label
var _goal_label: Label
var _marathon_button: Button
var _trophy_button: Button
var _reset_button: Button
var _reset_armed: bool = false
var _cards_box: VBoxContainer
var _toast: Label
var _toast_tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build()
	_refresh()
	_animate_in()


# ===========================================================================
#  CONSTRUCTION
# ===========================================================================
func _build() -> void:
	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.add_theme_constant_override("margin_left", 40)
	safe.add_theme_constant_override("margin_right", 40)
	safe.add_theme_constant_override("margin_top", 52)
	safe.add_theme_constant_override("margin_bottom", 36)
	add_child(safe)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	safe.add_child(root)

	# --- Titre bicolore ---
	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 16)
	root.add_child(title_row)

	_title_shitty = ShittyStyle.make_label("SHITTY", 62, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true)
	_title_games = ShittyStyle.make_label("GAMES", 62, ShittyStyle.PINK, HORIZONTAL_ALIGNMENT_CENTER, true)
	title_row.add_child(_title_shitty)
	title_row.add_child(_title_games)

	var subtitle := ShittyStyle.make_label(
		"La compilation des pubs que personne n'a demandées.",
		20,
		ShittyStyle.MUTED
	)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(subtitle)

	# --- Score / progression ---
	_score_label = ShittyStyle.make_label("", 22, ShittyStyle.INK)
	root.add_child(_score_label)

	# Objectif le plus proche (goal-gradient) : prochain trophée et reste à faire.
	_goal_label = ShittyStyle.make_label("", 16, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_goal_label)

	# --- Marathon : les 3 mini-jeux d'affilée ---
	_marathon_button = ShittyStyle.make_button("", ShittyStyle.PINK, ShittyStyle.DARK_INK, 20, 70)
	_marathon_button.custom_minimum_size = Vector2(0, 70)
	_marathon_button.pressed.connect(_on_marathon_pressed)
	root.add_child(_marathon_button)

	# --- Cartes des mini-jeux (scrollables, pour dans 50 mini-jeux) ---
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	root.add_child(scroll)

	_cards_box = VBoxContainer.new()
	_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_box.add_theme_constant_override("separation", 16)
	scroll.add_child(_cards_box)

	# --- Pied de page ---
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root.add_child(footer)

	var credit := ShittyStyle.make_label(
		"OPEN SOURCE • GODOT 4\nAucun animal n'a été payé.",
		15,
		ShittyStyle.MUTED,
		HORIZONTAL_ALIGNMENT_LEFT
	)
	credit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(credit)

	_trophy_button = ShittyStyle.make_button("TROPHÉES", ShittyStyle.PANEL_LIGHT, ShittyStyle.YELLOW, 16, 46)
	_trophy_button.custom_minimum_size = Vector2(150, 46)
	_trophy_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_trophy_button.pressed.connect(_on_trophies_pressed)
	footer.add_child(_trophy_button)

	_reset_button = ShittyStyle.make_button("RESET", ShittyStyle.PANEL_LIGHT, ShittyStyle.MUTED, 16, 64)
	_reset_button.custom_minimum_size = Vector2(140, 64)
	_reset_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_reset_button.pressed.connect(_on_reset_pressed)
	footer.add_child(_reset_button)

	# --- Toast (message temporaire en bas de l'écran) ---
	_toast = ShittyStyle.make_label("", 22, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true)
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.anchor_top = 1.0
	_toast.anchor_bottom = 1.0
	_toast.offset_left = -330.0
	_toast.offset_right = 330.0
	_toast.offset_top = -132.0
	_toast.offset_bottom = -86.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	add_child(_toast)


# ===========================================================================
#  DONNÉES
# ===========================================================================
func _refresh() -> void:
	for child in _cards_box.get_children():
		child.queue_free()

	var games := SceneManager.get_minigames()
	var total_stars := 0
	for entry in games:
		total_stars += GameManager.get_best_stars(entry["id"])

	_score_label.text = "SCORE TOTAL  %s   •   %d/%d TERMINÉS   •   ★ %d/%d" % [
		ShittyStyle.format_score(GameManager.total_score),
		GameManager.get_completed_count(),
		games.size(),
		total_stars,
		games.size() * 3,
	]
	_marathon_button.text = "MARATHON — %d JEUX D'AFFILÉE   ·   RECORD %s" % [
		games.size(), ShittyStyle.format_score(GameManager.get_best_marathon())
	]
	_goal_label.text = GameManager.get_next_goal_text()
	_trophy_button.text = "TROPHÉES %d/%d" % [
		GameManager.get_unlocked_count(),
		GameManager.get_achievements().size(),
	]

	for entry in games:
		_cards_box.add_child(_make_card(entry))

	# Carte "bientôt" : tease la suite et évite un menu trop vide.
	_cards_box.add_child(_make_teaser_card())


func _make_teaser_card() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(
		"panel", ShittyStyle.panel_style(Color(0.10, 0.08, 0.17, 0.55), 26, Color(1, 1, 1, 0.06))
	)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	vbox.add_child(ShittyStyle.make_label(
		"BIENTÔT (si on est motivés)", 22, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_LEFT
	))
	vbox.add_child(ShittyStyle.make_label(
		"Pin Pull • Fausse difficulté • Armée de canards • Boss final : le marketing",
		17,
		ShittyStyle.MUTED,
		HORIZONTAL_ALIGNMENT_LEFT
	))
	return panel


func _make_card(entry: Dictionary) -> PanelContainer:
	var accent: Color = entry.get("accent", ShittyStyle.YELLOW)
	var minigame_id: StringName = entry["id"]

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(
		"panel", ShittyStyle.panel_style(ShittyStyle.PANEL, 26, accent, 2)
	)
	panel.mouse_filter = Control.MOUSE_FILTER_PASS

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	row.add_child(info)

	info.add_child(ShittyStyle.make_label(
		String(entry["title"]), 32, accent, HORIZONTAL_ALIGNMENT_LEFT, true
	))

	var tagline := ShittyStyle.make_label(
		String(entry.get("tagline", "")), 17, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_LEFT
	)
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline.custom_minimum_size = Vector2(0, 44)
	info.add_child(tagline)

	var best: int = GameManager.get_best(minigame_id)
	var stars: int = GameManager.get_best_stars(minigame_id)
	var done: bool = GameManager.is_completed(minigame_id)
	var stats_text := "Record : %s" % ShittyStyle.format_score(best)
	if best > 0:
		stats_text += "   " + ShittyStyle.stars_text(stars)
	else:
		stats_text += "   •   jamais joué"
	if done:
		stats_text += "   •   TERMINÉ"
	info.add_child(ShittyStyle.make_label(stats_text, 17, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_LEFT))

	var play_button := ShittyStyle.make_button("JOUER", accent, ShittyStyle.DARK_INK, 26, 78)
	play_button.custom_minimum_size = Vector2(160, 78)
	play_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	play_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	play_button.pressed.connect(func() -> void: _launch(minigame_id))
	row.add_child(play_button)

	return panel


# ===========================================================================
#  ACTIONS
# ===========================================================================
func _launch(minigame_id: StringName) -> void:
	SignalBus.sfx_requested.emit(&"click", 0.0)
	GameManager.play_minigame(minigame_id)


func _on_marathon_pressed() -> void:
	SignalBus.sfx_requested.emit(&"click", 0.0)
	GameManager.start_marathon()


func _on_trophies_pressed() -> void:
	SignalBus.sfx_requested.emit(&"click", 0.0)
	GameManager.show_trophies()


func _on_reset_pressed() -> void:
	if not _reset_armed:
		_reset_armed = true
		if is_instance_valid(_reset_button):
			_reset_button.text = "CONFIRMER ?"
		_show_toast("Appuie encore sur RESET pour tout effacer.")
		await get_tree().create_timer(3.0).timeout
		if is_instance_valid(self) and _reset_armed:
			_reset_armed = false
			if is_instance_valid(_reset_button):
				_reset_button.text = "RESET"
		return

	_reset_armed = false
	if is_instance_valid(_reset_button):
		_reset_button.text = "RESET"
	GameManager.reset_progress()
	_refresh()
	_show_toast("Progression effacée. Personne ne saura.")


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 0.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.15)
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.35)


# ===========================================================================
#  JUICE D'APPARITION
# ===========================================================================
func _animate_in() -> void:
	modulate.a = 0.0
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 1.0, 0.25)

	await get_tree().process_frame
	_title_shitty.pivot_offset = _title_shitty.size * 0.5
	_title_games.pivot_offset = _title_games.size * 0.5
	_title_shitty.scale = Vector2(0.8, 0.8)
	_title_games.scale = Vector2(0.8, 0.8)

	var pop := create_tween().set_parallel(true)
	pop.tween_property(_title_shitty, "scale", Vector2.ONE, 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_title_games, "scale", Vector2.ONE, 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.06)

	# Petite respiration continue du titre : le menu n'est jamais tout à fait mort.
	var breathe := create_tween().set_loops()
	breathe.tween_property(_title_shitty, "scale", Vector2(1.03, 1.03), 1.3) \
		.set_trans(Tween.TRANS_SINE)
	breathe.tween_property(_title_shitty, "scale", Vector2.ONE, 1.3) \
		.set_trans(Tween.TRANS_SINE)
	var breathe2 := create_tween().set_loops()
	breathe2.tween_property(_title_games, "scale", Vector2(0.97, 0.97), 1.3) \
		.set_trans(Tween.TRANS_SINE)
	breathe2.tween_property(_title_games, "scale", Vector2.ONE, 1.3) \
		.set_trans(Tween.TRANS_SINE)
