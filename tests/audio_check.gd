extends Node
## ============================================================================
##  Audio check — vérifie la génération des 5 boucles musicales procédurales.
## ============================================================================
##  Lancement (headless, sans carte son) :
##      godot --headless --path . res://tests/audio_check.tscn
##
##  Vérifie : piste générée, durée correcte, non silencieuse, bouclage propre.
## ============================================================================

const TRACKS: Array[StringName] = [&"menu", &"goose_army", &"fake_choice", &"cat_sort", &"crowd_run"]

var _failures: Array[String] = []


func _ready() -> void:
	print("[AUDIO] Vérification des boucles musicales procédurales…")
	for track in TRACKS:
		var started := Time.get_ticks_msec()
		var stream := AudioManager.get_music_stream(track)
		var elapsed := Time.get_ticks_msec() - started

		if stream == null:
			_fail(track, "piste nulle")
			continue
		if stream is not AudioStreamWAV:
			_fail(track, "type inattendu (%s)" % stream.get_class())
			continue

		var wav := stream as AudioStreamWAV
		var frames := wav.data.size() / 2
		var duration := float(frames) / float(wav.mix_rate) if wav.mix_rate > 0 else 0.0
		var peak := _peak_of(wav.data)
		print("[AUDIO] %s — %.1f s, peak=%d, génération=%d ms, loop=%d..%d (%s)" % [
			track, duration, peak, elapsed,
			wav.loop_begin, wav.loop_end, _loop_name(wav.loop_mode),
		])

		if frames < int(wav.mix_rate * 8.0):
			_fail(track, "boucle trop courte (%.1f s)" % duration)
		if peak < 6000:
			_fail(track, "piste quasi silencieuse (peak=%d)" % peak)
		if wav.loop_mode != AudioStreamWAV.LOOP_FORWARD:
			_fail(track, "loop_mode != LOOP_FORWARD")
		if wav.loop_begin != 0 or wav.loop_end != frames:
			_fail(track, "points de boucle incorrects (%d..%d au lieu de 0..%d)" % [
				wav.loop_begin, wav.loop_end, frames
			])

	if _failures.is_empty():
		print("[AUDIO] OK — %d piste(s) musicale(s) valide(s)" % TRACKS.size())
		get_tree().quit(0)
	else:
		print("[AUDIO] ÉCHEC — %d problème(s) :" % _failures.size())
		for failure in _failures:
			print("[AUDIO]   - " + failure)
		get_tree().quit(1)


func _peak_of(data: PackedByteArray) -> int:
	var peak := 0
	var i := 0
	while i + 1 < data.size():
		var value := int(data[i]) | (int(data[i + 1]) << 8)
		if value >= 32768:
			value -= 65536
		peak = maxi(peak, absi(value))
		i += 2
	return peak


func _loop_name(mode: int) -> String:
	match mode:
		AudioStreamWAV.LOOP_FORWARD:
			return "forward"
		AudioStreamWAV.LOOP_PINGPONG:
			return "pingpong"
		AudioStreamWAV.LOOP_BACKWARD:
			return "backward"
		_:
			return "disabled"


func _fail(track: StringName, message: String) -> void:
	_failures.append("%s : %s" % [track, message])
	print("[AUDIO] ÉCHEC %s — %s" % [track, message])
