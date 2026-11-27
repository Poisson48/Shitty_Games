class_name HeartsDisplay
extends Control
## ============================================================================
##  HeartsDisplay — les cœurs de la barricade, dessinés en code.
## ============================================================================
##  5 emplacements de cœurs (3 au départ, jusqu'à 5 avec les améliorations).
##  Cœurs pleins (rose) = vies restantes, cœurs vides (gris ardoise) = vies
##  perdues. À chaque perte, le groupe pulse grâce à un petit tween.
##
##  Aucun emoji, aucune texture : forme approximée par deux cercles + un
##  triangle, exactement comme les autres visuels du projet.
## ============================================================================

const MAX_HEARTS := 5
const HEART_FULL := Color(1.0, 0.32, 0.48)
const HEART_EMPTY := Color(0.22, 0.19, 0.30)
const OUTLINE := Color(0.04, 0.02, 0.07, 0.90)

## Nombre de cœurs restants (0..3). Assigner déclenche l'animation de perte.
var hearts: int = MAX_HEARTS:
	set(value):
		var clamped := clampi(value, 0, MAX_HEARTS)
		var lost := clamped < hearts
		hearts = clamped
		queue_redraw()
		if lost and is_inside_tree():
			_pulse()

var _pulse_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pivot_offset = size * 0.5
	resized.connect(_on_resized)


func _on_resized() -> void:
	pivot_offset = size * 0.5
	queue_redraw()


func _pulse() -> void:
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	scale = Vector2(1.30, 1.30)
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(self, "scale", Vector2.ONE, 0.32) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return

	var spacing := size.x / float(MAX_HEARTS)
	var radius := minf(size.y * 0.33, spacing * 0.32)

	for i in MAX_HEARTS:
		var center := Vector2(spacing * (float(i) + 0.5), size.y * 0.48)
		_draw_heart(center, radius, i < hearts)


## Dessine un cœur : contour sombre, puis remplissage, puis reflet.
func _draw_heart(center: Vector2, radius: float, filled: bool) -> void:
	_heart_shape(center, radius * 1.18, OUTLINE)
	var fill := HEART_FULL if filled else HEART_EMPTY
	_heart_shape(center, radius, fill)
	if filled:
		draw_circle(center + Vector2(-radius * 0.32, -radius * 0.30), radius * 0.16, Color(1.0, 0.85, 0.90, 0.80))


func _heart_shape(center: Vector2, s: float, color: Color) -> void:
	draw_circle(center + Vector2(-s * 0.30, -s * 0.12), s * 0.36, color)
	draw_circle(center + Vector2(s * 0.30, -s * 0.12), s * 0.36, color)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-s * 0.62, s * 0.02),
		center + Vector2(s * 0.62, s * 0.02),
		center + Vector2(0.0, s * 0.78),
	]), color)
