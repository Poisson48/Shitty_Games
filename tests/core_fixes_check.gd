extends Node
## Régression des correctifs QA : toast, ids inconnus, current_id.

var _failures: Array[String] = []


func _ready() -> void:
	GameManager.save_enabled = false
	await get_tree().process_frame

	# 1) Toast global réellement affiché.
	SignalBus.toast_requested.emit("TEST TOAST", ShittyStyle.GREEN)
	await get_tree().process_frame
	var toast = GameManager.get("_toast_label")
	_check(toast != null and toast.visible, "toast non affiché")

	# 2) Un id inconnu ne pollue ni score ni complétion.
	var before_completed := GameManager.completed.size()
	SignalBus.minigame_result.emit(&"unknown_test_id", true, 12345, 3)
	await get_tree().process_frame
	_check(GameManager.completed.size() == before_completed, "id inconnu ajouté aux complétés")
	_check(GameManager.get_best(&"unknown_test_id") == 0, "id inconnu ajouté aux scores")

	# 3) SceneManager garde l'id courant après un chargement.
	var minigame = await SceneManager.play_minigame(&"cat_sort")
	_check(minigame != null, "cat_sort non chargé")
	_check(SceneManager.get_current_id() == &"cat_sort",
		"current_id='%s' au lieu de cat_sort" % SceneManager.get_current_id())
	if minigame != null:
		minigame.finish(true, 1, 0.0)

	await get_tree().create_timer(0.3).timeout
	if _failures.is_empty():
		print("[CORE] OK — toast, ids inconnus et current_id validés")
		get_tree().quit(0)
	else:
		print("[CORE] ÉCHEC — " + " | ".join(_failures))
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
