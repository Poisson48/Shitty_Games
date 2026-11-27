# Shitty Games v0.5.1 — Independent QA audit (core / UI / tests)

## État des correctifs (mise à jour lead)

- #1 **corrigé** : `template_check` désactive la sauvegarde, GameManager ignore les ids inconnus, sauvegarde PC nettoyée.
- #2 **corrigé** : `toast_requested` est branché sur un présenter global non bloquant (GameManager).
- #3 **corrigé** : les ids inconnus sont filtrés au chargement et à l'arrivée d'un résultat ; trophées inconnus filtrés aussi.
- #4 **corrigé** : `_current_id` est restauré après `_clear_current()` ; test de régression `tests/core_fixes_check.tscn`.
- #6 **corrigé** : `build/*` et `scenes/minigames/_template/*` exclus de l'export ; `build/.gdignore` ajouté.
- #8 **corrigé** : bouton retour Android géré en MENU (quit), RESULT (menu), overlay trophées (fermeture).
- #9 **corrigé** : RESET demande une confirmation (2 taps) et sa cible fait 64 px.
- #5 (musique pré-générée), #7 (safe areas) et #10 (tests de flux réels) restent des améliorations planifiées.

Auditor: qa-auditor (task-20), 2026-11-20. Read-only audit: no game/autoload/UI code was
modified; this file is the only write. Scope intentionally narrowed to core state machine,
UI/overlays, save/tests (mini-games had their own audits + concurrent bug passes).
Caveat: the workspace was being edited by other agents during the audit (kit refactor);
line numbers are valid at ~09:54 and core/UI files were unchanged during the audit window.

## Test matrix (real runs, Godot 4.7.2 headless, this machine)

| Command | Result |
|---|---|
| `--headless --path . --import` | exit 0, no script/scene error |
| `res://tests/smoke_test.tscn` | exit 0 — `OK goose_army / fake_choice / cat_sort`, flow OK, 3/3, double-`finish()` → 1 result |
| `res://tests/marathon_check.tscn` | exit 0 — 3 games, score 300, summary shown |
| `res://tests/trophies_check.tscn` | exit 0 — overlay visible, 8 trophies |
| `res://tests/audio_check.tscn` | exit 0 — 4 tracks, loops valid; **generation 478–878 ms/track** |
| `--headless --path . --quit-after 300` | exit 0, no error on stderr |
| `--headless --editor --path . --quit` | exit 0 |
| Extra probes (temp scripts outside repo, deleted) | Fake Choice 198 rule/scenario combos OK; Cat Sort 4 levels + 10 endless boards generation OK; SceneManager `_current_id` bug reproduced |

## Findings (max 10, prioritized)

| # | Severity | File:line | Symptom | Reproduction | Suggested fix |
|---|---|---|---|---|---|
| 1 | **HIGH** | `tests/template_check.gd:4-11` | This test finishes a real `template` mini-game **with `save_enabled` at its default `true`**, so `SignalBus.minigame_result` → `GameManager._on_minigame_result` → `_save_progress()` writes the **player's real save**. Observed live: `shitty_games_save.cfg` gained `best_scores["template"]=400`, `best_stars["template"]=1`, `completed += "template"`, and `total_score` grew repeatedly during this audit (129 142 → 150 596, mtime changing while tests ran). | Run `godot --headless --path . res://tests/template_check.tscn`, then inspect `%APPDATA%\Godot\app_userdata\Shitty Games\shitty_games_save.cfg`. | Set `GameManager.save_enabled = false` in `_ready()` (or extend `MinigameHarness`, which already does it at `tests/minigame_harness.gd:22`). Same rule for every new `*_check`/harness that can finish a game. Remove the `template`/`template` keys from the user save. |
| 2 | **HIGH** | `autoload/signal_bus.gd:80` | `toast_requested` has **no receiver at all**: 14 `.emit()` calls in `goose_army.gd` (8) and `cat_sort.gd` (6), **0 `.connect()`** project-wide. Every gameplay toast ("La pub ne mentionnait pas le dinosaure", "Annulé…", boss warnings, difficulty choice) is silently discarded. The new `ui/announcement.gd` exists but is not wired to this signal. | `grep -r "toast_requested" -g "*.gd"` → 14 emits, no connect. In any game trigger a toast (e.g. Cat Sort ANNULER) and observe nothing. | Add one toast presenter (e.g. `Announcement`/Label in `GameManager._overlay_layer`) and `SignalBus.toast_requested.connect(...)`; keep it non-blocking (`MOUSE_FILTER_IGNORE`). Audit the other orphan signals (`minigame_loaded/finished/failed`, `run_score_changed`, `best_score_changed`, `game_state_changed`, `screen_shake_requested`, `floating_text_requested`) — either wire or delete. |
| 3 | MEDIUM | `autoload/game_manager.gd:584-607`, `:302-303`, `ui/main_menu.gd:139-151` | Save loader/counters trust **unknown mini-game ids**. The menu prints `get_completed_count()/games.size()`, so a polluted save shows "2/3 TERMINÉS" while only 1 real game is done; `_check_achievements()` (`game_manager.gd:273-296`) uses `completed.size() >= games.size()`, so enough stale ids unlock **TOUR DE CHAUFFE** early. `get_unlocked_count()` has the same class of bug for removed achievement ids. | With the save polluted by finding #1: boot the game → menu shows 2/3 TERMINÉS although only `fake_choice` is a real completion. | When loading, keep only ids present in `SceneManager.get_minigames()` (same for `ACHIEVEMENTS`); compute counts by intersecting with the registry; optionally bump a save `version` field. |
| 4 | MEDIUM | `autoload/scene_manager.gd:90,94`, `:237-241`, `:150-153`, `:186-187` | `play_minigame()` sets `_current_id = id`, then `_clear_current()` resets it to `""` and it is never restored after the new game is added. Public API is therefore broken: `get_current_id()` returns `""` and `reload_current()` returns `null` even on success. GameManager happens to use its own `current_id`, so the game works — latent trap. | Probe (temp `SceneTree` script, deleted): `await SceneManager.play_minigame(&"goose_army")` → `current_id after play = ''`, `reload_current() -> <null>`. Unit-testable without a window. | Capture id before `_clear_current()` and restore `_current_id = id` (or make `_clear_current(preserve_id)`); add a regression assertion to `smoke_test`. |
| 5 | MEDIUM | `autoload/scene_manager.gd:91-93` + `autoload/audio_manager.gd:285-304` | First entry into each mini-game blocks the main thread while the music track is synthesized: `music_requested` is emitted synchronously right after the 0.20 s fade-out, and `get_music_stream()` generates 13–21 s of audio on the spot. Measured `audio_check` generation: menu 722 ms, goose 571 ms, fake 478 ms, cat 878 ms → black screen ~0.7–1.1 s on this PC (worse on a phone). Only the menu track is pre-generated (`audio_manager.gd:224-225`). | `audio_check` output (generation=…ms) + code path above; first launch of each game on device. | Pre-generate the 3 gameplay tracks on a loading/boot step (or during the menu, staggered), or generate in a worker thread and start music when ready; never generate inside the scene transition. |
| 6 | MEDIUM | `export_presets.cfg:18,20` (+ `build/*.png`) | Release packaging ships **dev artifacts**: `export_filter="all_resources"` and `exclude_filter` only drops `tests/tools/docs`, so imported screenshots in `build/` become textures. Verified in the shipped APK: 31 `phone*/pixel*.ctex` entries = **5 618 616 bytes** (~9 % of the 63.7 MB APK); all imported textures in the APK are dev screenshots. `scenes/minigames/_template/` is also not excluded, and future `_audit/_selftest` harnesses under `scenes/minigames/` would be exported too. | Open `build/android/shitty_games.apk` as zip → `assets/.godot/imported/pixel_v04_*.ctex`. | Add `build/*` and `scenes/minigames/_template/*` to `exclude_filter` (and/or a `build/.gdignore`, like `docs/.gdignore`); keep temp harnesses out of `scenes/` or delete them before export. |
| 7 | MEDIUM | `export_presets.cfg:46` + no safe-area code (grep `safe_area`/`DisplayServer.get_display_safe_area` = 0 hits), `project.godot:35-40` | Android is **immersive fullscreen** with no inset handling, so HUD placed at y≈14–20 design px sits in the camera-cutout strip on notched phones, and bottom controls sit in the gesture area. Evidence: all 3 games' screenshots are 1080×2400 (20:9) and show top rows (goose hearts, cat "PUB 0,1 %…" banner, fake-choice "BOUCLE 1/4") at the very top; goose hearts are horizontally centered exactly where the Pixel 7 punch-hole is. | Run on a notched device (Pixel 7 build already in repo) and compare with `build/pixel_v04_cat.png`/`pixel_v04_goose_placed.png`. | Query `DisplayServer.get_display_safe_area()` (or `get_window().get_safe_area()`), expose top/bottom insets to menus/mini-games, and offset HUD/anchor margins by them (or drop `immersive_mode` hiding the status/nav bars). |
| 8 | MEDIUM | `autoload/game_manager.gd:646-672`, `project.godot:24` | Android back is handled **only** in `_notification(NOTIFICATION_WM_GO_BACK_REQUEST)` and only for `PLAYING`/`PAUSED`. In `RESULT`, `MENU` and while the trophy overlay is open it does nothing; `quit_on_go_back=false` also means back cannot quit from the main menu. The `_unhandled_input` `ui_cancel` path only covers Esc/gamepad, not the Android back event. | On device: finish a game → press back (nothing, must tap MENU); open TROPHÉES → press back (nothing); in main menu → press back (nothing). | Handle back in `_notification`: `RESULT → return_to_menu`, `MENU → quit()` (or exit-confirmation), trophy overlay open → close it; keep `_unhandled_input` for desktop. Alternatively map Android back to an input action handled centrally. |
| 9 | MEDIUM | `ui/main_menu.gd:99-109, 252-255`, `autoload/game_manager.gd:203-214` | **RESET** wipes all progression (`total_score`, best scores/stars, completed, achievements, marathon best) immediately on one tap, no confirmation, no undo; the button is a 46 px-high target right next to TROPHÉES at the bottom edge (also below the project's own ≥64 px touch guidance). | Menu → tap RESET once → all progress gone; save rewritten immediately. | Add a confirm dialog ("Effacer la progression ? OUI/NON"), make the RESET target ≥64 px, and separate it visually from TROPHÉES. |
| 10 | LOW | `tests/smoke_test.gd:63-64,170`, `tests/marathon_check.gd:25`, `tests/trophies_check.gd:1-3` | The committed tests are green but mostly **test the base class, not the games**: smoke/marathon call `minigame.finish()` directly after 0.35 s, so real soft-locks, timers, endless modes and double-finish paths are never exercised; `trophies_check` claims persistence but runs with `save_enabled=false` and never reloads. False confidence: a game that can never reach `finish()` would still pass. | Read the three tests; compare with the per-game audits' temporary harnesses (deleted). | Add at least one real-flow test per game (scripted taps / forced timeout / endless death → finish(true) once) using `tests/minigame_harness.gd`, and test save/load round-trip in a temp user dir or with a save seam. |

### Residual risks (not counted as findings)

- `MinigameBase.hit_stop()` (`scenes/minigames/minigame_base.gd:323-329`) sets global
  `Engine.time_scale = 0.04` and restores it in a coroutine; if the node is freed during the
  55–90 ms await (rare: scene teardown inside that window), the **whole app** stays at 0.04×
  speed. Add a guard/`_exit_tree` restore or centralize hit-stop in one manager.
- `MainMenu._refresh()` queue-frees then immediately adds cards, and `GameManager.boot()` calls
  `_refresh()` a second time → one frame with duplicate cards/flicker at boot (cosmetic only).
- New kit components (`ui/announcement.gd`, `difficulty_select.gd`, `endless_offer.gd`,
  `lesson_panel.gd`) were added during the audit and are not yet wired into the shipped games.

## Verified OK (checked, no defect found)

- **Finish exactly once**: `MinigameBase.finish()` guards `phase != RUNNING or _finish_scheduled`
  (`minigame_base.gd:145-158`); smoke test calls `finish(true,137)` then `finish(true,999)` and
  observes exactly 1 `minigame_result` (test output). All shipped games' `finish()` delays are
  ≥0.8 s, longer than the 0.20 s `SceneManager` fade-out, so a restart/menu during the finish
  animation frees the old node before its delayed result can fire.
- **Pause during result/finish/marathon**: `finish()`'s delay timer uses `create_timer(..., true)`
  (runs while paused); `GameManager._on_minigame_result` unconditionally unpauses/hides pause
  (`game_manager.gd:315-318`), and the marathon continuation re-checks `run_mode/state` after its
  flash (`game_manager.gd:401-404`). No stuck-paused path found.
- **SceneManager transitions**: `_busy` gate (`scene_manager.gd:75-76,130-131`), fade rect
  `MOUSE_FILTER_STOP` while opaque, and `GameManager._transitioning` double-guard make double
  navigation/taps harmless; no transition race found beyond finding #4.
- **Overlay z-order/input**: Result/Marathon/Trophy/Pause overlays are on
  `GameManager._overlay_layer` (layer 50, above ScreenLayer 10); hidden overlays are
  `visible=false`; fake-choice layers rely on explicit `_step` guards (verified: no tap-through
  can mutate state). Fade layer (100) correctly covers everything during transitions.
- **Offline**: no `HTTPRequest`, `HTTPClient`, `WebSocket` or network API anywhere in `*.gd`; the
  game runs fully offline. Haptics permission is declared (`export_presets.cfg:51`).
- **720×1280 layout**: bottom controls of all 3 games satisfy the ≥64 px design target and fit
  (checked in 1080×2400 screenshots `build/pixel_v04_goose_placed.png`, `pixel_v04_cat.png`,
  `pixel_v051_menu.png`, `pixel_v051_lesson.png`); no horizontal overflow found on 16:9/20:9 —
  the remaining mobile problem is safe-area (#7), not overflow.
- **Tests do not pollute the save** (except finding #1): `smoke_test.gd:22`, `marathon_check.gd:6`,
  `trophies_check.gd:5` and `minigame_harness.gd:22` set `GameManager.save_enabled=false`.
- **Fake Choice data invariants** (probe): 11 dilemmas × 9 rules × 2 sides = 198 combos, exactly
  one correct card each; unique value/size, exactly one living, exactly one red per dilemma;
  3-star thresholds reachable (Normal perfect max 1140 vs threshold 1080).
- **Cat Sort data invariants** (probe): 4 levels × 30 generations + 10 endless boards × 10 →
  exact eye-colour counts, never pre-sorted; mystery 0/0/1/2 and endless 2→3 from board 3;
  timers 120/110/100/90 s and 90→75 s floor; refills decrease as specified.
