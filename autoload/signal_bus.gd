extends Node
## ============================================================================
##  SignalBus — le hub d'événements global de Shitty Games.
## ============================================================================
##
##  RÈGLE D'OR : un mini-jeu ne connaît JAMAIS le SceneManager, le GameManager
##  ni le menu. Il ne connaît que ce bus (et éventuellement MinigameBase).
##  Tout le reste du jeu écoute ce bus. C'est ce qui permet d'ajouter ou de
##  supprimer un mini-jeu sans toucher au reste du code.
##
##  Philosophie de nommage :
##   - "requested"  -> quelqu'un DEMANDE une action (le bus ne fait rien)
##   - "changed"    -> un état a changé (informationnel)
##   - "started"    -> événement de cycle de vie
##
##  Ce Node ne contient AUCUN état : uniquement des signaux. Il est donc
##  totalement sûr à appeler depuis n'importe où, même pendant une transition.
## ============================================================================

# ---------------------------------------------------------------------------
#  CYCLE DE VIE DES MINI-JEUX
# ---------------------------------------------------------------------------

## Émis par MinigameBase à la fin d'une partie réussie.
## Signature volontairement simple pour rester compatible avec tous les jeux.
signal minigame_finished(score: int)

## Émis par MinigameBase quand la partie est perdue.
signal minigame_failed()

## Version "riche" du résultat : c'est CELLE-CI que le GameManager consomme.
## Les deux signaux ci-dessus restent exposés pour les systèmes simples
## (analytics, audio réactif, achievements...).
signal minigame_result(minigame_id: StringName, success: bool, score: int, stars: int)

## Un mini-jeu vient d'être instancié et est prêt à démarrer.
signal minigame_loaded(minigame_id: StringName)

## Le mini-jeu a réellement démarré (joueur aux commandes).
signal minigame_started(minigame_id: StringName)

## Le joueur demande à quitter / relancer (boutons du mini-jeu, clavier...).
signal minigame_quit_requested()
signal minigame_restart_requested()

# ---------------------------------------------------------------------------
#  ÉTAT GLOBAL DU JEU
# ---------------------------------------------------------------------------

## (ancien état, nouvel état) — les valeurs sont les GameManager.State.
signal game_state_changed(old_state: int, new_state: int)

## Score de la partie en cours (le mini-jeu peut l'écouter pour son HUD).
signal run_score_changed(score: int)

## Score total cumulé du joueur (méta-progression, sauvegardé).
signal total_score_changed(total: int)

## Meilleur score battu pour un mini-jeu.
signal best_score_changed(minigame_id: StringName, best: int)

# ---------------------------------------------------------------------------
#  FEEDBACK / JUICE
# ---------------------------------------------------------------------------

## Demande de tremblement d'écran. Le mini-jeu le gère lui-même via
## MinigameBase.shake(), mais ce signal permet un shake global (résultat, etc.).
signal screen_shake_requested(strength: float, duration: float)

## Joue un effet sonore procédural (nom défini dans AudioManager).
signal sfx_requested(sfx_name: StringName, pitch_variation: float)

## Change la musique (nom de piste, voir AudioManager.play_music).
signal music_requested(track_name: StringName)

## Petit texte flottant (dégâts, +score, vannes...).
signal floating_text_requested(text: String, screen_position: Vector2, color: Color, font_size: int)

## Message temporaire en haut de l'écran ("Bien essayé !", "Nouveau record !").
signal toast_requested(text: String, accent: Color)

## Vibration (mobile uniquement, sans effet sur desktop).
signal haptic_requested(duration_ms: int)
