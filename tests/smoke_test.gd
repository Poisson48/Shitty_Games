extends Node
## ============================================================================
##  Smoke test — vérifie que chaque mini-jeu se charge, démarre et termine.
## ============================================================================
##  Lancement :
##      godot --headless --path . res://tests/smoke_test.tscn
##
##  Ce test NE touche PAS à la sauvegarde du joueur (save_enabled = false).
##  Il vérifie : chargement de scène, phase RUNNING, score, finish unique,
##  réception du résultat par le GameManager, et l'intégrité du registre.
## ============================================================================

const WAIT_BEFORE_FINISH := 0.35
const WAIT_AFTER_FINISH := 0.2

var _failures: Array[String] = []
var _result_count: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.save_enabled = false
	SignalBus.minigame_result.connect(_on_minigame_result)

	print("[SMOKE] Godot %s" % Engine.get_version_info().get("string", "?"))
	print("[SMOKE] Registre : %d mini-jeu(x)" % SceneManager.get_minigames().size())
	await get_tree().process_frame

	_test_registry()

	var tested := 0
	var first_tested_id: StringName = &""
	for entry in SceneManager.get_minigames():
		var minigame_id: StringName = entry["id"]
		var scene_path := String(entry["scene"])

		if not ResourceLoader.exists(scene_path):
			print("[SMOKE] SKIP %s — scène absente (%s)" % [minigame_id, scene_path])
			continue

		tested += 1
		if first_tested_id.is_empty():
			first_tested_id = minigame_id
		_result_count = 0
		GameManager.last_result = {}
		GameManager.current_id = minigame_id

		var minigame: MinigameBase = await SceneManager.play_minigame(minigame_id)
		if minigame == null:
			_fail(minigame_id, "chargement impossible")
			continue

		await get_tree().create_timer(WAIT_BEFORE_FINISH).timeout

		if minigame.phase != MinigameBase.Phase.RUNNING:
			_fail(minigame_id, "phase %s au lieu de RUNNING" % minigame.phase)

		var score_before := minigame.score
		minigame.add_score(37)
		if minigame.score != score_before + 37:
			_fail(minigame_id, "add_score() inopérant (%d -> %d)" % [score_before, minigame.score])

		minigame.finish(true, 137, 0.0)
		minigame.finish(true, 999, 0.0)  # doit être ignoré (déjà terminé)
		await get_tree().create_timer(WAIT_AFTER_FINISH).timeout

		if minigame.phase != MinigameBase.Phase.ENDED:
			_fail(minigame_id, "phase %s au lieu de ENDED" % minigame.phase)
		if _result_count != 1:
			_fail(minigame_id, "minigame_result émis %d fois (attendu 1)" % _result_count)
		if GameManager.last_result.is_empty():
			_fail(minigame_id, "le GameManager n'a pas enregistré le résultat")
		else:
			print("[SMOKE] OK %s — score=%d étoiles=%d" % [
				minigame_id, minigame.score, minigame.get_stars()
			])

		await SceneManager.go_to_menu()

	GameManager.save_enabled = true

	if tested == 0:
		_fail(&"global", "aucune scène de mini-jeu trouvée")
	else:
		await _test_game_manager_flow(first_tested_id)

	# Coupe l'audio et laisse une frame : évite un warning de fuite à la sortie.
	AudioManager.stop_all()
	await get_tree().process_frame

	if _failures.is_empty():
		print("[SMOKE] OK — %d mini-jeu(x) validé(s)" % tested)
		get_tree().quit(0)
	else:
		print("[SMOKE] ÉCHEC — %d problème(s) :" % _failures.size())
		for failure in _failures:
			print("[SMOKE]   - " + failure)
		get_tree().quit(1)


func _test_registry() -> void:
	var games := SceneManager.get_minigames()
	if games.size() == 0:
		_fail(&"registre", "registre vide")
		return

	var seen_ids: Dictionary = {}
	for i in games.size():
		var entry: Dictionary = games[i]
		for key in ["id", "title", "tagline", "scene", "accent"]:
			if not entry.has(key):
				_fail(&"registre", "entrée %d sans champ '%s'" % [i, key])
		var minigame_id: StringName = entry.get("id", &"")
		if minigame_id.is_empty():
			_fail(&"registre", "entrée %d sans id" % i)
		if seen_ids.has(minigame_id):
			_fail(&"registre", "id dupliqué : %s" % minigame_id)
		seen_ids[minigame_id] = true

		var next_id := SceneManager.get_next_id(minigame_id)
		if i + 1 < games.size() and next_id != games[i + 1]["id"]:
			_fail(&"registre", "get_next_id(%s) renvoie '%s'" % [minigame_id, next_id])
		if i == games.size() - 1 and not next_id.is_empty():
			_fail(&"registre", "le dernier mini-jeu devrait renvoyer un next vide")


## Teste le vrai parcours : boot → menu → jeu → pause → résultat → menu.
func _test_game_manager_flow(minigame_id: StringName) -> void:
	print("[SMOKE] Flux GameManager…")
	GameManager.save_enabled = false

	await GameManager.boot()
	if GameManager.state != GameManager.State.MENU:
		_fail(&"flux", "état %s au lieu de MENU après boot" % GameManager.state)

	# On passe par un vrai bouton JOUER du menu (et pas un appel direct).
	var menu := SceneManager.get_current_screen()
	var play_button: Button = null
	if menu != null:
		for node in menu.find_children("*", "Button", true, false):
			var button := node as Button
			if button != null and button.text == "JOUER":
				play_button = button
				break
	if play_button == null:
		_fail(&"flux", "aucun bouton JOUER trouvé dans le menu")
		return
	play_button.pressed.emit()
	await get_tree().create_timer(0.5).timeout

	if GameManager.state != GameManager.State.PLAYING:
		_fail(&"flux", "état %s au lieu de PLAYING après clic JOUER" % GameManager.state)

	var minigame := SceneManager.get_current_minigame()
	if minigame == null:
		_fail(&"flux", "aucun mini-jeu courant après play_minigame")
		return
	if minigame.minigame_id != minigame_id:
		_fail(&"flux", "le menu a lancé '%s' au lieu de '%s'" % [minigame.minigame_id, minigame_id])

	await get_tree().create_timer(WAIT_BEFORE_FINISH).timeout

	GameManager.pause_game()
	if not get_tree().paused or GameManager.state != GameManager.State.PAUSED:
		_fail(&"flux", "la pause ne s'applique pas")
	GameManager.resume_game()
	if get_tree().paused or GameManager.state != GameManager.State.PLAYING:
		_fail(&"flux", "la reprise ne s'applique pas")

	minigame.finish(true, 42, 0.0)
	await get_tree().create_timer(WAIT_AFTER_FINISH).timeout
	if GameManager.state != GameManager.State.RESULT:
		_fail(&"flux", "état %s au lieu de RESULT" % GameManager.state)

	await GameManager.return_to_menu()
	if GameManager.state != GameManager.State.MENU:
		_fail(&"flux", "état %s au lieu de MENU après retour" % GameManager.state)

	if _failures.is_empty():
		print("[SMOKE] OK flux GameManager")


func _on_minigame_result(
	_minigame_id: StringName,
	_success: bool,
	_score: int,
	_stars: int
) -> void:
	_result_count += 1


func _fail(minigame_id: StringName, message: String) -> void:
	_failures.append("%s : %s" % [minigame_id, message])
	print("[SMOKE] ÉCHEC %s — %s" % [minigame_id, message])
