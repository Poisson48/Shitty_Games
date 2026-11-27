class_name CrowdRun
extends MinigameBase
## ============================================================================
##  CROWD RUN — PUB RUNNER (4e mini-jeu de Shitty Games)
## ============================================================================
##  Parodie des pubs hyper-casual de "crowd runner" :
##    - une FOULE bleue de petits personnages court sur une route qui défile,
##    - le joueur la dirige HORIZONTALEMENT en glissant le doigt (souris OK),
##    - des PORTES par paires descendent (+15 / -5, x2 / +20, /2...) :
##      on choisit en se plaçant dessous, la foule grossit ou fond,
##    - des OBSTACLES rouges (rouleau à pointes, barrière) tuent des membres
##      si on ne les esquive pas ; des PIÈCES dorées donnent du score,
##    - la FOULE ROUGE finale (120 ennemis, nombre affiché) décide de la
##      victoire : plus de membres bleus que de rouges = victoire.
##
##  DÉROULÉ (une partie dure ~60-70 s) :
##    5 vagues d'événements (3-4 chacun) puis le duel final. La difficulté est
##    bornée : on ne perd que si la foule tombe à 0 avant la fin, ou si la
##    foule rouge est plus grande. Aucun soft-lock : le duel se résout toujours.
##
##  SCORE :
##    +5 par membre gagné, +25 par pièce, +15 par esquive, +30 par vague,
##    +3 par survivant + 200 si la foule bleue gagne le duel.
##    Seuils 1 700 / 3 600 / 5 400 : 3 étoiles demandent une quasi-perfection
##    des portes (foule max ~730), mais restent atteignables.
##
##  CONTRAT : extends MinigameBase, _on_ready / _start_game / _on_tick /
##  finish(). Aucun accès direct à GameManager/SceneManager, aucun asset
##  externe, aucun emoji : tout est dessiné en code (voir runner_field.gd).
## ============================================================================

# --- Script du décor (tout le dessin) --------------------------------------
const RunnerField := preload("res://scenes/minigames/crowd_run/runner_field.gd")

# --- Géométrie / règles ----------------------------------------------------
## Marge latérale du couloir de course (la foule ne sort pas de la route).
const LANE_MARGIN := 92.0
## Membres au départ (le GameManager peut en offrir +5 par niveau d'aide).
const CROWD_START := 10
## Plafond de foule (garde des nombres lisibles à 3 chiffres).
const CROWD_MAX := 120
## Taille de la foule rouge finale.
const ENEMY_COUNT := 60
## Vitesse de défilement de la route (pixels / seconde).
const SCROLL_SPEED := 320.0
## Espacement temporel entre deux événements d'une vague.
const EVENT_SPACING := 2.75
## Délai avant le premier événement d'une partie.
const FIRST_EVENT_DELAY := 1.0
## Petit temps mort entre deux vagues.
const WAVE_GAP := 1.15
## Délai avant le premier événement d'une nouvelle vague.
const WAVE_START_DELAY := 0.35
## Sécurité anti-blocage : au-delà, on termine proprement.
const SAFETY_TIME := 100.0
## L'aide "glisse" disparaît toute seule après ce délai.
const HINT_AUTO_HIDE := 7.0
## Rayon de collecte d'une pièce (large : on est sur mobile).
const COIN_RADIUS := 58.0

# --- Score -----------------------------------------------------------------
const SCORE_PER_MEMBER := 5
const SCORE_COIN := 25
const SCORE_DODGE := 15
const SCORE_WAVE_CLEAR := 30
const SCORE_VICTORY := 200
const SCORE_SURVIVE := 3
const SCORE_LOSS_SURVIVE := 1

# --- Duel final ------------------------------------------------------------
const BOSS_INTRO_TIME := 1.9
const BATTLE_TIME := 2.2
const BATTLE_FINISH_DELAY := 1.5
const WIPE_FINISH_DELAY := 1.3

## Les 5 vagues : séquence d'événements dans l'ordre d'apparition.
##   - "gates"    : paire de portes (gauche / droite). Le joueur choisit sa
##                  moitié d'écran. Toujours une option clairement meilleure.
##   - "obstacle" : bloque la moitié "left" ou "right" ; il faut être de
##                  l'autre côté à la ligne de course.
##   - "coins"    : rangée de pièces à récupérer en passant dessus.
## Les bonnes portes alternent gauche/droite pour obliger à lire les nombres.
const WAVES := [
	[
		{"t": "gates", "left": {"kind": "add", "value": 15}, "right": {"kind": "sub", "value": 5}},
		{"t": "coins", "x": 300.0, "count": 4},
		{"t": "gates", "left": {"kind": "add", "value": 10}, "right": {"kind": "add", "value": 5}},
	],
	[
		{"t": "gates", "left": {"kind": "add", "value": 5}, "right": {"kind": "add", "value": 20}},
		{"t": "obstacle", "kind": "roller", "blocked": "left"},
		{"t": "gates", "left": {"kind": "mul", "value": 2}, "right": {"kind": "add", "value": 15}},
	],
	[
		{"t": "gates", "left": {"kind": "sub", "value": 10}, "right": {"kind": "add", "value": 25}},
		{"t": "coins", "x": 430.0, "count": 4},
		{"t": "gates", "left": {"kind": "add", "value": 20}, "right": {"kind": "mul", "value": 2}},
		{"t": "obstacle", "kind": "barrier", "blocked": "right"},
	],
	[
		{"t": "gates", "left": {"kind": "add", "value": 40}, "right": {"kind": "sub", "value": 15}},
		{"t": "obstacle", "kind": "roller", "blocked": "left"},
		{"t": "coins", "x": 360.0, "count": 5},
		{"t": "gates", "left": {"kind": "add", "value": 25}, "right": {"kind": "mul", "value": 2}},
	],
	[
		{"t": "gates", "left": {"kind": "add", "value": 50}, "right": {"kind": "div", "value": 2}},
		{"t": "obstacle", "kind": "barrier", "blocked": "right"},
		{"t": "gates", "left": {"kind": "sub", "value": 20}, "right": {"kind": "add", "value": 60}},
	],
]

## Couleurs de bannière par vague (index 0 = vague 1).
const WAVE_COLORS := [
	Color(0.36, 0.78, 1.0),
	Color(0.29, 0.87, 0.50),
	Color(1.0, 0.82, 0.40),
	Color(1.0, 0.365, 0.561),
	Color(1.0, 0.361, 0.361),
]

enum State {
	IDLE,
	PLAYING,      ## Vagues : spawn des événements et résolution.
	WAVE_GAP,     ## Courte pause entre deux vagues.
	BOSS_INTRO,   ## La foule rouge descend, bannière d'annonce.
	BATTLE,       ## Duel animé bleu contre rouge.
	RESULT,       ## Fin programmée (guard anti double finish).
}


# ============================================================================
#  ÉTAT DE LA PARTIE
# ============================================================================
var _field: RunnerField
var _state: State = State.IDLE
var _state_timer: float = 0.0
var _wave_index: int = 0
var _event_index: int = 0
var _event_timer: float = 0.0
var _wave_elapsed: float = 0.0
var _gap_timer: float = 0.0
var _crowd: int = CROWD_START
var _target_x: float = 360.0
var _target_y: float = -1.0
var _dragging: bool = false
var _hint_elapsed: float = 0.0
var _hint_target: float = 1.0
var _battle_win: bool = false
var _battle_hit_timer: float = 0.0
var _safety_done: bool = false

# --- HUD -------------------------------------------------------------------
var _wave_label: Label
var _crowd_label: Label
var _crowd_caption: Label
var _score_label: Label
var _hint_label: Label
var _crowd_tween: Tween
var _shown_crowd: int = -1


# ============================================================================
#  CYCLE DE VIE (hooks MinigameBase)
# ============================================================================
func _on_ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_field = RunnerField.new()
	_field.name = "RunnerField"
	add_child(_field)
	_field.set_view_size(size if size.x > 120.0 else Vector2(720.0, 1280.0))

	_build_hud()
	local_score_changed.connect(_on_score_changed)
	resized.connect(_on_view_resized)
	_refresh_layout()
	_update_hud()


func _start_game() -> void:
	# assist_level (0 ou 2) offert par le GameManager : léger coup de pouce.
	_crowd = mini(CROWD_MAX, CROWD_START + assist_level * 5)
	_state = State.PLAYING
	_state_timer = 0.0
	_wave_index = 0
	_event_index = 0
	_event_timer = FIRST_EVENT_DELAY
	_wave_elapsed = 0.0
	_gap_timer = 0.0
	_battle_win = false
	_battle_hit_timer = 0.0
	_safety_done = false
	_hint_elapsed = 0.0
	_hint_target = 1.0
	_dragging = false
	_shown_crowd = -1

	_field.reset()
	_field.set_view_size(size if size.x > 120.0 else Vector2(720.0, 1280.0))
	_field.crowd_count = _crowd
	_field.wave = 1
	_field.wave_progress = 0.0
	_target_x = _field.view_size.x * 0.5
	_refresh_layout()
	_target_y = _field.crowd_y
	_update_hud()

	announce("VAGUE 1/5 — GO !", ShittyStyle.BLUE, 44, 1.1)
	sfx(&"whoosh", 0.1)
	haptic(25)


func _on_tick(delta: float) -> void:
	if _field == null or not is_instance_valid(_field):
		return

	_field.advance(delta)
	_update_crowd_position(delta)

	match _state:
		State.PLAYING:
			_update_rows(delta)
			if _state == State.PLAYING and is_playable():
				_tick_wave_spawner(delta)
		State.WAVE_GAP:
			_update_rows(delta)
			if _state == State.WAVE_GAP and is_playable():
				_tick_wave_gap(delta)
		State.BOSS_INTRO, State.BATTLE:
			_update_battle(delta)
		_:
			pass

	_update_hint(delta)
	_update_hud()

	# Sécurité : une partie ne doit jamais rester coincée.
	if is_playable() and elapsed_time > SAFETY_TIME and not _safety_done:
		_safety_done = true
		finish(false, score, 0.6)


func _end_game(_success: bool) -> void:
	_state = State.RESULT
	_hint_target = 0.0
	if _field != null:
		_field.hint_target = 0.0
		_field.crowd_count = _crowd
	if _hint_label != null:
		_hint_label.visible = false
	_dragging = false


# ============================================================================
#  ENTRÉES — glisser pour diriger (tactile d'abord)
# ============================================================================
func _unhandled_input(event: InputEvent) -> void:
	if not is_playable() or _field == null:
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			_dragging = true
			_aim_from(event.position)
		else:
			_dragging = false
		return

	if event is InputEventScreenDrag:
		_aim_from(event.position)
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			if event.pressed:
				_aim_from(event.position)
		return

	if event is InputEventMouseMotion and _dragging:
		_aim_from(event.position)
		return

	# Clavier optionnel (desktop) : flèches / A-D.
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT, KEY_A:
				_target_x -= 80.0
			KEY_RIGHT, KEY_D:
				_target_x += 80.0
			KEY_UP, KEY_W:
				_target_y -= 60.0
			KEY_DOWN, KEY_S:
				_target_y += 60.0
			_:
				return
		_dismiss_hint()


func _aim_from(viewport_position: Vector2) -> void:
	if _field == null:
		return
	# Control n'a pas to_local() : on inverse la transformée globale (le shake
	# décale temporairement la racine, on en tient compte).
	var local := get_global_transform().affine_inverse() * viewport_position
	_target_x = clampf(local.x, LANE_MARGIN, _field.view_size.x - LANE_MARGIN)
	_target_y = clampf(local.y, _field.crowd_y_min, _field.crowd_y_max)
	_dismiss_hint()


func _dismiss_hint() -> void:
	if _hint_target <= 0.0:
		return
	_hint_target = 0.0
	if _field != null:
		_field.hint_target = 0.0


# ============================================================================
#  DÉPLACEMENT DE LA FOULE
# ============================================================================
func _update_crowd_position(delta: float) -> void:
	var view_w := _field.view_size.x
	var target := clampf(_target_x, LANE_MARGIN, view_w - LANE_MARGIN)
	var target_y := clampf(_target_y, _field.crowd_y_min, _field.crowd_y_max)
	# Suivi rapide et lissé : la foule colle au doigt sans trembler.
	var blend := 1.0 - exp(-14.0 * delta)
	_field.crowd_x = lerpf(_field.crowd_x, target, blend)
	# Un peu plus lent en profondeur : on sent le poids de la foule.
	var blend_y := 1.0 - exp(-10.0 * delta)
	_field.crowd_y = lerpf(_field.crowd_y, target_y, blend_y)
	_field.crowd_count = _crowd


# ============================================================================
#  VAGUES — apparition et progression
# ============================================================================
func _tick_wave_spawner(delta: float) -> void:
	var events: Array = WAVES[clampi(_wave_index, 0, WAVES.size() - 1)]
	_wave_elapsed += delta

	if _event_index < events.size():
		_event_timer -= delta
		if _event_timer <= 0.0:
			_spawn_event(events[_event_index])
			_event_index += 1
			_event_timer = EVENT_SPACING
		var span := maxf(0.1, float(events.size() - 1) * EVENT_SPACING + 3.8)
		_field.wave_progress = clampf(_wave_elapsed / span, 0.0, 0.98)
		return

	# Tous les événements sont partis : la vague se termine quand plus rien
	# n'est à l'écran (dernière rangée sortie).
	if _field.rows.is_empty():
		_field.wave_progress = 1.0
		_complete_wave()


func _tick_wave_gap(delta: float) -> void:
	_gap_timer += delta
	if _gap_timer < WAVE_GAP:
		return
	_state = State.PLAYING
	_field.wave = _wave_index + 1
	_field.wave_progress = 0.0
	_event_index = 0
	_wave_elapsed = 0.0
	_event_timer = WAVE_START_DELAY
	sfx(&"whoosh", 0.08)


func _complete_wave() -> void:
	add_score(SCORE_WAVE_CLEAR)
	_wave_index += 1
	if _wave_index >= WAVES.size():
		_begin_boss()
		return

	_state = State.WAVE_GAP
	_gap_timer = 0.0
	_field.wave_progress = 0.0
	var color: Color = WAVE_COLORS[clampi(_wave_index, 0, WAVE_COLORS.size() - 1)]
	announce("VAGUE %d/5" % (_wave_index + 1), color, 42, 1.0)
	sfx(&"star", 0.05)


func _spawn_event(event: Dictionary) -> void:
	var row_type := String(event.get("t", ""))
	match row_type:
		"gates":
			_field.rows.append({
				"type": "gates",
				"y": RunnerField.ROW_SPAWN_Y,
				"left": event.get("left", {"kind": "add", "value": 10}),
				"right": event.get("right", {"kind": "add", "value": 10}),
				"resolved": false,
				"chosen": "",
				"glow": 0.0,
			})
		"obstacle":
			var view_w := _field.view_size.x
			var blocked := String(event.get("blocked", "left"))
			var x0 := 0.0
			var x1 := view_w
			if blocked == "left":
				x1 = view_w * 0.5 + 70.0
			else:
				x0 = view_w * 0.5 - 70.0
			_field.rows.append({
				"type": "obstacle",
				"kind": String(event.get("kind", "roller")),
				"y": RunnerField.ROW_SPAWN_Y,
				"x0": x0,
				"x1": x1,
				"resolved": false,
				"dodged": false,
				"phase": _rng.randf() * TAU,
			})
		"coins":
			var base_x := float(event.get("x", _field.view_size.x * 0.5))
			var count := int(event.get("count", 4))
			for i in count:
				_field.rows.append({
					"type": "coin",
					"x": base_x + (float(i) - float(count - 1) * 0.5) * 74.0,
					"y": RunnerField.ROW_SPAWN_Y - float(i) * 30.0,
					"taken": false,
					"resolved": false,
					"phase": _rng.randf() * TAU,
				})


# ============================================================================
#  RANGÉES — descente, résolution, nettoyage
# ============================================================================
func _update_rows(delta: float) -> void:
	var view_h := _field.view_size.y
	var crowd_y := _field.crowd_y
	var i := _field.rows.size() - 1
	while i >= 0:
		var row: Dictionary = _field.rows[i]
		row["y"] = float(row.get("y", 0.0)) + SCROLL_SPEED * delta

		if not bool(row.get("resolved", false)) and float(row["y"]) >= crowd_y:
			_resolve_row(row)
			if not is_playable():
				return

		if float(row["y"]) > view_h + 180.0:
			_field.rows.remove_at(i)
		i -= 1


func _resolve_row(row: Dictionary) -> void:
	match String(row.get("type", "")):
		"gates":
			_apply_gate(row)
		"obstacle":
			_apply_obstacle(row)
		"coin":
			_apply_coin(row)


# ============================================================================
#  PORTES — le cœur du jeu : choisir la bonne moitié d'écran
# ============================================================================
func _apply_gate(row: Dictionary) -> void:
	row["resolved"] = true
	var half := _field.view_size.x * 0.5
	var left_side := _field.crowd_x < half
	var effect: Dictionary = row.get("left", {}) if left_side else row.get("right", {})
	row["chosen"] = "left" if left_side else "right"
	row["glow"] = 1.0
	if effect.is_empty():
		return

	var kind := String(effect.get("kind", "add"))
	var value := int(effect.get("value", 0))
	var before := _crowd
	match kind:
		"add":
			_crowd = mini(CROWD_MAX, _crowd + value)
		"sub":
			_crowd = maxi(0, _crowd - value)
		"mul":
			_crowd = maxi(0, mini(CROWD_MAX, _crowd * value))
		"div":
			_crowd = maxi(0, int(_crowd / float(maxi(1, value))))
		_:
			pass
	var delta := _crowd - before
	var side_x := half * 0.5 if left_side else half * 1.5
	var feedback_color := _gate_feedback_color(kind)

	if delta > 0:
		# UN effet spectaculaire par porte : pop de foule + particules + son.
		add_score(delta * SCORE_PER_MEMBER)
		_field.crowd_pop = 1.0
		float_text("+%d" % delta, Vector2(side_x, _field.crowd_y - 120.0), feedback_color, 46)
		burst(Vector2(side_x, _field.crowd_y - 60.0), feedback_color, 18, 300.0)
		sfx(&"pop", 0.08)
		if kind == "mul":
			sfx(&"star", 0.1)
			shake(8.0, 0.25)
		haptic(25)
	elif delta < 0:
		_field.crowd_hit = 1.0
		float_text("-%d" % (-delta), Vector2(side_x, _field.crowd_y - 116.0), ShittyStyle.RED, 46)
		burst(Vector2(_field.crowd_x, _field.crowd_y - 40.0), ShittyStyle.RED, 14, 260.0)
		flash_screen(ShittyStyle.RED, 0.32, 0.28)
		shake(12.0, 0.3)
		sfx(&"hit", 0.2)
		haptic(40)
	else:
		float_text("+0", Vector2(side_x, _field.crowd_y - 110.0), ShittyStyle.MUTED, 34)

	_check_wipe()


func _gate_feedback_color(kind: String) -> Color:
	match kind:
		"mul":
			return Color(1.0, 0.86, 0.35)
		"sub", "div":
			return Color(1.0, 0.42, 0.42)
		_:
			return Color(0.45, 0.88, 1.0)


# ============================================================================
#  OBSTACLES — esquiver ou perdre des membres
# ============================================================================
func _apply_obstacle(row: Dictionary) -> void:
	row["resolved"] = true
	var x0 := float(row.get("x0", 0.0))
	var x1 := float(row.get("x1", _field.view_size.x))
	var kind := String(row.get("kind", "roller"))
	var hit := _field.crowd_x > x0 - RunnerField.HIT_MARGIN \
		and _field.crowd_x < x1 + RunnerField.HIT_MARGIN

	if not hit:
		# Esquive réussie : petit bonus, feedback léger.
		row["dodged"] = true
		add_score(SCORE_DODGE)
		float_text("ESQUIVE +%d" % SCORE_DODGE,
			Vector2(_field.crowd_x, _field.crowd_y - 116.0), ShittyStyle.GREEN, 34)
		sfx(&"whoosh", 0.12)
		return

	# Impact : pertes proportionnelles (bornées), gros juice.
	var fraction := 0.30 if kind == "roller" else 0.20
	var minimum := 4 if kind == "roller" else 3
	var killed := maxi(minimum, int(ceil(float(_crowd) * fraction)))
	killed = mini(killed, _crowd)
	_crowd = maxi(0, _crowd - killed)
	_field.crowd_hit = 1.0
	float_text("-%d" % killed, Vector2(_field.crowd_x, _field.crowd_y - 110.0),
		ShittyStyle.RED, 50)
	burst(Vector2(_field.crowd_x, _field.crowd_y - 30.0), ShittyStyle.RED, 22, 320.0)
	shake(18.0, 0.4)
	flash_screen(ShittyStyle.RED, 0.42, 0.32)
	hit_stop(0.05)
	sfx(&"boom", 0.1)
	sfx(&"hit", 0.2)
	haptic(70)
	_check_wipe()


# ============================================================================
#  PIÈCES
# ============================================================================
func _apply_coin(row: Dictionary) -> void:
	row["resolved"] = true
	if bool(row.get("taken", false)):
		return
	if absf(float(row.get("x", 0.0)) - _field.crowd_x) > COIN_RADIUS:
		return
	row["taken"] = true
	add_score(SCORE_COIN)
	var at := Vector2(float(row.get("x", 0.0)), float(row.get("y", 0.0)))
	float_text("+%d" % SCORE_COIN, at - Vector2(0.0, 22.0), ShittyStyle.YELLOW, 32)
	burst(at, Color(1.0, 0.84, 0.30), 8, 170.0)
	sfx(&"coin", 0.12)
	_field.crowd_pop = maxf(_field.crowd_pop, 0.35)


func _check_wipe() -> void:
	if _crowd > 0:
		return
	_crowd = 0
	_field.crowd_count = 0
	if _state == State.RESULT:
		return
	_lose_crowd()


func _lose_crowd() -> void:
	_state = State.RESULT
	_hint_target = 0.0
	_field.hint_target = 0.0
	flash_screen(ShittyStyle.RED, 0.5, 0.5)
	shake(24.0, 0.5)
	sfx(&"lose")
	sfx(&"boom", 0.08)
	haptic(120)
	announce("TA FOULE A DISPARU", ShittyStyle.RED, 38, 1.2)
	finish(false, score, WIPE_FINISH_DELAY)


# ============================================================================
#  DUEL FINAL — la foule rouge
# ============================================================================
func _begin_boss() -> void:
	_state = State.BOSS_INTRO
	_state_timer = 0.0
	_field.wave = 5
	_field.wave_progress = 1.0
	_field.battle_active = true
	_field.battle_phase = &"intro"
	_field.battle_blue_start = _crowd
	_field.battle_blue = _crowd
	_field.battle_red_start = ENEMY_COUNT
	_field.battle_red = ENEMY_COUNT
	_field.battle_lunge = 0.0
	_battle_win = _crowd > ENEMY_COUNT
	_battle_hit_timer = 0.0
	_hint_target = 0.0
	_field.hint_target = 0.0
	announce("FOULE ENNEMIE : %d !" % ENEMY_COUNT, ShittyStyle.RED, 38, 1.7)
	shake(8.0, 0.35)
	sfx(&"whoosh", 0.14)
	sfx(&"boom", 0.08)
	haptic(50)


func _update_battle(delta: float) -> void:
	_state_timer += delta

	if _state == State.BOSS_INTRO:
		_field.battle_lunge = clampf(_state_timer / 1.3, 0.0, 1.0)
		if _state_timer >= BOSS_INTRO_TIME:
			_state = State.BATTLE
			_state_timer = 0.0
			_battle_hit_timer = 0.0
			_field.battle_phase = &"clash"
			announce("CHOC !", ShittyStyle.YELLOW, 46, 0.5)
			shake(14.0, 0.3)
			sfx(&"boom", 0.12)
			haptic(45)
		return

	# Duel : les compteurs défilent, les deux foules se rentrent dedans.
	var progress := clampf(_state_timer / (BATTLE_TIME * 0.72), 0.0, 1.0)
	var eased := progress * progress * (3.0 - 2.0 * progress)
	var blue_start := float(_field.battle_blue_start)
	var red_start := float(_field.battle_red_start)
	if _battle_win:
		_field.battle_blue = roundi(lerpf(blue_start, blue_start - red_start, eased))
		_field.battle_red = roundi(lerpf(red_start, 0.0, eased))
	else:
		_field.battle_blue = roundi(lerpf(blue_start, 0.0, eased))
		_field.battle_red = roundi(lerpf(red_start, red_start - blue_start, eased))

	_battle_hit_timer -= delta
	if progress > 0.05 and progress < 0.94 and _battle_hit_timer <= 0.0:
		_battle_hit_timer = 0.26
		sfx(&"hit", 0.35)
		burst(Vector2(_field.view_size.x * 0.5, _field.crowd_y - 120.0),
			Color(1.0, 0.78, 0.35), 6, 150.0)
		shake(5.0, 0.12)

	if _state_timer >= BATTLE_TIME:
		_resolve_battle()


func _resolve_battle() -> void:
	_state = State.RESULT
	_field.battle_phase = &"result"
	_hint_target = 0.0
	_field.hint_target = 0.0

	if _battle_win:
		var survivors := maxi(1, _field.battle_blue_start - _field.battle_red_start)
		_field.battle_blue = survivors
		_field.battle_red = 0
		var bonus := survivors * SCORE_SURVIVE + SCORE_VICTORY
		add_score(bonus)
		float_text("+%d" % bonus,
			Vector2(_field.view_size.x * 0.5, _field.view_size.y * 0.50),
			ShittyStyle.GREEN, 42)
		announce("VICTOIRE !", ShittyStyle.GREEN, 54, 1.4)
		flash_screen(ShittyStyle.GREEN, 0.38, 0.5)
		shake(20.0, 0.5)
		sfx(&"win")
		haptic(90)
		_spawn_confetti()
		finish(true, score, BATTLE_FINISH_DELAY)
	else:
		var red_left := maxi(0, _field.battle_red_start - _field.battle_blue_start)
		_field.battle_blue = 0
		_field.battle_red = red_left
		# Consolation : les membres sacrifiés rapportent quand même un peu.
		add_score(_field.battle_blue_start * SCORE_LOSS_SURVIVE)
		announce("DÉFAITE...", ShittyStyle.RED, 48, 1.4)
		flash_screen(ShittyStyle.RED, 0.5, 0.5)
		shake(22.0, 0.45)
		sfx(&"lose")
		sfx(&"boom", 0.1)
		haptic(120)
		finish(false, score, BATTLE_FINISH_DELAY)


## Confettis de victoire : 3 gerbes colorées, une seule fois.
func _spawn_confetti() -> void:
	var w := _field.view_size.x
	var h := _field.view_size.y
	var colors := [
		Color(1.0, 0.82, 0.40),
		Color(1.0, 0.365, 0.561),
		Color(0.36, 0.78, 1.0),
	]
	for i in 3:
		burst(Vector2(w * (0.22 + 0.28 * float(i)), h * 0.40),
			colors[i], 24, 380.0)
	burst(Vector2(w * 0.5, h * 0.30), Color(0.29, 0.87, 0.50), 20, 320.0)


# ============================================================================
#  HUD
# ============================================================================
func _build_hud() -> void:
	_wave_label = ShittyStyle.make_label("VAGUE 1/5", 24, ShittyStyle.MUTED)
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_wave_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wave_label)

	_crowd_caption = ShittyStyle.make_label("FOULE", 15, ShittyStyle.MUTED)
	_crowd_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crowd_caption)

	_crowd_label = ShittyStyle.make_label("10", 48, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	_crowd_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crowd_label)

	_score_label = ShittyStyle.make_label("SCORE 0", 24, ShittyStyle.YELLOW)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_score_label)

	_hint_label = ShittyStyle.make_label(
		"GLISSE : GAUCHE/DROITE + AVANT/ARRIÈRE", 19, Color(0.74, 0.87, 1.0),
		HORIZONTAL_ALIGNMENT_CENTER, true
	)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint_label)


func _on_score_changed(value: int) -> void:
	if _score_label == null:
		return
	_score_label.text = "SCORE %s" % ShittyStyle.format_score(value)


func _on_view_resized() -> void:
	_refresh_layout()


func _refresh_layout() -> void:
	if _field == null or not is_instance_valid(_field):
		return
	var view := size
	if view.x < 120.0 or view.y < 240.0:
		view = Vector2(720.0, 1280.0)
	_field.set_view_size(view)
	_target_x = clampf(_target_x, LANE_MARGIN, view.x - LANE_MARGIN)
	if _target_y < 0.0:
		_target_y = _field.crowd_y
	else:
		_target_y = clampf(_target_y, _field.crowd_y_min, _field.crowd_y_max)

	if _wave_label != null:
		_wave_label.position = Vector2(40.0, 46.0)
		_wave_label.size = Vector2(240.0, 44.0)
	if _crowd_caption != null:
		_crowd_caption.position = Vector2(view.x * 0.5 - 90.0, 18.0)
		_crowd_caption.size = Vector2(180.0, 20.0)
	if _crowd_label != null:
		_crowd_label.position = Vector2(view.x * 0.5 - 100.0, 38.0)
		_crowd_label.size = Vector2(200.0, 94.0)
		_crowd_label.pivot_offset = _crowd_label.size * 0.5
	if _score_label != null:
		_score_label.position = Vector2(view.x - 320.0, 46.0)
		_score_label.size = Vector2(280.0, 44.0)
	if _hint_label != null:
		_hint_label.position = Vector2(36.0, view.y - 88.0)
		_hint_label.size = Vector2(view.x - 72.0, 40.0)


func _update_hud() -> void:
	if _crowd_label == null or _field == null:
		return
	var display := _field.battle_blue if _field.battle_active else _crowd
	_crowd_label.text = str(display)
	_wave_label.text = "VAGUE %d/5" % mini(_wave_index + 1, 5)
	if display != _shown_crowd:
		_shown_crowd = display
		_pulse_crowd_label()


func _pulse_crowd_label() -> void:
	if _crowd_tween != null and _crowd_tween.is_valid():
		_crowd_tween.kill()
	_crowd_label.pivot_offset = _crowd_label.size * 0.5
	_crowd_label.scale = Vector2(1.16, 1.16)
	_crowd_tween = create_tween()
	_crowd_tween.tween_property(_crowd_label, "scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_hint(delta: float) -> void:
	_hint_elapsed += delta
	if _hint_target > 0.0 and _hint_elapsed > HINT_AUTO_HIDE:
		_dismiss_hint()
	if _hint_label != null:
		var pulse := 0.72 + 0.28 * absf(sin(_hint_elapsed * 3.2))
		_hint_label.modulate.a = _field.hint_alpha * pulse
		_hint_label.visible = _field.hint_alpha > 0.02
