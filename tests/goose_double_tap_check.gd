extends Node
## Régression Goose Army : un tap ne doit pas spawner/améliorer deux fois.

func _ready() -> void:
	GameManager.save_enabled = false
	await get_tree().process_frame

	var game = load("res://scenes/minigames/goose_army/goose_army.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_game()
	await get_tree().create_timer(0.1).timeout
	game._select_difficulty(1)
	await get_tree().create_timer(0.1).timeout

	game.gold = 999
	# Deux "pressed" consécutifs (touch + souris émulée).
	game._on_build_card_pressed(&"recrue")
	game._on_build_card_pressed(&"recrue")
	await get_tree().create_timer(0.15).timeout

	var nodes: Array = game.get("_tower_nodes")
	var count := 0
	for tower in nodes:
		if tower != null and is_instance_valid(tower):
			count += 1
	_check(count == 1, "deux oies recrue créées au lieu d'une (count=%d)" % count)

	if count == 1:
		game._on_perch_pressed(0)
		await get_tree().create_timer(0.05).timeout
		var tower = game.get("_tower_nodes")[0]
		game._on_upgrade_card_tower_pressed()
		game._on_upgrade_card_tower_pressed()
		await get_tree().create_timer(0.1).timeout
		_check(int(tower.level) == 2, "niveau après double tap = %d (attendu 2)" % int(tower.level))

	game.queue_free()
	await get_tree().create_timer(0.1).timeout
	if _failures.is_empty():
		print("[GOOSE] OK — anti double spawn/upgrade validé")
		get_tree().quit(0)
	else:
		print("[GOOSE] ÉCHEC — " + " | ".join(_failures))
		get_tree().quit(1)


var _failures: Array[String] = []


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
