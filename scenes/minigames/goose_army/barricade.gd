class_name GooseBarricade
extends Node2D
## ============================================================================
##  GooseBarricade — le village et sa palissade, dessinés en code.
## ============================================================================
##  Décor du haut de l'écran : trois maisons au toit pointu (fenêtres allumées),
##  une palissade de rondins pointus et des sacs de sable. Quand un ennemi
##  atteint la ligne de défense, punch() secoue l'ensemble et teinte le mur
##  en rouge (retour visuel du cœur perdu).
##
##  Aucun asset externe : uniquement draw_rect / draw_circle / draw_polygon.
## ============================================================================

## Largeur du champ de bataille (mise à jour par le mini-jeu au resize).
var field_width: float = 720.0
## Ligne de défense : les ennemis disparaissent à cette hauteur.
var line_y: float = 306.0

var _thump: float = 0.0:
	set(value):
		_thump = value
		queue_redraw()


## Reçoit les dimensions à dessiner (appelé par le mini-jeu).
func setup(width: float, defense_y: float) -> void:
	field_width = maxf(width, 200.0)
	line_y = defense_y
	queue_redraw()


## Secousse de la palissade quand un ennemi passe (tween sur _thump).
func punch() -> void:
	var tween := create_tween()
	tween.tween_method(_set_thump, 1.0, 0.0, 0.36) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_thump(value: float) -> void:
	_thump = value


# ============================================================================
#  DESSIN
# ============================================================================
func _draw() -> void:
	var width := field_width
	var base_y := line_y
	# La palissade tremble et s'écrase un peu quand un ennemi passe.
	var offset_y := sin(_thump * 38.0) * 6.0 * _thump
	var squash := _thump * 5.0

	# --- Maisons du village, derrière la palissade -------------------------
	_draw_house(Vector2(width * 0.17, base_y - 4.0 + offset_y), 104.0, 84.0, 0)
	_draw_house(Vector2(width * 0.44, base_y - 10.0 + offset_y), 130.0, 104.0, 1)
	_draw_house(Vector2(width * 0.72, base_y - 2.0 + offset_y), 92.0, 76.0, 2)

	# --- Rondins pointus de la palissade -----------------------------------
	var stake_count := int(width / 46.0) + 2
	for i in _count_safe(stake_count):
		var x := float(i) * 46.0 + 14.0
		var stake_height := 92.0 + sin(float(i) * 1.7) * 12.0
		var bottom := Vector2(x, base_y - 16.0 + offset_y + squash)
		var top := Vector2(x, base_y - stake_height + offset_y + squash)
		# Ombre puis bois clair.
		draw_line(bottom + Vector2(3.0, 2.0), top + Vector2(3.0, 2.0), Color(0.05, 0.04, 0.07, 0.55), 20.0)
		draw_line(bottom, top, Color(0.30, 0.23, 0.15), 20.0)
		draw_line(bottom, top, Color(0.42, 0.32, 0.21), 13.0)
		# Pointe taillée.
		draw_colored_polygon(PackedVector2Array([
			top + Vector2(-9.0, 8.0),
			top + Vector2(0.0, -12.0),
			top + Vector2(9.0, 8.0),
		]), Color(0.36, 0.27, 0.17))

	# --- Mur de pierre au pied de la palissade ----------------------------
	var wall_top := base_y - 24.0 + offset_y + squash
	var wall_rect := Rect2(0.0, wall_top, width, 52.0)
	draw_rect(wall_rect, Color(0.16, 0.145, 0.19))
	# Assises de pierre.
	for row in 3:
		var row_y := wall_top + 3.0 + float(row) * 17.0
		var shift := 26.0 if row % 2 == 1 else 0.0
		for i in 14:
			var brick_x := float(i) * 56.0 + shift
			if brick_x > width:
				break
			draw_rect(Rect2(brick_x, row_y, 50.0, 13.0), Color(0.22, 0.20, 0.25, 0.55))
	# Arête supérieure du mur.
	draw_line(Vector2(0.0, wall_top), Vector2(width, wall_top), Color(0.34, 0.31, 0.38), 3.0)

	# --- Sacs de sable devant le mur (3 rangées) --------------------------
	var bag_style := StyleBoxFlat.new()
	bag_style.bg_color = Color(0.56, 0.47, 0.31)
	bag_style.set_corner_radius_all(11)
	var bag_style_alt := StyleBoxFlat.new()
	bag_style_alt.bg_color = Color(0.63, 0.54, 0.36)
	bag_style_alt.set_corner_radius_all(11)

	for row in 3:
		var bag_width := 92.0
		var bag_height := 30.0
		var row_y := base_y - 62.0 + float(row) * 21.0 + offset_y + squash
		var shift := 46.0 if row % 2 == 1 else 0.0
		var count := int(width / bag_width) + 2
		for i in _count_safe(count):
			var bag_x := float(i) * bag_width + shift - 20.0
			if bag_x > width:
				break
			var style: StyleBoxFlat = bag_style if (i + row) % 2 == 0 else bag_style_alt
			draw_style_box(style, Rect2(bag_x, row_y, bag_width - 8.0, bag_height))
			draw_line(
				Vector2(bag_x + 10.0, row_y + bag_height * 0.55),
				Vector2(bag_x + bag_width - 18.0, row_y + bag_height * 0.55),
				Color(0.34, 0.28, 0.17, 0.75),
				2.0
			)

	# --- Flash rouge quand un ennemi passe le mur -------------------------
	if _thump > 0.01:
		draw_rect(
			Rect2(0.0, base_y - 128.0, width, 168.0),
			Color(1.0, 0.20, 0.20, 0.16 * _thump)
		)


## Petit garde-fou : nombre d'itérations borné pour un dessin sûr.
func _count_safe(count: int) -> int:
	return clampi(count, 0, 40)


## Dessine une maison de village (corps + toit + fenêtre allumée + cheminée).
func _draw_house(base: Vector2, house_width: float, house_height: float, variant: int) -> void:
	var body := Rect2(base.x - house_width * 0.5, base.y - house_height, house_width, house_height)
	# Corps sombre.
	draw_rect(body, Color(0.13, 0.10, 0.15))
	draw_rect(body, Color(0.02, 0.01, 0.04, 0.6), false, 2.0)
	# Toit pointu.
	var roof_color := Color(0.32, 0.14, 0.16) if variant != 2 else Color(0.24, 0.18, 0.16)
	draw_colored_polygon(PackedVector2Array([
		Vector2(base.x - house_width * 0.64, base.y - house_height),
		Vector2(base.x, base.y - house_height - house_width * 0.44),
		Vector2(base.x + house_width * 0.64, base.y - house_height),
	]), roof_color)
	# Cheminée.
	var chimney_x := base.x + house_width * 0.28
	draw_rect(Rect2(chimney_x, base.y - house_height - house_width * 0.34, 14.0, 30.0), Color(0.20, 0.14, 0.15))
	# Fenêtres allumées.
	var window_color := Color(1.0, 0.80, 0.38, 0.92)
	var window_y := base.y - house_height * 0.58
	draw_rect(Rect2(base.x - house_width * 0.26, window_y, house_width * 0.22, house_height * 0.26), window_color)
	draw_rect(Rect2(base.x + house_width * 0.06, window_y, house_width * 0.22, house_height * 0.26), window_color)
	# Croisillons.
	for window_x in [base.x - house_width * 0.26, base.x + house_width * 0.06]:
		draw_line(Vector2(window_x, window_y), Vector2(window_x, window_y + house_height * 0.26), Color(0.15, 0.10, 0.10), 2.0)
	# Porte.
	draw_rect(Rect2(base.x - house_width * 0.10, base.y - house_height * 0.28, house_width * 0.20, house_height * 0.28), Color(0.24, 0.15, 0.12))
