class_name MinigameBase
extends Control
## ============================================================================
##  MinigameBase — le contrat que TOUS les mini-jeux doivent respecter.
## ============================================================================
##
##  Un mini-jeu = une scène (Control racine, pleine page) + un script qui
##  hérite de MinigameBase.
##
##  CYCLE DE VIE (géré par le SceneManager, ne pas le coder soi-même) :
##    _on_ready()      -> une seule fois, quand la scène est instanciée
##    _start_game()    -> quand le joueur peut commencer à jouer
##    _on_tick(delta)  -> chaque frame pendant la partie (timer inclus)
##    _end_game(...)   -> au moment du résultat (anime la fin si besoin)
##    _on_time_up()    -> optionnel, quand duration_limit est atteint
##
##  CE QUE LE MINI-JEU N'A PAS LE DROIT DE FAIRE :
##    - redéfinir _ready(), _process() ou _input() (utiliser les hooks)
##    - appeler SceneManager / GameManager / le menu directement
##    - changer de scène tout seul
##
##  POUR TERMINER UNE PARTIE : finish(success, score, delay).
##  Le bus est prévenu automatiquement, le GameManager affiche le résultat.
##
##  RACCOURCIS DE JUICE DISPONIBLES :
##    shake(), sfx(), float_text(), burst(), haptic(), pop()
##    flash_screen(), announce(), choose_difficulty(), show_endless_offer(),
##    show_lesson()
##  Ces 5 derniers viennent du MINIGAME KIT (ui/*.gd) : ils évitent de recoder
##  les mêmes écrans dans chaque jeu. Voir docs/MINIGAME_KIT.md.
## ============================================================================

# ---------------------------------------------------------------------------
#  SIGNAUX LOCAUX (pour le HUD interne au mini-jeu)
# ---------------------------------------------------------------------------
signal game_started()
signal game_ended(success: bool, score: int, stars: int)
signal local_score_changed(score: int)
signal time_left_changed(time_left: float)
signal phase_changed(new_phase: int)

enum Phase { IDLE, RUNNING, ENDED }

# ---------------------------------------------------------------------------
#  IDENTITÉ
# ---------------------------------------------------------------------------
@export_group("Identité")
## Doit correspondre à l'id du registre SceneManager. Rempli automatiquement
## par le SceneManager si laissé vide.
@export var minigame_id: StringName = &""
@export var display_name: String = "Mini-jeu"
@export_multiline var tagline: String = ""

# ---------------------------------------------------------------------------
#  RÈGLES DE SCORE
# ---------------------------------------------------------------------------
@export_group("Règles")
## Durée max en secondes. 0 = pas de limite. À l'expiration, _on_time_up()
## est appelé (par défaut : défaite).
@export_range(0.0, 300.0, 0.5) var duration_limit: float = 0.0

## Seuils de score pour 1, 2 puis 3 étoiles. Doit contenir 3 valeurs.
@export var star_thresholds: PackedInt32Array = PackedInt32Array([100, 250, 400])

## Score maximum affichable (pure cosmétique, pour les barres de score).
@export var score_cap: int = 999

# ---------------------------------------------------------------------------
#  ÉTAT PUBLIC (lecture seule pour les sous-classes, utilisez les helpers)
# ---------------------------------------------------------------------------
var score: int = 0
## Coup de pouce accordé par le GameManager après des échecs répétés (0 ou 2).
## Les mini-jeux peuvent l'utiliser pour adoucir le prochain départ.
var assist_level: int = 0
var phase: Phase = Phase.IDLE
var elapsed_time: float = 0.0
var time_left: float = 0.0

# ---------------------------------------------------------------------------
#  INTERNE
# ---------------------------------------------------------------------------
var _finish_scheduled: bool = false
var _finish_success: bool = false
var _finish_score: int = 0
var _shake_tween: Tween
var _rest_position: Vector2 = Vector2.ZERO
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


# ===========================================================================
#  CYCLE DE VIE — implémenté ici, à NE PAS redéfinir dans les sous-classes.
# ===========================================================================
func _ready() -> void:
	# Le mini-jeu occupe toujours tout l'écran fourni par le SceneManager.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_rng.randomize()
	set_process(false)  # pas de tick tant que la partie n'a pas commencé
	_on_ready()


func _process(delta: float) -> void:
	if phase != Phase.RUNNING:
		return

	elapsed_time += delta

	if duration_limit > 0.0:
		time_left = maxf(0.0, time_left - delta)
		time_left_changed.emit(time_left)
		if time_left <= 0.0:
			_on_time_up()
			return

	_on_tick(delta)


# ===========================================================================
#  API PUBLIQUE
# ===========================================================================

## Démarre la partie. Appelé par le SceneManager — pas par le mini-jeu.
func start_game() -> void:
	if phase == Phase.RUNNING:
		return

	phase = Phase.RUNNING
	score = 0
	elapsed_time = 0.0
	time_left = duration_limit
	_finish_scheduled = false
	_rest_position = position
	set_process(true)

	phase_changed.emit(phase)
	game_started.emit()
	SignalBus.minigame_started.emit(minigame_id)
	_start_game()

	if duration_limit > 0.0:
		time_left_changed.emit(time_left)


## Termine la partie proprement.
## success : victoire ou défaite.
## final_score : -1 pour garder le score courant.
## delay : temps d'animation de fin avant d'envoyer le résultat (juice).
func finish(success: bool, final_score: int = -1, delay: float = 0.0) -> void:
	if phase != Phase.RUNNING or _finish_scheduled:
		return

	_finish_scheduled = true
	_finish_success = success
	_finish_score = score if final_score < 0 else final_score
	set_process(false)

	if delay <= 0.0:
		_complete_finish()
		return

	# Timer indépendant de la pause : la fin doit aboutir même en pause.
	await get_tree().create_timer(delay, true).timeout
	if not is_inside_tree() or phase == Phase.ENDED:
		return
	_complete_finish()


## Ajoute des points et fait apparaître un "+X" flottant si une position est
## fournie (coordonnées locales du mini-jeu).
func add_score(points: int, at_local_position: Vector2 = Vector2.INF) -> void:
	if points == 0:
		return

	score = maxi(0, score + points)
	score = mini(score, score_cap)
	local_score_changed.emit(score)
	SignalBus.run_score_changed.emit(score)
	if at_local_position != Vector2.INF:
		float_text("+%d" % points, at_local_position)


## Nombre d'étoiles (0 à 3) pour le score courant.
func get_stars() -> int:
	var stars := 0
	for threshold in star_thresholds:
		if score >= threshold:
			stars += 1
	return mini(stars, 3)


## Vrai si le joueur peut interagir (partie en cours, pas de fin programmée).
func is_playable() -> bool:
	return phase == Phase.RUNNING and not _finish_scheduled


# ===========================================================================
#  HOOKS VIRTUELS — à redéfinir dans chaque mini-jeu
# ===========================================================================

## Appelé une fois, à l'instanciation de la scène. Construisez votre décor ici.
func _on_ready() -> void:
	pass


## Appelé quand la partie démarre (après le fade-in du SceneManager).
func _start_game() -> void:
	pass


## Appelé chaque frame pendant la partie. Remplace _process().
func _on_tick(_delta: float) -> void:
	pass


## Appelé au moment du résultat. La scène va être déchargée : jouez ici la
## petite animation de fin (mais les signaux partent déjà vers le GameManager).
func _end_game(_success: bool) -> void:
	pass


## Appelé quand duration_limit est atteinte. Par défaut : défaite.
func _on_time_up() -> void:
	finish(false)


# ===========================================================================
#  OUTILS DE JUICE
# ===========================================================================

## Tremblement d'écran local (le mini-jeu plein écran bouge tout entier).
func shake(strength: float = 14.0, duration: float = 0.35) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	_shake_tween = create_tween()
	var steps := maxi(3, int(duration / 0.03))
	for i in steps:
		var falloff := 1.0 - float(i) / float(steps)
		var offset := Vector2(
			_rng.randf_range(-1.0, 1.0),
			_rng.randf_range(-1.0, 1.0)
		) * strength * falloff
		_shake_tween.tween_property(self, "position", _rest_position + offset, duration / float(steps))
	_shake_tween.tween_property(self, "position", _rest_position, 0.06)


## Joue un son procédural (voir la liste dans AudioManager).
func sfx(sound: StringName, pitch_variation: float = 0.05) -> void:
	SignalBus.sfx_requested.emit(sound, pitch_variation)


## Vibrations mobiles (no-op sur desktop).
func haptic(duration_ms: int = 40) -> void:
	SignalBus.haptic_requested.emit(duration_ms)


## Texte flottant local qui monte et s'efface (dégâts, +score, vannes).
func float_text(
	text: String,
	at_local_position: Vector2,
	color: Color = Color.WHITE,
	font_size: int = 34
) -> void:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.1))
	label.add_theme_constant_override("outline_size", 6)
	label.position = at_local_position
	label.pivot_offset = Vector2(30, 18)
	add_child(label)

	var tween := create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 70.0, 0.7) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.7).set_delay(0.2)
	tween.tween_property(label, "scale", Vector2(1.15, 1.15), 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(label.queue_free)


## Petite explosion de particules (impact, pop, poussière...).
func burst(
	at_local_position: Vector2,
	color: Color = Color(1.0, 0.85, 0.3),
	amount: int = 14,
	speed: float = 260.0
) -> void:
	var particles := CPUParticles2D.new()
	particles.position = at_local_position
	particles.amount = amount
	particles.lifetime = 0.55
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.direction = Vector2.UP
	particles.spread = 180.0
	particles.initial_velocity_min = speed * 0.45
	particles.initial_velocity_max = speed
	particles.gravity = Vector2(0.0, 520.0)
	particles.scale_amount_min = 2.0
	particles.scale_amount_max = 5.0
	particles.color = color
	particles.emitting = true
	add_child(particles)
	particles.finished.connect(particles.queue_free)


## Pop d'apparition (le nœud grossit brièvement depuis 0.4).
## Fonctionne sur un Control comme sur un Node2D (pivot géré seulement si Control).
func pop(node: CanvasItem, duration: float = 0.28) -> void:
	if node == null:
		return
	node.scale = Vector2(0.4, 0.4)
	if node is Control:
		(node as Control).pivot_offset = (node as Control).size * 0.5
	var tween := create_tween()
	tween.tween_property(node, "scale", Vector2.ONE, duration) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Hit-stop : fige le temps quelques millisecondes à l'impact (game feel).
## Attention : à utiliser avec parcimonie, jamais plus de ~0.08 s.
func hit_stop(duration: float = 0.055, frozen_time_scale: float = 0.04) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Engine.time_scale = frozen_time_scale
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


# ===========================================================================
#  MINIGAME KIT — briques partagées (voir docs/MINIGAME_KIT.md)
# ===========================================================================
var _announcer: Announcement
var _screen_flash: ColorRect
var _screen_flash_tween: Tween
var _click_guards: Dictionary = {}


## Anti double-événement Android (touch + souris émulée) et anti double-tap.
## À appeler en tête des handlers d'action :
##     if is_duplicate_click(&"build"): return
func is_duplicate_click(action_id: StringName, window_ms: int = 300) -> bool:
	var now := Time.get_ticks_msec()
	var last := int(_click_guards.get(action_id, -100000))
	if now - last < window_ms:
		return true
	_click_guards[action_id] = now
	return false


## Grande bannière de texte animée (vague, niveau, boss, combo…).
func announce(text: String, color: Color = ShittyStyle.YELLOW, font_size: int = 44, hold: float = 1.0) -> void:
	if _announcer == null or not is_instance_valid(_announcer):
		_announcer = Announcement.new()
		add_child(_announcer)
	_announcer.announce(text, color, font_size, hold)


## Flash plein écran (impact, boss, erreur).
func flash_screen(color: Color = ShittyStyle.RED, peak: float = 0.45, duration: float = 0.35) -> void:
	if _screen_flash == null or not is_instance_valid(_screen_flash):
		_screen_flash = ColorRect.new()
		_screen_flash.name = "KitScreenFlash"
		_screen_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_screen_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_screen_flash.z_index = 80
		add_child(_screen_flash)
	_screen_flash.color = color
	_screen_flash.modulate.a = clampf(peak, 0.0, 1.0)
	_screen_flash.visible = true
	if _screen_flash_tween != null and _screen_flash_tween.is_valid():
		_screen_flash_tween.kill()
	_screen_flash_tween = create_tween()
	_screen_flash_tween.tween_property(_screen_flash, "modulate:a", 0.0, duration)
	_screen_flash_tween.tween_callback(func() -> void: _screen_flash.visible = false)


## Ouvre l'écran de difficulté et attend le choix. À utiliser dans _start_game().
## Retourne l'index choisi (auto-choix après auto_seconds).
func choose_difficulty(
	options: Array,
	default_index: int = 1,
	auto_seconds: float = 8.0,
	title: String = "CHOISIS TA DIFFICULTÉ",
	subtitle: String = ""
) -> int:
	if options.is_empty():
		return 0
	var select := DifficultySelect.new()
	add_child(select)
	select.open(options, default_index, auto_seconds, title, subtitle)
	var index: int = await select.selected
	select.queue_free()
	return index


## Ouvre le panneau de fin « TERMINER / CONTINUER EN SANS-FIN ».
## Retourne true si le joueur continue, false s'il banque (ou auto-bank).
func show_endless_offer(
	title: String = "VICTOIRE !",
	subtitle: String = "",
	continue_text: String = "CONTINUER EN SANS-FIN",
	bank_text: String = "TERMINER",
	auto_seconds: float = 8.0
) -> bool:
	var offer := EndlessOffer.new()
	add_child(offer)
	offer.open(title, subtitle, continue_text, bank_text, auto_seconds)
	var keep_going: bool = await offer.decided
	offer.queue_free()
	return keep_going


## Affiche une leçon / explication et attend « CONTINUER ».
func show_lesson(data: Dictionary, auto_seconds: float = 8.0) -> void:
	var lesson := LessonPanel.new()
	add_child(lesson)
	lesson.open(data, auto_seconds)
	await lesson.continued
	lesson.queue_free()


# ===========================================================================
#  INTERNE
# ===========================================================================
func _complete_finish() -> void:
	phase = Phase.ENDED
	score = _finish_score
	_finish_scheduled = false
	set_process(false)
	_end_game(_finish_success)

	var stars := get_stars()
	phase_changed.emit(phase)
	game_ended.emit(_finish_success, score, stars)

	# Signaux globaux : les deux formes sont émises volontairement (cf. doc).
	SignalBus.minigame_result.emit(minigame_id, _finish_success, score, stars)
	if _finish_success:
		SignalBus.minigame_finished.emit(score)
	else:
		SignalBus.minigame_failed.emit()
