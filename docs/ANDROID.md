# Android — guide de test et d'export

Shitty Games est pensé **mobile d'abord** : portrait 720 × 1280, tactile, 60 FPS,
OpenGL ES 3 / Compatibility (compatible avec les téléphones modestes).

## 1. Réglages déjà en place

| Réglage | Valeur | Pourquoi |
|---|---|---|
| `display/window/size/viewport_width` × `height` | 720 × 1280 | portrait de référence |
| `window/stretch/mode` | `canvas_items` | l'UI se met à l'échelle sans flou |
| `window/stretch/aspect` | `expand` | gère les ratios 18:9 → 21:9 sans bandes noires |
| `window/handheld/orientation` | `1` (portrait) | verrouillé en portrait |
| `input_devices/pointing/emulate_mouse_from_touch` | `true` | les `Button` répondent au doigt |
| `pointing/emulate_touch_from_mouse` | `false` | sur desktop, la souris reste la souris |
| `renderer/rendering_method` | `gl_compatibility` | large compatibilité Android, économie de batterie |
| `anti_aliasing/quality/msaa_2d` | `0` | coût GPU inutile pour de la 2D vectorielle |
| `window/energy_saving/keep_screen_on` | `true` | l'écran ne s'éteint pas en pleine partie |
| `application/config/quit_on_go_back` | `false` | le bouton retour ouvre la pause, ne quitte pas |
| `rendering/textures/vram_compression/import_etc2_astc` | `true` | **obligatoire** pour exporter un APK Android |

Côté code :

- `AudioManager` vibre via `Input.vibrate_handheld()` uniquement sur mobile
  (`OS.has_feature("mobile")`).
- `GameManager` met le jeu en pause quand l'appli perd le focus
  (`NOTIFICATION_WM_WINDOW_FOCUS_OUT`) et gère le bouton retour Android.
- `GameManager` sauvegarde dans `user://shitty_games_save.cfg` (chemin privé
  de l'appli, conservé entre les sessions).

## 2. Tester sur un téléphone Android

Testé sur un **realme 14 Pro+ 5G** (Adreno 810) et un **Pixel 7** (Android 17) :
APK debug signé, installation USB **et Wi-Fi**, lancement OK. Sur le Pixel 7,
les 4 mini-jeux + le mode Marathon ont été vérifiés en réel.

1. Installer **Android Studio**, le SDK Android et un JDK 17+ (un JDK 21
   fonctionne aussi).
2. Dans Godot : `Éditeur > Paramètres de l'éditeur > Export > Android` →
   renseigner le chemin du SDK Android et du JDK.
3. `Projet > Exporter…` → le preset **Android** est déjà dans
   `export_presets.cfg`. Sinon, le recréer (le format des presets change
   parfois d'une version de Godot à l'autre).
4. Brancher le téléphone en USB, activer le **débogage USB** (Options pour les
   développeurs), accepter le popup « Autoriser le débogage USB ».
5. Vérifier la détection :
   ```powershell
   adb devices
   # a9b2aa36        device
   ```
6. Exporter puis installer :
   ```powershell
   godot --headless --path . --export-debug Android build/android/shitty_games.apk
   adb install -r build/android/shitty_games.apk
   adb shell am start -n org.shittygames.game/com.godot.game.GodotAppLauncher
   adb logcat -s godot:V
   ```
7. Pour le débogage à distance : `Débogage > Déployer avec le débogage à distance`.

> Le preset utilise le template Android précompilé (`gradle_build/use_gradle_build=false`).
> La keystore debug est générée automatiquement dans
> `%APPDATA%\Godot\keystores\debug.keystore`.
> Si vous avez besoin de plugins, passez en build Gradle et configurez la keystore
> dans les options du preset.

## 3. Règles tactiles à respecter pour un mini-jeu

- **Tout doit être jouable au doigt** : boutons `Button` / zones
  `Control` d'au moins **64 px de haut** (à l'échelle 720 de large).
- Pas d'information uniquement au survol (`mouse_entered`) : sur mobile il
  n'y a pas de survol.
- Pas de mécanique clavier obligatoire (les raccourcis sont un bonus desktop).
- Pour les gestes (glisser, pincer), utiliser `InputEventScreenTouch` et
  `InputEventScreenDrag` — pas `InputEventMouseMotion` :
  ```gdscript
  func _unhandled_input(event: InputEvent) -> void:
      if event is InputEventScreenDrag:
          _move_paddle(event.relative.x)
  ```
- Éviter les zones cliquables sous la barre de gestes Android : laisser
  ~40 px de marge en bas, ou passer par `DisplayServer.get_display_safe_area()`.
- Toujours tester avec une seule main (pouce) sur un écran de 6 pouces.

## 4. Performance sur téléphones modestes

- Rester en **GL Compatibility** et garder `msaa_2d = 0`.
- Préférer `CPUParticles2D` (beaucoup) à `GPUParticles2D` (quelques-uns) :
  c'est moins joli mais bien plus compatible.
- Dessiner les formes en `_draw()` / `Polygon2D` / `ColorRect` plutôt que de
  charger des textures : zéro temps de chargement, zéro VRAM.
- Limiter les `Tween` actifs simultanément (les tweens de boucle du menu sont
  volontairement peu nombreux).
- Les sons sont synthétisés **une seule fois** puis mis en cache
  (`AudioManager._cache`), pas de décodage à chaque hit.
- Pour profiler : `Débogage > Profileur` + moniteur `FPS` / `Frame Time` avec
  le déploiement à distance.

## 5. ADB sans fil (Wi-Fi)

Testé sur Pixel 7 (Android 17) avec le PC en Ethernet et le téléphone en Wi-Fi
(sous-réseaux différents mais reliés par le routeur : `ping` OK).

1. **Une fois en USB**, activer le port ADB TCP :
   ```powershell
   adb tcpip 5555
   ```
2. Lire l'IP Wi-Fi du téléphone :
   ```powershell
   adb shell ip -4 addr show wlan0
   # inet 192.168.1.87/24 ...
   ```
3. Connecter le PC au téléphone :
   ```powershell
   adb connect 192.168.1.87:5555
   adb devices
   # 192.168.1.87:5555      device
   ```
4. Utiliser ce numéro de série pour toutes les commandes :
   ```powershell
   adb -s 192.168.1.87:5555 shell echo WIFI_OK
   adb -s 192.168.1.87:5555 install -r build/android/shitty_games.apk
   ```

Un wrapper est fourni :

```powershell
tools\adb_wifi.bat                  # connecte 192.168.1.87:5555
tools\adb_wifi.bat 192.168.1.50     # autre IP
tools\adb_wifi.bat install          # installe l'APK
tools\adb_wifi.bat shell getprop ro.product.model
```

Notes :

- L'IP peut changer : la relire à l'étape 2, ou utiliser le **débogage sans fil**
  Android 11+ (`Options développeur > Débogage sans fil > Associer l'appareil`).
- Après un **redémarrage du téléphone**, le mode TCP est perdu : rebrancher une
  fois en USB et refaire `adb tcpip 5555` (ou réassocier le débogage sans fil).
- `adb disconnect` coupe la connexion Wi-Fi ; `adb usb` repasse en USB.
- À n'utiliser que sur un réseau Wi-Fi de confiance.

---

## 6. Checklist avant de publier

- [ ] Tester sur un écran 16:9 **et** 20:9 (les marges `expand` changent).
- [ ] Vérifier les safe areas (encoche, barre de gestes).
- [ ] Vérifier les couleurs en plein soleil (contraste des textes).
- [ ] Vérifier que l'audio coupe quand l'appli passe en arrière-plan.
- [ ] Vérifier la pause automatique (appel entrant) pendant un mini-jeu.
- [ ] Tester un appareil low-end : 60 FPS stables, pas de chauffe.
- [ ] Signer le build (`package/signed=true` + keystore).
- [ ] Mettre à jour `version/code` et `version/name` à chaque release.

