class_name ShittyStyle
extends RefCounted
## ============================================================================
##  ShittyStyle — palette, styles et fabriques d'UI de Shitty Games.
## ============================================================================
##
##  Toute l'interface (menu, overlays, mini-jeux) passe par ici. Changer une
##  couleur à cet endroit change tout le jeu : c'est le "design system" maison.
##
##  Aucune ressource externe : tout est généré en code (StyleBoxFlat), ce qui
##  garde le projet 100 % autonome et facile à modifier.
##
##  Usage :
##      var btn := ShittyStyle.make_button("JOUER")
##      var panel := PanelContainer.new()
##      panel.add_theme_stylebox_override("panel", ShittyStyle.panel_style())
## ============================================================================

# --- Palette "nuit de pub mensongère" --------------------------------------
const BG := Color(0.043, 0.033, 0.078)          # fond très sombre violacé
const PANEL := Color(0.090, 0.071, 0.153)        # carte
const PANEL_LIGHT := Color(0.133, 0.106, 0.220)  # carte survolée
const INK := Color(0.965, 0.945, 1.0)            # texte principal
const MUTED := Color(0.659, 0.612, 0.784)        # texte secondaire
const YELLOW := Color(1.0, 0.820, 0.400)         # accent principal
const PINK := Color(1.0, 0.365, 0.561)           # accent secondaire
const GREEN := Color(0.290, 0.871, 0.502)        # succès
const RED := Color(1.0, 0.361, 0.361)            # échec
const BLUE := Color(0.361, 0.784, 1.0)           # info
const DARK_INK := Color(0.055, 0.039, 0.102)     # texte sur fond clair


# ===========================================================================
#  STYLEBOX
# ===========================================================================
static func panel_style(
	bg: Color = PANEL,
	radius: int = 26,
	border_color: Color = Color(1, 1, 1, 0.07),
	border_width: int = 2
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.set_border_width_all(border_width)
	style.border_color = border_color
	style.content_margin_left = 22.0
	style.content_margin_right = 22.0
	style.content_margin_top = 18.0
	style.content_margin_bottom = 18.0
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 12
	style.shadow_offset = Vector2(0, 6)
	return style


static func button_style(bg: Color, radius: int = 18) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.content_margin_left = 26.0
	style.content_margin_right = 26.0
	style.content_margin_top = 16.0
	style.content_margin_bottom = 16.0
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 4)
	return style


static func flat_style(bg: Color, radius: int = 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	return style


# ===========================================================================
#  FABRIQUES DE CONTRÔLES
# ===========================================================================
## Bouton "chunky" prêt à cliquer, avec des retours visuels au survol/appui.
static func make_button(
	text: String,
	bg: Color = YELLOW,
	fg: Color = DARK_INK,
	font_size: int = 28,
	min_height: float = 70.0
) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, min_height)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", fg)
	button.add_theme_color_override("font_hover_color", fg)
	button.add_theme_color_override("font_pressed_color", fg)
	button.add_theme_color_override("font_focus_color", fg)

	button.add_theme_stylebox_override("normal", button_style(bg))
	button.add_theme_stylebox_override("hover", button_style(bg.lightened(0.14)))
	button.add_theme_stylebox_override("pressed", button_style(bg.darkened(0.12)))
	button.add_theme_stylebox_override("focus", button_style(bg.lightened(0.06)))

	var disabled := button_style(bg.darkened(0.55))
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_disabled_color", Color(fg.r, fg.g, fg.b, 0.45))
	return button


static func make_label(
	text: String,
	font_size: int = 28,
	color: Color = INK,
	alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER,
	with_outline: bool = false
) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if with_outline:
		label.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
		label.add_theme_constant_override("outline_size", 10)
	return label


## Texte d'étoiles : ★★☆ par défaut. Retombe sur *** si la police n'a pas
## le glyphe étoile (utile en headless / plateformes exotiques).
static func stars_text(stars: int, total: int = 3) -> String:
	var filled := maxi(0, mini(stars, total))
	if _font_supports_star():
		return "★".repeat(filled) + "☆".repeat(total - filled)
	return "*".repeat(filled) + "-".repeat(total - filled)


static func format_score(value: int) -> String:
	var digits := str(maxi(0, value))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = " " + out
	return out


static func _font_supports_star() -> bool:
	var font: Font = ThemeDB.fallback_font
	return font != null and font.has_char(0x2605) and font.has_char(0x2606)
