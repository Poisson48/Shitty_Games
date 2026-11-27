# MINIGAME KIT — les briques pour créer le prochain mini-jeu vite

Ce document décrit les briques partagées extraites des 4 mini-jeux existants
(Goose Army, Faux Choix, Cat Sort). L'objectif : un nouveau mini-jeu doit
pouvoir se coder en **quelques heures**, sans recoder les écrans communs.

## 1. Ce qui est fourni

| Brique | Fichier | Rôle |
|---|---|---|
| `MinigameBase` | `scenes/minigames/minigame_base.gd` | cycle de vie, score, étoiles, juice, helpers du kit |
| `DifficultySelect` | `ui/difficulty_select.gd` | écran de difficulté (3 cartes, auto-choix, badges) |
| `EndlessOffer` | `ui/endless_offer.gd` | panneau « TERMINER / CONTINUER EN SANS-FIN » |
| `LessonPanel` | `ui/lesson_panel.gd` | leçon après erreur (bonne réponse vs ton choix) |
| `Announcement` | `ui/announcement.gd` | grande bannière animée (vague, boss, niveau) |
| `LevelPips` | `ui/level_pips.gd` | pastilles de progression dessinées en code |
| Template | `scenes/minigames/_template/` | mini-jeu complet de démonstration |
| Harness | `tests/minigame_harness.gd` | base de test headless |
| Tests | `tests/kit_check.tscn`, `tests/template_check.tscn` | validation des briques |

### Helpers ajoutés à `MinigameBase`

```gdscript
# Dans _start_game() : ouvre l'écran de difficulté et attend le choix.
var index := await choose_difficulty(options, 1, 8.0, "CHOISIS TA DIFFICULTÉ", "sous-titre")

# Bannière + flash (game feel) sans recoder de labels.
announce("VAGUE 3", ShittyStyle.YELLOW, 44, 1.0)
flash_screen(ShittyStyle.RED, 0.4, 0.3)

# Fin de partie : proposer le sans-fin (true = continuer).
var keep_going := await show_endless_offer("VICTOIRE !", "La pub continue...")

# Leçon / explication (attend CONTINUER).
await show_lesson({
    "title": "RATÉ !",
    "correct_text": "LE POISSON — 12 € · 25 cm · BLEU",
    "chosen_text": "LA PIZZA — 18 € · 30 cm · ROUGE",
    "note": "Ajouté au carnet.",
})
```

Les helpers sont **awaitables** : ils gèrent l'overlay, l'auto-choix et le
`queue_free()`. Ils ne bloquent pas le jeu : `phase` reste `RUNNING`, donc
pense à couper les timers/inputs pendant l'attente si ton gameplay en a.

## 2. Créer un mini-jeu en 10 étapes

1. **Copier** `scenes/minigames/_template/` vers
   `scenes/minigames/mon_jeu/` ; renommer le `.tscn` et le `.gd`.
2. **Renommer** la classe/scène, garder `extends MinigameBase`.
3. **Enregistrer** le jeu dans `autoload/scene_manager.gd` :
   ```gdscript
   &"mon_jeu": {
       "scene": "res://scenes/minigames/mon_jeu/mon_jeu.tscn",
       "name": "MON JEU",
       "tagline": "La pub mensongère...",
       "accent": ShittyStyle.BLUE,
       "music": &"mon_jeu",   # optionnel
   }
   ```
4. **Régler** les exports de la scène : `minigame_id`, `display_name`,
   `tagline`, `star_thresholds`, `score_cap`, `duration_limit`.
5. **Construire l'UI** dans `_on_ready()` avec `ShittyStyle` (labels, boutons,
   panneaux). Rester en 720×1280, tactile, zones ≥ 64 px.
6. **Écrire `_start_game()`** : difficulté via `choose_difficulty()`, initialiser
   l'état, lancer la première vague/manche.
7. **Gameplay** : utiliser `add_score()`, `pop()`, `shake()`, `burst()`,
   `hit_stop()`, `sfx()`. Pas de `_ready/_process/_input` directs.
8. **Fin** : `finish(success, score, delay)` exactement une fois. Étoiles via
   `star_thresholds` ; le GameManager gère le reste.
9. **Sans-fin** (optionnel) : à la victoire, appeler `show_endless_offer()` ;
   si `true`, continuer avec difficulté croissante ; en cas de mort, banquer :
   `finish(true, score, 1.0)` (pas de « RATÉ » pour un sans-fin).
10. **Tester** : `res://tests/template_check.tscn` comme modèle, plus
    `smoke_test.tscn` et un harness temporaire (voir `tests/minigame_harness.gd`).

## 3. Règles de conception (dures, mais utiles)

- **Une scène = un Control plein écran** + script `MinigameBase`.
- **Aucun accès direct** à `SceneManager`, `GameManager` ou au menu depuis un
  mini-jeu ; tout passe par `finish()` / `add_score()` / `SignalBus`.
- **Finish une seule fois** : la base a un garde-fou, ne le contourne pas.
- **Touch first** : pas de clavier requis, pas de hover-only, zones ≥ 64 px.
- **Visuel en code** : pas d'assets externes ni d'emoji ; `ShittyStyle` +
  `draw_*` / ColorRect / Polygon2D.
- **Pas de dépendance à la musique** : `AudioManager` gère les pistes ; un
  mini-jeu peut demander un `music` dans le registre.
- **Pause** : le GameManager met l'arbre en pause ; les overlays du kit sont
  `PROCESS_MODE_ALWAYS` pour rester utilisables.
- **Tester en headless** : `--headless --path . --import`, smoke, harness.

## 4. D'où viennent les briques

| Brique | Extraite de | Pattern remplacé |
|---|---|---|
| `DifficultySelect` | Goose Army 2.1 + Faux Choix 2.1 | 2 écrans de difficulté quasi identiques |
| `EndlessOffer` | Goose Army 2.3 + Cat Sort 2.3 | 2 panneaux « TERMINER / CONTINUER » |
| `LessonPanel` | Faux Choix 3.0 | panneau LEÇON (bonne réponse / ton choix) |
| `Announcement` | Goose / Cat / Fake | labels de bannière + tweens dupliqués |
| `LevelPips` | Cat Sort / Faux Choix | pastilles de progression redessinées |
| `flash_screen`, `announce` | les 4 jeux | flash/bannière recodés par jeu |
| Template | — | nouveau squelette complet |

## 5. Ce qui reste spécifique (à extraire plus tard)

Ces briques sont candidates pour une prochaine extraction, une fois 2-3 jeux
de plus écrits :

- `RunSummary` générique (lignes niveau/score/temps + rang + boutons).
- `ClueNotebook` (carnet scrollable persistant, extrait de Faux Choix).
- `CardChoice` (paire de cartes produit + feedback), extrait de Faux Choix.
- `TutorialGuide` (étapes guidées + flèche), extrait de Goose Army.
- `OutsideTapCatcher` (annulation au tap extérieur), extrait de Goose Army.
- `WaveDirector` (vagues + scaling + élites + boss), extrait de Goose Army.

En attendant, les jeux existants gardent leurs implémentations ; les nouvelles
briques ci-dessus sont la référence pour les prochains.

## 6. Vérifier le kit

```bash
godot --headless --path . --import
godot --headless --path . res://tests/kit_check.tscn        # composants UI
godot --headless --path . res://tests/template_check.tscn   # template bout en bout
godot --headless --path . res://tests/smoke_test.tscn
```

Le template n'est **pas** dans le registre : il s'ouvre manuellement et sert de
copie de départ.
