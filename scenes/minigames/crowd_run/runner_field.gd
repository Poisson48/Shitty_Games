class_name CrowdRunnerField
extends Node2D
## ============================================================================
##  CrowdRunnerField — le décor vivant de CROWD RUN, 100 % dessiné en code.
## ============================================================================
##  Ce nœud ne contient AUCUNE logique de jeu : le mini-jeu (crowd_run.gd)
##  remplit ses champs publics et appelle advance() chaque frame. Lui se
##  contente de tout peindre dans un seul _draw() (aucune texture, aucun emoji) :
##
##    - ciel nocturne dégradé + étoiles + skyline + panneau "PUB" ironique,
##    - route en perspective qui défile (point de fuite, bandes animées),
##    - la FOULE bleue en formation (petits personnages bobbing),
##    - les PORTES par paires (+15 / -5, x2 / +20...) très lisibles,
##    - les obstacles rouges (rouleau à pointes, barrière) et les pièces,
##    - la FOULE ROUGE finale avec ses compteurs et le duel "VS".
##
##  Rendu : un seul CanvasItem, primitives Godot 2D. Le tri des rangées par y
##  garantit que les éléments proches passent devant les éléments lointains.
## ============================================================================

# --- Géométrie de référence ------------------------------------------------
const REF_WIDTH := 720.0
const REF_HEIGHT := 1280.0
## Ligne d'horizon (haut de la route).
const HORIZON_Y := 196.0
## Barre de progression des vagues (juste sous le HUD).
const HUD_BAR_Y := 148.0
## Marge latérale où la foule peut se déplacer.
const LANE_MARGIN := 92.0
## Les rangées apparaissent au-dessus de l'écran puis descendent.
const ROW_SPAWN_Y := -180.0
## La foule court à cette distance du bas de l'écran.
const CROWD_BOTTOM_GAP := 270.0
## Demi-marge de tolérance d'un obstacle (le corps de la foule est large).
const HIT_MARGIN := 30.0
## Nombre max de petits personnages réellement dessinés par foule.
## Doit rester égal à CROWD_MAX pour que le compteur = le nombre visible.
const MAX_VISUAL_CROWD := 120

# --- Palette ---------------------------------------------------------------
const COLOR_PLAYER_BODY := Color(0.16, 0.45, 0.95)
const COLOR_PLAYER_HEAD := Color(0.62, 0.83, 1.0)
const COLOR_ENEMY_BODY := Color(0.93, 0.17, 0.26)
const COLOR_ENEMY_HEAD := Color(1.0, 0.52, 0.46)
const COLOR_GOLD := Color(1.0, 0.82, 0.26)
const COLOR_GOLD_LIGHT := Color(1.0, 0.94, 0.62)
const COLOR_ROAD := Color(0.150, 0.130, 0.215)
const COLOR_GROUND := Color(0.062, 0.052, 0.110)
const COLOR_INK := Color(0.965, 0.945, 1.0)
const COLOR_MUTED := Color(0.659, 0.612, 0.784)

# --- État public rempli par crowd_run.gd ----------------------------------
var view_size := Vector2(REF_WIDTH, REF_HEIGHT)
## Position horizontale lissée de la foule.
var crowd_x := REF_WIDTH * 0.5
## Position verticale (le joueur peut avancer/reculer sur la route).
var crowd_y := REF_HEIGHT - CROWD_BOTTOM_GAP
var crowd_y_min := REF_HEIGHT * 0.56
var crowd_y_max := REF_HEIGHT * 0.86
## Inclinaison -1..1 selon la vitesse latérale (organise la course).
var crowd_lean := 0.0
## Vitesses lissées, utilisées pour que les membres traînent individuellement.
var crowd_vx := 0.0
var crowd_vy := 0.0
## Nombre de membres de la foule du joueur.
var crowd_count := 10
## 0..1 : rebond de la foule après un gain de membres.
var crowd_pop := 0.0
## 0..1 : flash rouge sur la foule après une perte.
var crowd_hit := 0.0
## Temps écoulé (anime le bobbing, les pièces, les chevrons…).
var time := 0.0
## Défilement cumulé de la route (bandes de la chaussée).
var scroll := 0.0
## Rangées actives : portes, obstacles, pièces (dictionnaires, voir le jeu).
var rows: Array = []
## Vague courante (1..5) et progression 0..1 dans la vague.
var wave := 1
var wave_progress := 0.0
## Opacité de l'aide "glisse pour diriger" (0 = cachée).
var hint_alpha := 1.0
var hint_target := 1.0

# --- Duel final ------------------------------------------------------------
var battle_active := false
var battle_phase: StringName = &""
var battle_blue := 0
var battle_red := 0
var battle_blue_start := 0
var battle_red_start := 0
## 0..1 : avancée des deux foules l'une vers l'autre.
var battle_lunge := 0.0

# --- Interne ---------------------------------------------------------------
var _formation: Array = []
var _stars: Array = []
var _skyline: Array = []
var _last_crowd_x := REF_WIDTH * 0.5
var _last_crowd_y := REF_HEIGHT - CROWD_BOTTOM_GAP
var _gate_styles: Dictionary = {}
var _roller_style: StyleBoxFlat
var _barrier_style: StyleBoxFlat
var _pill_player_style: StyleBoxFlat
var _pill_enemy_style: StyleBoxFlat
var _bar_bg_style: StyleBoxFlat


func _ready() -> void:
	_build_formation()
	_build_styles()
	_build_skyline()
	queue_redraw()


## Recalcule la géométrie quand la fenêtre change (téléphones 20:9, etc.).
func set_view_size(new_size: Vector2) -> void:
	if new_size.x < 120.0 or new_size.y < 240.0:
		return
	view_size = new_size
	crowd_y_min = new_size.y * 0.56
	crowd_y_max = new_size.y * 0.86
	crowd_y = clampf(crowd_y, crowd_y_min, crowd_y_max)
	crowd_x = clampf(crowd_x, LANE_MARGIN, view_size.x - LANE_MARGIN)
	queue_redraw()


## Avance les animations et demande un redraw. Appelé chaque frame par le jeu.
func advance(delta: float) -> void:
	time += delta
	scroll += delta
	# Un peu d'inertie dans l'inclinaison : la foule se penche quand elle
	# change de direction, puis se redresse.
	var vx := (crowd_x - _last_crowd_x) / maxf(delta, 0.001)
	var vy := (crowd_y - _last_crowd_y) / maxf(delta, 0.001)
	var target_lean := clampf(vx / 700.0, -1.0, 1.0)
	crowd_lean = lerpf(crowd_lean, target_lean, 1.0 - exp(-8.0 * delta))
	crowd_vx = lerpf(crowd_vx, vx, 1.0 - exp(-10.0 * delta))
	crowd_vy = lerpf(crowd_vy, vy, 1.0 - exp(-10.0 * delta))
	_last_crowd_x = crowd_x
	_last_crowd_y = crowd_y
	crowd_pop = maxf(0.0, crowd_pop - delta * 2.6)
	crowd_hit = maxf(0.0, crowd_hit - delta * 2.2)
	hint_alpha = move_toward(hint_alpha, hint_target, delta * 3.0)
	for row in rows:
		var glow := float(row.get("glow", 0.0))
		if glow > 0.0:
			row["glow"] = maxf(0.0, glow - delta * 2.8)
	queue_redraw()


## Remet le décor à zéro pour une nouvelle partie.
func reset() -> void:
	rows.clear()
	crowd_x = REF_WIDTH * 0.5
	crowd_y = clampf(REF_HEIGHT - CROWD_BOTTOM_GAP, crowd_y_min, crowd_y_max)
	crowd_lean = 0.0
	crowd_vx = 0.0
	crowd_vy = 0.0
	_last_crowd_x = crowd_x
	_last_crowd_y = crowd_y
	crowd_count = 10
	crowd_pop = 0.0
	crowd_hit = 0.0
	battle_active = false
	battle_phase = &""
	battle_blue = 0
	battle_red = 0
	battle_lunge = 0.0
	wave = 1
	wave_progress = 0.0
	hint_alpha = 1.0
	hint_target = 1.0
	queue_redraw()


# ============================================================================
#  DESSIN PRINCIPAL
# ============================================================================
func _draw() -> void:
	_draw_sky()
	_draw_road()

	# Les rangées lointaines (y petit) d'abord, les proches par-dessus.
	rows.sort_custom(_sort_rows)
	for row in rows:
		match String(row.get("type", "")):
			"gates":
				_draw_gates(row)
			"obstacle":
				_draw_obstacle(row)
			"coin":
				_draw_coin(row)

	if battle_active:
		_draw_battle()
	else:
		_draw_crowd(crowd_x, crowd_y, crowd_count, true)

	_draw_crowd_pill()
	_draw_hud_bar()
	if not battle_active:
		_draw_hint()


func _sort_rows(a: Dictionary, b: Dictionary) -> bool:
	return float(a.get("y", 0.0)) < float(b.get("y", 0.0))


# ============================================================================
#  CIEL / DÉCOR LOINTAIN
# ============================================================================
func _draw_sky() -> void:
	var step := HORIZON_Y / 10.0
	for i in 10:
		var t := float(i) / 9.0
		var c := Color(0.048, 0.040, 0.098).lerp(Color(0.185, 0.115, 0.280), t * t)
		draw_rect(Rect2(0.0, step * float(i), view_size.x, step + 1.0), c)

	# Étoiles discrètes (positions précalculées pour ne pas scintiller au hasard).
	for star in _stars:
		var s: Vector3 = star
		var twinkle := 0.45 + 0.55 * absf(sin(time * 1.7 + s.z * 9.0))
		draw_circle(Vector2(s.x * view_size.x, s.y * HORIZON_Y), 0.7 + 1.4 * twinkle,
			Color(1.0, 0.95, 0.86, 0.75 * twinkle))

	# Skyline de la ville (aucune texture).
	for building in _skyline:
		var b: Vector4 = building
		var rect := Rect2(b.x * view_size.x, HORIZON_Y - b.z, b.y, b.z + 2.0)
		draw_rect(rect, Color(0.085, 0.070, 0.155))
		# Fenêtres allumées, deux par deux.
		var cols := maxi(1, int(b.y / 26.0))
		for c in cols:
			for k in 2:
				var wx := rect.position.x + 8.0 + float(c) * 26.0
				var wy := rect.position.y + 12.0 + float(k) * 28.0
				if wx + 6.0 < rect.position.x + rect.size.x - 4.0 and wy + 8.0 < HORIZON_Y:
					draw_rect(Rect2(wx, wy, 6.0, 8.0), Color(1.0, 0.82, 0.40, 0.25))


func _draw_road() -> void:
	var cx := view_size.x * 0.5
	var vh := view_size.y
	var top_half := minf(150.0, cx * 0.4)
	var bottom_half := cx + 200.0

	# Sol sombre de chaque côté.
	draw_rect(Rect2(0.0, HORIZON_Y, view_size.x, vh - HORIZON_Y), COLOR_GROUND)

	# Chaussée en perspective.
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - top_half, HORIZON_Y),
		Vector2(cx + top_half, HORIZON_Y),
		Vector2(cx + bottom_half, vh),
		Vector2(cx - bottom_half, vh),
	]), COLOR_ROAD)

	# Bordures lumineuses.
	var edge_left := Color(0.36, 0.78, 1.0, 0.30)
	draw_line(Vector2(cx - top_half, HORIZON_Y), Vector2(cx - bottom_half, vh), edge_left, 4.0)
	draw_line(Vector2(cx + top_half, HORIZON_Y), Vector2(cx + bottom_half, vh), edge_left, 4.0)

	# Ligne centrale pointillée qui défile vers le joueur.
	for k in 10:
		var p := fmod(float(k) / 10.0 + scroll * 0.0017, 1.0)
		var y := HORIZON_Y + (vh - HORIZON_Y) * p
		var half_w := lerpf(top_half, bottom_half, p)
		var dash_h := lerpf(5.0, 42.0, p * p)
		var dash_w := lerpf(2.0, 8.0, p)
		draw_rect(Rect2(cx - dash_w * 0.5, y, dash_w, dash_h),
			Color(0.86, 0.76, 0.38, 0.40))

	# Bandes de vitesse sur les bas-côtés (mouvement lisible en un regard).
	for side in [-1.0, 1.0]:
		var side_dir := float(side)
		for k in 7:
			var p := fmod(float(k) / 7.0 + scroll * 0.0022, 1.0)
			var y := HORIZON_Y + (vh - HORIZON_Y) * p
			var half_w := lerpf(top_half, bottom_half, p)
			var x := cx + side_dir * (half_w + 34.0 + 18.0 * p)
			var length := lerpf(10.0, 64.0, p)
			if x > 0.0 and x < view_size.x:
				draw_line(Vector2(x, y), Vector2(x, y + length),
					Color(0.55, 0.82, 1.0, 0.10 + 0.14 * p), lerpf(2.0, 6.0, p))


# ============================================================================
#  PORTES
# ============================================================================
func _draw_gates(row: Dictionary) -> void:
	var y := float(row.get("y", 0.0))
	var half := view_size.x * 0.5
	var gate_h := 134.0
	var pad := 16.0
	var left_rect := Rect2(pad, y - gate_h * 0.5, half - pad - 8.0, gate_h)
	var right_rect := Rect2(half + 8.0, y - gate_h * 0.5, half - pad - 8.0, gate_h)
	var chosen := String(row.get("chosen", ""))

	_draw_gate_panel(left_rect, row.get("left", {}), chosen == "left")
	_draw_gate_panel(right_rect, row.get("right", {}), chosen == "right")

	# Ligne "OU" au centre, façon choix impossible.
	draw_line(Vector2(half, y - gate_h * 0.5 - 6.0), Vector2(half, y + gate_h * 0.5 + 6.0),
		Color(1.0, 0.82, 0.40, 0.55), 3.0)
	draw_circle(Vector2(half, y), 15.0, Color(0.06, 0.05, 0.11))
	draw_arc(Vector2(half, y), 18.0, 0.0, TAU, 24, Color(1.0, 0.82, 0.40, 0.7), 3.0)
	_center_text("/", Rect2(half - 18.0, y - 22.0, 36.0, 44.0), 26, Color(1.0, 0.88, 0.55), 5)


func _draw_gate_panel(rect: Rect2, effect: Dictionary, is_chosen: bool) -> void:
	if effect.is_empty():
		return
	var kind := String(effect.get("kind", "add"))
	var value := int(effect.get("value", 0))
	var accent := _effect_color(kind)
	var style: StyleBoxFlat = _gate_styles.get(kind, _gate_styles.get("add"))
	var glow := 1.0 if is_chosen else 0.0

	# Halo quand la porte vient d'être franchie.
	if glow > 0.0:
		draw_rect(rect.grow(10.0), Color(accent.r, accent.g, accent.b, 0.22), false, 6.0)
	draw_style_box(style, rect)

	# Bandeau coloré (rappel de la couleur de l'effet).
	draw_rect(Rect2(rect.position + Vector2(10.0, 10.0), Vector2(rect.size.x - 20.0, 8.0)), accent)
	draw_rect(Rect2(rect.position + Vector2(10.0, rect.size.y - 18.0),
		Vector2(rect.size.x - 20.0, 8.0)), accent)

	# Grand texte de la porte (lisible même en mouvement).
	var text := _effect_text(kind, value)
	_center_text(text, Rect2(rect.position.x, rect.position.y + 12.0, rect.size.x, 86.0),
		58, COLOR_INK, 10)
	# Sous-texte explicite pour ne jamais dépendre d'une icône.
	var subtitle := _effect_subtitle(kind, value)
	_center_text(subtitle, Rect2(rect.position.x, rect.position.y + 96.0, rect.size.x, 26.0),
		18, Color(accent.r, accent.g, accent.b, 0.95), 5)

	# Chevrons "passe dessous".
	var down_color := Color(accent.r, accent.g, accent.b, 0.85)
	var bx := rect.position.x + rect.size.x * 0.5
	var by := rect.position.y + rect.size.y - 8.0
	for k in 2:
		var yy := by - float(k) * 9.0
		draw_line(Vector2(bx - 16.0, yy - 8.0), Vector2(bx, yy), down_color, 4.0)
		draw_line(Vector2(bx + 16.0, yy - 8.0), Vector2(bx, yy), down_color, 4.0)
	if is_chosen:
		# Petit "clic" visuel : la porte choisie pulse.
		var pulse := 0.5 + 0.5 * sin(time * 16.0)
		draw_arc(rect.get_center(), rect.size.x * 0.5 + 12.0, 0.0, TAU, 40,
			Color(accent.r, accent.g, accent.b, 0.25 + 0.25 * pulse), 4.0)


func _effect_color(kind: String) -> Color:
	match kind:
		"mul":
			return Color(1.0, 0.82, 0.40)
		"sub":
			return Color(1.0, 0.36, 0.40)
		"div":
			return Color(0.85, 0.34, 0.96)
		_:
			return Color(0.28, 0.78, 1.0)


func _effect_text(kind: String, value: int) -> String:
	match kind:
		"mul":
			return "x%d" % value
		"sub":
			return "-%d" % value
		"div":
			return "/%d" % value
		_:
			return "+%d" % value


func _effect_subtitle(kind: String, value: int) -> String:
	match kind:
		"mul":
			return "TOUT MULTIPLIE"
		"sub":
			return "-%d MEMBRES" % value
		"div":
			return "FOULE DIVISEE"
		_:
			return "+%d MEMBRES" % value


# ============================================================================
#  OBSTACLES
# ============================================================================
func _draw_obstacle(row: Dictionary) -> void:
	var y := float(row.get("y", 0.0))
	var x0 := float(row.get("x0", 0.0))
	var x1 := float(row.get("x1", view_size.x))
	var kind := String(row.get("kind", "roller"))
	var resolved := bool(row.get("resolved", false))
	var danger := Color(1.0, 0.24, 0.30)

	# Zone de danger au sol.
	draw_rect(Rect2(x0, y - 66.0, x1 - x0, 132.0), Color(danger.r, danger.g, danger.b, 0.09))
	if resolved and bool(row.get("dodged", false)):
		draw_rect(Rect2(x0, y - 66.0, x1 - x0, 132.0), Color(0.25, 0.95, 0.45, 0.10))

	_draw_ellipse(Vector2((x0 + x1) * 0.5, y + 42.0),
		Vector2((x1 - x0) * 0.5, 22.0), Color(0.0, 0.0, 0.0, 0.32), 26)

	if kind == "barrier":
		_draw_barrier_body(y, x0, x1, danger)
	else:
		_draw_roller_body(y, x0, x1, danger)


func _draw_roller_body(y: float, x0: float, x1: float, danger: Color) -> void:
	var spike := Color(1.0, 0.45, 0.48)
	# Rouleau central.
	draw_style_box(_roller_style, Rect2(x0, y - 40.0, x1 - x0, 80.0))

	# Pointes en haut et en bas, animées en vague.
	var step := 46.0
	var count := int((x1 - x0) / step)
	for i in count + 1:
		var sx := x0 + 20.0 + float(i) * step
		if sx > x1 - 8.0:
			break
		var wob := sin(time * 8.0 + float(i) * 0.9) * 3.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(sx - 13.0, y - 40.0),
			Vector2(sx, y - 78.0 + wob),
			Vector2(sx + 13.0, y - 40.0),
		]), spike)
		draw_colored_polygon(PackedVector2Array([
			Vector2(sx - 11.0, y + 40.0),
			Vector2(sx, y + 70.0 - wob),
			Vector2(sx + 11.0, y + 40.0),
		]), spike.darkened(0.18))

	# Rayures de rotation sur le cylindre.
	var stripe := Color(0.55, 0.10, 0.16, 0.65)
	var stripes := int((x1 - x0) / 40.0)
	for i in stripes + 1:
		var sx := x0 + fmod(float(i) * 40.0 + time * 90.0, maxf(1.0, x1 - x0))
		if sx > x0 + 6.0 and sx < x1 - 6.0:
			draw_line(Vector2(sx, y - 34.0), Vector2(sx - 12.0, y + 34.0), stripe, 8.0)

	# Embouts + texte.
	for ex in [x0, x1]:
		draw_circle(Vector2(ex, y), 34.0, Color(0.48, 0.09, 0.14))
		draw_circle(Vector2(ex, y), 15.0, Color(1.0, 0.52, 0.30))
	draw_circle(Vector2((x0 + x1) * 0.5, y), 13.0, Color(1.0, 0.60, 0.35, 0.8))
	_center_text("ROULEAU A POINTES", Rect2(x0, y - 17.0, x1 - x0, 34.0), 20,
		Color(1.0, 0.90, 0.90), 6)


func _draw_barrier_body(y: float, x0: float, x1: float, danger: Color) -> void:
	var panel_h := 72.0
	var panel_y := y - panel_h * 0.5
	draw_style_box(_barrier_style, Rect2(x0, panel_y, x1 - x0, panel_h))

	# Panneaux rayés rouges / blancs (barrière de chantier).
	var panel_w := 108.0
	var panels := maxi(1, int((x1 - x0 - 20.0) / panel_w))
	var spacing := (x1 - x0 - 24.0) / float(panels)
	for i in panels:
		var px := x0 + 12.0 + spacing * float(i)
		var pw := minf(spacing - 8.0, panel_w - 8.0)
		var rect := Rect2(px, panel_y + 8.0, pw, panel_h - 16.0)
		draw_rect(rect, Color(0.96, 0.95, 0.98))
		# Rayures diagonales rouge vif.
		var stripes := 4
		for k in stripes:
			var sx := rect.position.x + float(k) * (rect.size.x / float(stripes))
			draw_colored_polygon(PackedVector2Array([
				Vector2(sx, rect.position.y + rect.size.y),
				Vector2(sx + 11.0, rect.position.y + rect.size.y),
				Vector2(sx + 11.0 + 26.0, rect.position.y),
				Vector2(sx + 26.0, rect.position.y),
			]), Color(0.92, 0.16, 0.24))
		draw_rect(rect, Color(0.12, 0.09, 0.16), false, 2.0)

	# Poteaux sombres aux deux bouts.
	for ex in [x0 + 8.0, x1 - 8.0]:
		draw_rect(Rect2(ex - 6.0, panel_y - 14.0, 12.0, panel_h + 28.0), Color(0.16, 0.13, 0.22))
		draw_circle(Vector2(ex, panel_y - 16.0), 7.0, danger)

	# Panneau d'avertissement central.
	var cx := (x0 + x1) * 0.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx, panel_y - 44.0),
		Vector2(cx + 26.0, panel_y - 6.0),
		Vector2(cx - 26.0, panel_y - 6.0),
	]), Color(1.0, 0.82, 0.28))
	draw_rect(Rect2(cx - 3.0, panel_y - 34.0, 6.0, 18.0), Color(0.10, 0.07, 0.05))
	draw_circle(Vector2(cx, panel_y - 12.0), 3.5, Color(0.10, 0.07, 0.05))
	_center_text("BARRIERE", Rect2(x0, panel_y - 4.0, x1 - x0, 26.0), 18,
		Color(1.0, 0.92, 0.92), 5)


# ============================================================================
#  PIÈCES
# ============================================================================
func _draw_coin(row: Dictionary) -> void:
	if bool(row.get("taken", false)):
		return
	var x := float(row.get("x", 0.0))
	var y := float(row.get("y", 0.0))
	var phase := float(row.get("phase", 0.0))
	var bob := sin(time * 6.0 + phase) * 3.0
	var center := Vector2(x, y + bob)
	var spin := 0.72 + 0.28 * absf(cos(time * 5.0 + phase))
	draw_circle(center, 20.0, Color(1.0, 0.86, 0.30, 0.18))
	_draw_ellipse(center, Vector2(18.0 * spin, 18.0), COLOR_GOLD, 18)
	_draw_ellipse(center, Vector2(11.0 * spin, 11.0), COLOR_GOLD_LIGHT, 16)
	draw_circle(center + Vector2(-4.0 * spin, -5.0), 3.0, Color(1.0, 1.0, 1.0, 0.9))
	draw_arc(center, 19.0, 0.0, TAU, 20, Color(0.55, 0.38, 0.05, 0.75), 2.5)


# ============================================================================
#  FOULE
# ============================================================================
func _draw_crowd(x: float, y: float, count: int, player: bool) -> void:
	var visual := mini(maxi(count, 0), MAX_VISUAL_CROWD)
	if visual <= 0:
		return
	var radius := _crowd_radius(count)
	var pop := 1.0 + (crowd_pop * 0.10 if player else 0.0)
	var body := COLOR_PLAYER_BODY if player else COLOR_ENEMY_BODY
	var head := COLOR_PLAYER_HEAD if player else COLOR_ENEMY_HEAD
	var center := Vector2(x, y)
	# Plus la foule avance, plus elle est proche : léger changement d'échelle.
	var depth := lerpf(0.88, 1.14,
		clampf((y - view_size.y * 0.48) / maxf(1.0, view_size.y * 0.36), 0.0, 1.0))
	var person := clampf(radius / 60.0, 0.95, 1.30) * depth

	for i in visual:
		var offset: Vector2 = _formation[i]
		# Phase de course déterministe : chaque personne a son propre pas.
		var phase := float(i) * 1.93
		var step := sin(time * 11.0 + phase)
		var bob := absf(step) * 1.2
		var sway := sin(time * 2.4 + phase * 0.7) * 1.1
		var wander_y := cos(time * 1.7 + phase * 1.3) * 0.7
		var lean := crowd_lean * 4.0 * person if player else 0.0
		# Chaque membre traîne un peu différemment : la foule n'est pas un bloc.
		var lag := 0.008 + 0.006 * float(i % 6)
		var px := center.x + offset.x * radius * pop + sway - crowd_vx * lag
		var ground_y := center.y + offset.y * radius * pop + 6.0 * person \
			+ wander_y - crowd_vy * lag
		var body_y := ground_y - 17.0 * person - bob
		var stride := step * 3.4 * person

		# Jambes : contact au sol, alternance gauche/droite.
		var foot_l := Vector2(px - 3.2 * person - stride, ground_y)
		var foot_r := Vector2(px + 3.2 * person + stride, ground_y)
		draw_line(Vector2(px - 2.2 * person, body_y + 10.0 * person), foot_l,
			body.darkened(0.42), 2.4 * person)
		draw_line(Vector2(px + 2.2 * person, body_y + 10.0 * person), foot_r,
			body.darkened(0.42), 2.4 * person)
		draw_circle(foot_l, 1.7 * person, body.darkened(0.5))
		draw_circle(foot_r, 1.7 * person, body.darkened(0.5))

		# Bras opposés aux jambes (course crédible).
		var arm := step * 2.2 * person
		draw_line(Vector2(px - 4.0 * person + lean, body_y + 5.0 * person),
			Vector2(px - 7.0 * person + lean - arm, body_y + 12.0 * person),
			body.darkened(0.25), 1.9 * person)
		draw_line(Vector2(px + 4.0 * person + lean, body_y + 5.0 * person),
			Vector2(px + 7.0 * person + lean + arm, body_y + 12.0 * person),
			body.darkened(0.25), 1.9 * person)

		# Corps + tête, légèrement inclinés dans le sens de la course.
		draw_rect(Rect2(px - 5.0 * person + lean, body_y, 10.0 * person, 13.0 * person), body)
		draw_circle(Vector2(px + lean, body_y - 6.0 * person), 5.6 * person, head)

	# Rebond de gain : anneau qui s'échappe.
	if player and crowd_pop > 0.05:
		draw_arc(center, radius * (1.05 + 0.15 * (1.0 - crowd_pop)), 0.0, TAU, 40,
			Color(0.55, 0.88, 1.0, 0.35 * crowd_pop), 4.0)
	# Impact : voile rouge.
	if player and crowd_hit > 0.05:
		draw_circle(center, radius * 1.02, Color(1.0, 0.18, 0.22, 0.20 * crowd_hit))
		draw_arc(center, radius * 1.06, 0.0, TAU, 40,
			Color(1.0, 0.30, 0.30, 0.55 * crowd_hit), 5.0)


func _crowd_radius(count: int) -> float:
	return clampf(26.0 + sqrt(float(mini(maxi(count, 0), MAX_VISUAL_CROWD))) * 10.0, 40.0, 132.0)


# ============================================================================
#  DUEL FINAL
# ============================================================================
func _draw_battle() -> void:
	var cx := view_size.x * 0.5
	# La foule rouge descend jusqu'au contact de la foule bleue, qui tient sa
	# ligne : la lecture "bleu en bas, rouge en haut, VS au milieu" est claire.
	var red_y := lerpf(view_size.y * 0.40, crowd_y - 240.0, battle_lunge)
	var blue_y := crowd_y
	var mid_y := (red_y + blue_y) * 0.5
	var blue_radius := _crowd_radius(battle_blue_start)
	var red_radius := _crowd_radius(battle_red_start)

	# Choc : gerbe dorée au point de contact (pas de gros disque terne).
	if battle_lunge > 0.55:
		var heat := clampf((battle_lunge - 0.55) / 0.45, 0.0, 1.0)
		var impact := Vector2(cx, mid_y)
		draw_circle(impact, 16.0 + 26.0 * heat,
			Color(1.0, 0.95, 0.75, 0.45 * heat))
		draw_arc(impact, 46.0 + 26.0 * heat, 0.0, TAU, 36,
			Color(1.0, 0.82, 0.40, 0.75 * heat), 6.0)
		for k in 10:
			var angle := TAU * float(k) / 10.0 + time * 0.6
			var r0 := 20.0 + 8.0 * heat
			var r1 := r0 + (18.0 + 26.0 * heat) * (0.6 + 0.4 * absf(sin(time * 5.0 + float(k))))
			draw_line(impact + Vector2(cos(angle), sin(angle)) * r0,
				impact + Vector2(cos(angle), sin(angle)) * r1,
				Color(1.0, 0.86, 0.45, 0.65 * heat), 5.0)

	# Rouge derrière, bleu devant : le joueur reste lisible.
	if battle_red > 0:
		_draw_crowd(cx, red_y, battle_red, false)
	if battle_blue > 0:
		_draw_crowd(cx, blue_y, battle_blue, true)

	# "VS" entre les deux foules : c'est le cœur de la comparaison des nombres.
	if battle_phase != &"result":
		var pulse := 1.0 + 0.06 * sin(time * 9.0)
		_center_text("VS", Rect2(cx - 100.0, mid_y - 58.0 * pulse, 200.0, 116.0 * pulse),
			64, Color(1.0, 0.82, 0.40), 12)

	# Compteurs des deux foules (le nombre reste visible, comme dans la pub).
	var red_pill := Vector2(cx, red_y - red_radius - 76.0)
	var blue_pill := Vector2(cx, blue_y + blue_radius + 52.0)
	_draw_battle_pill(red_pill, battle_red, false)
	_draw_battle_pill(blue_pill, battle_blue, true)


func _draw_battle_pill(center: Vector2, count: int, player: bool) -> void:
	var w := 224.0
	var h := 84.0
	var rect := Rect2(center.x - w * 0.5, center.y - h * 0.5, w, h)
	var style := _pill_player_style if player else _pill_enemy_style
	draw_style_box(style, rect)
	var accent := Color(0.36, 0.78, 1.0) if player else Color(1.0, 0.36, 0.40)
	_center_text(str(count), Rect2(rect.position.x, rect.position.y + 4.0, w, h - 8.0),
		48, COLOR_INK, 9)
	draw_rect(Rect2(rect.position.x + 12.0, rect.position.y + 8.0, w - 24.0, 5.0), accent)
	# Petite étiquette "TOI" / "ENNEMI".
	var tag := "TOI" if player else "ENNEMI"
	_center_text(tag, Rect2(rect.position.x, rect.position.y - 24.0, w, 20.0),
		15, accent, 4)


# ============================================================================
#  HUD DESSINÉ (pastille de foule + barre de vagues)
# ============================================================================
func _draw_crowd_pill() -> void:
	var cx := view_size.x * 0.5
	var rect := Rect2(cx - 100.0, 8.0, 200.0, 128.0)
	draw_style_box(_pill_player_style, rect)
	# Liseré bleu + halo de gain (le libellé "FOULE" et le nombre sont des
	# Labels posés par-dessus : texte net, pas de doublon dessiné).
	draw_rect(Rect2(rect.position.x + 14.0, rect.position.y + 6.0, rect.size.x - 28.0, 5.0),
		Color(0.36, 0.78, 1.0, 0.9))
	if crowd_pop > 0.05:
		draw_rect(rect.grow(4.0 + 6.0 * crowd_pop),
			Color(0.45, 0.85, 1.0, 0.35 * crowd_pop), false, 4.0)


func _draw_hud_bar() -> void:
	var x := 40.0
	var bar_w := view_size.x - 80.0
	var bar_h := 16.0
	draw_style_box(_bar_bg_style, Rect2(x, HUD_BAR_Y, bar_w, bar_h))
	var seg_w := bar_w / 5.0
	for i in 5:
		var fill := 0.0
		if i + 1 < wave:
			fill = 1.0
		elif i + 1 == wave:
			fill = clampf(wave_progress, 0.0, 1.0)
		var seg_x := x + seg_w * float(i) + 3.0
		draw_rect(Rect2(seg_x, HUD_BAR_Y + 3.0, seg_w - 6.0, bar_h - 6.0),
			Color(0.20, 0.17, 0.28, 0.65))
		if fill > 0.0:
			draw_rect(Rect2(seg_x, HUD_BAR_Y + 3.0, (seg_w - 6.0) * fill, bar_h - 6.0),
				_wave_color(i + 1))
		# Petite étoile de fin de segment.
		if i + 1 < wave:
			draw_circle(Vector2(seg_x + seg_w - 9.0, HUD_BAR_Y + bar_h * 0.5), 2.6,
				Color(1.0, 0.95, 0.80))


func _wave_color(index: int) -> Color:
	match index:
		2:
			return Color(0.29, 0.87, 0.50)
		3:
			return Color(1.0, 0.82, 0.40)
		4:
			return Color(1.0, 0.365, 0.561)
		5:
			return Color(1.0, 0.361, 0.361)
		_:
			return Color(0.36, 0.78, 1.0)


func _draw_hint() -> void:
	if hint_alpha <= 0.02:
		return
	# L'aide reste fixe en bas, même quand la foule avance/recule.
	var y := view_size.y - 120.0
	var pulse := 0.55 + 0.45 * absf(sin(time * 3.2))
	var color := Color(0.72, 0.86, 1.0, 0.60 * hint_alpha * pulse)
	var cx := view_size.x * 0.5
	for side in [-1.0, 1.0]:
		var side_dir := float(side)
		var base_x := cx + side_dir * 92.0
		for k in 2:
			var bx := base_x + side_dir * float(k) * 18.0
			draw_line(Vector2(bx, y - 12.0), Vector2(bx + side_dir * 20.0, y), color, 5.0)
			draw_line(Vector2(bx + side_dir * 20.0, y), Vector2(bx, y + 12.0), color, 5.0)
	# Chevrons avant / arrière au centre.
	for side in [-1.0, 1.0]:
		var side_dir := float(side)
		var by := y + side_dir * 34.0
		draw_line(Vector2(cx - 12.0, by), Vector2(cx, by - side_dir * 12.0), color, 4.0)
		draw_line(Vector2(cx + 12.0, by), Vector2(cx, by - side_dir * 12.0), color, 4.0)


# ============================================================================
#  FABRIQUES / OUTILS DE DESSIN
# ============================================================================
func _build_formation() -> void:
	# Galaxie dorée aplatie : une seule liste, réutilisée pour toutes les foules.
	var count := MAX_VISUAL_CROWD
	var golden := 2.399963229728653
	var list: Array = []
	for i in count:
		var t := sqrt((float(i) + 0.5) / float(count))
		var angle := float(i) * golden
		var jitter := sin(float(i) * 12.9898) * 0.05
		list.append(Vector2(cos(angle) * (t + jitter), sin(angle) * 0.34 * (t + jitter)))
	list.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	_formation = list


func _build_skyline() -> void:
	# Vector4(x_normalisé, largeur, hauteur, 0)
	_skyline = [
		Vector4(0.02, 62.0, 74.0, 0.0),
		Vector4(0.10, 54.0, 108.0, 0.0),
		Vector4(0.17, 70.0, 58.0, 0.0),
		Vector4(0.26, 46.0, 92.0, 0.0),
		Vector4(0.34, 60.0, 66.0, 0.0),
		Vector4(0.42, 78.0, 122.0, 0.0),
		Vector4(0.53, 52.0, 80.0, 0.0),
		Vector4(0.60, 66.0, 52.0, 0.0),
		Vector4(0.78, 58.0, 96.0, 0.0),
		Vector4(0.86, 74.0, 70.0, 0.0),
		Vector4(0.94, 60.0, 112.0, 0.0),
	]
	_stars = []
	var rng_state := 1337
	for i in 26:
		rng_state = (rng_state * 1103515245 + 12345) & 0x7fffffff
		var sx := float(rng_state % 1000) / 1000.0
		rng_state = (rng_state * 1103515245 + 12345) & 0x7fffffff
		var sy := float(rng_state % 1000) / 1000.0 * 0.82
		_stars.append(Vector3(sx, sy, float(i) * 0.37))


func _build_styles() -> void:
	_gate_styles = {
		"add": _make_gate_style(Color(0.28, 0.78, 1.0)),
		"mul": _make_gate_style(Color(1.0, 0.82, 0.40)),
		"sub": _make_gate_style(Color(1.0, 0.36, 0.40)),
		"div": _make_gate_style(Color(0.85, 0.34, 0.96)),
	}

	_roller_style = StyleBoxFlat.new()
	_roller_style.bg_color = Color(0.72, 0.13, 0.20)
	_roller_style.set_corner_radius_all(34)
	_roller_style.set_border_width_all(4)
	_roller_style.border_color = Color(1.0, 0.42, 0.42, 0.9)
	_roller_style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	_roller_style.shadow_size = 10
	_roller_style.shadow_offset = Vector2(0.0, 6.0)

	_barrier_style = StyleBoxFlat.new()
	_barrier_style.bg_color = Color(0.12, 0.10, 0.17, 0.92)
	_barrier_style.set_corner_radius_all(14)
	_barrier_style.set_border_width_all(4)
	_barrier_style.border_color = Color(1.0, 0.30, 0.34, 0.85)

	_pill_player_style = StyleBoxFlat.new()
	_pill_player_style.bg_color = Color(0.055, 0.048, 0.110, 0.92)
	_pill_player_style.set_corner_radius_all(26)
	_pill_player_style.set_border_width_all(3)
	_pill_player_style.border_color = Color(0.36, 0.78, 1.0, 0.85)
	_pill_player_style.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	_pill_player_style.shadow_size = 10
	_pill_player_style.shadow_offset = Vector2(0.0, 5.0)

	_pill_enemy_style = StyleBoxFlat.new()
	_pill_enemy_style.bg_color = Color(0.110, 0.035, 0.055, 0.94)
	_pill_enemy_style.set_corner_radius_all(26)
	_pill_enemy_style.set_border_width_all(3)
	_pill_enemy_style.border_color = Color(1.0, 0.36, 0.40, 0.90)
	_pill_enemy_style.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	_pill_enemy_style.shadow_size = 10
	_pill_enemy_style.shadow_offset = Vector2(0.0, 5.0)

	_bar_bg_style = StyleBoxFlat.new()
	_bar_bg_style.bg_color = Color(0.055, 0.048, 0.110, 0.92)
	_bar_bg_style.set_corner_radius_all(8)
	_bar_bg_style.set_border_width_all(2)
	_bar_bg_style.border_color = Color(1.0, 1.0, 1.0, 0.10)


func _make_gate_style(accent: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.040, 0.090, 0.90).lerp(accent, 0.16)
	style.set_corner_radius_all(18)
	style.set_border_width_all(4)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.95)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0.0, 6.0)
	return style


## Petit texte centré avec contour épais (toujours lisible sur la route).
func _center_text(
	text: String,
	rect: Rect2,
	font_size: int,
	color: Color,
	outline: int = 8
) -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	var baseline := rect.position.y + rect.size.y * 0.5 + float(font_size) * 0.36
	if outline > 0:
		draw_string_outline(font, Vector2(rect.position.x, baseline), text,
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, outline,
			Color(0.02, 0.015, 0.05, 0.95))
	draw_string(font, Vector2(rect.position.x, baseline), text,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, color)


## Ellipse pleine (Godot n'a que des cercles : on passe par un polygone).
func _draw_ellipse(center: Vector2, radius: Vector2, color: Color, segments: int = 20) -> void:
	var points := PackedVector2Array()
	for i in segments:
		var a := TAU * float(i) / float(segments)
		points.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(points, color)
