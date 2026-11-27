# Shitty Games

> **La compilation open source des pubs mobiles mensongères.**
> 100 % des promesses, 0 % de la vérité. Gratuit, sans pub (ironiquement).

**Shitty Games** est un jeu mobile Android (Godot 4 / GDScript) qui parodie les
publicités absurdes des jeux mobiles : *Pin Pull* impossibles, armées d'oies,
choix moraux bidons, fausses difficultés… Sauf qu'ici, le **game feel** est
soigné : ça tremble, ça pop, ça brille, ça sonne bien, et il y a même des
musiques chiptune. Le jeu est nul exprès ; le ressenti ne l'est pas.

Quatre mini-jeux complets (tower defense, jeu de mémoire, tri de chats, crowd
runner), le puzzle **Maze Escape** (300 niveaux) et un mode **Marathon** qui
les enchaîne.

---

## Captures (Pixel 7)

| Menu + Marathon + Trophées | Écran Trophées |
|:---:|:---:|
| <img src="docs/screenshots/v05_menu.png" width="260"> | <img src="docs/screenshots/v05_trophies.png" width="260"> |

| Cat Sort — même chat, autre regard | Faux Choix — leçon après erreur |
|:---:|:---:|
| <img src="docs/screenshots/v04_cat.png" width="260"> | <img src="docs/screenshots/v05_lesson.png" width="260"> |

| Crowd Run — la foule et ses portes | Menu v0.7 |
|:---:|:---:|
| <img src="docs/screenshots/v07_crowd.png" width="260"> | <img src="docs/screenshots/v07_menu.png" width="260"> |

---

## Aperçu

| Mini-jeu | La pub d'origine | Ce qui se passe vraiment |
|---|---|---|
| **Goose Army** | « Invoque une armée d'oies pour défendre ton village ! » | Un vrai tower defense : or, 4 oies à placer, vagues, boss à deux phases, puis un mode sans-fin. |
| **Faux Choix** | « Sauve le trésor ou le chien ! » | Une règle secrète à deviner, des boucles jusqu'à la révélation, un carnet d'indices et 11 dilemmes. |
| **Cat Sort** | « 0,1 % des joueurs réussissent ! » | Des chats identiques, seule la couleur des yeux change, 4 niveaux puis un grenier sans fin. |
| **Crowd Run** | « Dirige ta foule vers la victoire ! » | Une foule bleue à glisser entre des portes +20/×2, des rouleaux à pointes et une foule rouge finale. |
| **Maze Escape** | « Glisse les blocs, vide le plateau, détends-toi ! » | Un vrai puzzle : 300 niveaux, sorties colorées, vis/glace/serrures, power-ups, solveur d'indices. |

---

## Lancer le jeu

Prérequis : **Godot 4.4+** (testé avec **4.7.2**), aucun asset externe à
télécharger. Le projet est autonome : sons synthétisés, visuels dessinés en
code.

```powershell
# Ouvrir le dossier dans Godot, puis F5.
# Ou en ligne de commande (adapter le chemin de l'exécutable Godot) :
godot --path .
```

### Tests automatisés

```powershell
# 1) Importe le projet et vérifie les scènes/scripts
godot --headless --path . --import

# 2) Smoke test : charge chaque mini-jeu, le démarre, le termine, teste la pause
godot --headless --path . res://tests/smoke_test.tscn

# 3) Vérifie les 5 boucles musicales procédurales (durée, volume, bouclage)
godot --headless --path . res://tests/audio_check.tscn

# 4) Vérifie le mode Marathon (tous les jeux enchaînés, score cumulé, bilan)
godot --headless --path . res://tests/marathon_check.tscn

# 5) Vérifie le système de trophées
godot --headless --path . res://tests/trophies_check.tscn

# 6) Vérifie les briques partagées du MINIGAME KIT
godot --headless --path . res://tests/kit_check.tscn

# 7) Vérifie le mini-jeu TEMPLATE de bout en bout
godot --headless --path . res://tests/template_check.tscn

# 8) Régressions QA : toast, ids inconnus, current_id
godot --headless --path . res://tests/core_fixes_check.tscn

# 9) Application du rapport de recherche (objectif proche, aide, paliers)
godot --headless --path . res://tests/research_apply_check.tscn

# 10) Goose Army : anti double spawn / double amélioration (tap Android)
godot --headless --path . res://tests/goose_double_tap_check.tscn

# 11) Maze Escape : niveaux générés solubles (déterminisme, solveur)
godot --headless --path . res://tests/maze_levels_check.tscn

# 12) Maze Escape : rendu + saisie tactile du plateau
godot --headless --path . res://tests/maze_view_check.tscn

# 13) Maze Escape : partie complète (résolution auto, power-ups, niveaux)
godot --headless --path . res://tests/maze_escape_check.tscn
```

> `--check-only --script` ne charge pas les autoloads : un script qui utilise
> `SignalBus` sera signalé à tort (`Identifier not found: SignalBus`). Pour un
> contrôle fiable, utilisez `--import` puis le smoke test.

Le smoke test affiche `[SMOKE] OK — n mini-jeu(x) validé(s)` et quitte avec le
code 0. Il ne touche pas à la sauvegarde du joueur.

### Captures d'écran automatiques (dev)

```powershell
godot --path . res://tools/screenshot_runner.tscn --resolution 540x960
# PNG dans user://screenshots (chemin affiché dans la console)
```

---

## Architecture

```
shitty_games/
├── project.godot                  # autoloads, portrait 720x1280, Android
├── export_presets.cfg             # preset Android (APK)
├── icon.svg
├── autoload/                      # les 4 piliers (singletons)
│   ├── signal_bus.gd              # hub de signaux, zéro état
│   ├── audio_manager.gd           # SFX + 4 musiques chiptune procédurales
│   ├── scene_manager.gd           # chargement des mini-jeux + transitions
│   └── game_manager.gd            # état global, score, sauvegarde, pause
├── scenes/
│   ├── main.tscn / main.gd        # scène racine (fond animé + boot)
│   ├── minigames/
│   │   ├── minigame_base.gd       # CONTRAT + helpers du kit
│   │   ├── _template/             # mini-jeu de départ (copier pour créer)
│   │   ├── goose_army/            # mini-jeu 1 (scène + scripts)
│   │   ├── fake_choice/           # mini-jeu 2 (scène + script)
│   │   ├── cat_sort/              # mini-jeu 3 (étagères de chats)
│   │   ├── crowd_run/             # mini-jeu 4 (foule / portes)
│   │   └── maze_escape/           # mini-jeu 5 (puzzle à blocs, 300 niveaux)
├── ui/
│   ├── main_menu.gd               # menu généré depuis le registre
│   ├── result_overlay.gd          # écran de résultat
│   ├── pause_overlay.gd           # menu pause
│   ├── difficulty_select.gd       # KIT : choix de difficulté
│   ├── endless_offer.gd           # KIT : TERMINER / SANS-FIN
│   ├── lesson_panel.gd            # KIT : leçon après erreur
│   ├── announcement.gd            # KIT : bannière animée
│   ├── level_pips.gd              # KIT : pastilles de progression
│   ├── shitty_style.gd            # palette + styleboxes + fabriques UI
│   └── background.gdshader        # fond animé
├── tests/
│   ├── smoke_test.tscn/.gd        # test d'intégration headless
│   ├── kit_check.tscn/.gd         # validation des briques
│   ├── template_check.tscn/.gd    # validation du mini-jeu template
│   └── minigame_harness.gd        # base pour tester un nouveau jeu
├── tools/
│   └── screenshot_runner.tscn/.gd # captures auto (dev)
└── docs/
    ├── MINIGAME_CONTRACT.md       # comment créer un mini-jeu
    ├── MINIGAME_KIT.md            # briques partagées + recette en 10 étapes
    ├── BUG_AUDIT.md               # audit QA (si présent)
    ├── ANDROID.md                 # export + test + perf mobile
    └── JUICE.md                   # 5 astuces de game feel
```

### Les 4 autoloads (l'ordre compte)

| Autoload | Rôle | Ne fait pas |
|---|---|---|
| `SignalBus` | signaux globaux : résultat, score, SFX, shake, toasts… | aucun état, aucune logique |
| `AudioManager` | SFX procéduraux + 5 boucles musicales chiptune + pool de 14 voix + vibrations | ne connaît pas les mini-jeux |
| `SceneManager` | instancie/décharge les mini-jeux, fondus, registre `MINIGAMES` | ne décide pas de la navigation |
| `GameManager` | machine à états, score/sauvegarde, pause, écran de résultat | ne connaît pas le contenu des jeux |

### Flux d'une partie

```
main.tscn → GameManager.boot() → SceneManager.go_to_menu()
                                         │
                            menu (généré depuis MINIGAMES)
                                         │ clic JOUER
                                         ▼
                    GameManager.play_minigame(id)
                                         │
                    SceneManager.play_minigame(id) : fade + instancie
                                         │
                              MinigameBase.start_game()
                                         │
                              finish(success, score)
                                         ▼
                    SignalBus.minigame_result(id, success, score, stars)
                                         │
                    GameManager : score, sauvegarde, overlay résultat
                                         │
                         REJOUER / SUIVANT / MENU
```

**Règle d'or** : un mini-jeu ne connaît ni le `SceneManager`, ni le
`GameManager`, ni le menu. Il hérite de `MinigameBase`, appelle `finish()` et
c'est tout. C'est ce qui permet d'ajouter 50 mini-jeux sans casser le reste.

---

## Ajouter un mini-jeu (recette rapide)

Le **MINIGAME KIT** fournit un template complet et les écrans communs
(difficulté, sans-fin, leçon, bannières). Recette détaillée :
[`docs/MINIGAME_KIT.md`](docs/MINIGAME_KIT.md).

1. Copier `scenes/minigames/_template/` vers `scenes/minigames/mon_jeu/` et
   renommer la scène/le script.
2. Remplacer le gameplay dans `_start_game()` / `_on_tick()` ; garder
   `finish(true, score)` pour la fin.
3. Ajouter l'entrée dans le tableau `MINIGAMES` de
   `autoload/scene_manager.gd` :

```gdscript
{
    "id": &"mon_jeu",
    "title": "MON JEU",
    "tagline": "Une phrase de pub bien mensongère.",
    "scene": "res://scenes/minigames/mon_jeu/mon_jeu.tscn",
    "accent": Color(1.0, 0.82, 0.4),
},
```

Le menu, le bouton « suivant », les étoiles et la sauvegarde se mettent à jour
tout seuls. Détails complets : [`docs/MINIGAME_CONTRACT.md`](docs/MINIGAME_CONTRACT.md).

---

## Les mini-jeux

### Goose Army — vrai tower defense

- **Économie** : 100 or au départ + une oie Recrue offerte, +1 or/1,2 s, or sur
  les kills, les vagues et les vagues sans perte. L'or ne convertit pas en score.
- **4 oies persistantes** sur 6 emplacements : Recrue (30), Mitraillette (55),
  Sniper (75), Bombe à splash (95), améliorables niveau 2/3 et revendables à
  60 %. Taper l'oie ouvre sa fiche (DPS, portée, delta, vente) ; **taper
  ailleurs dans le champ annule la sélection**.
- **Spécialisations niveau 3** : Recrue → Sergent (aura de cadence), Mitraillette
  → Suppression (ralentit), Sniper → Exécuteur (×2 boss/blindés, ignore
  l'armure), Bombe → Napalm (flaque de feu).
- **5 vagues / 26 ennemis** (grognard, coureur, brute, **Bouclier** blindé,
  **Influeur** soigneur) + le **DIRECTEUR MARKETING** qui **revient en phase 2**
  à 50 % de ses PV, enragé, avec deux sbires.
- **3 difficultés** au lancement : Facile / Normal / Cauchemar (or, PV, vitesse,
  cœurs, multiplicateur de score et seuils adaptés ; auto-Normal après 8 s).
- **Dino** payant, cartes d'amélioration entre vagues, aperçu des vagues,
  tutoriel guidé. Étoiles Normal : 400 / 750 / 950. Session : ~2 min 30.
- **Mode SANS-FIN** : après le boss, choisir TERMINER ou CONTINUER. Vagues
  procédurales 6+, élites couronnées dès la 7, boss tous les 5 niveaux, score/or
  multipliés par la profondeur ; la mort **encaisse le score** (pas de RATÉ).

### Faux Choix — découvre la règle par toi-même

- **Aucune règle affichée** : une règle secrète (parmi 9) est tirée au sort et
  seulement dévoilée à la fin. **11 dilemmes**, fiches produit (valeur, taille,
  vivant, couleur), côtés aléatoires.
- **Le niveau tourne en boucles** : Facile 3 / Normal 4 / Expert 5 dilemmes.
  Chaque réponse donne **BON** ou **RATÉ** ; un raté affiche la bonne option,
  une **LEÇON** avec les attributs et l'ajoute au **CARNET DE LA PUB** (6
  derniers indices, persistant), puis la boucle **recommence** avec un nouvel
  ordre.
- Une boucle sans faute ouvre **DEVINE LA RÈGLE** (3/4/5 propositions) : bonne
  réponse → révélation + confettis ; mauvaise → nouvelle boucle, sans échec.
- **INDICE (PUB)** après 2 échecs élimine une fausse piste (1-2 charges).
  Maximum 8 boucles avant révélation forcée ; garde-fou 240 s, jamais de blocage.
- Score basé sur la propreté/rapidité de la déduction ; seuils Normal :
  200 / 500 / 1080. Session : ~1-2 min (ou plus si la pub est retorse).

### Cat Sort — même chat, autre regard

- **Tous les chats sont identiques** : même robe crème, même pose, même
  silhouette, mêmes rayures. Seule la **couleur des yeux** change — il faut
  regarder de très près.
- **Niveau 1** : 3 × 3, 3 couleurs d'yeux, 120 s — tutoriel.
- **Niveau 2** : 4 × 4, 4 couleurs, 110 s + bonus d'efficacité.
- **Niveau 3** : 5 × 4, 5 couleurs, 100 s, un **chat mystère** (iris gris + « ? »
  jusqu'au premier déplacement).
- **Niveau 4 « Le Grenier »** : 5 × 4, 5 couleurs, 90 s, **deux chats mystère**,
  zéro recharge, décor de grenier.
- **INDICE** (2 charges) : surligne une paire à échanger, sans jamais jouer à ta
  place ; indice gratuit après 12 s d'hésitation.
- Résumé final par niveau (points, temps, coups, étoiles) + rang parodique.
- **SANS-FIN** : après le résumé, continuer avec des tableaux procéduraux de
  plus en plus durs (2 → 3 chats mystère, 90 → 75 s, recharges qui disparaissent,
  bonus croissants) ; le timeout encaisse le score, sans RATÉ.
- Seuils histoire : 2400 / 3800 / 5000. Session : ~3-4 min + sans-fin.

### Crowd Run — la foule de la pub

- Route défilante, foule bleue dirigée **au doigt en 2D** (gauche/droite
  **et avant/arrière**), 5 vagues de portes **+15/+20/×2** à choisir,
  obstacles à esquiver et pièces.
- **Foule rouge finale** avec un compteur : il faut plus de survivants que
  l'ennemi (60). Duel animé, compteurs, confettis.
- HUD VAGUE x/5, foule, score, barre de progression ; victoire/défaite propres,
  aucun soft-lock. **Le compteur correspond exactement au nombre de personnages
  dessinés** (foule plafonnée à 120 membres, tous visibles).
- Seuils : 600 / 1000 / 1400. Partie : ~70 s.
- Musique dédiée `crowd_run` (5e boucle chiptune).

### Marathon — tous les jeux d'affilée

- Bouton **MARATHON** dans le menu : enchaîne **tous les mini-jeux** (Goose Army →
  Faux Choix → Cat Sort → Crowd Run → Maze Escape) avec un **score cumulé**,
  sans écran de
  résultat intermédiaire (transition automatique).
- Chaque mini-jeu garde ses règles, son score et ses étoiles ; les résultats
  s'affichent dans un **bilan final** avec une ligne par jeu, le total, le rang
  (« FIGURANT DANS LA PUB » → « LÉGENDE DE LA PUB ») et le record.
- Le **meilleur score marathon** est sauvegardé (`progress.best_marathon`) et
  affiché dans le menu. Un échec à un jeu n'arrête pas le marathon : il coûte
  juste des points.

### Trophées

- 8 trophées globaux suivis dans la sauvegarde : premier contrat, sans faute,
  tous les mini-jeux terminés, toutes les étoiles, marathonien, marathon
  parfait, 10 000 pts et 50 000 pts.
- Bouton **TROPHÉES x/8** dans le menu, écran dédié avec objectif et état de
  chaque trophée ; popup non bloquant quand un trophée tombe.

### Maze Escape — glisse les blocs vers la sortie

- **Le puzzle de la pub, réécrit intégralement** (code 100 % original, visuels
  dessinés en code, aucun asset extrait) : des blocs colorés à faire glisser
  sur une grille, chacun sortant par la **sortie de sa couleur**.
- **300 niveaux** : 8 tutoriels pas-à-pas puis génération procédurale
  **garantie soluble** (construction inversée depuis les sorties), difficulté
  croissante (plateau 5×5 → 8×8, 2 → 5 couleurs, jusqu'à 10 pièces).
- **Mécaniques** : vis à dévisser (tap), glace à briser (tap), serrures/clés
  (la clé doit sortir pour déverrouiller), caisses destructibles, bloqueurs
  fixes, pièces mystère (couleur cachée), générateurs (pièces qui apparaissent),
  ascenseurs (téléportation), cases repeintures.
- **Power-ups** : MARTEAU (casse la cible), BOMBE (zone 3×3), AIMANT (tire les
  pièces vers leur sortie), ASPIRATEUR (aspire 35 % des pièces) — plus INDICE
  (solveur BFS intégré) et ANNULER (30 coups d'historique).
- **Progression sauvegardée** (`user://maze_escape_save.cfg`) : niveau courant,
  niveaux débloqués, étoiles par niveau (3 = au par, 2 = par+4, 1 = terminé).
- Sans chrono, sans pub, jouable hors-ligne. Session type : aussi longue que tu
  veux — QUITTER encaisse le score de session.
- Architecture : `maze_board.gd` (modèle pur), `maze_solver.gd` (solveur),
  `maze_levels.gd` (catalogue + générateur), `maze_board_view.gd` (rendu et
  tactile), `maze_escape.gd` (mini-jeu). Tests : `tests/maze_levels_check.tscn`,
  `tests/maze_view_check.tscn`, `tests/maze_escape_check.tscn`.

---

## Progression & sauvegarde

- Score total cumulé, meilleur score et étoiles par mini-jeu.
- Fichier : `user://shitty_games_save.cfg` (ConfigFile, lisible et facile à
  migrer).
- Bouton **RESET** dans le menu pour tout effacer (pratique pour tester).

---

## Mobile Android

Shitty Games est conçu **Android d'abord** : portrait, tactile, 60 FPS,
GL Compatibility pour les téléphones modestes. Vibration sur les impacts,
pause automatique quand l'appli passe en arrière-plan, bouton retour Android =
pause.

Guide complet (SDK, keystore, `adb`, safe areas, perf) :
[`docs/ANDROID.md`](docs/ANDROID.md).

**ADB sans fil** (pratique quand le câble USB fatigue) : après un
`adb tcpip 5555` en USB, utiliser `tools\adb_wifi.bat` (connexion, install,
shell). Détails dans [docs/ANDROID.md](docs/ANDROID.md#5-adb-sans-fil-wi-fi).

---

## Juice

Le détail des 5 techniques (squash & stretch, screen shake, hit-stop,
particules + floating text, audio procédural) avec extraits de code :
[`docs/JUICE.md`](docs/JUICE.md).

---

## Bande-son

Aucun fichier audio : tout est synthétisé en `AudioStreamWAV` au premier usage.
Cinq boucles chiptune de 8 mesures (12 à 21 s) tournent en boucle sans
couture, avec un thème par écran :

| Piste | Ambiance | tempo |
|---|---|---|
| `menu` | arpèges joyeux un peu faux | 126 BPM |
| `goose_army` | marche militaire pour oies | 148 BPM |
| `fake_choice` | suspense de pub scammée | 108 BPM |
| `cat_sort` | boîte à musique d'hiver | 92 BPM |

Le changement de piste se fait pendant le fondu noir du `SceneManager`, avec un
fade-in. La musique est baissée (ducking) quand le jeu est en pause, et coupée
proprement à la fermeture. Test dédié : `tests/audio_check.tscn`.

---

## Roadmap (idées de parodies)

- [ ] **Pin Pull** : tirer la mauvaise épingle et noyer tout le monde.
- [ ] **Fausse difficulté** : « Seulement 0,1 % des joueurs réussissent » pour
      un bouton à cliquer.
- [ ] **Choix impossible** : sauver sa mère ou 100 $

  (la réponse est toujours la même).
- [ ] **Armée de canards** vs **armée de dinosaures** (le croisement).
- [ ] **Labyrinthe** dont la sortie est factice.
- [ ] **Match-3** où les pièces trichent.
- [ ] **Idle game** qui demande une pub toutes les 3 secondes.
- [ ] **Boss final** : le service marketing.

---

## Documentation

- [MINIGAME_CONTRACT.md](docs/MINIGAME_CONTRACT.md) — le contrat que respecte
  chaque mini-jeu.
- [MINIGAME_KIT.md](docs/MINIGAME_KIT.md) — briques partagées, template et
  recette pour créer le prochain mini-jeu.
- [RESEARCH_ADDICTION.md](docs/RESEARCH_ADDICTION.md) — ce qui attire et retient
  dans les jeux mobiles (12 sources), avec recommandations et garde-fous
  éthiques.
- [BUG_AUDIT.md](docs/BUG_AUDIT.md) — audit QA externe et état des correctifs.
- [ANDROID.md](docs/ANDROID.md) — export, ADB Wi-Fi, perf mobile.
- [JUICE.md](docs/JUICE.md) — les techniques de game feel.

---

## Licence

[MIT](LICENSE) — fais-en ce que tu veux, ne mens pas trop aux joueurs.

