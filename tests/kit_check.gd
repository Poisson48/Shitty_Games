extends Node
## Vérifie les briques du MINIGAME KIT (composants UI + helpers de base).

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	await _test_difficulty()
	await _test_endless_offer()
	await _test_lesson()
	_test_announcement_and_pips()

	if _failures.is_empty():
		print("[KIT] OK — briques partagées validées")
		get_tree().quit(0)
	else:
		for failure in _failures:
			print("[KIT] ÉCHEC — " + failure)
		get_tree().quit(1)


func _test_difficulty() -> void:
	var select := DifficultySelect.new()
	add_child(select)
	select.open([
		{"title": "FACILE", "details": "test 1", "color": ShittyStyle.GREEN},
		{"title": "NORMAL", "details": "test 2", "color": ShittyStyle.YELLOW},
		{"title": "EXPERT", "details": "test 3", "color": ShittyStyle.PINK},
	], 1, 0.25, "TEST DIFFICULTÉ", "sous-titre")
	var picked: int = await select.selected
	_check(picked == 1, "DifficultySelect : auto-choix = %d au lieu de 1" % picked)
	_check(not select.visible, "DifficultySelect : panneau encore visible après choix")
	select.queue_free()


func _test_endless_offer() -> void:
	var offer := EndlessOffer.new()
	add_child(offer)
	offer.open("TEST", "sous-titre", "CONTINUER", "TERMINER", 0.25)
	var keep_going: bool = await offer.decided
	_check(keep_going == false, "EndlessOffer : auto-décision devrait banquer")
	offer.queue_free()


func _test_lesson() -> void:
	var lesson := LessonPanel.new()
	add_child(lesson)
	lesson.open({
		"title": "RATÉ !",
		"correct_text": "BONNE OPTION — 1 €",
		"chosen_text": "MAUVAIS CHOIX — 2 €",
		"note": "Test.",
	}, 0.25)
	await lesson.continued
	_check(not lesson.visible, "LessonPanel : panneau encore visible")
	lesson.queue_free()


func _test_announcement_and_pips() -> void:
	var announcement := Announcement.new()
	add_child(announcement)
	announcement.announce("TEST", ShittyStyle.YELLOW, 40, 0.2)
	_check(announcement.visible, "Announcement : non visible après announce()")

	var pips := LevelPips.new()
	pips.size = Vector2(200, 22)
	add_child(pips)
	pips.set_count(4)
	pips.set_progress(2, [0, 1])
	_check(pips.visible, "LevelPips : non visible")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
