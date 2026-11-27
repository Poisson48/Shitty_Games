extends Node
## ============================================================================
##  MinigameHarness — base pour écrire un test de mini-jeu en 20 lignes.
## ============================================================================
##  Copier ce fichier dans un tests/<jeu>_check.gd et hériter :
##
##      extends MinigameHarness
##      func _ready() -> void:
##          var game := await open_game(&"mon_jeu")
##          check(game != null, "scène chargée")
##          ...
##          finish_test()
##
##  Il désactive la sauvegarde, ouvre un mini-jeu via le vrai SceneManager,
##  fournit wait/check/finish_test et évite les fuites de nœuds.
## ============================================================================

var failures: Array[String] = []


func _ready() -> void:
	GameManager.save_enabled = false
	process_mode = Node.PROCESS_MODE_ALWAYS


## Ouvre un mini-jeu par son id de registre et attend la fin de la transition.
func open_game(minigame_id: StringName) -> MinigameBase:
	GameManager.play_minigame(minigame_id)
	await get_tree().create_timer(0.35).timeout
	return SceneManager.get_current_minigame()


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		print("[HARNESS] ÉCHEC — " + message)


## Termine le test avec exit 0/1 (à appeler à la fin).
func finish_test() -> void:
	if failures.is_empty():
		print("[HARNESS] OK — tous les tests passent")
		get_tree().quit(0)
	else:
		print("[HARNESS] %d échec(s)" % failures.size())
		get_tree().quit(1)
