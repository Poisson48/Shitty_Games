class_name CatSnowView
extends Control
## ============================================================================
##  CatSnowView — la neige qui tombe devant les chats (et la poussière du grenier).
## ============================================================================
##  Volontairement simple et sans particules GPU : une soixantaine de flocons
##  dessinés à la main. C'est plus lisible qu'un CPUParticles2D sans texture
##  (qui rend des carrés) et ça se contrôle au pixel près.
##
##  Deux ambiances :
##    - hiver  : flocons blancs qui tombent,
##    - grenier : poussière tiède qui flotte lentement (niveau 4).
##
##  Une seule méthode de jeu : tick(delta). Le mini-jeu l'appelle depuis son
##  hook _on_tick(), donc l'ambiance s'arrête proprement avec la partie.
## ============================================================================

const FLAKE_COUNT := 58

## x, y, rayon, vitesse de chute, phase de balancement.
var _flakes: Array[Vector4] = []
var _time: float = 0.0
var _warm: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	resized.connect(_rebuild)
	_rebuild()


## Ambiance "poussière de grenier" (niveau 4) ou neige d'hiver.
func set_warm_theme(value: bool) -> void:
	if _warm == value:
		return
	_warm = value
	_rebuild()


## Avance la neige d'un pas de temps (appelé par le mini-jeu).
func tick(delta: float) -> void:
	if _flakes.is_empty():
		_rebuild()
	_time += delta
	var area := size
	if area.x < 40.0 or area.y < 80.0:
		return

	for i in _flakes.size():
		var flake := _flakes[i]
		flake.y += flake.w * delta
		flake.x += sin(_time * 1.4 + flake.z * 7.0) * 18.0 * delta
		if flake.y > area.y + 12.0:
			flake.y = -12.0
			flake.x = _rng.randf_range(0.0, area.x)
		if flake.x < -12.0:
			flake.x = area.x + 10.0
		elif flake.x > area.x + 12.0:
			flake.x = -10.0
		_flakes[i] = flake

	queue_redraw()


func _rebuild() -> void:
	_flakes.clear()
	var area := size
	if area.x < 40.0 or area.y < 80.0:
		return
	for i in FLAKE_COUNT:
		if _warm:
			# Poussière : plus petite, plus lente, plus flottante.
			_flakes.append(Vector4(
				_rng.randf_range(0.0, area.x),
				_rng.randf_range(0.0, area.y),
				_rng.randf_range(0.6, 1.8),
				_rng.randf_range(8.0, 30.0)
			))
		else:
			_flakes.append(Vector4(
				_rng.randf_range(0.0, area.x),
				_rng.randf_range(0.0, area.y),
				_rng.randf_range(1.0, 3.2),
				_rng.randf_range(24.0, 86.0)
			))
	queue_redraw()


func _draw() -> void:
	for flake in _flakes:
		if _warm:
			draw_circle(
				Vector2(flake.x, flake.y),
				flake.z,
				Color(1.0, 0.86, 0.60, 0.16 + flake.z * 0.10)
			)
		else:
			draw_circle(
				Vector2(flake.x, flake.y),
				flake.z,
				Color(1.0, 1.0, 1.0, 0.45 + flake.z * 0.16)
			)
