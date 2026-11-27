extends Node
## Vérifie le mini-jeu TEMPLATE de bout en bout avec les auto-timers réduits.

func _ready() -> void:
	GameManager.save_enabled = false
	await get_tree().process_frame
	var packed: PackedScene = load("res://scenes/minigames/_template/template_minigame.tscn")
	var game: MinigameBase = packed.instantiate()
	add_child(game)
	game.difficulty_auto_seconds = 0.2
	game.endless_auto_seconds = 0.2
	game.start_game()
	await get_tree().create_timer(0.5).timeout

	if game.phase != MinigameBase.Phase.RUNNING:
		_fail("phase %s au lieu de RUNNING" % game.phase)
		return

	for i in 4:
		game._on_tap()
		await get_tree().process_frame

	await get_tree().create_timer(1.2).timeout
	if game.phase != MinigameBase.Phase.ENDED:
		_fail("le template ne s'est pas terminé (phase %s)" % game.phase)
		return
	if game.score <= 0:
		_fail("score nul")
		return
	print("[TEMPLATE] OK — score=%d étoiles=%d" % [game.score, game.get_stars()])
	get_tree().quit(0)


func _fail(message: String) -> void:
	print("[TEMPLATE] ÉCHEC — " + message)
	get_tree().quit(1)
