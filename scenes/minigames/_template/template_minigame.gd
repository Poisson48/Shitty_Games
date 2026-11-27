extends MinigameBase
## ============================================================================
##  TEMPLATE de mini-jeu — point de départ pour les prochains jeux.
## ============================================================================
##  Ce fichier n'est PAS dans le registre : ouvre-le manuellement dans Godot
##  (scenes/minigames/_template/template_minigame.tscn) ou copie le dossier
##  pour créer un nouveau mini-jeu.
##
##  Il montre les briques du MINIGAME KIT en conditions réelles :
##    - choix de difficulté           -> choose_difficulty() (MinigameBase)
##    - HUD / score                   -> ShittyStyle + add_score()
##    - bannière + flash              -> announce() / flash_screen()
##    - fin de partie / étoiles       -> finish()
##    - proposition sans-fin          -> show_endless_offer()
##
##  Règles du jeu-démo : tape le bouton cible N fois. La difficulté fixe N et le
##  multiplicateur. Après la victoire, tu peux continuer en sans-fin.
## ============================================================================

@export var difficulty_auto_seconds: float = 8.0
@export var endless_auto_seconds: float = 8.0

const DIFFICULTIES := [
	{"title": "FACILE", "details": "3 tapes · score x0,8", "color": ShittyStyle.GREEN, "badge": "F",
		"taps": 3, "multiplier": 0.8},
	{"title": "NORMAL", "details": "4 tapes · score x1,0", "color": ShittyStyle.YELLOW, "badge": "N",
		"taps": 4, "multiplier": 1.0},
	{"title": "CAUCHEMAR", "details": "5 tapes · score x1,5", "color": ShittyStyle.PINK, "badge": "C",
		"taps": 5, "multiplier": 1.5},
]

var _score_label: Label
var _info_label: Label
var _tap_button: Button
var _target_taps: int = 4
var _tap_count: int = 0
var _multiplier: float = 1.0
var _in_endless: bool = false
var _busy: bool = false
var _difficulty_name: String = "NORMAL"


func _on_ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _start_game() -> void:
	var options: Array = []
	for difficulty in DIFFICULTIES:
		options.append({
			"title": difficulty["title"],
			"details": difficulty["details"],
			"color": difficulty["color"],
			"badge": difficulty["badge"],
		})
	var index := await choose_difficulty(
		options, 1, difficulty_auto_seconds,
		"TEMPLATE — CHOISIS TA DIFFICULTÉ",
		"Copie ce mini-jeu pour démarrer le prochain."
	)
	var difficulty: Dictionary = DIFFICULTIES[index]
	_difficulty_name = String(difficulty["title"])
	_multiplier = float(difficulty["multiplier"])
	_target_taps = int(difficulty["taps"])
	_tap_count = 0
	_in_endless = false
	_busy = false
	_tap_button.disabled = false
	update_hud()
	announce("C'EST PARTI !", ShittyStyle.YELLOW, 40, 0.9)


func _on_tick(_delta: float) -> void:
	pass  # Pas de timer dans ce template : la partie se termine au score.


func _end_game(_success: bool) -> void:
	_tap_button.disabled = true


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = ShittyStyle.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	margin.add_child(vbox)

	vbox.add_child(ShittyStyle.make_label("TEMPLATE", 52, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true))
	vbox.add_child(ShittyStyle.make_label(
		"Tape le bouton. Copie ce dossier pour un nouveau mini-jeu.",
		18, ShittyStyle.MUTED
	))

	_score_label = ShittyStyle.make_label("SCORE 0", 30, ShittyStyle.INK)
	vbox.add_child(_score_label)

	_info_label = ShittyStyle.make_label("", 20, ShittyStyle.MUTED)
	vbox.add_child(_info_label)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	_tap_button = ShittyStyle.make_button("TAPER !", ShittyStyle.PINK, ShittyStyle.DARK_INK, 40, 220)
	_tap_button.custom_minimum_size = Vector2(0, 220)
	_tap_button.disabled = true
	_tap_button.pressed.connect(_on_tap)
	vbox.add_child(_tap_button)

	vbox.add_child(ShittyStyle.make_label(
		"Astuce : remplace ce bouton par ton gameplay, garde le flux.",
		15, ShittyStyle.MUTED
	))


func _on_tap() -> void:
	if _busy or phase != Phase.RUNNING:
		return
	_tap_count += 1
	add_score(int(round(100.0 * _multiplier)))
	pop(_tap_button)
	update_hud()
	if _tap_count >= _target_taps:
		_win_round()


func _win_round() -> void:
	if _busy:
		return
	_busy = true
	_tap_button.disabled = true
	if _in_endless:
		flash_screen(ShittyStyle.GREEN, 0.35, 0.4)
		announce("SANS-FIN TERMINÉ !", ShittyStyle.GREEN, 38, 1.0)
		await get_tree().create_timer(0.8).timeout
		finish(true, score, 0.4)
		return

	# Fin de l'histoire : proposer le sans-fin (brique EndlessOffer).
	var keep_going: bool = await show_endless_offer(
		"VICTOIRE !",
		"Le template a survécu. La pub, elle, continue.",
		"CONTINUER EN SANS-FIN",
		"TERMINER",
		endless_auto_seconds
	)
	if keep_going:
		_in_endless = true
		_tap_count = 0
		_target_taps = 2
		_tap_button.disabled = false
		_busy = false
		announce("MODE SANS-FIN !", ShittyStyle.PINK, 40, 1.0)
		update_hud()
	else:
		finish(true, score, 0.4)


func update_hud() -> void:
	if _score_label == null:
		return
	_score_label.text = "SCORE %s" % ShittyStyle.format_score(score)
	var mode := "SANS-FIN" if _in_endless else _difficulty_name
	_info_label.text = "%s  ·  %d/%d  ·  étoiles : %d/3" % [
		mode, _tap_count, _target_taps, get_stars()
	]
