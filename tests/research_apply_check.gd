extends Node
## Vérifie l'application concrète du rapport de recherche : goal-gradient,
## aide après 2 échecs, paliers de trophées.

func _ready() -> void:
	GameManager.save_enabled = false
	await get_tree().process_frame

	# Goal-gradient : un objectif suivant est toujours proposé.
	var goal := GameManager.get_next_goal_text()
	_check(not goal.is_empty(), "goal-gradient vide")

	# Paliers de trophées.
	var tiers := {}
	for achievement in GameManager.get_achievements():
		tiers[String(achievement.get("tier", ""))] = true
	_check(tiers.size() >= 3, "paliers de trophées manquants")

	# Aide après 2 échecs.
	GameManager.loss_streaks[&"goose_army"] = 2
	_check(GameManager.get_assist_level(&"goose_army") == 2, "assist level != 2")
	var tip := String(GameManager._assist_tip(&"goose_army", 2))
	_check(not tip.is_empty(), "tip d'aide vide")

	# Goose : +50 or au départ avec l'aide.
	var goose = load("res://scenes/minigames/goose_army/goose_army.tscn").instantiate()
	goose.assist_level = 2
	add_child(goose)
	await get_tree().process_frame
	goose.start_game()
	await get_tree().create_timer(0.1).timeout
	goose._select_difficulty(1)
	await get_tree().create_timer(0.1).timeout
	_check(int(goose.gold) == 150, "or de départ Goose = %d (attendu 150)" % int(goose.gold))
	goose.queue_free()

	# Cat : +1 indice au départ avec l'aide.
	var cat = load("res://scenes/minigames/cat_sort/cat_sort.tscn").instantiate()
	cat.assist_level = 2
	add_child(cat)
	await get_tree().process_frame
	cat.start_game()
	await get_tree().create_timer(0.1).timeout
	_check(int(cat.get("_hint_charges")) == 3, "indices Cat = %s (attendu 3)" % str(cat.get("_hint_charges")))
	cat.queue_free()

	await get_tree().create_timer(0.1).timeout
	if _failures.is_empty():
		print("[RESEARCH] OK — goal-gradient, paliers, aide 2 échecs validés")
		get_tree().quit(0)
	else:
		print("[RESEARCH] ÉCHEC — " + " | ".join(_failures))
		get_tree().quit(1)


var _failures: Array[String] = []


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
