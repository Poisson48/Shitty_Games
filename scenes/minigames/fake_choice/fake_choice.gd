class_name FakeChoice
extends MinigameBase
## ============================================================================
##  LE FAUX CHOIX 3.0 — "La règle est un secret".
## ============================================================================
##
##  La règle cachée n'est JAMAIS affichée pendant le jeu : c'est au joueur de
##  la DÉDUIRE. Chaque dilemme affiche la fiche produit des deux options
##  (valeur, taille, vivant, couleur) ; une seule respecte la règle secrète.
##
##  BOUCLE : Facile 3 / Normal 4 / Expert 5 dilemmes tirés au sort.
##    - Bonne réponse -> "BON", +points, la boucle continue.
##    - Mauvaise réponse -> LEÇON (la bonne option + ses attributs), indice
##      ajouté au CARNET DE LA PUB (persistant), puis la boucle recommence dans
##      un ordre différent ("LA PUB RECOMMENCE"). Compteur de boucle +1.
##    - Boucle terminée sans erreur -> panneau "DEVINE LA RÈGLE" avec 3/4/5
##      propositions : bonne réponse = révélation + finish(true) ; mauvaise =
##      "PUB : MAUVAISE RÉPONSE" puis nouvelle boucle, sans défaite.
##
##  FAIRNESS : après 2 mauvaises propositions, l'action "INDICE (PUB)" élimine
##  une proposition fausse (1-2 charges selon la difficulté). Jamais de
##  révélation directe. Au-delà de 8 boucles, la pub donne la règle et la partie
##  se termine avec un score faible (fin(true) garantie, garde-fou ~238 s).
##
##  Score : points par bonne réponse + bonus de boucle propre + bonus de
##  déduction, moins des pénalités par boucle ratée / proposition fausse.
##  Étoiles par difficulté : 3 étoiles = résoudre vite et proprement.
##  Le joueur ne perd JAMAIS : finish(true) une seule fois.
##
##  Tout est dessiné en code (aucun asset, aucun emoji) et tout se joue au
##  doigt sur 720x1280 portrait.
## ============================================================================

const ScenarioData := preload("res://scenes/minigames/fake_choice/fake_choice_scenarios.gd")

# ---------------------------------------------------------------------------
#  RÉGLAGES / ÉQUILIBRAGE
# ---------------------------------------------------------------------------
const SELECT_TIME := 8.0       # choix de difficulté (défaut Normal après 8 s)
const CHOICE_TIME := 5.0       # timer d'un dilemme (secondes)
const BON_TIME := 0.9          # feedback "BON" avant le dilemme suivant
const LESSON_AUTO_TIME := 4.0  # fin de la leçon si le joueur ne clique pas
const RESTART_TIME := 1.4      # transition "LA PUB RECOMMENCE"
const GUESS_WRONG_TIME := 2.0  # feedback "PUB : MAUVAISE RÉPONSE"
const REVEAL_RULE_TIME := 2.5  # affichage de la révélation avant le résultat
const FINISH_DELAY := 2.5      # délai d'animation de fin (révélation lisible)
const HARD_LIMIT := 236.0      # garde-fou : fin forcée avant 240 s
const MAX_LOOPS := 8           # au-delà, la pub donne la réponse
const CARNET_MAX_CLUES := 10   # indices conservés en mémoire
const CARNET_SHOW_CLUES := 6   # indices affichés dans le carnet

const POINTS_CORRECT_BASE := 20    # points pour une bonne réponse
const POINTS_STREAK_STEP := 10     # bonus par niveau de série dans la boucle
const LOOP_CLEAR_BONUS := 100      # bonus pour une boucle terminée proprement
const GUESS_BONUS := 300           # bonus pour avoir démasqué la règle
const FIRST_LOOP_BONUS := 600      # bonus si résolu en une seule boucle
const LOOP_RESTART_PENALTY := 100  # pénalité par boucle ratée
const WRONG_GUESS_PENALTY := 150   # pénalité par mauvaise proposition

# ---------------------------------------------------------------------------
#  ÉTAPES
# ---------------------------------------------------------------------------
enum Step { SELECT, DILEMMA, BON, LESSON, RESTART, GUESS, GUESS_WRONG, REVEAL_RULE, CARNET, DONE }


# ============================================================================
#  ICÔNES DESSINÉES EN CODE (12 variantes, aucune texture)
# ============================================================================
class IconView extends Control:
	const GOLD := Color(0.98, 0.76, 0.26)
	const GOLD_DEEP := Color(0.66, 0.42, 0.09)
	const GOLD_LIGHT := Color(1.0, 0.90, 0.50)
	const CREAM := Color(0.97, 0.92, 0.82)
	const BROWN := Color(0.58, 0.36, 0.22)
	const BROWN_DARK := Color(0.34, 0.20, 0.12)
	const INK := Color(0.10, 0.07, 0.12)
	const SKIN := Color(1.0, 0.84, 0.70)
	const ORANGE := Color(0.98, 0.65, 0.35)
	const RED := Color(1.0, 0.35, 0.35)
	const BLUE := Color(0.35, 0.65, 1.0)

	## Clé d'icône (StringName) définie dans fake_choice_scenarios.gd.
	var kind: StringName = &"chest":
		set(value):
			kind = value
			queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 8.0 or h < 8.0:
			return
		match kind:
			&"chest":
				_paint_chest(w, h)
			&"dog":
				_paint_dog(w, h)
			&"baby":
				_paint_baby(w, h)
			&"toaster":
				_paint_toaster(w, h)
			&"wire_red":
				_paint_wires(w, h, RED)
			&"wire_blue":
				_paint_wires(w, h, BLUE)
			&"money_100":
				_paint_money_100(w, h)
			&"money_million":
				_paint_money_million(w, h)
			&"cat":
				_paint_cat(w, h)
			&"cake":
				_paint_cake(w, h)
			&"planet":
				_paint_planet(w, h)
			&"wifi":
				_paint_wifi(w, h)
			&"tower":
				_paint_tower(w, h)
			&"antenna":
				_paint_antenna(w, h)
			&"button_red":
				_paint_button(w, h, ShittyStyle.RED)
			&"button_green":
				_paint_button(w, h, ShittyStyle.GREEN)
			&"pill_blue":
				_paint_pill(w, h, ShittyStyle.BLUE)
			&"pill_red":
				_paint_pill(w, h, ShittyStyle.RED)
			&"fish":
				_paint_fish(w, h)
			&"pizza":
				_paint_pizza(w, h)
			&"candle":
				_paint_candle(w, h)
			&"gift":
				_paint_gift(w, h)

	# --- Utilitaires de dessin ---------------------------------------------
	func _style_of(bg: Color, radius: int, border: Color = Color(0, 0, 0, 0), border_w: int = 0) -> StyleBoxFlat:
		var style := StyleBoxFlat.new()
		style.bg_color = bg
		style.set_corner_radius_all(radius)
		if border_w > 0:
			style.set_border_width_all(border_w)
			style.border_color = border
		return style

	func _blob(rect: Rect2, bg: Color, radius: int, border: Color = Color(0, 0, 0, 0), border_w: int = 0) -> void:
		draw_style_box(_style_of(bg, radius, border, border_w), rect)

	func _sparkle(center: Vector2, radius: float) -> void:
		var points := PackedVector2Array([
			center + Vector2(0.0, -radius),
			center + Vector2(radius * 0.22, -radius * 0.22),
			center + Vector2(radius, 0.0),
			center + Vector2(radius * 0.22, radius * 0.22),
			center + Vector2(0.0, radius),
			center + Vector2(-radius * 0.22, radius * 0.22),
			center + Vector2(-radius, 0.0),
			center + Vector2(-radius * 0.22, -radius * 0.22),
		])
		draw_colored_polygon(points, Color(1.0, 0.97, 0.75, 0.95))

	func _center_text(text: String, center: Vector2, font_size: int, color: Color) -> void:
		var font: Font = ThemeDB.fallback_font
		if font == null:
			return
		var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(
			font,
			Vector2(center.x - text_width * 0.5, center.y + font_size * 0.35),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			font_size,
			color
		)

	# --- 1. Coffre au trésor -------------------------------------------------
	func _paint_chest(w: float, h: float) -> void:
		draw_circle(Vector2(w * 0.5, h * 0.55), minf(w, h) * 0.48, Color(1.0, 0.82, 0.30, 0.13))
		_blob(Rect2(w * 0.14, h * 0.86, w * 0.72, h * 0.09), Color(0, 0, 0, 0.30), 8)
		var body := Rect2(w * 0.19, h * 0.44, w * 0.62, h * 0.44)
		_blob(body, GOLD_DEEP, 10, INK, 2)
		_blob(Rect2(body.position + Vector2(4.0, 4.0), body.size - Vector2(8.0, 8.0)), GOLD, 8)
		_blob(Rect2(w * 0.27, h * 0.46, w * 0.055, h * 0.40), GOLD_LIGHT, 3)
		_blob(Rect2(w * 0.675, h * 0.46, w * 0.055, h * 0.40), GOLD_LIGHT, 3)
		_blob(Rect2(w * 0.455, h * 0.54, w * 0.09, h * 0.16), INK, 4)
		draw_circle(Vector2(w * 0.5, h * 0.595), w * 0.016, GOLD_LIGHT)
		_blob(Rect2(w * 0.14, h * 0.24, w * 0.72, h * 0.23), GOLD_DEEP, 12, INK, 2)
		_blob(Rect2(w * 0.16, h * 0.26, w * 0.68, h * 0.18), GOLD, 10)
		_blob(Rect2(w * 0.455, h * 0.26, w * 0.09, h * 0.20), GOLD_LIGHT, 3)
		_sparkle(Vector2(w * 0.82, h * 0.20), w * 0.05)
		_sparkle(Vector2(w * 0.16, h * 0.44), w * 0.028)

	# --- 2. Chien ------------------------------------------------------------
	func _paint_dog(w: float, h: float) -> void:
		draw_circle(Vector2(w * 0.5, h * 0.56), minf(w, h) * 0.48, Color(1.0, 0.55, 0.35, 0.10))
		_blob(Rect2(w * 0.18, h * 0.90, w * 0.64, h * 0.08), Color(0, 0, 0, 0.28), 8)
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.24, h * 0.58),
			Vector2(w * 0.09, h * 0.34),
			Vector2(w * 0.32, h * 0.50),
		]), BROWN)
		_blob(Rect2(w * 0.22, h * 0.46, w * 0.48, h * 0.40), CREAM, 18, BROWN_DARK, 3)
		_blob(Rect2(w * 0.30, h * 0.48, w * 0.20, h * 0.18), BROWN, 12)
		_blob(Rect2(w * 0.27, h * 0.80, w * 0.11, h * 0.16), CREAM, 6, BROWN_DARK, 2)
		_blob(Rect2(w * 0.56, h * 0.80, w * 0.11, h * 0.16), CREAM, 6, BROWN_DARK, 2)
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.56, h * 0.24),
			Vector2(w * 0.47, h * 0.05),
			Vector2(w * 0.67, h * 0.17),
		]), BROWN)
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.70, h * 0.17),
			Vector2(w * 0.81, h * 0.04),
			Vector2(w * 0.83, h * 0.25),
		]), BROWN)
		draw_circle(Vector2(w * 0.66, h * 0.38), w * 0.19, CREAM)
		draw_circle(Vector2(w * 0.79, h * 0.44), w * 0.095, CREAM)
		draw_circle(Vector2(w * 0.86, h * 0.42), w * 0.033, INK)
		draw_circle(Vector2(w * 0.625, h * 0.33), w * 0.027, INK)
		draw_circle(Vector2(w * 0.715, h * 0.33), w * 0.027, INK)
		draw_circle(Vector2(w * 0.63, h * 0.325), w * 0.009, Color.WHITE)
		draw_circle(Vector2(w * 0.72, h * 0.325), w * 0.009, Color.WHITE)
		draw_line(Vector2(w * 0.52, h * 0.52), Vector2(w * 0.62, h * 0.56), ShittyStyle.PINK, 5.0)
		draw_circle(Vector2(w * 0.57, h * 0.575), w * 0.033, ShittyStyle.YELLOW)

	# --- 3. Bébé -------------------------------------------------------------
	func _paint_baby(w: float, h: float) -> void:
		draw_circle(Vector2(w * 0.5, h * 0.5), minf(w, h) * 0.46, Color(1.0, 0.6, 0.75, 0.10))
		# Corps emmailloté
		_blob(Rect2(w * 0.30, h * 0.58, w * 0.40, h * 0.30), Color(0.68, 0.85, 1.0), 16, Color(0.20, 0.38, 0.60), 2)
		draw_line(Vector2(w * 0.34, h * 0.62), Vector2(w * 0.66, h * 0.66), Color(0.45, 0.62, 0.85), 3.0)
		draw_line(Vector2(w * 0.34, h * 0.72), Vector2(w * 0.66, h * 0.76), Color(0.45, 0.62, 0.85), 3.0)
		# Tête
		draw_circle(Vector2(w * 0.5, h * 0.40), w * 0.23, SKIN)
		# Mèches brunes
		for i in 3:
			draw_circle(Vector2(w * (0.41 + 0.09 * float(i)), h * 0.19), w * 0.035, BROWN)
		# Yeux
		draw_circle(Vector2(w * 0.43, h * 0.40), w * 0.026, INK)
		draw_circle(Vector2(w * 0.57, h * 0.40), w * 0.026, INK)
		draw_circle(Vector2(w * 0.435, h * 0.393), w * 0.009, Color.WHITE)
		draw_circle(Vector2(w * 0.565, h * 0.393), w * 0.009, Color.WHITE)
		# Tétine
		draw_circle(Vector2(w * 0.5, h * 0.51), w * 0.055, ShittyStyle.PINK)
		draw_circle(Vector2(w * 0.5, h * 0.51), w * 0.022, CREAM)

	# --- 4. Grille-pain ------------------------------------------------------
	func _paint_toaster(w: float, h: float) -> void:
		_blob(Rect2(w * 0.14, h * 0.86, w * 0.72, h * 0.08), Color(0, 0, 0, 0.26), 8)
		# Tranches de pain qui dépassent
		_blob(Rect2(w * 0.30, h * 0.22, w * 0.16, h * 0.24), Color(0.95, 0.78, 0.45), 8, BROWN_DARK, 2)
		_blob(Rect2(w * 0.54, h * 0.16, w * 0.16, h * 0.30), Color(0.95, 0.78, 0.45), 8, BROWN_DARK, 2)
		# Corps métallique
		_blob(Rect2(w * 0.20, h * 0.40, w * 0.60, h * 0.42), Color(0.80, 0.83, 0.88), 14, Color(0.32, 0.36, 0.44), 3)
		_blob(Rect2(w * 0.29, h * 0.44, w * 0.42, h * 0.04), Color(0.22, 0.24, 0.30), 3)
		# Levier + bouton
		_blob(Rect2(w * 0.74, h * 0.54, w * 0.06, h * 0.16), Color(0.35, 0.38, 0.45), 4)
		_blob(Rect2(w * 0.77, h * 0.51, w * 0.10, h * 0.06), ShittyStyle.RED, 4)
		draw_circle(Vector2(w * 0.30, h * 0.72), w * 0.025, ShittyStyle.GREEN)
		# Petite fumée
		draw_circle(Vector2(w * 0.66, h * 0.12), w * 0.035, Color(0.75, 0.75, 0.80, 0.55))
		draw_circle(Vector2(w * 0.72, h * 0.06), w * 0.028, Color(0.75, 0.75, 0.80, 0.40))

	# --- 5-6. Fils rouge / bleu ---------------------------------------------
	func _paint_wires(w: float, h: float, highlight: Color) -> void:
		# Boîtier + écran
		_blob(Rect2(w * 0.24, h * 0.44, w * 0.52, h * 0.42), Color(0.22, 0.23, 0.28), 12, Color(0.08, 0.08, 0.10), 2)
		_blob(Rect2(w * 0.32, h * 0.52, w * 0.18, h * 0.12), Color(0.20, 0.80, 0.40), 4)
		draw_circle(Vector2(w * 0.66, h * 0.58), w * 0.035, Color(0.95, 0.30, 0.30))
		_blob(Rect2(w * 0.30, h * 0.76, w * 0.16, h * 0.03), Color(0.55, 0.58, 0.66), 3)
		_blob(Rect2(w * 0.54, h * 0.76, w * 0.16, h * 0.03), Color(0.55, 0.58, 0.66), 3)
		# Les deux fils
		var wire_red := PackedVector2Array([
			Vector2(w * 0.38, h * 0.46),
			Vector2(w * 0.30, h * 0.32),
			Vector2(w * 0.38, h * 0.18),
			Vector2(w * 0.34, h * 0.06),
		])
		var wire_blue := PackedVector2Array([
			Vector2(w * 0.62, h * 0.46),
			Vector2(w * 0.70, h * 0.30),
			Vector2(w * 0.62, h * 0.16),
			Vector2(w * 0.66, h * 0.06),
		])
		draw_polyline(wire_red, RED, 7.0)
		draw_polyline(wire_blue, BLUE, 7.0)
		# Le fil choisi est plus épais et brillant
		var highlighted := wire_red if highlight == RED else wire_blue
		draw_polyline(highlighted, highlight, 11.0)
		draw_circle(highlighted[highlighted.size() - 1], w * 0.03, highlight)
		draw_circle(highlighted[highlighted.size() - 1], w * 0.014, Color.WHITE)
		# Ciseaux
		draw_line(Vector2(w * 0.42, h * 0.10), Vector2(w * 0.48, h * 0.30), Color(0.88, 0.90, 0.95), 5.0)
		draw_line(Vector2(w * 0.58, h * 0.10), Vector2(w * 0.52, h * 0.30), Color(0.88, 0.90, 0.95), 5.0)
		draw_circle(Vector2(w * 0.44, h * 0.075), w * 0.025, Color(0.60, 0.63, 0.70))
		draw_circle(Vector2(w * 0.56, h * 0.075), w * 0.025, Color(0.60, 0.63, 0.70))

	# --- 7. Billet de 100 € --------------------------------------------------
	func _paint_money_100(w: float, h: float) -> void:
		_blob(Rect2(w * 0.12, h * 0.34, w * 0.76, h * 0.36), Color(0.55, 0.78, 0.55), 10, Color(0.20, 0.42, 0.24), 3)
		_blob(Rect2(w * 0.18, h * 0.38, w * 0.10, h * 0.28), Color(0.86, 0.95, 0.86), 4)
		_blob(Rect2(w * 0.72, h * 0.38, w * 0.10, h * 0.28), Color(0.86, 0.95, 0.86), 4)
		draw_circle(Vector2(w * 0.5, h * 0.52), w * 0.11, Color(0.35, 0.60, 0.40))
		draw_circle(Vector2(w * 0.5, h * 0.52), w * 0.085, Color(0.72, 0.90, 0.72))
		_center_text("100", Vector2(w * 0.5, h * 0.52), int(h * 0.13), Color(0.12, 0.28, 0.16))
		_sparkle(Vector2(w * 0.84, h * 0.28), w * 0.045)
		_sparkle(Vector2(w * 0.16, h * 0.76), w * 0.030)
		draw_circle(Vector2(w * 0.5, h * 0.79), w * 0.028, ShittyStyle.YELLOW)

	# --- 8. Le million -------------------------------------------------------
	func _paint_money_million(w: float, h: float) -> void:
		_blob(Rect2(w * 0.14, h * 0.84, w * 0.72, h * 0.07), Color(0, 0, 0, 0.22), 6)
		for i in 3:
			var top := h * (0.56 + 0.09 * float(i))
			_blob(Rect2(w * 0.16, top, w * 0.68, h * 0.15), Color(0.52, 0.76, 0.52), 8, Color(0.18, 0.40, 0.22), 2)
			_blob(Rect2(w * 0.18, top + 3.0, w * 0.64, h * 0.03), Color(0.75, 0.92, 0.75), 3)
		_blob(Rect2(w * 0.44, h * 0.60, w * 0.12, h * 0.34), Color(0.95, 0.85, 0.40), 4, GOLD_DEEP, 2)
		# Tas doré + "1M"
		_blob(Rect2(w * 0.24, h * 0.34, w * 0.52, h * 0.20), Color(0.98, 0.82, 0.35), 10, GOLD_DEEP, 3)
		_center_text("1M", Vector2(w * 0.5, h * 0.44), int(h * 0.15), Color(0.35, 0.22, 0.02))
		_sparkle(Vector2(w * 0.82, h * 0.30), w * 0.05)
		_sparkle(Vector2(w * 0.18, h * 0.28), w * 0.035)
		_sparkle(Vector2(w * 0.78, h * 0.56), w * 0.028)

	# --- 9. Chat -------------------------------------------------------------
	func _paint_cat(w: float, h: float) -> void:
		draw_circle(Vector2(w * 0.5, h * 0.56), minf(w, h) * 0.46, Color(1.0, 0.6, 0.3, 0.10))
		_blob(Rect2(w * 0.20, h * 0.88, w * 0.60, h * 0.07), Color(0, 0, 0, 0.24), 6)
		# Queue
		var tail := PackedVector2Array([
			Vector2(w * 0.74, h * 0.76),
			Vector2(w * 0.90, h * 0.60),
			Vector2(w * 0.86, h * 0.42),
		])
		draw_polyline(tail, ORANGE, 10.0)
		# Corps + pattes
		_blob(Rect2(w * 0.26, h * 0.52, w * 0.46, h * 0.32), ORANGE, 16, BROWN_DARK, 2)
		_blob(Rect2(w * 0.30, h * 0.80, w * 0.12, h * 0.13), ORANGE, 6, BROWN_DARK, 2)
		_blob(Rect2(w * 0.56, h * 0.80, w * 0.12, h * 0.13), ORANGE, 6, BROWN_DARK, 2)
		# Tête + oreilles
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.33, h * 0.22),
			Vector2(w * 0.28, h * 0.03),
			Vector2(w * 0.46, h * 0.16),
		]), ORANGE)
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.54, h * 0.16),
			Vector2(w * 0.72, h * 0.03),
			Vector2(w * 0.67, h * 0.22),
		]), ORANGE)
		draw_circle(Vector2(w * 0.5, h * 0.32), w * 0.21, ORANGE)
		# Rayures du front
		draw_line(Vector2(w * 0.44, h * 0.14), Vector2(w * 0.44, h * 0.20), BROWN_DARK, 3.0)
		draw_line(Vector2(w * 0.50, h * 0.12), Vector2(w * 0.50, h * 0.18), BROWN_DARK, 3.0)
		draw_line(Vector2(w * 0.56, h * 0.14), Vector2(w * 0.56, h * 0.20), BROWN_DARK, 3.0)
		# Yeux verts
		draw_circle(Vector2(w * 0.42, h * 0.31), w * 0.035, Color(0.25, 0.90, 0.45))
		draw_circle(Vector2(w * 0.58, h * 0.31), w * 0.035, Color(0.25, 0.90, 0.45))
		draw_line(Vector2(w * 0.42, h * 0.29), Vector2(w * 0.42, h * 0.33), INK, 3.0)
		draw_line(Vector2(w * 0.58, h * 0.29), Vector2(w * 0.58, h * 0.33), INK, 3.0)
		# Nez + moustaches
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.47, h * 0.38),
			Vector2(w * 0.53, h * 0.38),
			Vector2(w * 0.50, h * 0.41),
		]), ShittyStyle.PINK)
		for i in 2:
			var y := h * (0.36 + 0.03 * float(i))
			draw_line(Vector2(w * 0.30, y), Vector2(w * 0.42, y + 2.0), BROWN_DARK, 2.0)
			draw_line(Vector2(w * 0.70, y), Vector2(w * 0.58, y + 2.0), BROWN_DARK, 2.0)

	# --- 10. Gâteau ----------------------------------------------------------
	func _paint_cake(w: float, h: float) -> void:
		draw_circle(Vector2(w * 0.5, h * 0.55), minf(w, h) * 0.40, Color(1.0, 0.7, 0.8, 0.12))
		_blob(Rect2(w * 0.10, h * 0.84, w * 0.80, h * 0.07), Color(0.84, 0.85, 0.92), 8)
		# Étage du bas
		_blob(Rect2(w * 0.16, h * 0.60, w * 0.68, h * 0.21), Color(0.95, 0.72, 0.78), 10, BROWN_DARK, 2)
		# Étage du haut
		_blob(Rect2(w * 0.22, h * 0.44, w * 0.56, h * 0.17), Color(0.72, 0.45, 0.30), 8, BROWN_DARK, 2)
		# Glaçage
		_blob(Rect2(w * 0.20, h * 0.37, w * 0.60, h * 0.10), Color(1.0, 0.93, 0.93), 8)
		for i in 5:
			draw_circle(Vector2(w * (0.26 + 0.12 * float(i)), h * 0.475), w * 0.028, Color(1.0, 0.93, 0.93))
		# Bougie + flamme
		_blob(Rect2(w * 0.47, h * 0.16, w * 0.05, h * 0.20), Color(0.95, 0.35, 0.50), 3)
		draw_circle(Vector2(w * 0.495, h * 0.105), w * 0.032, Color(1.0, 0.80, 0.20, 0.95))
		draw_circle(Vector2(w * 0.495, h * 0.125), w * 0.016, Color(1.0, 0.45, 0.15))
		# Cerise
		draw_circle(Vector2(w * 0.34, h * 0.35), w * 0.030, ShittyStyle.RED)
		draw_circle(Vector2(w * 0.66, h * 0.35), w * 0.030, ShittyStyle.RED)

	# --- 11. Planète ---------------------------------------------------------
	func _paint_planet(w: float, h: float) -> void:
		var center := Vector2(w * 0.5, h * 0.52)
		var radius := minf(w, h) * 0.26
		# Anneau (ellipse dessinée en polyligne, derrière puis devant)
		var ring_back := PackedVector2Array()
		for i in 41:
			var angle := TAU * float(i) / 40.0
			ring_back.append(center + Vector2(cos(angle) * radius * 1.9, sin(angle) * radius * 0.55))
		draw_polyline(ring_back, Color(0.95, 0.85, 0.55, 0.85), 7.0)
		# Planète
		draw_circle(center, radius, Color(0.24, 0.52, 0.95))
		draw_circle(center + Vector2(-radius * 0.25, -radius * 0.20), radius * 0.55, Color(0.32, 0.62, 1.0))
		draw_circle(center + Vector2(radius * 0.35, radius * 0.05), radius * 0.32, Color(0.29, 0.72, 0.42))
		draw_circle(center + Vector2(-radius * 0.30, radius * 0.35), radius * 0.22, Color(0.29, 0.72, 0.42))
		# Anneau avant (moitié basse par-dessus)
		var ring_front := PackedVector2Array()
		for i in 21:
			var angle := PI + PI * float(i) / 20.0
			ring_front.append(center + Vector2(cos(angle) * radius * 1.9, sin(angle) * radius * 0.55))
		draw_polyline(ring_front, Color(0.98, 0.90, 0.62), 7.0)
		# Étoiles
		_sparkle(Vector2(w * 0.14, h * 0.18), w * 0.045)
		_sparkle(Vector2(w * 0.86, h * 0.24), w * 0.035)
		_sparkle(Vector2(w * 0.78, h * 0.80), w * 0.028)

	# --- 12. Wifi ------------------------------------------------------------
	func _paint_wifi(w: float, h: float) -> void:
		# Onde wifi
		for i in 3:
			draw_arc(
				Vector2(w * 0.5, h * 0.52),
				w * (0.10 + 0.085 * float(i)),
				PI + 0.55,
				TAU - 0.55,
				20,
				ShittyStyle.BLUE,
				4.0
			)
		# Routeur
		_blob(Rect2(w * 0.22, h * 0.58, w * 0.56, h * 0.24), Color(0.20, 0.22, 0.28), 10, Color(0.07, 0.08, 0.11), 2)
		draw_line(Vector2(w * 0.32, h * 0.58), Vector2(w * 0.27, h * 0.36), Color(0.42, 0.45, 0.54), 5.0)
		draw_line(Vector2(w * 0.68, h * 0.58), Vector2(w * 0.73, h * 0.36), Color(0.42, 0.45, 0.54), 5.0)
		draw_circle(Vector2(w * 0.27, h * 0.35), w * 0.022, ShittyStyle.PINK)
		draw_circle(Vector2(w * 0.73, h * 0.35), w * 0.022, ShittyStyle.GREEN)
		for i in 3:
			draw_circle(Vector2(w * (0.34 + 0.07 * float(i)), h * 0.72), w * 0.020, ShittyStyle.YELLOW)
		# Petit câble
		draw_line(Vector2(w * 0.5, h * 0.82), Vector2(w * 0.5, h * 0.90), Color(0.35, 0.38, 0.46), 4.0)

	# --- 13. Tour -----------------------------------------------------------
	func _paint_tower(w: float, h: float) -> void:
		# Grue / tour en treillis, façon tour Eiffel de foire.
		var base_left := Vector2(w * 0.30, h * 0.90)
		var base_right := Vector2(w * 0.70, h * 0.90)
		var top := Vector2(w * 0.50, h * 0.10)
		draw_line(base_left, top, Color(0.62, 0.44, 0.24), 7.0)
		draw_line(base_right, top, Color(0.62, 0.44, 0.24), 7.0)
		# Traverses
		for i in 4:
			var t := 0.18 + 0.18 * float(i)
			var left := base_left.lerp(top, t)
			var right := base_right.lerp(top, t)
			draw_line(left, right, GOLD, 4.0)
		draw_line(base_left, base_right, GOLD, 5.0)
		# Plateformes
		_blob(Rect2(w * 0.36, h * 0.58, w * 0.28, h * 0.05), GOLD_LIGHT, 3)
		_blob(Rect2(w * 0.42, h * 0.34, w * 0.16, h * 0.05), GOLD_LIGHT, 3)
		# Antenne au sommet
		draw_line(top, Vector2(w * 0.5, h * 0.02), GOLD_DEEP, 4.0)
		draw_circle(Vector2(w * 0.5, h * 0.02), w * 0.022, ShittyStyle.RED)
		# Pieds
		_blob(Rect2(w * 0.24, h * 0.88, w * 0.14, h * 0.05), BROWN_DARK, 3)
		_blob(Rect2(w * 0.62, h * 0.88, w * 0.14, h * 0.05), BROWN_DARK, 3)
		_sparkle(Vector2(w * 0.80, h * 0.22), w * 0.035)

	# --- 14. Antenne ---------------------------------------------------------
	func _paint_antenna(w: float, h: float) -> void:
		# Mât
		draw_line(Vector2(w * 0.5, h * 0.92), Vector2(w * 0.5, h * 0.10), Color(0.62, 0.65, 0.72), 6.0)
		_blob(Rect2(w * 0.36, h * 0.88, w * 0.28, h * 0.06), Color(0.35, 0.38, 0.46), 4)
		# Parabole
		draw_arc(Vector2(w * 0.5, h * 0.42), w * 0.26, -0.9, 0.9, 24, Color(0.90, 0.92, 0.96), 6.0)
		draw_line(Vector2(w * 0.5, h * 0.42), Vector2(w * 0.64, h * 0.30), Color(0.55, 0.58, 0.66), 4.0)
		draw_circle(Vector2(w * 0.64, h * 0.30), w * 0.035, ShittyStyle.RED)
		# Bras + câbles
		draw_line(Vector2(w * 0.5, h * 0.60), Vector2(w * 0.24, h * 0.48), Color(0.55, 0.58, 0.66), 4.0)
		draw_line(Vector2(w * 0.5, h * 0.60), Vector2(w * 0.76, h * 0.48), Color(0.55, 0.58, 0.66), 4.0)
		# Ondes
		for i in 2:
			draw_arc(Vector2(w * 0.5, h * 0.16), w * (0.10 + 0.07 * float(i)), PI + 0.4, TAU - 0.4, 16, ShittyStyle.BLUE, 3.0)

	# --- 15-16. Boutons rouge / vert ----------------------------------------
	func _paint_button(w: float, h: float, color: Color) -> void:
		# Socle
		_blob(Rect2(w * 0.20, h * 0.52, w * 0.60, h * 0.34), Color(0.24, 0.25, 0.30), 14, Color(0.08, 0.08, 0.10), 3)
		_blob(Rect2(w * 0.26, h * 0.58, w * 0.48, h * 0.22), Color(0.34, 0.36, 0.42), 10)
		# Bouton bombé
		draw_circle(Vector2(w * 0.5, h * 0.44), w * 0.22, color)
		draw_circle(Vector2(w * 0.44, h * 0.38), w * 0.07, Color(1.0, 1.0, 1.0, 0.45))
		draw_circle(Vector2(w * 0.5, h * 0.44), w * 0.24, Color(0.0, 0.0, 0.0, 0.20))
		draw_circle(Vector2(w * 0.5, h * 0.43), w * 0.21, color)
		# Petit témoin lumineux
		draw_circle(Vector2(w * 0.30, h * 0.76), w * 0.022, color.lightened(0.3))
		# Fils
		draw_line(Vector2(w * 0.22, h * 0.86), Vector2(w * 0.10, h * 0.94), Color(0.30, 0.32, 0.38), 4.0)
		draw_line(Vector2(w * 0.78, h * 0.86), Vector2(w * 0.90, h * 0.94), Color(0.30, 0.32, 0.38), 4.0)

	# --- 17-18. Pilules bleue / rouge ---------------------------------------
	func _paint_pill(w: float, h: float, color: Color) -> void:
		draw_circle(Vector2(w * 0.5, h * 0.5), minf(w, h) * 0.40, Color(1.0, 1.0, 1.0, 0.06))
		# Gélule inclinée : moitié colorée + moitié crème.
		var capsule := Rect2(w * 0.24, h * 0.36, w * 0.52, h * 0.28)
		_blob(capsule, CREAM, 24, Color(0.55, 0.58, 0.66), 2)
		_blob(Rect2(w * 0.24, h * 0.36, w * 0.26, h * 0.28), color, 24)
		# Reflet
		_blob(Rect2(w * 0.30, h * 0.40, w * 0.34, h * 0.05), Color(1.0, 1.0, 1.0, 0.55), 4)
		# Petites bulles
		draw_circle(Vector2(w * 0.26, h * 0.76), w * 0.030, color)
		draw_circle(Vector2(w * 0.36, h * 0.84), w * 0.020, color)
		draw_circle(Vector2(w * 0.72, h * 0.78), w * 0.024, color)
		_sparkle(Vector2(w * 0.78, h * 0.24), w * 0.04)

	# --- 19. Poisson ---------------------------------------------------------
	func _paint_fish(w: float, h: float) -> void:
		# Corps
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.62, h * 0.30),
			Vector2(w * 0.40, h * 0.16),
			Vector2(w * 0.40, h * 0.44),
		]), ShittyStyle.BLUE.darkened(0.15))
		var body := Rect2(w * 0.24, h * 0.34, w * 0.56, h * 0.34)
		_blob(body, ShittyStyle.BLUE, 20, Color(0.15, 0.35, 0.60), 2)
		# Écailles
		draw_arc(Vector2(w * 0.44, h * 0.50), w * 0.09, -0.7, 0.7, 14, Color(1, 1, 1, 0.30), 3.0)
		draw_arc(Vector2(w * 0.56, h * 0.50), w * 0.09, -0.7, 0.7, 14, Color(1, 1, 1, 0.30), 3.0)
		# Nageoire dorsale
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.46, h * 0.34),
			Vector2(w * 0.54, h * 0.18),
			Vector2(w * 0.62, h * 0.34),
		]), ShittyStyle.BLUE.lightened(0.15))
		# Œil
		draw_circle(Vector2(w * 0.32, h * 0.46), w * 0.045, Color.WHITE)
		draw_circle(Vector2(w * 0.32, h * 0.46), w * 0.020, Color(0.10, 0.07, 0.12))
		# Bulles
		draw_circle(Vector2(w * 0.18, h * 0.30), w * 0.030, Color(1, 1, 1, 0.35))
		draw_circle(Vector2(w * 0.12, h * 0.20), w * 0.018, Color(1, 1, 1, 0.25))

	# --- 20. Pizza ----------------------------------------------------------
	func _paint_pizza(w: float, h: float) -> void:
		# Part de pizza (triangle) posée sur une assiette.
		_blob(Rect2(w * 0.10, h * 0.84, w * 0.80, h * 0.06), Color(0.84, 0.85, 0.92), 6)
		var slice_points := PackedVector2Array([
			Vector2(w * 0.50, h * 0.10),
			Vector2(w * 0.18, h * 0.84),
			Vector2(w * 0.82, h * 0.84),
		])
		draw_colored_polygon(slice_points, Color(0.98, 0.78, 0.35))
		# Croûte en bas
		_blob(Rect2(w * 0.16, h * 0.80, w * 0.68, h * 0.08), Color(0.85, 0.60, 0.30), 6)
		# Coulures de fromage
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.36, h * 0.54),
			Vector2(w * 0.44, h * 0.66),
			Vector2(w * 0.40, h * 0.78),
			Vector2(w * 0.32, h * 0.66),
		]), Color(1.0, 0.95, 0.65))
		# Pepperonis
		draw_circle(Vector2(w * 0.44, h * 0.42), w * 0.05, ShittyStyle.RED.darkened(0.1))
		draw_circle(Vector2(w * 0.58, h * 0.56), w * 0.045, ShittyStyle.RED.darkened(0.1))
		draw_circle(Vector2(w * 0.50, h * 0.70), w * 0.040, ShittyStyle.RED.darkened(0.1))
		# Vapeur
		draw_circle(Vector2(w * 0.40, h * 0.20), w * 0.030, Color(1, 1, 1, 0.30))
		draw_circle(Vector2(w * 0.60, h * 0.16), w * 0.024, Color(1, 1, 1, 0.22))

	# --- 21. Bougie ---------------------------------------------------------
	func _paint_candle(w: float, h: float) -> void:
		# Ombre + support
		draw_circle(Vector2(w * 0.5, h * 0.55), minf(w, h) * 0.40, Color(1.0, 0.8, 0.3, 0.10))
		_blob(Rect2(w * 0.28, h * 0.84, w * 0.44, h * 0.06), Color(0.45, 0.45, 0.55), 5)
		# Corps de la bougie
		_blob(Rect2(w * 0.40, h * 0.46, w * 0.20, h * 0.38), CREAM, 8, Color(0.55, 0.55, 0.62), 2)
		# Coulures de cire
		_blob(Rect2(w * 0.40, h * 0.54, w * 0.05, h * 0.12), Color(1.0, 0.98, 0.90), 4)
		_blob(Rect2(w * 0.55, h * 0.58, w * 0.05, h * 0.09), Color(1.0, 0.98, 0.90), 4)
		# Mèche
		draw_line(Vector2(w * 0.5, h * 0.46), Vector2(w * 0.5, h * 0.40), Color(0.15, 0.12, 0.1), 3.0)
		# Flamme
		draw_circle(Vector2(w * 0.5, h * 0.30), w * 0.10, Color(1.0, 0.55, 0.18, 0.95))
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.5, h * 0.12),
			Vector2(w * 0.57, h * 0.30),
			Vector2(w * 0.43, h * 0.30),
		]), Color(1.0, 0.80, 0.25, 0.95))
		draw_circle(Vector2(w * 0.5, h * 0.32), w * 0.035, Color(1.0, 0.95, 0.7))
		# Halo
		draw_circle(Vector2(w * 0.5, h * 0.30), w * 0.17, Color(1.0, 0.75, 0.30, 0.10))

	# --- 22. Cadeau ---------------------------------------------------------
	func _paint_gift(w: float, h: float) -> void:
		# Boîte
		_blob(Rect2(w * 0.18, h * 0.44, w * 0.64, h * 0.42), Color(0.92, 0.30, 0.36), 8, Color(0.45, 0.10, 0.14), 3)
		# Couvercle
		_blob(Rect2(w * 0.14, h * 0.36, w * 0.72, h * 0.12), Color(1.0, 0.40, 0.46), 6, Color(0.45, 0.10, 0.14), 2)
		# Ruban vertical + horizontal
		_blob(Rect2(w * 0.46, h * 0.36, w * 0.08, h * 0.50), Color(0.98, 0.82, 0.30), 3)
		_blob(Rect2(w * 0.18, h * 0.58, w * 0.64, h * 0.07), Color(0.98, 0.82, 0.30), 3)
		# Nœud
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.50, h * 0.36),
			Vector2(w * 0.30, h * 0.22),
			Vector2(w * 0.36, h * 0.36),
		]), Color(1.0, 0.90, 0.45))
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.50, h * 0.36),
			Vector2(w * 0.70, h * 0.22),
			Vector2(w * 0.64, h * 0.36),
		]), Color(1.0, 0.90, 0.45))
		draw_circle(Vector2(w * 0.50, h * 0.36), w * 0.05, ShittyStyle.PINK)
		# Étiquette
		_blob(Rect2(w * 0.56, h * 0.66, w * 0.18, h * 0.10), CREAM, 3, Color(0.55, 0.55, 0.62), 1)
		_sparkle(Vector2(w * 0.84, h * 0.26), w * 0.045)


# ============================================================================
#  BARRE DE TIMER DESSINÉE
# ============================================================================
class CountdownBar extends Control:
	const TRACK := Color(1.0, 1.0, 1.0, 0.12)

	var ratio: float = 1.0

	func set_ratio(value: float) -> void:
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(clamped, ratio):
			return
		ratio = clamped
		queue_redraw()

	func _draw() -> void:
		if size.x < 4.0 or size.y < 4.0:
			return
		var radius := int(size.y * 0.5)
		var track := StyleBoxFlat.new()
		track.bg_color = TRACK
		track.set_corner_radius_all(radius)
		draw_style_box(track, Rect2(Vector2.ZERO, size))
		if ratio <= 0.001:
			return
		var fill_w := maxf(size.y, size.x * ratio)
		var fill := StyleBoxFlat.new()
		fill.bg_color = _tint()
		fill.set_corner_radius_all(radius)
		draw_style_box(fill, Rect2(Vector2.ZERO, Vector2(fill_w, size.y)))

	func _tint() -> Color:
		if ratio > 0.55:
			return ShittyStyle.GREEN
		if ratio > 0.28:
			return ShittyStyle.YELLOW
		return ShittyStyle.RED


# ============================================================================
#  LIGNE DE PROGRESSION (petits losanges : résolus / en cours / à venir)
# ============================================================================
class PipsView extends Control:
	const DONE_COLOR := ShittyStyle.GREEN
	const CURRENT_COLOR := ShittyStyle.YELLOW
	const TODO_COLOR := Color(1.0, 1.0, 1.0, 0.18)
	const FAILED_COLOR := ShittyStyle.RED

	var total: int = 0
	var results: Array = []   # true = réussi, false = raté
	var current: int = -1     # index du dilemme en cours

	func set_progress(total_count: int, round_results: Array, current_index: int) -> void:
		total = total_count
		results = round_results.duplicate()
		current = current_index
		queue_redraw()

	func _draw() -> void:
		if total <= 0 or size.x < 8.0 or size.y < 8.0:
			return
		var spacing := minf(34.0, size.x / float(total + 1))
		var radius := minf(7.0, spacing * 0.28)
		var start_x := size.x * 0.5 - spacing * float(total - 1) * 0.5
		for i in total:
			var center := Vector2(start_x + spacing * float(i), size.y * 0.5)
			var color := TODO_COLOR
			if i < results.size():
				color = DONE_COLOR if results[i] else FAILED_COLOR
			elif i == current:
				color = CURRENT_COLOR
			# Losange
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0.0, -radius),
				center + Vector2(radius, 0.0),
				center + Vector2(0.0, radius),
				center + Vector2(-radius, 0.0),
			]), color)



# ============================================================================
#  ÉTAT
# ============================================================================
var _step: Step = Step.SELECT
var _step_time: float = 0.0
var _finish_issued: bool = false

# --- Difficulté / boucle ---------------------------------------------------
var _difficulty: Dictionary = {}
var _difficulty_id: StringName = &""
var _multiplier: float = 1.0
var _base_loop_length: int = 4
var _guess_option_count: int = 4
var _indice_charges: int = 0
var _loop_number: int = 1
var _loop_length: int = 4

# --- Boucle en cours (injectable par le harnais) ----------------------------
var _run_scenarios: Array = []
var _rule_id: StringName = &""
var _rule: Dictionary = {}
var _loop_round_index: int = 0
var _loop_results: Array = []
var _chosen_card: int = -1
var _is_correct: bool = false
var _forced: bool = false
var _streak: int = 0
var _total_mistakes: int = 0
var _failed_guesses: int = 0

# --- Carnet de la pub ------------------------------------------------------
var _clues: Array = []
var _resume_step: Step = Step.DILEMMA
var _resume_time: float = 0.0

# --- Déduction -------------------------------------------------------------
var _guess_options: Array = []
var _guess_eliminated: Array = []

# --- Nœuds HUD -------------------------------------------------------------
var _score_label: Label
var _loop_label: Label
var _difficulty_label: Label
var _combo_label: Label
var _mistakes_label: Label
var _title: Label
var _timer_label: Label
var _bar: CountdownBar
var _hint: Label
var _pips: PipsView
var _carnet_button: Button

# --- Choix de la difficulté ------------------------------------------------
var _select_layer: Control
var _select_cards: Array = []
var _select_timer_label: Label

# --- Cartes ----------------------------------------------------------------
var _cards: Array[Button] = []
var _card_icons: Array = []
var _card_titles: Array[Label] = []
var _card_stats: Array[Label] = []
var _card_tweens: Dictionary = {}

# --- Leçon (mauvaise réponse) ---------------------------------------------
var _lesson_layer: Control
var _lesson_title: Label
var _lesson_correct_header: Label
var _lesson_correct: Label
var _lesson_chosen_header: Label
var _lesson_chosen: Label
var _lesson_continue: Button

# --- Panneau "DEVINE LA RÈGLE" --------------------------------------------
var _guess_layer: Control
var _guess_options_box: VBoxContainer
var _guess_buttons: Array = []
var _guess_info: Label
var _indice_button: Button
var _guess_carnet_button: Button

# --- Carnet de la pub ------------------------------------------------------
var _carnet_layer: Control
var _carnet_clues_box: VBoxContainer
var _carnet_close: Button

# --- Transition "LA PUB RECOMMENCE" ---------------------------------------
var _restart_layer: Control
var _restart_title: Label

# --- Révélation finale -----------------------------------------------------
var _reveal_rule_layer: Control
var _reveal_header: Label
var _reveal_rule_label: Label
var _reveal_info: Label

# --- Overlays --------------------------------------------------------------
var _big_text: Label
var _flash_rect: ColorRect

var _flash_tween: Tween


# ============================================================================
#  CYCLE DE VIE — hooks de MinigameBase
# ============================================================================
func _on_ready() -> void:
	resized.connect(queue_redraw)
	local_score_changed.connect(_on_score_changed)

	_build_hud()
	_build_select_layer()
	_build_cards()
	_build_lesson_layer()
	_build_guess_layer()
	_build_carnet_layer()
	_build_restart_layer()
	_build_reveal_layer()
	_build_overlays()
	_reset_visuals()


func _start_game() -> void:
	_step = Step.SELECT
	_step_time = 0.0
	_finish_issued = false
	_loop_number = 1
	_loop_round_index = 0
	_loop_results.clear()
	_streak = 0
	_total_mistakes = 0
	_failed_guesses = 0
	_clues.clear()
	_guess_options.clear()
	_guess_eliminated.clear()
	_chosen_card = -1
	_is_correct = false
	_forced = false
	_resume_step = Step.DILEMMA
	_resume_time = 0.0

	# Mode production : choix de la difficulté. Mode harnais : données injectées.
	if _run_scenarios.is_empty():
		_begin_select()
	else:
		_prepare_game()


func _prepare_game() -> void:
	if _difficulty_id.is_empty():
		_difficulty_id = &"normal"
	_apply_difficulty()
	if _rule_id.is_empty():
		_rule_id = ScenarioData.make_rule(_rng)
	_rule = ScenarioData.rule_by_id(_rule_id)
	if _run_scenarios.is_empty():
		_run_scenarios = ScenarioData.make_run(_rng, _base_loop_length)
	_loop_length = _run_scenarios.size()
	_loop_number = 1
	_loop_round_index = 0
	_loop_results.clear()
	_reset_visuals()
	_sync_score_label()
	_update_loop_label()
	_begin_round()


func _on_tick(delta: float) -> void:
	_step_time += delta
	match _step:
		Step.SELECT:
			_tick_select()
		Step.DILEMMA:
			_tick_dilemma()
		Step.BON:
			_tick_bon()
		Step.LESSON:
			_tick_lesson()
		Step.RESTART:
			_tick_restart()
		Step.GUESS:
			pass
		Step.GUESS_WRONG:
			_tick_guess_wrong()
		Step.REVEAL_RULE:
			_tick_reveal_rule()
		Step.CARNET:
			pass
		Step.DONE:
			pass

	# Garde-fou absolu : la partie se termine avant 240 s quoi qu'il arrive.
	if is_playable() and not _finish_issued and elapsed_time >= HARD_LIMIT:
		_safety_finish()


func _end_game(success: bool) -> void:
	if success:
		_flash(Color(1.0, 0.95, 0.75), 0.22, 0.40)
	else:
		_flash(ShittyStyle.RED, 0.40, 0.35)


func _on_time_up() -> void:
	# duration_limit est à 0, mais on ne perd jamais.
	_do_finish(score)


func _unhandled_input(event: InputEvent) -> void:
	if not is_playable():
		return
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var key: int = key_event.keycode
	var handled := false
	match key:
		KEY_1:
			if _step == Step.SELECT:
				_on_difficulty_selected(&"facile")
				handled = true
			elif _step == Step.DILEMMA:
				_on_card_pressed(0)
				handled = true
			elif _step == Step.GUESS:
				_on_guess_pressed(0)
				handled = true
		KEY_2:
			if _step == Step.SELECT:
				_on_difficulty_selected(&"normal")
				handled = true
			elif _step == Step.DILEMMA:
				_on_card_pressed(1)
				handled = true
			elif _step == Step.GUESS:
				_on_guess_pressed(1)
				handled = true
		KEY_3:
			if _step == Step.SELECT:
				_on_difficulty_selected(&"expert")
				handled = true
			elif _step == Step.GUESS:
				_on_guess_pressed(2)
				handled = true
		KEY_4:
			if _step == Step.GUESS:
				_on_guess_pressed(3)
				handled = true
		KEY_5:
			if _step == Step.GUESS:
				_on_guess_pressed(4)
				handled = true
		KEY_A, KEY_LEFT:
			if _step == Step.DILEMMA:
				_on_card_pressed(0)
				handled = true
		KEY_D, KEY_RIGHT:
			if _step == Step.DILEMMA:
				_on_card_pressed(1)
				handled = true
		KEY_C:
			if _step == Step.DILEMMA or _step == Step.GUESS:
				_open_carnet()
				handled = true
		KEY_ESCAPE:
			if _step == Step.CARNET:
				_close_carnet()
				handled = true
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			if _step == Step.LESSON:
				_on_lesson_continue()
				handled = true
			elif _step == Step.CARNET:
				_close_carnet()
				handled = true
	if handled:
		get_viewport().set_input_as_handled()
# ============================================================================
#  DIFFICULTÉ (3 cartes tactiles, défaut NORMAL après 8 s)
# ============================================================================
func _begin_select() -> void:
	_step = Step.SELECT
	_step_time = 0.0
	_select_layer.visible = true
	for card in _select_cards:
		card.visible = true
		card.modulate = Color.WHITE
		card.scale = Vector2.ONE
	_select_timer_label.text = "NORMAL dans %.1f s" % SELECT_TIME

	_title.visible = false
	_timer_label.visible = false
	_bar.visible = false
	_hint.text = "Choisis ta difficulté. La règle restera secrète."
	_loop_label.text = "DIFFICULTÉ"
	_loop_label.visible = false
	_score_label.visible = false
	_combo_label.visible = false
	_mistakes_label.visible = false
	_difficulty_label.visible = false
	_pips.visible = false
	_carnet_button.visible = false
	_hide_cards_now()
	_lesson_layer.visible = false
	_guess_layer.visible = false
	_carnet_layer.visible = false
	_restart_layer.visible = false
	_reveal_rule_layer.visible = false
	_big_text.visible = false

	sfx(&"spawn", 0.10)
	haptic(40)
	for card in _select_cards:
		pop(card)


func _tick_select() -> void:
	var remaining := maxf(0.0, SELECT_TIME - _step_time)
	_select_timer_label.text = "NORMAL dans %.1f s" % remaining
	if remaining <= 0.0:
		_on_difficulty_selected(&"normal")


func _on_difficulty_selected(difficulty_id: StringName) -> void:
	if _step != Step.SELECT:
		return
	_difficulty_id = difficulty_id
	var difficulty := ScenarioData.difficulty_by_id(difficulty_id)
	_run_scenarios = ScenarioData.make_run(_rng, int(difficulty["loop_length"]))
	_rule_id = ScenarioData.make_rule(_rng)
	_select_layer.visible = false
	sfx(&"click", 0.10)
	haptic(50)
	_prepare_game()


func _apply_difficulty() -> void:
	_difficulty = ScenarioData.difficulty_by_id(_difficulty_id)
	_multiplier = float(_difficulty.get("multiplier", 1.0))
	_base_loop_length = int(_difficulty.get("loop_length", 4))
	_guess_option_count = int(_difficulty.get("guess_options", 4))
	_indice_charges = int(_difficulty.get("indice_charges", 1))
	if assist_level >= 2:
		_indice_charges += 1
		SignalBus.toast_requested.emit("COUP DE POUCE : +1 INDICE", ShittyStyle.YELLOW)
	star_thresholds = PackedInt32Array(_difficulty.get("stars", [200, 500, 1080]))
	score_cap = 2000
	_difficulty_label.text = "%s   x%s" % [String(_difficulty["title"]), _format_multiplier()]
	_difficulty_label.add_theme_color_override("font_color", _difficulty["accent"])


func _format_multiplier() -> String:
	return String.num(_multiplier, 1).replace(".", ",")


func _loop_label_text() -> String:
	match _step:
		Step.GUESS:
			return "BOUCLE %d · DÉDUCTION" % _loop_number
		Step.LESSON:
			return "BOUCLE %d · RATÉ" % _loop_number
		Step.RESTART:
			return "BOUCLE %d" % _loop_number
		_:
			return "BOUCLE %d · %d/%d" % [_loop_number, mini(_loop_round_index + 1, _loop_length), _loop_length]


func _update_loop_label() -> void:
	_loop_label.text = _loop_label_text()


# ============================================================================
#  BOUCLE DE DILEMMES (règle cachée, jamais affichée)
# ============================================================================
func _begin_loop() -> void:
	if _finish_issued:
		return
	if _loop_number > MAX_LOOPS:
		_force_reveal_rule("TROP DE BOUCLES — LA PUB DONNE LA RÉPONSE")
		return
	_run_scenarios = ScenarioData.make_run(_rng, _base_loop_length)
	_loop_length = _run_scenarios.size()
	_loop_round_index = 0
	_loop_results.clear()
	_streak = 0
	_update_loop_label()
	_update_combo()
	_begin_round()


func _begin_round() -> void:
	if _finish_issued:
		return
	_step = Step.DILEMMA
	_step_time = 0.0
	_forced = false
	_is_correct = false
	_chosen_card = -1

	var entry: Dictionary = _run_scenarios[_loop_round_index]
	_apply_scenario(entry["scenario"], bool(entry["flipped"]))
	_current_scenario = entry["scenario"]

	_loop_label.text = _loop_label_text()
	_title.visible = true
	_title.text = String(_current_scenario["question"])
	_title.add_theme_color_override("font_color", ShittyStyle.INK)
	_timer_label.visible = true
	_timer_label.text = "%.1f s" % CHOICE_TIME
	_bar.visible = true
	_bar.set_ratio(1.0)
	_hint.text = "Une seule option respecte la règle cachée. Laquelle ?"
	_difficulty_label.visible = true
	_mistakes_label.visible = true
	_mistakes_label.text = "ERREURS %d" % _total_mistakes
	_carnet_button.visible = true
	_carnet_button.text = "CARNET (%d)" % _clues.size()
	_lesson_layer.visible = false
	_guess_layer.visible = false
	_carnet_layer.visible = false
	_restart_layer.visible = false
	_reveal_rule_layer.visible = false
	_big_text.visible = false
	_show_cards()
	_refresh_pips(_loop_round_index)
	_update_combo()

	sfx(&"spawn", 0.10)
	pop(_cards[0])
	pop(_cards[1])


## (Le scénario courant est mémorisé dans _current_scenario.)
var _current_scenario: Dictionary = {}


## Applique un scénario aux deux cartes.
func _apply_scenario(scenario: Dictionary, flipped: bool) -> void:
	var sides: Array = [scenario["left"], scenario["right"]]
	for card_index in 2:
		var data_side: int = card_index if not flipped else 1 - card_index
		var side: Dictionary = sides[data_side]
		var icon: IconView = _card_icons[card_index]
		icon.kind = side["icon"]
		_card_titles[card_index].text = String(side["label"])
		_card_stats[card_index].text = _stats_text(side)
		_style_card(_cards[card_index], _option_color(StringName(side["color"])))


func _stats_text(side: Dictionary) -> String:
	return "VALEUR %s €\nTAILLE %s cm\nVIVANT : %s   •   COULEUR : %s" % [
		ShittyStyle.format_score(int(side["value"])),
		ShittyStyle.format_score(int(side["size"])),
		"oui" if bool(side["living"]) else "non",
		String(side["color"]).to_upper(),
	]


func _side_attrs(side: Dictionary) -> String:
	return "%s € • %s cm • vivant : %s • %s" % [
		ShittyStyle.format_score(int(side["value"])),
		ShittyStyle.format_score(int(side["size"])),
		"oui" if bool(side["living"]) else "non",
		String(side["color"]).to_upper(),
	]


func _option_color(color_name: StringName) -> Color:
	match color_name:
		&"rouge":
			return ShittyStyle.RED
		&"bleu":
			return ShittyStyle.BLUE
		&"vert":
			return ShittyStyle.GREEN
		&"or":
			return ShittyStyle.YELLOW
		&"brun":
			return Color(0.58, 0.36, 0.22)
		&"violet":
			return Color(0.70, 0.45, 0.95)
		_:
			return ShittyStyle.MUTED


func _tick_dilemma() -> void:
	var remaining := maxf(0.0, CHOICE_TIME - _step_time)
	_bar.set_ratio(remaining / CHOICE_TIME)
	_timer_label.text = "%.1f s" % remaining
	if remaining <= 0.0:
		# Temps écoulé : la pub tire une carte, mais jamais la bonne réponse
		# (sinon la leçon afficherait deux fois la même option).
		_choose(1 - _correct_card_for_current(), true)


func _correct_card_for_current() -> int:
	var entry: Dictionary = _run_scenarios[_loop_round_index]
	return ScenarioData.correct_card_index(_rule_id, entry["scenario"], bool(entry["flipped"]))


func _on_card_pressed(card_index: int) -> void:
	if _step != Step.DILEMMA or not is_playable():
		return
	_choose(card_index, false)


func _card_input_allowed() -> bool:
	return _step == Step.DILEMMA and is_playable()


func _on_card_hover(card: Button, entering: bool) -> void:
	if not _card_input_allowed():
		return
	_kill_card_tween(card)
	var target := Vector2(1.03, 1.03) if entering else Vector2.ONE
	var tween := create_tween()
	tween.tween_property(card, "scale", target, 0.12) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_card_tweens[card] = tween


func _kill_card_tween(card: Button) -> void:
	var tween: Tween = _card_tweens.get(card)
	if tween != null and tween.is_valid():
		tween.kill()
	_card_tweens.erase(card)


func _choose(card_index: int, forced: bool) -> void:
	if _step != Step.DILEMMA or not is_playable():
		return

	_forced = forced
	var entry: Dictionary = _run_scenarios[_loop_round_index]
	var flipped: bool = bool(entry["flipped"])
	var scenario: Dictionary = entry["scenario"]
	var data_side: int = card_index if not flipped else 1 - card_index
	var side: Dictionary = scenario["left"] if data_side == 0 else scenario["right"]
	var correct_card: int = ScenarioData.correct_card_index(_rule_id, scenario, flipped)
	var correct_data_side: int = correct_card if not flipped else 1 - correct_card
	var correct_side: Dictionary = scenario["left"] if correct_data_side == 0 else scenario["right"]

	_chosen_card = card_index
	_bar.visible = false
	_timer_label.visible = false
	_carnet_button.visible = false
	_kill_card_tween(_cards[0])
	_kill_card_tween(_cards[1])

	var correct := not forced and card_index == correct_card
	_is_correct = correct

	if correct:
		_loop_results.append(true)
		_streak += 1
		_add_points(POINTS_CORRECT_BASE + POINTS_STREAK_STEP * (_streak - 1),
			_card_center(_cards[card_index]))
		_step = Step.BON
		_step_time = 0.0
		_loop_label.text = _loop_label_text()
		_big_text.text = "BON"
		_big_text.add_theme_font_size_override("font_size", 72)
		_big_text.add_theme_color_override("font_color", ShittyStyle.GREEN)
		_big_text.visible = true
		_big_text.modulate.a = 1.0
		pop(_big_text)
		_flash(Color(0.55, 1.0, 0.65), 0.16, 0.25)
		sfx(&"star", 0.06)
		sfx(&"coin", 0.05)
		haptic(35)
		_refresh_pips(-1)
		pop(_cards[card_index])
		_hide_cards()
	else:
		_loop_results.append(false)
		_streak = 0
		_total_mistakes += 1
		_step = Step.LESSON
		_step_time = 0.0
		_update_combo()
		_refresh_pips(-1)
		# Met en évidence le bon choix et le mauvais choix.
		_style_card(_cards[correct_card], ShittyStyle.GREEN)
		_style_card(_cards[card_index], ShittyStyle.RED)
		# Titres et données dans des labels distincts et empilés (aucun chevauchement).
		_lesson_title.text = "TEMPS ÉCOULÉ !" if forced else "RATÉ !"
		var same_option: bool = String(side["short"]) == String(correct_side["short"])
		_lesson_correct_header.text = "LA BONNE RÉPONSE ÉTAIT :"
		_lesson_correct.text = "%s — %s" % [
			String(correct_side["short"]), _side_attrs(correct_side)
		]
		if same_option:
			# Sécurité (ne devrait plus arriver) : ne jamais afficher deux fois la même option.
			_lesson_chosen_header.text = "TU N'AS PAS CHOISI"
			_lesson_chosen.text = "Aucune réponse enregistrée."
		else:
			_lesson_chosen_header.text = "TON CHOIX :"
			_lesson_chosen.text = "%s — %s" % [
				String(side["short"]), _side_attrs(side)
			]
		_lesson_layer.visible = true
		pop(_lesson_card)
		if same_option:
			_log_clue("RATÉ : temps écoulé, aucune réponse.\n%s : %s" % [
				String(correct_side["short"]), _side_attrs(correct_side)
			])
		else:
			_log_clue("RATÉ : %s → il fallait %s.\n%s : %s\n%s : %s" % [
				String(side["short"]), String(correct_side["short"]),
				String(correct_side["short"]), _side_attrs(correct_side),
				String(side["short"]), _side_attrs(side)
			])
		_flash(ShittyStyle.RED, 0.28, 0.30)
		shake(12.0, 0.30)
		sfx(&"error", 0.10)
		haptic(90)
		_hide_cards()


func _tick_bon() -> void:
	if _step_time >= BON_TIME:
		_after_bon()


func _after_bon() -> void:
	if _finish_issued:
		return
	_big_text.visible = false
	_loop_round_index += 1
	if _loop_round_index >= _loop_length:
		# Boucle propre : bonus et panneau de déduction.
		_add_points(LOOP_CLEAR_BONUS, Vector2(size.x * 0.5, size.y * 0.5))
		_begin_guess()
	else:
		_begin_round()


func _tick_lesson() -> void:
	if _step_time >= LESSON_AUTO_TIME:
		_on_lesson_continue()


func _on_lesson_continue() -> void:
	if _step != Step.LESSON or not is_playable():
		return
	_lesson_layer.visible = false
	# Pénalité de boucle ratée (une seule fois par leçon).
	add_score(-LOOP_RESTART_PENALTY)
	_advance_after_failure()


func _advance_after_failure() -> void:
	if _finish_issued:
		return
	_loop_number += 1
	if _loop_number > MAX_LOOPS:
		_force_reveal_rule("TROP DE BOUCLES — LA PUB DONNE LA RÉPONSE")
	else:
		_begin_restart()


func _begin_restart() -> void:
	_step = Step.RESTART
	_step_time = 0.0
	_hide_cards_now()
	_lesson_layer.visible = false
	_guess_layer.visible = false
	_carnet_layer.visible = false
	_restart_layer.visible = true
	_restart_title.text = String(ScenarioData.RESTART_GAG.get("headline", "LA PUB RECOMMENCE"))
	_big_text.visible = false
	_loop_label.text = _loop_label_text()
	_mistakes_label.text = "ERREURS %d" % _total_mistakes
	_carnet_button.visible = false
	sfx(&"spawn", 0.10)
	shake(8.0, 0.25)
	pop(_restart_title)


func _tick_restart() -> void:
	if _step_time >= RESTART_TIME:
		_restart_layer.visible = false
		_begin_loop()


# ============================================================================
#  DÉDUCTION : "DEVINE LA RÈGLE"
# ============================================================================
func _begin_guess() -> void:
	_step = Step.GUESS
	_step_time = 0.0
	_hide_cards_now()
	_lesson_layer.visible = false
	_restart_layer.visible = false
	_reveal_rule_layer.visible = false
	_big_text.visible = false
	_carnet_button.visible = false
	_guess_layer.visible = true
	_build_guess_options()
	_render_guess_options()
	_update_indice_button()
	_loop_label.text = _loop_label_text()
	_title.visible = false
	_timer_label.visible = false
	_bar.visible = false
	_hint.text = "Une seule règle est vraie. La pub ne le dira jamais."
	sfx(&"spawn", 0.10)
	pop(_guess_card)


func _build_guess_options() -> void:
	var wrongs: Array = []
	for rule in ScenarioData.RULES:
		if rule["id"] != _rule_id:
			wrongs.append(rule["id"])
	_shuffle_array(wrongs)
	var options: Array = [_rule_id]
	for i in mini(_guess_option_count - 1, wrongs.size()):
		options.append(wrongs[i])
	_shuffle_array(options)
	_guess_options = options
	_guess_eliminated.clear()


func _render_guess_options() -> void:
	for i in _guess_buttons.size():
		var button: Button = _guess_buttons[i]
		if i >= _guess_options.size():
			button.visible = false
			continue
		var option_id: StringName = _guess_options[i]
		var eliminated := _guess_eliminated.has(option_id)
		button.visible = not eliminated
		if eliminated:
			continue
		var rule := ScenarioData.rule_by_id(option_id)
		button.text = String(rule.get("text", ""))
	guess_info_update()


func guess_info_update() -> void:
	var remaining := _remaining_guess_count()
	_guess_info.text = "Propositions restantes : %d   •   Échecs : %d   •   Indices : %d" % [
		remaining, _failed_guesses, _indice_charges
	]
	_update_indice_button()


func _remaining_guess_count() -> int:
	return _guess_options.size() - _guess_eliminated.size()


func _update_indice_button() -> void:
	if _indice_button == null:
		return
	var available := (
		_step == Step.GUESS
		and _indice_charges > 0
		and _failed_guesses >= 2
		and _remaining_guess_count() > 2
	)
	_indice_button.disabled = not available
	if _indice_charges <= 0:
		_indice_button.text = "INDICE (PUB) ÉPUISÉ"
	elif _failed_guesses < 2:
		_indice_button.text = "INDICE (PUB) — 2 ÉCHECS REQUIS"
	else:
		_indice_button.text = "INDICE (PUB)  x%d" % _indice_charges


func _on_guess_pressed(option_index: int) -> void:
	if _step != Step.GUESS or not is_playable():
		return
	if option_index < 0 or option_index >= _guess_options.size():
		return
	var option_id: StringName = _guess_options[option_index]
	if _guess_eliminated.has(option_id):
		return
	var option_rule := ScenarioData.rule_by_id(option_id)

	if option_id == _rule_id:
		# Bonne déduction !
		if _loop_number == 1 and _failed_guesses == 0:
			_add_points(FIRST_LOOP_BONUS)
		_add_points(GUESS_BONUS)
		_show_rule_reveal(true, "LA RÈGLE ÉTAIT :")
	else:
		_failed_guesses += 1
		add_score(-WRONG_GUESS_PENALTY)
		_log_clue("MAUVAISE PROPOSITION : « %s » n'est pas la règle. La pub ne change pas de règle." % String(option_rule.get("short", "")))
		_step = Step.GUESS_WRONG
		_step_time = 0.0
		_guess_layer.visible = false
		_big_text.text = "PUB : MAUVAISE RÉPONSE"
		_big_text.add_theme_font_size_override("font_size", 38)
		_big_text.add_theme_color_override("font_color", ShittyStyle.PINK)
		_big_text.visible = true
		_big_text.modulate.a = 1.0
		pop(_big_text)
		_hint.text = "Ce n'est pas ça. Nouvelle boucle avec la même règle cachée."
		_flash(ShittyStyle.PINK, 0.28, 0.30)
		shake(10.0, 0.28)
		sfx(&"error", 0.12)
		haptic(70)


func _tick_guess_wrong() -> void:
	if _step_time >= GUESS_WRONG_TIME:
		_big_text.visible = false
		_advance_after_failure()


func _on_indice_pressed() -> void:
	if _step != Step.GUESS or not is_playable():
		return
	if _indice_charges <= 0 or _failed_guesses < 2 or _remaining_guess_count() <= 2:
		return
	var candidates: Array = []
	for option_id in _guess_options:
		if option_id != _rule_id and not _guess_eliminated.has(option_id):
			candidates.append(option_id)
	if candidates.is_empty():
		return
	var eliminated: StringName = candidates[_rng.randi_range(0, candidates.size() - 1)]
	_guess_eliminated.append(eliminated)
	_indice_charges -= 1
	var eliminated_rule := ScenarioData.rule_by_id(eliminated)
	_log_clue("INDICE (PUB) : « %s » est éliminée. La pub jure que ce n'est pas ça." % String(eliminated_rule.get("short", "")))
	sfx(&"error", 0.10)
	sfx(&"coin", 0.05)
	haptic(50)
	_flash(ShittyStyle.PINK, 0.18, 0.25)
	_render_guess_options()
	_guess_info.text = "La pub a éliminé une fausse piste. Propositions restantes : %d." % _remaining_guess_count()


# ============================================================================
#  CARNET DE LA PUB (persistant, dernières leçons)
# ============================================================================
func _open_carnet() -> void:
	if _step != Step.DILEMMA and _step != Step.GUESS and _step != Step.LESSON:
		return
	_resume_step = _step
	_resume_time = _step_time
	_step = Step.CARNET
	_step_time = 0.0
	_carnet_button.visible = false
	_render_carnet()
	_carnet_layer.visible = true
	sfx(&"click", 0.10)
	pop(_carnet_card)


func _close_carnet() -> void:
	if _step != Step.CARNET:
		return
	_carnet_layer.visible = false
	_step = _resume_step
	_step_time = _resume_time
	_update_loop_label()
	if _step == Step.DILEMMA:
		_carnet_button.visible = true
		var remaining := maxf(0.0, CHOICE_TIME - _step_time)
		_bar.set_ratio(remaining / CHOICE_TIME)
		_timer_label.text = "%.1f s" % remaining
	elif _step == Step.GUESS:
		_guess_layer.visible = true
	sfx(&"click", 0.10)


func _log_clue(text: String) -> void:
	_clues.append(text)
	while _clues.size() > CARNET_MAX_CLUES:
		_clues.pop_front()
	_carnet_button.text = "CARNET (%d)" % _clues.size()
	if _step == Step.CARNET:
		_render_carnet()


func _render_carnet() -> void:
	for child in _carnet_clues_box.get_children():
		child.queue_free()
	if _clues.is_empty():
		var empty := ShittyStyle.make_label(
			"Aucune leçon pour l'instant.\nLa pub te laisse deviner.",
			18, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_carnet_clues_box.add_child(empty)
		return
	var shown: Array = _clues.slice(maxi(0, _clues.size() - CARNET_SHOW_CLUES))
	for i in shown.size():
		var clue := ShittyStyle.make_label(
			"%d. %s" % [i + 1, String(shown[i])],
			15, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_LEFT)
		clue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		clue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_carnet_clues_box.add_child(clue)
		var separator := ColorRect.new()
		separator.color = Color(1.0, 1.0, 1.0, 0.07)
		separator.custom_minimum_size = Vector2(0, 1)
		_carnet_clues_box.add_child(separator)


# ============================================================================
#  RÉVÉLATION FINALE / FIN DE PARTIE
# ============================================================================
func _show_rule_reveal(success: bool, header: String) -> void:
	if _finish_issued:
		return
	_step = Step.REVEAL_RULE
	_step_time = 0.0
	_hide_cards_now()
	_lesson_layer.visible = false
	_guess_layer.visible = false
	_carnet_layer.visible = false
	_restart_layer.visible = false
	_big_text.visible = false
	_carnet_button.visible = false
	_title.visible = false
	_timer_label.visible = false
	_bar.visible = false
	_pips.visible = false
	_difficulty_label.visible = false
	_combo_label.visible = false
	_mistakes_label.visible = false
	_loop_label.text = "RÉVÉLATION"
	_reveal_rule_layer.visible = true
	_reveal_header.text = header
	_reveal_rule_label.text = "« %s »" % String(_rule.get("text", "???"))
	_reveal_info.text = "Boucles : %d   •   Erreurs : %d   •   Score : %d" % [
		_loop_number, _total_mistakes, score
	]
	pop(_reveal_card)
	if success:
		sfx(&"win", 0.05)
		_flash(ShittyStyle.YELLOW, 0.35, 0.45)
		shake(12.0, 0.35)
		_confetti(8)
		haptic(120)
	else:
		sfx(&"error", 0.10)
		_flash(ShittyStyle.PINK, 0.25, 0.35)
		_confetti(3)
		haptic(60)
	_do_finish(score)


func _force_reveal_rule(reason: String) -> void:
	if _finish_issued:
		return
	_show_rule_reveal(false, reason)


func _tick_reveal_rule() -> void:
	if not _finish_issued and _step_time >= REVEAL_RULE_TIME:
		_do_finish(score)


func _do_finish(final_score: int) -> void:
	if _finish_issued:
		return
	_finish_issued = true
	finish(true, final_score, FINISH_DELAY)


func _safety_finish() -> void:
	if not is_playable() or _finish_issued:
		return
	_force_reveal_rule("LA PUB TE DONNE LA RÉPONSE (TEMPS ÉCOULÉ)")


# ============================================================================
#  JUICE / OUTILS
# ============================================================================
func _add_points(base_points: int, at_position: Vector2 = Vector2.INF) -> int:
	var scaled := int(round(float(base_points) * _multiplier))
	if scaled != 0:
		add_score(scaled, at_position)
	return scaled


func _flash(color: Color, peak: float, duration: float) -> void:
	_flash_rect.color = color
	_flash_rect.modulate.a = peak
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash_rect, "modulate:a", 0.0, duration)


func _confetti(emitters: int = 4) -> void:
	var colors: Array[Color] = [
		ShittyStyle.YELLOW,
		ShittyStyle.PINK,
		ShittyStyle.GREEN,
		ShittyStyle.BLUE,
	]
	for i in emitters:
		var particles := CPUParticles2D.new()
		particles.position = Vector2(size.x * (0.15 + 0.18 * float(i % 5)), -30.0)
		particles.amount = 26
		particles.lifetime = 1.70
		particles.one_shot = true
		particles.explosiveness = 0.90
		particles.direction = Vector2.DOWN
		particles.spread = 30.0
		particles.initial_velocity_min = 170.0
		particles.initial_velocity_max = 330.0
		particles.gravity = Vector2(0.0, 320.0)
		particles.scale_amount_min = 3.0
		particles.scale_amount_max = 7.0
		particles.color = colors[i % colors.size()]
		particles.emitting = true
		add_child(particles)
		particles.finished.connect(particles.queue_free)


func _on_score_changed(value: int) -> void:
	if is_instance_valid(_score_label):
		_score_label.text = "SCORE %d" % value


func _sync_score_label() -> void:
	_score_label.text = "SCORE %d" % score


func _update_combo() -> void:
	if _streak >= 2:
		_combo_label.text = "SÉRIE x%d" % _streak
		_combo_label.visible = true
		pop(_combo_label)
	else:
		_combo_label.visible = false


func _refresh_pips(current_index: int) -> void:
	var total := _loop_length
	if total <= 0:
		_pips.visible = false
		return
	_pips.visible = true
	_pips.set_progress(total, _loop_results, current_index)


func _shuffle_array(array: Array) -> void:
	for i in range(array.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp: Variant = array[i]
		array[i] = array[j]
		array[j] = tmp


func _card_center(card: Control) -> Vector2:
	var card_size := card.size
	if card_size.x < 10.0 or card_size.y < 10.0:
		card_size = Vector2(140.0, 570.0)
	return card.position + Vector2(card_size.x * 0.5, 103.0)


# ============================================================================
#  CONSTRUCTION DE L'UI
# ============================================================================
func _place(node: Control, anchors: Rect2, offsets: Rect2) -> void:
	node.anchor_left = anchors.position.x
	node.anchor_top = anchors.position.y
	node.anchor_right = anchors.size.x
	node.anchor_bottom = anchors.size.y
	node.offset_left = offsets.position.x
	node.offset_top = offsets.position.y
	node.offset_right = offsets.size.x
	node.offset_bottom = offsets.size.y


func _build_hud() -> void:
	_score_label = ShittyStyle.make_label("SCORE 0", 22, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	_score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_score_label, Rect2(0, 0, 0, 0), Rect2(40, 18, 300, 50))
	add_child(_score_label)

	_loop_label = ShittyStyle.make_label("BOUCLE 1 · 1/4", 21, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_loop_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_loop_label, Rect2(0, 0, 1, 0), Rect2(150, 18, -150, 50))
	add_child(_loop_label)

	_difficulty_label = ShittyStyle.make_label("NORMAL  x1,0", 21, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_RIGHT)
	_difficulty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_difficulty_label, Rect2(1, 0, 1, 0), Rect2(-340, 18, -40, 50))
	add_child(_difficulty_label)

	_mistakes_label = ShittyStyle.make_label("ERREURS 0", 19, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	_mistakes_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_mistakes_label, Rect2(0, 0, 0, 0), Rect2(40, 50, 300, 78))
	add_child(_mistakes_label)

	_combo_label = ShittyStyle.make_label("SÉRIE x2", 21, ShittyStyle.PINK, HORIZONTAL_ALIGNMENT_RIGHT)
	_combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_label.visible = false
	_place(_combo_label, Rect2(1, 0, 1, 0), Rect2(-340, 50, -40, 80))
	_combo_label.resized.connect(_on_control_resized.bind(_combo_label))
	add_child(_combo_label)

	_pips = PipsView.new()
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_pips, Rect2(0, 0, 1, 0), Rect2(0, 82, 0, 108))
	add_child(_pips)

	_title = ShittyStyle.make_label("LE FAUX CHOIX", 29, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	_title.add_theme_constant_override("outline_size", 7)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_title, Rect2(0, 0, 1, 0), Rect2(36, 108, -36, 196))
	add_child(_title)

	_timer_label = ShittyStyle.make_label("5.0 s", 18, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_timer_label, Rect2(1, 0, 1, 0), Rect2(-170, 194, -52, 220))
	add_child(_timer_label)

	_bar = CountdownBar.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_bar, Rect2(0, 0, 1, 0), Rect2(70, 198, -190, 214))
	add_child(_bar)

	_hint = ShittyStyle.make_label("", 20, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_hint, Rect2(0, 1, 1, 1), Rect2(40, -78, -40, -42))
	add_child(_hint)

	_carnet_button = Button.new()
	_carnet_button.text = "CARNET (0)"
	_carnet_button.focus_mode = Control.FOCUS_NONE
	_carnet_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_carnet_button.add_theme_font_size_override("font_size", 19)
	_carnet_button.add_theme_color_override("font_color", ShittyStyle.DARK_INK)
	_carnet_button.add_theme_color_override("font_hover_color", ShittyStyle.DARK_INK)
	_carnet_button.add_theme_color_override("font_pressed_color", ShittyStyle.DARK_INK)
	for state in ["normal", "hover", "pressed", "focus"]:
		var color := ShittyStyle.PINK
		if state == "hover":
			color = ShittyStyle.PINK.lightened(0.10)
		elif state == "pressed":
			color = ShittyStyle.PINK.darkened(0.12)
		_carnet_button.add_theme_stylebox_override(state,
			ShittyStyle.panel_style(color, 16, ShittyStyle.YELLOW, 3))
	_carnet_button.pressed.connect(_open_carnet)
	_carnet_button.visible = false
	_place(_carnet_button, Rect2(0, 1, 0, 1), Rect2(40, -150, 240, -86))
	add_child(_carnet_button)


func _build_select_layer() -> void:
	_select_layer = Control.new()
	_select_layer.name = "SelectLayer"
	_select_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_select_layer, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_select_layer.visible = false
	add_child(_select_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.05, 0.85)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(dim, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_select_layer.add_child(dim)

	var title := ShittyStyle.make_label("CHOISIS TA DIFFICULTÉ", 33, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.add_theme_constant_override("outline_size", 9)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(title, Rect2(0, 0, 1, 0), Rect2(24, 104, -24, 176))
	_select_layer.add_child(title)

	var subtitle := ShittyStyle.make_label("La règle est un secret. À toi de la déduire.", 20, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(subtitle, Rect2(0, 0, 1, 0), Rect2(24, 182, -24, 216))
	_select_layer.add_child(subtitle)

	for i in ScenarioData.DIFFICULTIES.size():
		var difficulty: Dictionary = ScenarioData.DIFFICULTIES[i]
		var card := _make_difficulty_card(difficulty)
		var top := 290.0 + 172.0 * float(i)
		_place(card, Rect2(0, 0, 1, 0), Rect2(60, top, -60, top + 150.0))
		_select_layer.add_child(card)
		_select_cards.append(card)

	_select_timer_label = ShittyStyle.make_label("NORMAL dans 8.0 s", 21, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_select_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_select_timer_label, Rect2(0, 0, 1, 0), Rect2(24, 872, -24, 906))
	_select_layer.add_child(_select_timer_label)


func _make_difficulty_card(difficulty: Dictionary) -> Button:
	var accent: Color = difficulty["accent"]
	var card := Button.new()
	card.text = ""
	card.focus_mode = Control.FOCUS_NONE
	card.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_theme_stylebox_override("normal",
		ShittyStyle.panel_style(ShittyStyle.PANEL, 24, accent, 4))
	card.add_theme_stylebox_override("hover",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT, 24, accent, 6))
	card.add_theme_stylebox_override("pressed",
		ShittyStyle.panel_style(ShittyStyle.PANEL.darkened(0.15), 24, accent, 6))
	card.add_theme_stylebox_override("focus",
		ShittyStyle.panel_style(ShittyStyle.PANEL, 24, accent, 4))

	var title := ShittyStyle.make_label(String(difficulty["title"]), 29, accent, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.add_theme_constant_override("outline_size", 7)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(title, Rect2(0, 0, 1, 0), Rect2(14, 10, -14, 58))
	card.add_child(title)

	var sub := ShittyStyle.make_label(String(difficulty["sub"]), 18, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(sub, Rect2(0, 0, 1, 0), Rect2(14, 62, -14, 96))
	card.add_child(sub)

	var detail := ShittyStyle.make_label(String(difficulty["detail"]), 18, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(detail, Rect2(0, 0, 1, 0), Rect2(14, 100, -14, 138))
	card.add_child(detail)

	card.pressed.connect(_on_difficulty_selected.bind(difficulty["id"]))
	return card


func _build_cards() -> void:
	for card_index in 2:
		var card := _make_card(card_index)
		_place(
			card,
			Rect2(0.0 if card_index == 0 else 0.5, 0, 0.5 if card_index == 0 else 1.0, 0),
			Rect2(40, 230, -12, 800) if card_index == 0 else Rect2(12, 230, -40, 800)
		)
		add_child(card)
		_cards.append(card)


func _make_card(card_index: int) -> Button:
	var card := Button.new()
	card.text = ""
	card.focus_mode = Control.FOCUS_NONE
	card.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_card(card, ShittyStyle.YELLOW)

	var icon := IconView.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(icon, Rect2(0.5, 0, 0.5, 0), Rect2(-105, 18, 105, 188))
	card.add_child(icon)
	_card_icons.append(icon)

	var title := ShittyStyle.make_label("", 25, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.add_theme_constant_override("outline_size", 6)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(title, Rect2(0, 0, 1, 0), Rect2(14, 194, -14, 302))
	card.add_child(title)
	_card_titles.append(title)

	var stats := ShittyStyle.make_label("", 16, Color(0.84, 0.82, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(stats, Rect2(0, 0, 1, 0), Rect2(14, 306, -14, 456))
	card.add_child(stats)
	_card_stats.append(stats)

	card.resized.connect(_on_card_resized.bind(card))
	card.pressed.connect(_on_card_pressed.bind(card_index))
	card.mouse_entered.connect(_on_card_hover.bind(card, true))
	card.mouse_exited.connect(_on_card_hover.bind(card, false))
	return card


func _on_card_resized(card: Button) -> void:
	card.pivot_offset = card.size * 0.5


func _on_control_resized(control: Control) -> void:
	control.pivot_offset = control.size * 0.5


func _style_card(card: Button, accent: Color) -> void:
	card.add_theme_stylebox_override("normal",
		ShittyStyle.panel_style(ShittyStyle.PANEL, 28, Color(accent.r, accent.g, accent.b, 0.85), 4))
	card.add_theme_stylebox_override("hover",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT, 28, accent, 6))
	card.add_theme_stylebox_override("pressed",
		ShittyStyle.panel_style(ShittyStyle.PANEL.darkened(0.15), 28, accent, 6))
	card.add_theme_stylebox_override("focus",
		ShittyStyle.panel_style(ShittyStyle.PANEL, 28, accent, 4))
	card.add_theme_stylebox_override("disabled",
		ShittyStyle.panel_style(ShittyStyle.PANEL, 28, Color(accent.r, accent.g, accent.b, 0.30), 4))


# --- Leçon ----------------------------------------------------------------
var _lesson_card: PanelContainer


func _build_lesson_layer() -> void:
	_lesson_layer = Control.new()
	_lesson_layer.name = "LessonLayer"
	_lesson_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_lesson_layer, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_lesson_layer.visible = false
	add_child(_lesson_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.05, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(dim, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_lesson_layer.add_child(dim)

	_lesson_card = PanelContainer.new()
	_lesson_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lesson_card.add_theme_stylebox_override("panel",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT, 26, ShittyStyle.RED, 4))
	_place(_lesson_card, Rect2(0, 0, 1, 0), Rect2(30, 400, -30, 1160))
	_lesson_layer.add_child(_lesson_card)
	_lesson_card.resized.connect(_on_control_resized.bind(_lesson_card))

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	_lesson_card.add_child(column)

	# 1. Titre de feedback.
	_lesson_title = ShittyStyle.make_label("RATÉ !", 30, ShittyStyle.RED, HORIZONTAL_ALIGNMENT_CENTER, true)
	_lesson_title.add_theme_constant_override("outline_size", 8)
	_lesson_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_lesson_title)

	# 2. En-tête "bonne réponse".
	_lesson_correct_header = ShittyStyle.make_label(
		"LA BONNE RÉPONSE ÉTAIT :", 18, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_lesson_correct_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_lesson_correct_header)

	# 3. Attributs de la bonne option.
	_lesson_correct = ShittyStyle.make_label("", 20, ShittyStyle.GREEN, HORIZONTAL_ALIGNMENT_CENTER)
	_lesson_correct.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lesson_correct.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_lesson_correct)

	# 4. En-tête "ton choix".
	_lesson_chosen_header = ShittyStyle.make_label(
		"TON CHOIX :", 18, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_lesson_chosen_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_lesson_chosen_header)

	# 5. Attributs de l'option choisie (couleur différente de la bonne réponse).
	_lesson_chosen = ShittyStyle.make_label("", 20, ShittyStyle.PINK, HORIZONTAL_ALIGNMENT_CENTER)
	_lesson_chosen.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lesson_chosen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_lesson_chosen)

	# 6. Note carnet.
	var note := ShittyStyle.make_label(
		"Cette leçon est ajoutée au CARNET DE LA PUB.", 16, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(note)

	# 7. Bouton CONTINUER, toujours atteignable.
	_lesson_continue = Button.new()
	_lesson_continue.text = "CONTINUER"
	_lesson_continue.focus_mode = Control.FOCUS_NONE
	_lesson_continue.custom_minimum_size = Vector2(0, 64)
	_lesson_continue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lesson_continue.add_theme_font_size_override("font_size", 24)
	_lesson_continue.add_theme_color_override("font_color", ShittyStyle.DARK_INK)
	for state in ["normal", "hover", "pressed", "focus"]:
		var color := ShittyStyle.YELLOW
		if state == "hover":
			color = ShittyStyle.YELLOW.lightened(0.10)
		elif state == "pressed":
			color = ShittyStyle.YELLOW.darkened(0.12)
		_lesson_continue.add_theme_stylebox_override(state,
			ShittyStyle.panel_style(color, 16, ShittyStyle.PINK, 3))
	_lesson_continue.pressed.connect(_on_lesson_continue)
	column.add_child(_lesson_continue)
# --- Panneau DEVINE LA RÈGLE ---------------------------------------------
var _guess_card: PanelContainer


func _build_guess_layer() -> void:
	_guess_layer = Control.new()
	_guess_layer.name = "GuessLayer"
	_guess_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_guess_layer, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_guess_layer.visible = false
	add_child(_guess_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.05, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(dim, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_guess_layer.add_child(dim)

	_guess_card = PanelContainer.new()
	_guess_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guess_card.add_theme_stylebox_override("panel",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT, 28, ShittyStyle.YELLOW, 4))
	_place(_guess_card, Rect2(0, 0, 1, 0), Rect2(26, 110, -26, 1180))
	_guess_layer.add_child(_guess_card)
	_guess_card.resized.connect(_on_control_resized.bind(_guess_card))

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	_guess_card.add_child(column)

	var title := ShittyStyle.make_label("DEVINE LA RÈGLE", 34, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.add_theme_constant_override("outline_size", 9)
	column.add_child(title)

	var subtitle := ShittyStyle.make_label(
		"Boucle réussie ! Une seule règle est vraie. La pub ne le dira pas.",
		18, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(subtitle)

	_guess_info = ShittyStyle.make_label("", 17, ShittyStyle.PINK, HORIZONTAL_ALIGNMENT_CENTER)
	_guess_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_guess_info)

	_guess_options_box = VBoxContainer.new()
	_guess_options_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guess_options_box.add_theme_constant_override("separation", 8)
	_guess_options_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_guess_options_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_guess_options_box)

	for i in 5:
		var button := Button.new()
		button.text = ""
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 64)
		button.add_theme_font_size_override("font_size", 17)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_color_override("font_color", ShittyStyle.INK)
		button.add_theme_color_override("font_hover_color", ShittyStyle.INK)
		button.add_theme_color_override("font_pressed_color", ShittyStyle.INK)
		for state in ["normal", "hover", "pressed", "focus"]:
			var color := ShittyStyle.PANEL
			if state == "hover":
				color = ShittyStyle.PANEL_LIGHT
			elif state == "pressed":
				color = ShittyStyle.PANEL.darkened(0.15)
			button.add_theme_stylebox_override(state,
				ShittyStyle.panel_style(color, 14, Color(ShittyStyle.YELLOW.r, ShittyStyle.YELLOW.g, ShittyStyle.YELLOW.b, 0.6), 2))
		button.pressed.connect(_on_guess_pressed.bind(i))
		_guess_options_box.add_child(button)
		_guess_buttons.append(button)

	var buttons_row := HBoxContainer.new()
	buttons_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons_row.add_theme_constant_override("separation", 12)
	buttons_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(buttons_row)

	_guess_carnet_button = Button.new()
	_guess_carnet_button.text = "CARNET"
	_guess_carnet_button.focus_mode = Control.FOCUS_NONE
	_guess_carnet_button.custom_minimum_size = Vector2(0, 64)
	_guess_carnet_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guess_carnet_button.add_theme_font_size_override("font_size", 20)
	_guess_carnet_button.add_theme_color_override("font_color", ShittyStyle.DARK_INK)
	for state in ["normal", "hover", "pressed", "focus"]:
		var color := ShittyStyle.PINK
		if state == "hover":
			color = ShittyStyle.PINK.lightened(0.10)
		elif state == "pressed":
			color = ShittyStyle.PINK.darkened(0.12)
		_guess_carnet_button.add_theme_stylebox_override(state,
			ShittyStyle.panel_style(color, 14, ShittyStyle.YELLOW, 2))
	_guess_carnet_button.pressed.connect(_open_carnet)
	buttons_row.add_child(_guess_carnet_button)

	_indice_button = Button.new()
	_indice_button.text = "INDICE (PUB)"
	_indice_button.focus_mode = Control.FOCUS_NONE
	_indice_button.custom_minimum_size = Vector2(0, 64)
	_indice_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_indice_button.add_theme_font_size_override("font_size", 18)
	_indice_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_indice_button.add_theme_color_override("font_color", ShittyStyle.DARK_INK)
	for state in ["normal", "hover", "pressed", "focus"]:
		var color := ShittyStyle.YELLOW
		if state == "hover":
			color = ShittyStyle.YELLOW.lightened(0.10)
		elif state == "pressed":
			color = ShittyStyle.YELLOW.darkened(0.12)
		_indice_button.add_theme_stylebox_override(state,
			ShittyStyle.panel_style(color, 14, ShittyStyle.PINK, 2))
	var disabled_style := ShittyStyle.panel_style(ShittyStyle.PANEL, 14, Color(1, 1, 1, 0.10), 2)
	_indice_button.add_theme_stylebox_override("disabled", disabled_style)
	_indice_button.add_theme_color_override("font_disabled_color", ShittyStyle.MUTED)
	_indice_button.pressed.connect(_on_indice_pressed)
	buttons_row.add_child(_indice_button)


# --- CARNET DE LA PUB -----------------------------------------------------
var _carnet_card: PanelContainer


func _build_carnet_layer() -> void:
	_carnet_layer = Control.new()
	_carnet_layer.name = "CarnetLayer"
	_carnet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_carnet_layer, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_carnet_layer.visible = false
	add_child(_carnet_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.05, 0.90)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(dim, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_carnet_layer.add_child(dim)

	_carnet_card = PanelContainer.new()
	_carnet_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carnet_card.add_theme_stylebox_override("panel",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT, 26, ShittyStyle.PINK, 4))
	_place(_carnet_card, Rect2(0, 0, 1, 0), Rect2(26, 100, -26, 1180))
	_carnet_layer.add_child(_carnet_card)
	_carnet_card.resized.connect(_on_control_resized.bind(_carnet_card))

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 10)
	_carnet_card.add_child(column)

	var title := ShittyStyle.make_label("CARNET DE LA PUB", 32, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true)
	title.add_theme_constant_override("outline_size", 9)
	column.add_child(title)

	var subtitle := ShittyStyle.make_label(
		"Les leçons de la pub. Dernières %d, conservées entre les boucles." % CARNET_SHOW_CLUES,
		17, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(subtitle)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 560)
	column.add_child(scroll)

	_carnet_clues_box = VBoxContainer.new()
	_carnet_clues_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_carnet_clues_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_carnet_clues_box)

	_carnet_close = Button.new()
	_carnet_close.text = "FERMER LE CARNET"
	_carnet_close.focus_mode = Control.FOCUS_NONE
	_carnet_close.custom_minimum_size = Vector2(0, 64)
	_carnet_close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_carnet_close.add_theme_font_size_override("font_size", 22)
	_carnet_close.add_theme_color_override("font_color", ShittyStyle.DARK_INK)
	for state in ["normal", "hover", "pressed", "focus"]:
		var color := ShittyStyle.YELLOW
		if state == "hover":
			color = ShittyStyle.YELLOW.lightened(0.10)
		elif state == "pressed":
			color = ShittyStyle.YELLOW.darkened(0.12)
		_carnet_close.add_theme_stylebox_override(state,
			ShittyStyle.panel_style(color, 16, ShittyStyle.PINK, 3))
	_carnet_close.pressed.connect(_close_carnet)
	column.add_child(_carnet_close)


# --- Transition LA PUB RECOMMENCE ----------------------------------------
func _build_restart_layer() -> void:
	_restart_layer = Control.new()
	_restart_layer.name = "RestartLayer"
	_restart_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_restart_layer, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_restart_layer.visible = false
	add_child(_restart_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.05, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(dim, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_restart_layer.add_child(dim)

	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT, 26, ShittyStyle.PINK, 4))
	_place(card, Rect2(0, 0, 1, 0), Rect2(50, 480, -50, 800))
	_restart_layer.add_child(card)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 14)
	card.add_child(column)

	var pub_tag := PanelContainer.new()
	pub_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag_style := ShittyStyle.flat_style(ShittyStyle.PINK, 10)
	tag_style.content_margin_left = 14.0
	tag_style.content_margin_right = 14.0
	tag_style.content_margin_top = 3.0
	tag_style.content_margin_bottom = 3.0
	pub_tag.add_theme_stylebox_override("panel", tag_style)
	pub_tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(pub_tag)
	var pub_label := ShittyStyle.make_label("PUB", 20, ShittyStyle.DARK_INK, HORIZONTAL_ALIGNMENT_CENTER)
	pub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pub_tag.add_child(pub_label)

	_restart_title = ShittyStyle.make_label("LA PUB RECOMMENCE", 38, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true)
	_restart_title.add_theme_constant_override("outline_size", 10)
	column.add_child(_restart_title)

	var sub := ShittyStyle.make_label("Nouvelle boucle, même règle cachée.", 19, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(sub)


# --- Révélation de la règle ----------------------------------------------
var _reveal_card: PanelContainer


func _build_reveal_layer() -> void:
	_reveal_rule_layer = Control.new()
	_reveal_rule_layer.name = "RevealRuleLayer"
	_reveal_rule_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_reveal_rule_layer, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_reveal_rule_layer.visible = false
	add_child(_reveal_rule_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.05, 0.88)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(dim, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_reveal_rule_layer.add_child(dim)

	_reveal_card = PanelContainer.new()
	_reveal_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reveal_card.add_theme_stylebox_override("panel",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT, 28, ShittyStyle.YELLOW, 5))
	_place(_reveal_card, Rect2(0, 0, 1, 0), Rect2(30, 340, -30, 920))
	_reveal_rule_layer.add_child(_reveal_card)
	_reveal_card.resized.connect(_on_control_resized.bind(_reveal_card))

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 18)
	_reveal_card.add_child(column)

	_reveal_header = ShittyStyle.make_label("LA RÈGLE ÉTAIT :", 24, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_reveal_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_reveal_header)

	_reveal_rule_label = ShittyStyle.make_label("", 31, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	_reveal_rule_label.add_theme_constant_override("outline_size", 8)
	_reveal_rule_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_reveal_rule_label)

	_reveal_info = ShittyStyle.make_label("", 19, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_reveal_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_reveal_info)


# --- Overlays -------------------------------------------------------------
func _build_overlays() -> void:
	_big_text = ShittyStyle.make_label("", 54, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true)
	_big_text.add_theme_constant_override("outline_size", 12)
	_big_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_big_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_big_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_big_text, Rect2(0, 0, 1, 0), Rect2(24, 360, -24, 520))
	_big_text.visible = false
	add_child(_big_text)

	_flash_rect = ColorRect.new()
	_flash_rect.name = "Flash"
	_flash_rect.color = Color.WHITE
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.modulate.a = 0.0
	_place(_flash_rect, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	add_child(_flash_rect)


func _show_cards() -> void:
	for card_index in 2:
		var card: Button = _cards[card_index]
		card.visible = true
		card.modulate = Color.WHITE
		card.scale = Vector2.ONE
		card.mouse_filter = Control.MOUSE_FILTER_STOP


func _hide_cards() -> void:
	for card in _cards:
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fade := create_tween().set_parallel(true)
		fade.tween_property(card, "modulate:a", 0.0, 0.20)
		fade.tween_property(card, "scale", Vector2(0.90, 0.90), 0.25)
	var hider := create_tween()
	hider.tween_interval(0.26)
	hider.tween_callback(_hide_cards_now)


func _hide_cards_now() -> void:
	for card in _cards:
		card.visible = false


func _reset_visuals() -> void:
	_score_label.visible = true
	_loop_label.visible = true
	_title.visible = true
	_title.text = "LE FAUX CHOIX"
	_title.add_theme_color_override("font_color", ShittyStyle.INK)
	_timer_label.visible = true
	_timer_label.text = "5.0 s"
	_bar.visible = true
	_bar.set_ratio(1.0)
	_hint.text = ""
	_hide_cards_now()
	_select_layer.visible = false
	for card in _select_cards:
		card.modulate = Color.WHITE
		card.scale = Vector2.ONE
	_lesson_layer.visible = false
	_guess_layer.visible = false
	_carnet_layer.visible = false
	_restart_layer.visible = false
	_reveal_rule_layer.visible = false
	_big_text.visible = false
	_flash_rect.modulate.a = 0.0
	_combo_label.visible = false
	_mistakes_label.visible = false
	_difficulty_label.visible = false
	_pips.visible = false
	_carnet_button.visible = false
	_lesson_card.modulate = Color.WHITE
	_guess_card.modulate = Color.WHITE
	_carnet_card.modulate = Color.WHITE
	_reveal_card.modulate = Color.WHITE


# ============================================================================
#  FOND DESSINÉ (aucune texture)
# ============================================================================
func _draw() -> void:
	var area := size
	if area.x < 4.0 or area.y < 4.0:
		return

	draw_rect(Rect2(Vector2.ZERO, area), ShittyStyle.BG)

	var stripe_color := Color(1.0, 1.0, 1.0, 0.02)
	var diagonal := area.y
	var step := 130.0
	var x := -diagonal
	while x < area.x:
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, 0.0),
			Vector2(x + 46.0, 0.0),
			Vector2(x + 46.0 + diagonal, area.y),
			Vector2(x + diagonal, area.y),
		]), stripe_color)
		x += step

	draw_circle(Vector2(area.x * 0.5, area.y * 0.36), area.x * 0.62, Color(1.0, 0.36, 0.56, 0.05))
	draw_circle(Vector2(area.x * 0.5, area.y * 0.36), area.x * 0.38, Color(1.0, 0.82, 0.40, 0.04))

	draw_rect(Rect2(0.0, 0.0, area.x, 150.0), Color(0.0, 0.0, 0.0, 0.22))
	draw_rect(Rect2(0.0, area.y - 300.0, area.x, 300.0), Color(0.0, 0.0, 0.0, 0.30))