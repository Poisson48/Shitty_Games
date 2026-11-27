class_name CatSort
extends MinigameBase
## ============================================================================
##  CAT SORT — la parodie de la fausse pub "trie les chats sur les étagères".
## ============================================================================
##  v2.2 : TOUS les chats sont identiques (même robe crème, même pose, même
##  silhouette, même ombre). La SEULE différence est la COULEUR DES YEUX
##  (iris). Le joueur doit ranger les chats de manière à ce que chaque étagère
##  ne contienne qu'une seule couleur d'yeux.
##
##  DÉROULÉ (4 niveaux à difficulté CROISSANTE, partie de 3 à 4 minutes) :
##    - NIVEAU 1 "LE SALON" : 3 étagères × 3 places, 3 couleurs d'yeux (9 chats).
##      Très accessible, pouvoirs généreux (4/2/2), mélange léger, 120 s.
##      "Ils se ressemblent tous… regarde leurs YEUX."
##    - NIVEAU 2 "LA CUISINE" : 4 × 4, 4 couleurs d'yeux (16 chats). Recharges de
##      pouvoirs réduites, 110 s, NOUVEAU : bonus d'efficacité (moins de coups
##      = plus de points, comparé à un "par" affiché dans le HUD).
##    - NIVEAU 3 "LA CHAMBRE" : 5 × 4, 5 couleurs d'yeux (20 chats). Mélange plus
##      mêlé, recharges minimales, 100 s, NOUVEAU : un chat mystère cache la
##      couleur de ses yeux (iris gris + "?").
##    - NIVEAU 4 "LE GRENIER" : 5 × 4, 5 couleurs d'yeux (20 chats). Mélange
##      fort, AUCUNE recharge, 90 s, ambiance de grenier (poussière, toiles), et
##      NOUVEAU : deux chats mystère.
##    - on touche un chat (il se soulève et pulse), puis un autre : les deux
##      échangent leur place avec un arc, un squash & stretch et un rebond
##      d'étagère,
##    - le grand bouton VALIDER vérifie la grille. Grille triée => célébration,
##      bonus de niveau, bonus d'efficacité, recharges, puis niveau suivant,
##    - les 3 pouvoirs ANNULER / TRIER / SE PERCHER, plus un bouton INDICE
##      (2 charges) : surligne un bon échange sans jamais jouer à la place du
##      joueur. Un indice gratuit apparaît aussi après 12 s d'hésitation.
##    - après le 4e niveau, un RÉSUMÉ détaille points/coups/temps/étoiles par
##      niveau + rang final. Deux issues : TERMINER, ou CONTINUER EN SANS-FIN.
##    - MODE SANS-FIN "LE GRENIER SANS FIN" : des tableaux 5×4 / 5 couleurs
##      générés à l'infini, 2 puis 3 chats mystère, chrono 90 → 75 s, recharges
##      de pouvoirs qui disparaissent. HUD "SANS-FIN · TABLEAU X". Au premier
##      chrono raté : "SANS-FIN TERMINÉ · TABLEAU X" et finish(true, score) —
##      le score est encaissé, pas de RATÉ, une seule fin de partie.
##
##  ANTI-FRUSTRATION :
##    - chaque niveau est toujours résoluble (on peut échanger n'importe quoi),
##    - le puzzle n'est jamais généré déjà résolu, et les chats mystère ne
##      bloquent AUCUN mouvement (ils cachent seulement la couleur des yeux),
##    - ANNULER rattrape les mauvais coups, INDICE aide sans punir,
##    - chaque niveau a son propre compte à rebours (120/110/100/90 s) : aucun
##      blocage possible, et la montée en difficulté est lisible,
##    - une fois une grille triée, un délai de 2,2 s valide automatiquement,
##    - le résumé final se ferme tout seul après 8 s (aucun soft-lock),
##    - le niveau suivant est jouable moins d'une seconde après la validation.
##
##  Tous les visuels sont dessinés en code (aucun asset, aucun emoji). Portrait
##  720×1280, cibles tactiles ≥ 64 px, standard Buttons (donc compatibles
##  emulate_mouse_from_touch sur Android).
## ============================================================================

const CatViewScript := preload("res://scenes/minigames/cat_sort/cat_view.gd")
const WinterSceneScript := preload("res://scenes/minigames/cat_sort/winter_scene.gd")
const SnowViewScript := preload("res://scenes/minigames/cat_sort/snow_view.gd")
const ActionButtonScript := preload("res://scenes/minigames/cat_sort/round_action_button.gd")

# --- Géométrie de référence (portrait 720 x 1280) --------------------------
const REF_WIDTH := 720.0
const REF_HEIGHT := 1280.0
const MARGIN := 40.0
const BOTTOM_PANEL_H := 356.0
const PALETTE_TOP := 140.0
const PUZZLE_TOP := 312.0

# --- Les 4 niveaux : courbe de difficulté progressive ---------------------
## shelves : nombre d'étagères ; slots : places par étagère ;
## colors : nombre de couleurs d'yeux différentes (= nombre d'étagères).
## name : nom affiché du niveau (résumé de fin).
## level_time : budget de temps DU niveau (la difficulté monte aussi par le temps).
## max_correct_ratio : plus c'est bas, plus le mélange de départ est mêlé.
## efficiency/par_moves : bonus de rapidité (0 = pas de bonus, niveau 1).
## mystery : nombre de chats qui cachent la couleur de leurs yeux au départ.
## refill : charges rendues APRÈS avoir terminé le niveau (ça se resserre).
## stars : seuils de points du niveau pour 1/2/3 étoiles au résumé.
## theme : "hiver" (neige) ou "grenier" (niveau 4).
const LEVELS := [
	{
		"shelves": 3, "slots": 3, "colors": 3,
		"name": "LE SALON",
		"shuffle_steps": 22,
		"max_correct_ratio": 0.65,
		"undo": 4, "sort": 2, "perch": 2,
		"refill": [2, 1, 1],
		"level_time": 120.0,
		"clear_bonus": 150,
		"efficiency": 0,
		"par_moves": 0,
		"mystery": 0,
		"stars": [200, 320, 460],
		"theme": "hiver",
		"claim": "0,1 % DES JOUEURS RÉUSSISSENT",
		"intro": "3 étagères × 3 places, 3 couleurs d'yeux.",
		"tagline": "Ils se ressemblent tous… regarde leurs YEUX.",
		"new": "",
	},
	{
		"shelves": 4, "slots": 4, "colors": 4,
		"name": "LA CUISINE",
		"shuffle_steps": 42,
		"max_correct_ratio": 0.50,
		"undo": 3, "sort": 1, "perch": 1,
		"refill": [1, 1, 0],
		"level_time": 110.0,
		"clear_bonus": 300,
		"efficiency": 25,
		"par_moves": 16,
		"mystery": 0,
		"stars": [450, 650, 900],
		"theme": "hiver",
		"claim": "0,05 % DES JOUEURS RÉUSSISSENT",
		"intro": "4 étagères × 4 places, 4 couleurs d'yeux.",
		"tagline": "Même chat, autre regard.",
		"new": "NOUVEAU : bonus d'efficacité (moins de coups = plus de points).",
	},
	{
		"shelves": 5, "slots": 4, "colors": 5,
		"name": "LA CHAMBRE",
		"shuffle_steps": 66,
		"max_correct_ratio": 0.45,
		"undo": 3, "sort": 1, "perch": 1,
		"refill": [1, 0, 0],
		"level_time": 100.0,
		"clear_bonus": 500,
		"efficiency": 30,
		"par_moves": 20,
		"mystery": 1,
		"stars": [700, 1000, 1400],
		"theme": "hiver",
		"claim": "0,01 % DES JOUEURS RÉUSSISSENT",
		"intro": "5 étagères × 4 places, 5 couleurs d'yeux.",
		"tagline": "Même chat, autre regard. 0,01 %.",
		"new": "NOUVEAU : un chat mystère cache la couleur de ses YEUX.",
	},
	{
		"shelves": 5, "slots": 4, "colors": 5,
		"name": "LE GRENIER",
		"shuffle_steps": 78,
		"max_correct_ratio": 0.42,
		"undo": 3, "sort": 1, "perch": 1,
		"refill": [0, 0, 0],
		"level_time": 90.0,
		"clear_bonus": 700,
		"efficiency": 35,
		"par_moves": 22,
		"mystery": 2,
		"stars": [800, 1150, 1550],
		"theme": "grenier",
		"claim": "0,001 % DES JOUEURS RÉUSSISSENT",
		"intro": "LE GRENIER — 5 étagères × 4 places, 5 couleurs d'yeux.",
		"tagline": "Même chat, autre regard. Deux paires d'yeux mystère.",
		"new": "NOUVEAU : deux chats mystère cachent la couleur de leurs YEUX.",
	},
]

# --- Pouvoirs : capacités maximales (rechargées entre les niveaux) ---------
const START_UNDO_CHARGES := 4
const START_SORT_CHARGES := 2
const START_PERCH_CHARGES := 2
const UNDO_MAX := 5
const SORT_MAX := 2
const PERCH_MAX := 2

# --- Indices ---------------------------------------------------------------
const HINT_CHARGES := 2
const HINT_DURATION := 1.5
## Sans échange pendant ce temps, un indice gratuit apparaît tout seul.
const HINT_AUTO_DELAY := 12.0

# --- Résumé de fin ---------------------------------------------------------
const SUMMARY_DELAY := 1.2
## Le résumé se ferme tout seul après ce délai (anti soft-lock) : TERMINER.
const SUMMARY_AUTO_DELAY := 8.0

# --- Mode SANS-FIN "LE GRENIER SANS FIN" -----------------------------------
## Après les 4 niveaux, on enchaîne des tableaux générés à l'infini.
const ENDLESS_SHELVES := 5
const ENDLESS_SLOTS := 4
const ENDLESS_COLORS := 5
## Timers : 90 s puis -5 s par tableau, plancher à 75 s.
const ENDLESS_TIME_START := 90.0
const ENDLESS_TIME_STEP := 5.0
const ENDLESS_TIME_FLOOR := 75.0
## Mélange de plus en plus fort, sans jamais rendre la grille insoluble.
const ENDLESS_RATIO_START := 0.44
const ENDLESS_RATIO_STEP := 0.02
const ENDLESS_RATIO_FLOOR := 0.36
## À partir de ce tableau, un 3e chat mystère apparaît.
const ENDLESS_THIRD_MYSTERY_BOARD := 3
const ENDLESS_CLEAR_BONUS := 700
const ENDLESS_BONUS_STEP := 150

# --- Score -----------------------------------------------------------------
const SCORE_PER_CAT := 20
const SCORE_SHELF := 80
const SCORE_WIN := 500
const COMBO_MAX := 5

# --- Juice / temporisation -------------------------------------------------
const SWAP_DURATION := 0.28
const FINISH_DELAY := 1.0
const SOLVED_AUTO_DELAY := 2.2
const LEVEL_CELEBRATION_TIME := 0.9
const LEVEL_INTRO_HOLD := 1.0
const LOCK_TIMEOUT := 4.0

# --- État du puzzle --------------------------------------------------------
## _grid[étagère][place] = indice de couleur d'yeux (0..colors-1).
var _grid: Array = []
## _atoms[étagère][place] = CatView(le nœud qui est à cet endroit).
var _atoms: Array = []
var _selected: CatView = null
## Historique des échanges du joueur. Chaque entrée est un Dictionary :
##   {"cells": Vector4i, "combo_before": int, "awarded": int, "shelves": Array}
## `awarded`/`shelves` sont remplis après l'atterrissage du coup pour qu'ANNULER
## puisse rembourser exactement les points gagnés (anti-farm du score).
var _history: Array[Dictionary] = []
var _completed_shelves: Dictionary = {}
var _combo: int = 0
var _undo_charges: int = START_UNDO_CHARGES
var _sort_charges: int = START_SORT_CHARGES
var _perch_charges: int = START_PERCH_CHARGES
var _hint_charges: int = HINT_CHARGES
var _locked: bool = false
var _lock_elapsed: float = 0.0
## Un resize est arrivé pendant une animation : on recalera les chats au unlock.
var _resize_pending: bool = false
var _solved: bool = false
var _solved_at: float = 0.0
var _auto_validate_pending: bool = false
var _ending: bool = false
var _wrong_tween: Tween
var _validate_pulse: Tween
var _lift_tween: Tween
var _deselect_tween: Tween
var _banner_tween: Tween

# --- Indice (aide contextuelle, jamais automatique côté jeu) ---------------
## Temps passé sans échange : déclenche l'indice gratuit.
var _idle_time: float = 0.0
## Durée restante de l'indice affiché (0 = pas d'indice).
var _hint_timer: float = 0.0
var _hint_cat_a: CatView = null
var _hint_cat_b: CatView = null

# --- Résumé de fin de partie ----------------------------------------------
## Une entrée par niveau terminé : nom, points, coups, temps, étoiles.
var _level_stats: Array[Dictionary] = []
var _level_started_at: float = 0.0
var _level_start_score: int = 0
var _summary_active: bool = false
var _summary_auto_left: float = 0.0
var _finish_issued: bool = false
var _summary_tween: Tween

# --- Mode SANS-FIN ---------------------------------------------------------
## Passe à true quand le joueur choisit "CONTINUER EN SANS-FIN" au résumé.
var _endless: bool = false
## Numéro du tableau sans-fin courant (1, 2, 3…).
var _endless_board: int = 0
## Nombre de tableaux sans-fin terminés (pour le bilan de fin).
var _endless_boards_cleared: int = 0

# --- État de la progression ------------------------------------------------
var _level_index: int = 0
var _advancing: bool = false
var _moves: int = 0
var _total_moves: int = 0
## Budget de temps du niveau courant (120/110/100/90 s).
var _level_time_left: float = 0.0
var _level_time_total: float = 0.0
var _last_timer_second: int = -1
## Nombre de coups "par" du niveau (bonus d'efficacité, 0 = pas de bonus).
var _par_moves: int = 0
## Chats mystère du niveau courant (0, 1 ou 2).
var _mystery_cats: Array[CatView] = []
var _shelf_count: int = 3
var _slot_count: int = 3
var _color_count: int = 3
var _cat_count: int = 9

# --- Géométrie calculée ----------------------------------------------------
var _panel_top: float = 924.0
var _cat_size: Vector2 = Vector2(112.0, 104.0)
var _slot_centers: Array = []
var _plank_y: PackedFloat32Array = PackedFloat32Array()
var _band_top: PackedFloat32Array = PackedFloat32Array()
var _band_height: float = 149.0
var _board_rect: Rect2 = Rect2()

# --- Nœuds -----------------------------------------------------------------
var _scene: CatWinterScene
var _cat_layer: Control
var _snow: CatSnowView
var _claim_panel: PanelContainer
var _claim_label: Label
var _pips: CatLevelPips
var _timer_chip: PanelContainer
var _timer_label: Label
var _level_label: Label
var _moves_label: Label
var _score_label: Label
var _combo_label: Label
var _hint_label: Label
var _undo_button: CatActionButton
var _sort_button: CatActionButton
var _perch_button: CatActionButton
var _hint_button: CatActionButton
var _validate_button: Button
var _banner_title: Label
var _banner_sub: Label
var _banner_backdrop: PanelContainer
var _flash_rect: ColorRect
var _summary_layer: Control
var _summary_panel: PanelContainer
var _summary_title: Label
var _summary_sub: Label
var _summary_rows: Label
var _summary_total: Label
var _summary_rank: Label
var _summary_button: Button
var _summary_continue_button: Button
var _summary_auto_label: Label


# ============================================================================
#  CYCLE DE VIE — hooks de MinigameBase
# ============================================================================
func _on_ready() -> void:
	# Le SceneManager (PROCESS_MODE_ALWAYS) laisse ses enfants hériter de son
	# mode : sans cette ligne, le mini-jeu CONTINUE de tourner pendant la pause
	# (chrono qui descend derrière le menu pause). Le mode PAUSABLE force le
	# mini-jeu à s'arrêter avec l'arbre.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	resized.connect(_on_view_resized)
	local_score_changed.connect(_on_score_changed)

	_build_layers()
	_build_hud()
	_build_buttons()
	_build_overlays()
	_on_view_resized()
	_update_hud()


func _start_game() -> void:
	_on_view_resized()
	_clear_cat_nodes()
	_begin_run()


func _on_tick(delta: float) -> void:
	# Filet de sécurité : un tween perdu ne doit jamais bloquer le joueur.
	if _locked:
		_lock_elapsed += delta
		if _lock_elapsed > LOCK_TIMEOUT:
			_force_unlock()

	if is_instance_valid(_snow):
		_snow.tick(delta)

	# Résumé final affiché : bouton CONTINUER EN SANS-FIN ou TERMINER auto.
	if _summary_active:
		_summary_auto_left = maxf(0.0, _summary_auto_left - delta)
		if _summary_auto_label != null:
			var label_text := "Sans réponse : TERMINER dans %d s" % maxi(
				1, int(ceilf(_summary_auto_left))
			)
			if _summary_auto_label.text != label_text:
				_summary_auto_label.text = label_text
		if _summary_auto_left <= 0.0:
			_finish_from_summary()
		return

	# Compte à rebours du niveau (gelé pendant une célébration ou une grille
	# déjà triée : on ne punit jamais un joueur qui a fini).
	if not _ending and not _advancing and not _solved:
		_level_time_left = maxf(0.0, _level_time_left - delta)
		_update_timer_label()
		if _level_time_left <= 0.0:
			_on_level_timeout()
			return

	# Aide contextuelle : l'indice gratuit arrive après une longue hésitation.
	if not _ending and not _advancing and not _solved and not _locked:
		_idle_time += delta
		if _hint_timer > 0.0:
			_hint_timer = maxf(0.0, _hint_timer - delta)
			if _hint_timer <= 0.0:
				_clear_hint()
		elif _idle_time >= HINT_AUTO_DELAY:
			_show_hint(false)

	# Validation automatique une fois la grille triée (anti "j'ai pas vu le
	# bouton VALIDER" : le niveau suivant ou la victoire partent tout seuls).
	if _auto_validate_pending and not _ending and not _advancing and is_playable():
		if elapsed_time - _solved_at >= SOLVED_AUTO_DELAY:
			_auto_validate_pending = false
			_confirm_level()


func _end_game(success: bool) -> void:
	_stop_loops()
	_kill_banner_tween()
	_clear_wrong()
	if _summary_tween != null and _summary_tween.is_valid():
		_summary_tween.kill()
	_summary_tween = null
	_summary_active = false
	if is_instance_valid(_summary_layer):
		_summary_layer.visible = false
	if success:
		_flash(Color(1.0, 0.96, 0.78), 0.35, 0.7)
	else:
		_flash(ShittyStyle.RED, 0.35, 0.6)


func _on_time_up() -> void:
	# Filet de sécurité si une limite globale est un jour configurée : appelé
	# chaque frame tant que la phase n'est pas ENDED, le garde-fou _ending évite
	# tout double finish().
	if _ending or not is_playable():
		return
	if _endless:
		_endless_timeout()
		return
	_ending = true
	_auto_validate_pending = false
	_stop_loops()
	_kill_banner_tween()
	_clear_hint()
	sfx(&"lose", 0.0)
	haptic(140)
	shake(20.0, 0.50)
	_flash(ShittyStyle.RED, 0.42, 0.60)
	_show_banner(
		"TEMPS ÉCOULÉ",
		"Niveau %d / %d. La pub avait prévenu : 0,1 %%." % [
			_level_index + 1, LEVELS.size()
		],
		ShittyStyle.RED
	)
	SignalBus.toast_requested.emit("La pub t'avait prévenu : 0,1 %.", ShittyStyle.RED)
	_refresh_controls()
	finish(false, score, 0.8)


## Le compte à rebours DU NIVEAU est écoulé : défaite propre et définitive.
func _on_level_timeout() -> void:
	if _ending or _advancing or not is_playable():
		return
	if _endless:
		_endless_timeout()
		return
	_ending = true
	_auto_validate_pending = false
	_stop_loops()
	_kill_banner_tween()
	_clear_hint()
	sfx(&"lose", 0.0)
	haptic(140)
	shake(20.0, 0.50)
	_flash(ShittyStyle.RED, 0.42, 0.60)
	_show_banner(
		"TEMPS ÉCOULÉ",
		"Niveau %d / %d. %d chats encore mal rangés, et la pub qui ricane." % [
			_level_index + 1, LEVELS.size(), _cat_count - _correct_total()
		],
		ShittyStyle.RED
	)
	SignalBus.toast_requested.emit("La pub t'avait prévenu : 0,1 %.", ShittyStyle.RED)
	_refresh_controls()
	finish(false, score, 0.8)


## Fin du mode SANS-FIN : le chrono a lâché, mais le score est ENCAISSÉ.
## Pas de "RATÉ" : la partie se termine en succès (finish(true)).
func _endless_timeout() -> void:
	if _ending or _advancing or not is_playable():
		return
	_ending = true
	_auto_validate_pending = false
	_finish_issued = true
	_stop_loops()
	_kill_banner_tween()
	_clear_hint()
	sfx(&"star", 0.0)
	sfx(&"win", 0.05)
	haptic(140)
	shake(14.0, 0.45)
	_flash(Color(0.80, 0.92, 1.0), 0.35, 0.60)
	_show_banner(
		"SANS-FIN TERMINÉ · TABLEAU %d" % maxi(1, _endless_board),
		"%d tableau(x) nettoyé(s). %d points sauvés : la pub n'a pas gagné." % [
			_endless_boards_cleared, score
		],
		ShittyStyle.GREEN
	)
	_update_hint()
	_refresh_controls()
	finish(true, score, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if not is_playable() or _ending or _advancing or _summary_active:
		return
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_U:
			_on_undo_pressed()
		KEY_T:
			_on_sort_pressed()
		KEY_P:
			_on_perch_pressed()
		KEY_H:
			_on_hint_pressed()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_on_validate_pressed()


# ============================================================================
#  ENTRÉES TACTILES / SOURIS
# ============================================================================
## Toute la surface de jeu est testée à la main : un appui dans une bande
## d'étagère cible la place la plus proche. Les zones font au minimum
## 140 × 120 px, donc très confortables au doigt.
func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mouse := event as InputEventMouseButton
	if mouse.button_index != MOUSE_BUTTON_LEFT or not mouse.pressed:
		return
	if not is_playable() or _ending or _locked or _solved or _advancing or _summary_active:
		return
	if _atoms.is_empty():
		return
	_on_board_tap(mouse.position)
	accept_event()


func _on_board_tap(position: Vector2) -> void:
	if _summary_active or _ending or _advancing or _locked or _solved:
		return
	if _band_top.is_empty() or _plank_y.is_empty():
		return
	var puzzle_top := _band_top[0]
	var puzzle_bottom := _plank_y[_plank_y.size() - 1] + 28.0
	if position.y < puzzle_top - 8.0 or position.y > puzzle_bottom:
		return

	var shelf := int(clampf(
		floor((position.y - puzzle_top) / maxf(1.0, _band_height)),
		0.0,
		float(_shelf_count - 1)
	))
	var usable := size.x - MARGIN * 2.0
	var slot_w := usable / float(maxi(1, _slot_count))
	var slot := int(clampf(
		floor((position.x - MARGIN) / maxf(1.0, slot_w)),
		0.0,
		float(_slot_count - 1)
	))
	_tap_cell(shelf, slot)


func _tap_cell(shelf: int, slot: int) -> void:
	if _summary_active or _ending or _advancing or _locked or _solved:
		return
	if shelf < 0 or shelf >= _atoms.size():
		return
	var row: Array = _atoms[shelf]
	if slot < 0 or slot >= row.size():
		return
	var cat: CatView = row[slot]
	if not is_instance_valid(cat):
		return

	if _selected == null:
		_select_cat(cat)
	elif _selected == cat:
		_deselect(false)
		sfx(&"click", 0.25)
	else:
		_request_swap(_selected, cat)


# ============================================================================
#  SÉLECTION
# ============================================================================
func _select_cat(cat: CatView) -> void:
	_deselect(true)
	_selected = cat
	cat.set_selected(true)
	# Pas d'indice de couleur pour un chat mystère : ce serait vendre la mèche.
	var show_color_hints := not cat.is_mystery()
	for other in _all_cats():
		other.set_hint(
			show_color_hints
			and other != cat
			and other.color_id == cat.color_id
			and not other.is_mystery()
		)

	if _lift_tween != null and _lift_tween.is_valid():
		_lift_tween.kill()
	_lift_tween = create_tween().set_parallel(true)
	_lift_tween.tween_property(
		cat, "position", _cell_pos(cat.shelf, cat.slot) + Vector2(0.0, -16.0), 0.16
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_lift_tween.tween_property(cat, "scale", Vector2(1.09, 1.09), 0.16) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	sfx(&"click", 0.18)
	haptic(18)
	_update_hint()
	if _rng.randf() < 0.30:
		float_text(
			"MIAOU !",
			cat.position + Vector2(_cat_size.x * 0.5 - 34.0, -12.0),
			ShittyStyle.DARK_INK,
			24
		)


func _deselect(immediate: bool) -> void:
	# Un tween de désélection peut encore courir : on le tue d'abord pour
	# qu'il ne se batte pas avec une nouvelle sélection (double tap rapide).
	if _deselect_tween != null and _deselect_tween.is_valid():
		_deselect_tween.kill()
	_deselect_tween = null
	if _selected == null:
		return
	var cat := _selected
	_selected = null
	cat.set_selected(false)
	for other in _all_cats():
		other.set_hint(false)

	if _lift_tween != null and _lift_tween.is_valid():
		_lift_tween.kill()
	_lift_tween = null

	if immediate:
		cat.position = _cell_pos(cat.shelf, cat.slot)
		cat.scale = Vector2.ONE
		cat.rotation = 0.0
	else:
		_deselect_tween = create_tween().set_parallel(true)
		_deselect_tween.tween_property(cat, "position", _cell_pos(cat.shelf, cat.slot), 0.15) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_deselect_tween.tween_property(cat, "scale", Vector2.ONE, 0.15) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_update_hint()


# ============================================================================
#  ÉCHANGE DE DEUX CHATS
# ============================================================================
func _request_swap(cat_a: CatView, cat_b: CatView) -> void:
	var shelf_a := cat_a.shelf
	var slot_a := cat_a.slot
	var shelf_b := cat_b.shelf
	var slot_b := cat_b.slot

	_deselect(true)
	_clear_hint()
	_idle_time = 0.0
	var correct_before := _correct_total()

	# On mémorise l'échange de CASES : annuler = refaire le même échange, donc
	# la pile de coups reste valide même après d'autres échanges. On garde aussi
	# le combo avant le coup et, plus tard, les points exacts qu'il rapporte
	# (pour qu'ANNULER ne permette pas de farmer le score).
	_history.append({
		"cells": Vector4i(shelf_a, slot_a, shelf_b, slot_b),
		"combo_before": _combo,
		"awarded": 0,
		"shelves": [],
	})
	_moves += 1
	_total_moves += 1
	_update_moves_label()

	_set_locked(true)
	var tween := _swap_cells(shelf_a, slot_a, shelf_b, slot_b)
	await tween.finished
	if not is_inside_tree():
		return
	# Le chrono a pu expirer pendant l'animation : on ne touche plus au score.
	if not is_playable():
		_set_locked(false)
		return
	_on_move_landed(shelf_a, slot_a, shelf_b, slot_b, correct_before)


## Échange les deux chats de deux cases (modèle + nœuds + animation en arc).
## Renvoie le Tween : l'appelant peut l'attendre pour enchaîner les séquences.
func _swap_cells(
	shelf_a: int,
	slot_a: int,
	shelf_b: int,
	slot_b: int,
	arc: float = 96.0,
	duration: float = SWAP_DURATION
) -> Tween:
	var cat_a: CatView = _atoms[shelf_a][slot_a]
	var cat_b: CatView = _atoms[shelf_b][slot_b]

	# Modèle.
	var color_tmp: int = _grid[shelf_a][slot_a]
	_grid[shelf_a][slot_a] = _grid[shelf_b][slot_b]
	_grid[shelf_b][slot_b] = color_tmp

	# Nœuds.
	_atoms[shelf_a][slot_a] = cat_b
	_atoms[shelf_b][slot_b] = cat_a
	cat_a.shelf = shelf_b
	cat_a.slot = slot_b
	cat_b.shelf = shelf_a
	cat_b.slot = slot_a

	var target_a := _cell_pos(shelf_b, slot_b)
	var target_b := _cell_pos(shelf_a, slot_a)
	var from_a := cat_a.position
	var from_b := cat_b.position

	var tween := create_tween()
	tween.tween_method(_step_arc.bind(cat_a, from_a, target_a, arc), 0.0, 1.0, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_method(_step_arc.bind(cat_b, from_b, target_b, arc * 0.86), 0.0, 1.0, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_land_cats.bind(cat_a, target_a, cat_b, target_b))
	return tween


## Position d'un chat sur son arc de saut.
func _step_arc(value: float, cat: CatView, from_position: Vector2, target_position: Vector2, arc: float) -> void:
	if not is_instance_valid(cat):
		return
	var point := from_position.lerp(target_position, value)
	point.y -= sin(PI * value) * arc
	cat.position = point
	cat.rotation = signf(target_position.x - from_position.x) * sin(PI * value) * 0.10


## Réception : squash & stretch sur l'étagère, poussière de neige, rebond.
func _land_cats(cat_a: CatView, pos_a: Vector2, cat_b: CatView, pos_b: Vector2) -> void:
	for pair in [[cat_a, pos_a], [cat_b, pos_b]]:
		var cat: CatView = pair[0]
		var target: Vector2 = pair[1]
		if not is_instance_valid(cat):
			continue
		cat.position = target
		cat.rotation = 0.0
		cat.scale = Vector2(1.16, 0.84)
		var squash := create_tween()
		squash.tween_property(cat, "scale", Vector2.ONE, 0.24) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		burst(
			target + Vector2(_cat_size.x * 0.5, _cat_size.y - 4.0),
			Color(0.94, 0.97, 1.0, 0.65),
			4,
			70.0
		)
		_scene.bounce_shelf(cat.shelf)
		if cat.is_mystery():
			_reveal_mystery(cat)
	sfx(&"pop", 0.18)
	haptic(14)


## Un chat mystère vient d'être déplacé : la couleur de ses yeux est révélée.
func _reveal_mystery(cat: CatView) -> void:
	if cat == null or not is_instance_valid(cat) or not cat.is_mystery():
		return
	cat.set_mystery(false)
	_mystery_cats.erase(cat)
	var center := cat.position + Vector2(_cat_size.x * 0.5, _cat_size.y * 0.5)
	var revealed_eye := cat.eye_color()
	burst(center, revealed_eye, 18, 250.0)
	burst(center, Color(0.85, 0.96, 1.0), 10, 180.0)
	float_text(
		"YEUX RÉVÉLÉS !",
		cat.position + Vector2(_cat_size.x * 0.5 - 76.0, -20.0),
		revealed_eye,
		24
	)
	sfx(&"star", 0.10)
	haptic(35)


func _on_move_landed(
	shelf_a: int,
	slot_a: int,
	shelf_b: int,
	slot_b: int,
	correct_before: int
) -> void:
	# Le chrono a pu expirer pendant le vol : on ne crédite plus rien.
	if not is_playable():
		_set_locked(false)
		return
	var score_before := score
	var completed_before: Array = _completed_shelves.keys()
	# (les arguments shelf/slot servent à retrouver le chat qui a atterri)
	var correct_now := _correct_total()
	var delta := correct_now - correct_before
	var landed: CatView = _atoms[shelf_b][slot_b]
	var landed_position := Vector2(size.x * 0.5, 320.0)
	if is_instance_valid(landed):
		landed_position = landed.position + Vector2(_cat_size.x * 0.5, -6.0)

	if delta > 0:
		_combo = mini(_combo + 1, COMBO_MAX)
		var per_cat := SCORE_PER_CAT + 5 * (_combo - 1)
		var gain := per_cat * delta
		add_score(gain)
		float_text("+%d" % gain, landed_position + Vector2(-26.0, -36.0), ShittyStyle.YELLOW, 30)
		sfx(&"coin", 0.14)
		haptic(20)
		if _combo >= 2:
			_show_combo()
			float_text("PRRR !", landed_position + Vector2(-40.0, -74.0), ShittyStyle.PINK, 22)
	else:
		_combo = 0
		if _combo_label != null:
			_combo_label.visible = false

	_check_completed_shelves()
	# Mémorise le gain EXACT du coup (points + étagères complétées) : ANNULER
	# pourra le rembourser, ce qui rend le farm de score impossible.
	if not _history.is_empty():
		var entry: Dictionary = _history[_history.size() - 1]
		entry["awarded"] = score - score_before
		var new_shelves: Array = []
		for shelf_key in _completed_shelves.keys():
			if not completed_before.has(shelf_key):
				new_shelves.append(int(shelf_key))
		entry["shelves"] = new_shelves
	_set_locked(false)
	_check_solved()
	_update_hint()


# ============================================================================
#  SCORE / ÉTAGÈRES / NIVEAUX
# ============================================================================
## Crédite les chats correctement posés par un pouvoir (au tarif normal, sans
## multiplicateur de combo : le combo ne concerne que les échanges du joueur).
func _award_placement_delta(correct_before: int) -> void:
	var delta := _correct_total() - correct_before
	if delta <= 0:
		return
	var gain := SCORE_PER_CAT * delta
	add_score(gain)
	float_text(
		"+%d" % gain,
		Vector2(size.x * 0.5 - 28.0, _float_center_y() + 26.0),
		ShittyStyle.YELLOW,
		30
	)
	sfx(&"coin", 0.10)
	haptic(20)


func _check_completed_shelves() -> void:
	for shelf in _shelf_count:
		if _completed_shelves.has(shelf):
			continue
		if not _shelf_complete(shelf):
			continue
		_completed_shelves[shelf] = true
		add_score(SCORE_SHELF)
		var color := _majority_color(shelf)
		var eye_tint: Color = CatView.EYE_COLORS[clampi(color, 0, CatView.EYE_COLORS.size() - 1)]
		var center := Vector2(size.x * 0.5, _plank_y[shelf] - 54.0)
		_scene.bounce_shelf(shelf)
		burst(center, eye_tint, 20, 300.0)
		burst(center, Color(1.0, 0.95, 0.70), 10, 220.0)
		float_text(
			"ÉTAGÈRE TRIÉE  +%d" % SCORE_SHELF,
			Vector2(size.x * 0.5 - 160.0, _plank_y[shelf] - 48.0),
			ShittyStyle.YELLOW,
			28
		)
		sfx(&"coin", 0.05)
		sfx(&"star", 0.10)
		haptic(45)
		shake(6.0, 0.22)


func _check_solved() -> void:
	if _solved or not is_playable() or _advancing:
		return
	if not _is_sorted():
		return

	_solved = true
	_solved_at = elapsed_time
	_auto_validate_pending = true
	sfx(&"win", 0.05)
	sfx(&"star", 0.0)
	haptic(80)
	if _endless:
		_show_banner(
			"TABLEAU %d TERMINÉ !" % _endless_board,
			"Valide pour enchaîner : le prochain chrono sera plus court.",
			ShittyStyle.YELLOW
		)
	elif _level_index >= LEVELS.size() - 1:
		_show_banner(
			"TOUT EST TRIÉ !",
			"La pub n'en revient pas. Valide pour finir.",
			ShittyStyle.YELLOW
		)
	else:
		_show_banner(
			"NIVEAU %d TERMINÉ !" % (_level_index + 1),
			"Valide pour enchaîner sur le niveau %d." % (_level_index + 2),
			ShittyStyle.YELLOW
		)
	_start_validate_pulse()
	_refresh_controls()
	_update_hint()


## Appelé par VALIDER (ou automatiquement après SOLVED_AUTO_DELAY).
## Grille triée => niveau suivant, victoire finale ou tableau sans-fin suivant.
func _confirm_level() -> void:
	if _advancing or _ending or not is_playable():
		return
	if not _is_sorted():
		return
	if _endless:
		_advance_endless_board()
	elif _level_index >= LEVELS.size() - 1:
		_win()
	else:
		_advance_to_next_level()


## Célébration courte, remise à niveau des pouvoirs, puis niveau suivant.
func _advance_to_next_level() -> void:
	_advancing = true
	_auto_validate_pending = false
	_stop_loops()
	_refresh_controls()

	var config: Dictionary = _level_config()
	var bonus := int(config.get("clear_bonus", 0))
	var efficiency_gain := _efficiency_bonus(config)
	var total_gain := bonus + efficiency_gain
	add_score(total_gain)
	_record_level_stat(_level_index, score - _level_start_score)
	_clear_hint()
	sfx(&"win", 0.0)
	sfx(&"coin", 0.05)
	haptic(110)
	shake(13.0, 0.40)
	_flash(Color(1.0, 0.95, 0.75), 0.35, 0.5)
	_confetti()
	_cat_rain()

	var gain_text := "+%d points" % total_gain
	if efficiency_gain > 0:
		gain_text += " (dont +%d d'efficacité en %d coups)" % [efficiency_gain, _moves]
	var next_config: Dictionary = LEVELS[mini(_level_index + 1, LEVELS.size() - 1)]
	var next_text := "NIVEAU %d/%d — %s" % [
		_level_index + 2, LEVELS.size(), String(next_config.get("new", ""))
	]
	_show_banner(
		"NIVEAU %d TERMINÉ !" % (_level_index + 1),
		"%s.\n%s" % [gain_text, next_text],
		ShittyStyle.GREEN
	)

	await get_tree().create_timer(LEVEL_CELEBRATION_TIME).timeout
	if not is_inside_tree() or _ending:
		return

	_refill_charges(_level_index)
	_level_index += 1
	_load_level()
	_advancing = false
	_refresh_controls()


## Célébration + bonus + recharges, puis TABLEAU SANS-FIN suivant.
func _advance_endless_board() -> void:
	_advancing = true
	_auto_validate_pending = false
	_stop_loops()
	_refresh_controls()

	var config: Dictionary = _current_config()
	var bonus := int(config.get("clear_bonus", 0))
	var efficiency_gain := _efficiency_bonus(config)
	var total_gain := bonus + efficiency_gain
	add_score(total_gain)
	_endless_boards_cleared += 1
	_clear_hint()
	sfx(&"win", 0.0)
	sfx(&"coin", 0.05)
	haptic(110)
	shake(13.0, 0.40)
	_flash(Color(1.0, 0.95, 0.75), 0.35, 0.5)
	_confetti()
	_cat_rain()

	var gain_text := "+%d points" % total_gain
	if efficiency_gain > 0:
		gain_text += " (dont +%d d'efficacité)" % efficiency_gain
	var next_config: Dictionary = _endless_config(_endless_board + 1)
	_show_banner(
		"TABLEAU %d TERMINÉ !" % _endless_board,
		"%s.\nTableau %d : %d chats mystère, %d s." % [
			gain_text,
			_endless_board + 1,
			int(next_config.get("mystery", 2)),
			int(next_config.get("level_time", 90.0)),
		],
		ShittyStyle.GREEN
	)

	# Recharges de pouvoirs réduites (puis nulles) : la pression monte.
	var refill: Array = config.get("refill", [0, 0, 0])
	_undo_charges = mini(UNDO_MAX, _undo_charges + int(refill[0]))
	_sort_charges = mini(SORT_MAX, _sort_charges + int(refill[1]))
	_perch_charges = mini(PERCH_MAX, _perch_charges + int(refill[2]))

	await get_tree().create_timer(LEVEL_CELEBRATION_TIME).timeout
	if not is_inside_tree() or _ending:
		return

	_endless_board += 1
	_load_level()
	_advancing = false
	_refresh_controls()


func _win() -> void:
	if _ending or not is_playable():
		return
	_ending = true
	_auto_validate_pending = false
	_stop_loops()
	_kill_banner_tween()
	_clear_hint()
	# Bonus de nettoyage du dernier niveau + bonus d'efficacité, enregistrés
	# dans les statistiques du niveau, puis bonus de victoire finale.
	var config := _level_config()
	var clear_bonus := int(config.get("clear_bonus", 0))
	var efficiency_gain := _efficiency_bonus(config)
	add_score(clear_bonus + efficiency_gain)
	_record_level_stat(_level_index, score - _level_start_score)
	add_score(SCORE_WIN)

	sfx(&"win", 0.0)
	haptic(140)
	shake(18.0, 0.55)
	_flash(Color(1.0, 0.96, 0.78), 0.45, 0.65)
	var sub := "%d niveaux, %d coups." % [LEVELS.size(), _total_moves]
	if efficiency_gain > 0:
		sub += " Bonus d'efficacité +%d." % efficiency_gain
	sub += " Même chat, autre regard. La pub n'a pas menti, pour une fois."
	_show_banner(
		"%d NIVEAUX TERMINÉS !" % LEVELS.size(),
		sub + "\nRésumé dans un instant...",
		ShittyStyle.YELLOW
	)
	_confetti()
	_cat_rain()
	_update_pips()
	_refresh_controls()

	# Célébration courte, puis le résumé détaillé. Le finish() réel part quand
	# le joueur tape TERMINER, ou automatiquement après SUMMARY_AUTO_DELAY.
	if _summary_tween != null and _summary_tween.is_valid():
		_summary_tween.kill()
	_summary_tween = create_tween()
	_summary_tween.tween_interval(SUMMARY_DELAY)
	_summary_tween.tween_callback(_show_summary)


# ============================================================================
#  RÉSUMÉ DE FIN DE PARTIE
# ============================================================================
## Affiche le résumé détaillé (un bloc par niveau + total + rang).
## Le joueur tape TERMINER ; sinon ça se ferme tout seul après 8 s.
func _show_summary() -> void:
	if _summary_active or _finish_issued or not is_instance_valid(_summary_layer):
		return
	_summary_active = true
	_summary_auto_left = SUMMARY_AUTO_DELAY
	_kill_banner_tween()
	_hide_banner_now()
	_clear_hint()
	if _hint_label != null:
		_hint_label.text = "%d niveaux terminés. La pub s'incline." % LEVELS.size()
		_hint_label.add_theme_color_override("font_color", ShittyStyle.YELLOW)
	_refresh_controls()
	_update_pips()

	_summary_title.text = "%d NIVEAUX TERMINÉS !" % LEVELS.size()
	_summary_sub.text = "0,1 % des joueurs. La pub te propose de continuer, forcément."

	var rows := ""
	var total_time := 0.0
	for stat in _level_stats:
		total_time += float(stat.get("time", 0.0))
		rows += "N%d · %s — %d PTS\n" % [
			int(stat.get("index", 0)) + 1,
			String(stat.get("name", "")),
			int(stat.get("points", 0)),
		]
		rows += "   %s · %d coups · %s\n" % [
			_format_time(float(stat.get("time", 0.0))),
			int(stat.get("moves", 0)),
			ShittyStyle.stars_text(int(stat.get("stars", 1))),
		]
	_summary_rows.text = rows
	_summary_total.text = "TOTAL : %d PTS · %d COUPS · %s" % [
		score, _total_moves, _format_time(total_time)
	]
	_summary_rank.text = _compute_summary_rank(score)
	_summary_button.text = "TERMINER"
	_summary_continue_button.disabled = false
	_summary_auto_label.text = "Sans réponse : TERMINER dans %d s" % int(SUMMARY_AUTO_DELAY)

	_summary_layer.visible = true
	pop(_summary_panel)
	sfx(&"star", 0.0)
	sfx(&"win", 0.05)
	haptic(120)
	_flash(Color(1.0, 0.96, 0.80), 0.25, 0.45)


## Le joueur choisit de continuer : bascule en mode SANS-FIN.
func _continue_endless_from_summary() -> void:
	if not _summary_active or _finish_issued:
		return
	_start_endless()


## Démarre (ou relance) le mode SANS-FIN au tableau 1.
func _start_endless() -> void:
	if _finish_issued:
		return
	_kill_banner_tween()
	_summary_active = false
	_summary_auto_left = 0.0
	if is_instance_valid(_summary_layer):
		_summary_layer.visible = false
	_endless = true
	_endless_board = 1
	_endless_boards_cleared = 0
	_ending = false
	_advancing = false
	_solved = false
	_auto_validate_pending = false
	# Pouvoirs : on repart avec un minimum, puis les recharges se raréfient.
	# En sans-fin on ne garde qu'UNE charge d'indice (l'indice auto reste gratuit).
	_hint_charges = 1
	_undo_charges = maxi(_undo_charges, 3)
	_sort_charges = maxi(_sort_charges, 1)
	_perch_charges = maxi(_perch_charges, 1)
	_load_level()
	sfx(&"win", 0.0)
	sfx(&"spawn", 0.12)
	haptic(120)
	_refresh_controls()


## Rang final, purement parodique, basé sur le score total.
func _compute_summary_rank(total_score: int) -> String:
	if total_score >= 5200:
		return "RANG : LÉGENDE DE LA PUB (0,001 %)"
	if total_score >= 4400:
		return "RANG : TRIEUR D'ÉLITE"
	if total_score >= 3500:
		return "RANG : CHAT DOUÉ"
	if total_score >= 2600:
		return "RANG : APPRENTI DE LA PUB"
	return "RANG : PORTEUR D'EAU"


## Ferme le résumé et termine la partie (appelé par TERMINER ou le timer).
func _finish_from_summary() -> void:
	if _finish_issued:
		return
	_finish_issued = true
	_summary_active = false
	_summary_auto_left = 0.0
	if is_instance_valid(_summary_layer):
		_summary_layer.visible = false
	_stop_loops()
	sfx(&"win", 0.0)
	haptic(90)
	_flash(Color(1.0, 0.97, 0.82), 0.30, 0.50)
	finish(true, score, FINISH_DELAY)


# ============================================================================
#  VALIDATION
# ============================================================================
func _on_validate_pressed() -> void:
	if not is_playable() or _ending or _locked or _advancing or _summary_active:
		return

	if _is_sorted():
		_confirm_level()
		return

	# Raté : on ne punit pas, on montre gentiment ce qui cloche.
	var misplaced := _cat_count - _correct_total()
	sfx(&"error", 0.10)
	haptic(80)
	shake(11.0, 0.32)
	_flash(ShittyStyle.RED, 0.20, 0.30)
	float_text(
		"ENCORE %d CHATS MAL RANGÉS" % misplaced,
		Vector2(size.x * 0.5 - 200.0, _float_center_y()),
		ShittyStyle.RED,
		30
	)
	SignalBus.toast_requested.emit(
		"Presque. C'est exactement ce que dit la pub.",
		ShittyStyle.YELLOW
	)
	_highlight_wrong(1.5)


## Entoure en rouge les chats qui ne partagent pas la couleur majoritaire de
## leur étagère, pendant `duration` secondes.
func _highlight_wrong(duration: float) -> void:
	_clear_wrong()
	for cat in _all_cats():
		if not is_instance_valid(cat):
			continue
		cat.set_wrong(cat.color_id != _majority_color(cat.shelf))
	if _wrong_tween != null and _wrong_tween.is_valid():
		_wrong_tween.kill()
	_wrong_tween = create_tween()
	_wrong_tween.tween_interval(duration)
	_wrong_tween.tween_callback(_clear_wrong)


func _clear_wrong() -> void:
	if _wrong_tween != null and _wrong_tween.is_valid():
		_wrong_tween.kill()
	_wrong_tween = null
	for cat in _all_cats():
		if is_instance_valid(cat):
			cat.set_wrong(false)


func _start_validate_pulse() -> void:
	if _validate_pulse != null and _validate_pulse.is_valid():
		_validate_pulse.kill()
	_validate_pulse = create_tween().set_loops()
	_validate_pulse.tween_property(_validate_button, "scale", Vector2(1.035, 1.035), 0.36) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_validate_pulse.tween_property(_validate_button, "scale", Vector2.ONE, 0.36) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ============================================================================
#  INDICES — aide douce (jamais d'échange automatique)
# ============================================================================
## Bouton INDICE : consomme 1 charge et surligne un bon échange pendant 1,5 s.
func _on_hint_pressed() -> void:
	if not is_playable() or _ending or _locked or _solved or _advancing or _summary_active:
		return
	if _hint_charges <= 0:
		sfx(&"error", 0.10)
		float_text(
			"PLUS D'INDICE",
			Vector2(size.x * 0.5 - 120.0, _float_center_y()),
			ShittyStyle.RED,
			28
		)
		return
	_show_hint(true)


func _is_hint_active() -> bool:
	return _hint_cat_a != null and _hint_timer > 0.0


## Surligne deux chats qui forment un bon échange.
## use_charge = false : indice automatique gratuit (après HINT_AUTO_DELAY).
func _show_hint(use_charge: bool) -> void:
	if not is_playable() or _ending or _locked or _solved or _advancing or _summary_active:
		return
	if use_charge and _hint_charges <= 0:
		return
	var pair := _find_hint_pair()
	if pair.size() < 2:
		return
	if use_charge:
		_hint_charges -= 1
		_refresh_controls()
	_clear_hint()
	_hint_cat_a = pair[0]
	_hint_cat_b = pair[1]
	_hint_timer = HINT_DURATION
	_idle_time = 0.0
	if is_instance_valid(_hint_cat_a):
		_hint_cat_a.set_suggested(true)
	if is_instance_valid(_hint_cat_b):
		_hint_cat_b.set_suggested(true)
	sfx(&"star", 0.12)
	haptic(20)
	float_text(
		"INDICE",
		Vector2(size.x * 0.5 - 48.0, _float_center_y() - 24.0),
		Color(0.65, 0.95, 1.0),
		26
	)
	_update_hint()


## Retire immédiatement l'indice affiché (les chats ne bougent pas).
func _clear_hint() -> void:
	if is_instance_valid(_hint_cat_a):
		_hint_cat_a.set_suggested(false)
	if is_instance_valid(_hint_cat_b):
		_hint_cat_b.set_suggested(false)
	_hint_cat_a = null
	_hint_cat_b = null
	if _hint_timer > 0.0:
		_hint_timer = 0.0
		_update_hint()


## Cherche un échange qui améliore la grille. Priorité au gain immédiat de
## chats bien placés, sinon meilleur échange du plan de l'étagère la plus proche
## d'être triée (jamais un échange qui ferait perdre des chats bien placés).
## Ne modifie JAMAIS la grille.
func _find_hint_pair() -> Array:
	var base := _correct_total()
	var cats := _all_cats()
	var best_a: CatView = null
	var best_b: CatView = null
	var best_delta := 0
	for i in cats.size():
		var cat_a: CatView = cats[i]
		for j in range(i + 1, cats.size()):
			var cat_b: CatView = cats[j]
			var delta := _simulate_swap_delta(
				cat_a.shelf, cat_a.slot, cat_b.shelf, cat_b.slot, base
			)
			if delta > best_delta:
				best_delta = delta
				best_a = cat_a
				best_b = cat_b
	if best_delta > 0 and is_instance_valid(best_a) and is_instance_valid(best_b):
		return [best_a, best_b]

	# Repli : un échange du plan de collecte de la meilleure étagère, en
	# préférant celui qui ne fait pas baisser le nombre de chats bien placés.
	var pick := _pick_best_shelf_color()
	if pick.is_empty():
		return []
	var plan := _build_collect_plan(int(pick["color"]), int(pick["shelf"]))
	if plan.is_empty():
		return []
	var best_plan_move := Vector4i.ZERO
	var best_plan_delta := -9999
	var has_plan_move := false
	for move_variant in plan:
		var candidate: Vector4i = move_variant
		var delta := _simulate_swap_delta(
			candidate.x, candidate.y, candidate.z, candidate.w, base
		)
		if not has_plan_move or delta > best_plan_delta:
			best_plan_delta = delta
			best_plan_move = candidate
			has_plan_move = true
	# Un indice ne doit jamais conseiller un coup qui fait régresser la grille.
	if not has_plan_move or best_plan_delta < 0:
		return []
	return [
		_atoms[best_plan_move.x][best_plan_move.y],
		_atoms[best_plan_move.z][best_plan_move.w],
	]


## Calcule le gain de chats bien placés d'un échange SANS modifier la grille.
func _simulate_swap_delta(
	shelf_a: int,
	slot_a: int,
	shelf_b: int,
	slot_b: int,
	base: int
) -> int:
	var color_a: int = _grid[shelf_a][slot_a]
	var color_b: int = _grid[shelf_b][slot_b]
	if color_a == color_b:
		return 0
	_grid[shelf_a][slot_a] = color_b
	_grid[shelf_b][slot_b] = color_a
	var delta := _correct_total() - base
	_grid[shelf_a][slot_a] = color_a
	_grid[shelf_b][slot_b] = color_b
	return delta


# ============================================================================
#  POUVOIRS — ANNULER, TRIER, SE PERCHER
# ============================================================================
func _on_round_button_pressed(kind: int) -> void:
	match kind:
		ActionButtonScript.KIND_UNDO:
			_on_undo_pressed()
		ActionButtonScript.KIND_SORT:
			_on_sort_pressed()
		ActionButtonScript.KIND_PERCH:
			_on_perch_pressed()
		ActionButtonScript.KIND_HINT:
			_on_hint_pressed()


func _on_undo_pressed() -> void:
	if not is_playable() or _ending or _locked or _solved or _advancing:
		return
	if _undo_charges <= 0:
		sfx(&"error", 0.10)
		float_text("PLUS D'ANNULATION", Vector2(size.x * 0.5 - 150.0, _float_center_y()), ShittyStyle.RED, 28)
		return
	if _history.is_empty():
		sfx(&"pop", 0.22)
		float_text("RIEN À ANNULER", Vector2(size.x * 0.5 - 130.0, _float_center_y()), ShittyStyle.BLUE, 28)
		return

	_deselect(true)
	_clear_hint()
	_undo_charges -= 1
	_idle_time = 0.0
	_moves = maxi(0, _moves - 1)
	_total_moves = maxi(0, _total_moves - 1)
	_update_moves_label()
	var entry: Dictionary = _history.pop_back()
	var move: Vector4i = entry.get("cells", Vector4i.ZERO)
	_set_locked(true)

	sfx(&"whoosh", 0.12)
	haptic(28)
	var tween := _swap_cells(move.x, move.y, move.z, move.w, 120.0, 0.24)
	await tween.finished
	if not is_inside_tree():
		return
	# Fin de partie pendant l'animation : pas de remboursement après le finish.
	if not is_playable():
		_set_locked(false)
		return

	# ANNULER annule AUSSI les points du coup : sans ça, on pouvait rejouer le
	# même échange en boucle en encaissant les points à chaque fois (farm de
	# score, 3 étoiles et record faciles).
	var awarded := int(entry.get("awarded", 0))
	if awarded > 0:
		_set_score_value(score - awarded)
	for shelf_key in entry.get("shelves", []):
		_completed_shelves.erase(int(shelf_key))
	_combo = int(entry.get("combo_before", 0))
	if _combo_label != null:
		_combo_label.visible = _combo >= 2
	_set_locked(false)
	float_text("ANNULÉ", Vector2(size.x * 0.5 - 70.0, _float_center_y() - 20.0), ShittyStyle.BLUE, 30)
	SignalBus.toast_requested.emit("Annulé. La pub ne le saura jamais.", ShittyStyle.BLUE)
	_update_hint()


func _on_sort_pressed() -> void:
	if not is_playable() or _ending or _locked or _solved or _advancing:
		return
	if _sort_charges <= 0:
		sfx(&"error", 0.10)
		float_text("PLUS DE TRI", Vector2(size.x * 0.5 - 110.0, _float_center_y()), ShittyStyle.RED, 28)
		return

	var pick := _pick_best_shelf_color()
	if pick.is_empty():
		_check_solved()
		return
	var plan := _build_collect_plan(int(pick["color"]), int(pick["shelf"]))
	if plan.is_empty():
		_check_solved()
		return

	_deselect(true)
	_clear_hint()
	_sort_charges -= 1
	_idle_time = 0.0
	var correct_before := _correct_total()
	_set_locked(true)
	sfx(&"whoosh", 0.08)
	haptic(50)
	float_text("TRIER !", Vector2(size.x * 0.5 - 80.0, _float_center_y() - 30.0), ShittyStyle.YELLOW, 34)
	SignalBus.toast_requested.emit("Trié. La pub n'avait pas prévu ça.", ShittyStyle.YELLOW)

	await _run_swap_plan(plan, 110.0, 0.26)
	if not is_inside_tree():
		return
	# Le chrono a pu expirer pendant la séquence : on ne crédite plus rien.
	if not is_playable():
		_set_locked(false)
		return

	_award_placement_delta(correct_before)
	_check_completed_shelves()
	_set_locked(false)
	_check_solved()
	_update_hint()


func _on_perch_pressed() -> void:
	if not is_playable() or _ending or _locked or _solved or _advancing:
		return
	if _perch_charges <= 0:
		sfx(&"error", 0.10)
		float_text("PLUS DE PERCHOIR", Vector2(size.x * 0.5 - 160.0, _float_center_y()), ShittyStyle.RED, 28)
		return

	# La couleur du chat sélectionné décide qui grimpe ; sinon la mieux placée.
	var preferred := -1
	if _selected != null:
		preferred = _selected.color_id
	var pick := _pick_color_placement(preferred)
	if pick.is_empty():
		_check_solved()
		return
	var plan := _build_collect_plan(int(pick["color"]), int(pick["shelf"]))
	if plan.is_empty():
		_check_solved()
		return

	_deselect(true)
	_clear_hint()
	_perch_charges -= 1
	_idle_time = 0.0
	var correct_before := _correct_total()
	_set_locked(true)
	sfx(&"whoosh", 0.05)
	sfx(&"spawn", 0.12)
	haptic(60)
	shake(5.0, 0.20)
	float_text("PERCHÉS !", Vector2(size.x * 0.5 - 90.0, _float_center_y() - 30.0), ShittyStyle.PINK, 34)
	SignalBus.toast_requested.emit(
		"Les chats ont grimpé. Personne ne les a vus redescendre.",
		ShittyStyle.PINK
	)

	await _run_swap_plan(plan, 210.0, 0.40)
	if not is_inside_tree():
		return
	# Le chrono a pu expirer pendant la séquence : on ne crédite plus rien.
	if not is_playable():
		_set_locked(false)
		return

	_award_placement_delta(correct_before)
	_check_completed_shelves()
	_set_locked(false)
	_check_solved()
	_update_hint()


## Exécute une liste d'échanges (Vector4i) l'un après l'autre, sans scoring
## intermédiaire : les bonus sont attribués une fois la séquence finie.
func _run_swap_plan(plan: Array, arc: float, duration: float) -> void:
	for move in plan:
		var swap: Vector4i = move
		if not is_inside_tree() or _ending or not is_playable():
			return
		var tween := _swap_cells(swap.x, swap.y, swap.z, swap.w, arc, duration)
		await tween.finished
		if not is_inside_tree():
			return
		await get_tree().create_timer(0.05).timeout
		if not is_inside_tree():
			return


## Choisit l'étagère non triée qui a le plus de chats d'une même couleur.
func _pick_best_shelf_color() -> Dictionary:
	var best: Dictionary = {}
	var best_count := 0
	for shelf in _shelf_count:
		if _shelf_complete(shelf):
			continue
		var counts := _shelf_counts(shelf)
		for color in _color_count:
			if int(counts[color]) > best_count:
				best_count = int(counts[color])
				best = {"shelf": shelf, "color": color}
	return best


## Choisit où faire grimper une couleur (celle du chat sélectionné si possible).
func _pick_color_placement(preferred_color: int) -> Dictionary:
	if preferred_color >= 0 and preferred_color < _color_count:
		var target := _best_shelf_for_color(preferred_color)
		if target >= 0 and int(_shelf_counts(target)[preferred_color]) < _slot_count:
			return {"shelf": target, "color": preferred_color}

	var best: Dictionary = {}
	var best_count := 0
	for color in _color_count:
		var target := _best_shelf_for_color(color)
		if target < 0:
			continue
		var count := int(_shelf_counts(target)[color])
		if count > best_count:
			best_count = count
			best = {"shelf": target, "color": color}
	return best


## Étagère non triée qui contient le plus de chats de cette couleur (-1 si
## cette couleur est déjà entièrement rangée).
func _best_shelf_for_color(color: int) -> int:
	var best := -1
	var best_count := 0
	for shelf in _shelf_count:
		var count := int(_shelf_counts(shelf)[color])
		if count >= _slot_count:
			continue
		if count > best_count:
			best_count = count
			best = shelf
	return best


## Construit la liste d'échanges qui regroupe tous les chats de `color` sur
## `target_shelf`. Les échanges sont disjoints, donc exécutables dans l'ordre.
func _build_collect_plan(color: int, target_shelf: int) -> Array:
	var plan: Array = []
	if _shelf_complete(target_shelf):
		return plan

	var wrong_cells: Array[Vector2i] = []
	for slot in _slot_count:
		if int(_grid[target_shelf][slot]) != color:
			wrong_cells.append(Vector2i(target_shelf, slot))

	var donor_cells: Array[Vector2i] = []
	for shelf in _shelf_count:
		if shelf == target_shelf:
			continue
		for slot in _slot_count:
			if int(_grid[shelf][slot]) == color:
				donor_cells.append(Vector2i(shelf, slot))

	var swap_count := mini(wrong_cells.size(), donor_cells.size())
	for k in swap_count:
		var wrong := wrong_cells[k]
		var donor := donor_cells[k]
		plan.append(Vector4i(wrong.x, wrong.y, donor.x, donor.y))
	return plan


# ============================================================================
#  VERROUILLAGE / CONTRÔLES
# ============================================================================
func _set_locked(value: bool) -> void:
	_locked = value
	_lock_elapsed = 0.0
	# Un resize a été demandé pendant l'animation : on recale maintenant.
	if not _locked and _resize_pending:
		_resize_pending = false
		_snap_cats_to_slots()
	_refresh_controls()


func _refresh_controls() -> void:
	var playable := is_playable() and not _ending and not _advancing and not _summary_active
	var powers_ok := playable and not _locked and not _solved
	if _undo_button != null:
		_undo_button.set_charges(_undo_charges)
		_undo_button.disabled = not powers_ok or _undo_charges <= 0
	if _sort_button != null:
		_sort_button.set_charges(_sort_charges)
		_sort_button.disabled = not powers_ok or _sort_charges <= 0
	if _perch_button != null:
		_perch_button.set_charges(_perch_charges)
		_perch_button.disabled = not powers_ok or _perch_charges <= 0
	if _hint_button != null:
		_hint_button.set_charges(_hint_charges)
		_hint_button.disabled = not powers_ok or _hint_charges <= 0
	if _validate_button != null:
		_validate_button.disabled = not playable or _locked


## Dernier filet de sécurité : recale tout le monde sur sa case et rend la main.
func _force_unlock() -> void:
	_locked = false
	_lock_elapsed = 0.0
	_resize_pending = false
	for shelf in _atoms.size():
		var row: Array = _atoms[shelf]
		for slot in row.size():
			var cat: CatView = row[slot]
			if is_instance_valid(cat):
				cat.position = _cell_pos(shelf, slot)
				cat.rotation = 0.0
				cat.scale = Vector2.ONE
	_refresh_controls()


# ============================================================================
#  PROGRESSION / NIVEAUX
# ============================================================================
func _level_config() -> Dictionary:
	return LEVELS[clampi(_level_index, 0, LEVELS.size() - 1)]


## Configuration du plateau courant : niveau d'histoire OU tableau sans-fin.
func _current_config() -> Dictionary:
	if _endless:
		return _endless_config(_endless_board)
	return _level_config()


## Génère la configuration d'un tableau SANS-FIN.
## Difficulté progressive : 2 → 3 chats mystère, timer 90 → 75 s, mélange de
## plus en plus fort, recharges de pouvoirs qui disparaissent.
func _endless_config(board: int) -> Dictionary:
	var b := maxi(1, board)
	var mystery := 2 if b < ENDLESS_THIRD_MYSTERY_BOARD else 3
	var seconds := maxf(
		ENDLESS_TIME_FLOOR,
		ENDLESS_TIME_START - ENDLESS_TIME_STEP * float(b - 1)
	)
	var ratio := maxf(
		ENDLESS_RATIO_FLOOR,
		ENDLESS_RATIO_START - ENDLESS_RATIO_STEP * float(b - 1)
	)
	var refill: Array = [2, 1, 0] if b == 1 else ([1, 0, 0] if b == 2 else [0, 0, 0])
	var tagline := "2 chats mystère, %d s. La pub n'avait pas prévu ça." % int(seconds)
	var new_text := "SANS-FIN : enchaîne les tableaux jusqu'au premier chrono raté."
	if b == 2:
		tagline = "%d s. Le chrono se resserre." % int(seconds)
		new_text = "SANS-FIN : ça accélère."
	elif b == 3:
		tagline = "%d s. Trois chats mystère : la pub panique." % int(seconds)
		new_text = "NOUVEAU : trois chats mystère."
	elif b > 3:
		tagline = "%d s. Jusqu'où tiendras-tu ?" % int(seconds)
		new_text = ""

	return {
		"shelves": ENDLESS_SHELVES,
		"slots": ENDLESS_SLOTS,
		"colors": ENDLESS_COLORS,
		"name": "SANS-FIN · TABLEAU %d" % b,
		"shuffle_steps": maxi(70, 78 + (b - 1) * 4),
		"max_correct_ratio": ratio,
		"undo": 3, "sort": 1, "perch": 1,
		"refill": refill,
		"level_time": seconds,
		"clear_bonus": ENDLESS_CLEAR_BONUS + ENDLESS_BONUS_STEP * (b - 1),
		"efficiency": 35,
		"par_moves": 22,
		"mystery": mystery,
		"stars": [800, 1150, 1550],
		"theme": "grenier",
		"claim": "0,0001 % DES JOUEURS VONT PLUS LOIN",
		"intro": "5 étagères × 4 places, 5 couleurs d'yeux.",
		"tagline": tagline,
		"new": new_text,
	}


## Bonus de fin de niveau récompensant les grilles résolues en peu de coups
## (introduit au niveau 2 : c'est la petite pression supplémentaire).
func _efficiency_bonus(config: Dictionary) -> int:
	var per_move := int(config.get("efficiency", 0))
	var par := int(config.get("par_moves", 0))
	if per_move <= 0 or par <= 0:
		return 0
	return maxi(0, par - _moves) * per_move


## Étoiles d'un niveau, d'après les points gagnés pendant ce niveau.
## Un niveau terminé rapporte toujours au moins 1 étoile (pas de punition).
func _level_stars(config: Dictionary, points: int) -> int:
	var thresholds: Array = config.get("stars", [200, 350, 500])
	var stars := 0
	for threshold in thresholds:
		if points >= int(threshold):
			stars += 1
	return clampi(stars, 1, 3)


## Enregistre les statistiques du niveau qui vient d'être terminé.
func _record_level_stat(level_index: int, points: int) -> void:
	var config: Dictionary = LEVELS[clampi(level_index, 0, LEVELS.size() - 1)]
	_level_stats.append({
		"index": level_index,
		"name": String(config.get("name", "NIVEAU %d" % (level_index + 1))),
		"points": maxi(0, points),
		"moves": _moves,
		"time": maxf(0.0, elapsed_time - _level_started_at),
		"stars": _level_stars(config, points),
	})


## Met à jour la rangée de pastilles de progression (niveaux terminés/courant).
func _update_pips() -> void:
	if _pips == null or _endless:
		return
	_pips.set_progress(LEVELS.size(), _level_index, _level_stats.size())


func _begin_run() -> void:
	_deselect(true)
	_history.clear()
	_completed_shelves.clear()
	_selected = null
	_locked = false
	_lock_elapsed = 0.0
	_resize_pending = false
	_solved = false
	_solved_at = 0.0
	_auto_validate_pending = false
	_ending = false
	_advancing = false
	_summary_active = false
	_summary_auto_left = 0.0
	_finish_issued = false
	_endless = false
	_endless_board = 0
	_endless_boards_cleared = 0
	_combo = 0
	_level_index = 0
	_moves = 0
	_total_moves = 0
	_idle_time = 0.0
	_hint_timer = 0.0
	_hint_cat_a = null
	_hint_cat_b = null
	_level_stats.clear()

	var config := _level_config()
	_undo_charges = int(config.get("undo", START_UNDO_CHARGES))
	_sort_charges = int(config.get("sort", START_SORT_CHARGES))
	_perch_charges = int(config.get("perch", START_PERCH_CHARGES))
	_hint_charges = HINT_CHARGES
	if assist_level >= 2:
		_hint_charges += 1
		SignalBus.toast_requested.emit("COUP DE POUCE : +1 INDICE", ShittyStyle.YELLOW)

	_reset_visuals()
	_load_level()
	sfx(&"spawn", 0.10)
	sfx(&"pop", 0.14)
	haptic(25)


## Construit (ou reconstruit) le plateau du niveau courant.
func _load_level() -> void:
	var config := _current_config()
	_shelf_count = maxi(1, int(config.get("shelves", 3)))
	_slot_count = maxi(1, int(config.get("slots", 3)))
	_color_count = maxi(1, int(config.get("colors", 3)))
	_cat_count = _shelf_count * _slot_count

	_deselect(true)
	_clear_cat_nodes()
	_clear_hint()
	_history.clear()
	_completed_shelves.clear()
	_selected = null
	_solved = false
	_solved_at = 0.0
	_auto_validate_pending = false
	_resize_pending = false
	_combo = 0
	_moves = 0
	_idle_time = 0.0
	_hint_timer = 0.0
	_par_moves = int(config.get("par_moves", 0))
	_level_time_total = maxf(20.0, float(config.get("level_time", 120.0)))
	_level_time_left = _level_time_total
	_last_timer_second = -1
	_level_started_at = elapsed_time
	_level_start_score = score
	_validate_button.text = "VALIDER"
	_validate_button.scale = Vector2.ONE
	if _combo_label != null:
		_combo_label.visible = false

	# Ambiance : neige d'hiver, ou poussière du grenier pour le niveau 4.
	if is_instance_valid(_snow):
		_snow.set_warm_theme(String(config.get("theme", "hiver")) == "grenier")

	# Mélange garanti non résolu, avec les bonnes quantités de chaque couleur.
	_grid = _make_shuffled_grid()
	_on_view_resized()
	_build_cat_nodes()

	# Chats mystère (1 au niveau 3, 2 au niveau 4).
	var mystery_count := clampi(int(config.get("mystery", 0)), 0, _cat_count)
	var mystery_cells: Array[Vector2i] = []
	while mystery_cells.size() < mystery_count:
		var cell := Vector2i(
			_rng.randi_range(0, _shelf_count - 1),
			_rng.randi_range(0, _slot_count - 1)
		)
		if cell in mystery_cells:
			continue
		mystery_cells.append(cell)
		var mystery_cat: CatView = _atoms[cell.x][cell.y]
		mystery_cat.set_mystery(true)
		_mystery_cats.append(mystery_cat)

	_claim_label.text = String(config.get("claim", "0,1 % DES JOUEURS RÉUSSISSENT"))
	_update_hud()
	_update_pips()
	_update_hint()
	_refresh_controls()

	# Bandeau d'entrée de niveau : nom, dimensions + ce qui change par rapport
	# au niveau précédent ("NOUVEAU : ..."), pour que la montée soit lisible.
	var sub := ""
	var new_text := String(config.get("new", ""))
	if new_text != "":
		sub = new_text + "\n"
	sub += "%s %s" % [String(config.get("intro", "")), String(config.get("tagline", ""))]
	var title := "NIVEAU %d / %d" % [_level_index + 1, LEVELS.size()]
	if _endless:
		title = "SANS-FIN · TABLEAU %d" % _endless_board
	_show_banner(title, sub, ShittyStyle.YELLOW)
	_schedule_banner_hide(LEVEL_INTRO_HOLD)

	sfx(&"spawn", 0.12)
	sfx(&"pop", 0.16)
	haptic(30)


## Recharge partielle des pouvoirs après avoir terminé le niveau `completed_index`.
## Les recharges se réduisent au fil des niveaux (généreux au début, radin à la fin).
func _refill_charges(completed_index: int) -> void:
	var config: Dictionary = LEVELS[clampi(completed_index, 0, LEVELS.size() - 1)]
	var refill: Array = config.get("refill", [1, 0, 0])
	_undo_charges = mini(UNDO_MAX, _undo_charges + int(refill[0]))
	_sort_charges = mini(SORT_MAX, _sort_charges + int(refill[1]))
	_perch_charges = mini(PERCH_MAX, _perch_charges + int(refill[2]))


func _clear_cat_nodes() -> void:
	for child in _cat_layer.get_children():
		child.queue_free()
	_atoms.clear()
	_mystery_cats.clear()


# ============================================================================
#  ÉTAT / MÉLANGE
# ============================================================================
## Grille solution : l'étagère i ne contient que la couleur i.
func _solution_grid() -> Array:
	var grid: Array = []
	for shelf in _shelf_count:
		var row: Array = []
		for slot in _slot_count:
			row.append(shelf)
		grid.append(row)
	return grid


## Mélange la grille jusqu'à obtenir un état non résolu et réellement mélangé.
## Le ratio `max_correct_ratio` fait la difficulté du mélange : élevé au niveau 1
## (peu de chats mal rangés), plus bas au niveau 3 (grille bien brassée).
func _make_shuffled_grid() -> Array:
	var config := _current_config()
	var shuffle_steps := maxi(8, int(config.get("shuffle_steps", 40)))
	var max_correct := int(ceil(float(_cat_count) * float(config.get("max_correct_ratio", 0.5))))
	var best_grid: Array = []
	var best_correct := _cat_count + 1

	for attempt in 100:
		var grid := _solution_grid()
		for shuffle_step in shuffle_steps:
			var shelf_a := _rng.randi_range(0, _shelf_count - 1)
			var slot_a := _rng.randi_range(0, _slot_count - 1)
			var shelf_b := _rng.randi_range(0, _shelf_count - 1)
			var slot_b := _rng.randi_range(0, _slot_count - 1)
			if shelf_a == shelf_b and slot_a == slot_b:
				continue
			var tmp: int = grid[shelf_a][slot_a]
			grid[shelf_a][slot_a] = grid[shelf_b][slot_b]
			grid[shelf_b][slot_b] = tmp

		var correct := _grid_correct_total(grid)
		if correct <= max_correct and not _grid_sorted(grid):
			return grid
		if correct < best_correct:
			best_correct = correct
			best_grid = grid

	# Sécurité : on n'y arrive statistiquement jamais, mais on renvoie un état
	# jouable (et non résolu) quoi qu'il arrive.
	if best_grid.is_empty() or _grid_sorted(best_grid):
		best_grid = _solution_grid()
		var tmp_color: int = best_grid[0][0]
		best_grid[0][0] = best_grid[1][1]
		best_grid[1][1] = tmp_color
	return best_grid


func _grid_correct_total(grid: Array) -> int:
	var total := 0
	for shelf in grid.size():
		var counts: Array = []
		for i in _color_count:
			counts.append(0)
		var row: Array = grid[shelf]
		for value in row:
			counts[int(value)] += 1
		var best := 0
		for count in counts:
			best = maxi(best, int(count))
		total += best
	return total


func _grid_sorted(grid: Array) -> bool:
	for shelf in grid.size():
		var row: Array = grid[shelf]
		for slot in range(1, row.size()):
			if int(row[slot]) != int(row[0]):
				return false
	return true


# ============================================================================
#  LECTURE DE LA GRILLE
# ============================================================================
func _shelf_counts(shelf: int) -> Array:
	var counts: Array = []
	for i in _color_count:
		counts.append(0)
	var row: Array = _grid[shelf]
	for value in row:
		counts[int(value)] += 1
	return counts


## Couleur majoritaire d'une étagère (égalité = plus petit indice).
func _majority_color(shelf: int) -> int:
	var counts := _shelf_counts(shelf)
	var best_color := 0
	var best_count := -1
	for color in _color_count:
		if int(counts[color]) > best_count:
			best_count = int(counts[color])
			best_color = color
	return best_color


func _majority_count(shelf: int) -> int:
	var counts := _shelf_counts(shelf)
	var best := 0
	for count in counts:
		best = maxi(best, int(count))
	return best


func _shelf_complete(shelf: int) -> bool:
	if shelf < 0 or shelf >= _grid.size():
		return false
	var row: Array = _grid[shelf]
	for slot in range(1, row.size()):
		if int(row[slot]) != int(row[0]):
			return false
	return true


func _is_sorted() -> bool:
	for shelf in _shelf_count:
		if not _shelf_complete(shelf):
			return false
	return true


## Nombre de chats "bien placés" = chats de la couleur majoritaire de leur
## étagère. C'est la mesure utilisée pour le score et pour la validation.
func _correct_total() -> int:
	var total := 0
	for shelf in _shelf_count:
		total += _majority_count(shelf)
	return total


func _all_cats() -> Array:
	var cats: Array = []
	for row in _atoms:
		for cat in row:
			cats.append(cat)
	return cats


# ============================================================================
#  GÉOMÉTRIE / RESIZE
# ============================================================================
func _on_view_resized() -> void:
	var width := size.x if size.x > 120.0 else REF_WIDTH
	var height := size.y if size.y > 240.0 else REF_HEIGHT
	var panel_top := height - BOTTOM_PANEL_H

	var puzzle_top := PUZZLE_TOP
	if panel_top - puzzle_top < 330.0:
		puzzle_top = maxf(210.0, panel_top - 330.0)

	var usable := width - MARGIN * 2.0
	var shelves := maxi(1, _shelf_count)
	var slots := maxi(1, _slot_count)
	var slot_width := usable / float(slots)
	var gap := (panel_top - 12.0 - puzzle_top) / float(shelves)

	# Les chats rétrécissent quand il y a plus d'étagères (niveau 5 étagères).
	var cat_height := clampf(gap - 30.0, 56.0, 130.0)
	var cat_width := clampf(minf(slot_width - 22.0, cat_height * 1.08), 60.0, 142.0)
	cat_height = clampf(cat_width / 1.08, 52.0, 130.0)

	_cat_size = Vector2(cat_width, cat_height)
	_panel_top = panel_top
	_band_height = gap
	_plank_y = PackedFloat32Array()
	_band_top = PackedFloat32Array()
	_slot_centers.clear()

	for shelf in shelves:
		var band_top := puzzle_top + gap * float(shelf)
		var plank_y := puzzle_top + gap * float(shelf + 1) - 16.0
		_band_top.append(band_top)
		_plank_y.append(plank_y)
		var row: Array = []
		for slot in slots:
			row.append(Vector2(MARGIN + slot_width * (float(slot) + 0.5), plank_y))
		_slot_centers.append(row)

	_board_rect = Rect2(
		MARGIN - 14.0,
		puzzle_top - 44.0,
		usable + 28.0,
		(panel_top - 8.0) - (puzzle_top - 44.0)
	)

	# Palette des couleurs du niveau, suspendue entre le carton et le bord droit.
	var palette: Array = []
	var palette_size := Vector2(84.0, 80.0)
	var palette_left := width * 0.25 + palette_size.x * 0.5
	var palette_right := width - MARGIN - palette_size.x * 0.5
	if palette_right < palette_left:
		palette_left = palette_right
	var palette_spacing := 0.0
	if _color_count > 1:
		palette_spacing = (palette_right - palette_left) / float(_color_count - 1)
	for color in _color_count:
		var center_x := palette_left + palette_spacing * float(color)
		palette.append({
			"pos": Vector2(center_x - palette_size.x * 0.5, PALETTE_TOP + 34.0),
			"size": palette_size,
			"color": color,
			"rope_top": PALETTE_TOP - 2.0,
		})

	var box_rect := Rect2(width * 0.05, PALETTE_TOP + 26.0, 116.0, 96.0)

	if _scene != null:
		_scene.setup({
			"panel_top": panel_top,
			"puzzle_top": puzzle_top,
			"board": _board_rect,
			"plank_y": _plank_y,
			"palette": palette,
			"box": box_rect,
			"theme": String(_current_config().get("theme", "hiver")),
		})

	if _banner_title != null:
		_banner_title.pivot_offset = _banner_title.size * 0.5
	if _combo_label != null:
		_combo_label.pivot_offset = _combo_label.size * 0.5
	if _validate_button != null:
		_validate_button.pivot_offset = _validate_button.size * 0.5

	_snap_cats_to_slots()


## Position (coin haut-gauche) d'un chat posé sur une case.
func _cell_pos(shelf: int, slot: int) -> Vector2:
	if shelf < 0 or shelf >= _slot_centers.size():
		return Vector2.ZERO
	var row: Array = _slot_centers[shelf]
	if slot < 0 or slot >= row.size():
		return Vector2.ZERO
	var center: Vector2 = row[slot]
	return center - Vector2(_cat_size.x * 0.5, _cat_size.y)


func _snap_cats_to_slots() -> void:
	if _atoms.is_empty():
		return
	# Un resize en pleine animation : on recalera les chats à la fin du coup
	# (sinon ils atterrissent sur les anciennes coordonnées).
	if _locked:
		_resize_pending = true
		return
	_resize_pending = false
	for shelf in _atoms.size():
		var row: Array = _atoms[shelf]
		for slot in row.size():
			var cat: CatView = row[slot]
			if not is_instance_valid(cat):
				continue
			cat.size = _cat_size
			cat.pivot_offset = Vector2(_cat_size.x * 0.5, _cat_size.y)
			cat.position = _cell_pos(shelf, slot)


# ============================================================================
#  CONSTRUCTION DES COUCHES
# ============================================================================
func _build_layers() -> void:
	_scene = WinterSceneScript.new()
	_scene.name = "WinterScene"
	_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_scene, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	add_child(_scene)

	_cat_layer = Control.new()
	_cat_layer.name = "CatLayer"
	_cat_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_cat_layer, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	add_child(_cat_layer)

	_snow = SnowViewScript.new()
	_snow.name = "Snow"
	_snow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_snow, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	add_child(_snow)


func _build_hud() -> void:
	# --- Bandeau de pub mensongère : [PUB] [revendication] [temps] ---------
	_claim_panel = PanelContainer.new()
	_claim_panel.name = "ClaimBanner"
	_claim_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_claim_panel.add_theme_stylebox_override(
		"panel",
		ShittyStyle.panel_style(Color(0.10, 0.15, 0.25, 0.94), 20, Color(0.60, 0.88, 1.0, 0.45), 2)
	)
	_place(_claim_panel, Rect2(0, 0, 1, 0), Rect2(24, 14, -24, 82))
	add_child(_claim_panel)

	var claim_row := HBoxContainer.new()
	claim_row.alignment = BoxContainer.ALIGNMENT_CENTER
	claim_row.add_theme_constant_override("separation", 10)
	claim_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_claim_panel.add_child(claim_row)

	var tag := PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag_style := ShittyStyle.flat_style(ShittyStyle.PINK, 8)
	tag_style.content_margin_left = 9.0
	tag_style.content_margin_right = 9.0
	tag_style.content_margin_top = 2.0
	tag_style.content_margin_bottom = 2.0
	tag.add_theme_stylebox_override("panel", tag_style)
	claim_row.add_child(tag)

	var tag_label := ShittyStyle.make_label("PUB", 16, ShittyStyle.DARK_INK, HORIZONTAL_ALIGNMENT_CENTER)
	tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(tag_label)

	_claim_label = ShittyStyle.make_label(
		"0,1 % DES JOUEURS RÉUSSISSENT",
		21,
		ShittyStyle.INK,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_claim_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	claim_row.add_child(_claim_label)

	# Pastilles de progression des niveaux (1 par niveau).
	_pips = CatLevelPips.new()
	_pips.name = "LevelPips"
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.custom_minimum_size = Vector2(96.0, 24.0)
	claim_row.add_child(_pips)

	# Puce de temps (comme le faux compteur d'une pub).
	_timer_chip = PanelContainer.new()
	_timer_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var chip_style := ShittyStyle.flat_style(Color(0.06, 0.09, 0.15, 0.92), 9)
	chip_style.content_margin_left = 9.0
	chip_style.content_margin_right = 9.0
	chip_style.content_margin_top = 2.0
	chip_style.content_margin_bottom = 2.0
	_timer_chip.add_theme_stylebox_override("panel", chip_style)
	claim_row.add_child(_timer_chip)
	_timer_label = ShittyStyle.make_label("TEMPS 5:00", 17, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_chip.add_child(_timer_label)

	# --- Niveau / coups / score / combo -----------------------------------
	_level_label = ShittyStyle.make_label(
		"NIVEAU 1/4", 22, ShittyStyle.DARK_INK, HORIZONTAL_ALIGNMENT_LEFT
	)
	_level_label.name = "LevelLabel"
	_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_level_label, Rect2(0, 0, 0, 0), Rect2(40, 86, 340, 114))
	add_child(_level_label)

	_moves_label = ShittyStyle.make_label(
		"COUPS 0", 17, Color(0.27, 0.35, 0.50), HORIZONTAL_ALIGNMENT_LEFT
	)
	_moves_label.name = "MovesLabel"
	_moves_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_moves_label, Rect2(0, 0, 0, 0), Rect2(40, 112, 340, 138))
	add_child(_moves_label)

	_score_label = ShittyStyle.make_label(
		"SCORE 0", 24, ShittyStyle.DARK_INK, HORIZONTAL_ALIGNMENT_RIGHT
	)
	_score_label.name = "ScoreLabel"
	_score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_score_label, Rect2(1, 0, 1, 0), Rect2(-340, 84, -40, 138))
	add_child(_score_label)

	_combo_label = ShittyStyle.make_label(
		"COMBO x2", 25, ShittyStyle.PINK, HORIZONTAL_ALIGNMENT_CENTER, true
	)
	_combo_label.add_theme_constant_override("outline_size", 7)
	_combo_label.name = "ComboLabel"
	_combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_label.visible = false
	_place(_combo_label, Rect2(0.5, 0, 0.5, 0), Rect2(-170, 84, 170, 136))
	add_child(_combo_label)

	# --- Petit rappel de commande en bas ----------------------------------
	_hint_label = ShittyStyle.make_label(
		"Touche un chat, puis un autre pour les échanger.",
		18,
		ShittyStyle.MUTED,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_hint_label.name = "HintLabel"
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_hint_label, Rect2(0, 1, 1, 1), Rect2(36, -86, -36, -38))
	add_child(_hint_label)


func _build_buttons() -> void:
	# --- 4 boutons ronds façon pub, ≥ 64 px de cible tactile ---------------
	_undo_button = ActionButtonScript.new()
	_undo_button.name = "UndoButton"
	_undo_button.kind = ActionButtonScript.KIND_UNDO
	_undo_button.max_charges = UNDO_MAX
	_undo_button.charges = START_UNDO_CHARGES
	_undo_button.tooltip_text = "Annuler le dernier échange"
	_undo_button.pressed.connect(_on_round_button_pressed.bind(ActionButtonScript.KIND_UNDO))
	_place(_undo_button, Rect2(0.5, 1, 0.5, 1), Rect2(-320, -328, -208, -216))
	add_child(_undo_button)

	_sort_button = ActionButtonScript.new()
	_sort_button.name = "SortButton"
	_sort_button.kind = ActionButtonScript.KIND_SORT
	_sort_button.max_charges = SORT_MAX
	_sort_button.charges = START_SORT_CHARGES
	_sort_button.tooltip_text = "Trier complètement une étagère"
	_sort_button.pressed.connect(_on_round_button_pressed.bind(ActionButtonScript.KIND_SORT))
	_place(_sort_button, Rect2(0.5, 1, 0.5, 1), Rect2(-144, -328, -32, -216))
	add_child(_sort_button)

	_perch_button = ActionButtonScript.new()
	_perch_button.name = "PerchButton"
	_perch_button.kind = ActionButtonScript.KIND_PERCH
	_perch_button.max_charges = PERCH_MAX
	_perch_button.charges = START_PERCH_CHARGES
	_perch_button.tooltip_text = "Faire grimper une couleur sur son étagère"
	_perch_button.pressed.connect(_on_round_button_pressed.bind(ActionButtonScript.KIND_PERCH))
	_place(_perch_button, Rect2(0.5, 1, 0.5, 1), Rect2(32, -328, 144, -216))
	add_child(_perch_button)

	_hint_button = ActionButtonScript.new()
	_hint_button.name = "HintButton"
	_hint_button.kind = ActionButtonScript.KIND_HINT
	_hint_button.max_charges = HINT_CHARGES
	_hint_button.charges = HINT_CHARGES
	_hint_button.tooltip_text = "Surligner un bon échange (2 charges)"
	_hint_button.pressed.connect(_on_round_button_pressed.bind(ActionButtonScript.KIND_HINT))
	_place(_hint_button, Rect2(0.5, 1, 0.5, 1), Rect2(208, -328, 320, -216))
	add_child(_hint_button)

	# --- Le gros bouton neigeux de validation -----------------------------
	_validate_button = ShittyStyle.make_button(
		"VALIDER", Color(0.58, 0.86, 1.0), ShittyStyle.DARK_INK, 38, 96
	)
	_validate_button.name = "ValidateButton"
	_validate_button.focus_mode = Control.FOCUS_NONE
	_validate_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_validate_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_validate_button.pressed.connect(_on_validate_pressed)
	_place(_validate_button, Rect2(0, 1, 1, 1), Rect2(40, -196, -40, -100))
	add_child(_validate_button)


func _build_overlays() -> void:
	# Plaque sombre derrière les gros textes : lisible même par-dessus une
	# grille remplie de chats colorés.
	_banner_backdrop = PanelContainer.new()
	_banner_backdrop.name = "BannerBackdrop"
	_banner_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_backdrop.add_theme_stylebox_override(
		"panel",
		ShittyStyle.panel_style(Color(0.07, 0.11, 0.19, 0.90), 26, Color(1.0, 1.0, 1.0, 0.10), 2)
	)
	_banner_backdrop.z_index = 11
	_banner_backdrop.visible = false
	_place(_banner_backdrop, Rect2(0, 0, 1, 0), Rect2(30, 420, -30, 704))
	add_child(_banner_backdrop)

	_banner_title = ShittyStyle.make_label(
		"", 46, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true
	)
	_banner_title.name = "BannerTitle"
	_banner_title.add_theme_constant_override("outline_size", 12)
	_banner_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_title.z_index = 12
	_banner_title.visible = false
	_place(_banner_title, Rect2(0, 0, 1, 0), Rect2(24, 426, -24, 568))
	add_child(_banner_title)

	_banner_sub = ShittyStyle.make_label(
		"", 21, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_CENTER, true
	)
	_banner_sub.name = "BannerSub"
	_banner_sub.add_theme_constant_override("outline_size", 8)
	_banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_sub.z_index = 12
	_banner_sub.visible = false
	_place(_banner_sub, Rect2(0, 0, 1, 0), Rect2(36, 566, -36, 696))
	add_child(_banner_sub)

	_flash_rect = ColorRect.new()
	_flash_rect.name = "ScreenFlash"
	_flash_rect.color = Color.WHITE
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.z_index = 40
	_flash_rect.modulate.a = 0.0
	_place(_flash_rect, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	add_child(_flash_rect)

	_build_summary_overlay()


# --- Résumé de fin : panneau centré, lignes par niveau + rang + TERMINER --
func _build_summary_overlay() -> void:
	_summary_layer = Control.new()
	_summary_layer.name = "SummaryLayer"
	_summary_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_summary_layer.z_index = 30
	_summary_layer.visible = false
	_place(_summary_layer, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	add_child(_summary_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(dim, Rect2(0, 0, 1, 1), Rect2(0, 0, 0, 0))
	_summary_layer.add_child(dim)

	_summary_panel = PanelContainer.new()
	_summary_panel.name = "SummaryPanel"
	_summary_panel.add_theme_stylebox_override(
		"panel",
		ShittyStyle.panel_style(ShittyStyle.PANEL_LIGHT, 28, Color(0.55, 0.88, 1.0, 0.55), 3)
	)
	_place(_summary_panel, Rect2(0.5, 0.5, 0.5, 0.5), Rect2(-320, -370, 320, 370))
	_summary_layer.add_child(_summary_panel)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	_summary_panel.add_child(column)

	_summary_title = ShittyStyle.make_label(
		"%d NIVEAUX TERMINÉS !" % LEVELS.size(),
		34,
		ShittyStyle.YELLOW,
		HORIZONTAL_ALIGNMENT_CENTER,
		true
	)
	_summary_title.add_theme_constant_override("outline_size", 8)
	_summary_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_summary_title)

	_summary_sub = ShittyStyle.make_label(
		"", 19, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER
	)
	_summary_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_summary_sub)

	_summary_rows = ShittyStyle.make_label(
		"", 18, ShittyStyle.INK, HORIZONTAL_ALIGNMENT_LEFT
	)
	_summary_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_summary_rows)

	_summary_total = ShittyStyle.make_label(
		"", 22, ShittyStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true
	)
	_summary_total.add_theme_constant_override("outline_size", 6)
	_summary_total.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_summary_total)

	_summary_rank = ShittyStyle.make_label(
		"", 20, ShittyStyle.PINK, HORIZONTAL_ALIGNMENT_CENTER, true
	)
	_summary_rank.add_theme_constant_override("outline_size", 6)
	_summary_rank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_summary_rank)

	_summary_button = ShittyStyle.make_button(
		"TERMINER", Color(0.58, 0.86, 1.0), ShittyStyle.DARK_INK, 30, 86
	)
	_summary_button.name = "SummaryFinishButton"
	_summary_button.custom_minimum_size = Vector2(0, 86)
	_summary_button.focus_mode = Control.FOCUS_NONE
	_summary_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_summary_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_summary_button.pressed.connect(_finish_from_summary)
	column.add_child(_summary_button)

	# Deuxième issue : continuer en mode SANS-FIN (le score continue de grimper).
	_summary_continue_button = ShittyStyle.make_button(
		"CONTINUER EN SANS-FIN", Color(0.52, 0.90, 0.62), ShittyStyle.DARK_INK, 24, 80
	)
	_summary_continue_button.name = "SummaryContinueButton"
	_summary_continue_button.custom_minimum_size = Vector2(0, 80)
	_summary_continue_button.focus_mode = Control.FOCUS_NONE
	_summary_continue_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_summary_continue_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_summary_continue_button.tooltip_text = "Enchaîner des tableaux à l'infini"
	_summary_continue_button.pressed.connect(_continue_endless_from_summary)
	column.add_child(_summary_continue_button)

	# Compte à rebours : sans réponse, la partie se termine (TERMINER).
	_summary_auto_label = ShittyStyle.make_label(
		"", 17, ShittyStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER
	)
	_summary_auto_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_summary_auto_label)


# ============================================================================
#  CONSTRUCTION DES CHATS
# ============================================================================
func _build_cat_nodes() -> void:
	_clear_cat_nodes()

	for shelf in _shelf_count:
		var row: Array = []
		for slot in _slot_count:
			var cat := CatViewScript.new()
			cat.name = "Cat_%d_%d" % [shelf, slot]
			cat.setup(int(_grid[shelf][slot]))
			cat.size = _cat_size
			cat.pivot_offset = Vector2(_cat_size.x * 0.5, _cat_size.y)
			cat.shelf = shelf
			cat.slot = slot
			cat.position = _cell_pos(shelf, slot)
			_cat_layer.add_child(cat)
			row.append(cat)

			# Apparition en cascade, comme une pub qui charge ses chats.
			cat.scale = Vector2(0.25, 0.25)
			var tween := create_tween()
			tween.tween_interval(0.018 * float(shelf * _slot_count + slot))
			tween.tween_property(cat, "scale", Vector2.ONE, 0.34) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

		_atoms.append(row)


# ============================================================================
#  HUD / TEXTES
# ============================================================================
func _on_score_changed(value: int) -> void:
	if _score_label != null:
		_score_label.text = "SCORE %d" % value


## Force le score (utilisé par ANNULER pour rembourser un coup) en gardant le
## HUD local et le bus de score synchronisés, sans passer sous 0.
func _set_score_value(value: int) -> void:
	var new_score := clampi(value, 0, score_cap)
	if new_score == score:
		return
	score = new_score
	local_score_changed.emit(score)
	SignalBus.run_score_changed.emit(score)


func _update_moves_label() -> void:
	if _moves_label == null:
		return
	# À partir du niveau 2, le nombre de coups est comparé à un "par" : c'est
	# lisible et ça met une petite pression sans bloquer le jeu.
	if _par_moves > 0:
		_moves_label.text = "COUPS %d / %d" % [_moves, _par_moves]
		_moves_label.add_theme_color_override(
			"font_color",
			ShittyStyle.RED.darkened(0.15) if _moves > _par_moves else Color(0.27, 0.35, 0.50)
		)
	else:
		_moves_label.text = "COUPS %d" % _moves
		_moves_label.add_theme_color_override("font_color", Color(0.27, 0.35, 0.50))


func _update_hud() -> void:
	_on_score_changed(score)
	_update_moves_label()
	if _level_label != null:
		if _endless:
			_level_label.text = "SANS-FIN · TABLEAU %d" % _endless_board
		else:
			_level_label.text = "NIVEAU %d/%d" % [_level_index + 1, LEVELS.size()]
	if _pips != null:
		_pips.visible = not _endless
	_update_timer_label()
	_update_pips()


## Compte à rebours du niveau (rouge dans les 20 dernières secondes).
func _update_timer_label() -> void:
	if _timer_label == null:
		return
	var second := int(ceilf(_level_time_left))
	if second != _last_timer_second:
		_last_timer_second = second
		_timer_label.text = "TEMPS %s" % _format_time(_level_time_left)
	_timer_label.add_theme_color_override(
		"font_color",
		ShittyStyle.RED if _level_time_left <= 20.0 else ShittyStyle.INK
	)


func _format_time(seconds: float) -> String:
	var total := maxi(0, int(ceilf(seconds)))
	return "%d:%02d" % [int(total / 60.0), total % 60]


## Ordonnée du centre visuel de l'armoire : sert à placer les gros textes
## flottants au milieu du plateau, jamais par-dessus la palette du haut.
func _float_center_y() -> float:
	if _band_top.is_empty():
		return 560.0
	return (float(_band_top[0]) + _panel_top) * 0.5 - 30.0


func _show_combo() -> void:
	if _combo_label == null:
		return
	_combo_label.text = "COMBO x%d" % _combo
	_combo_label.visible = true
	pop(_combo_label)


func _update_hint() -> void:
	if _hint_label == null:
		return
	if _is_hint_active():
		_hint_label.text = "INDICE : échange ces deux chats surlignés (tu gardes la main)."
		_hint_label.add_theme_color_override("font_color", Color(0.70, 0.96, 1.0))
	elif _solved:
		if _endless:
			_hint_label.text = "TABLEAU %d TERMINÉ ! Appuie sur VALIDER." % _endless_board
		elif _level_index >= LEVELS.size() - 1:
			_hint_label.text = "TOUT EST TRIÉ ! Appuie sur VALIDER pour finir."
		else:
			_hint_label.text = "NIVEAU %d TERMINÉ ! Appuie sur VALIDER." % (_level_index + 1)
		_hint_label.add_theme_color_override("font_color", ShittyStyle.YELLOW)
	elif _selected != null and _selected.is_mystery():
		_hint_label.text = "Chat mystère : échange-le pour révéler la couleur de ses YEUX."
		_hint_label.add_theme_color_override("font_color", Color(0.80, 0.92, 1.0))
	elif _selected != null:
		_hint_label.text = "Touche un autre chat pour l'échanger… en comparant les YEUX."
		_hint_label.add_theme_color_override("font_color", ShittyStyle.YELLOW)
	else:
		_hint_label.text = "Ils se ressemblent tous : trie par couleur d'yeux."
		_hint_label.add_theme_color_override("font_color", ShittyStyle.MUTED)


func _reset_visuals() -> void:
	_kill_banner_tween()
	if _summary_tween != null and _summary_tween.is_valid():
		_summary_tween.kill()
	_summary_tween = null
	_summary_active = false
	_summary_auto_left = 0.0
	if is_instance_valid(_summary_layer):
		_summary_layer.visible = false
	_banner_backdrop.visible = false
	_banner_backdrop.modulate.a = 1.0
	_banner_title.visible = false
	_banner_title.modulate.a = 1.0
	_banner_sub.visible = false
	_banner_sub.modulate.a = 1.0
	_flash_rect.modulate.a = 0.0
	_combo_label.visible = false
	_combo_label.text = "COMBO x2"
	_validate_button.text = "VALIDER"
	_validate_button.scale = Vector2.ONE
	_validate_button.disabled = false
	_hint_label.add_theme_color_override("font_color", ShittyStyle.MUTED)
	_claim_label.text = String(_current_config().get("claim", "0,1 % DES JOUEURS RÉUSSISSENT"))
	if _wrong_tween != null and _wrong_tween.is_valid():
		_wrong_tween.kill()
	_wrong_tween = null


# ============================================================================
#  JUICE
# ============================================================================
func _show_banner(title: String, subtitle: String, color: Color) -> void:
	_kill_banner_tween()
	_banner_backdrop.visible = true
	_banner_backdrop.modulate.a = 1.0
	_banner_title.text = title
	_banner_title.add_theme_color_override("font_color", color)
	_banner_title.visible = true
	_banner_title.modulate.a = 0.0
	_banner_title.scale = Vector2(1.22, 1.22)

	_banner_sub.text = subtitle
	_banner_sub.visible = true
	_banner_sub.modulate.a = 0.0

	var tween := create_tween().set_parallel(true)
	tween.tween_property(_banner_title, "modulate:a", 1.0, 0.18)
	tween.tween_property(_banner_title, "scale", Vector2.ONE, 0.30) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_banner_sub, "modulate:a", 1.0, 0.20).set_delay(0.10)


## Programme la disparition du bandeau central (les bannières de niveau ne
## doivent pas rester devant le jeu pendant toute la partie).
func _schedule_banner_hide(hold: float) -> void:
	_kill_banner_tween()
	_banner_tween = create_tween()
	_banner_tween.tween_interval(hold)
	_banner_tween.tween_callback(_fade_banner)


func _fade_banner() -> void:
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_banner_backdrop, "modulate:a", 0.0, 0.28)
	tween.tween_property(_banner_title, "modulate:a", 0.0, 0.28)
	tween.tween_property(_banner_sub, "modulate:a", 0.0, 0.28)
	tween.chain().tween_callback(_hide_banner_now)


func _hide_banner_now() -> void:
	_banner_backdrop.visible = false
	_banner_title.visible = false
	_banner_sub.visible = false
	_banner_backdrop.modulate.a = 1.0
	_banner_title.modulate.a = 1.0
	_banner_sub.modulate.a = 1.0


func _kill_banner_tween() -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = null


func _flash(color: Color, peak: float, duration: float) -> void:
	if _flash_rect == null:
		return
	_flash_rect.color = Color(color.r, color.g, color.b, 1.0)
	_flash_rect.modulate.a = clampf(peak, 0.0, 1.0)
	var tween := create_tween()
	tween.tween_property(_flash_rect, "modulate:a", 0.0, maxf(duration, 0.05))


func _confetti() -> void:
	var colors: Array[Color] = [
		ShittyStyle.YELLOW,
		ShittyStyle.PINK,
		ShittyStyle.GREEN,
		ShittyStyle.BLUE,
	]
	for i in colors.size():
		var particles := CPUParticles2D.new()
		particles.position = Vector2(size.x * (0.16 + 0.22 * float(i)), -30.0)
		particles.amount = 24
		particles.lifetime = 1.7
		particles.one_shot = true
		particles.explosiveness = 0.92
		particles.direction = Vector2.DOWN
		particles.spread = 32.0
		particles.initial_velocity_min = 160.0
		particles.initial_velocity_max = 330.0
		particles.gravity = Vector2(0.0, 320.0)
		particles.scale_amount_min = 3.0
		particles.scale_amount_max = 7.0
		particles.color = colors[i]
		particles.emitting = true
		# Dans la couche des chats : la fête reste sous le HUD et les boutons.
		_cat_layer.add_child(particles)
		particles.finished.connect(particles.queue_free)


## Pluie de chats pour les célébrations (niveaux et victoire finale).
func _cat_rain() -> void:
	var count := 12 if _level_index >= LEVELS.size() - 1 else 8
	for i in count:
		var cat := CatViewScript.new()
		cat.setup(i % maxi(1, _color_count))
		var cat_size := Vector2(_rng.randf_range(68.0, 102.0), _rng.randf_range(62.0, 94.0))
		cat.size = cat_size
		cat.pivot_offset = cat_size * 0.5
		cat.position = Vector2(
			_rng.randf_range(20.0, maxf(80.0, size.x - cat_size.x - 20.0)),
			-cat_size.y - _rng.randf_range(0.0, 320.0)
		)
		cat.rotation = _rng.randf_range(-0.6, 0.6)
		cat.scale = Vector2.ONE
		# Dans la couche des chats : au-dessus de l'armoire, sous le HUD et les
		# boutons. La pluie de chats ne cache donc jamais l'interface.
		_cat_layer.add_child(cat)

		var fall_time := _rng.randf_range(1.5, 2.4)
		var tween := create_tween().set_parallel(true)
		tween.tween_property(cat, "position:y", size.y + cat_size.y + 80.0, fall_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(cat, "position:x", cat.position.x + _rng.randf_range(-80.0, 80.0), fall_time) \
			.set_trans(Tween.TRANS_SINE)
		tween.tween_property(cat, "rotation", cat.rotation + _rng.randf_range(-2.0, 2.0), fall_time) \
			.set_trans(Tween.TRANS_SINE)
		tween.chain().tween_callback(cat.queue_free)


func _stop_loops() -> void:
	if _validate_pulse != null and _validate_pulse.is_valid():
		_validate_pulse.kill()
	_validate_pulse = null


# ============================================================================
#  UTILITAIRES
# ============================================================================
## Place un Control avec des ancres + offsets (coordonnées de référence).
func _place(node: Control, anchors: Rect2, offsets: Rect2) -> void:
	node.anchor_left = anchors.position.x
	node.anchor_top = anchors.position.y
	node.anchor_right = anchors.size.x
	node.anchor_bottom = anchors.size.y
	node.offset_left = offsets.position.x
	node.offset_top = offsets.position.y
	node.offset_right = offsets.size.x
	node.offset_bottom = offsets.size.y


## Petit fond de secours : évite une frame transparente avant le premier resize.
func _draw() -> void:
	if size.x < 40.0 or size.y < 80.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.72, 0.86, 0.98))
