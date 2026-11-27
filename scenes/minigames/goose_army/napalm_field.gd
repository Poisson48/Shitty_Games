class_name NapalmField
extends Node2D
## ============================================================================
##  NapalmField — la flaque de napalm de l'oie BOMBE niveau 3 (NAPALM).
## ============================================================================
##  Laisse une zone en feu au point d'impact pendant ~2,2 s. Toutes les 0,45 s,
##  elle inflige des dégâts aux ennemis qui s'y trouvent (le mini-jeu applique
##  le `damage_tick` sur les ennemis à portée). Dessinée en code : sol brûlé,
##  flammes animées, braises.
## ============================================================================

signal damage_tick(world_position: Vector2, radius: float, damage: int)

const DURATION := 2.2
const TICK_INTERVAL := 0.45
const RADIUS := 92.0
const DAMAGE := 1

var _age: float = 0.0
var _tick_timer: float = TICK_INTERVAL
var _seed: float = 0.0
var _finished: bool = false


## Prépare la flaque (à appeler juste après l'ajout à l'arbre).
func setup() -> void:
	_seed = randf() * TAU
	queue_redraw()


## Anime les flammes et émet les tick de dégâts. Appelé par le mini-jeu.
func advance(delta: float) -> void:
	if _finished:
		return

	_age += delta
	_tick_timer -= delta
	while _tick_timer <= 0.0 and _age <= DURATION:
		_tick_timer += TICK_INTERVAL
		damage_tick.emit(position, RADIUS, DAMAGE)

	if _age >= DURATION:
		_finished = true
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 0.0, 0.30)
		tween.tween_callback(queue_free)
	queue_redraw()


func _draw() -> void:
	var fade := clampf(1.0 - _age / DURATION, 0.0, 1.0)
	if fade <= 0.0:
		return

	# Sol brûlé.
	draw_circle(Vector2.ZERO, RADIUS * 0.92, Color(0.10, 0.06, 0.04, 0.55 * fade))
	draw_arc(Vector2.ZERO, RADIUS * 0.92, 0.0, TAU, 48,
		Color(1.0, 0.45, 0.12, 0.35 * fade), 2.0, true)

	# Flammes animées.
	for i in 9:
		var angle := _seed + float(i) * (TAU / 9.0) + sin(_age * 2.0 + float(i)) * 0.15
		var distance := RADIUS * (0.25 + 0.62 * fmod(float(i) * 0.37 + _age * 0.5, 1.0))
		var pos := Vector2(cos(angle), sin(angle)) * distance
		var height := 13.0 + 9.0 * (0.5 + 0.5 * sin(_age * 15.0 + float(i) * 2.3))
		var width := 6.0 + 3.0 * fmod(float(i) * 0.53 + _age, 1.0)
		draw_colored_polygon(PackedVector2Array([
			pos + Vector2(-width, 6.0),
			pos + Vector2(0.0, -height),
			pos + Vector2(width, 6.0),
		]), Color(1.0, 0.35 + 0.30 * float(i % 3) / 2.0, 0.10, 0.55 * fade))
		draw_colored_polygon(PackedVector2Array([
			pos + Vector2(-width * 0.45, 4.0),
			pos + Vector2(0.0, -height * 0.55),
			pos + Vector2(width * 0.45, 4.0),
		]), Color(1.0, 0.85, 0.35, 0.55 * fade))

	# Braises qui montent.
	for i in 5:
		var spark_age := fmod(_age * 1.6 + float(i) * 0.23, 1.0)
		var spark_pos := Vector2(
			sin(_seed + float(i) * 2.0 + _age) * RADIUS * 0.4,
			-spark_age * 56.0
		)
		draw_circle(spark_pos, 2.5 * (1.0 - spark_age), Color(1.0, 0.75, 0.25, fade))
