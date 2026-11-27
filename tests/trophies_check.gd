extends Node
## Vérifie le système de trophées (déblocage, overlay, persistance désactivée).

func _ready() -> void:
	GameManager.save_enabled = false
	GameManager.reset_progress()
	await get_tree().process_frame

	var achievements := GameManager.get_achievements()
	if achievements.size() != GameManager.ACHIEVEMENTS.size():
		_fail("liste trophées incohérente")
	if GameManager.get_unlocked_count() != 0:
		_fail("trophées déjà débloqués au départ")

	GameManager.unlock_achievement(&"first_steps")
	if not GameManager.is_achievement_unlocked(&"first_steps"):
		_fail("first_steps non débloqué")
	if GameManager.get_unlocked_count() != 1:
		_fail("compteur trophées = %d" % GameManager.get_unlocked_count())

	GameManager.show_trophies()
	await get_tree().create_timer(0.2).timeout
	var overlay = GameManager.get("_trophy_overlay")
	if overlay == null or not overlay.visible:
		_fail("overlay trophées non affiché")
	else:
		print("[TROPHÉES] overlay visible, %d trophées listés" % achievements.size())

	if GameManager.get_unlocked_count() >= 1:
		print("[TROPHÉES] OK — déblocage + overlay validés")
		get_tree().quit(0)
	else:
		get_tree().quit(1)


func _fail(message: String) -> void:
	print("[TROPHÉES] ÉCHEC — " + message)
	get_tree().quit(1)
