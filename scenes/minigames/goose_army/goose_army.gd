class_name GooseArmy
extends MinigameBase
## ============================================================================
##  GOOSE ARMY 3.0 — vrai tower defense parodique, ~2-3 minutes.
## ============================================================================
##  Le village est en haut. Les ennemis montent du bas. La défense : des oies
##  ARMÉES postées sur 6 perches, achetées avec de l'OR.
##
##  ÉCONOMIE :
##    - 90 or au départ + une première Oie Recrue GRATUITE (aucun blocage),
##    - +1 or toutes les 1,2 s (revenu passif garanti),
##    - or par kill (8/10/14/150), par vague (25-45) et bonus sans perte (15).
##
##  OIES (persistantes, placées sur les perches) :
##    - Recrue (30)      : fusil simple, polyvalente.
##    - Mitrailleuse (55): cadence très rapide, courte portée.
##    - Sniper (75)      : gros dégâts, portée énorme, laser de visée.
##    - Bombe (95)       : tirs de zone (splash) qui touchent plusieurs ennemis.
##  Chaque oie s'améliore (2 niveaux, coût croissant) et se revend (60 %).
##
##  DÉROULÉ :
##    - 5 vagues / 24 ennemis (4,4,5,5,6) et 3 archétypes + mini-boss
##      DIRECTEUR MARKETING (PV 25) à la fin.
##    - Entre les vagues 1-4 : une carte d'AMÉLIORATION GLOBALE (auto-choix
##      après 5,5 s) : +1 dégât, cadence, portée, cœur, +150 or, dino moins cher.
##    - Le dinosaure se paie (120 or) : il écrase les ennemis normaux à
##      l'écran et inflige 8 dégâts au boss.
##    - 0 cœur => défaite. Boss tué => victoire. finish() une seule fois.
##
##  UX tactile : perches de 88 px, cartes de 314x84, bouton dino de 64 px,
##  aperçu de portée, cercles de sélection, textes et or lisibles en 720x1280.
##  Tout est dessiné en code : aucune texture, aucun emoji.
## ============================================================================

# --- Scripts du dossier goose_army ----------------------------------------
const EnemyUnitScript := preload("res://scenes/minigames/goose_army/enemy_unit.gd")
const GooseTowerScript := preload("res://scenes/minigames/goose_army/goose_tower.gd")
const BulletLayerScript := preload("res://scenes/minigames/goose_army/bullet_layer.gd")
const BarricadeScript := preload("res://scenes/minigames/goose_army/barricade.gd")
const DinoScript := preload("res://scenes/minigames/goose_army/dino_charge.gd")
const HeartsScript := preload("res://scenes/minigames/goose_army/hearts_display.gd")
const UpgradeCardScript := preload("res://scenes/minigames/goose_army/upgrade_card.gd")
const BuildCardScript := preload("res://scenes/minigames/goose_army/build_card.gd")
const OnboardingHintScript := preload("res://scenes/minigames/goose_army/onboarding_hint.gd")
const BottomPanelScript := preload("res://scenes/minigames/goose_army/bottom_panel.gd")
const TdOverlayScript := preload("res://scenes/minigames/goose_army/td_overlay.gd")
const WavePreviewScript := preload("res://scenes/minigames/goose_army/wave_preview.gd")
const NapalmFieldScript := preload("res://scenes/minigames/goose_army/napalm_field.gd")

# --- Géométrie de référence (portrait 720 x 1280) --------------------------
const REF_WIDTH := 720.0
const REF_HEIGHT := 1280.0
const MARGIN := 40.0
## Hauteur de la ligne de défense (le haut du champ de bataille).
const BARRICADE_Y := 306.0
## Un ennemi qui descend jusqu'ici (vers le haut) atteint la palissade.
const ENEMY_STOP_Y := 332.0
## Hauteur des oies postées sur la palissade.
const PERCH_Y := BARRICADE_Y - 58.0
## Nombre de perches (emplacements d'oies).
const PERCH_COUNT := 6
## Hauteur du panneau de commandes en bas.
const BOTTOM_PANEL_H := 300.0
## Marge entre le bas du champ de bataille et le panneau de commandes.
const SPAWN_TOP_GAP := 44.0

# --- Règles ---------------------------------------------------------------
const MAX_HEARTS := 6
const START_HEARTS := 3
const MAX_TOWER_LEVEL := 3
const START_GOLD := 100
const PASSIVE_GOLD := 1
const PASSIVE_INTERVAL := 1.2
const DINO_BASE_COST := 120
const DINO_DISCOUNT_STEP := 30
const DINO_MIN_COST := 60
const DIFFICULTY_TIME := 8.0
const UPGRADE_TIME := 5.5
const UPGRADE_GAP_AFTER := 1.0
const STREAK_TIME := 2.2
## Seuils d'étoiles de référence (NORMAL). Les autres difficultés les font
## varier avec le multiplicateur de score pour rester équitables.
const BASE_STAR_THRESHOLDS := [400, 750, 950]

# --- Temporisation --------------------------------------------------------
const WAVE_INTRO_TIME := 2.3
const WAVE_GAP_TIME := 1.0
const BOSS_INTRO_TIME := 2.6
const BOSS_DRAIN_INTERVAL := 2.2
const FINISH_DELAY := 1.0
## Choix de fin de l'histoire : TERMINER (défaut) ou continuer en sans-fin.
const ENDLESS_CHOICE_TIME := 7.0
## Première vague du mode sans-fin (l'histoire occupe les vagues 1-5).
const ENDLESS_FIRST_WAVE := 6

# --- Score / or -----------------------------------------------------------
const SCORE_DINO_BONUS := 5
const SCORE_WAVE := 25
const SCORE_NO_HEART_WAVE := 50
const SCORE_STREAK := 10
const SCORE_VICTORY := 100
const GOLD_WAVE_BASE := 20
const GOLD_WAVE_STEP := 5
const GOLD_NO_HEART := 15

## Les 4 oies achetables (les clés sont les StringName de type).
const TOWER_TYPES := {
	&"recrue": {
		"name": "OIE RECRUE", "cost": 30, "damage": 1, "range": 340.0,
		"fire_rate": 0.85, "splash": 0.0, "accent": Color(1.0, 0.82, 0.40),
	},
	&"mitrailleuse": {
		"name": "OIE MITRAILLEUSE", "cost": 55, "damage": 1, "range": 300.0,
		"fire_rate": 0.20, "splash": 0.0, "accent": Color(1.0, 0.55, 0.25),
	},
	&"sniper": {
		"name": "OIE SNIPER", "cost": 75, "damage": 4, "range": 620.0,
		"fire_rate": 1.70, "splash": 0.0, "accent": Color(0.36, 0.78, 1.0),
	},
	&"bombe": {
		"name": "OIE BOMBE", "cost": 95, "damage": 2, "range": 380.0,
		"fire_rate": 1.50, "splash": 95.0, "accent": Color(1.0, 0.36, 0.56),
	},
}

## Ordre d'affichage dans la barre de construction.
const TOWER_ORDER := [&"recrue", &"mitrailleuse", &"sniper", &"bombe"]

## Stats des archétypes d'ennemis (les clés sont les StringName de kind).
const ENEMY_TYPES := {
	&"grognard": {
		"hp": 2, "speed": 60.0, "scale": 1.0, "score": 10, "gold": 8, "armor": 0,
		"tint": Color(0.89, 0.24, 0.33), "horn": Color(0.55, 0.11, 0.17),
	},
	&"coureur": {
		"hp": 1, "speed": 95.0, "scale": 0.72, "score": 10, "gold": 10, "armor": 0,
		"tint": Color(0.30, 0.72, 0.95), "horn": Color(0.12, 0.30, 0.52),
	},
	&"brute": {
		"hp": 5, "speed": 38.0, "scale": 1.45, "score": 15, "gold": 14, "armor": 0,
		"tint": Color(0.72, 0.28, 0.90), "horn": Color(0.38, 0.12, 0.52),
	},
	&"bouclier": {
		"hp": 6, "speed": 48.0, "scale": 1.30, "score": 20, "gold": 16, "armor": 2,
		"tint": Color(0.42, 0.50, 0.62), "horn": Color(0.20, 0.26, 0.34),
	},
	&"influeur": {
		"hp": 3, "speed": 55.0, "scale": 1.05, "score": 18, "gold": 14, "armor": 0,
		"tint": Color(0.95, 0.38, 0.68), "horn": Color(0.55, 0.14, 0.36),
	},
	&"boss": {
		"hp": 25, "speed": 26.0, "scale": 2.1, "score": 150, "gold": 150, "armor": 0,
		"tint": Color(0.20, 0.22, 0.30), "horn": Color(0.90, 0.20, 0.25),
	},
}

## Les 5 vagues : séquence d'archétypes + cadence d'apparition.
## Les coureurs arrivent EN PREMIER dans leur vague : les oies visent l'ennemi
## le plus proche de la palissade, donc un coureur lâché derrière un brute
## serait difficile à intercepter. Cette ordonnance garde le jeu juste.
## Les nouveaux ennemis (bouclier, influeur) débarquent aux vagues 4 et 5.
const WAVES := [
	{"interval": 3.0, "sequence": ["grognard", "grognard", "grognard", "grognard"]},
	{"interval": 3.8, "sequence": ["coureur", "grognard", "coureur", "grognard"]},
	{"interval": 4.6, "sequence": ["coureur", "coureur", "grognard", "brute", "grognard"]},
	{"interval": 5.0, "sequence": ["coureur", "bouclier", "brute", "influeur", "grognard", "bouclier"]},
	{"interval": 5.4, "sequence": ["coureur", "bouclier", "influeur", "brute", "bouclier", "grognard", "brute"]},
]

## Les 3 difficultés choisies en début de partie.
## hp_mult / speed_mult s'appliquent aux ennemis, score_mult au score final,
## les seuils d'étoiles sont eux aussi mis à l'échelle du score.
const DIFFICULTIES := [
	{
		"id": &"facile", "title": "FACILE", "accent": Color(0.29, 0.87, 0.50),
		"icon": "heart",
		"desc": "+40 or · PV ennemis -15 % · 6 cœurs · score x0.8",
		"gold": 140, "hearts": 6, "hp_mult": 0.85, "speed_mult": 0.95, "score_mult": 0.8,
	},
	{
		"id": &"normal", "title": "NORMAL", "accent": Color(1.0, 0.82, 0.40),
		"icon": "points",
		"desc": "Équilibre de référence · 3 cœurs · score x1.0",
		"gold": 100, "hearts": 3, "hp_mult": 1.0, "speed_mult": 1.0, "score_mult": 1.0,
	},
	{
		"id": &"cauchemar", "title": "CAUCHEMAR", "accent": Color(1.0, 0.30, 0.45),
		"icon": "dino",
		"desc": "-20 or · PV ennemis +20 % · +8 % vitesse · 4 cœurs · score x1.5",
		"gold": 80, "hearts": 4, "hp_mult": 1.2, "speed_mult": 1.08, "score_mult": 1.5,
	},
]

## Pool d'améliorations GLOBALES proposées entre les vagues.
const UPGRADE_POOL := [
	{
		"id": &"damage", "title": "+1 DÉGÂT", "desc": "Toutes les oies tirent plus fort.",
		"icon": "damage", "accent": Color(1.0, 0.82, 0.40),
	},
	{
		"id": &"cadence", "title": "CADENCE -10 %", "desc": "Toutes les oies tirent plus vite.",
		"icon": "cadence", "accent": Color(0.29, 0.87, 0.50),
	},
	{
		"id": &"range", "title": "PORTÉE +40 px", "desc": "Toutes les oies voient plus loin.",
		"icon": "range", "accent": Color(0.36, 0.78, 1.0),
	},
	{
		"id": &"heart", "title": "+1 CŒUR", "desc": "Le village résiste plus longtemps (max 5).",
		"icon": "heart", "accent": Color(1.0, 0.365, 0.561),
	},
	{
		"id": &"gold", "title": "+150 OR", "desc": "Un chèque de la pub mensongère.",
		"icon": "gold", "accent": Color(1.0, 0.82, 0.40),
	},
	{
		"id": &"dino", "title": "DINO -30 OR", "desc": "Le dinosaure coûte moins cher (permanent).",
		"icon": "dino", "accent": Color(0.45, 0.90, 0.45),
	},
]

enum State {
	IDLE,
	DIFFICULTY,       ## Choix FACILE / NORMAL / CAUCHEMAR (8 s max).
	WAVE_INTRO,
	SPAWNING,
	WAITING_CLEAR,
	WAVE_GAP,
	UPGRADE,
	BOSS_INTRO,
	BOSS_FIGHT,
	VICTORY_CHOICE,   ## Boss vaincu : TERMINER ou CONTINUER EN SANS-FIN.
	ENDED,
}


# ============================================================================
#  ÉTAT DE LA PARTIE
# ============================================================================
var _state: State = State.IDLE
var _state_timer: float = 0.0
var _spawn_timer: float = 0.0
var _hearts: int = START_HEARTS
var _wave_index: int = -1
var _wave_spawned: int = 0
var _resolved: int = 0
var _hearts_lost_this_wave: int = 0

# --- Difficulté -----------------------------------------------------------
var _difficulty_index: int = 1
var _difficulty: Dictionary = DIFFICULTIES[1]
var _score_multiplier: float = 1.0

# --- Guide de démarrage (onboarding) --------------------------------------
var _guide_step: int = 0
var _guide_timer: float = 0.0

# --- Économie -------------------------------------------------------------
var gold: int = START_GOLD
var _gold_timer: float = PASSIVE_INTERVAL
var _free_recrue_used: bool = false
var _gold_pulse_tween: Tween

# --- Améliorations globales ----------------------------------------------
var _damage_stacks: int = 0
var _cadence_stacks: int = 0
var _range_stacks: int = 0
var _dino_discount_stacks: int = 0

# --- Oies postées / sélection --------------------------------------------
var _tower_nodes: Array = []
var _selected_slot: int = -1
## Anti-double-événement Android : un tap tactile génère souvent un
## InputEventScreenTouch + un InputEventMouseButton émulé => deux "pressed"
## consécutifs. On ignore la répétition rapprochée sur le même emplacement.
var _last_perch_slot: int = -2
var _last_perch_msec: int = 0

# --- Dinosaure ------------------------------------------------------------
var _dino: Node2D = null
var _dust_timer: float = 0.0
var _dino_sweeping: bool = false
var _dino_pulse_tween: Tween
var _dino_can_press_cached: bool = false

# --- Combo / série --------------------------------------------------------
var _streak: int = 0
var _streak_timer: float = 0.0
var _combo_tween: Tween

# --- Boss -----------------------------------------------------------------
var _boss: Node2D = null
var _boss_drain_timer: float = 0.0
var _boss_phase2_triggered: bool = false

# --- Napalm (spécialisation Bombe niv. 3) --------------------------------
var _napalm_fields: Array = []

# --- Mode SANS-FIN --------------------------------------------------------
var _endless_mode: bool = false
var _pending_after_boss: bool = false
var _victory_choice_active: bool = false
var _victory_choice_layer: Control
var _choice_terminate_button: Button
var _choice_continue_button: Button
var _choice_timer_label: Label

# --- Catcher plein écran pour annuler la sélection ----------------------
var _outside_catcher: Control = null

## Vague courante (dictionnaire de WAVES).
var _current_wave: Dictionary = {}
## Ennemis vivants.
var _active_enemies: Array = []
## Choix d'amélioration affichés (2 ou 3).
var _upgrade_choices: Array = []

# --- Références de nodes --------------------------------------------------
var _barricade: GooseBarricade
var _td_overlay: TdOverlay
var _enemy_layer: Node2D
var _goose_layer: Node2D
var _bullet_layer: GooseBulletLayer
var _effects_layer: Node2D
var _bottom_panel: BottomPanel
var _hearts_display: HeartsDisplay
var _onboarding_hint: OnboardingGuide
var _wave_preview: WavePreview

var _score_label: Label
var _gold_label: Label
var _wave_label: Label
var _remaining_label: Label
var _combo_label: Label
var _boss_label: Label
var _boss_track: ColorRect
var _boss_fill: ColorRect
var _banner: Label
var _flash_rect: ColorRect
var _selection_hint: Label
var _tower_info: PanelContainer
var _info_title: Label
var _info_stats: Label
var _info_extra: Label
var _dino_button: Button
var _upgrade_button: Button
var _sell_button: Button
var _build_cards: Array[BuildCard] = []
var _perch_buttons: Array[Button] = []

var _difficulty_layer: Control
var _difficulty_timer_label: Label
var _difficulty_cards: Array[UpgradeCard] = []

var _upgrade_layer: Control
var _upgrade_title: Label
var _upgrade_timer_label: Label
var _upgrade_cards: Array[UpgradeCard] = []

# --- Styles et données de décor ------------------------------------------
var _bottom_panel_style: StyleBoxFlat
var _hud_style: StyleBoxFlat
var _banner_tween: Tween
var _flash_tween: Tween
var _stars_visuals: Array = []
var _grass_tufts: Array = []


# ============================================================================
#  CYCLE DE VIE — hooks de MinigameBase
# ============================================================================
func _on_ready() -> void:
	resized.connect(_on_view_resized)
	local_score_changed.connect(_on_score_changed)

	_build_layers()
	_build_styles()
	_build_background_data()
	_build_ui()
	_build_upgrade_layer()
	_build_difficulty_layer()
	_build_victory_choice_layer()

	_onboarding_hint.skipped.connect(_on_guide_skipped)

	_sync_score_label()
	_update_hud()
	_update_gold_ui()
	_on_view_resized()


func _start_game() -> void:
	_state = State.DIFFICULTY
	_state_timer = DIFFICULTY_TIME
	_spawn_timer = 0.0
	_hearts = START_HEARTS
	_wave_index = -1
	_wave_spawned = 0
	_resolved = 0
	_hearts_lost_this_wave = 0
	_current_wave = {}

	_apply_difficulty(1)
	gold = START_GOLD
	_gold_timer = PASSIVE_INTERVAL
	_free_recrue_used = false
	_damage_stacks = 0
	_cadence_stacks = 0
	_range_stacks = 0
	_dino_discount_stacks = 0

	_clear_board()
	_selected_slot = -1
	_hide_guide()

	_dino = null
	_dino_sweeping = false
	_dust_timer = 0.0
	_stop_dino_pulse()
	_dino_can_press_cached = false

	_streak = 0
	_streak_timer = 0.0
	_combo_label.visible = false

	_boss = null
	_boss_drain_timer = 0.0
	_boss_phase2_triggered = false
	_pending_after_boss = false
	_endless_mode = false
	_victory_choice_active = false
	_victory_choice_layer.visible = false
	_update_boss_bar()

	_hearts_display.hearts = START_HEARTS
	_flash_rect.modulate.a = 0.0
	_banner.visible = false
	_upgrade_layer.visible = false
	_wave_preview.hide_preview()

	_sync_score_label()
	_update_hud()
	_update_gold_ui()
	_sync_selection_ui()

	# Étape 1 : choix de la difficulté (auto-NORMAL après 8 s).
	_open_difficulty_screen()


func _open_difficulty_screen() -> void:
	_state = State.DIFFICULTY
	_state_timer = DIFFICULTY_TIME

	for i in _difficulty_cards.size():
		var card := _difficulty_cards[i]
		var data: Dictionary = DIFFICULTIES[i]
		card.option = data
		card.setup_choice({
			"title": String(data["title"]),
			"desc": String(data["desc"]),
			"icon": String(data["icon"]),
			"accent": data["accent"],
		})
		card.visible = true
		card.disabled = false
		pop(card, 0.30)

	_difficulty_timer_label.text = "Choix automatique : NORMAL dans %.1f s" % DIFFICULTY_TIME
	_layout_difficulty_cards()
	_difficulty_layer.visible = true
	_difficulty_layer.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_difficulty_layer, "modulate:a", 1.0, 0.18)
	sfx(&"spawn", 0.10)


func _tick_difficulty(delta: float) -> void:
	_state_timer -= delta
	_difficulty_timer_label.text = "Choix automatique : NORMAL dans %.1f s" % maxf(_state_timer, 0.0)
	if _state_timer <= 0.0:
		_select_difficulty(1)


func _on_difficulty_card_pressed(index: int) -> void:
	if _state != State.DIFFICULTY:
		return
	_select_difficulty(index)


## Applique les modificateurs d'une difficulté (index 0/1/2).
func _apply_difficulty(index: int) -> void:
	_difficulty_index = clampi(index, 0, DIFFICULTIES.size() - 1)
	_difficulty = DIFFICULTIES[_difficulty_index]
	_score_multiplier = float(_difficulty.get("score_mult", 1.0))
	# Seuils d'étoiles mis à l'échelle du multiplicateur de score.
	var thresholds := PackedInt32Array()
	for value in BASE_STAR_THRESHOLDS:
		thresholds.append(int(round(float(value) * _score_multiplier)))
	star_thresholds = thresholds


func _select_difficulty(index: int) -> void:
	if _state != State.DIFFICULTY:
		return

	_apply_difficulty(index)
	_difficulty_layer.visible = false
	gold = int(_difficulty.get("gold", START_GOLD))
	if assist_level >= 2:
		gold += 50
		SignalBus.toast_requested.emit("COUP DE POUCE : +50 OR", ShittyStyle.YELLOW)
	_hearts = mini(MAX_HEARTS, int(_difficulty.get("hearts", START_HEARTS)))
	_hearts_display.hearts = _hearts
	_gold_timer = PASSIVE_INTERVAL

	sfx(&"coin", 0.08)
	sfx(&"pop", 0.10)
	haptic(50)
	SignalBus.toast_requested.emit(
		"Difficulté : %s (score x%.1f)" % [String(_difficulty["title"]), _score_multiplier],
		_difficulty.get("accent", ShittyStyle.YELLOW)
	)
	_update_hud()
	_update_gold_ui()
	_sync_selection_ui()

	_state = State.IDLE
	_begin_next_wave()

	# Guide de démarrage : on sélectionne directement un emplacement libre
	# pour qu'un seul tap sur la carte "OIE RECRUE" suffise.
	_auto_select_first_free()
	_start_guide()


func _on_guide_skipped() -> void:
	_hide_guide()


func _on_tick(delta: float) -> void:
	if _state == State.ENDED:
		return

	if _state == State.DIFFICULTY:
		_tick_difficulty(delta)
		_td_overlay.advance(delta)
		return

	_update_passive_gold(delta)
	_td_overlay.advance(delta)
	_wave_preview.advance(delta)
	_update_streak(delta)
	_update_towers(delta)
	_update_enemies(delta)
	_update_support_enemies(delta)
	_update_napalm(delta)
	_bullet_layer.advance(delta)
	_update_dino(delta)
	_update_guide(delta)

	if _state == State.ENDED:
		return

	# Pression du boss garé devant la palissade.
	if _state == State.BOSS_FIGHT and is_instance_valid(_boss) \
			and bool(_boss.get("alive")) and bool(_boss.get("parked")):
		_tick_boss_drain(delta)
		if _state == State.ENDED:
			return

	match _state:
		State.WAVE_INTRO:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = State.SPAWNING
				_spawn_timer = 0.0
				_wave_preview.hide_preview()
		State.SPAWNING:
			_spawn_timer -= delta
			_tick_spawning()
		State.WAITING_CLEAR:
			pass
		State.WAVE_GAP:
			_state_timer -= delta
			if _state_timer <= 0.0:
				if _pending_after_boss:
					_pending_after_boss = false
					_open_upgrade_screen()
				else:
					_begin_next_wave()
		State.UPGRADE:
			_tick_upgrade(delta)
		State.BOSS_INTRO:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_spawn_boss()
		State.BOSS_FIGHT:
			pass
		State.VICTORY_CHOICE:
			_tick_victory_choice(delta)
		_:
			pass


func _end_game(success: bool) -> void:
	_state = State.ENDED
	# Sécurité : un hit-stop interrompu (scène déchargée pendant l'animation)
	# ne doit jamais laisser le jeu entier en slow-motion.
	Engine.time_scale = 1.0
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_stop_dino_pulse()
	_deselect()
	_upgrade_layer.visible = false
	_difficulty_layer.visible = false
	_victory_choice_layer.visible = false
	_victory_choice_active = false
	_wave_preview.hide_preview()
	_onboarding_hint.dismiss()
	_update_boss_bar()
	if _dino_button != null:
		_dino_button.disabled = true
	if success:
		pass


func _unhandled_input(event: InputEvent) -> void:
	if not is_playable():
		return

	# --- Repli tactile : sélection d'emplacement même si un autre Control
	#     a avalé le tap du Button (ou si l'émulation souris Androïd manque).
	if event is InputEventScreenTouch and event.pressed:
		if _handle_field_tap((event as InputEventScreenTouch).position):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed:
			if _handle_field_tap(mouse.position):
				get_viewport().set_input_as_handled()
		return

	if not (event is InputEventKey) or not event.pressed or event.echo:
		return

	var key := (event as InputEventKey).keycode
	if _state == State.VICTORY_CHOICE:
		match key:
			KEY_1, KEY_ENTER, KEY_KP_ENTER:
				_choose_victory(false)
			KEY_2, KEY_C:
				_choose_victory(true)
		return
	if _state == State.UPGRADE:
		match key:
			KEY_1:
				_on_upgrade_card_pressed(0)
			KEY_2:
				_on_upgrade_card_pressed(1)
			KEY_3:
				_on_upgrade_card_pressed(2)
		return

	match key:
		KEY_1:
			_on_build_card_pressed(TOWER_ORDER[0])
		KEY_2:
			_on_build_card_pressed(TOWER_ORDER[1])
		KEY_3:
			_on_build_card_pressed(TOWER_ORDER[2])
		KEY_4:
			_on_build_card_pressed(TOWER_ORDER[3])
		KEY_D:
			_on_dino_button_pressed()
		KEY_ESCAPE:
			_deselect()


## Fallback : transforme un point écran en coordonnées locales et sélectionne
## l'emplacement le plus proche. Retourne true si un emplacement a été touché.
func _handle_field_tap(viewport_position: Vector2) -> bool:
	if _state == State.DIFFICULTY or _state == State.UPGRADE or _state == State.ENDED \
			or _state == State.VICTORY_CHOICE:
		return false
	if _difficulty_layer.visible or _upgrade_layer.visible or _victory_choice_layer.visible:
		return false

	var local_position := get_global_transform_with_canvas().affine_inverse() * viewport_position
	var slot := _perch_at_local(local_position)
	if slot < 0:
		return false
	_on_perch_pressed(slot)
	return true


## Tap attrapé par le calque plein écran `OutsideTapCatcher`.
##  - sur un emplacement : le sélectionne (fallback device) ;
##  - sur la fiche d'une oie ou l'UI basse : ne fait rien ;
##  - partout ailleurs : FERME la fiche d'oie et désélectionne.
func _on_outside_tap(event: InputEvent) -> void:
	if _state == State.DIFFICULTY or _state == State.UPGRADE or _state == State.ENDED \
			or _state == State.VICTORY_CHOICE:
		return

	var local_position := Vector2.INF
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed:
			local_position = mouse.position
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			local_position = touch.position
	if local_position == Vector2.INF:
		return

	# Tap SUR la fiche d'oie : on ne ferme pas (le panel est STOP, ceinture +
	# bretelles si l'event arrive par un parent).
	if _tower_info.visible and Rect2(_tower_info.position, _tower_info.size).has_point(local_position):
		return

	# Tap sur l'UI interactive basse : laisser les boutons gérer (ils sont
	# au-dessus du catcher, mais on protège contre un event mal routé).
	if _point_in_control(_dino_button, local_position):
		return
	for card in _build_cards:
		if _point_in_control(card, local_position):
			return
	if _point_in_control(_upgrade_button, local_position):
		return
	if _point_in_control(_sell_button, local_position):
		return

	# Tap près d'un emplacement vide/occupé : sélection (fallback).
	var slot := _perch_at_local(local_position)
	if slot >= 0:
		_on_perch_pressed(slot)
		return

	# Tap ailleurs dans le champ : annulation fiable de la sélection.
	if _selected_slot >= 0:
		sfx(&"click", 0.20)
		_deselect()


## Vrai si le point local est dans le rectangle d'un Control visible.
func _point_in_control(control: Control, local_position: Vector2) -> bool:
	if control == null or not control.visible:
		return false
	return Rect2(control.position, control.size).has_point(local_position)


# ============================================================================
#  ÉCONOMIE
# ============================================================================
func _update_passive_gold(delta: float) -> void:
	_gold_timer -= delta
	if _gold_timer <= 0.0:
		_gold_timer += PASSIVE_INTERVAL
		_earn_gold(PASSIVE_GOLD)


func _earn_gold(amount: int, at_position: Vector2 = Vector2.INF) -> void:
	if amount <= 0:
		return
	gold = mini(9999, gold + amount)
	_update_gold_ui()
	if at_position != Vector2.INF:
		float_text("+%d OR" % amount, at_position, ShittyStyle.YELLOW, 20)
	_pulse_gold_label()


func _spend_gold(amount: int, with_feedback: bool = false) -> bool:
	if amount <= 0:
		return true
	if gold < amount:
		if with_feedback:
			sfx(&"error", 0.15)
			float_text("PAS ASSEZ D'OR", Vector2(_panel_width() * 0.5 - 120.0, _panel_height() - 560.0),
				ShittyStyle.RED, 24)
			_pulse_gold_label(Color(1.0, 0.35, 0.35))
		return false
	gold -= amount
	_update_gold_ui()
	return true


func _update_gold_ui() -> void:
	if _gold_label == null:
		return
	_gold_label.text = "OR %d   (+%d/s tout seul)" % [
		gold, int(round(PASSIVE_GOLD / PASSIVE_INTERVAL))
	]
	_update_build_cards()
	_update_dino_ui()
	if _selected_tower() != null:
		_update_tower_actions()


func _pulse_gold_label(color: Color = Color.WHITE) -> void:
	if _gold_label == null:
		return
	if _gold_pulse_tween != null and _gold_pulse_tween.is_valid():
		_gold_pulse_tween.kill()
	_gold_label.pivot_offset = _gold_label.size * 0.5
	_gold_label.modulate = color
	_gold_label.scale = Vector2(1.18, 1.18)
	_gold_pulse_tween = create_tween().set_parallel(true)
	_gold_pulse_tween.tween_property(_gold_label, "scale", Vector2.ONE, 0.22) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_gold_pulse_tween.tween_property(_gold_label, "modulate", Color.WHITE, 0.30)


# ============================================================================
#  OIES POSTÉES (tower defense)
# ============================================================================
func _tower_cost(tower_id: StringName) -> int:
	if tower_id == &"recrue" and not _free_recrue_used:
		return 0
	return int(TOWER_TYPES.get(tower_id, {}).get("cost", 30))


func _tower_upgrade_cost(tower) -> int:
	return 35 + 25 * int(tower.level)


func _tower_sell_value(tower) -> int:
	return int(round(float(tower.invested) * 0.6))


func _dino_cost() -> int:
	return maxi(DINO_MIN_COST, DINO_BASE_COST - DINO_DISCOUNT_STEP * _dino_discount_stacks)


## Applique les stats du type + niveau + améliorations globales à une oie.
func _apply_tower_stats(tower) -> void:
	var base: Dictionary = TOWER_TYPES.get(tower.tower_id, {})
	var level: int = int(tower.level)
	var base_damage := int(base.get("damage", 1))
	var damage := base_damage + (level - 1) * maxi(1, int(base_damage / 2)) + _damage_stacks
	var fire_rate := float(base.get("fire_rate", 1.0)) \
		* pow(0.85, float(level - 1)) \
		* pow(0.90, float(_cadence_stacks)) \
		* _tower_aura_multiplier(tower)
	var reach := float(base.get("range", 200.0)) + 30.0 * float(level - 1) \
		+ 40.0 * float(_range_stacks)
	tower.damage = damage
	tower.fire_interval = maxf(0.08, fire_rate)
	tower.range_radius = reach
	tower.splash_radius = float(base.get("splash", 0.0))
	tower.accent = base.get("accent", ShittyStyle.YELLOW)


## Spécialisation débloquée au niveau 3 (chaîne vide sinon).
func _tower_spec_name(tower) -> String:
	if int(tower.level) < MAX_TOWER_LEVEL:
		return ""
	match StringName(tower.tower_id):
		&"recrue":
			return "SERGENT"
		&"mitrailleuse":
			return "SUPPRESSION"
		&"sniper":
			return "EXÉCUTEUR"
		&"bombe":
			return "NAPALM"
	return ""


## Description courte de la spécialisation (affichée dans la fiche).
func _tower_spec_desc(tower) -> String:
	match StringName(tower.tower_id):
		&"recrue":
			return "SERGENT : +10 % de cadence aux oies proches."
		&"mitrailleuse":
			return "SUPPRESSION : les cibles sont ralenties (-15 %, 1 s)."
		&"sniper":
			return "EXÉCUTEUR : dégâts x2 contre le boss et les blindés."
		&"bombe":
			return "NAPALM : laisse une flaque en feu (~2 s)."
	return ""


## Aura du Sergent : les oies proches d'une Recrue niveau 3 tirent 10 % plus
## vite. Ne s'applique pas à la Recrue elle-même.
func _tower_aura_multiplier(tower) -> float:
	if StringName(tower.tower_id) == &"recrue" and int(tower.level) >= MAX_TOWER_LEVEL:
		return 1.0
	for other in _tower_nodes:
		if other == null or other == tower or not is_instance_valid(other):
			continue
		if StringName(other.tower_id) != &"recrue" or int(other.level) < MAX_TOWER_LEVEL:
			continue
		if other.position.distance_to(tower.position) <= 280.0:
			return 0.90
	return 1.0


func _refresh_all_tower_stats() -> void:
	for tower in _tower_nodes:
		if is_instance_valid(tower):
			_apply_tower_stats(tower)
	var selected = _selected_tower()
	if selected != null:
		_update_tower_info(selected)
		_update_td_overlay()


func _update_towers(delta: float) -> void:
	for i in PERCH_COUNT:
		var tower = _tower_nodes[i]
		if not is_instance_valid(tower):
			_tower_nodes[i] = null
			continue
		tower.advance(delta)
		var target = _find_tower_target(tower)
		tower.set_aim(target)
		if target != null and tower.can_fire():
			_fire_tower(tower, target)


## Cible d'une oie : l'ennemi vivant qui atteindra la palissade le plus vite.
## (y / vitesse = temps restant avant le village : les coureurs sont donc
## traités en priorité, ce qui évite de laisser filer les plus rapides.)
func _find_tower_target(tower):
	var best = null
	var best_danger := INF
	for enemy in _active_enemies:
		if not is_instance_valid(enemy):
			continue
		if not bool(enemy.get("alive")):
			continue
		if tower.position.distance_to(enemy.position) > tower.range_radius:
			continue
		var speed := maxf(1.0, float(enemy.get("march_speed")))
		var danger: float = float(enemy.position.y) / speed
		if danger < best_danger:
			best_danger = danger
			best = enemy
	return best


func _fire_tower(tower, target) -> void:
	tower.mark_fired(target.position)
	_bullet_layer.fire(
		tower.get_muzzle_position(),
		target,
		int(tower.damage),
		float(tower.splash_radius),
		tower.accent,
		{"type": tower.tower_id, "level": int(tower.level)}
	)
	sfx(&"pop", 0.30)


func _on_bullet_impact(
	target,
	impact_position: Vector2,
	damage: int,
	splash_radius: float,
	source: Dictionary = {}
) -> void:
	var source_type := StringName(source.get("type", &""))
	var source_level := int(source.get("level", 0))

	# Bombe : explosion de zone + flaque de napalm si spécialisée.
	if splash_radius > 0.0:
		_explode_splash(impact_position, damage, splash_radius)
		if source_type == &"bombe" and source_level >= MAX_TOWER_LEVEL:
			_spawn_napalm(impact_position)
		return

	if target != null and is_instance_valid(target) and bool(target.get("alive")):
		var was_boss := bool(target.get("is_boss"))
		var executor := source_type == &"sniper" and source_level >= MAX_TOWER_LEVEL
		var dealt := damage
		if executor and (was_boss or int(target.get("armor")) > 0):
			dealt = damage * 2
		target.take_damage(dealt, executor)
		# Suppression : ralentit la cible touchée (-15 %, 1 s).
		if source_type == &"mitrailleuse" and source_level >= MAX_TOWER_LEVEL \
				and is_instance_valid(target) and bool(target.get("alive")):
			target.apply_slow(0.85, 1.0)
		if was_boss:
			_update_boss_bar()
		_show_damage_number(impact_position, dealt)
		burst(impact_position, Color(1.0, 0.82, 0.42), 6, 130.0)
	else:
		burst(impact_position, Color(0.80, 0.80, 0.90, 0.55), 4, 80.0)


## Tir de zone de l'oie bombe.
func _explode_splash(impact_position: Vector2, damage: int, splash_radius: float) -> void:
	var touched := 0
	for enemy in _active_enemies.duplicate():
		if not is_instance_valid(enemy) or not bool(enemy.get("alive")):
			continue
		if enemy.position.distance_to(impact_position) > splash_radius:
			continue
		touched += 1
		var was_boss := bool(enemy.get("is_boss"))
		enemy.take_damage(damage)
		if was_boss:
			_update_boss_bar()
		_show_damage_number(enemy.position, damage)
	if touched > 0:
		sfx(&"boom", 0.25)
		haptic(15)
	burst(impact_position, Color(1.0, 0.55, 0.20), 22, 300.0)
	burst(impact_position, Color(1.0, 0.85, 0.35), 12, 220.0)
	float_text("BOOM", impact_position + Vector2(-30.0, -60.0), ShittyStyle.YELLOW, 24)


func _show_damage_number(at_position: Vector2, damage: int) -> void:
	if damage < 2:
		return
	float_text("-%d" % damage, at_position + Vector2(10.0, -44.0), Color(1.0, 0.95, 0.85), 20)


# ============================================================================
#  NAPALM (spécialisation de l'oie Bombe niveau 3)
# ============================================================================
func _spawn_napalm(at_position: Vector2) -> void:
	var field = NapalmFieldScript.new()
	field.position = at_position
	_effects_layer.add_child(field)
	field.setup()
	field.damage_tick.connect(_on_napalm_tick)
	_napalm_fields.append(field)
	# Maximum 3 flaques actives (lisibilité mobile).
	if _napalm_fields.size() > 3:
		var old = _napalm_fields.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	sfx(&"whoosh", 0.20)


func _update_napalm(delta: float) -> void:
	for i in range(_napalm_fields.size() - 1, -1, -1):
		var field = _napalm_fields[i]
		if not is_instance_valid(field):
			_napalm_fields.remove_at(i)
			continue
		field.advance(delta)


func _on_napalm_tick(world_position: Vector2, radius: float, damage: int) -> void:
	var touched := 0
	for enemy in _active_enemies.duplicate():
		if not is_instance_valid(enemy) or not bool(enemy.get("alive")):
			continue
		if enemy.position.distance_to(world_position) > radius:
			continue
		touched += 1
		var was_boss := bool(enemy.get("is_boss"))
		enemy.take_damage(damage)
		if was_boss:
			_update_boss_bar()
	if touched > 0 and _rng.randf() < 0.35:
		burst(world_position + Vector2(_rng.randf_range(-40.0, 40.0), _rng.randf_range(-30.0, 20.0)),
			Color(1.0, 0.55, 0.18), 5, 120.0)


# ============================================================================
#  SÉLECTION / PLACEMENT / AMÉLIORATION / VENTE
# ============================================================================
func _selected_tower():
	if _selected_slot < 0 or _selected_slot >= _tower_nodes.size():
		return null
	return _tower_nodes[_selected_slot]


func _on_perch_pressed(slot: int) -> void:
	if not is_playable() or _state == State.UPGRADE or _state == State.DIFFICULTY:
		return

	# Anti double-déclenchement (Android : touch + souris émulée).
	var now := Time.get_ticks_msec()
	if slot == _last_perch_slot and now - _last_perch_msec < 220:
		return
	_last_perch_slot = slot
	_last_perch_msec = now

	# Un deuxième tap sur le même emplacement NE désélectionne PAS :
	# il garde la sélection (ou rouvre la fiche d'amélioration si occupé).
	if slot != _selected_slot:
		_selected_slot = slot
		sfx(&"click", 0.12)
	_sync_selection_ui()

	# Le tutoriel passe à l'étape 2 dès qu'un emplacement est choisi.
	if _guide_step == 1:
		_set_guide_step(2)


## Renvoie l'indice de l'emplacement sous un point (coordonnées locales), ou -1.
func _perch_at_local(local_position: Vector2) -> int:
	var positions := _perch_positions()
	for i in positions.size():
		if positions[i].distance_to(local_position) <= 54.0:
			return i
	return -1


func _deselect() -> void:
	_selected_slot = -1
	_sync_selection_ui()


## Sélectionne automatiquement le premier emplacement libre. Utilisé au début
## de partie et dès qu'un joueur tape une carte sans avoir choisi d'emplacement,
## pour qu'un seul tap sur la carte suffise à poser une oie.
func _auto_select_first_free() -> bool:
	for slot in PERCH_COUNT:
		if slot < _tower_nodes.size() and _tower_nodes[slot] == null:
			_selected_slot = slot
			_sync_selection_ui()
			return true
	return false


func _on_build_card_pressed(tower_id: StringName) -> void:
	if is_duplicate_click(&"goose_build", 300):
		return
	if not is_playable() or _state == State.UPGRADE or _state == State.DIFFICULTY:
		return
	# Si aucun emplacement n'est sélectionné, on en choisit un automatiquement
	# (le joueur ne doit jamais être bloqué par la notion d'emplacement).
	if _selected_slot < 0 or _selected_slot >= _tower_nodes.size():
		if not _auto_select_first_free():
			_selection_feedback("TOUS LES EMPLACEMENTS SONT PRIS")
			return
	if _tower_nodes[_selected_slot] != null:
		if not _auto_select_first_free():
			_selection_feedback("TOUS LES EMPLACEMENTS SONT PRIS")
			return

	var cost := _tower_cost(tower_id)
	if cost > 0 and not _spend_gold(cost, true):
		_selection_feedback("PAS ASSEZ D'OR")
		return
	if tower_id == &"recrue" and not _free_recrue_used:
		_free_recrue_used = true

	_place_tower(_selected_slot, tower_id, cost)
	if _guide_step == 1:
		_set_guide_step(2)


func _place_tower(slot: int, tower_id: StringName, cost: int) -> void:
	var positions := _perch_positions()
	if slot < 0 or slot >= positions.size():
		return

	var tower = GooseTowerScript.new()
	tower.name = "GooseTower%d" % (slot + 1)
	tower.position = positions[slot]
	tower.setup(tower_id, 1)
	tower.invested = cost
	_goose_layer.add_child(tower)
	_tower_nodes[slot] = tower
	_apply_tower_stats(tower)
	# Recalcule les auras (Sergent) pour toutes les oies.
	_refresh_all_tower_stats()

	pop(tower, 0.25)
	burst(tower.position + Vector2(0.0, 10.0), tower.accent, 16, 240.0)
	sfx(&"coin", 0.08)
	sfx(&"pop", 0.10)
	haptic(45)
	_update_gold_ui()
	_deselect()
	# Le tutoriel se termine en expliquant le fonctionnement automatique.
	if _guide_step > 0:
		_set_guide_step(3)


func _on_upgrade_card_tower_pressed() -> void:
	if is_duplicate_click(StringName("goose_upgrade_%d" % _selected_slot), 300):
		return
	var tower = _selected_tower()
	if tower == null or not is_playable() or _state == State.UPGRADE:
		return
	if int(tower.level) >= MAX_TOWER_LEVEL:
		return
	var cost := _tower_upgrade_cost(tower)
	if not _spend_gold(cost, true):
		return

	tower.level = int(tower.level) + 1
	tower.invested = int(tower.invested) + cost
	_apply_tower_stats(tower)
	_refresh_all_tower_stats()
	sfx(&"coin", 0.06)
	sfx(&"star", 0.06)
	haptic(50)
	pop(tower, 0.20)
	float_text("NIV. %d" % int(tower.level),
		tower.position + Vector2(-24.0, -72.0), ShittyStyle.GREEN, 24)
	burst(tower.position, tower.accent, 12, 200.0)

	# Niveau 3 : spécialisation unique, annoncée en grand.
	if int(tower.level) >= MAX_TOWER_LEVEL:
		var spec := _tower_spec_name(tower)
		if not spec.is_empty():
			haptic(90)
			shake(10.0, 0.25)
			burst(tower.position, Color(1.0, 0.86, 0.42), 26, 300.0)
			sfx(&"win", 0.10)
			_show_banner("SPÉCIALISATION : " + spec, tower.accent, 30, 1.1)
			SignalBus.toast_requested.emit(
				"%s — %s" % [spec, _tower_spec_desc(tower)], tower.accent)
			float_text(spec, tower.position + Vector2(-40.0, -100.0),
				ShittyStyle.YELLOW, 26)
	_sync_selection_ui()


func _on_sell_pressed() -> void:
	if is_duplicate_click(StringName("goose_sell_%d" % _selected_slot), 300):
		return
	var tower = _selected_tower()
	if tower == null or not is_playable() or _state == State.UPGRADE:
		return

	var refund := _tower_sell_value(tower)
	var slot := _selected_slot
	_earn_gold(refund, tower.position + Vector2(0.0, -40.0))
	burst(tower.position, ShittyStyle.YELLOW, 16, 240.0)
	sfx(&"coin", 0.10)
	haptic(35)
	if is_instance_valid(tower):
		tower.queue_free()
	if slot >= 0 and slot < _tower_nodes.size():
		_tower_nodes[slot] = null
	# Recalcule les auras (le Sergent vendu ne buff plus ses voisines).
	_refresh_all_tower_stats()
	_deselect()


## Resynchronise toute l'interface de sélection (cartes, panneaux, portée).
func _sync_selection_ui() -> void:
	var tower = _selected_tower()
	var tower_mode := tower != null and is_instance_valid(tower)

	for card in _build_cards:
		card.visible = not tower_mode
	_upgrade_button.visible = tower_mode
	_sell_button.visible = tower_mode
	_tower_info.visible = tower_mode
	_selection_hint.visible = _selected_slot >= 0 and not tower_mode

	if tower_mode:
		_update_tower_info(tower)
	else:
		_tower_info.visible = false
	if _selected_slot >= 0:
		_selection_hint.text = "EMPLACEMENT N°%d SÉLECTIONNÉ — CHOISIS UNE OIE" % (_selected_slot + 1)

	_update_build_cards()
	_update_tower_actions()
	_update_td_overlay()


func _update_build_cards() -> void:
	for card in _build_cards:
		var cost := _tower_cost(card.tower_id)
		card.set_cost(cost)
		card.set_affordable(gold >= cost)


func _update_tower_actions() -> void:
	var tower = _selected_tower()
	if tower == null or not is_instance_valid(tower):
		return

	var maxed := int(tower.level) >= MAX_TOWER_LEVEL
	var cost := _tower_upgrade_cost(tower)
	_upgrade_button.disabled = maxed or gold < cost
	if maxed:
		_upgrade_button.text = "NIVEAU MAX"
	else:
		_upgrade_button.text = "AMÉLIORER  %d OR" % cost
	_sell_button.text = "VENDRE  +%d OR" % _tower_sell_value(tower)


func _update_tower_info(tower) -> void:
	var base: Dictionary = TOWER_TYPES.get(tower.tower_id, {})
	var accent: Color = tower.accent
	_tower_info.add_theme_stylebox_override("panel",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT, 20, accent, 3))

	var spec := _tower_spec_name(tower)
	if spec.is_empty():
		_info_title.text = "%s   ·   NIV. %d" % [String(base.get("name", "OIE")), int(tower.level)]
	else:
		_info_title.add_theme_font_size_override("font_size", 22)
		_info_title.text = "%s   ·   NIV. 3   ·   %s" % [
			String(base.get("name", "OIE")), spec
		]

	var dps := float(tower.damage) / maxf(0.01, float(tower.fire_interval))
	_info_stats.text = "DGT %d   ·   CADENCE %0.2f s   ·   DPS %0.1f   ·   PORTÉE %d px" % [
		int(tower.damage), float(tower.fire_interval), dps, int(tower.range_radius)
	]

	# Delta vers le niveau suivant, ou description de la spécialisation au max.
	if int(tower.level) >= MAX_TOWER_LEVEL:
		_info_extra.text = "%s   ·   vente %d OR" % [_tower_spec_desc(tower), _tower_sell_value(tower)]
	else:
		var next_stats := _tower_next_stats(tower)
		_info_extra.text = "NIV. %d  →  +%d DGT · %.2f s · +%d px  (%d OR)" % [
			int(tower.level) + 1,
			int(next_stats["damage"]) - int(tower.damage),
			float(next_stats["fire_interval"]),
			int(next_stats["range"]) - int(tower.range_radius),
			_tower_upgrade_cost(tower)
		]


## Stats simulées du niveau suivant (pour afficher le delta dans la fiche).
func _tower_next_stats(tower) -> Dictionary:
	var base: Dictionary = TOWER_TYPES.get(tower.tower_id, {})
	var next_level := int(tower.level) + 1
	var base_damage := int(base.get("damage", 1))
	return {
		"damage": base_damage + (next_level - 1) * maxi(1, int(base_damage / 2)) + _damage_stacks,
		"fire_interval": maxf(0.08, float(base.get("fire_rate", 1.0)) \
			* pow(0.85, float(next_level - 1)) * pow(0.90, float(_cadence_stacks))),
		"range": float(base.get("range", 200.0)) + 30.0 * float(next_level - 1) \
			+ 40.0 * float(_range_stacks),
	}


func _selection_feedback(text: String) -> void:
	sfx(&"error", 0.15)
	float_text(text, Vector2(_panel_width() * 0.5 - 150.0, _panel_height() - 360.0),
		ShittyStyle.RED, 22)


## Positions des perches (centres, en coordonnées locales du mini-jeu).
func _perch_positions() -> Array[Vector2]:
	var width := _panel_width()
	var left := MARGIN + 40.0
	var right := width - MARGIN - 40.0
	var result: Array[Vector2] = []
	for i in PERCH_COUNT:
		var t := 0.0 if PERCH_COUNT <= 1 else float(i) / float(PERCH_COUNT - 1)
		result.append(Vector2(lerpf(left, right, t), PERCH_Y))
	return result


func _update_td_overlay() -> void:
	if _td_overlay == null:
		return
	var positions := _perch_positions()
	var occupied: Array[bool] = []
	for i in PERCH_COUNT:
		occupied.append(is_instance_valid(_tower_nodes[i]) if i < _tower_nodes.size() else false)
	_td_overlay.set_layout(positions, occupied)
	var tower = _selected_tower()
	_td_overlay.set_selected(_selected_slot, tower != null)
	if tower != null and is_instance_valid(tower):
		_td_overlay.set_range(tower.position, float(tower.range_radius), tower.accent)
	else:
		_td_overlay.clear_range()


func _layout_perches() -> void:
	var positions := _perch_positions()
	for i in _perch_buttons.size():
		var button := _perch_buttons[i]
		button.position = positions[i] - Vector2(44.0, 44.0)
		button.size = Vector2(88.0, 88.0)
	for i in PERCH_COUNT:
		var tower = _tower_nodes[i]
		if is_instance_valid(tower):
			tower.position = positions[i]
	_update_td_overlay()


# ============================================================================
#  DINOSAURE (payé en or)
# ============================================================================
func _on_dino_button_pressed() -> void:
	if is_duplicate_click(&"goose_dino", 300):
		return
	if not is_playable() or _state == State.UPGRADE or _state == State.BOSS_INTRO:
		return
	# Un seul dinosaure à la fois (anti double-tap Android = double dépense).
	if is_instance_valid(_dino):
		return
	if _active_enemies.is_empty():
		sfx(&"error", 0.15)
		_selection_feedback("AUCUNE CIBLE")
		return
	var cost := _dino_cost()
	if not _spend_gold(cost, true):
		_selection_feedback("PAS ASSEZ D'OR")
		return

	haptic(80)
	SignalBus.toast_requested.emit(
		"La pub ne mentionnait pas le dinosaure.",
		ShittyStyle.PINK
	)
	sfx(&"dino", 0.05)
	shake(22.0, 0.60)
	_flash(Color(0.55, 1.0, 0.55), 0.22, 0.35)
	float_text(
		"MÉGA BORDEL",
		Vector2(_panel_width() * 0.5 - 150.0, _panel_height() * 0.34),
		ShittyStyle.PINK,
		44
	)

	var boom_tween := create_tween()
	boom_tween.tween_interval(0.24)
	boom_tween.tween_callback(_play_dino_boom)

	var field := _panel_width()
	var dino_y := _panel_height() * 0.54
	_dino = DinoScript.new()
	_effects_layer.add_child(_dino)
	_dino.crossed.connect(_on_dino_crossed)
	_dino.charge(Vector2(-260.0, dino_y), Vector2(field + 300.0, dino_y), 1.05)

	_sweep_with_dino()


func _play_dino_boom() -> void:
	if not is_inside_tree():
		return
	sfx(&"boom", 0.10)
	shake(14.0, 0.35)


## Écrase les ennemis normaux, inflige 8 dégâts au boss.
func _sweep_with_dino() -> void:
	_dino_sweeping = true
	for enemy in _active_enemies.duplicate():
		if not is_instance_valid(enemy) or not bool(enemy.get("alive")):
			continue
		if bool(enemy.get("is_boss")):
			enemy.take_damage(8)
			if is_instance_valid(_boss):
				_update_boss_bar()
		else:
			enemy.take_damage(9999)
	_dino_sweeping = false
	_update_hud()
	_check_wave_cleared()


func _update_dino(delta: float) -> void:
	if not is_instance_valid(_dino):
		_dino = null
		return

	_dino.advance(delta)

	_dust_timer -= delta
	if _dust_timer <= 0.0:
		_dust_timer = 0.055
		var dust_position := _dino.position + Vector2(
			_rng.randf_range(-130.0, 70.0),
			_rng.randf_range(58.0, 132.0)
		)
		burst(dust_position, Color(0.74, 0.68, 0.55, 0.80), 3, 90.0)


func _on_dino_crossed() -> void:
	if is_instance_valid(_dino):
		_dino.queue_free()
	_dino = null


func _update_dino_ui() -> void:
	if _dino_button == null or not is_playable():
		if _dino_button != null:
			_dino_button.disabled = true
		_stop_dino_pulse()
		_dino_can_press_cached = false
		return

	var cost := _dino_cost()
	var blocked := _state == State.IDLE or _state == State.UPGRADE \
		or _state == State.BOSS_INTRO or _state == State.VICTORY_CHOICE \
		or _state == State.ENDED
	var can_press := not blocked and gold >= cost

	_dino_button.text = "DINO  %d OR" % cost
	_dino_button.disabled = not can_press

	if can_press and not _dino_can_press_cached:
		_start_dino_pulse()
	elif not can_press:
		_stop_dino_pulse()
	_dino_can_press_cached = can_press


func _start_dino_pulse() -> void:
	if _dino_pulse_tween != null and _dino_pulse_tween.is_valid():
		return
	_dino_button.pivot_offset = _dino_button.size * 0.5
	_dino_pulse_tween = create_tween().set_loops()
	_dino_pulse_tween.tween_property(_dino_button, "scale", Vector2(1.04, 1.04), 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_dino_pulse_tween.tween_property(_dino_button, "scale", Vector2.ONE, 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _stop_dino_pulse() -> void:
	if _dino_pulse_tween != null and _dino_pulse_tween.is_valid():
		_dino_pulse_tween.kill()
	_dino_pulse_tween = null
	if _dino_button != null:
		_dino_button.scale = Vector2.ONE


# ============================================================================
#  VAGUES
# ============================================================================
func _begin_next_wave() -> void:
	_wave_index += 1
	if _wave_index < WAVES.size():
		_current_wave = WAVES[_wave_index]
	elif _endless_mode:
		_current_wave = _build_endless_wave(_wave_index + 1)
	else:
		_trigger_victory()
		return

	_wave_spawned = 0
	_hearts_lost_this_wave = 0
	_state = State.WAVE_INTRO
	_state_timer = WAVE_INTRO_TIME
	_update_hud()
	if _endless_mode:
		_show_banner("SANS-FIN · VAGUE %d" % _current_wave_number(),
			ShittyStyle.PINK, 40, 0.8)
	else:
		_show_banner("VAGUE %d / %d" % [_wave_index + 1, WAVES.size()],
			ShittyStyle.YELLOW, 46, 0.8)
	_show_wave_preview(_current_wave.get("sequence", []))
	sfx(&"spawn", 0.10)
	_update_dino_ui()


# ============================================================================
#  MODE SANS-FIN — génération de vagues
# ============================================================================
## Numéro de vague courant (1-based), y compris en sans-fin.
func _current_wave_number() -> int:
	return _wave_index + 1


## Avancement dans le sans-fin (0 à la vague 6, +1 par vague).
func _endless_stage() -> int:
	return maxi(0, _current_wave_number() - ENDLESS_FIRST_WAVE)


## Multiplicateur de score du sans-fin, appliqué au score final.
func _endless_multiplier() -> float:
	if not _endless_mode:
		return 1.0
	return minf(4.0, 1.0 + 0.07 * float(_endless_stage()))


## Les récompenses en or augmentent avec la profondeur du sans-fin.
func _endless_gold_multiplier() -> float:
	if not _endless_mode:
		return 1.0
	return minf(3.0, 1.0 + 0.08 * float(_endless_stage()))


func _is_endless_boss_wave() -> bool:
	return _endless_mode and _current_wave_number() % 5 == 0


## Construit une vague procédurale du sans-fin (compte/PV/vitesse croissants,
## élites de plus en plus fréquentes).
func _build_endless_wave(wave_number: int) -> Dictionary:
	var stage := maxi(0, wave_number - ENDLESS_FIRST_WAVE)
	var count := mini(15, 6 + int(round(float(stage) * 0.9)))
	var hp_mult := 1.0 + 0.12 * float(stage)
	var speed_mult := minf(1.35, 1.0 + 0.02 * float(stage))
	var interval := maxf(1.6, 4.8 - 0.25 * float(stage))

	var weights := {
		&"grognard": maxi(1, 5 - int(stage / 2)),
		&"coureur": 3,
		&"brute": 1 + int(stage / 2),
		&"bouclier": 1 + int(stage / 2),
		&"influeur": int(stage / 2),
	}
	var pool: Array = []
	for kind in weights.keys():
		for _i in int(weights[kind]):
			pool.append(kind)

	var sequence: Array = []
	for i in count:
		var kind: StringName = pool[_rng.randi_range(0, pool.size() - 1)]
		# Élites : à partir de la 2e vague sans-fin, 1 ennemi sur 4 max.
		var elite := stage >= 1 and i % 4 == 3 and _rng.randf() < 0.55
		sequence.append({"kind": kind, "elite": elite})
	return {
		"interval": interval,
		"sequence": sequence,
		"hp_mult": hp_mult,
		"speed_mult": speed_mult,
	}


## Type d'un élément de séquence (StringName simple ou dictionnaire).
func _entry_kind(entry) -> StringName:
	if entry is Dictionary:
		return StringName(entry.get("kind", &"grognard"))
	return StringName(entry)


## Vrai si l'élément de séquence est une élite du sans-fin.
func _entry_elite(entry) -> bool:
	if entry is Dictionary:
		return bool(entry.get("elite", false))
	return false


## Affiche l'aperçu des ennemis de la vague (icônes + nombres) pendant ~2 s.
func _show_wave_preview(sequence: Array) -> void:
	var order: Array = []
	var counts: Dictionary = {}
	for entry in sequence:
		var kind := _entry_kind(entry)
		var elite := _entry_elite(entry)
		var key := "%s:%s" % [kind, elite]
		if not counts.has(key):
			order.append([kind, elite])
			counts[key] = 0
		counts[key] = int(counts[key]) + 1

	var entries: Array = []
	for pair in order:
		var kind: StringName = pair[0]
		var elite: bool = pair[1]
		var stats: Dictionary = ENEMY_TYPES.get(kind, {})
		entries.append({
			"kind": kind,
			"count": int(counts["%s:%s" % [kind, elite]]),
			"elite": elite,
			"color": stats.get("tint", Color(0.89, 0.24, 0.33)),
			"horn": stats.get("horn", Color(0.55, 0.11, 0.17)),
		})
	if _is_endless_boss_wave():
		var boss_stats: Dictionary = ENEMY_TYPES[&"boss"]
		entries.append({
			"kind": &"boss", "count": 1, "elite": false,
			"color": boss_stats.get("tint", Color(0.20, 0.22, 0.30)),
			"horn": boss_stats.get("horn", Color(0.90, 0.20, 0.25)),
		})
	_wave_preview.show_wave(entries)


func _tick_spawning() -> void:
	var sequence: Array = _current_wave.get("sequence", [])
	var wave_count := sequence.size()

	if _wave_spawned < wave_count and _spawn_timer <= 0.0:
		var entry = sequence[_wave_spawned]
		_spawn_enemy(_entry_kind(entry), _entry_elite(entry))
		_wave_spawned += 1
		_spawn_timer = float(_current_wave.get("interval", 3.0))

	if _wave_spawned >= wave_count:
		_state = State.WAITING_CLEAR
		_check_wave_cleared()


func _check_wave_cleared() -> void:
	if _state != State.WAITING_CLEAR:
		return
	if not _active_enemies.is_empty():
		return
	var sequence: Array = _current_wave.get("sequence", [])
	if _wave_spawned < sequence.size():
		return

	# Bonus de vague : score + or + bonus sans perte de cœur.
	var score_bonus := SCORE_WAVE
	var gold_bonus := GOLD_WAVE_BASE + GOLD_WAVE_STEP * (_wave_index + 1)
	if _hearts_lost_this_wave == 0:
		score_bonus += SCORE_NO_HEART_WAVE
		gold_bonus += GOLD_NO_HEART
	if _endless_mode:
		gold_bonus = int(round(float(gold_bonus) * _endless_gold_multiplier()))

	add_score(score_bonus)
	_earn_gold(gold_bonus, Vector2(_panel_width() * 0.5 - 100.0, 545.0))
	sfx(&"coin", 0.05)
	var label := "VAGUE +%d OR" % gold_bonus
	float_text(label, Vector2(_panel_width() * 0.5 - 150.0, 470.0), ShittyStyle.YELLOW, 28)

	_deselect()

	var boss_next := _is_endless_boss_wave() if _endless_mode \
		else (_wave_index >= WAVES.size() - 1)
	if boss_next:
		_start_boss_intro()
	else:
		_open_upgrade_screen()


# ============================================================================
#  ENNEMIS
# ============================================================================
## PV et vitesse des ennemis, ajustés par la difficulté choisie.
func _scaled_enemy_hp(base_hp: int) -> int:
	return maxi(1, int(round(float(base_hp) * float(_difficulty.get("hp_mult", 1.0)))))


func _scaled_enemy_speed(base_speed: float) -> float:
	return base_speed * float(_difficulty.get("speed_mult", 1.0))


func _spawn_enemy(kind_id: StringName, elite: bool = false) -> void:
	if _state == State.ENDED:
		return

	var stats: Dictionary = ENEMY_TYPES.get(kind_id, ENEMY_TYPES[&"grognard"])
	var wave_hp := float(_current_wave.get("hp_mult", 1.0))
	var wave_speed := float(_current_wave.get("speed_mult", 1.0))
	var elite_hp := 2.0 if elite else 1.0
	var hp := maxi(1, int(round(float(_scaled_enemy_hp(int(stats["hp"]))) * wave_hp * elite_hp)))
	var speed := _scaled_enemy_speed(float(stats["speed"])) * wave_speed \
		* (1.05 if elite else 1.0)
	var body_scale := float(stats["scale"]) * (1.18 if elite else 1.0)

	var enemy = EnemyUnitScript.new()
	enemy.setup(
		kind_id,
		hp,
		speed,
		body_scale,
		stats["tint"],
		stats["horn"],
		int(stats["score"]) * (2 if elite else 1)
	)
	enemy.armor = int(stats.get("armor", 0)) + (1 if elite else 0)
	enemy.elite = elite
	enemy.position = Vector2(
		_rng.randf_range(MARGIN + 46.0, _panel_width() - MARGIN - 46.0),
		_spawn_y()
	)
	enemy.died.connect(_on_enemy_died)
	_enemy_layer.add_child(enemy)
	_active_enemies.append(enemy)

	sfx(&"pop", 0.24)
	_update_hud()


## Les influeurs soignent régulièrement les ennemis proches (hors boss).
func _update_support_enemies(delta: float) -> void:
	for healer in _active_enemies:
		if not is_instance_valid(healer):
			continue
		if not bool(healer.get("alive")):
			continue
		if StringName(healer.get("kind")) != &"influeur":
			continue

		healer.support_timer = float(healer.get("support_timer")) - delta
		if float(healer.get("support_timer")) > 0.0:
			continue
		healer.support_timer = 2.8

		var healed_any := false
		for target in _active_enemies:
			if target == healer or not is_instance_valid(target):
				continue
			if not bool(target.get("alive")) or bool(target.get("is_boss")):
				continue
			if healer.position.distance_to(target.position) > 250.0:
				continue
			var healed: int = target.heal(1)
			if healed > 0:
				healed_any = true
				float_text("+%d" % healed, target.position + Vector2(-14.0, -56.0),
					ShittyStyle.GREEN, 20)
				burst(target.position, Color(0.55, 1.0, 0.65), 5, 90.0)
		if healed_any:
			sfx(&"star", 0.15)
			burst(healer.position + Vector2(0.0, -20.0), Color(1.0, 0.55, 0.80), 8, 120.0)


func _update_enemies(delta: float) -> void:
	for i in range(_active_enemies.size() - 1, -1, -1):
		var enemy = _active_enemies[i]
		if not is_instance_valid(enemy):
			_active_enemies.remove_at(i)
			continue
		if not bool(enemy.get("alive")):
			continue
		if bool(enemy.get("parked")):
			enemy.advance(delta)
			continue
		enemy.advance(delta)
		if enemy.position.y <= ENEMY_STOP_Y:
			if bool(enemy.get("is_boss")):
				_on_boss_reached_barricade(enemy)
			else:
				_on_enemy_leaked(enemy)


func _enemy_gold(enemy) -> int:
	var stats: Dictionary = ENEMY_TYPES.get(StringName(enemy.get("kind")), {})
	var value := int(stats.get("gold", 5))
	if bool(enemy.get("elite")):
		value *= 2
	if _endless_mode:
		value = int(round(float(value) * _endless_gold_multiplier()))
	return value


func _on_enemy_died(enemy) -> void:
	if _state == State.ENDED:
		return
	if not _active_enemies.has(enemy):
		return
	_active_enemies.erase(enemy)

	var killed_by_dino := _dino_sweeping
	var position: Vector2 = enemy.position
	var score_value := int(enemy.get("score_value"))
	var gold_value := _enemy_gold(enemy)

	# --- Le boss ----------------------------------------------------------
	if bool(enemy.get("is_boss")):
		_boss = null
		# Phase 2 : on nettoie les 2 boucliers invoqués (et tout autre sbire).
		for other in _active_enemies.duplicate():
			if other == enemy or not is_instance_valid(other):
				continue
			if bool(other.get("alive")) and not bool(other.get("is_boss")):
				other.take_damage(9999)
		_update_boss_bar()
		add_score(score_value, position + Vector2(-40.0, -90.0))
		_earn_gold(gold_value, position + Vector2(40.0, -60.0))
		burst(position, ShittyStyle.YELLOW, 40, 460.0)
		burst(position, ShittyStyle.PINK, 24, 380.0)
		burst(position, ShittyStyle.GREEN, 20, 320.0)
		sfx(&"boom", 0.05)
		sfx(&"win", 0.05)
		haptic(180)
		shake(26.0, 0.60)
		_flash(Color(1.0, 0.95, 0.72), 0.45, 0.55)
		hit_stop(0.09)
		_show_banner("BUDGET COUPÉ !", ShittyStyle.YELLOW, 44, 1.4)
		float_text("DIRECTEUR K.O.  +%d" % score_value,
			position + Vector2(-120.0, -150.0), ShittyStyle.YELLOW, 34)
		_sync_score_label()
		if _endless_mode:
			# Boss de vague sans-fin : on continue automatiquement.
			_pending_after_boss = true
			_state = State.WAVE_GAP
			_state_timer = 1.4
			_show_banner("SANS-FIN · BOSS VAINCU", ShittyStyle.PINK, 34, 1.0)
			_update_hud()
			_update_dino_ui()
			return
		# Boss final de l'histoire : laisser le joueur choisir.
		_state = State.VICTORY_CHOICE
		_state_timer = ENDLESS_CHOICE_TIME
		_open_victory_choice()
		return

	# --- Ennemi normal ----------------------------------------------------
	if killed_by_dino:
		add_score(score_value + SCORE_DINO_BONUS, position + Vector2(-22.0, -26.0))
		burst(position, Color(0.55, 1.0, 0.55), 14, 240.0)
		sfx(&"hit", 0.35)
	else:
		add_score(score_value, position + Vector2(-22.0, -26.0))
		burst(position, Color(0.96, 0.32, 0.38), 18, 280.0)
		burst(position, ShittyStyle.YELLOW, 8, 190.0)
		sfx(&"hit", 0.16)
		haptic(18)
		_bump_streak(position)

	_earn_gold(gold_value, position + Vector2(24.0, -44.0))
	_resolved += 1
	_update_hud()
	_check_wave_cleared()


func _on_enemy_leaked(enemy) -> void:
	if _state == State.ENDED:
		return
	if not _active_enemies.has(enemy):
		return
	_active_enemies.erase(enemy)
	_resolved += 1

	var leak_position: Vector2 = enemy.position
	if is_instance_valid(enemy) and bool(enemy.get("alive")):
		enemy.play_leak()
		burst(leak_position + Vector2(0.0, -18.0), ShittyStyle.RED, 20, 280.0)

	_update_hud()
	if _take_heart_damage(leak_position):
		return
	_check_wave_cleared()


func _on_boss_reached_barricade(enemy) -> void:
	if _state == State.ENDED:
		return
	if not _active_enemies.has(enemy):
		return
	enemy.park(ENEMY_STOP_Y + 14.0)
	_boss_drain_timer = BOSS_DRAIN_INTERVAL

	_barricade.punch()
	shake(22.0, 0.5)
	haptic(140)
	sfx(&"boom", 0.10)
	sfx(&"error", 0.10)
	_flash(ShittyStyle.RED, 0.42, 0.5)
	_show_banner("IL POMPE TES CŒURS", ShittyStyle.RED, 34, 1.0)
	_update_boss_bar()

	if _take_heart_damage(enemy.position):
		return


func _tick_boss_drain(delta: float) -> void:
	_boss_drain_timer -= delta
	if _boss_drain_timer > 0.0:
		return
	_boss_drain_timer = BOSS_DRAIN_INTERVAL
	sfx(&"hit", 0.10)
	_barricade.punch()
	var at := _boss.position if is_instance_valid(_boss) else Vector2(_panel_width() * 0.5, ENEMY_STOP_Y)
	float_text("-1 COEUR", at + Vector2(-70.0, -110.0), ShittyStyle.RED, 30)
	_take_heart_damage(at)


func _take_heart_damage(at_position: Vector2) -> bool:
	_hearts = maxi(0, _hearts - 1)
	_hearts_lost_this_wave += 1
	_hearts_display.hearts = _hearts
	_barricade.punch()
	shake(16.0, 0.32)
	haptic(90)
	sfx(&"hit", 0.05)
	sfx(&"error", 0.10)
	_flash(ShittyStyle.RED, 0.32, 0.42)
	float_text("-1 COEUR", at_position + Vector2(-70.0, -74.0), ShittyStyle.RED, 32)
	_update_hud()

	if _hearts <= 0:
		_trigger_defeat()
		return true
	return false


# ============================================================================
#  AMÉLIORATIONS GLOBALES ENTRE LES VAGUES
# ============================================================================
func _open_upgrade_screen() -> void:
	_state = State.UPGRADE
	_state_timer = UPGRADE_TIME
	_deselect()
	_update_dino_ui()

	_upgrade_choices = _pick_upgrade_choices()
	_layout_upgrade_cards(_upgrade_choices.size())

	for i in _upgrade_cards.size():
		var card := _upgrade_cards[i]
		if i < _upgrade_choices.size():
			card.option = _upgrade_choices[i]
			card.setup_choice(_upgrade_choices[i])
			card.visible = true
			card.disabled = false
			pop(card, 0.30)
		else:
			card.visible = false

	_upgrade_timer_label.text = "Sélection automatique dans %.1f s" % UPGRADE_TIME
	_upgrade_layer.visible = true
	_upgrade_layer.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_upgrade_layer, "modulate:a", 1.0, 0.18)
	sfx(&"spawn", 0.10)
	haptic(30)


func _tick_upgrade(delta: float) -> void:
	_state_timer -= delta
	_upgrade_timer_label.text = "Sélection automatique dans %.1f s" % maxf(_state_timer, 0.0)
	if _state_timer <= 0.0:
		_auto_pick_upgrade()


func _pick_upgrade_choices() -> Array:
	var available: Array = []
	for option in UPGRADE_POOL:
		if _is_upgrade_available(option):
			available.append(option)
	available.shuffle()

	var picks: Array = []
	var wanted := mini(3, available.size())
	for i in wanted:
		picks.append(available[i])

	if picks.size() < 2:
		for option in UPGRADE_POOL:
			if option.get("id", &"") == &"gold" and not picks.has(option):
				picks.append(option)
			if picks.size() >= 2:
				break
	if picks.is_empty():
		picks.append(UPGRADE_POOL[UPGRADE_POOL.size() - 1])
	return picks


func _is_upgrade_available(option: Dictionary) -> bool:
	match StringName(option.get("id", &"")):
		&"damage":
			return _damage_stacks < 3
		&"cadence":
			return _cadence_stacks < 3
		&"range":
			return _range_stacks < 2
		&"heart":
			return _hearts < MAX_HEARTS
		&"dino":
			return _dino_discount_stacks < 2
		_:
			return true


func _layout_upgrade_cards(count: int) -> void:
	var width := _panel_width() - MARGIN * 2.0
	var card_height := UpgradeCard.CARD_HEIGHT
	var gap := 20.0
	var total := float(count) * card_height + float(maxi(0, count - 1)) * gap
	var start_y := _panel_height() * 0.5 - total * 0.5 + 30.0
	for i in _upgrade_cards.size():
		var card := _upgrade_cards[i]
		card.position = Vector2(MARGIN, start_y + float(i) * (card_height + gap))
		card.size = Vector2(width, card_height)
		card.custom_minimum_size = Vector2(width, card_height)


func _on_upgrade_card_pressed(index: int) -> void:
	if is_duplicate_click(&"goose_wave_upgrade", 300):
		return
	if _state != State.UPGRADE:
		return
	if index < 0 or index >= _upgrade_choices.size():
		return
	_apply_upgrade(_upgrade_choices[index], index)


func _auto_pick_upgrade() -> void:
	if _state != State.UPGRADE:
		return
	if _upgrade_choices.is_empty():
		_close_upgrade_screen()
		return
	var index := _rng.randi_range(0, _upgrade_choices.size() - 1)
	_apply_upgrade(_upgrade_choices[index], index)


func _apply_upgrade(option: Dictionary, card_index: int) -> void:
	var id := StringName(option.get("id", &"gold"))
	match id:
		&"damage":
			_damage_stacks += 1
			_refresh_all_tower_stats()
		&"cadence":
			_cadence_stacks += 1
			_refresh_all_tower_stats()
		&"range":
			_range_stacks += 1
			_refresh_all_tower_stats()
		&"heart":
			_hearts = mini(MAX_HEARTS, _hearts + 1)
			_hearts_display.hearts = _hearts
		&"dino":
			_dino_discount_stacks += 1
		_:
			_earn_gold(150, Vector2(_panel_width() * 0.5 - 60.0, 600.0))

	_update_gold_ui()
	_update_hud()
	sfx(&"coin", 0.08)
	sfx(&"pop", 0.10)
	haptic(40)
	SignalBus.toast_requested.emit(
		String(option.get("title", "AMÉLIORATION")),
		option.get("accent", ShittyStyle.YELLOW)
	)

	if card_index >= 0 and card_index < _upgrade_cards.size():
		pop(_upgrade_cards[card_index], 0.18)

	_close_upgrade_screen()


func _close_upgrade_screen() -> void:
	_upgrade_layer.visible = false
	_state = State.WAVE_GAP
	_state_timer = UPGRADE_GAP_AFTER
	_update_dino_ui()


# ============================================================================
#  BOSS
# ============================================================================
func _start_boss_intro() -> void:
	_state = State.BOSS_INTRO
	_state_timer = BOSS_INTRO_TIME
	_update_dino_ui()
	_show_banner("DIRECTEUR MARKETING", ShittyStyle.PINK, 38, 1.5)
	SignalBus.toast_requested.emit(
		"Le boss veut ton budget pub. Et tes données.",
		ShittyStyle.PINK
	)
	sfx(&"dino", 0.10)
	shake(14.0, 0.40)
	_flash(ShittyStyle.PINK, 0.28, 0.40)


func _spawn_boss() -> void:
	if _state == State.ENDED:
		return

	var stats: Dictionary = ENEMY_TYPES[&"boss"]
	var wave_hp := float(_current_wave.get("hp_mult", 1.0))
	var wave_speed := float(_current_wave.get("speed_mult", 1.0))
	var boss_hp := maxi(1, int(round(float(_scaled_enemy_hp(int(stats["hp"]))) * wave_hp)))
	var boss_speed := _scaled_enemy_speed(float(stats["speed"])) * wave_speed
	# Score du boss sans-fin en hausse à chaque palier (tous les 5 vagues).
	var boss_score := int(stats["score"])
	if _endless_mode:
		var tier := int(_current_wave_number() / 5)
		boss_score = int(round(float(boss_score) * (1.0 + 0.4 * float(maxi(0, tier - 2)))))

	var boss = EnemyUnitScript.new()
	boss.setup(
		&"boss",
		boss_hp,
		boss_speed,
		float(stats["scale"]),
		stats["tint"],
		stats["horn"],
		boss_score
	)
	boss.position = Vector2(_panel_width() * 0.5, _spawn_y())
	boss.died.connect(_on_enemy_died)
	boss.phase_shift.connect(_on_boss_phase_shift)
	boss.can_phase_shift = true
	_enemy_layer.add_child(boss)
	_active_enemies.append(boss)
	_boss = boss
	_boss_phase2_triggered = false
	_boss_drain_timer = BOSS_DRAIN_INTERVAL

	_state = State.BOSS_FIGHT
	_update_dino_ui()
	_update_boss_bar()
	sfx(&"boom", 0.10)
	shake(18.0, 0.45)
	float_text(
		"DIRECTEUR MARKETING",
		Vector2(_panel_width() * 0.5 - 180.0, _panel_height() * 0.44),
		ShittyStyle.RED,
		34
	)


## Boss PHASE 2 : à 0 PV il « relance la campagne » au lieu de mourir
## (revient à 50 % de PV, devient plus rapide, invoque 2 boucliers).
func _on_boss_phase_shift(boss) -> void:
	if _boss_phase2_triggered:
		return
	_boss_phase2_triggered = true
	_boss = boss
	boss.phase2 = true
	boss.march_speed = float(boss.march_speed) * 1.25
	_boss_drain_timer = BOSS_DRAIN_INTERVAL

	haptic(200)
	shake(26.0, 0.70)
	_flash(Color(1.0, 0.25, 0.60), 0.45, 0.55)
	sfx(&"dino", 0.05)
	sfx(&"boom", 0.10)
	hit_stop(0.07)
	_show_banner("IL RELANCE LA CAMPAGNE", ShittyStyle.PINK, 38, 1.5)
	SignalBus.toast_requested.emit(
		"PHASE 2 : le directeur relance la campagne (et 2 boucliers).",
		ShittyStyle.PINK
	)
	_update_boss_bar()

	# 2 sbires boucliers près de lui (ils comptent comme ennemis normaux).
	var base_pos: Vector2 = boss.position
	for i in 2:
		_spawn_enemy(&"bouclier")
		if _active_enemies.is_empty():
			continue
		var add = _active_enemies[_active_enemies.size() - 1]
		add.position = base_pos + Vector2(-130.0 + float(i) * 260.0, 120.0)
		burst(add.position, Color(1.0, 0.45, 0.75), 14, 220.0)
	float_text("PHASE 2 !", base_pos + Vector2(-70.0, -110.0), ShittyStyle.PINK, 34)


func _update_boss_bar() -> void:
	if _boss_label == null or _boss_track == null or _boss_fill == null:
		return
	var boss_alive := is_instance_valid(_boss) and bool(_boss.get("alive"))
	_boss_label.visible = boss_alive
	_boss_track.visible = boss_alive
	_boss_fill.visible = boss_alive
	if not boss_alive:
		return

	var ratio := clampf(float(_boss.get("hp")) / float(_boss.get("max_hp")), 0.0, 1.0)
	_boss_fill.size = Vector2(
		maxf(2.0, (_boss_track.size.x - 4.0) * ratio),
		maxf(4.0, _boss_track.size.y - 4.0)
	)
	var phase_tag := "  ·  PHASE 2" if bool(_boss.get("phase2")) else ""
	if bool(_boss.get("parked")):
		_boss_label.text = "IL POMPE TES CŒURS !%s  %d/%d" % [
			phase_tag, int(_boss.get("hp")), int(_boss.get("max_hp"))
		]
	else:
		_boss_label.text = "DIRECTEUR MARKETING%s  %d/%d" % [
			phase_tag, int(_boss.get("hp")), int(_boss.get("max_hp"))
		]


# ============================================================================
#  COMBO / SÉRIE
# ============================================================================
func _bump_streak(kill_position: Vector2) -> void:
	_streak += 1
	_streak_timer = STREAK_TIME

	if _streak >= 2:
		_combo_label.visible = true
		_combo_label.text = "COMBO x%d" % _streak
		_combo_label.pivot_offset = _combo_label.size * 0.5
		_combo_label.scale = Vector2(1.28, 1.28)
		if _combo_tween != null and _combo_tween.is_valid():
			_combo_tween.kill()
		_combo_tween = create_tween()
		_combo_tween.tween_property(_combo_label, "scale", Vector2.ONE, 0.22) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if _streak > 0 and _streak % 5 == 0:
		add_score(SCORE_STREAK)
		float_text("SÉRIE +%d" % SCORE_STREAK, kill_position + Vector2(-50.0, -70.0),
			ShittyStyle.GREEN, 28)


func _update_streak(delta: float) -> void:
	if _streak <= 0:
		return
	_streak_timer -= delta
	if _streak_timer <= 0.0:
		_streak = 0
		_combo_label.visible = false


# ============================================================================
#  FIN DE PARTIE
# ============================================================================
## Score final à envoyer au résultat (difficulté x éventuel sans-fin).
func _final_score() -> int:
	return int(round(float(score) * _score_multiplier * _endless_multiplier()))


func _trigger_victory() -> void:
	if _state == State.ENDED:
		return
	_state = State.ENDED
	_victory_choice_active = false
	_victory_choice_layer.visible = false

	add_score(SCORE_VICTORY)
	sfx(&"win", 0.0)
	haptic(140)
	shake(24.0, 0.60)
	_flash(Color(1.0, 0.95, 0.72), 0.45, 0.60)
	_confetti()
	_show_banner("VILLAGE SAUVÉ !", ShittyStyle.YELLOW, 44, 1.4)
	float_text(
		"VICTOIRE +%d" % SCORE_VICTORY,
		Vector2(_panel_width() * 0.5 - 110.0, _panel_height() * 0.44),
		ShittyStyle.YELLOW,
		34
	)
	_onboarding_hint.dismiss()
	_stop_dino_pulse()
	_update_boss_bar()
	_deselect()
	_dino_button.disabled = true
	_sync_score_label()

	finish(true, _final_score(), FINISH_DELAY)


func _trigger_defeat() -> void:
	if _state == State.ENDED:
		return
	# En sans-fin, la mort ne fait PAS échouer : le score est banké.
	if _endless_mode:
		_trigger_endless_over()
		return

	_state = State.ENDED
	sfx(&"lose", 0.0)
	haptic(160)
	shake(24.0, 0.50)
	_flash(ShittyStyle.RED, 0.50, 0.55)
	_show_banner("LE VILLAGE EST TOMBÉ", ShittyStyle.RED, 38, 1.0)
	_onboarding_hint.dismiss()
	_stop_dino_pulse()
	_update_boss_bar()
	_deselect()
	_dino_button.disabled = true

	finish(false, _final_score(), FINISH_DELAY)


# ============================================================================
#  FIN DE L'HISTOIRE : choix TERMINER / SANS-FIN
# ============================================================================
func _open_victory_choice() -> void:
	_victory_choice_active = true
	_victory_choice_layer.visible = true
	_victory_choice_layer.modulate.a = 0.0
	_choice_timer_label.text = "Choix automatique : TERMINER dans %.1f s" % ENDLESS_CHOICE_TIME
	_layout_victory_choice()
	for button in [_choice_terminate_button, _choice_continue_button]:
		pop(button, 0.30)
	var tween := create_tween()
	tween.tween_property(_victory_choice_layer, "modulate:a", 1.0, 0.20)
	sfx(&"star", 0.05)
	haptic(60)


func _tick_victory_choice(delta: float) -> void:
	if not _victory_choice_active:
		return
	_state_timer -= delta
	_choice_timer_label.text = "Choix automatique : TERMINER dans %.1f s" % maxf(_state_timer, 0.0)
	if _state_timer <= 0.0:
		_choose_victory(false)


func _choose_victory(continue_endless: bool) -> void:
	if not _victory_choice_active or _state != State.VICTORY_CHOICE:
		return
	_victory_choice_active = false
	_victory_choice_layer.visible = false
	if continue_endless:
		_start_endless()
	else:
		_trigger_victory()


## Démarre le mode sans-fin en conservant oies, or, cœurs et améliorations.
func _start_endless() -> void:
	_endless_mode = true
	_state = State.WAVE_GAP
	_state_timer = 1.4
	# Petite prime de transition pour rendre le sans-fin jouable.
	_hearts = mini(MAX_HEARTS, _hearts + 1)
	_hearts_display.hearts = _hearts
	_earn_gold(100)
	gold = maxi(gold, 100)
	_update_gold_ui()
	_update_hud()
	_update_dino_ui()
	_show_banner("MODE SANS-FIN !", ShittyStyle.PINK, 42, 1.2)
	SignalBus.toast_requested.emit(
		"Les pubs n'ont pas de fin. Bonne chance.",
		ShittyStyle.PINK
	)
	sfx(&"win", 0.05)
	sfx(&"dino", 0.10)
	haptic(120)
	_confetti()


## Mort en sans-fin : le score est banké en victoire (« pas de RATÉ »).
func _trigger_endless_over() -> void:
	if _state == State.ENDED:
		return
	_state = State.ENDED
	var wave := _current_wave_number()

	sfx(&"lose", 0.0)
	sfx(&"coin", 0.05)
	haptic(160)
	shake(24.0, 0.55)
	_flash(Color(1.0, 0.35, 0.75), 0.45, 0.55)
	_show_banner("SANS-FIN TERMINÉ · VAGUE %d" % wave, ShittyStyle.PINK, 34, 1.4)
	SignalBus.toast_requested.emit(
		"SANS-FIN TERMINÉ · VAGUE %d — score banké." % wave,
		ShittyStyle.PINK
	)
	float_text("SCORE BANKÉ", Vector2(_panel_width() * 0.5 - 110.0, _panel_height() * 0.44),
		ShittyStyle.YELLOW, 32)
	_onboarding_hint.dismiss()
	_stop_dino_pulse()
	_update_boss_bar()
	_deselect()
	_dino_button.disabled = true
	_sync_score_label()

	finish(true, _final_score(), 1.2)


# ============================================================================
#  CONSTRUCTION DES COUCHES ET DE L'UI (tout en code)
# ============================================================================
func _build_layers() -> void:
	_barricade = BarricadeScript.new()
	_barricade.name = "Barricade"
	add_child(_barricade)

	_td_overlay = TdOverlayScript.new()
	_td_overlay.name = "TdOverlay"
	add_child(_td_overlay)

	_enemy_layer = Node2D.new()
	_enemy_layer.name = "Enemies"
	add_child(_enemy_layer)

	_goose_layer = Node2D.new()
	_goose_layer.name = "Towers"
	add_child(_goose_layer)

	_bullet_layer = BulletLayerScript.new()
	_bullet_layer.name = "Bullets"
	_bullet_layer.impact.connect(_on_bullet_impact)
	add_child(_bullet_layer)

	_effects_layer = Node2D.new()
	_effects_layer.name = "Effects"
	add_child(_effects_layer)

	# Panneau du bas : placé APRÈS les unités pour les masquer quand elles
	# apparaissent (le boss sort de derrière le panneau), mais AVANT l'UI.
	_bottom_panel = BottomPanelScript.new()
	_bottom_panel.name = "BottomPanel"
	_place(_bottom_panel, Rect2(0, 1, 1, 1), Rect2(0, -BOTTOM_PANEL_H, 0, 0))
	add_child(_bottom_panel)

	_tower_nodes.clear()
	for i in PERCH_COUNT:
		_tower_nodes.append(null)


func _build_styles() -> void:
	_bottom_panel_style = StyleBoxFlat.new()
	_bottom_panel_style.bg_color = Color(0.075, 0.060, 0.130, 0.97)
	_bottom_panel_style.corner_radius_top_left = 30
	_bottom_panel_style.corner_radius_top_right = 30
	_bottom_panel_style.border_width_top = 2
	_bottom_panel_style.border_color = Color(1.0, 1.0, 1.0, 0.07)
	_bottom_panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	_bottom_panel_style.shadow_size = 18
	_bottom_panel_style.shadow_offset = Vector2(0.0, -6.0)

	_hud_style = StyleBoxFlat.new()
	_hud_style.bg_color = Color(0.075, 0.060, 0.130, 0.70)
	_hud_style.set_corner_radius_all(26)
	_hud_style.border_width_bottom = 2
	_hud_style.border_color = Color(1.0, 0.82, 0.40, 0.18)

	if _bottom_panel != null:
		_bottom_panel.setup(BOTTOM_PANEL_H, _bottom_panel_style)


func _build_background_data() -> void:
	var width := _panel_width()
	var ground_bottom := _panel_height() - BOTTOM_PANEL_H

	_stars_visuals.clear()
	for i in 46:
		_stars_visuals.append(Vector3(
			_rng.randf_range(8.0, width - 8.0),
			_rng.randf_range(100.0, BARRICADE_Y + 40.0),
			_rng.randf_range(0.8, 2.4)
		))

	_grass_tufts.clear()
	for i in 44:
		_grass_tufts.append(Vector3(
			_rng.randf_range(8.0, width - 8.0),
			_rng.randf_range(BARRICADE_Y + 110.0, maxf(BARRICADE_Y + 130.0, ground_bottom - 20.0)),
			_rng.randf_range(0.7, 1.3)
		))


## Place un Control avec des ancres + offsets (coordonnées de référence).
func _place(node: Control, anchors: Rect2, offsets: Rect2) -> void:
	node.anchor_left = anchors.position.x
	node.anchor_top = anchors.position.y
	node.anchor_right = anchors.size.x
	node.anchor_bottom = anchors.size.y
	node.offset_left = offsets.position.x
	node.offset_top = offsets.position.y
	node.offset_right = offsets.size.x
	node.offset_bottom = offsets.size.y


func _build_ui() -> void:
	# --- Catcher plein écran : annule la sélection d'une oie/emplacement ---
	# Transparent et placé SOUS toute l'UI interactive (les boutons construits
	# ensuite passent devant). Un tap dans le champ vide ferme la fiche d'oie.
	_outside_catcher = Control.new()
	_outside_catcher.name = "OutsideTapCatcher"
	_outside_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_place(_outside_catcher, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_outside_catcher.gui_input.connect(_on_outside_tap)
	add_child(_outside_catcher)

	# --- Bandeau HUD : score + or (gauche), cœurs (centre), vague (droite) -
	_score_label = ShittyStyle.make_label(
		"SCORE 0", 26, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_LEFT, true
	)
	_score_label.name = "ScoreLabel"
	_score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_score_label, Rect2(0, 0, 0, 0), Rect2(40, 20, 340, 56))
	add_child(_score_label)

	_gold_label = ShittyStyle.make_label(
		"OR 100   +1/s", 20, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_LEFT, true
	)
	_gold_label.name = "GoldLabel"
	_gold_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_gold_label, Rect2(0, 0, 0, 0), Rect2(40, 58, 340, 90))
	add_child(_gold_label)

	_hearts_display = HeartsScript.new()
	_hearts_display.name = "Hearts"
	_hearts_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_hearts_display, Rect2(0.5, 0, 0.5, 0), Rect2(-130, 16, 130, 90))
	add_child(_hearts_display)

	_wave_label = ShittyStyle.make_label(
		"VAGUE 1/5", 24, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_RIGHT, true
	)
	_wave_label.name = "WaveLabel"
	_wave_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_wave_label, Rect2(1, 0, 1, 0), Rect2(-340, 22, -40, 58))
	add_child(_wave_label)

	_remaining_label = ShittyStyle.make_label(
		"ENNEMIS 24", 18, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_RIGHT
	)
	_remaining_label.name = "RemainingLabel"
	_remaining_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_remaining_label, Rect2(1, 0, 1, 0), Rect2(-340, 58, -40, 90))
	add_child(_remaining_label)

	# --- Combo (sous les cœurs) ------------------------------------------
	_combo_label = ShittyStyle.make_label(
		"COMBO x2", 24, ShittyStyle.GREEN, HORIZONTAL_ALIGNMENT_CENTER, true
	)
	_combo_label.name = "ComboLabel"
	_combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_combo_label, Rect2(0.5, 0, 0.5, 0), Rect2(-160, 98, 160, 134))
	_combo_label.pivot_offset = Vector2(160, 18)
	_combo_label.visible = false
	add_child(_combo_label)

	# --- Bandeau de boss --------------------------------------------------
	_boss_label = ShittyStyle.make_label(
		"", 21, ShittyStyle.PINK, HORIZONTAL_ALIGNMENT_CENTER, true
	)
	_boss_label.name = "BossLabel"
	_boss_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_boss_label, Rect2(0.5, 0, 0.5, 0), Rect2(-300, 98, 300, 132))
	_boss_label.visible = false
	add_child(_boss_label)

	_boss_track = ColorRect.new()
	_boss_track.name = "BossTrack"
	_boss_track.color = Color(0.16, 0.10, 0.15, 0.92)
	_boss_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_track.visible = false
	add_child(_boss_track)

	_boss_fill = ColorRect.new()
	_boss_fill.name = "BossFill"
	_boss_fill.color = Color(0.95, 0.28, 0.34)
	_boss_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_fill.visible = false
	add_child(_boss_fill)

	# --- Bannière centrale de vague --------------------------------------
	_banner = ShittyStyle.make_label(
		"", 46, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true
	)
	_banner.name = "WaveBanner"
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.z_index = 10
	_place(_banner, Rect2(0.5, 0, 0.5, 0), Rect2(-330, 392, 330, 492))
	_banner.pivot_offset = Vector2(330, 50)
	_banner.visible = false
	add_child(_banner)

	# --- Aperçu des ennemis de la prochaine vague (icônes + nombres) -----
	_wave_preview = WavePreviewScript.new()
	_wave_preview.name = "WavePreview"
	_place(_wave_preview, Rect2(0.5, 0, 0.5, 0), Rect2(-340, 500, 340, 600))
	add_child(_wave_preview)

	# --- Cartes de construction (barre du bas) ----------------------------
	for i in TOWER_ORDER.size():
		var tower_id: StringName = TOWER_ORDER[i]
		var card := BuildCardScript.new()
		card.name = "BuildCard%d" % (i + 1)
		add_child(card)
		card.setup(tower_id, TOWER_TYPES[tower_id])
		card.pressed.connect(_on_build_card_pressed.bind(tower_id))
		_build_cards.append(card)

	# --- Boutons d'action sur une oie sélectionnée ------------------------
	_upgrade_button = ShittyStyle.make_button(
		"AMÉLIORER", ShittyStyle.GREEN, ShittyStyle.DARK_INK, 22, 178
	)
	_upgrade_button.name = "UpgradeButton"
	_upgrade_button.focus_mode = Control.FOCUS_NONE
	_upgrade_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_upgrade_button.pressed.connect(_on_upgrade_card_tower_pressed)
	add_child(_upgrade_button)

	_sell_button = ShittyStyle.make_button(
		"VENDRE", ShittyStyle.PINK, Color(0.16, 0.045, 0.10), 22, 178
	)
	_sell_button.name = "SellButton"
	_sell_button.focus_mode = Control.FOCUS_NONE
	_sell_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_sell_button.pressed.connect(_on_sell_pressed)
	add_child(_sell_button)

	# --- Bouton dinosaure (payé en or) -----------------------------------
	_dino_button = ShittyStyle.make_button(
		"DINO  %d OR" % DINO_BASE_COST, ShittyStyle.PINK,
		Color(0.16, 0.045, 0.10), 26, 64
	)
	_dino_button.name = "DinoButton"
	_dino_button.focus_mode = Control.FOCUS_NONE
	_dino_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_dino_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_dino_button.add_theme_stylebox_override("disabled",
		ShittyStyle.button_style(ShittyStyle.PINK.darkened(0.42)))
	_dino_button.add_theme_color_override("font_disabled_color",
		Color(1.0, 0.86, 0.90, 0.90))
	_dino_button.pressed.connect(_on_dino_button_pressed)
	add_child(_dino_button)

	# --- Aide de sélection au-dessus du panneau --------------------------
	_selection_hint = ShittyStyle.make_label(
		"EMPLACEMENT 1 SÉLECTIONNÉ — CHOISIS UNE OIE", 21, ShittyStyle.YELLOW,
		HORIZONTAL_ALIGNMENT_CENTER, true
	)
	_selection_hint.name = "SelectionHint"
	_selection_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_selection_hint, Rect2(0.5, 1, 0.5, 1), Rect2(-340, -352, 340, -306))
	_selection_hint.visible = false
	add_child(_selection_hint)

	# --- Fiche de l'oie sélectionnée (stats + niveau + delta) ------------
	_tower_info = PanelContainer.new()
	_tower_info.name = "TowerInfo"
	# STOP : un tap SUR la fiche ne doit pas la fermer (seul l'extérieur ferme).
	_tower_info.mouse_filter = Control.MOUSE_FILTER_STOP
	_place(_tower_info, Rect2(0.5, 1, 0.5, 1), Rect2(-340, -530, 340, -308))
	_tower_info.visible = false
	add_child(_tower_info)
	var info_column := VBoxContainer.new()
	info_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_column.alignment = BoxContainer.ALIGNMENT_CENTER
	info_column.add_theme_constant_override("separation", 5)
	_tower_info.add_child(info_column)
	_info_title = ShittyStyle.make_label("", 24, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	_info_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_column.add_child(_info_title)
	_info_stats = ShittyStyle.make_label("", 16, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_info_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_column.add_child(_info_stats)
	_info_extra = ShittyStyle.make_label("", 15, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	_info_extra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_extra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_column.add_child(_info_extra)

	# --- Guide de démarrage (plein écran, non bloquant) -------------------
	_onboarding_hint = OnboardingHintScript.new()
	_onboarding_hint.name = "OnboardingGuide"
	_place(_onboarding_hint, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	add_child(_onboarding_hint)

	# --- Emplacements : zones tactiles AU-DESSUS de toute l'UI de jeu -----
	# (ajoutées après le guide pour recevoir le tap en priorité ; le guide a
	#  mouse_filter IGNORE et ne bloque donc rien).
	for i in PERCH_COUNT:
		var perch := Button.new()
		perch.name = "Emplacement%d" % (i + 1)
		perch.focus_mode = Control.FOCUS_NONE
		perch.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		perch.mouse_filter = Control.MOUSE_FILTER_STOP
		perch.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty_style := StyleBoxFlat.new()
		empty_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		for state_name in ["normal", "hover", "pressed", "focus", "disabled"]:
			perch.add_theme_stylebox_override(state_name, empty_style)
		perch.pressed.connect(_on_perch_pressed.bind(i))
		add_child(perch)
		_perch_buttons.append(perch)

	# --- Flash plein écran -------------------------------------------------
	_flash_rect = ColorRect.new()
	_flash_rect.name = "ScreenFlash"
	_flash_rect.color = Color.WHITE
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.z_index = 20
	_flash_rect.modulate.a = 0.0
	_place(_flash_rect, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	add_child(_flash_rect)


func _build_upgrade_layer() -> void:
	_upgrade_layer = Control.new()
	_upgrade_layer.name = "UpgradeLayer"
	_upgrade_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_upgrade_layer.z_index = 30  # au-dessus du flash (z=20)
	_place(_upgrade_layer, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_upgrade_layer.visible = false
	add_child(_upgrade_layer)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.03, 0.02, 0.06, 0.88)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_upgrade_layer.add_child(dim)

	_upgrade_title = ShittyStyle.make_label(
		"AMÉLIORATION", 36, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true
	)
	_upgrade_title.name = "UpgradeTitle"
	_upgrade_title.add_theme_constant_override("outline_size", 9)
	_upgrade_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_upgrade_title, Rect2(0.5, 0, 0.5, 0), Rect2(-340, 214, 340, 274))
	_upgrade_layer.add_child(_upgrade_title)

	var subtitle := ShittyStyle.make_label(
		"La pub te laisse choisir. Profite.", 19, ShittyStyle.MUTED,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	subtitle.name = "UpgradeSubtitle"
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(subtitle, Rect2(0.5, 0, 0.5, 0), Rect2(-340, 274, 340, 308))
	_upgrade_layer.add_child(subtitle)

	for i in 3:
		var card := UpgradeCardScript.new()
		card.name = "UpgradeCard%d" % (i + 1)
		card.pressed.connect(_on_upgrade_card_pressed.bind(i))
		card.visible = false
		_upgrade_layer.add_child(card)
		_upgrade_cards.append(card)

	_upgrade_timer_label = ShittyStyle.make_label(
		"Sélection automatique dans 5.5 s", 20, ShittyStyle.MUTED,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_upgrade_timer_label.name = "UpgradeTimer"
	_upgrade_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_upgrade_timer_label, Rect2(0.5, 1, 0.5, 1), Rect2(-300, -340, 300, -300))
	_upgrade_layer.add_child(_upgrade_timer_label)


## Écran de choix de la difficulté (3 grandes cartes tactiles, 8 s max).
func _build_difficulty_layer() -> void:
	_difficulty_layer = Control.new()
	_difficulty_layer.name = "DifficultyLayer"
	_difficulty_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_difficulty_layer.z_index = 30  # au-dessus du flash (z=20)
	_place(_difficulty_layer, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_difficulty_layer.visible = false
	add_child(_difficulty_layer)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.03, 0.02, 0.06, 0.90)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_difficulty_layer.add_child(dim)

	var title := ShittyStyle.make_label(
		"CHOISIS TA DIFFICULTÉ", 34, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true
	)
	title.name = "DifficultyTitle"
	title.add_theme_constant_override("outline_size", 8)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(title, Rect2(0.5, 0, 0.5, 0), Rect2(-340, 190, 340, 250))
	_difficulty_layer.add_child(title)

	var subtitle := ShittyStyle.make_label(
		"Nouveaux ennemis : BOUCLIER (armure) · INFLUEUR (soigne).\nTa première oie est offerte.",
		18, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER
	)
	subtitle.name = "DifficultySubtitle"
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(subtitle, Rect2(0.5, 0, 0.5, 0), Rect2(-340, 250, 340, 320))
	_difficulty_layer.add_child(subtitle)

	for i in DIFFICULTIES.size():
		var card := UpgradeCardScript.new()
		card.name = "DifficultyCard%d" % (i + 1)
		card.pressed.connect(_on_difficulty_card_pressed.bind(i))
		card.visible = false
		_difficulty_layer.add_child(card)
		_difficulty_cards.append(card)

	_difficulty_timer_label = ShittyStyle.make_label(
		"Choix automatique : NORMAL dans 8.0 s", 19, ShittyStyle.MUTED,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_difficulty_timer_label.name = "DifficultyTimer"
	_difficulty_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_difficulty_timer_label, Rect2(0.5, 1, 0.5, 1), Rect2(-300, -300, 300, -260))
	_difficulty_layer.add_child(_difficulty_timer_label)


## Positionne les 3 cartes de difficulté (appelé à l'ouverture / resize).
func _layout_difficulty_cards() -> void:
	var width := _panel_width() - MARGIN * 2.0
	var card_height := UpgradeCard.CARD_HEIGHT
	var gap := 18.0
	for i in _difficulty_cards.size():
		var card := _difficulty_cards[i]
		card.position = Vector2(MARGIN, 360.0 + float(i) * (card_height + gap))
		card.size = Vector2(width, card_height)
		card.custom_minimum_size = Vector2(width, card_height)


# ============================================================================
#  PANNEAU DE VICTOIRE : TERMINER OU CONTINUER EN SANS-FIN
# ============================================================================
func _build_victory_choice_layer() -> void:
	_victory_choice_layer = Control.new()
	_victory_choice_layer.name = "VictoryChoiceLayer"
	_victory_choice_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_victory_choice_layer.z_index = 30  # au-dessus du flash (z=20)
	_place(_victory_choice_layer, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_victory_choice_layer.visible = false
	add_child(_victory_choice_layer)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.03, 0.02, 0.06, 0.90)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_victory_choice_layer.add_child(dim)

	var title := ShittyStyle.make_label(
		"VICTOIRE !", 44, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true
	)
	title.name = "ChoiceTitle"
	title.add_theme_constant_override("outline_size", 10)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(title, Rect2(0.5, 0, 0.5, 0), Rect2(-340, 260, 340, 330))
	_victory_choice_layer.add_child(title)

	var subtitle := ShittyStyle.make_label(
		"Le village est sauvé... mais la pub, elle, ne s'arrête jamais.",
		21, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER
	)
	subtitle.name = "ChoiceSubtitle"
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(subtitle, Rect2(0.5, 0, 0.5, 0), Rect2(-330, 336, 330, 396))
	_victory_choice_layer.add_child(subtitle)

	_choice_terminate_button = ShittyStyle.make_button(
		"TERMINER", ShittyStyle.GREEN, ShittyStyle.DARK_INK, 32, 104
	)
	_choice_terminate_button.name = "TerminateButton"
	_choice_terminate_button.focus_mode = Control.FOCUS_NONE
	_choice_terminate_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_choice_terminate_button.pressed.connect(_choose_victory.bind(false))
	_victory_choice_layer.add_child(_choice_terminate_button)

	_choice_continue_button = ShittyStyle.make_button(
		"CONTINUER EN SANS-FIN", ShittyStyle.PINK,
		Color(0.16, 0.045, 0.10), 28, 104
	)
	_choice_continue_button.name = "ContinueButton"
	_choice_continue_button.focus_mode = Control.FOCUS_NONE
	_choice_continue_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_choice_continue_button.pressed.connect(_choose_victory.bind(true))
	_victory_choice_layer.add_child(_choice_continue_button)

	var hint := ShittyStyle.make_label(
		"Sans-fin : garde tes oies, ton or, tes cœurs et tes améliorations.",
		16, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER
	)
	hint.name = "ChoiceHint"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(hint, Rect2(0.5, 0, 0.5, 0), Rect2(-320, 790, 320, 830))
	_victory_choice_layer.add_child(hint)

	_choice_timer_label = ShittyStyle.make_label(
		"Choix automatique : TERMINER dans 7.0 s", 20, ShittyStyle.MUTED,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_choice_timer_label.name = "ChoiceTimer"
	_choice_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_choice_timer_label, Rect2(0.5, 0, 0.5, 0), Rect2(-320, 840, 320, 880))
	_victory_choice_layer.add_child(_choice_timer_label)


func _layout_victory_choice() -> void:
	if _victory_choice_layer == null:
		return
	var width := _panel_width() - MARGIN * 2.0
	_place(_choice_terminate_button, Rect2(0, 0, 0, 0),
		Rect2(MARGIN, 420, MARGIN + width, 524))
	_place(_choice_continue_button, Rect2(0, 0, 0, 0),
		Rect2(MARGIN, 544, MARGIN + width, 648))
	_place(_choice_timer_label, Rect2(0.5, 0, 0.5, 0), Rect2(-320, 700, 320, 740))
	var hint := _victory_choice_layer.get_node_or_null("ChoiceHint")
	if hint != null:
		_place(hint, Rect2(0.5, 0, 0.5, 0), Rect2(-320, 748, 320, 792))


# ============================================================================
#  HUD / RESIZE
# ============================================================================
func _panel_width() -> float:
	return size.x if size.x > 4.0 else REF_WIDTH


func _panel_height() -> float:
	return size.y if size.y > 4.0 else REF_HEIGHT


func _spawn_y() -> float:
	return _panel_height() - BOTTOM_PANEL_H - SPAWN_TOP_GAP


func _on_view_resized() -> void:
	if _barricade == null:
		return
	_barricade.setup(_panel_width(), BARRICADE_Y)
	_build_background_data()

	# Barre de vie du boss.
	var bar_width := _panel_width() - (MARGIN + 20.0) * 2.0
	_boss_track.position = Vector2(MARGIN + 20.0, 138.0)
	_boss_track.size = Vector2(maxf(20.0, bar_width), 14.0)
	_boss_fill.position = _boss_track.position + Vector2(2.0, 2.0)
	_update_boss_bar()

	# Perches, oies et zones tactiles.
	_layout_perches()

	# Barre de construction / actions / dino.
	_layout_bottom_controls()

	# Cartes d'amélioration si un écran est ouvert.
	if _state == State.UPGRADE:
		_layout_upgrade_cards(_upgrade_choices.size())
	if _state == State.DIFFICULTY:
		_layout_difficulty_cards()

	# Le guide et l'aperçu de vague suivent la nouvelle mise en page.
	_refresh_guide_target()
	_wave_preview.queue_redraw()
	_layout_victory_choice()

	_dino_button.pivot_offset = _dino_button.size * 0.5
	_gold_label.pivot_offset = _gold_label.size * 0.5
	queue_redraw()


## Positionne les cartes de construction, les boutons d'action et le bouton dino.
func _layout_bottom_controls() -> void:
	var width := _panel_width()
	var grid_width := width - MARGIN * 2.0
	var gap := 12.0
	var card_width := (grid_width - gap) * 0.5
	var card_height := BuildCard.CARD_HEIGHT
	var row_step := card_height + 10.0
	var top_row := -286.0

	for i in _build_cards.size():
		var card := _build_cards[i]
		var column := i % 2
		var row := int(i / 2)
		var x := MARGIN + float(column) * (card_width + gap)
		var top := top_row + float(row) * row_step
		_place(card, Rect2(0, 1, 0, 1),
			Rect2(x, top, x + card_width, top + card_height))

	var actions_x := MARGIN
	_place(_upgrade_button, Rect2(0, 1, 0, 1),
		Rect2(actions_x, top_row, actions_x + card_width, top_row + 178.0))
	actions_x = MARGIN + card_width + gap
	_place(_sell_button, Rect2(0, 1, 0, 1),
		Rect2(actions_x, top_row, actions_x + card_width, top_row + 178.0))

	_place(_dino_button, Rect2(0, 1, 1, 1), Rect2(40, -104, -40, -40))
	_place(_selection_hint, Rect2(0.5, 1, 0.5, 1), Rect2(-340, -352, 340, -306))
	_place(_tower_info, Rect2(0.5, 1, 0.5, 1), Rect2(-330, -470, 330, -312))


func _sync_score_label() -> void:
	_score_label.text = "SCORE %d" % score


func _on_score_changed(value: int) -> void:
	_score_label.text = "SCORE %d" % value


func _update_hud() -> void:
	if _endless_mode:
		var shown_wave := _current_wave_number()
		# Pendant les transitions, la prochaine vague est plus parlante.
		if _state == State.WAVE_GAP or _state == State.UPGRADE:
			shown_wave += 1
		_wave_label.text = "SANS-FIN · VAGUE %d" % shown_wave
		var total_mult := _score_multiplier * _endless_multiplier()
		_remaining_label.text = "%s x%.2f · ENNEMIS %d" % [
			String(_difficulty.get("title", "NORMAL")), total_mult, _remaining_in_wave()
		]
		return

	var total := _total_enemy_count()
	var difficulty_title := String(_difficulty.get("title", "NORMAL"))
	_remaining_label.text = "%s x%.1f · ENNEMIS %d" % [
		difficulty_title, _score_multiplier, maxi(0, total - _resolved)
	]
	if _wave_index >= 0 and _wave_index < WAVES.size():
		_wave_label.text = "VAGUE %d/%d" % [_wave_index + 1, WAVES.size()]
	else:
		_wave_label.text = "VAGUE 1/%d" % WAVES.size()


## Ennemis encore à venir dans la vague courante (sans-fin).
func _remaining_in_wave() -> int:
	var sequence: Array = _current_wave.get("sequence", [])
	var remaining := maxi(0, sequence.size() - _wave_spawned)
	for enemy in _active_enemies:
		if is_instance_valid(enemy) and bool(enemy.get("alive")):
			remaining += 1
	return remaining


func _total_enemy_count() -> int:
	var total := 0
	for wave in WAVES:
		total += wave.get("sequence", []).size()
	return total


# ============================================================================
#  GUIDE DE DÉMARRAGE (onboarding explicite)
# ============================================================================
## Démarre le tutoriel en 3 étapes après le choix de la difficulté.
func _start_guide() -> void:
	_guide_step = 1
	_guide_timer = 0.0
	_set_guide_step(1)


func _set_guide_step(step: int) -> void:
	_guide_step = step
	_guide_timer = 0.0

	match step:
		1:
			var slot := _selected_slot
			if slot < 0:
				slot = _first_free_slot()
			if slot < 0:
				_hide_guide()
				return
			var positions := _perch_positions()
			var center := positions[slot]
			_onboarding_hint.set_step(
				1,
				Rect2(center - Vector2(34.0, 34.0), Vector2(68.0, 68.0)),
				"HAUT : LA PALISSADE",
				"Tape un EMPLACEMENT LIBRE : le rond pointillé avec un « + » et une petite oie.",
				"Un emplacement est déjà sélectionné pour toi.",
				ShittyStyle.YELLOW
			)
		2:
			var card := _recrue_card()
			if card == null:
				_hide_guide()
				return
			_onboarding_hint.set_step(
				2,
				Rect2(card.position, card.size),
				"EN BAS : LA BARRE DE CONSTRUCTION",
				"Tape la carte OIE RECRUE : elle est OFFERTE pour ta première oie.",
				"L'or arrive tout seul (+1/s). Aucun blocage possible.",
				ShittyStyle.GREEN
			)
		3:
			var tower = _last_placed_tower()
			var target := Rect2()
			if tower != null and is_instance_valid(tower):
				target = Rect2(tower.position - Vector2(44.0, 60.0), Vector2(88.0, 110.0))
			else:
				target = Rect2(Vector2(_panel_width() * 0.5 - 60.0, _panel_height() * 0.45),
					Vector2(120.0, 90.0))
			_onboarding_hint.set_step(
				3,
				target,
				"ELLE TIRE TOUT SEULE",
				"Achète et améliore d'autres oies avec l'or. Tape une oie posée pour la voir, l'améliorer ou la vendre.",
				"Objectif : survivre aux 5 vagues et au DIRECTEUR MARKETING.",
				ShittyStyle.BLUE
			)
		_:
			_hide_guide()


func _hide_guide() -> void:
	_guide_step = 0
	_guide_timer = 0.0
	_onboarding_hint.dismiss()


func _update_guide(delta: float) -> void:
	if _guide_step <= 0:
		return
	_onboarding_hint.advance(delta)
	_guide_timer += delta

	# Étape 1 : validée dès qu'un emplacement est sélectionné (auto au départ).
	if _guide_step == 1 and _selected_slot >= 0 and _guide_timer >= 2.2:
		_set_guide_step(2)
	elif _guide_step == 3 and _guide_timer >= 5.0:
		_hide_guide()


func _first_free_slot() -> int:
	for slot in PERCH_COUNT:
		if slot < _tower_nodes.size() and _tower_nodes[slot] == null:
			return slot
	return -1


func _recrue_card() -> Button:
	for card in _build_cards:
		if card.tower_id == &"recrue":
			return card
	return null


func _last_placed_tower() -> Node2D:
	if _selected_slot >= 0:
		var selected = _selected_tower()
		if selected != null and is_instance_valid(selected):
			return selected
	for slot in range(_tower_nodes.size() - 1, -1, -1):
		var tower = _tower_nodes[slot]
		if is_instance_valid(tower):
			return tower
	return null


func _refresh_guide_target() -> void:
	if _guide_step > 0:
		_set_guide_step(_guide_step)


# ============================================================================
#  JUICE
# ============================================================================
func _show_banner(text: String, color: Color, font_size: int, hold: float) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner.add_theme_font_size_override("font_size", font_size)
	_banner.visible = true
	_banner.modulate.a = 0.0
	_banner.scale = Vector2(1.22, 1.22)

	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()

	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.16)
	_banner_tween.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.30) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(hold)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.35)


func _flash(color: Color, peak: float, duration: float) -> void:
	_flash_rect.color = Color(color.r, color.g, color.b, 1.0)
	_flash_rect.modulate.a = clampf(peak, 0.0, 1.0)
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash_rect, "modulate:a", 0.0, maxf(duration, 0.05))


func _confetti() -> void:
	var colors: Array[Color] = [
		ShittyStyle.YELLOW, ShittyStyle.PINK, ShittyStyle.GREEN, ShittyStyle.BLUE,
	]
	var width := _panel_width()
	for i in colors.size():
		var particles := CPUParticles2D.new()
		particles.position = Vector2(width * (0.16 + 0.22 * float(i)), -30.0)
		particles.amount = 26
		particles.lifetime = 1.7
		particles.one_shot = true
		particles.explosiveness = 0.92
		particles.direction = Vector2.DOWN
		particles.spread = 32.0
		particles.initial_velocity_min = 160.0
		particles.initial_velocity_max = 330.0
		particles.gravity = Vector2(0.0, 320.0)
		particles.scale_amount_min = 3.0
		particles.scale_amount_max = 7.0
		particles.color = colors[i]
		particles.emitting = true
		add_child(particles)
		particles.finished.connect(particles.queue_free)


## Libère tout le plateau (démarrage / redémarrage).
func _clear_board() -> void:
	for enemy in _active_enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	_active_enemies.clear()

	for i in _tower_nodes.size():
		var tower = _tower_nodes[i]
		if is_instance_valid(tower):
			tower.queue_free()
		_tower_nodes[i] = null

	for field in _napalm_fields:
		if is_instance_valid(field):
			field.queue_free()
	_napalm_fields.clear()

	if _bullet_layer != null:
		_bullet_layer.clear_all()

	if is_instance_valid(_dino):
		_dino.queue_free()
	_dino = null
	_boss = null
	_boss_phase2_triggered = false


# ============================================================================
#  FOND DESSINÉ (aucune texture, aucun emoji)
# ============================================================================
func _draw() -> void:
	var width := _panel_width()
	var height := _panel_height()
	if width < 40.0 or height < 40.0:
		return

	# --- Ciel nocturne : dégradé par bandes horizontales ------------------
	var sky_height := BARRICADE_Y + 96.0
	var night_top := Color(0.035, 0.030, 0.080)
	var night_horizon := Color(0.165, 0.115, 0.255)
	var bands := 16
	for i in bands:
		var t := float(i) / float(bands)
		draw_rect(
			Rect2(0.0, t * sky_height, width, sky_height / float(bands) + 1.0),
			night_top.lerp(night_horizon, t)
		)

	# --- Étoiles ----------------------------------------------------------
	for star in _stars_visuals:
		var star_position := Vector2(star.x, star.y)
		var star_radius: float = star.z
		draw_circle(star_position, star_radius,
			Color(1.0, 0.97, 0.90, 0.20 + star_radius * 0.16))

	# --- Lune -------------------------------------------------------------
	var moon := Vector2(width * 0.80, 150.0)
	draw_circle(moon, 86.0, Color(1.0, 0.94, 0.74, 0.045))
	draw_circle(moon, 54.0, Color(1.0, 0.96, 0.82, 0.92))
	draw_circle(moon + Vector2(-18.0, -14.0), 12.0, Color(0.86, 0.82, 0.70, 0.55))
	draw_circle(moon + Vector2(20.0, 16.0), 8.0, Color(0.86, 0.82, 0.70, 0.45))
	draw_circle(moon + Vector2(2.0, -30.0), 5.0, Color(0.86, 0.82, 0.70, 0.40))

	# --- Collines lointaines ---------------------------------------------
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, BARRICADE_Y + 70.0),
		Vector2(0.0, BARRICADE_Y - 8.0),
		Vector2(width * 0.18, BARRICADE_Y - 70.0),
		Vector2(width * 0.38, BARRICADE_Y - 16.0),
		Vector2(width * 0.58, BARRICADE_Y - 78.0),
		Vector2(width * 0.80, BARRICADE_Y - 20.0),
		Vector2(width, BARRICADE_Y - 62.0),
		Vector2(width, BARRICADE_Y + 70.0),
	]), Color(0.100, 0.090, 0.160))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, BARRICADE_Y + 90.0),
		Vector2(0.0, BARRICADE_Y + 26.0),
		Vector2(width * 0.24, BARRICADE_Y - 14.0),
		Vector2(width * 0.50, BARRICADE_Y + 34.0),
		Vector2(width * 0.74, BARRICADE_Y - 8.0),
		Vector2(width, BARRICADE_Y + 18.0),
		Vector2(width, BARRICADE_Y + 90.0),
	]), Color(0.070, 0.070, 0.115))

	# --- Sol du champ de bataille ----------------------------------------
	var ground_top := BARRICADE_Y + 52.0
	var ground_bottom := height - BOTTOM_PANEL_H
	if ground_bottom > ground_top:
		var ground_bands := 10
		var ground_dark := Color(0.048, 0.055, 0.062)
		var ground_light := Color(0.105, 0.110, 0.092)
		for i in ground_bands:
			var t := float(i) / float(ground_bands)
			draw_rect(
				Rect2(0.0, ground_top + t * (ground_bottom - ground_top),
					width, (ground_bottom - ground_top) / float(ground_bands) + 1.0),
				ground_dark.lerp(ground_light, t)
			)

		# Chemin de terre central (là où marchent les ennemis).
		draw_rect(
			Rect2(width * 0.5 - 96.0, ground_top, 192.0, ground_bottom - ground_top),
			Color(0.128, 0.108, 0.086, 0.42)
		)

		# Touffes d'herbe.
		for tuft in _grass_tufts:
			var base := Vector2(tuft.x, tuft.y)
			var tuft_size: float = tuft.z
			var grass_color := Color(0.152, 0.210, 0.145, 0.70)
			draw_line(base, base + Vector2(-5.0 * tuft_size, -12.0 * tuft_size), grass_color, 2.0)
			draw_line(base, base + Vector2(0.0, -15.0 * tuft_size), grass_color, 2.0)
			draw_line(base, base + Vector2(5.0 * tuft_size, -11.0 * tuft_size), grass_color, 2.0)

	# --- Panneau du bas : dessiné par le node BottomPanel -----------------

	# --- Bandeau HUD du haut ---------------------------------------------
	draw_style_box(_hud_style, Rect2(24.0, 16.0, width - 48.0, 78.0))
