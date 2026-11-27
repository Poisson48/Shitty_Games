extends Node
## ============================================================================
##  GameManager — état global, progression du joueur, résultat et pause.
## ============================================================================
##
##  Responsabilités :
##   - machine à états (BOOT / MENU / PLAYING / PAUSED / RESULT)
##   - score total, meilleurs scores, étoiles, mini-jeux terminés
##   - sauvegarde locale (user://shitty_games_save.cfg)
##   - écrans de résultat et de pause (construits en code, cf. ui/)
##   - décision "rejouer / suivant / menu" après une partie
##
##  Le GameManager ne connaît PAS le contenu des mini-jeux : il ne manipule
##  que le registre du SceneManager et les signaux du SignalBus.
## ============================================================================

enum State { BOOT, MENU, PLAYING, PAUSED, RESULT }
enum RunMode { SINGLE, MARATHON }

const SAVE_PATH := "user://shitty_games_save.cfg"
const RESULT_DELAY := 0.55  # laisse l'animation de fin respirer
const MARATHON_FLASH_HOLD := 1.45

## Trophées globaux. Débloqués automatiquement à partir de la progression.
const ACHIEVEMENTS := [
	{"id": &"first_steps", "title": "PREMIER CONTRAT", "desc": "Terminer un mini-jeu.", "tier": "BRONZE"},
	{"id": &"first_perfect", "title": "SANS FAUTE", "desc": "Obtenir 3 étoiles sur un mini-jeu.", "tier": "ARGENT"},
	{"id": &"triple_threat", "title": "TOUR DE CHAUFFE", "desc": "Terminer tous les mini-jeux.", "tier": "BRONZE"},
	{"id": &"nine_lives", "title": "TOUR COMPLET", "desc": "Obtenir 3 étoiles sur tous les mini-jeux.", "tier": "OR"},
	{"id": &"marathoner", "title": "MARATHONIEN", "desc": "Terminer un marathon.", "tier": "ARGENT"},
	{"id": &"marathon_perfect", "title": "MARATHON PARFAIT", "desc": "Toutes les étoiles en un seul marathon.", "tier": "OR"},
	{"id": &"rich", "title": "PUB ADDICT", "desc": "Atteindre 10 000 points au total.", "tier": "ARGENT"},
	{"id": &"legend", "title": "LÉGENDE DE LA PUB", "desc": "Atteindre 50 000 points au total.", "tier": "OR"},
]

var state: State = State.BOOT
var run_mode: RunMode = RunMode.SINGLE
var total_score: int = 0
var best_scores: Dictionary = {}   # StringName -> int
var best_stars: Dictionary = {}    # StringName -> int (0..3)
var completed: Dictionary = {}     # StringName -> true
var best_marathon: int = 0
var marathon_score: int = 0
var marathon_results: Array[Dictionary] = []
var loss_streaks: Dictionary = {}  # StringName -> échecs consécutifs
var unlocked_achievements: Dictionary = {}  # StringName -> true
var current_id: StringName = &""
var last_result: Dictionary = {}

## Désactivable par les tests automatisés pour ne pas écraser la sauvegarde.
var save_enabled: bool = true

var _overlay_layer: CanvasLayer
var _result_overlay: ResultOverlay
var _marathon_overlay: MarathonOverlay
var _trophy_overlay: TrophyOverlay
var _pause_overlay: PauseOverlay
var _marathon_flash: Label
var _achievement_popup: Label
var _toast_label: Label
var _marathon_flash_tween: Tween
var _achievement_tween: Tween
var _toast_tween: Tween
var _booted: bool = false
var _transitioning: bool = false


func _ready() -> void:
	# Doit continuer à tourner quand l'arbre est en pause (menu pause).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_progress()
	_build_overlays()
	SignalBus.minigame_result.connect(_on_minigame_result)
	SignalBus.toast_requested.connect(_on_toast_requested)


# ===========================================================================
#  DÉMARRAGE
# ===========================================================================
## Appelé par la scène Main une fois l'arbre prêt.
func boot() -> void:
	if _booted:
		return
	_booted = true
	await SceneManager.go_to_menu()
	_set_state(State.MENU)
	_check_achievements()
	# Les trophées de migration sont débloqués après la construction du menu :
	# on rafraîchit ses compteurs pour éviter un affichage « 0/8 ».
	var menu := SceneManager.get_current_screen()
	if menu is MainMenu:
		(menu as MainMenu)._refresh()


# ===========================================================================
#  NAVIGATION
# ===========================================================================
## Lance un mini-jeu (par son id du registre).
func play_minigame(id: StringName) -> void:
	if _transitioning:
		return
	if not SceneManager.has_minigame(id):
		push_error("GameManager.play_minigame : id inconnu '%s'." % id)
		return

	_transitioning = true
	_unpause_tree()
	_hide_result()
	_hide_marathon_summary()
	_hide_pause()
	current_id = id
	_set_state(State.PLAYING)

	var minigame: MinigameBase = await SceneManager.play_minigame(id, get_assist_level(id))
	_transitioning = false

	if minigame == null:
		# La scène a échoué : on ne laisse pas le joueur dans le vide.
		run_mode = RunMode.SINGLE
		marathon_results.clear()
		marathon_score = 0
		_hide_marathon_summary()
		_hide_marathon_flash()
		_set_state(State.MENU)
		await SceneManager.go_to_menu()


## Lance le mode Marathon : les 3 mini-jeux du registre à la suite, score cumulé.
func start_marathon() -> void:
	if _transitioning:
		return
	var games := SceneManager.get_minigames()
	if games.is_empty():
		return

	run_mode = RunMode.MARATHON
	marathon_results.clear()
	marathon_score = 0
	_hide_result()
	_hide_marathon_summary()
	_hide_marathon_flash()
	_unpause_tree()
	play_minigame(games[0]["id"])


## Relance le mini-jeu courant.
func retry_current() -> void:
	if current_id.is_empty():
		return
	play_minigame(current_id)


## Passe au mini-jeu suivant du registre (ou au menu après le dernier).
func play_next() -> void:
	if current_id.is_empty():
		await return_to_menu()
		return
	var next_id := SceneManager.get_next_id(current_id)
	if next_id.is_empty():
		await return_to_menu()
	else:
		play_minigame(next_id)


## Retour au menu principal.
func return_to_menu() -> void:
	if _transitioning:
		return
	_transitioning = true
	_unpause_tree()
	_hide_result()
	_hide_marathon_summary()
	_hide_marathon_flash()
	_hide_pause()
	run_mode = RunMode.SINGLE
	marathon_results.clear()
	marathon_score = 0
	current_id = &""
	_set_state(State.MENU)
	await SceneManager.go_to_menu()
	_transitioning = false


# ===========================================================================
#  PAUSE
# ===========================================================================
func pause_game() -> void:
	if state != State.PLAYING or _transitioning:
		return
	_set_state(State.PAUSED)
	get_tree().paused = true
	AudioManager.set_music_ducked(true)
	_pause_overlay.show_overlay()


func resume_game() -> void:
	if state != State.PAUSED:
		return
	_unpause_tree()
	_hide_pause()
	_set_state(State.PLAYING)


# ===========================================================================
#  PROGRESSION
# ===========================================================================
func reset_progress() -> void:
	total_score = 0
	best_scores.clear()
	best_stars.clear()
	completed.clear()
	last_result.clear()
	best_marathon = 0
	marathon_results.clear()
	marathon_score = 0
	loss_streaks.clear()
	unlocked_achievements.clear()
	_save_progress()
	SignalBus.total_score_changed.emit(total_score)


func get_best(minigame_id: StringName) -> int:
	return int(best_scores.get(minigame_id, 0))


func get_best_stars(minigame_id: StringName) -> int:
	return int(best_stars.get(minigame_id, 0))


func get_best_marathon() -> int:
	return best_marathon


## Aide accordée après 2 échecs consécutifs (recherche : difficulté bornée).
func get_assist_level(minigame_id: StringName) -> int:
	return 2 if int(loss_streaks.get(minigame_id, 0)) >= 2 else 0


func get_loss_streak(minigame_id: StringName) -> int:
	return int(loss_streaks.get(minigame_id, 0))


## Objectif le plus proche pour le menu (goal-gradient).
func get_next_goal_text() -> String:
	for definition in ACHIEVEMENTS:
		var achievement_id: StringName = definition["id"]
		if unlocked_achievements.has(achievement_id):
			continue
		var title := String(definition["title"])
		match achievement_id:
			&"rich":
				return "PROCHAIN TROPHÉE : %s — encore %s pts" % [
					title, ShittyStyle.format_score(maxi(0, 10000 - total_score))
				]
			&"legend":
				return "PROCHAIN TROPHÉE : %s — encore %s pts" % [
					title, ShittyStyle.format_score(maxi(0, 50000 - total_score))
				]
			&"nine_lives":
				var missing_stars := 0
				for entry in SceneManager.get_minigames():
					missing_stars += maxi(0, 3 - get_best_stars(entry["id"]))
				return "PROCHAIN TROPHÉE : %s — encore %d étoile(s)" % [title, missing_stars]
			&"triple_threat":
				return "PROCHAIN TROPHÉE : %s — encore %d jeu(x)" % [
					title, maxi(0, SceneManager.get_minigames().size() - get_completed_count())
				]
			_:
				return "PROCHAIN TROPHÉE : %s — %s" % [title, String(definition["desc"])]
	return "TOUS LES TROPHÉES DÉBLOQUÉS. LA PUB EST FIÈRE DE TOI."


func _assist_tip(minigame_id: StringName, streak: int) -> String:
	if streak < 2:
		return ""
	match minigame_id:
		&"goose_army":
			return "COUP DE POUCE : +50 or au prochain départ (2 échecs de suite)."
		&"fake_choice":
			return "COUP DE POUCE : +1 INDICE au prochain départ (2 échecs de suite)."
		&"cat_sort":
			return "COUP DE POUCE : +1 INDICE au prochain départ (2 échecs de suite)."
		&"maze_escape":
			return "COUP DE POUCE : +1 charge de power-up au prochain départ (2 échecs de suite)."
		_:
			return "COUP DE POUCE : le prochain départ sera plus généreux."


# ===========================================================================
#  TROPHÉES
# ===========================================================================
func get_unlocked_count() -> int:
	return unlocked_achievements.size()


func is_achievement_unlocked(achievement_id: StringName) -> bool:
	return unlocked_achievements.has(achievement_id)


## Liste complète (titre, description, état) pour l'écran Trophées.
func get_achievements() -> Array:
	var result: Array = []
	for definition in ACHIEVEMENTS:
		var achievement_id: StringName = definition["id"]
		result.append({
			"id": achievement_id,
			"title": definition["title"],
			"desc": definition["desc"],
			"tier": definition.get("tier", "BRONZE"),
			"unlocked": unlocked_achievements.has(achievement_id),
		})
	return result


func show_trophies() -> void:
	if is_instance_valid(_trophy_overlay):
		_trophy_overlay.show_overlay(get_achievements())


func unlock_achievement(achievement_id: StringName) -> void:
	if unlocked_achievements.has(achievement_id):
		return
	unlocked_achievements[achievement_id] = true
	_save_progress()

	var title := String(achievement_id)
	for definition in ACHIEVEMENTS:
		if definition["id"] == achievement_id:
			title = String(definition["title"])
			break
	_show_achievement_popup("TROPHÉE — %s" % title)


func _check_achievements() -> void:
	var games := SceneManager.get_minigames()
	if get_completed_count() >= 1:
		unlock_achievement(&"first_steps")
	if not games.is_empty() and get_completed_count() >= games.size():
		unlock_achievement(&"triple_threat")

	var any_three := false
	var all_three := not games.is_empty()
	for entry in games:
		if get_best_stars(entry["id"]) >= 3:
			any_three = true
		else:
			all_three = false
	if any_three:
		unlock_achievement(&"first_perfect")
	if all_three:
		unlock_achievement(&"nine_lives")

	if total_score >= 10000:
		unlock_achievement(&"rich")
	if total_score >= 50000:
		unlock_achievement(&"legend")


func is_completed(minigame_id: StringName) -> bool:
	return completed.has(minigame_id)


func get_completed_count() -> int:
	return completed.size()


# ===========================================================================
#  RÉSULTAT D'UN MINI-JEU
# ===========================================================================
func _on_minigame_result(
	minigame_id: StringName,
	success: bool,
	score: int,
	stars: int
) -> void:
	# Ignore les résultats d'ids absents du registre (tests, vieilles scènes) :
	# ils ne doivent ni polluer la sauvegarde ni gonfler les compteurs du menu.
	if SceneManager.get_minigame(minigame_id).is_empty():
		return

	# Une fin pendant une pause ne doit pas laisser le jeu figé.
	_unpause_tree()
	_hide_pause()

	var previous_best := get_best(minigame_id)
	var is_record := score > previous_best
	if is_record:
		best_scores[minigame_id] = score
		SignalBus.best_score_changed.emit(minigame_id, score)
	best_stars[minigame_id] = maxi(get_best_stars(minigame_id), stars)

	if success:
		completed[minigame_id] = true
		loss_streaks.erase(minigame_id)
	else:
		loss_streaks[minigame_id] = mini(3, int(loss_streaks.get(minigame_id, 0)) + 1)

	last_result = {
		"id": minigame_id,
		"success": success,
		"score": score,
		"stars": stars,
		"best": get_best(minigame_id),
		"is_record": is_record,
		"loss_streak": int(loss_streaks.get(minigame_id, 0)),
	}
	total_score += score
	SignalBus.total_score_changed.emit(total_score)

	if run_mode == RunMode.MARATHON:
		var entry := SceneManager.get_minigame(minigame_id)
		marathon_results.append({
			"id": minigame_id,
			"title": String(entry.get("title", "MINI-JEU")),
			"success": success,
			"score": score,
			"stars": stars,
		})
		marathon_score += score

	_check_achievements()
	_save_progress()
	_set_state(State.RESULT)

	# Petit temps mort pour laisser l'animation de fin du mini-jeu briller.
	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(RESULT_DELAY, true).timeout
	if not is_inside_tree() or last_result.is_empty():
		return
	if state != State.RESULT:
		return

	if run_mode == RunMode.MARATHON:
		await _advance_marathon()
		return
	_show_result()


func _show_result() -> void:
	if run_mode == RunMode.MARATHON:
		return
	var entry := SceneManager.get_minigame(current_id)
	var next_id := SceneManager.get_next_id(current_id)
	var next_title := ""
	if not next_id.is_empty():
		var next_entry := SceneManager.get_minigame(next_id)
		next_title = String(next_entry.get("title", ""))

	_result_overlay.show_result({
		"title": String(entry.get("title", "MINI-JEU")),
		"success": bool(last_result.get("success", true)),
		"score": int(last_result.get("score", 0)),
		"stars": int(last_result.get("stars", 0)),
		"best": int(last_result.get("best", 0)),
		"is_record": bool(last_result.get("is_record", false)),
		"has_next": not next_id.is_empty(),
		"next_title": next_title,
		"tip": _assist_tip(StringName(current_id), int(last_result.get("loss_streak", 0))),
	})
	SignalBus.sfx_requested.emit(&"win" if last_result.get("success", true) else &"lose", 0.0)


## Enchaîne le mini-jeu suivant du marathon (ou affiche le bilan final).
func _advance_marathon() -> void:
	var games := SceneManager.get_minigames()
	var played := marathon_results.size()
	var last: Dictionary = marathon_results[played - 1]
	_show_marathon_flash("JEU %d/%d TERMINÉ   ·   +%s" % [
		played, games.size(), ShittyStyle.format_score(int(last.get("score", 0)))
	])

	var hold := MARATHON_FLASH_HOLD if DisplayServer.get_name() != "headless" else 0.05
	await get_tree().create_timer(hold, true).timeout
	if run_mode != RunMode.MARATHON or state != State.RESULT:
		return

	_hide_marathon_flash()
	if played >= games.size():
		_show_marathon_summary()
	else:
		play_minigame(games[played]["id"])


func _show_marathon_summary() -> void:
	var games := SceneManager.get_minigames()
	var total_stars := 0
	for result in marathon_results:
		total_stars += int(result.get("stars", 0))
	var max_stars: int = games.size() * 3
	var is_record := marathon_score > best_marathon
	if is_record:
		best_marathon = marathon_score
	unlock_achievement(&"marathoner")
	if max_stars > 0 and total_stars >= max_stars:
		unlock_achievement(&"marathon_perfect")
	_check_achievements()
	_save_progress()

	_marathon_overlay.show_summary({
		"total": marathon_score,
		"best": best_marathon,
		"is_record": is_record,
		"rank": _marathon_rank(total_stars, max_stars),
		"results": marathon_results.duplicate(true),
	})
	SignalBus.sfx_requested.emit(&"win", 0.0)


func _marathon_rank(total_stars: int, max_stars: int) -> String:
	if max_stars <= 0:
		return "FIGURANT DANS LA PUB"
	if total_stars >= max_stars:
		return "LÉGENDE DE LA PUB (0,001 %)"
	if total_stars * 3 >= max_stars * 2:
		return "PUB ADDICT CERTIFIÉ"
	if total_stars * 3 >= max_stars:
		return "STAGIAIRE DU MARKETING"
	return "FIGURANT DANS LA PUB"


# ===========================================================================
#  INTERNE — UI, ÉTAT, SAUVEGARDE
# ===========================================================================
func _build_overlays() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "GameOverlayLayer"
	_overlay_layer.layer = 50
	add_child(_overlay_layer)

	_result_overlay = ResultOverlay.new()
	_result_overlay.name = "ResultOverlay"
	_result_overlay.visible = false
	_overlay_layer.add_child(_result_overlay)
	_result_overlay.retry_pressed.connect(retry_current)
	_result_overlay.next_pressed.connect(play_next)
	_result_overlay.menu_pressed.connect(return_to_menu)

	_marathon_overlay = MarathonOverlay.new()
	_marathon_overlay.name = "MarathonOverlay"
	_marathon_overlay.visible = false
	_overlay_layer.add_child(_marathon_overlay)
	_marathon_overlay.retry_pressed.connect(start_marathon)
	_marathon_overlay.menu_pressed.connect(return_to_menu)

	_trophy_overlay = TrophyOverlay.new()
	_trophy_overlay.name = "TrophyOverlay"
	_trophy_overlay.visible = false
	_overlay_layer.add_child(_trophy_overlay)
	_trophy_overlay.closed.connect(_hide_trophy_overlay)

	_pause_overlay = PauseOverlay.new()
	_pause_overlay.name = "PauseOverlay"
	_pause_overlay.visible = false
	_overlay_layer.add_child(_pause_overlay)
	_pause_overlay.resume_pressed.connect(resume_game)
	_pause_overlay.restart_pressed.connect(retry_current)
	_pause_overlay.menu_pressed.connect(return_to_menu)

	# Message de transition du marathon (au-dessus de tout).
	_marathon_flash = ShittyStyle.make_label(
		"", 34, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true
	)
	_marathon_flash.name = "MarathonFlash"
	_marathon_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marathon_flash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_marathon_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marathon_flash.visible = false
	_overlay_layer.add_child(_marathon_flash)

	# Popup de trophée (non bloquant, en haut de l'écran).
	_achievement_popup = ShittyStyle.make_label(
		"", 24, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true
	)
	_achievement_popup.name = "AchievementPopup"
	_achievement_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_achievement_popup.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_achievement_popup.offset_top = 92.0
	_achievement_popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_achievement_popup.visible = false
	_overlay_layer.add_child(_achievement_popup)

	# Toast global non bloquant (SignalBus.toast_requested), en bas de l'écran.
	_toast_label = ShittyStyle.make_label("", 21, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true)
	_toast_label.name = "ToastLabel"
	_toast_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_toast_label.offset_bottom = -118.0
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.visible = false
	_overlay_layer.add_child(_toast_label)


func _on_toast_requested(text: String, accent: Color = ShittyStyle.YELLOW) -> void:
	if not is_instance_valid(_toast_label) or text.is_empty():
		return
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", accent)
	_toast_label.visible = true
	_toast_label.modulate.a = 0.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_toast_tween.tween_property(_toast_label, "modulate:a", 1.0, 0.16)
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.3)
	_toast_tween.tween_callback(func() -> void: _toast_label.visible = false)


func _show_marathon_flash(text: String) -> void:
	if _marathon_flash == null:
		return
	_marathon_flash.text = text
	_marathon_flash.visible = true
	_marathon_flash.modulate.a = 0.0
	if _marathon_flash_tween != null and _marathon_flash_tween.is_valid():
		_marathon_flash_tween.kill()
	_marathon_flash_tween = create_tween()
	_marathon_flash_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_marathon_flash_tween.tween_property(_marathon_flash, "modulate:a", 1.0, 0.16)
	_marathon_flash_tween.tween_interval(MARATHON_FLASH_HOLD)
	_marathon_flash_tween.tween_property(_marathon_flash, "modulate:a", 0.0, 0.25)


func _hide_marathon_flash() -> void:
	if _marathon_flash_tween != null and _marathon_flash_tween.is_valid():
		_marathon_flash_tween.kill()
	if _marathon_flash != null:
		_marathon_flash.visible = false
		_marathon_flash.modulate.a = 0.0


func _hide_marathon_summary() -> void:
	if is_instance_valid(_marathon_overlay):
		_marathon_overlay.visible = false


func _hide_trophy_overlay() -> void:
	if is_instance_valid(_trophy_overlay):
		_trophy_overlay.visible = false


func _show_achievement_popup(text: String) -> void:
	if _achievement_popup == null:
		return
	_achievement_popup.text = text
	_achievement_popup.visible = true
	_achievement_popup.modulate.a = 0.0
	if _achievement_tween != null and _achievement_tween.is_valid():
		_achievement_tween.kill()
	_achievement_tween = create_tween()
	_achievement_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_achievement_tween.tween_property(_achievement_popup, "modulate:a", 1.0, 0.2)
	_achievement_tween.tween_interval(1.7)
	_achievement_tween.tween_property(_achievement_popup, "modulate:a", 0.0, 0.35)
	_achievement_tween.tween_callback(func() -> void: _achievement_popup.visible = false)


func _set_state(new_state: State) -> void:
	var old_state := state
	state = new_state
	if old_state != new_state:
		SignalBus.game_state_changed.emit(int(old_state), int(new_state))


func _hide_result() -> void:
	if is_instance_valid(_result_overlay):
		_result_overlay.visible = false


func _hide_pause() -> void:
	if is_instance_valid(_pause_overlay):
		_pause_overlay.visible = false


func _unpause_tree() -> void:
	if get_tree().paused:
		get_tree().paused = false
	AudioManager.set_music_ducked(false)


func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return

	# Ne garde que les ids réellement présents dans le registre : une ancienne
	# sauvegarde (ou un test) ne doit pas gonfler les compteurs du menu.
	var valid_games: Dictionary = {}
	for entry in SceneManager.get_minigames():
		valid_games[entry["id"]] = true
	var valid_achievements: Dictionary = {}
	for definition in ACHIEVEMENTS:
		valid_achievements[definition["id"]] = true

	total_score = maxi(0, int(config.get_value("progress", "total_score", 0)))

	var saved_best: Dictionary = config.get_value("progress", "best_scores", {})
	for key in saved_best.keys():
		var id := StringName(str(key))
		if valid_games.has(id):
			best_scores[id] = int(saved_best[key])

	var saved_stars: Dictionary = config.get_value("progress", "best_stars", {})
	for key in saved_stars.keys():
		var id := StringName(str(key))
		if valid_games.has(id):
			best_stars[id] = int(saved_stars[key])

	var saved_completed: Array = config.get_value("progress", "completed", [])
	for key in saved_completed:
		var id := StringName(str(key))
		if valid_games.has(id):
			completed[id] = true

	best_marathon = maxi(0, int(config.get_value("progress", "best_marathon", 0)))

	var saved_achievements: Array = config.get_value("progress", "achievements", [])
	for key in saved_achievements:
		var id := StringName(str(key))
		if valid_achievements.has(id):
			unlocked_achievements[id] = true

	var saved_losses: Dictionary = config.get_value("progress", "loss_streaks", {})
	for key in saved_losses.keys():
		var id := StringName(str(key))
		if valid_games.has(id):
			loss_streaks[id] = clampi(int(saved_losses[key]), 0, 3)


func _save_progress() -> void:
	if not save_enabled:
		return

	var config := ConfigFile.new()
	config.set_value("progress", "total_score", total_score)

	var best := {}
	for id in best_scores.keys():
		best[String(id)] = int(best_scores[id])
	config.set_value("progress", "best_scores", best)

	var stars := {}
	for id in best_stars.keys():
		stars[String(id)] = int(best_stars[id])
	config.set_value("progress", "best_stars", stars)

	var done: Array = []
	for id in completed.keys():
		done.append(String(id))
	config.set_value("progress", "completed", done)
	config.set_value("progress", "best_marathon", best_marathon)

	var achievement_list: Array = []
	for achievement_id in unlocked_achievements.keys():
		achievement_list.append(String(achievement_id))
	config.set_value("progress", "achievements", achievement_list)

	var losses := {}
	for id in loss_streaks.keys():
		if int(loss_streaks[id]) > 0:
			losses[String(id)] = int(loss_streaks[id])
	config.set_value("progress", "loss_streaks", losses)

	var error := config.save(SAVE_PATH)
	if error != OK:
		push_warning("Impossible de sauvegarder la progression (erreur %d)." % error)


# ===========================================================================
#  ENTRÉES GLOBALES
# ===========================================================================
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return

	match state:
		State.PLAYING:
			pause_game()
			get_viewport().set_input_as_handled()
		State.PAUSED:
			resume_game()
			get_viewport().set_input_as_handled()
		State.RESULT:
			return_to_menu()
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Bouton "retour" Android : comportement cohérent selon l'état.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(_trophy_overlay) and _trophy_overlay.visible:
			_hide_trophy_overlay()
			return
		match state:
			State.PLAYING:
				pause_game()
			State.PAUSED:
				resume_game()
			State.RESULT:
				return_to_menu()
			State.MENU:
				get_tree().quit()
	# Appel entrant / appli en arrière-plan sur mobile : pause automatique.
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if OS.has_feature("mobile") and state == State.PLAYING:
			pause_game()
