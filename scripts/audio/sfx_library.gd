class_name SfxLibrary
extends Node

## Procedural WAV synthesizer for all game SFX, AI vocal grunts, and dynamic industrial pulse.

const SAMPLE_RATE := 22050

var _streams: Dictionary = {}
var _music_player: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_build_all_sfx()
	_setup_music()


func _build_all_sfx() -> void:
	_streams["clack"] = _gen_tone(0.06, 520.0, 140.0, 0.35, "noise_mix")
	_streams["hit_ding"] = _gen_tone(0.28, 660.0, 880.0, 0.35, "sine")
	_streams["miss_thud"] = _gen_tone(0.32, 130.0, 48.0, 0.55, "square_soft")
	_streams["pit_drop"] = _gen_tone(0.65, 110.0, 32.0, 0.65, "noise_mix")
	_streams["squeak"] = _gen_tone(0.18, 920.0, 1480.0, 0.45, "sine")
	_streams["splat"] = _gen_tone(0.22, 240.0, 75.0, 0.5, "noise_mix")
	_streams["brick_thud"] = _gen_tone(0.20, 160.0, 55.0, 0.55, "noise_mix")
	_streams["pan_clang"] = _gen_clang(0.55)
	_streams["chicken_bwaawk"] = _gen_tone(0.38, 420.0, 260.0, 0.45, "saw")
	_streams["confetti_pop"] = _gen_tone(0.18, 500.0, 950.0, 0.4, "noise_mix")
	_streams["bell_ding"] = _gen_clang(0.65, 980.0)
	_streams["ai_grunt"] = _gen_tone(0.16, 175.0, 125.0, 0.3, "saw")
	_streams["win_fanfare"] = _gen_tone(0.45, 523.0, 784.0, 0.38, "sine")


func _setup_music() -> void:
	_music_player = AudioStreamPlayer.new()
	var pulse := _gen_industrial_pulse(4.0)
	pulse.loop_mode = AudioStreamWAV.LOOP_FORWARD
	pulse.loop_end = int(4.0 * SAMPLE_RATE)
	_music_player.stream = pulse
	_music_player.bus = "Music" if AudioServer.get_bus_index("Music") != -1 else "Master"
	_music_player.volume_db = -9.0
	add_child(_music_player)


func start_music(_volume_linear: float = -1.0) -> void:
	_music_player.bus = "Music" if AudioServer.get_bus_index("Music") != -1 else "Master"
	_music_player.volume_db = -9.0
	if not _music_player.playing:
		_music_player.play()


func stop_music() -> void:
	if _music_player.playing:
		_music_player.stop()


func set_tension_limbs(limbs: int) -> void:
	# Escalate industrial pulse speed/pitch at 4-5 limbs!
	if limbs >= 5:
		_music_player.pitch_scale = 1.24
	elif limbs >= 4:
		_music_player.pitch_scale = 1.12
	else:
		_music_player.pitch_scale = 1.0


func play_sfx(key: String, pitch: float = 1.0, vol_db: float = -4.0) -> void:
	var stream: AudioStreamWAV = _streams.get(key, null)
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	var target_bus := "Voice" if key == "ai_grunt" else "SFX"
	p.bus = target_bus if AudioServer.get_bus_index(target_bus) != -1 else "Master"
	p.pitch_scale = pitch
	p.volume_db = vol_db
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func play_throwable_sfx(item_id: String) -> void:
	match item_id:
		"squeaky_hammer":
			play_sfx("squeak", randf_range(0.92, 1.12))
		"rotten_tomato":
			play_sfx("splat", randf_range(0.9, 1.1))
		"frying_pan":
			play_sfx("pan_clang", randf_range(0.95, 1.05))
		"rubber_chicken":
			play_sfx("chicken_bwaawk", randf_range(0.9, 1.1))
		"confetti_bomb":
			play_sfx("confetti_pop", 1.0)
		_:
			play_sfx("brick_thud", randf_range(0.88, 1.1))


func _gen_tone(dur: float, f_start: float, f_end: float, amp: float, mode: String) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var env := pow(1.0 - t, 1.4)
		var freq := lerpf(f_start, f_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var sample := 0.0
		match mode:
			"sine":
				sample = sin(phase)
			"square_soft":
				sample = tanh(sin(phase) * 2.5)
			"saw":
				sample = (fmod(phase / TAU, 1.0) * 2.0 - 1.0) * 0.7
			"noise_mix":
				sample = sin(phase) * 0.45 + _rng.randf_range(-1.0, 1.0) * 0.55
		var s16 := int(clampf(sample * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s16)
	return _wrap_wav(data)


func _gen_clang(dur: float, base_freq: float = 440.0) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 6.5)
		var s := sin(TAU * base_freq * t) * 0.5 + sin(TAU * base_freq * 1.47 * t) * 0.35 + sin(TAU * base_freq * 2.13 * t) * 0.2
		var s16 := int(clampf(s * env * 0.48, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s16)
	return _wrap_wav(data)


func _gen_industrial_pulse(dur: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var beat := fmod(t * 2.0, 1.0)
		var kick := sin(TAU * lerpf(82.0, 38.0, minf(1.0, beat * 3.0)) * t) * exp(-beat * 6.0)
		var drone := sin(TAU * 55.0 * t) * 0.25 + sin(TAU * 82.5 * t) * 0.12
		var s16 := int(clampf((kick * 0.55 + drone) * 0.5, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s16)
	return _wrap_wav(data)


func _wrap_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
