class_name OnboardingGuide
extends Control
## ============================================================================
##  OnboardingGuide — guide pas-à-pas des premières secondes (v2.1).
## ============================================================================
##  Réponse au retour utilisateur réel : « TAPE UNE PERCHE » n'était pas
##  compris. Le guide parle maintenant d'EMPLACEMENTS LIBRES SUR LA PALISSADE,
##  les montre explicitement, et accompagne le joueur en 3 étapes :
##    1. l'emplacement (en haut) est entouré + une flèche y pointe,
##    2. la carte OIE RECRUE offerte est entourée (en bas),
##    3. après le placement : « elle tire toute seule, achète-en d'autres ».
##
##  Rien n'est bloqué : le panneau est en MOUSE_FILTER_IGNORE, seul le bouton
##  "OK" est cliquable pour passer le tutoriel. Tout est dessiné en code.
## ============================================================================

signal skipped

const PANEL_HEIGHT := 196.0
const PANEL_WIDTH := 660.0

var _title_text: String = ""
var _body_text: String = ""
var _extra_text: String = ""
var _accent: Color = ShittyStyle.YELLOW
var _target_rect: Rect2 = Rect2()
var _time: float = 0.0
var _active: bool = false

var _title_label: Label
var _body_label: Label
var _extra_label: Label
var _ok_button: Button
var _panel_rect: Rect2 = Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_title_label = ShittyStyle.make_label("", 25, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title_label)

	_body_label = ShittyStyle.make_label("", 19, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body_label)

	_extra_label = ShittyStyle.make_label("", 15, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	_extra_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_extra_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_extra_label)

	_ok_button = ShittyStyle.make_button("OK", ShittyStyle.GREEN, ShittyStyle.DARK_INK, 22, 64)
	_ok_button.name = "GuideOk"
	_ok_button.focus_mode = Control.FOCUS_NONE
	_ok_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_ok_button.pressed.connect(_on_ok_pressed)
	add_child(_ok_button)

	visible = false


## Configure une étape du guide. target_rect est en coordonnées du mini-jeu.
func set_step(
	step: int,
	target_rect: Rect2,
	title: String,
	body: String,
	extra: String,
	accent: Color
) -> void:
	_target_rect = target_rect
	_title_text = title
	_body_text = body
	_extra_text = extra
	_accent = accent
	_title_label.text = title
	_body_label.text = body
	_extra_label.text = extra
	_active = true
	_time = 0.0
	visible = true
	modulate.a = 1.0
	_layout()
	queue_redraw()


func dismiss() -> void:
	if not visible:
		return
	_active = false
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.22)
	tween.tween_callback(func() -> void: visible = false)


func advance(delta: float) -> void:
	if not visible:
		return
	_time += delta
	queue_redraw()


func _on_ok_pressed() -> void:
	skipped.emit()
	dismiss()


## Recalcule le panneau et les labels (appelé au resize / changement d'étape).
func _layout() -> void:
	if not is_inside_tree():
		return
	var width: float = size.x
	var height: float = size.y
	if width < 80.0 or height < 80.0:
		return

	var panel_width := minf(PANEL_WIDTH, width - 60.0)
	var panel_x := (width - panel_width) * 0.5
	# Le panneau est au milieu bas de l'écran de jeu, sous les emplacements
	# du haut et au-dessus de la barre de construction du bas.
	var panel_y := clampf(height * 0.50, 420.0, height - 440.0)
	_panel_rect = Rect2(panel_x, panel_y, panel_width, PANEL_HEIGHT)

	_title_label.position = _panel_rect.position + Vector2(24.0, 16.0)
	_title_label.size = Vector2(panel_width - 48.0, 34.0)

	_body_label.position = _panel_rect.position + Vector2(24.0, 54.0)
	_body_label.size = Vector2(panel_width - 170.0, 78.0)

	_extra_label.position = _panel_rect.position + Vector2(24.0, 138.0)
	_extra_label.size = Vector2(panel_width - 48.0, 40.0)

	_ok_button.position = _panel_rect.position + Vector2(panel_width - 142.0, 116.0)
	_ok_button.size = Vector2(120.0, 64.0)


func _draw() -> void:
	if not _active or _panel_rect.size.x < 10.0:
		return

	var pulse := 0.5 + 0.5 * sin(_time * 4.0)
	var target_center := _target_rect.position + _target_rect.size * 0.5
	var panel := _panel_rect

	# --- Panneau de texte --------------------------------------------------
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.055, 0.045, 0.105, 0.94)
	panel_style.set_corner_radius_all(22)
	panel_style.set_border_width_all(3)
	panel_style.border_color = Color(_accent.r, _accent.g, _accent.b, 0.75)
	draw_style_box(panel_style, panel)
	draw_line(panel.position + Vector2(24.0, 44.0), panel.position + Vector2(panel.size.x - 24.0, 44.0),
		Color(_accent.r, _accent.g, _accent.b, 0.20), 2.0)

	# --- Halo + anneau autour de la cible --------------------------------
	var radius := maxf(34.0, maxf(_target_rect.size.x, _target_rect.size.y) * 0.5 + 16.0)
	draw_circle(target_center, radius, Color(_accent.r, _accent.g, _accent.b, 0.10 + 0.06 * pulse))
	draw_arc(target_center, radius, 0.0, TAU, 48,
		Color(_accent.r, _accent.g, _accent.b, 0.85), 4.0, true)
	draw_arc(target_center, radius + 6.0, 0.0, TAU, 48,
		Color(_accent.r, _accent.g, _accent.b, 0.30), 2.0, true)

	# --- Flèche qui pointe vers la cible ---------------------------------
	var target_above := target_center.y < panel.position.y
	var base_point: Vector2
	var tip_point := target_center
	if target_above:
		base_point = Vector2(clampf(target_center.x, panel.position.x + 60.0,
			panel.position.x + panel.size.x - 60.0), panel.position.y - 6.0)
		tip_point = target_center + Vector2(0.0, radius + 8.0)
	else:
		base_point = Vector2(clampf(target_center.x, panel.position.x + 60.0,
			panel.position.x + panel.size.x - 60.0), panel.position.y + panel.size.y + 6.0)
		tip_point = target_center - Vector2(0.0, radius + 8.0)

	var bob := sin(_time * 5.0) * 5.0
	var arrow_color := Color(_accent.r, _accent.g, _accent.b, 0.90)
	if target_above:
		base_point.y += bob
	else:
		base_point.y -= bob
	draw_line(base_point, tip_point, arrow_color, 5.0)
	# Tête de flèche.
	var direction := (tip_point - base_point).normalized()
	var normal := Vector2(-direction.y, direction.x)
	draw_colored_polygon(PackedVector2Array([
		tip_point,
		tip_point - direction * 22.0 + normal * 13.0,
		tip_point - direction * 22.0 - normal * 13.0,
	]), arrow_color)
