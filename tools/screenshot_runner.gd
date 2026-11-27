extends Node
## ============================================================================
##  Outil de capture d'écran (dev uniquement) — PAS inclus dans l'export.
## ============================================================================
##  Lance le jeu en fenêtré, capture le menu, chaque mini-jeu et son écran de
##  résultat, puis quitte. Utile pour vérifier le "juice" sans jouer.
##
##  Utilisation (pas de --headless : il faut un vrai rendu) :
##      godot --path . res://tools/screenshot.tscn --resolution 540x960
##
##  Les PNG atterrissent dans user://screenshots (chemin affiché à la fin).
## ============================================================================

const OUT_DIR := "user://screenshots"


func _ready() -> void:
	GameManager.save_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_add_background()
	await get_tree().process_frame

	print("[SHOT] Capture du menu…")
	await SceneManager.go_to_menu()
	await _wait(0.9)
	await _shot("01_menu")

	for entry in SceneManager.get_minigames():
		var scene_path := String(entry["scene"])
		if not ResourceLoader.exists(scene_path):
			print("[SHOT] SKIP %s (scène absente)" % entry["id"])
			continue

		var minigame_id: StringName = entry["id"]
		print("[SHOT] Capture de %s…" % minigame_id)
		# Passer par le GameManager garantit que les overlays précédents sont
		# masqués et que l'état global est cohérent (comme en vrai jeu).
		await GameManager.play_minigame(minigame_id)
		var minigame := SceneManager.get_current_minigame()
		if minigame == null:
			continue
		await _wait(1.5)
		await _shot("02_" + String(minigame_id))

		# Score réaliste pour la capture de l'écran de résultat.
		var final_score := 700
		minigame.finish(true, final_score, 0.0)
		await _wait(1.6)
		await _shot("03_" + String(minigame_id) + "_result")

	print("[SHOT] Dossier : %s" % ProjectSettings.globalize_path(OUT_DIR))
	get_tree().quit(0)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null:
		push_error("[SHOT] Image vide pour %s" % shot_name)
		return
	var path := "%s/%s.png" % [OUT_DIR, shot_name]
	var error := image.save_png(path)
	print("[SHOT] %s -> %s (erreur=%d)" % [shot_name, ProjectSettings.globalize_path(path), error])
