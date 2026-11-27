class_name GooseBulletLayer
extends Node2D
## ============================================================================
##  GooseBulletLayer — les projectiles des oies postées.
## ============================================================================
##  Chaque balle est autoguidée : elle suit sa cible tant qu'elle est vivante,
##  sinon elle termine sa course vers la dernière position connue. Elle
##  transporte ses dégâts et son éventuel rayon de zone (oie bombe).
##
##  Le mini-jeu appelle advance(delta) puis écoute impact(target, pos, dmg, splash).
## ============================================================================

signal impact(target, impact_position: Vector2, damage: int, splash_radius: float, source: Dictionary)

const BULLET_SPEED := 1500.0

var _bullets: Array = []


## Tire une balle vers target (target peut être null : tir vers le bas).
## `source` décrit l'oie tireuse (type + niveau) pour les spécialisations.
func fire(
	from_pos: Vector2,
	target: Node2D,
	damage: int = 1,
	splash_radius: float = 0.0,
	color: Color = Color(1.0, 0.86, 0.35),
	source: Dictionary = {}
) -> void:
	var aim := from_pos + Vector2(0.0, 280.0)
	if target != null and is_instance_valid(target):
		aim = target.position

	_bullets.append({
		"pos": from_pos,
		"from": from_pos,
		"aim": aim,
		"target": target,
		"damage": damage,
		"splash": splash_radius,
		"color": color,
		"source": source,
	})
	queue_redraw()


## Retire toutes les balles (nouvelle partie, fin de partie).
func clear_all() -> void:
	_bullets.clear()
	queue_redraw()


## Nombre de balles en vol (debug / équilibrage).
func get_bullet_count() -> int:
	return _bullets.size()


## Avance les balles et émet impact() à l'arrivée.
func advance(delta: float) -> void:
	if _bullets.is_empty():
		return

	var survivors: Array = []
	var step := BULLET_SPEED * delta

	for bullet in _bullets:
		var target = bullet["target"]

		# Le guidage suit la cible tant qu'elle est vivante.
		if target != null and is_instance_valid(target) and bool(target.get("alive")):
			bullet["aim"] = target.position

		var pos: Vector2 = bullet["pos"]
		var aim: Vector2 = bullet["aim"]
		var distance := pos.distance_to(aim)

		if distance <= step or distance < 2.0:
			impact.emit(target, aim, int(bullet["damage"]), float(bullet["splash"]),
				bullet.get("source", {}))
			continue

		bullet["from"] = pos
		bullet["pos"] = pos + (aim - pos) / distance * step
		survivors.append(bullet)

	_bullets = survivors
	queue_redraw()


func _draw() -> void:
	for bullet in _bullets:
		var tail: Vector2 = bullet["from"]
		var head: Vector2 = bullet["pos"]
		var color: Color = bullet["color"]

		if tail.distance_to(head) > 3.0:
			# Halo de la couleur de l'oie puis cœur plus clair.
			draw_line(tail, head, Color(color.r, color.g, color.b, 0.30), 9.0)
			draw_line(tail, head, Color(1.0, 0.97, 0.85, 0.85), 3.5)

		draw_circle(head, 7.0, Color(color.r, color.g, color.b, 0.85))
		draw_circle(head, 3.5, Color(1.0, 1.0, 0.95))
