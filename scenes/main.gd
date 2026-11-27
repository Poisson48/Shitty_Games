extends Control
## ============================================================================
##  Main — scène racine du jeu (fond dégradé + démarrage du GameManager).
## ============================================================================
##  Cette scène reste chargée en permanence : le SceneManager empile le menu
##  et les mini-jeux dans sa propre CanvasLayer, au-dessus de ce fond.
## ============================================================================

func _ready() -> void:
	GameManager.boot()
