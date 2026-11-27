extends Node
## Outil dev : captures PC de MAZE ESCAPE (vue de niveau + sortie animée).
## Utilisation : godot --path . res://tools/maze_shot.tscn
## PNG dans user://screenshots/maze_*.png

const OUT_DIR := "user://screenshots"

var _game: MazeEscape


func _ready() -> void:
	GameManager.save_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	await get_tree().process_frame
	await GameManager.play_minigame(&"maze_escape")
	_game = SceneManager.get_current_minigame() as MazeEscape
	if _game == null:
		print("[SHOT] maze_escape introuvable")
		get_tree().quit(1)
		return
	_game.save_enabled = false
	# Niveau généré et dense (les tutoriels 0..7 sont volontairement aérés).
	_game._load_level(30)
	await _wait(1.2)
	await _shot("maze_01_niveau")
	_game._load_level(150)
	await _wait(0.8)
	await _shot("maze_01b_niveau150")
	# Tutoriels de mécaniques : contrainte horizontale puis glace comptée.
	_game._load_level(2)
	await _wait(0.8)
	await _shot("maze_01c_contrainte_h")
	_game._load_level(4)
	await _wait(0.8)
	await _shot("maze_01d_glace")
	_game._load_level(150)
	await _wait(0.6)

	# Cherche une pièce qui peut sortir vers le BAS pour vérifier l'animation.
	var target_id := -1
	var target_dir := Vector2i.ZERO
	for id in _game.board.pieces:
		var piece: MazeBoard.Piece = _game.board.pieces[id]
		for dir: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
			var probe := _game.board.slide_probe(piece, dir)
			if probe[1] != null:
				target_id = id
				target_dir = dir
				break
		if target_id >= 0:
			break

	if target_id >= 0:
		print("[SHOT] sortie testée : pièce %d dir %s" % [target_id, str(target_dir)])
		# Lance la sortie sans attendre la fin : capture en plein milieu.
		_game._on_slide_requested(target_id, target_dir, 99)
		await _wait(0.30)
		await _shot("maze_02_sortie_en_cours")
		await _wait(0.8)
		await _shot("maze_03_apres_sortie")
	else:
		print("[SHOT] aucune pièce ne peut sortir sur ce niveau")

	await _wait(0.3)
	await _shot("maze_04_hud")
	print("[SHOT] dossier : %s" % ProjectSettings.globalize_path(OUT_DIR))
	get_tree().quit(0)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null:
		push_error("[SHOT] image vide pour %s" % shot_name)
		return
	var path := "%s/%s.png" % [OUT_DIR, shot_name]
	image.save_png(path)
	print("[SHOT] %s" % ProjectSettings.globalize_path(path))
