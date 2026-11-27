class_name BottomPanel
extends Control
## ============================================================================
##  BottomPanel — le panneau de commandes dessiné, placé ENTRE les unités et
##  l'UI. Il masque le bas des ennemis qui apparaissent : ils semblent sortir
##  de derrière le panneau (important pour le boss, très grand).
## ============================================================================

var panel_style: StyleBoxFlat
var panel_height: float = 260.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func setup(height: float, style: StyleBoxFlat) -> void:
	panel_height = height
	panel_style = style
	queue_redraw()


func _draw() -> void:
	if panel_style == null or size.x < 40.0:
		return

	draw_style_box(panel_style, Rect2(0.0, 0.0, size.x, panel_height))
	# Petit liseré lumineux en haut du panneau.
	draw_line(
		Vector2(40.0, 22.0),
		Vector2(size.x - 40.0, 22.0),
		Color(1.0, 0.82, 0.40, 0.10),
		2.0
	)
