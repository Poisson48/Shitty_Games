extends Node
## ============================================================================
##  SceneManager — chargement / déchargement des mini-jeux et transitions.
## ============================================================================
##
##  C'est le SEUL endroit du projet qui sait comment on passe d'un écran à un
##  autre. Les mini-jeux ne changent jamais de scène eux-mêmes : ils appellent
##  MinigameBase.finish() et le GameManager décide de la suite.
##
##  POUR AJOUTER UN MINI-JEU :
##    1. Créer le dossier  res://scenes/minigames/mon_jeu/
##    2. Créer  mon_jeu.tscn  (racine Control + script héritant MinigameBase)
##    3. Ajouter UNE entrée dans MINIGAMES ci-dessous. C'est tout.
##
##  Le menu principal se construit automatiquement à partir de MINIGAMES.
## ============================================================================

const SCREEN_LAYER := 10
const FADE_LAYER := 100
const FADE_COLOR := Color(0.043, 0.033, 0.078)
const FADE_OUT_TIME := 0.20
const FADE_IN_TIME := 0.26

## Registre des mini-jeux. L'ordre de ce tableau = l'ordre du menu.
## Champs : id (StringName unique), title, tagline, scene, accent (couleur UI),
## music (piste AudioManager jouée pendant le mini-jeu).
const MINIGAMES := [
	{
		"id": &"goose_army",
		"title": "GOOSE ARMY",
		"tagline": "Des oies armées, un dinosaure. La pub était mensongère.",
		"scene": "res://scenes/minigames/goose_army/goose_army.tscn",
		"accent": Color(1.0, 0.82, 0.4),
		"music": &"goose_army",
	},
	{
		"id": &"fake_choice",
		"title": "LE FAUX CHOIX",
		"tagline": "Sauver le trésor ou le chien ? Les deux vont souffrir.",
		"scene": "res://scenes/minigames/fake_choice/fake_choice.tscn",
		"accent": Color(1.0, 0.45, 0.6),
		"music": &"fake_choice",
	},
	{
		"id": &"cat_sort",
		"title": "CAT SORT",
		"tagline": "0,1 % des joueurs réussissent. La pub n'a pas précisé lesquels.",
		"scene": "res://scenes/minigames/cat_sort/cat_sort.tscn",
		"accent": Color(0.55, 0.85, 1.0),
		"music": &"cat_sort",
	},
	{
		"id": &"crowd_run",
		"title": "CROWD RUN",
		"tagline": "Une foule bleue, des portes +20, une foule rouge. 0,1 % des joueurs y arrivent.",
		"scene": "res://scenes/minigames/crowd_run/crowd_run.tscn",
		"accent": Color(0.36, 0.78, 1.0),
		"music": &"crowd_run",
	},
	{
		"id": &"maze_escape",
		"title": "MAZE ESCAPE",
		"tagline": "Glisse les blocs vers la sortie de leur couleur. 300 niveaux, 0 pub, 0 chrono.",
		"scene": "res://scenes/minigames/maze_escape/maze_escape.tscn",
		"accent": Color(0.35, 0.95, 0.65),
		"music": &"cat_sort",
	},
]

var _screen_layer: CanvasLayer
var _screen_host: Control
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _current_screen: Control
var _current_id: StringName = &""
var _busy: bool = false
var _fade_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_layers()


# ===========================================================================
#  API PUBLIQUE
# ===========================================================================

## Charge, instancie et démarre un mini-jeu (avec fade). Retourne la scène.
func play_minigame(id: StringName, assist_level: int = 0) -> MinigameBase:
	if _busy:
		push_warning("SceneManager occupé : play_minigame(%s) ignoré." % id)
		return null

	var entry := get_minigame(id)
	if entry.is_empty():
		push_error("Mini-jeu inconnu dans le registre : %s" % id)
		return null

	var scene_path: String = entry["scene"]
	if not ResourceLoader.exists(scene_path):
		push_error("Scène introuvable : %s" % scene_path)
		return null

	_busy = true
	_current_id = id
	await _fade_to(1.0, FADE_OUT_TIME)
	# Générer/changer la musique pendant l'écran noir (évite un freeze visible).
	SignalBus.music_requested.emit(entry.get("music", id))
	_clear_current()
	# _clear_current() remet l'id à zéro : on le restaure pour que
	# get_current_id()/reload_current() restent valides après un chargement.
	_current_id = id

	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("Impossible de charger la scène : %s" % scene_path)
		_busy = false
		await _fade_to(0.0, FADE_IN_TIME)
		return null

	var instance := packed.instantiate()
	if instance is not MinigameBase:
		push_error("La scène %s doit avoir un script héritant de MinigameBase." % scene_path)
		instance.queue_free()
		_busy = false
		await _fade_to(0.0, FADE_IN_TIME)
		return null

	var minigame := instance as MinigameBase
	if minigame.minigame_id.is_empty():
		minigame.minigame_id = id
	if minigame.display_name == "Mini-jeu":
		minigame.display_name = String(entry["title"])
	minigame.assist_level = maxi(0, assist_level)

	_screen_host.add_child(minigame)
	_current_screen = minigame
	SignalBus.minigame_loaded.emit(id)

	# On laisse une frame de layout avant le fade-in : les anchors sont prêtes.
	await get_tree().process_frame
	await _fade_to(0.0, FADE_IN_TIME)
	_busy = false
	minigame.start_game()
	return minigame


## Retourne au menu principal (reconstruit à partir du registre).
func go_to_menu() -> void:
	if _busy:
		return

	_busy = true
	_current_id = &""
	await _fade_to(1.0, 0.18)
	# La génération de la piste se fait pendant l'écran noir.
	SignalBus.music_requested.emit(&"menu")
	_clear_current()

	var menu := MainMenu.new()
	_screen_host.add_child(menu)
	_current_screen = menu
	await get_tree().process_frame
	await _fade_to(0.0, 0.28)
	_busy = false


## Recharge le mini-jeu courant depuis zéro.
func reload_current() -> MinigameBase:
	if _current_id.is_empty():
		return null
	return await play_minigame(_current_id)


# ===========================================================================
#  REGISTRE / REQUÊTES
# ===========================================================================

## Copie du registre (le menu l'utilise pour se construire tout seul).
func get_minigames() -> Array:
	return MINIGAMES.duplicate(true)


func has_minigame(id: StringName) -> bool:
	return not get_minigame(id).is_empty()


func get_minigame(id: StringName) -> Dictionary:
	for entry in MINIGAMES:
		if entry["id"] == id:
			return entry
	return {}


## Id du mini-jeu suivant, ou &"" si on est au dernier.
func get_next_id(id: StringName) -> StringName:
	for i in MINIGAMES.size():
		if MINIGAMES[i]["id"] == id:
			if i + 1 < MINIGAMES.size():
				return MINIGAMES[i + 1]["id"]
			return &""
	return &""


func get_current_id() -> StringName:
	return _current_id


## Mini-jeu actuellement affiché (null si on est sur le menu).
func get_current_minigame() -> MinigameBase:
	return _current_screen as MinigameBase


## Écran actuellement affiché (menu ou mini-jeu).
func get_current_screen() -> Control:
	return _current_screen


func is_busy() -> bool:
	return _busy


# ===========================================================================
#  INTERNE
# ===========================================================================

func _build_layers() -> void:
	# --- Couche des écrans (menu + mini-jeux) ---
	_screen_layer = CanvasLayer.new()
	_screen_layer.name = "ScreenLayer"
	_screen_layer.layer = SCREEN_LAYER
	add_child(_screen_layer)

	_screen_host = Control.new()
	_screen_host.name = "ScreenHost"
	_screen_host.mouse_filter = Control.MOUSE_FILTER_PASS
	_screen_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_layer.add_child(_screen_host)

	# --- Couche de transition (au-dessus de tout) ---
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "FadeLayer"
	_fade_layer.layer = FADE_LAYER
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeRect"
	_fade_rect.color = FADE_COLOR
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.modulate.a = 0.0
	_fade_rect.visible = false
	_fade_layer.add_child(_fade_rect)


func _clear_current() -> void:
	if is_instance_valid(_current_screen):
		_current_screen.queue_free()
	_current_screen = null
	_current_id = &""


## Fait varier l'opacité du voile noir. alpha=1 => écran noir.
func _fade_to(alpha: float, duration: float) -> void:
	_fade_rect.visible = alpha > 0.001 or _fade_rect.modulate.a > 0.001
	_fade_rect.mouse_filter = (
		Control.MOUSE_FILTER_STOP if alpha > 0.001 else Control.MOUSE_FILTER_IGNORE
	)

	# En headless (tests, CI) on saute les fondus : c'est instantané.
	if DisplayServer.get_name() == "headless" or duration <= 0.0:
		_fade_rect.modulate.a = alpha
		if alpha <= 0.001:
			_fade_rect.visible = false
		return

	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade_tween.tween_property(_fade_rect, "modulate:a", alpha, duration)
	await _fade_tween.finished

	if alpha <= 0.001:
		_fade_rect.visible = false
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
