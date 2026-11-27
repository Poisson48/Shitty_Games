# 5 astuces de "juice" (Godot 4) — rendre un mauvais jeu délicieux

Le principe : le jeu est volontairement nul, **le ressenti ne doit pas l'être**.
Tout ce qui suit est déjà implémenté dans le projet, servez-vous en.

---

## 1. Squash & stretch : chaque apparition est un petit événement

Un `Tween` avec `TRANS_BACK` + `EASE_OUT` donne l'impression que l'objet
"dépasse" puis se pose. C'est 3 lignes et ça transforme un `Label` statique en
animation de cartoon. Toujours définir `pivot_offset` sur un `Control`, sinon
l'objet grossit depuis son coin haut-gauche.

```gdscript
func pop(node: CanvasItem, duration: float = 0.28) -> void:
    node.scale = Vector2(0.4, 0.4)
    if node is Control:
        node.pivot_offset = (node as Control).size * 0.5
    var tween := create_tween()
    tween.tween_property(node, "scale", Vector2.ONE, duration) \
        .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
```

Dans le projet : `MinigameBase.pop()`, utilisé par les cartes du mini-jeu
"Faux Choix" et les boutons du menu. Pour un bouton, faire un pop au `pressed`
**et** un léger `scale = 0.96` au `button_down` / retour à 1.0 au `button_up`.

> Règle d'or : une seule animation "spectaculaire" par action. Si tout rebondit,
> plus rien ne rebondit.

---

## 2. Screen shake court, décroissant, et pas dans tous les sens

Le shake doit **s'atténuer** (falloff) et durer 0.2–0.4 s maximum. Un shake
constant donne la nausée et casse la lisibilité. On tweente la position d'un
nœud racine plein écran (ou d'une `Camera2D`) avec des offsets aléatoires
décroissants, puis on revient au repos exact.

```gdscript
func shake(strength: float = 14.0, duration: float = 0.35) -> void:
    if _shake_tween and _shake_tween.is_valid():
        _shake_tween.kill()
    _shake_tween = create_tween()
    var steps := maxi(3, int(duration / 0.03))
    for i in steps:
        var falloff := 1.0 - float(i) / float(steps)
        var offset := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * falloff
        _shake_tween.tween_property(self, "position", _rest_position + offset, duration / steps)
    _shake_tween.tween_property(self, "position", _rest_position, 0.06)
```

Dans le projet : `MinigameBase.shake()` (appelé par le dinosaure, l'explosion
du trésor et les dégâts). Amplitude conseillée : 6–10 px pour un petit impact,
16–24 px pour un "MÉGA BORDEL". Prévoir une option d'accessibilité pour le
désactiver (les joueurs sensibles au mouvement vous remercieront).

---

## 3. Hit-stop : 50 ms de freeze qui donnent du poids à l'impact

Quand une oie explose un ennemi, figer le temps une fraction de seconde
(`Engine.time_scale = 0.04`) rend le coup "lourd". Il faut un timer qui
**ignore le time scale**, sinon il ne se déclenche jamais.

```gdscript
func hit_stop(duration: float = 0.055, frozen_time_scale: float = 0.04) -> void:
    Engine.time_scale = frozen_time_scale
    # process_always = true, process_in_physics = false, ignore_time_scale = true
    await get_tree().create_timer(duration, true, false, true).timeout
    Engine.time_scale = 1.0
```

Dans le projet : `MinigameBase.hit_stop()`. À combiner avec un **flash blanc**
(`ColorRect` plein écran, `modulate.a` 0 → 0.8 → 0 en 0.1 s) et un son grave.
Ne jamais dépasser ~0.08 s : au-delà, on croit que le jeu a planté.

---

## 4. Particules one-shot + chiffres qui mentent

Deux couches suffisent pour un impact satisfaisant :

1. `CPUParticles2D` en `one_shot`, `explosiveness = 0.95`, gravité vers le bas,
   auto-`queue_free` sur le signal `finished` (pas de pool nécessaire pour un
   prototype).
2. Un `Label` flottant (+10, "WOUF", "MÉGA BORDEL") qui monte, grossit puis
   s'efface, avec un contour épais pour rester lisible sur le fond.

```gdscript
burst(enemy_position, Color.ORANGE, 14, 260.0)
float_text("+10", enemy_position, Color.YELLOW, 34)
```

Dans le projet : `MinigameBase.burst()` et `float_text()`. L'astuce de parodie :
afficher des chiffres absurdes ("+9999", "COMBO x∞") même quand il ne se passe
rien — c'est exactement ce que font les pubs. Un `Tween` sur le `scale` du label
avec un `delay` aléatoire de 0–80 ms évite l'effet "tampon".

---

## 5. Audio procédural + micro-variations : le son fait 50 % du juice

Un même son rejoué 20 fois à l'identique devient une agression. Trois réflexes :

- **Pitch jitter** de ±5 % à chaque lecture (`pitch_scale = 1.0 ± randf()`).
- **Pool de voix** (14 `AudioStreamPlayer` en round-robin) pour superposer
  impacts, clics et jingles sans couper le son précédent.
- **Layer** : un "click" sec + un "pop" plus grave sur la même action, et une
  vibration courte sur mobile (`Input.vibrate_handheld(35)`).

Dans le projet, tout est synthétisé : une recette = une petite enveloppe + une
forme d'onde, rendue en `AudioStreamWAV` une seule fois puis mise en cache.

```gdscript
const RECIPES := {
    &"hit": {"wave": "square", "freq": 180.0, "freq_end": 70.0,
             "duration": 0.14, "volume": 0.46, "noise": 0.45},
}

AudioManager.play_sfx(&"hit", 0.12)  # 12 % de variation de pitch
SignalBus.sfx_requested.emit(&"coin", 0.05)
```

Bonus mobile : `AudioServer.set_bus_volume_db()` pour un slider de volume, et
couper la musique quand l'appli passe en arrière-plan.

---

## Bonus : l'anticipation (le "windup")

Le juice ne se joue pas seulement à l'impact : **prévenir** rend l'impact plus
fort. Avant le dinosaure, 0.35 s de tremblement + un son qui monte + le bouton
qui pulse. Avant l'explosion du trésor, un flash sur le coffre et un temps
d'arrêt. C'est le principe du cartoon : on voit venir, donc on savoure.

Et la règle finale : **le feedback ne doit jamais bloquer le gameplay**. Une
animation de 0.9 s, c'est bien pour une fin de mini-jeu ; 0.9 s sur chaque
click, c'est un jeu injouable.
