class_name CatLevelPips
extends Control
## ============================================================================
##  CatLevelPips — la petite rangée de pastilles "progression des niveaux".
## ============================================================================
##  4 pastilles (une par niveau) affichées dans le bandeau du haut :
##    - niveau terminé : pastille dorée pleine + point central,
##    - niveau courant : anneau blanc lumineux,
##    - niveau à venir : simple contour sombre.
##
##  Pur _draw(), aucune texture : ça reste lisible même sur un petit écran.
## ============================================================================

const DONE_COLOR := Color(1.0, 0.82, 0.32)
const CURRENT_COLOR := Color(0.85, 0.96, 1.0)
const TODO_COLOR := Color(0.45, 0.52, 0.66)
const INK := Color(0.07, 0.09, 0.14)

var total: int = 4
var current_index: int = 0
var completed_count: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


## Met à jour la progression affichée.
func set_progress(level_total: int, active_index: int, completed_levels: int) -> void:
	total = maxi(1, level_total)
	current_index = clampi(active_index, 0, total - 1)
	completed_count = clampi(completed_levels, 0, total)
	queue_redraw()


func _draw() -> void:
	var area := size
	if area.x < 20.0 or area.y < 10.0:
		return
	var radius := minf(area.y * 0.22, 8.0)
	var spacing := 0.0
	if total > 1:
		spacing = (area.x - radius * 2.0) / float(total - 1)
	var center_y := area.y * 0.5

	for index in total:
		var center := Vector2(radius + spacing * float(index), center_y)
		var done := index < completed_count
		var active := index == current_index and not done
		if done:
			draw_circle(center, radius + 1.5, INK)
			draw_circle(center, radius, DONE_COLOR)
			draw_circle(center, radius * 0.38, Color(1.0, 0.96, 0.82))
		elif active:
			draw_circle(center, radius + 1.5, INK)
			draw_circle(center, radius, CURRENT_COLOR)
			draw_circle(center, radius * 0.45, Color(0.18, 0.42, 0.62))
		else:
			draw_circle(center, radius + 1.5, INK)
			draw_circle(center, radius, TODO_COLOR.darkened(0.25))
