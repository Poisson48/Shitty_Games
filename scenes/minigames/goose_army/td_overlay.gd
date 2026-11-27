class_name TdOverlay
extends Node2D
## ============================================================================
##  TdOverlay — le calque d'aide au placement du tower defense.
## ============================================================================
##  Dessine, SOUS les oies postées :
##    - les perches vides (rond pointillé + "+"),
##    - la perche sélectionnée (anneau qui pulse),
##    - le cercle de portée de l'oie sélectionnée (aperçu de portée).
##
##  Tout est dessiné en code, aucun asset.
## ============================================================================

var slot_positions: Array[Vector2] = []
var slot_occupied: Array[bool] = []
var selected_slot: int = -1
var selected_is_tower: bool = false

var range_center: Vector2 = Vector2.ZERO
var range_radius: float = 0.0
var range_color: Color = Color(1.0, 0.82, 0.4)
var _pulse: float = 0.0


## Anime les anneaux. Appelé chaque frame par le mini-jeu.
func advance(delta: float) -> void:
	_pulse += delta
	queue_redraw()


func set_layout(positions: Array[Vector2], occupied: Array[bool]) -> void:
	slot_positions = positions.duplicate()
	slot_occupied = occupied.duplicate()
	queue_redraw()


func set_selected(slot: int, is_tower: bool) -> void:
	selected_slot = slot
	selected_is_tower = is_tower
	queue_redraw()


func set_range(center: Vector2, radius: float, color: Color) -> void:
	range_center = center
	range_radius = radius
	range_color = color
	queue_redraw()


func clear_range() -> void:
	range_radius = 0.0
	queue_redraw()


func _draw() -> void:
	# --- Aperçu de portée (sous les perches) ------------------------------
	if range_radius > 1.0:
		draw_circle(range_center, range_radius, Color(range_color.r, range_color.g, range_color.b, 0.055))
		draw_arc(range_center, range_radius, 0.0, TAU, 72,
			Color(range_color.r, range_color.g, range_color.b, 0.75), 2.5, true)
		# Petit pointillé intérieur pour la lisibilité.
		draw_arc(range_center, range_radius - 8.0, 0.0, TAU, 48,
			Color(range_color.r, range_color.g, range_color.b, 0.22), 1.5, true)

	# --- Perches ----------------------------------------------------------
	var pulse := 0.5 + 0.5 * sin(_pulse * 4.0)
	for i in slot_positions.size():
		var center := slot_positions[i]
		var occupied := i < slot_occupied.size() and slot_occupied[i]

		# Poteau + plateau en bois.
		draw_line(center + Vector2(0.0, 10.0), center + Vector2(0.0, 34.0),
			Color(0.26, 0.19, 0.12), 9.0)
		draw_line(center + Vector2(0.0, 12.0), center + Vector2(0.0, 32.0),
			Color(0.40, 0.30, 0.18), 5.0)
		var plank := Rect2(center + Vector2(-27.0, 26.0), Vector2(54.0, 10.0))
		draw_rect(plank, Color(0.30, 0.22, 0.14))
		draw_rect(Rect2(plank.position + Vector2(2.0, 2.0), Vector2(50.0, 4.0)),
			Color(0.44, 0.33, 0.20))

		if not occupied:
			# EMPLACEMENT LIBRE : cercle pointillé lumineux + mini-oie + badge
			# "+". Toujours visible (pas seulement à la sélection) pour que le
			# joueur comprenne où poser ses oies.
			var ring_alpha := 0.55 + 0.25 * pulse
			var ring_color := Color(1.0, 0.93, 0.68, ring_alpha)
			draw_circle(center, 31.0, Color(1.0, 0.88, 0.45, 0.045 + 0.03 * pulse))
			for k in 10:
				var start := TAU * float(k) / 10.0
				draw_arc(center, 31.0, start, start + 0.40, 10, ring_color, 3.0, true)
			# Mini-oie blanche (silhouette) au centre de l'emplacement.
			var goose_y := center.y + 2.0
			draw_circle(Vector2(center.x, goose_y + 5.0), 10.0, Color(0.10, 0.08, 0.14, 0.85))
			draw_circle(Vector2(center.x, goose_y + 5.0), 8.5, Color(0.97, 0.97, 1.0, 0.92))
			draw_circle(Vector2(center.x + 7.0, goose_y - 5.0), 5.5, Color(0.10, 0.08, 0.14, 0.85))
			draw_circle(Vector2(center.x + 7.0, goose_y - 5.0), 4.5, Color(0.97, 0.97, 1.0, 0.92))
			draw_colored_polygon(PackedVector2Array([
				Vector2(center.x + 11.0, goose_y - 7.0),
				Vector2(center.x + 17.0, goose_y - 4.5),
				Vector2(center.x + 11.0, goose_y - 2.0),
			]), Color(1.0, 0.62, 0.15, 0.95))
			# Badge "+" en haut à droite.
			var badge := center + Vector2(20.0, -20.0)
			draw_circle(badge, 11.0, Color(0.08, 0.07, 0.13, 0.95))
			draw_circle(badge, 9.0, Color(1.0, 0.86, 0.42, 0.95))
			draw_line(badge + Vector2(-4.5, 0.0), badge + Vector2(4.5, 0.0),
				Color(0.12, 0.08, 0.04), 2.5)
			draw_line(badge + Vector2(0.0, -4.5), badge + Vector2(0.0, 4.5),
				Color(0.12, 0.08, 0.04), 2.5)

		# Perche sélectionnée : anneau lumineux qui pulse.
		if i == selected_slot:
			var ring_radius := 32.0 + pulse * 4.0
			var selection_color := ShittyStyle.YELLOW if not selected_is_tower else range_color
			draw_arc(center, ring_radius, 0.0, TAU, 48,
				Color(selection_color.r, selection_color.g, selection_color.b, 0.85), 4.0, true)
			draw_arc(center, ring_radius + 5.0, 0.0, TAU, 48,
				Color(selection_color.r, selection_color.g, selection_color.b, 0.25), 2.0, true)
