class_name GooseTower
extends Node2D
## ============================================================================
##  GooseTower — une oie PERMANENTE postée sur une perche de la palissade.
## ============================================================================
##  Tower defense : l'oie reste sur sa perche et tire automatiquement sur les
##  ennemis à portée (le mini-jeu choisit la cible et gère les balles).
##
##  4 types achetés avec de l'or, tous dessinés en code (aucune texture) :
##    - recrue      : fusil simple, pas chère, tout-terrain.
##    - mitrailleuse: bandana rouge, double canon, cadence très rapide.
##    - sniper      : capuche verte, long fusil + lunette, gros dégâts, portée
##                    énorme, laser de visée.
##    - bombe       : casque orange, bombe incendiaire, dégâts de zone.
##
##  Le mini-jeu règle range_radius / damage / fire_interval à chaque
##  amélioration, appelle advance(delta), set_aim(target) et mark_fired().
## ============================================================================

const TYPE_RECRUE := &"recrue"
const TYPE_MITRAILLEUSE := &"mitrailleuse"
const TYPE_SNIPER := &"sniper"
const TYPE_BOMBE := &"bombe"

const BODY_WHITE := Color(0.97, 0.97, 1.0)
const BODY_SHADE := Color(0.80, 0.80, 0.88)
const BEAK_ORANGE := Color(1.0, 0.62, 0.15)
const EYE_INK := Color(0.07, 0.04, 0.10)
const GUN_METAL := Color(0.13, 0.12, 0.16)
const GOLD := Color(1.0, 0.82, 0.40)

## Identifiant de type (une des constantes TYPE_*).
var tower_id: StringName = TYPE_RECRUE
## Niveau 1 à 3 (améliorable en payant).
var level: int = 1
## Portée de tir en pixels.
var range_radius: float = 270.0
## Dégâts par balle.
var damage: int = 1
## Intervalle entre deux tirs (s).
var fire_interval: float = 0.85
## Rayon de dégâts de zone (0 = tir simple).
var splash_radius: float = 0.0
## Couleur d'accent du type.
var accent: Color = GOLD
## Or total investi (placement + améliorations) pour le remboursement.
var invested: int = 0

var _cooldown: float = 0.0
var _muzzle_time: float = 0.0
var _recoil: float = 0.0
var _age: float = 0.0
var _facing: float = 1.0
var _aim_target: Node2D = null


## Configure le type et le niveau d'une nouvelle oie.
func setup(p_tower_id: StringName, p_level: int) -> void:
	tower_id = p_tower_id
	level = p_level
	_age = randf() * 10.0
	queue_redraw()


## Fait vivre l'oie (recharge, flash, recul). Appelé chaque frame.
func advance(delta: float) -> void:
	_age += delta
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)
	if _muzzle_time > 0.0:
		_muzzle_time = maxf(0.0, _muzzle_time - delta)
	if _recoil > 0.0:
		_recoil = maxf(0.0, _recoil - delta * 5.0)
	queue_redraw()


## Vrai si l'oie peut tirer maintenant.
func can_fire() -> bool:
	return _cooldown <= 0.0


## Mémorise l'ennemi visé (pour le laser du sniper et l'orientation).
func set_aim(target: Node2D) -> void:
	_aim_target = target
	if target != null and is_instance_valid(target):
		_facing = -1.0 if target.position.x < position.x else 1.0


## Déclenche le tir : temps de recharge, flash de canon, petit recul.
func mark_fired(target_position: Vector2) -> void:
	_cooldown = fire_interval
	_muzzle_time = 0.10
	_recoil = 1.0
	set_aim(null)
	_facing = -1.0 if target_position.x < position.x else 1.0
	queue_redraw()


## Position du bout du canon (repère local du mini-jeu, sert aux balles).
func get_muzzle_position() -> Vector2:
	return position + Vector2(26.0 * _facing, -18.0)


# ============================================================================
#  DESSIN
# ============================================================================
func _draw() -> void:
	var bob := sin(_age * 2.2) * 1.5
	var recoil := -5.0 * _recoil

	# Ombre sur la perche.
	draw_circle(Vector2(0.0, 24.0), 18.0, Color(0.0, 0.0, 0.0, 0.22))

	# Laser de visée du sniper (tracé fin vers la cible).
	if tower_id == TYPE_SNIPER and _aim_target != null and is_instance_valid(_aim_target):
		var to_target := _aim_target.position - position
		var pulse := 0.25 + 0.15 * sin(_age * 12.0)
		draw_line(Vector2(26.0 * _facing, -18.0), to_target,
			Color(0.60, 0.95, 1.0, pulse), 1.5)
		draw_circle(to_target, 4.0, Color(0.60, 0.95, 1.0, pulse + 0.2))

	draw_set_transform(Vector2(recoil, bob), 0.0, Vector2(_facing, 1.0))

	match tower_id:
		TYPE_MITRAILLEUSE:
			_draw_mitrailleuse()
		TYPE_SNIPER:
			_draw_sniper()
		TYPE_BOMBE:
			_draw_bombe()
		_:
			_draw_recrue()

	# Points de niveau au-dessus de la tête (1 à 3).
	for i in 3:
		var pip_color := GOLD if i < level else Color(0.28, 0.24, 0.34)
		draw_circle(Vector2(-10.0 + float(i) * 10.0, -58.0), 3.5, pip_color)

	# Spécialisation niveau 3 : chevrons dorés + signe distinctif du type.
	if level >= 3:
		_draw_spec_badge()

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Insigne de spécialisation (niveau 3) : chevrons + petit glyphe de rôle.
func _draw_spec_badge() -> void:
	var gold := Color(1.0, 0.86, 0.42)
	var pulse := 0.5 + 0.5 * sin(_age * 5.0)
	# Chevrons de sergent (tous les types).
	for i in 3:
		var y := -70.0 - float(i) * 6.0
		draw_line(Vector2(-8.0, y), Vector2(0.0, y - 5.0), gold, 2.5)
		draw_line(Vector2(0.0, y - 5.0), Vector2(8.0, y), gold, 2.5)

	match tower_id:
		TYPE_RECRUE:
			# SERGENT : petite aura de commandement (points dorés autour).
			for i in 4:
				var angle := TAU * float(i) / 4.0 + _age * 2.0
				draw_circle(Vector2(cos(angle), sin(angle)) * 30.0 + Vector2(0.0, -40.0),
					2.5, Color(1.0, 0.86, 0.42, 0.5 + 0.3 * pulse))
		TYPE_MITRAILLEUSE:
			# SUPPRESSION : souffle de canon + flocon bleu.
			draw_circle(Vector2(34.0, -8.0), 4.0 + 2.0 * pulse, Color(0.55, 0.90, 1.0, 0.35))
			for k in 4:
				var a := TAU * float(k) / 4.0
				draw_line(Vector2(34.0, -8.0) + Vector2(cos(a), sin(a)) * 5.0,
					Vector2(34.0, -8.0) + Vector2(cos(a), sin(a)) * 9.0,
					Color(0.65, 0.95, 1.0, 0.85), 1.5)
		TYPE_SNIPER:
			# EXÉCUTEUR : réticule au-dessus de la lunette.
			var reticle := Vector2(8.0, -52.0)
			draw_arc(reticle, 7.0, 0.0, TAU, 20, Color(1.0, 0.36, 0.40, 0.9), 1.5, true)
			draw_line(reticle + Vector2(-10.0, 0.0), reticle + Vector2(-4.0, 0.0),
				Color(1.0, 0.36, 0.40, 0.9), 1.5)
			draw_line(reticle + Vector2(4.0, 0.0), reticle + Vector2(10.0, 0.0),
				Color(1.0, 0.36, 0.40, 0.9), 1.5)
		TYPE_BOMBE:
			# NAPALM : flamme au-dessus de la bombe.
			var flame := Vector2(-12.0, -50.0)
			draw_colored_polygon(PackedVector2Array([
				flame + Vector2(-6.0, 8.0),
				flame + Vector2(0.0, -10.0 - 4.0 * pulse),
				flame + Vector2(6.0, 8.0),
			]), Color(1.0, 0.55, 0.15, 0.9))
			draw_colored_polygon(PackedVector2Array([
				flame + Vector2(-3.0, 7.0),
				flame + Vector2(0.0, -4.0),
				flame + Vector2(3.0, 7.0),
			]), Color(1.0, 0.90, 0.45, 0.95))


## Base commune : pattes, corps blanc, cou, tête, bec, casque, œil.
func _draw_goose_base(helmet_color: Color) -> void:
	# Pattes.
	draw_line(Vector2(-6.0, 8.0), Vector2(-8.0, 19.0), BEAK_ORANGE, 4.0)
	draw_line(Vector2(6.0, 8.0), Vector2(8.0, 19.0), BEAK_ORANGE, 4.0)

	# Corps + aile + queue.
	draw_circle(Vector2(0.0, -2.0), 17.0, Color(0.10, 0.08, 0.14))
	draw_circle(Vector2(0.0, -2.0), 15.0, BODY_WHITE)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-9.0, -7.0), Vector2(-2.0, -1.0), Vector2(-12.0, 6.0),
	]), BODY_SHADE)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-14.0, -2.0), Vector2(-26.0, -9.0), Vector2(-15.0, 5.0),
	]), BODY_WHITE)

	# Cou + tête.
	draw_line(Vector2(7.0, -9.0), Vector2(12.0, -21.0), BODY_WHITE, 8.0)
	draw_circle(Vector2(13.0, -25.0), 10.0, Color(0.10, 0.08, 0.14))
	draw_circle(Vector2(13.0, -25.0), 8.5, BODY_WHITE)

	# Casque.
	draw_circle(Vector2(12.0, -30.0), 7.5, helmet_color)
	draw_line(Vector2(5.0, -29.0), Vector2(21.0, -31.0), helmet_color.darkened(0.25), 3.0)

	# Bec + œil.
	draw_colored_polygon(PackedVector2Array([
		Vector2(20.0, -27.0), Vector2(30.0, -23.5), Vector2(20.0, -20.0),
	]), BEAK_ORANGE)
	draw_circle(Vector2(15.0, -27.0), 2.4, EYE_INK)


## Oie RECRUE : casque vert, fusil de base.
func _draw_recrue() -> void:
	_draw_goose_base(Color(0.38, 0.48, 0.30))
	draw_line(Vector2(-6.0, -4.0), Vector2(14.0, 2.0), GUN_METAL, 6.0)
	draw_line(Vector2(12.0, 1.0), Vector2(30.0, -4.0), GUN_METAL, 4.0)
	draw_line(Vector2(8.0, 0.0), Vector2(11.0, 8.0), GUN_METAL.darkened(0.3), 3.0)
	_draw_muzzle_flash(Vector2(31.0, -5.0), Color(1.0, 0.86, 0.35))


## Oie MITRAILLEUSE : bandana rouge, double canon, cadence infernale.
func _draw_mitrailleuse() -> void:
	_draw_goose_base(Color(0.62, 0.20, 0.16))
	# Bandana.
	draw_line(Vector2(6.0, -14.0), Vector2(13.0, -10.0), Color(0.85, 0.16, 0.20), 5.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(7.0, -13.0), Vector2(-8.0, -22.0), Vector2(-2.0, -8.0),
	]), Color(0.85, 0.16, 0.20))
	# Double canon.
	draw_rect(Rect2(Vector2(4.0, -8.0), Vector2(14.0, 9.0)), GUN_METAL.darkened(0.15))
	draw_line(Vector2(16.0, -6.0), Vector2(32.0, -8.0), GUN_METAL, 5.0)
	draw_line(Vector2(16.0, -1.0), Vector2(32.0, -3.0), GUN_METAL, 5.0)
	draw_circle(Vector2(6.0, -4.0), 5.0, Color(0.55, 0.45, 0.30))
	_draw_muzzle_flash(Vector2(33.0, -6.0), Color(1.0, 0.82, 0.30))


## Oie SNIPER : capuche verte, long fusil, lunette.
func _draw_sniper() -> void:
	_draw_goose_base(Color(0.26, 0.42, 0.24))
	# Capuche / feuillage.
	draw_circle(Vector2(10.0, -28.0), 9.0, Color(0.30, 0.50, 0.26))
	draw_colored_polygon(PackedVector2Array([
		Vector2(4.0, -34.0), Vector2(18.0, -38.0), Vector2(20.0, -30.0),
	]), Color(0.34, 0.55, 0.28))
	# Long fusil + lunette.
	draw_line(Vector2(-10.0, -3.0), Vector2(20.0, 0.0), GUN_METAL, 6.0)
	draw_line(Vector2(20.0, 0.0), Vector2(40.0, -2.0), GUN_METAL, 3.5)
	draw_rect(Rect2(Vector2(2.0, -8.0), Vector2(12.0, 6.0)), Color(0.10, 0.10, 0.14))
	draw_circle(Vector2(8.0, -5.0), 3.0, Color(0.55, 0.95, 1.0))
	_draw_muzzle_flash(Vector2(41.0, -3.0), Color(0.70, 0.95, 1.0))


## Oie BOMBE : casque orange, bombe incendiaire avec mèche.
func _draw_bombe() -> void:
	_draw_goose_base(Color(0.85, 0.45, 0.16))
	# Bombe noire tenue sous l'aile.
	draw_circle(Vector2(-2.0, 6.0), 11.0, Color(0.14, 0.12, 0.16))
	draw_circle(Vector2(-4.0, 4.0), 4.0, Color(0.32, 0.30, 0.36))
	# Mèche + étincelle.
	draw_line(Vector2(4.0, -2.0), Vector2(12.0, -12.0), Color(0.55, 0.45, 0.28), 2.5)
	var spark := 2.0 + absf(sin(_age * 14.0)) * 3.5
	draw_circle(Vector2(13.0, -13.0), spark, Color(1.0, 0.72, 0.20, 0.9))
	draw_circle(Vector2(13.0, -13.0), spark * 0.5, Color(1.0, 1.0, 0.85))
	# Fût lance-bombes.
	draw_line(Vector2(8.0, -5.0), Vector2(26.0, -12.0), GUN_METAL, 7.0)
	_draw_muzzle_flash(Vector2(28.0, -13.0), Color(1.0, 0.60, 0.20))


## Petit flash de canon au bout du fût.
func _draw_muzzle_flash(at: Vector2, color: Color) -> void:
	if _muzzle_time <= 0.0:
		return
	var flash := _muzzle_time / 0.10
	draw_circle(at, 9.0 * flash, Color(color.r, color.g, color.b, 0.85))
	draw_circle(at, 4.5 * flash, Color(1.0, 1.0, 0.92, 1.0))
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(4.0, -12.0) * flash,
		at + Vector2(22.0, 0.0),
		at + Vector2(4.0, 12.0) * flash,
		at + Vector2(9.0, 0.0),
	]), Color(color.r, color.g, color.b, 0.45 * flash))
