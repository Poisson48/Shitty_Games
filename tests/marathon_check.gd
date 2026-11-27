extends Node
## Test headless du mode Marathon : tous les mini-jeux enchaînés, score cumulé, bilan.

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.save_enabled = false
	await get_tree().process_frame

	var failures: Array[String] = []
	GameManager.start_marathon()
	await get_tree().create_timer(0.6).timeout

	if GameManager.run_mode != GameManager.RunMode.MARATHON:
		failures.append("run_mode != MARATHON")
	if GameManager.state != GameManager.State.PLAYING:
		failures.append("state %s au lieu de PLAYING" % GameManager.state)

	var total_games := SceneManager.get_minigames().size()
	var played: Array[String] = []
	for i in total_games:
		var minigame := SceneManager.get_current_minigame()
		if minigame == null:
			failures.append("pas de mini-jeu à l'étape %d" % i)
			break
		played.append(String(minigame.minigame_id))
		minigame.finish(true, 100, 0.0)
		await get_tree().create_timer(0.5).timeout

	await get_tree().create_timer(0.4).timeout
	if GameManager.marathon_results.size() != total_games:
		failures.append("marathon_results=%d au lieu de %d" % [
			GameManager.marathon_results.size(), total_games
		])
	if GameManager.marathon_score < total_games * 100:
		failures.append("score marathon=%d" % GameManager.marathon_score)
	var overlay = GameManager.get("_marathon_overlay")
	if overlay == null or not overlay.visible:
		failures.append("bilan marathon non affiché")
	print("[MARATHON] jeux=%s score=%d best=%d résultats=%d" % [
		str(played), GameManager.marathon_score, GameManager.get_best_marathon(),
		GameManager.marathon_results.size()
	])

	await GameManager.return_to_menu()
	if GameManager.run_mode != GameManager.RunMode.SINGLE:
		failures.append("run_mode non réinitialisé au menu")

	if failures.is_empty():
		print("[MARATHON] OK — mode marathon validé")
		get_tree().quit(0)
	else:
		for failure in failures:
			print("[MARATHON] ÉCHEC — " + failure)
		get_tree().quit(1)
