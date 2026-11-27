# Contrat des mini-jeux — Shitty Games

Ce document est la référence pour créer un mini-jeu. Le code de `MinigameBase`
et de `SceneManager` fait foi ; ce doc explique l'intention.

## 1. Créer un mini-jeu en 3 étapes

1. `scenes/minigames/mon_jeu/mon_jeu.tscn` : scène dont la racine est un
   **Control** plein écran, avec le script `mon_jeu.gd` attaché.
2. `mon_jeu.gd` : `extends MinigameBase` (ou
   `extends "res://scenes/minigames/minigame_base.gd"`).
3. Ajouter **une entrée** dans le tableau `MINIGAMES` de
   `autoload/scene_manager.gd` :

```gdscript
{
    "id": &"mon_jeu",                       # unique, snake_case
    "title": "MON JEU",                     # affiché dans le menu
    "tagline": "Une phrase de pub mensongère.",
    "scene": "res://scenes/minigames/mon_jeu/mon_jeu.tscn",
    "accent": Color(1.0, 0.82, 0.4),
},
```

Le menu, le bouton "suivant", les étoiles et la sauvegarde se mettent à jour
tout seuls.

## 2. Cycle de vie — hooks à remplir

| Hook | Quand | À faire |
|------|-------|---------|
| `_on_ready()` | scène instanciée | construire le décor, câbler les boutons |
| `_start_game()` | le joueur peut jouer | lancer la logique, le timer |
| `_on_tick(delta)` | chaque frame en partie | logique de jeu (remplace `_process`) |
| `_end_game(success)` | résultat | petite animation de fin |
| `_on_time_up()` | `duration_limit` atteinte | comportement par défaut : `finish(false)` |

**Interdit** : redéfinir `_ready()`, `_process()` ou `_input()` dans un
mini-jeu. Si vous en avez besoin, demandez un nouveau hook à la base.

## 3. API de `MinigameBase`

```gdscript
# Terminer la partie (delay = temps d'animation de fin avant écran de résultat)
finish(success: bool, final_score: int = -1, delay: float = 0.0)

# Score et étoiles
add_score(points: int, at_local_position: Vector2 = Vector2.INF)
get_stars() -> int
is_playable() -> bool

# Juice
shake(strength := 14.0, duration := 0.35)
sfx(sound: StringName, pitch_variation := 0.05)
haptic(duration_ms := 40)
float_text("+10", local_pos, Color.YELLOW, 34)
burst(local_pos, Color.ORANGE, 14, 260.0)
pop(control_node)
```

Signaux locaux utiles pour le HUD interne : `game_started`,
`game_ended(success, score, stars)`, `local_score_changed(score)`,
`time_left_changed(t)`, `phase_changed(phase)`.

Variables exportées : `minigame_id`, `display_name`, `tagline`,
`duration_limit` (0 = pas de limite), `star_thresholds` (3 seuils),
`score_cap`.

## 4. Signaux globaux (SignalBus)

Ne jamais appeler `GameManager` / `SceneManager` / le menu depuis un mini-jeu.
Tout passe par `SignalBus`. La fin de partie est déjà gérée par
`MinigameBase.finish()` : rien à émettre à la main.

Pour le reste : `SignalBus.toast_requested`, `sfx_requested`,
`screen_shake_requested`, `floating_text_requested`, `haptic_requested`.

## 5. Sons disponibles (AudioManager, procéduraux)

`&"click"`, `&"pop"`, `&"spawn"`, `&"hit"`, `&"boom"`, `&"dino"`,
`&"coin"`, `&"win"`, `&"lose"`, `&"whoosh"`, `&"star"`, `&"error"`.

Exemple : `sfx(&"hit", 0.15)` (variation de pitch aléatoire).

## 6. Règles de style

- Résolution de référence **720 × 1280** (portrait), stretch `canvas_items`.
- Marge de sécurité : 40 px sur les bords.
- **Aucun asset externe obligatoire** : dessiner avec `_draw()`,
  `Polygon2D`, `ColorRect`, `CPUParticles2D`, ou le style `ShittyStyle`.
- **Pas d'emoji** dans le rendu (risque de carrés blancs selon la police).
- UI : `ShittyStyle.make_button(...)`, `ShittyStyle.make_label(...)`,
  `ShittyStyle.panel_style()`.
- Les unités doivent avoir un `Rect2`/position en coordonnées locales du
  mini-jeu (origine en haut à gauche, y vers le bas).
- Tout doit rester lisible et cliquable en 720 × 1280, sans défilement.

## 7. Test rapide

```powershell
# Importe le projet et signale les scènes/scripts cassés (validation de référence)
godot --headless --path . --import

# Lance le smoke test global (charge chaque mini-jeu, force une fin)
godot --headless --path . res://tests/smoke_test.tscn
```

> ⚠️ `--check-only --script` ne charge **pas** les autoloads : un script qui
> utilise `SignalBus` (ou `AudioManager`) sera signalé à tort avec
> `Identifier not found`. Ce n'est pas une erreur du mini-jeu. La validation
> fiable, c'est `--import` + le smoke test.

Le smoke test affiche `[SMOKE] OK` ou la liste des échecs.

## 8. Partir du template (recommandé)

Ne recode pas les écrans communs : copie `scenes/minigames/_template/`, garde
`extends MinigameBase`, puis utilise les briques du **MINIGAME KIT** :

```gdscript
var index := await choose_difficulty(options, 1, 8.0)
announce("VAGUE 1", ShittyStyle.YELLOW)
flash_screen(ShittyStyle.RED)
var keep_going := await show_endless_offer("VICTOIRE !", "...")
await show_lesson({ "title": "RATÉ !", "correct_text": "...", "chosen_text": "..." })
```

Documentation complète et checklist :
[`MINIGAME_KIT.md`](MINIGAME_KIT.md). Tests : `tests/kit_check.tscn` et
`tests/template_check.tscn`.
