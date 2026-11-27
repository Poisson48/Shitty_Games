class_name LevelPips
extends Control
## ============================================================================
##  LevelPips — petites pastilles de progression (niveaux / tableaux).
## ============================================================================
##  Extrait de Cat Sort / Goose/Fake. Dessiné en code, aucune texture.
##
##      set_count(4)
##      set_progress(current = 2, completed = [0, 1])
## ============================================================================

var _count: int = 3
var _current: int = 0
var _completed: Array[int] = []
var _active_color: Color = ShittyStyle.YELLOW
var _done_color: Color = ShittyStyle.GREEN
var _idle_color: Color = Color(1, 1, 1, 0.18)
var _radius: float = 7.0
var _spacing: float = 22.0


func _ready() -> void:
	custom_minimum_size = Vector2(0, 22)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_count(value: int) -> void:
	_count = maxi(0, value)
	queue_redraw()


func set_progress(current: int, completed: Array = []) -> void:
	_current = clampi(current, 0, maxi(0, _count - 1))
	_completed.clear()
	for value in completed:
		_completed.append(int(value))
	queue_redraw()


func set_colors(active: Color, done: Color = ShittyStyle.GREEN) -> void:
	_active_color = active
	_done_color = done
	queue_redraw()


func _draw() -> void:
	if _count <= 0:
		return
	var total_width := _spacing * float(_count - 1) + _radius * 2.0
	var start_x := (size.x - total_width) * 0.5 + _radius
	var center_y := size.y * 0.5
	for i in _count:
		var color := _idle_color
		if _completed.has(i):
			color = _done_color
		elif i == _current:
			color = _active_color
		draw_circle(Vector2(start_x + _spacing * i, center_y), _radius, color)
