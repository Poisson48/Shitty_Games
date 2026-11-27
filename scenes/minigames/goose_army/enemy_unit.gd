class_name GooseEnemy
extends Node2D
## ============================================================================
##  GooseEnemy — les ennemis de la Goose Army 2.1.
## ============================================================================
##  Archétypes (tous dessinés en code, aucune texture, aucun emoji) :
##    - grognard : le blob de base, cornes rouges, PV 2, marche moyenne.
##    - coureur  : petit blob bleu élancé, rapide, PV 1, grandes jambes.
##    - brute    : gros blob violet blindé, lent, PV 5, plaques d'acier.
##    - bouclier : blob acier avec un GRAND BOUCLIER ; armure plate : chaque
##                 coup perd `armor` dégâts (min 1). Récompense le sniper.
##    - influeur : blob rose d'influenceur (ring light + téléphone) qui SOIGNE
##                 régulièrement les ennemis proches. À tuer en priorité.
##    - boss     : DIRECTEUR MARKETING, costume/cravate/lunettes, PV 25,
##                 très lent, gros score. Il peut se garer devant la palissade
##                 et pomper les cœurs tant qu'il est vivant (voir mini-jeu).
##
##  Cycle de vie :
##    setup()          -> règle le type, les PV, la vitesse, l'échelle
##    advance(delta)   -> avance vers le haut (appelé par le mini-jeu)
##    take_damage(n)   -> encaisse (armure), émet died() et joue la mort
##    heal(n)          -> soins reçus d'un influeur (plafonnés aux PV max)
##    play_leak()      -> joué quand un ennemi normal atteint la palissade
##    park()           -> boss : s'arrête devant la palissade (ne meurt pas)
##
##  Le mini-jeu orchestre le tick : l'unité ne se déplace pas toute seule.
## ============================================================================

signal died(enemy)         ## Tué pour de bon (2e mort du boss incluse).
signal leaked(enemy)       ## A atteint la palissade (vole un cœur).
signal phase_shift(enemy)  ## Boss : il « relance la campagne » (phase 2).

## Types d'ennemis reconnus par le mini-jeu.
const KIND_GROGNARD := &"grognard"
const KIND_COUREUR := &"coureur"
const KIND_BRUTE := &"brute"
const KIND_BOUCLIER := &"bouclier"
const KIND_INFLUEUR := &"influeur"
const KIND_BOSS := &"boss"

const BODY_RADIUS := 32.0
const HIT_FLASH_TIME := 0.16
const HEAL_FLASH_TIME := 0.30

## Type d'ennemi (une des constantes KIND_*).
var kind: StringName = KIND_GROGNARD
## Points de vie maximum.
var max_hp: int = 2
## Points de vie restants.
var hp: int = 2
## Vitesse de marche vers le haut, en pixels par seconde.
var march_speed: float = 62.0
## Multiplicateur visuel global.
var body_scale: float = 1.0
## Score gagné en tuant cet ennemi.
var score_value: int = 10
## Armure plate : réduit chaque coup de N dégâts (minimum 1 dégât infligé).
var armor: int = 0
## Ralentissement (Mitrailleuse SUPPRESSION) : vitesse x slow_factor si > 0.
var slow_timer: float = 0.0
var slow_factor: float = 1.0
## Couleur principale du corps.
var tint: Color = Color(0.89, 0.24, 0.33)
## Couleur secondaire (cornes, pattes, détails sombres).
var horn: Color = Color(0.55, 0.11, 0.17)
## Vrai tant que l'ennemi peut être ciblé et blessé.
var alive: bool = true
## Boss garé devant la palissade : plus de déplacement, mais toujours vivant.
var parked: bool = false
## Vrai pour le mini-boss (barre de vie dédiée côté mini-jeu).
var is_boss: bool = false
## Boss : autorisé à passer en phase 2 (relance) au lieu de mourir.
var can_phase_shift: bool = false
## Boss : la phase 2 a-t-elle été déclenchée (aura rose, vitesse accrue) ?
var phase2: bool = false
## Élite du mode sans-fin : plus résistante, plus de récompenses, couronne.
var elite: bool = false
## Compte à rebours du soin de l'influeur (géré par le mini-jeu).
var support_timer: float = 0.0

var _walk_time: float = 0.0
var _bob_seed: float = 0.0
var _hit_flash: float = 0.0
var _heal_flash: float = 0.0


func _ready() -> void:
	# Pop d'apparition : petit => taille de l'archétype.
	scale = Vector2(body_scale * 0.22, body_scale * 0.22)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(body_scale, body_scale), 0.26) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Configure l'ennemi avant de l'ajouter à la scène.
func setup(
	p_kind: StringName,
	p_hp: int,
	p_speed: float,
	p_scale: float,
	p_tint: Color,
	p_horn: Color,
	p_score: int
) -> void:
	kind = p_kind
	is_boss = kind == KIND_BOSS
	max_hp = maxi(1, p_hp)
	hp = max_hp
	march_speed = p_speed
	body_scale = p_scale
	tint = p_tint
	horn = p_horn
	score_value = p_score
	armor = 0
	support_timer = 2.8 if kind == KIND_INFLUEUR else 0.0
	_walk_time = 0.0
	_bob_seed = randf() * TAU
	alive = true
	parked = false
	queue_redraw()


## Avance vers la palissade et anime la marche. Appelé chaque frame.
func advance(delta: float) -> void:
	if not alive:
		return

	_walk_time += delta

	if slow_timer > 0.0:
		slow_timer = maxf(0.0, slow_timer - delta)
		if slow_timer <= 0.0:
			slow_factor = 1.0

	if not parked:
		var speed_mult := slow_factor if slow_timer > 0.0 else 1.0
		position.y -= march_speed * speed_mult * delta

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
	if _heal_flash > 0.0:
		_heal_flash = maxf(0.0, _heal_flash - delta)

	queue_redraw()


## Applique un ralentissement (Mitrailleuse SUPPRESSION).
func apply_slow(factor: float, duration: float) -> void:
	slow_factor = clampf(factor, 0.35, 1.0)
	slow_timer = maxf(slow_timer, duration)
	queue_redraw()


## Le boss s'arrête devant la palissade et continue à faire les poches du village.
func park(stop_y: float) -> void:
	parked = true
	position.y = stop_y
	queue_redraw()


## Encaisse des dégâts. L'armure plate réduit chaque coup (minimum 1 dégât),
## sauf si ignore_armor (Sniper EXÉCUTEUR). Retourne true si mort définitive.
func take_damage(amount: int, ignore_armor: bool = false) -> bool:
	if not alive:
		return false

	var effective := maxi(1, amount if ignore_armor else amount - armor)
	hp = maxi(0, hp - effective)
	_hit_flash = HIT_FLASH_TIME
	queue_redraw()

	if hp > 0:
		return false

	# Boss phase 2 : à 0 PV la première fois, il « relance la campagne »
	# (revient à 50 % de ses PV). Ce n'est PAS une mort.
	if is_boss and can_phase_shift and not phase2:
		phase2 = true
		hp = maxi(1, int(ceil(float(max_hp) * 0.5)))
		alive = true
		queue_redraw()
		phase_shift.emit(self)
		return false

	alive = false
	_begin_death()
	died.emit(self)
	return true


## Reçoit des soins d'un influeur. Retourne le nombre de PV réellement rendus.
func heal(amount: int) -> int:
	if not alive or amount <= 0 or hp >= max_hp:
		return 0
	var before := hp
	hp = mini(max_hp, hp + amount)
	_heal_flash = HEAL_FLASH_TIME
	queue_redraw()
	return hp - before


## L'ennemi normal a atteint la palissade : il s'écrase en volant un cœur.
func play_leak() -> void:
	if not alive:
		return
	alive = false

	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "scale", scale * Vector2(0.55, 0.32), 0.28) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "modulate", Color(1.0, 0.30, 0.30, 0.0), 0.32)
	tween.chain().tween_callback(queue_free)


func _begin_death() -> void:
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "scale", scale * Vector2(1.6, 0.18), 0.22) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "modulate:a", 0.0, 0.30).set_delay(0.03)
	tween.chain().tween_callback(queue_free)


# ============================================================================
#  DESSIN — dispatch par archétype, 100 % code
# ============================================================================
func _draw() -> void:
	var bob := sin(_walk_time * 6.5 + _bob_seed) * 3.0
	var swing := sin(_walk_time * 11.0 + _bob_seed) * 9.0
	var flash := clampf(_hit_flash / HIT_FLASH_TIME, 0.0, 1.0)

	match kind:
		KIND_COUREUR:
			_draw_coureur(bob, swing, flash)
		KIND_BRUTE:
			_draw_brute(bob, swing, flash)
		KIND_BOUCLIER:
			_draw_bouclier(bob, swing, flash)
		KIND_INFLUEUR:
			_draw_influeur(bob, swing, flash)
		KIND_BOSS:
			_draw_boss(bob, flash)
		_:
			_draw_grognard(bob, swing, flash)

	# Effet visuel de ralentissement (SUPPRESSION) : anneau cyan + flocon.
	if slow_timer > 0.0:
		var ring := Color(0.55, 0.90, 1.0, 0.55 + 0.20 * sin(_walk_time * 14.0))
		draw_arc(Vector2(0.0, bob), BODY_RADIUS + 16.0, 0.0, TAU, 32, ring, 3.0, true)
		for k in 6:
			var angle := TAU * float(k) / 6.0 + _walk_time * 1.4
			var p := Vector2(0.0, bob) + Vector2(cos(angle), sin(angle)) * (BODY_RADIUS + 24.0)
			draw_line(p, p + Vector2(cos(angle), sin(angle)) * 6.0, ring, 2.0)

	# Élite du sans-fin : aura dorée + couronne.
	if elite:
		var gold := Color(1.0, 0.84, 0.30, 0.55 + 0.25 * sin(_walk_time * 6.0))
		draw_circle(Vector2(0.0, bob), BODY_RADIUS + 26.0, Color(1.0, 0.84, 0.30, 0.05))
		draw_arc(Vector2(0.0, bob), BODY_RADIUS + 26.0, 0.0, TAU, 36, gold, 3.0, true)
		var crown_y := bob - BODY_RADIUS - 66.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(-16.0, crown_y + 12.0),
			Vector2(-16.0, crown_y),
			Vector2(-8.0, crown_y + 8.0),
			Vector2(0.0, crown_y - 4.0),
			Vector2(8.0, crown_y + 8.0),
			Vector2(16.0, crown_y),
			Vector2(16.0, crown_y + 12.0),
		]), gold)
		draw_line(Vector2(-16.0, crown_y + 12.0), Vector2(16.0, crown_y + 12.0),
			Color(0.55, 0.38, 0.10), 2.0)


## Gros garde de base : blob à cornes (design d'origine).
func _draw_grognard(bob: float, swing: float, flash: float) -> void:
	var center := Vector2(0.0, bob)

	draw_circle(Vector2(0.0, 44.0), BODY_RADIUS * 0.95, Color(0.0, 0.0, 0.0, 0.30))

	var leg_color := horn.darkened(0.25)
	draw_line(Vector2(-13.0, 18.0), Vector2(-13.0 - swing, 46.0), leg_color, 8.0)
	draw_line(Vector2(13.0, 18.0), Vector2(13.0 + swing, 46.0), leg_color, 8.0)
	draw_circle(Vector2(-13.0 - swing, 46.0), 5.0, leg_color)
	draw_circle(Vector2(13.0 + swing, 46.0), 5.0, leg_color)

	draw_circle(center, BODY_RADIUS, tint.darkened(0.20))
	draw_circle(center + Vector2(-BODY_RADIUS * 0.30, -BODY_RADIUS * 0.16), BODY_RADIUS * 0.80, tint)
	draw_circle(center + Vector2(BODY_RADIUS * 0.32, BODY_RADIUS * 0.22), BODY_RADIUS * 0.62, tint.darkened(0.10))

	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-25.0, -20.0),
		center + Vector2(-36.0, -60.0),
		center + Vector2(-7.0, -28.0),
	]), horn)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(25.0, -20.0),
		center + Vector2(36.0, -60.0),
		center + Vector2(7.0, -28.0),
	]), horn)

	_draw_face(center, 9.0, Color(0.08, 0.05, 0.12))
	_draw_hp_pips(center.y - BODY_RADIUS)

	if flash > 0.0:
		draw_circle(center, BODY_RADIUS + 2.0, Color(1.0, 1.0, 1.0, flash * 0.65))


## Coureur : blob bleu fuselé, très rapide, une seule ligne de vie.
func _draw_coureur(bob: float, swing: float, flash: float) -> void:
	var center := Vector2(0.0, bob - 2.0)

	draw_circle(Vector2(0.0, 34.0), 20.0, Color(0.0, 0.0, 0.0, 0.28))

	# Lignes de vitesse derrière lui (il file vers le haut).
	draw_line(Vector2(-16.0, 30.0), Vector2(-16.0, 56.0), Color(0.55, 0.85, 1.0, 0.20), 4.0)
	draw_line(Vector2(0.0, 34.0), Vector2(0.0, 66.0), Color(0.55, 0.85, 1.0, 0.14), 4.0)
	draw_line(Vector2(14.0, 28.0), Vector2(14.0, 50.0), Color(0.55, 0.85, 1.0, 0.20), 4.0)

	# Jambes très décollées.
	var leg_color := horn.darkened(0.20)
	draw_line(Vector2(-10.0, 14.0), Vector2(-18.0 - swing, 40.0), leg_color, 7.0)
	draw_line(Vector2(10.0, 14.0), Vector2(18.0 + swing, 40.0), leg_color, 7.0)

	# Corps ovale (plus haut que large).
	draw_circle(center, 24.0, tint.darkened(0.18))
	draw_circle(center + Vector2(0.0, -8.0), 19.0, tint)
	draw_circle(center + Vector2(0.0, -14.0), 12.0, tint.lightened(0.10))

	# Visière unique et œil déterminé.
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-17.0, -16.0),
		center + Vector2(17.0, -16.0),
		center + Vector2(11.0, -5.0),
		center + Vector2(-11.0, -5.0),
	]), Color(0.05, 0.10, 0.18))
	draw_circle(center + Vector2(4.0, -11.0), 4.0, Color(0.60, 1.0, 1.0))
	# Petite queue d'antenne.
	draw_line(center + Vector2(0.0, -24.0), center + Vector2(6.0, -36.0), horn, 3.0)
	draw_circle(center + Vector2(6.0, -37.0), 3.5, Color(0.60, 1.0, 1.0))

	_draw_hp_pips(center.y - 30.0)

	if flash > 0.0:
		draw_circle(center, 28.0, Color(1.0, 1.0, 1.0, flash * 0.65))


## Brute : gros blob violet blindé, très lent mais très solide.
func _draw_brute(bob: float, swing: float, flash: float) -> void:
	var center := Vector2(0.0, bob)
	var radius := 44.0

	draw_circle(Vector2(0.0, 52.0), radius * 0.95, Color(0.0, 0.0, 0.0, 0.34))

	# Jambes épaisses.
	var leg_color := horn.darkened(0.30)
	draw_line(Vector2(-18.0, 24.0), Vector2(-18.0 - swing * 0.6, 58.0), leg_color, 14.0)
	draw_line(Vector2(18.0, 24.0), Vector2(18.0 + swing * 0.6, 58.0), leg_color, 14.0)
	draw_circle(Vector2(-18.0 - swing * 0.6, 58.0), 9.0, leg_color)
	draw_circle(Vector2(18.0 + swing * 0.6, 58.0), 9.0, leg_color)

	# Corps massif.
	draw_circle(center, radius, tint.darkened(0.22))
	draw_circle(center + Vector2(-radius * 0.30, -radius * 0.18), radius * 0.82, tint)
	draw_circle(center + Vector2(radius * 0.32, radius * 0.20), radius * 0.66, tint.darkened(0.12))

	# Plaques d'acier sur les épaules et le ventre.
	var plate := Color(0.20, 0.18, 0.26)
	var plate_light := Color(0.36, 0.33, 0.44)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-radius * 0.72, -radius * 0.10),
		center + Vector2(-radius * 0.40, -radius * 0.62),
		center + Vector2(-radius * 0.04, -radius * 0.34),
		center + Vector2(-radius * 0.30, radius * 0.02),
	]), plate)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(radius * 0.72, -radius * 0.10),
		center + Vector2(radius * 0.40, -radius * 0.62),
		center + Vector2(radius * 0.04, -radius * 0.34),
		center + Vector2(radius * 0.30, radius * 0.02),
	]), plate)
	draw_rect(Rect2(center + Vector2(-14.0, 18.0), Vector2(28.0, 12.0)), plate_light)
	# Rivets.
	for i in 3:
		draw_circle(center + Vector2(-22.0 + float(i) * 22.0, 24.0), 3.0, plate_light)

	# Grande corne frontale + petites cornes.
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-12.0, -radius * 0.90),
		center + Vector2(0.0, -radius * 1.60),
		center + Vector2(12.0, -radius * 0.90),
	]), horn)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-radius * 0.66, -radius * 0.52),
		center + Vector2(-radius * 0.92, -radius * 1.00),
		center + Vector2(-radius * 0.34, -radius * 0.70),
	]), horn)

	# Petits yeux méchants.
	_draw_face(center + Vector2(0.0, -8.0), 8.0, Color(1.0, 0.92, 0.55))
	# Mâchoire carrée.
	draw_rect(Rect2(center + Vector2(-18.0, 22.0), Vector2(36.0, 8.0)), Color(0.10, 0.05, 0.12))

	_draw_hp_pips(center.y - radius - 34.0)

	if flash > 0.0:
		draw_circle(center, radius + 3.0, Color(1.0, 1.0, 1.0, flash * 0.60))


## Bouclier : blob acier massif protégé par un GRAND bouclier (armure plate).
func _draw_bouclier(bob: float, swing: float, flash: float) -> void:
	var center := Vector2(0.0, bob)
	draw_circle(Vector2(0.0, 44.0), BODY_RADIUS, Color(0.0, 0.0, 0.0, 0.32))

	# Jambes épaisses.
	var leg_color := horn.darkened(0.30)
	draw_line(Vector2(-14.0, 18.0), Vector2(-14.0 - swing * 0.6, 46.0), leg_color, 10.0)
	draw_line(Vector2(14.0, 18.0), Vector2(14.0 + swing * 0.6, 46.0), leg_color, 10.0)

	# Corps métallique.
	draw_circle(center, BODY_RADIUS, tint.darkened(0.22))
	draw_circle(center + Vector2(-10.0, -6.0), 26.0, tint)
	draw_circle(center + Vector2(12.0, 8.0), 20.0, tint.darkened(0.12))
	# Petit casque à visière.
	draw_circle(center + Vector2(0.0, -30.0), 12.0, Color(0.40, 0.44, 0.50))
	draw_rect(Rect2(center + Vector2(-11.0, -33.0), Vector2(22.0, 5.0)), Color(0.06, 0.06, 0.09))

	# Le grand bouclier, tenu vers le haut (côté village).
	var shield_center := center + Vector2(0.0, -66.0)
	var shield_dark := Color(0.22, 0.27, 0.34)
	var shield_light := Color(0.58, 0.66, 0.76)
	draw_colored_polygon(PackedVector2Array([
		shield_center + Vector2(0.0, -34.0),
		shield_center + Vector2(38.0, -20.0),
		shield_center + Vector2(30.0, 16.0),
		shield_center + Vector2(0.0, 30.0),
		shield_center + Vector2(-30.0, 16.0),
		shield_center + Vector2(-38.0, -20.0),
	]), shield_dark)
	draw_colored_polygon(PackedVector2Array([
		shield_center + Vector2(0.0, -27.0),
		shield_center + Vector2(30.0, -15.0),
		shield_center + Vector2(23.0, 12.0),
		shield_center + Vector2(0.0, 23.0),
		shield_center + Vector2(-23.0, 12.0),
		shield_center + Vector2(-30.0, -15.0),
	]), shield_light)
	# Rivets + blason.
	for i in 3:
		var rivet_x := -18.0 + float(i) * 18.0
		draw_circle(shield_center + Vector2(rivet_x, -8.0), 3.0, shield_dark)
	draw_line(shield_center + Vector2(0.0, -20.0), shield_center + Vector2(0.0, 18.0),
		Color(0.30, 0.36, 0.46), 4.0)
	draw_line(shield_center + Vector2(-12.0, 0.0), shield_center + Vector2(12.0, 0.0),
		Color(0.30, 0.36, 0.46), 4.0)

	_draw_hp_pips(center.y - BODY_RADIUS - 54.0)

	if flash > 0.0:
		draw_circle(center, BODY_RADIUS + 3.0, Color(1.0, 1.0, 1.0, flash * 0.55))


## Influeur : blob rose avec ring light, téléphone et cœurs qui soignent.
func _draw_influeur(bob: float, swing: float, flash: float) -> void:
	var center := Vector2(0.0, bob)
	var pulse := 0.5 + 0.5 * sin(_walk_time * 3.2)

	# Aura de soin visible.
	draw_circle(center + Vector2(0.0, -8.0), 66.0 + pulse * 8.0,
		Color(0.98, 0.40, 0.70, 0.05))
	draw_arc(center + Vector2(0.0, -8.0), 58.0 + pulse * 6.0, 0.0, TAU, 44,
		Color(0.98, 0.45, 0.75, 0.20), 2.0, true)
	draw_circle(Vector2(0.0, 40.0), 24.0, Color(0.0, 0.0, 0.0, 0.28))

	# Jambes fines.
	var leg_color := horn.darkened(0.25)
	draw_line(Vector2(-9.0, 16.0), Vector2(-12.0 - swing * 0.5, 40.0), leg_color, 7.0)
	draw_line(Vector2(9.0, 16.0), Vector2(12.0 + swing * 0.5, 40.0), leg_color, 7.0)

	# Ring light derrière la tête.
	draw_circle(center + Vector2(4.0, -44.0), 17.0, Color(1.0, 0.86, 0.42, 0.90))
	draw_circle(center + Vector2(4.0, -44.0), 12.0, Color(1.0, 0.95, 0.70))

	# Corps.
	draw_circle(center, 27.0, tint.darkened(0.22))
	draw_circle(center + Vector2(-6.0, -6.0), 23.0, tint)
	draw_circle(center + Vector2(8.0, 6.0), 17.0, tint.darkened(0.10))

	# Téléphone brandi.
	draw_rect(Rect2(center + Vector2(16.0, -8.0), Vector2(13.0, 21.0)), Color(0.07, 0.06, 0.11))
	draw_rect(Rect2(center + Vector2(18.0, -5.0), Vector2(9.0, 14.0)), Color(0.65, 0.95, 1.0, 0.9))

	# Visage : grands yeux + sourire commercial.
	var eye_y := center.y - 8.0
	draw_circle(Vector2(-10.0, eye_y), 7.0, Color(0.97, 0.95, 0.99))
	draw_circle(Vector2(10.0, eye_y), 7.0, Color(0.97, 0.95, 0.99))
	draw_circle(Vector2(-10.0, eye_y), 3.2, Color(0.08, 0.05, 0.12))
	draw_circle(Vector2(10.0, eye_y), 3.2, Color(0.08, 0.05, 0.12))
	draw_line(Vector2(-9.0, center.y + 8.0), Vector2(0.0, center.y + 13.0),
		Color(0.30, 0.06, 0.12), 3.0)
	draw_line(Vector2(0.0, center.y + 13.0), Vector2(9.0, center.y + 8.0),
		Color(0.30, 0.06, 0.12), 3.0)

	# Petits cœurs flottants au-dessus.
	_draw_small_heart(center + Vector2(-30.0, -52.0 - pulse * 4.0), 9.0)
	_draw_small_heart(center + Vector2(30.0, -58.0 + pulse * 3.0), 7.0)

	# Barre de PV spéciale "soigneur" : pips roses au-dessus.
	_draw_hp_pips(center.y - BODY_RADIUS - 42.0)

	if flash > 0.0:
		draw_circle(center, BODY_RADIUS + 4.0, Color(1.0, 1.0, 1.0, flash * 0.50))


## Petit cœur décoratif (utilisé par l'influeur).
func _draw_small_heart(at: Vector2, s: float) -> void:
	var color := Color(1.0, 0.45, 0.68, 0.85)
	draw_circle(at + Vector2(-s * 0.30, -s * 0.10), s * 0.34, color)
	draw_circle(at + Vector2(s * 0.30, -s * 0.10), s * 0.34, color)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-s * 0.60, 0.0),
		at + Vector2(s * 0.60, 0.0),
		at + Vector2(0.0, s * 0.78),
	]), color)


## DIRECTEUR MARKETING : costume, cravate, lunettes, mégaphone. Le vrai boss.
func _draw_boss(bob: float, flash: float) -> void:
	var center := Vector2(0.0, bob)

	# Aura rouge de patron mécontent (rose/violette en phase 2 « relance »).
	var pulse := 0.5 + 0.5 * sin(_walk_time * 3.0)
	if phase2:
		var angry := 0.5 + 0.5 * sin(_walk_time * 8.0)
		draw_circle(center + Vector2(0.0, -20.0), 112.0 + angry * 8.0,
			Color(1.0, 0.20, 0.60, 0.10 + 0.05 * angry))
		draw_arc(center + Vector2(0.0, -20.0), 104.0 + angry * 6.0, 0.0, TAU, 48,
			Color(1.0, 0.35, 0.75, 0.35), 3.0, true)
	else:
		draw_circle(center + Vector2(0.0, -20.0), 96.0, Color(1.0, 0.20, 0.26, 0.05 + 0.03 * pulse))
	draw_circle(Vector2(0.0, 96.0), 66.0, Color(0.0, 0.0, 0.0, 0.34))

	# Jambes de costume.
	draw_line(Vector2(-18.0, 42.0), Vector2(-18.0, 92.0), Color(0.09, 0.10, 0.16), 18.0)
	draw_line(Vector2(18.0, 42.0), Vector2(18.0, 92.0), Color(0.09, 0.10, 0.16), 18.0)
	draw_circle(Vector2(-18.0, 94.0), 9.0, Color(0.03, 0.03, 0.05))
	draw_circle(Vector2(18.0, 94.0), 9.0, Color(0.03, 0.03, 0.05))

	# Veste (corps large).
	draw_circle(center + Vector2(0.0, 6.0), 52.0, Color(0.12, 0.14, 0.22))
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-52.0, 4.0),
		center + Vector2(0.0, -28.0),
		center + Vector2(52.0, 4.0),
		center + Vector2(36.0, 54.0),
		center + Vector2(-36.0, 54.0),
	]), Color(0.12, 0.14, 0.22))

	# Chemise blanche + cravate rouge.
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-22.0, -24.0),
		center + Vector2(22.0, -24.0),
		center + Vector2(10.0, 30.0),
		center + Vector2(-10.0, 30.0),
	]), Color(0.92, 0.92, 0.96))
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-8.0, -22.0),
		center + Vector2(8.0, -22.0),
		center + Vector2(5.0, 16.0),
		center + Vector2(-5.0, 16.0),
	]), Color(0.86, 0.16, 0.22))
	# Revers de veste.
	draw_line(center + Vector2(-22.0, -24.0), center + Vector2(-16.0, 34.0), Color(0.06, 0.07, 0.12), 4.0)
	draw_line(center + Vector2(22.0, -24.0), center + Vector2(16.0, 34.0), Color(0.06, 0.07, 0.12), 4.0)

	# Bras + poings.
	draw_line(center + Vector2(-46.0, -2.0), center + Vector2(-62.0, 30.0), Color(0.12, 0.14, 0.22), 16.0)
	draw_line(center + Vector2(46.0, -2.0), center + Vector2(62.0, 30.0), Color(0.12, 0.14, 0.22), 16.0)
	draw_circle(center + Vector2(-64.0, 34.0), 10.0, Color(0.80, 0.64, 0.50))
	draw_circle(center + Vector2(64.0, 34.0), 10.0, Color(0.80, 0.64, 0.50))

	# Tête.
	var head := center + Vector2(0.0, -60.0)
	draw_circle(head, 28.0, Color(0.85, 0.68, 0.54))
	# Cheveux gominés.
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(-28.0, -4.0),
		head + Vector2(-18.0, -28.0),
		head + Vector2(0.0, -34.0),
		head + Vector2(20.0, -28.0),
		head + Vector2(28.0, -6.0),
		head + Vector2(14.0, -16.0),
		head + Vector2(-14.0, -16.0),
	]), Color(0.07, 0.07, 0.10))
	# Lunettes noires.
	draw_rect(Rect2(head + Vector2(-24.0, -10.0), Vector2(48.0, 13.0)), Color(0.02, 0.02, 0.04))
	draw_line(head + Vector2(-24.0, -4.0), head + Vector2(-32.0, -6.0), Color(0.02, 0.02, 0.04), 3.0)
	draw_line(head + Vector2(24.0, -4.0), head + Vector2(32.0, -6.0), Color(0.02, 0.02, 0.04), 3.0)
	# Sourcils fâchés + bouche mécontente.
	draw_line(head + Vector2(-20.0, -18.0), head + Vector2(-4.0, -13.0), Color(0.10, 0.06, 0.05), 4.0)
	draw_line(head + Vector2(20.0, -18.0), head + Vector2(4.0, -13.0), Color(0.10, 0.06, 0.05), 4.0)
	draw_line(head + Vector2(-10.0, 12.0), head + Vector2(10.0, 14.0), Color(0.35, 0.12, 0.12), 4.0)

	# Mégaphone dans la main droite.
	var mega := center + Vector2(70.0, 8.0)
	draw_colored_polygon(PackedVector2Array([
		mega + Vector2(0.0, -10.0),
		mega + Vector2(26.0, -26.0),
		mega + Vector2(26.0, 18.0),
		mega + Vector2(0.0, 4.0),
	]), Color(0.85, 0.30, 0.20))
	draw_circle(mega + Vector2(0.0, -3.0), 9.0, Color(0.95, 0.45, 0.20))
	# Ondes du mégaphone.
	var wave := 0.5 + 0.5 * sin(_walk_time * 8.0)
	draw_arc(mega + Vector2(30.0, -4.0), 14.0 + wave * 6.0, -0.7, 0.7, 12,
		Color(1.0, 0.55, 0.30, 0.55 - wave * 0.3), 3.0)

	# Phase 2 : lunettes qui flambent (campagne relancée).
	if phase2:
		var glow := 0.5 + 0.5 * sin(_walk_time * 10.0)
		draw_rect(Rect2(center + Vector2(-25.0, -71.0), Vector2(50.0, 14.0)),
			Color(1.0, 0.15, 0.55, 0.35 + 0.25 * glow))
		draw_circle(center + Vector2(0.0, -64.0), 4.0, Color(1.0, 0.35, 0.75, 0.9))

	# Flash de dégâts.
	if flash > 0.0:
		draw_circle(center, 82.0, Color(1.0, 1.0, 1.0, flash * 0.45))


## Yeux + pupilles communes aux blobs.
func _draw_face(center: Vector2, eye_radius: float, pupil_color: Color) -> void:
	var eye_y := center.y - 5.0
	draw_circle(Vector2(-11.0, eye_y), eye_radius, Color(0.97, 0.95, 0.99))
	draw_circle(Vector2(11.0, eye_y), eye_radius, Color(0.97, 0.95, 0.99))
	var pupil := eye_radius * 0.5
	draw_circle(Vector2(-11.0, eye_y - 2.0), pupil, pupil_color)
	draw_circle(Vector2(11.0, eye_y - 2.0), pupil, pupil_color)
	# Sourcils fâchés.
	var brow := Color(0.10, 0.04, 0.08)
	draw_line(
		Vector2(-11.0 - eye_radius * 1.1, eye_y - eye_radius * 1.4),
		Vector2(-11.0 + eye_radius * 0.7, eye_y - eye_radius * 0.8),
		brow, 4.0
	)
	draw_line(
		Vector2(11.0 + eye_radius * 1.1, eye_y - eye_radius * 1.4),
		Vector2(11.0 - eye_radius * 0.7, eye_y - eye_radius * 0.8),
		brow, 4.0
	)


## Points de vie affichés au-dessus de l'ennemi (pas pour le boss).
func _draw_hp_pips(pip_y: float) -> void:
	var start_x := -float(max_hp - 1) * 7.0
	for i in max_hp:
		var pip_pos := Vector2(start_x + float(i) * 14.0, pip_y)
		var pip_color := ShittyStyle.PINK if i < hp else Color(0.30, 0.26, 0.38)
		draw_circle(pip_pos, 4.5, pip_color)
