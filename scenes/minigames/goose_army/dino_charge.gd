class_name DinoCharge
extends Node2D
## ============================================================================
##  DinoCharge — le T-Rex de la pub (celui qui n'était pas mentionné).
## ============================================================================
##  Grosse silhouette verte qui traverse l'écran de gauche à droite, pattes
##  animées et poussière soulevée (la poussière est gérée par le mini-jeu).
##
##  Utilisation :
##      dino.charge(depart, arrivee, duree)
##      dino.crossed -> fermer / libérer le nœud
##
##  Aucune texture, aucun emoji : polygons + cercles dessinés en code.
## ============================================================================

signal crossed()  ## Le dinosaure a fini sa traversée.

const GREEN := Color(0.30, 0.72, 0.34)
const GREEN_DARK := Color(0.17, 0.46, 0.22)
const GREEN_BELLY := Color(0.60, 0.86, 0.45)
const INK := Color(0.05, 0.10, 0.06)
const EYE_YELLOW := Color(1.0, 0.86, 0.25)

var _phase: float = 0.0
var _tween: Tween


## Lance la traversée de la gauche vers la droite.
func charge(from_position: Vector2, to_position: Vector2, duration: float) -> void:
	position = from_position
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "position", to_position, maxf(duration, 0.2)) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_on_crossed)


## Anime les pattes (appelé chaque frame par le mini-jeu).
func advance(delta: float) -> void:
	_phase += delta
	queue_redraw()


func _on_crossed() -> void:
	crossed.emit()


# ============================================================================
#  DESSIN — T-Rex stylisé, 100 % code
# ============================================================================
func _draw() -> void:
	var bob := sin(_phase * 11.0) * 5.0
	var step := sin(_phase * 13.0)

	# Ombre au sol.
	draw_circle(Vector2(-10.0, 132.0), 132.0, Color(0.0, 0.0, 0.0, 0.28))
	draw_circle(Vector2(-10.0, 132.0), 86.0, Color(0.0, 0.0, 0.0, 0.22))

	# --- Queue -------------------------------------------------------------
	draw_colored_polygon(PackedVector2Array([
		Vector2(-70.0, -10.0),
		Vector2(-214.0, -60.0),
		Vector2(-236.0, -34.0),
		Vector2(-122.0, 30.0),
	]), GREEN_DARK)

	# --- Pattes (animées) --------------------------------------------------
	var leg_color := GREEN_DARK
	# Patte arrière.
	draw_line(Vector2(-56.0, 58.0), Vector2(-56.0 + step * 20.0, 120.0), leg_color, 26.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-80.0 + step * 20.0, 120.0),
		Vector2(-38.0 + step * 20.0, 120.0),
		Vector2(-30.0 + step * 20.0, 134.0),
		Vector2(-84.0 + step * 20.0, 134.0),
	]), leg_color)
	# Patte avant.
	draw_line(Vector2(42.0, 56.0), Vector2(42.0 - step * 22.0, 122.0), GREEN, 28.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(18.0 - step * 22.0, 122.0),
		Vector2(62.0 - step * 22.0, 122.0),
		Vector2(74.0 - step * 22.0, 136.0),
		Vector2(12.0 - step * 22.0, 136.0),
	]), GREEN)

	# --- Corps -------------------------------------------------------------
	var body := PackedVector2Array([
		Vector2(-90.0, 20.0 + bob),
		Vector2(-62.0, -46.0 + bob),
		Vector2(8.0, -62.0 + bob),
		Vector2(82.0, -52.0 + bob),
		Vector2(122.0, -10.0 + bob),
		Vector2(130.0, 30.0 + bob),
		Vector2(88.0, 70.0 + bob),
		Vector2(-20.0, 74.0 + bob),
		Vector2(-88.0, 56.0 + bob),
	])
	draw_colored_polygon(body, GREEN)
	# Ventre clair.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-38.0, 28.0 + bob),
		Vector2(20.0, 18.0 + bob),
		Vector2(92.0, 26.0 + bob),
		Vector2(102.0, 44.0 + bob),
		Vector2(44.0, 66.0 + bob),
		Vector2(-24.0, 60.0 + bob),
	]), GREEN_BELLY)
	# Épines dorsales.
	for i in 4:
		var spine_x := -34.0 + float(i) * 34.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(spine_x, -40.0 + bob),
			Vector2(spine_x + 12.0, -64.0 + bob),
			Vector2(spine_x + 22.0, -34.0 + bob),
		]), GREEN_DARK)

	# --- Cou + tête --------------------------------------------------------
	draw_colored_polygon(PackedVector2Array([
		Vector2(92.0, -24.0 + bob),
		Vector2(118.0, -96.0 + bob),
		Vector2(158.0, -112.0 + bob),
		Vector2(188.0, -62.0 + bob),
		Vector2(130.0, 0.0 + bob),
	]), GREEN)
	# Crâne.
	draw_colored_polygon(PackedVector2Array([
		Vector2(148.0, -122.0 + bob),
		Vector2(224.0, -114.0 + bob),
		Vector2(242.0, -86.0 + bob),
		Vector2(200.0, -70.0 + bob),
		Vector2(164.0, -74.0 + bob),
	]), GREEN)
	# Mâchoire inférieure.
	draw_colored_polygon(PackedVector2Array([
		Vector2(182.0, -80.0 + bob),
		Vector2(236.0, -74.0 + bob),
		Vector2(244.0, -52.0 + bob),
		Vector2(190.0, -58.0 + bob),
	]), GREEN_DARK)
	# Dents.
	for i in 3:
		var tooth_x := 196.0 + float(i) * 14.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(tooth_x, -74.0 + bob),
			Vector2(tooth_x + 6.0, -60.0 + bob),
			Vector2(tooth_x + 12.0, -74.0 + bob),
		]), Color(0.97, 0.96, 0.90))
	# Œil jaune.
	draw_circle(Vector2(204.0, -102.0 + bob), 9.0, EYE_YELLOW)
	draw_circle(Vector2(208.0, -101.0 + bob), 4.0, INK)
	# Narine.
	draw_circle(Vector2(232.0, -94.0 + bob), 3.0, INK)
	# Petit bras ridicule.
	draw_line(Vector2(118.0, -22.0 + bob), Vector2(146.0, -6.0 + bob), GREEN, 9.0)
	draw_line(Vector2(146.0, -6.0 + bob), Vector2(158.0, -14.0 + bob), GREEN, 6.0)
