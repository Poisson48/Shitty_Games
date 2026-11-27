class_name WavePreview
extends Control
## ============================================================================
##  WavePreview — l'aperçu compact des ennemis de la prochaine vague.
## ============================================================================
##  Affiché ~2 s pendant la bannière de vague : une rangée d'icônes d'ennemis
##  dessinées en code + leur nombre ("x2"), pour laisser au joueur le temps de
##  planifier ses achats d'oies. Aucune texture, aucun emoji.
## ============================================================================

const PANEL_HEIGHT := 92.0
const ICON_SPACING := 104.0

## Entrées : [{kind: StringName, count: int, color: Color, horn: Color}]
var entries: Array = []
var _time: float = 0.0
var _active: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	visible = false


## Affiche l'aperçu d'une vague (liste d'ennemis + nombre).
func show_wave(p_entries: Array) -> void:
	entries = p_entries.duplicate()
	_time = 0.0
	_active = true
	visible = true
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.16)
	queue_redraw()


## Cache l'aperçu (au début du spawn).
func hide_preview() -> void:
	if not _active:
		return
	_active = false
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.20)
	tween.tween_callback(func() -> void: visible = false)


## Anime le léger flottement. Appelé chaque frame par le mini-jeu.
func advance(delta: float) -> void:
	if not _active:
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	if entries.is_empty():
		return

	# Espacement adaptatif : jusqu'à 15 ennemis/5 types + élites en sans-fin,
	# les icônes doivent rester DANS le panneau (pas de débordement écran).
	var spacing := minf(ICON_SPACING, maxf(48.0, (size.x - 60.0) / float(maxi(1, entries.size()))))
	var content_width := float(entries.size()) * spacing
	var used_width := minf(size.x, content_width + 48.0)
	var panel_rect := Rect2((size.x - used_width) * 0.5, 0.0, used_width, PANEL_HEIGHT)

	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.055, 0.045, 0.105, 0.88)
	panel.set_corner_radius_all(20)
	panel.set_border_width_all(2)
	panel.border_color = Color(1.0, 0.82, 0.40, 0.30)
	draw_style_box(panel, panel_rect)

	# En-tête discret.
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(panel_rect.position.x + 16.0, 22.0), "PROCHAINE VAGUE",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.66, 0.61, 0.78))

	var start_x := panel_rect.position.x + (used_width - content_width) * 0.5 + spacing * 0.5
	var icon_y := panel_rect.position.y + 48.0

	for i in entries.size():
		var entry: Dictionary = entries[i]
		var at := Vector2(start_x + float(i) * spacing, icon_y)
		var bob := sin(_time * 3.0 + float(i) * 0.8) * 2.0
		_draw_mini_enemy(at + Vector2(0.0, bob), entry)
		var is_elite := bool(entry.get("elite", false))
		if is_elite:
			# Petite couronne dorée pour les élites du sans-fin.
			var cy := at.y - 40.0 + bob
			draw_colored_polygon(PackedVector2Array([
				Vector2(at.x - 9.0, cy + 7.0), Vector2(at.x - 9.0, cy),
				Vector2(at.x - 4.0, cy + 4.0), Vector2(at.x, cy - 3.0),
				Vector2(at.x + 4.0, cy + 4.0), Vector2(at.x + 9.0, cy),
				Vector2(at.x + 9.0, cy + 7.0),
			]), Color(1.0, 0.84, 0.30))
		if font != null:
			var count_text := "x%d" % int(entry.get("count", 1))
			var count_color := Color(1.0, 0.86, 0.45) if is_elite else Color(0.97, 0.95, 1.0)
			draw_string(font, at + Vector2(-16.0, 32.0), count_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 19, count_color)


## Dessine une miniature d'ennemi selon son type.
func _draw_mini_enemy(at: Vector2, entry: Dictionary) -> void:
	var kind := StringName(entry.get("kind", &"grognard"))
	var color: Color = entry.get("color", Color(0.89, 0.24, 0.33))
	var horn: Color = entry.get("horn", Color(0.55, 0.11, 0.17))

	match kind:
		&"coureur":
			draw_circle(at, 15.0, color.darkened(0.18))
			draw_circle(at + Vector2(0.0, -4.0), 12.0, color)
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(-12.0, -10.0), at + Vector2(12.0, -10.0),
				at + Vector2(8.0, -4.0), at + Vector2(-8.0, -4.0),
			]), Color(0.05, 0.10, 0.18))
		&"brute":
			draw_circle(at, 24.0, color.darkened(0.22))
			draw_circle(at + Vector2(-6.0, -4.0), 18.0, color)
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(-8.0, -20.0), at + Vector2(0.0, -36.0), at + Vector2(8.0, -20.0),
			]), horn)
			draw_rect(Rect2(at + Vector2(-12.0, 6.0), Vector2(24.0, 7.0)),
				Color(0.20, 0.18, 0.26))
		&"bouclier":
			draw_circle(at, 18.0, color.darkened(0.22))
			draw_circle(at + Vector2(-5.0, 0.0), 14.0, color)
			# Bouclier devant.
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(0.0, -36.0), at + Vector2(22.0, -26.0),
				at + Vector2(17.0, -2.0), at + Vector2(0.0, 6.0),
				at + Vector2(-17.0, -2.0), at + Vector2(-22.0, -26.0),
			]), Color(0.55, 0.62, 0.72))
		&"influeur":
			draw_circle(at, 20.0, color.darkened(0.22))
			draw_circle(at + Vector2(0.0, 0.0), 15.0, color)
			draw_circle(at + Vector2(3.0, -22.0), 10.0, Color(1.0, 0.86, 0.42, 0.95))
			draw_rect(Rect2(at + Vector2(12.0, -6.0), Vector2(8.0, 14.0)),
				Color(0.07, 0.06, 0.11))
			draw_arc(at, 28.0, 0.0, TAU, 26, Color(0.98, 0.45, 0.75, 0.35), 2.0, true)
		&"boss":
			draw_circle(at, 26.0, Color(0.12, 0.14, 0.22))
			draw_circle(at + Vector2(0.0, -22.0), 12.0, Color(0.85, 0.68, 0.54))
			draw_rect(Rect2(at + Vector2(-12.0, -26.0), Vector2(24.0, 6.0)),
				Color(0.02, 0.02, 0.04))
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(-6.0, 4.0), at + Vector2(6.0, 4.0), at + Vector2(0.0, 18.0),
			]), Color(0.86, 0.16, 0.22))
		_:
			draw_circle(at, 19.0, color.darkened(0.20))
			draw_circle(at + Vector2(-5.0, -3.0), 15.0, color)
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(-14.0, -10.0), at + Vector2(-22.0, -34.0),
				at + Vector2(-5.0, -16.0),
			]), horn)
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(14.0, -10.0), at + Vector2(22.0, -34.0),
				at + Vector2(5.0, -16.0),
			]), horn)
