extends Node
## ============================================================================
##  AudioManager — le "juice" sonore de Shitty Games.
## ============================================================================
##
##  Aucun fichier audio externe : chaque son ET chaque musique est un petit
##  synthétiseur procédural (sinus / carré / scie / bruit) rendu en
##  AudioStreamWAV au premier usage puis mis en cache. Le projet reste donc
##  100 % open source et sans dépendance d'assets.
##
##  Musique : 5 boucles chiptune de 8 mesures (menu, goose_army, fake_choice,
##  cat_sort), générées puis bouclées sans couture. Un fichier .ogg du même nom
##  dans res://assets/audio/ peut remplacer une piste procédurale.
##
##  Utilisation :
##      SignalBus.sfx_requested.emit(&"hit", 0.1)
##      AudioManager.play_sfx(&"coin")
##      AudioManager.play_music(&"menu")
##      AudioManager.set_music_ducked(true)   # pendant une pause
##
##  Sons disponibles : click, pop, spawn, hit, boom, dino, coin, win, lose,
##  whoosh, star, error.
## ============================================================================

const SAMPLE_RATE := 22050
const VOICE_COUNT := 14
const MUSIC_DIR := "res://assets/audio"
const AUDIO_SETTINGS_PATH := "user://audio_settings.cfg"

const MUSIC_DB := -13.0
const MUSIC_DUCK_DB := -24.0
const MUSIC_FADE_IN := 0.65
const MUSIC_FADE_TIME := 0.25

## Boucles chiptune procédurales (aucun fichier externe). Chaque piste est un
## petit morceau de 8 mesures : accords, basse, arpège, mélodie et batterie.
## Les accords sont des triades MIDI (C4 = 60), la basse est transposée par
## "bass_shift", les mélodies utilisent les notes de l'accord.
const MUSIC_TRACKS := {
	&"menu": {
		"bpm": 126.0, "bars": 8,
		"chords": [
			[60, 64, 67], [55, 59, 62], [57, 60, 64], [53, 57, 60],
			[60, 64, 67], [55, 59, 62], [53, 57, 60], [55, 59, 62],
		],
		"lead_wave": "square", "lead_volume": 0.10, "lead_octave": 12,
		"bass_wave": "triangle", "bass_volume": 0.20, "bass_shift": -12,
		"bass_style": "sustain",
		"arp_wave": "square", "arp_volume": 0.06, "arp_octave": 12, "arp_length": 2,
		"arp_steps": [0, 2, 4, 6, 8, 10, 12, 14],
		"arp_indices": [0, 1, 2, 1, 2, 0, 1, 2],
		"drums": "light",
		"lead_patterns": [
			[[0, 2, 3], [6, 1, 2], [8, 2, 2], [12, 1, 3]],
			[[0, 0, 3], [4, 1, 2], [8, 2, 3], [14, 1, 2]],
			[[0, 1, 2], [2, 2, 2], [6, 0, 4], [10, 1, 2], [12, 2, 3]],
			[[0, 2, 3], [8, 1, 2], [10, 2, 2], [12, 0, 4]],
		],
	},
	&"goose_army": {
		"bpm": 148.0, "bars": 8,
		"chords": [
			[57, 60, 64], [53, 57, 60], [60, 64, 67], [55, 59, 62],
			[57, 60, 64], [53, 57, 60], [55, 59, 62], [52, 56, 59],
		],
		"lead_wave": "square", "lead_volume": 0.11, "lead_octave": 12,
		"bass_wave": "triangle", "bass_volume": 0.22, "bass_shift": -12,
		"bass_style": "march",
		"arp_wave": "square", "arp_volume": 0.035, "arp_octave": 12, "arp_length": 1,
		"arp_steps": [0, 2, 4, 6, 8, 10, 12, 14],
		"arp_indices": [0, 0, 2, 2, 1, 1, 2, 0],
		"drums": "march",
		"lead_patterns": [
			[[0, 0, 2], [2, 2, 2], [4, 1, 2], [8, 2, 2], [10, 1, 2], [12, 0, 4]],
			[[0, 2, 2], [4, 0, 2], [6, 1, 2], [8, 2, 2], [12, 0, 4]],
			[[0, 1, 2], [2, 2, 2], [6, 0, 3], [8, 1, 2], [10, 2, 2], [14, 0, 2]],
			[[0, 2, 3], [4, 1, 2], [8, 0, 2], [10, 2, 2], [12, 1, 4]],
		],
	},
	&"fake_choice": {
		"bpm": 108.0, "bars": 8,
		"chords": [
			[50, 53, 57], [46, 50, 53], [43, 46, 50], [45, 49, 52],
			[50, 53, 57], [46, 50, 53], [43, 46, 50], [45, 49, 52],
		],
		"lead_wave": "square", "lead_volume": 0.08, "lead_octave": 12,
		"bass_wave": "triangle", "bass_volume": 0.19, "bass_shift": 0,
		"bass_style": "pluck",
		"arp_wave": "square", "arp_volume": 0.05, "arp_octave": 12, "arp_length": 1,
		"arp_steps": [0, 3, 6, 8, 12, 14],
		"arp_indices": [0, 1, 2, 1, 0, 2],
		"drums": "sneaky",
		"lead_patterns": [
			[[2, 0, 1], [6, 2, 1], [10, 1, 2], [14, 2, 1]],
			[[0, 1, 2], [4, 2, 1], [8, 0, 1], [12, 1, 2]],
			[[2, 2, 1], [6, 0, 1], [8, 1, 1], [14, 0, 2]],
			[[0, 0, 2], [4, 1, 1], [10, 2, 1], [12, 0, 2]],
		],
	},
	&"cat_sort": {
		"bpm": 92.0, "bars": 8,
		"chords": [
			[50, 54, 57], [47, 50, 54], [43, 47, 50], [45, 49, 52],
			[50, 54, 57], [47, 50, 54], [43, 47, 50], [45, 49, 52],
		],
		"lead_wave": "sine", "lead_volume": 0.10, "lead_octave": 24,
		"bass_wave": "triangle", "bass_volume": 0.18, "bass_shift": 0,
		"bass_style": "soft",
		"arp_wave": "sine", "arp_volume": 0.055, "arp_octave": 24, "arp_length": 2,
		"arp_steps": [0, 2, 4, 6, 8, 10, 12, 14],
		"arp_indices": [0, 1, 2, 1, 2, 1, 0, 1],
		"drums": "cozy",
		"lead_patterns": [
			[[0, 2, 3], [8, 1, 3], [12, 0, 3]],
			[[0, 0, 3], [6, 2, 2], [10, 1, 3]],
			[[2, 1, 2], [6, 2, 3], [12, 0, 3]],
			[[0, 2, 3], [8, 0, 3], [14, 1, 2]],
		],
	},
	&"crowd_run": {
		"bpm": 158.0, "bars": 8,
		"chords": [
			[60, 64, 67], [55, 59, 62], [57, 60, 64], [53, 57, 60],
			[60, 64, 67], [55, 59, 62], [57, 60, 64], [53, 57, 60],
		],
		"lead_wave": "square", "lead_volume": 0.10, "lead_octave": 12,
		"bass_wave": "triangle", "bass_volume": 0.22, "bass_shift": -12,
		"bass_style": "march",
		"arp_wave": "square", "arp_volume": 0.045, "arp_octave": 12, "arp_length": 1,
		"arp_steps": [0, 2, 4, 6, 8, 10, 12, 14],
		"arp_indices": [0, 2, 1, 2, 0, 1, 2, 0],
		"drums": "march",
		"lead_patterns": [
			[[0, 2, 2], [2, 1, 2], [4, 0, 2], [8, 2, 2], [10, 1, 2], [12, 0, 4]],
			[[0, 0, 2], [2, 2, 2], [4, 1, 2], [8, 0, 2], [10, 2, 2], [12, 1, 4]],
			[[0, 1, 2], [4, 2, 2], [6, 0, 2], [8, 1, 2], [10, 2, 2], [14, 0, 2]],
			[[0, 2, 2], [4, 0, 2], [6, 1, 2], [8, 2, 2], [12, 0, 4]],
		],
	},
}


## Recettes de synthèse. Chaque recette est un petit "preset" :
##   wave        : sine | square | saw | triangle | noise
##   freq        : fréquence de départ (Hz)
##   freq_end    : fréquence d'arrivée (glissando)
##   duration    : durée totale (s)
##   volume      : amplitude 0..1
##   noise       : dosage de bruit 0..1 (texture)
##   attack      : temps de montée (s)
##   decay_power : courbe de décroissance
##   notes       : liste de fréquences (jingle arpégé, prioritaire)
const RECIPES := {
	&"click": {
		"wave": "square", "freq": 880.0, "freq_end": 700.0, "duration": 0.05,
		"volume": 0.26, "noise": 0.06, "attack": 0.002,
	},
	&"pop": {
		"wave": "sine", "freq": 260.0, "freq_end": 920.0, "duration": 0.09,
		"volume": 0.45, "attack": 0.002, "decay_power": 1.2,
	},
	&"spawn": {
		"wave": "triangle", "freq": 420.0, "freq_end": 680.0, "duration": 0.12,
		"volume": 0.38, "noise": 0.08,
	},
	&"hit": {
		"wave": "square", "freq": 180.0, "freq_end": 70.0, "duration": 0.14,
		"volume": 0.46, "noise": 0.45,
	},
	&"boom": {
		"wave": "noise", "freq": 90.0, "freq_end": 30.0, "duration": 0.5,
		"volume": 0.65, "noise": 0.9, "attack": 0.005, "decay_power": 1.8,
	},
	&"dino": {
		"wave": "saw", "freq": 120.0, "freq_end": 45.0, "duration": 0.7,
		"volume": 0.52, "noise": 0.5, "attack": 0.02, "decay_power": 1.4,
	},
	&"coin": {
		"wave": "sine", "freq": 1180.0, "freq_end": 1700.0, "duration": 0.08,
		"volume": 0.3,
	},
	&"win": {
		"notes": [523.0, 659.0, 784.0, 1047.0], "note_duration": 0.11, "gap": 0.01,
		"wave": "triangle", "volume": 0.4,
	},
	&"lose": {
		"notes": [392.0, 330.0, 262.0, 196.0], "note_duration": 0.13, "gap": 0.02,
		"wave": "square", "volume": 0.3,
	},
	&"whoosh": {
		"wave": "noise", "freq": 600.0, "freq_end": 120.0, "duration": 0.28,
		"volume": 0.32, "noise": 0.8, "attack": 0.02, "decay_power": 1.2,
	},
	&"star": {
		"notes": [1047.0, 1319.0, 1568.0], "note_duration": 0.08, "gap": 0.005,
		"wave": "sine", "volume": 0.34,
	},
	&"error": {
		"wave": "square", "freq": 130.0, "freq_end": 110.0, "duration": 0.22,
		"volume": 0.38, "decay_power": 0.8,
	},
}

var _voices: Array[AudioStreamPlayer] = []
var _voice_index: int = 0
var _cache: Dictionary = {}
var _music: AudioStreamPlayer
var _music_cache: Dictionary = {}
var _current_music: StringName = &""
var _music_tween: Tween
var _music_ducked: bool = false
var _music_enabled: bool = true
var _sfx_enabled: bool = true
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	# L'audio doit continuer pendant les pauses (menu pause, transitions).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_setup_buses()
	_load_audio_settings()
	_apply_audio_settings()

	for i in VOICE_COUNT:
		var voice := AudioStreamPlayer.new()
		voice.name = "Voice%d" % i
		voice.bus = &"SFX"
		add_child(voice)
		_voices.append(voice)

	_music = AudioStreamPlayer.new()
	_music.name = "Music"
	_music.bus = &"Music"
	_music.volume_db = MUSIC_DB
	add_child(_music)

	SignalBus.sfx_requested.connect(_on_sfx_requested)
	SignalBus.music_requested.connect(play_music)
	SignalBus.haptic_requested.connect(_on_haptic_requested)

	# Pré-génère le thème du menu pendant l'écran de démarrage : le premier
	# changement de musique est ainsi instantané.
	if DisplayServer.get_name() != "headless":
		get_music_stream(&"menu")


# ===========================================================================
#  API PUBLIQUE
# ===========================================================================
## Joue un son procédural. pitch_variation évite l'effet "machine à écrire".
func play_sfx(sound: StringName, pitch_variation: float = 0.05, volume_db: float = 0.0) -> void:
	# En headless (CI, tests), aucun moteur audio : on ne génère rien.
	if DisplayServer.get_name() == "headless":
		return

	var stream := _get_stream(sound)
	if stream == null:
		push_warning("Son inconnu : %s" % sound)
		return

	var voice := _voices[_voice_index]
	_voice_index = (_voice_index + 1) % _voices.size()
	voice.stream = stream
	voice.pitch_scale = clampf(1.0 + _rng.randf_range(-pitch_variation, pitch_variation), 0.4, 2.2)
	voice.volume_db = volume_db
	voice.play()


## Joue une piste : d'abord les boucles chiptune procédurales (menu,
## goose_army, fake_choice, cat_sort), sinon res://assets/audio/<nom>.ogg.
## Le changement se fait pendant les fondus de scène, avec un fade-in.
func play_music(track: StringName) -> void:
	if DisplayServer.get_name() == "headless":
		return

	if track.is_empty():
		stop_music()
		return
	if track == _current_music and _music.playing:
		return

	var stream := get_music_stream(track)
	if stream == null:
		_current_music = &""
		return

	_current_music = track
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music.stop()
	_music.stream = stream
	_music.volume_db = -36.0
	_music.play()

	_music_tween = create_tween()
	_music_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_tween.tween_property(
		_music, "volume_db", MUSIC_DUCK_DB if _music_ducked else MUSIC_DB, MUSIC_FADE_IN
	)


## Récupère (et génère au premier appel) la piste demandée.
## Utilisé aussi par tests/audio_check.gd en headless.
func get_music_stream(track: StringName) -> AudioStream:
	if MUSIC_TRACKS.has(track):
		if _music_cache.has(track):
			return _music_cache[track]
		var generated := _generate_music(track)
		if generated != null:
			_music_cache[track] = generated
		return generated

	var path := "%s/%s.ogg" % [MUSIC_DIR, track]
	if not ResourceLoader.exists(path):
		return null
	var loaded := load(path)
	if loaded == null:
		return null
	if loaded is AudioStreamOggVorbis:
		(loaded as AudioStreamOggVorbis).loop = true
	if loaded is AudioStreamMP3:
		(loaded as AudioStreamMP3).loop = true
	return loaded


## Baisse la musique pendant une pause (sans la couper).
func set_music_ducked(ducked: bool) -> void:
	_music_ducked = ducked
	if not _music.playing:
		return
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_tween.tween_property(
		_music,
		"volume_db",
		MUSIC_DUCK_DB if ducked else MUSIC_DB,
		MUSIC_FADE_TIME
	)


func stop_music() -> void:
	_current_music = &""
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music.stop()
	_music.stream = null


## Piste active (lecture seule, utile pour le debug/les tests).
func get_current_music() -> StringName:
	return _current_music


func is_music_playing() -> bool:
	return _music.playing


func get_music_position() -> float:
	return _music.get_playback_position()


## Coupe toutes les voix et vide le cache (fin de partie, tests, changement de scène).
func stop_all() -> void:
	stop_music()
	for voice in _voices:
		voice.stop()
		voice.stream = null
	_cache.clear()
	_music_cache.clear()


func set_master_volume(linear: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(linear, 0.0, 1.0)))


## Active/désactive la musique (persisté dans user://audio_settings.cfg).
func set_music_enabled(enabled: bool) -> void:
	_music_enabled = enabled
	_apply_audio_settings()
	_save_audio_settings()


func is_music_enabled() -> bool:
	return _music_enabled


## Active/désactive les effets sonores.
func set_sfx_enabled(enabled: bool) -> void:
	_sfx_enabled = enabled
	_apply_audio_settings()
	_save_audio_settings()


func is_sfx_enabled() -> bool:
	return _sfx_enabled


func _apply_audio_settings() -> void:
	var music_bus := AudioServer.get_bus_index(&"Music")
	if music_bus >= 0:
		AudioServer.set_bus_mute(music_bus, not _music_enabled)
	var sfx_bus := AudioServer.get_bus_index(&"SFX")
	if sfx_bus >= 0:
		AudioServer.set_bus_mute(sfx_bus, not _sfx_enabled)


func _load_audio_settings() -> void:
	var config := ConfigFile.new()
	if config.load(AUDIO_SETTINGS_PATH) != OK:
		return
	_music_enabled = bool(config.get_value("audio", "music_enabled", true))
	_sfx_enabled = bool(config.get_value("audio", "sfx_enabled", true))


func _save_audio_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "music_enabled", _music_enabled)
	config.set_value("audio", "sfx_enabled", _sfx_enabled)
	config.save(AUDIO_SETTINGS_PATH)


func set_muted(muted: bool) -> void:
	AudioServer.set_bus_mute(0, muted)


func is_muted() -> bool:
	return AudioServer.is_bus_mute(0)


## Pré-génère tous les sons (évite un micro-freeze au premier hit).
func warm_up() -> void:
	for sound in RECIPES.keys():
		_get_stream(sound)


func _exit_tree() -> void:
	# Coupe les voix et vide le cache pour partir proprement (tests headless).
	stop_all()


# ===========================================================================
#  INTERNE — ROUTAGE
# ===========================================================================
func _on_sfx_requested(sound: StringName, pitch_variation: float) -> void:
	play_sfx(sound, pitch_variation)


func _on_haptic_requested(duration_ms: int) -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(duration_ms)


func _setup_buses() -> void:
	if AudioServer.get_bus_index(&"SFX") == -1:
		var sfx_index := AudioServer.bus_count
		AudioServer.add_bus(sfx_index)
		AudioServer.set_bus_name(sfx_index, &"SFX")
		AudioServer.set_bus_send(sfx_index, &"Master")
	if AudioServer.get_bus_index(&"Music") == -1:
		var music_index := AudioServer.bus_count
		AudioServer.add_bus(music_index)
		AudioServer.set_bus_name(music_index, &"Music")
		AudioServer.set_bus_send(music_index, &"Master")


# ===========================================================================
#  INTERNE — SYNTHÈSE
# ===========================================================================
func _get_stream(sound: StringName) -> AudioStreamWAV:
	if _cache.has(sound):
		return _cache[sound]
	if not RECIPES.has(sound):
		return null

	var recipe: Dictionary = RECIPES[sound]
	var samples: PackedFloat32Array
	if recipe.has("notes"):
		samples = _render_notes(recipe)
	else:
		samples = _render_tone(recipe)

	var stream := _encode(samples)
	_cache[sound] = stream
	return stream


func _encode(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var value := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		if value < 0:
			value += 65536
		data[i * 2] = value & 0xFF
		data[i * 2 + 1] = (value >> 8) & 0xFF

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	return stream


func _render_tone(recipe: Dictionary) -> PackedFloat32Array:
	var duration: float = maxf(0.02, float(recipe.get("duration", 0.1)))
	var sample_count := int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)

	var phase := 0.0
	var noise_state := 0.0
	var start_freq: float = float(recipe.get("freq", 440.0))
	var end_freq: float = float(recipe.get("freq_end", start_freq))
	var attack: float = maxf(0.0005, float(recipe.get("attack", 0.004)))
	var decay_power: float = float(recipe.get("decay_power", 1.6))
	var noise_mix: float = float(recipe.get("noise", 0.0))
	var volume: float = float(recipe.get("volume", 0.5))
	var wave: String = String(recipe.get("wave", "sine"))

	for i in sample_count:
		var t := float(i) / SAMPLE_RATE
		var k := t / duration
		var frequency: float = lerpf(start_freq, end_freq, k)
		phase = fmod(phase + TAU * frequency / SAMPLE_RATE, TAU)

		var sample := 0.0
		match wave:
			"sine":
				sample = sin(phase)
			"square":
				sample = 1.0 if sin(phase) >= 0.0 else -1.0
			"saw":
				sample = 2.0 * (phase / TAU) - 1.0
			"triangle":
				sample = 4.0 * absf(phase / TAU - 0.5) - 1.0
			"noise":
				sample = _rng.randf_range(-1.0, 1.0)

		if noise_mix > 0.0:
			noise_state = lerpf(noise_state, _rng.randf_range(-1.0, 1.0), 0.22)
			sample = lerpf(sample, noise_state, noise_mix)

		# Enveloppe : attaque linéaire puis décroissance.
		var envelope := 1.0
		if t < attack:
			envelope = t / attack
		else:
			var norm := (t - attack) / maxf(0.001, duration - attack)
			envelope = pow(maxf(0.0, 1.0 - norm), decay_power)

		# Petit fade final pour éviter le "clic" de fin de buffer.
		if t > duration - 0.006:
			envelope *= (duration - t) / 0.006

		samples[i] = sample * envelope * volume

	return samples


func _render_notes(recipe: Dictionary) -> PackedFloat32Array:
	var notes: Array = recipe.get("notes", [])
	var note_duration: float = float(recipe.get("note_duration", 0.09))
	var gap: float = float(recipe.get("gap", 0.012))
	var output := PackedFloat32Array()

	for i in notes.size():
		var tone_recipe := {
			"wave": String(recipe.get("wave", "triangle")),
			"freq": float(notes[i]),
			"freq_end": float(notes[i]),
			"duration": note_duration,
			"volume": float(recipe.get("volume", 0.4)),
			"attack": 0.003,
			"decay_power": 1.1,
		}
		output.append_array(_render_tone(tone_recipe))
		if gap > 0.0 and i < notes.size() - 1:
			var silence := PackedFloat32Array()
			silence.resize(int(gap * SAMPLE_RATE))
			output.append_array(silence)

	return output


# ===========================================================================
#  INTERNE — MUSIQUE PROCÉDURALE
# ===========================================================================
## Construit une boucle chiptune complète à partir d'une recette MUSIC_TRACKS.
## Retourne null si la piste est inconnue.
func _generate_music(track: StringName) -> AudioStreamWAV:
	var cfg: Dictionary = MUSIC_TRACKS.get(track, {})
	if cfg.is_empty():
		return null

	var bpm := float(cfg["bpm"])
	var bars := int(cfg["bars"])
	var step_seconds := 60.0 / bpm / 4.0
	var step_samples := maxi(1, int(step_seconds * SAMPLE_RATE))
	var total: int = step_samples * 16 * bars
	var buffer := PackedFloat32Array()
	buffer.resize(total)

	var chords: Array = cfg["chords"]
	var arp_steps: Array = cfg.get("arp_steps", [])
	var arp_indices: Array = cfg.get("arp_indices", [])
	var lead_patterns: Array = cfg.get("lead_patterns", [])
	var bass_style := String(cfg.get("bass_style", "sustain"))
	var bass_shift := int(cfg.get("bass_shift", -12))
	var drums := String(cfg.get("drums", "light"))
	var bass_wave := String(cfg.get("bass_wave", "triangle"))
	var bass_volume := float(cfg.get("bass_volume", 0.2))
	var arp_wave := String(cfg.get("arp_wave", "square"))
	var arp_volume := float(cfg.get("arp_volume", 0.06))
	var arp_octave := int(cfg.get("arp_octave", 12))
	var arp_length := maxi(1, int(cfg.get("arp_length", 2)))
	var lead_wave := String(cfg.get("lead_wave", "square"))
	var lead_volume := float(cfg.get("lead_volume", 0.1))
	var lead_octave := int(cfg.get("lead_octave", 12))

	for bar in bars:
		var chord: Array = chords[bar % chords.size()]
		var bar_step: int = bar * 16
		var root: int = int(chord[0])
		var root_midi: int = root + bass_shift
		var fifth_midi: int = root + 7 + bass_shift

		# --- Basse ---
		match bass_style:
			"march":
				_music_add_note(buffer, root_midi, bar_step + 0, 3, bass_wave, bass_volume, step_samples, total, 1.1)
				_music_add_note(buffer, fifth_midi, bar_step + 4, 3, bass_wave, bass_volume, step_samples, total, 1.1)
				_music_add_note(buffer, root_midi, bar_step + 8, 3, bass_wave, bass_volume, step_samples, total, 1.1)
				_music_add_note(buffer, fifth_midi, bar_step + 12, 3, bass_wave, bass_volume, step_samples, total, 1.1)
			"pluck":
				_music_add_note(buffer, root_midi, bar_step + 0, 3, bass_wave, bass_volume, step_samples, total, 2.0)
				_music_add_note(buffer, fifth_midi, bar_step + 4, 2, bass_wave, bass_volume, step_samples, total, 2.0)
				_music_add_note(buffer, root_midi, bar_step + 8, 3, bass_wave, bass_volume, step_samples, total, 2.0)
				_music_add_note(buffer, fifth_midi, bar_step + 12, 2, bass_wave, bass_volume, step_samples, total, 2.0)
			"soft":
				_music_add_note(buffer, root_midi, bar_step + 0, 8, bass_wave, bass_volume, step_samples, total, 0.7)
				_music_add_note(buffer, fifth_midi, bar_step + 8, 8, bass_wave, bass_volume * 0.8, step_samples, total, 0.7)
			_:
				_music_add_note(buffer, root_midi, bar_step + 0, 7, bass_wave, bass_volume, step_samples, total, 0.9)
				_music_add_note(buffer, root_midi, bar_step + 8, 7, bass_wave, bass_volume, step_samples, total, 0.9)

		# --- Arpège ---
		for k in arp_steps.size():
			var arp_step: int = int(arp_steps[k])
			var arp_index: int = int(arp_indices[k % arp_indices.size()])
			var arp_midi: int = int(chord[arp_index % chord.size()]) + arp_octave
			_music_add_note(
				buffer, arp_midi, bar_step + arp_step, arp_length,
				arp_wave, arp_volume, step_samples, total, 2.2
			)

		# --- Mélodie ---
		if not lead_patterns.is_empty():
			var pattern: Array = lead_patterns[bar % lead_patterns.size()]
			for event in pattern:
				var lead_step: int = int(event[0])
				var lead_index: int = int(event[1])
				var lead_midi: int = int(chord[lead_index % chord.size()]) + lead_octave
				var lead_length: int = int(event[2])
				_music_add_note(
					buffer, lead_midi, bar_step + lead_step, lead_length,
					lead_wave, lead_volume, step_samples, total, 1.0
				)

		# --- Batterie ---
		_music_drums(buffer, drums, bar_step, step_samples, total, bar)

	# Normalisation pour éviter la saturation (et garder de la marge).
	var peak := 0.0001
	for sample in buffer:
		peak = maxf(peak, absf(sample))
	var gain := 0.72 / peak
	for i in buffer.size():
		buffer[i] *= gain

	# Fondu de 12 ms aux extrémités : la boucle repart sans "clic".
	var edge := mini(int(0.012 * SAMPLE_RATE), total / 4)
	for i in edge:
		var edge_gain := float(i) / float(maxi(1, edge))
		buffer[i] *= edge_gain
		buffer[total - 1 - i] *= edge_gain

	return _make_loop_stream(buffer)


func _make_loop_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var stream := _encode(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = samples.size()
	return stream


func _music_add_note(
	buffer: PackedFloat32Array,
	midi: int,
	step: int,
	length_steps: int,
	wave: String,
	volume: float,
	step_samples: int,
	total: int,
	decay_power: float = 1.3
) -> void:
	if volume <= 0.0:
		return
	var frequency := 440.0 * pow(2.0, (float(midi) - 69.0) / 12.0)
	var duration := maxf(0.03, float(length_steps) * float(step_samples) / float(SAMPLE_RATE))
	var tone := _render_tone({
		"wave": wave,
		"freq": frequency,
		"freq_end": frequency,
		"duration": duration,
		"volume": volume,
		"attack": 0.004,
		"decay_power": decay_power,
	})
	_mix_into(buffer, tone, step * step_samples, total)


func _mix_into(
	buffer: PackedFloat32Array,
	source: PackedFloat32Array,
	offset: int,
	total: int
) -> void:
	if total <= 0:
		return
	offset = posmod(offset, total)
	var first := mini(source.size(), total - offset)
	for i in first:
		buffer[offset + i] = clampf(buffer[offset + i] + source[i], -1.0, 1.0)
	var remaining := source.size() - first
	for i in remaining:
		buffer[i] = clampf(buffer[i] + source[first + i], -1.0, 1.0)


func _music_drums(
	buffer: PackedFloat32Array,
	style: String,
	bar_step: int,
	step_samples: int,
	total: int,
	bar: int
) -> void:
	var kicks: Array = []
	var snares: Array = []
	var hats: Array = []
	var rims: Array = []

	match style:
		"march":
			kicks = [0, 4, 8, 12]
			snares = [4, 12]
			hats = [2, 6, 10, 14]
		"sneaky":
			kicks = [0, 8]
			hats = [2, 6, 10, 14]
			rims = [4, 12]
		"cozy":
			kicks = [0, 8]
			hats = [0, 4, 8, 12]
		_:
			kicks = [0, 8]
			snares = [4, 12]
			hats = [2, 6, 10, 14]

	for s in kicks:
		_music_add_drum(buffer, "kick", bar_step + int(s), step_samples, total)
	for s in snares:
		_music_add_drum(buffer, "snare", bar_step + int(s), step_samples, total)
	for s in hats:
		var volume_scale := 0.85 if int(s) % 4 == 0 else 1.0
		_music_add_drum(buffer, "hat", bar_step + int(s), step_samples, total, volume_scale)
	for s in rims:
		_music_add_drum(buffer, "rim", bar_step + int(s), step_samples, total)

	# Petit fill de fin de boucle pour relancer le morceau.
	if style == "march" and bar % 4 == 3:
		_music_add_drum(buffer, "snare", bar_step + 14, step_samples, total)
		_music_add_drum(buffer, "snare", bar_step + 15, step_samples, total, 0.7)


func _music_add_drum(
	buffer: PackedFloat32Array,
	kind: String,
	step: int,
	step_samples: int,
	total: int,
	volume_scale: float = 1.0
) -> void:
	var recipe := {}
	match kind:
		"kick":
			recipe = {
				"wave": "sine", "freq": 115.0, "freq_end": 42.0,
				"duration": 0.16, "volume": 0.42, "attack": 0.002, "decay_power": 1.6,
			}
		"snare":
			recipe = {
				"wave": "noise", "freq": 200.0, "freq_end": 180.0,
				"duration": 0.09, "volume": 0.16, "noise": 0.9,
				"attack": 0.001, "decay_power": 2.2,
			}
		"hat":
			recipe = {
				"wave": "noise", "duration": 0.035, "volume": 0.055, "noise": 0.95,
				"attack": 0.001, "decay_power": 2.5,
			}
		"rim":
			recipe = {
				"wave": "noise", "duration": 0.05, "volume": 0.1, "noise": 0.8,
				"attack": 0.001, "decay_power": 2.0,
			}

	recipe["volume"] = float(recipe.get("volume", 0.1)) * volume_scale
	var tone := _render_tone(recipe)
	_mix_into(buffer, tone, step * step_samples, total)
