extends Node

# Procedural horror audio synthesizer — zero external audio binaries required.
# Generates cached 16-bit PCM AudioStreamWAV assets at startup for instant, mobile-friendly playback.

const SAMPLE_RATE := 22050

var streams: Dictionary = {}
var ambience_player: AudioStreamPlayer
var heartbeat_player: AudioStreamPlayer
var sfx_pool: Array[AudioStreamPlayer] = []
var voice_player: AudioStreamPlayer
var startup_generation_ms: int = 0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 4040317
	_ensure_audio_buses()
	var t0 := Time.get_ticks_msec()
	_generate_all_streams()
	startup_generation_ms = Time.get_ticks_msec() - t0
	_setup_players()
	SettingsManager.apply_category("audio")

func _exit_tree() -> void:
	stop_ambience()
	for p in [ambience_player, heartbeat_player, voice_player]:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	for p in sfx_pool:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	streams.clear()

func _ensure_audio_buses() -> void:
	for bus_name in ["Ambience", "SFX", "Voice"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")

func _setup_players() -> void:
	ambience_player = AudioStreamPlayer.new()
	ambience_player.bus = "Ambience"
	ambience_player.stream = streams.get("ambience_drone")
	ambience_player.volume_db = -8.0
	add_child(ambience_player)

	heartbeat_player = AudioStreamPlayer.new()
	heartbeat_player.bus = "Ambience"
	heartbeat_player.stream = streams.get("heartbeat")
	heartbeat_player.volume_db = -14.0
	add_child(heartbeat_player)

	voice_player = AudioStreamPlayer.new()
	voice_player.bus = "Voice"
	voice_player.volume_db = -4.0
	add_child(voice_player)

	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		sfx_pool.append(p)

func start_ambience() -> void:
	if ambience_player and not ambience_player.playing:
		ambience_player.play()

func stop_ambience() -> void:
	if ambience_player and ambience_player.playing:
		ambience_player.stop()
	if heartbeat_player and heartbeat_player.playing:
		heartbeat_player.stop()

func set_tension_level(level: float) -> void:
	var clamped := clampf(level, 0.0, 1.0)
	if ambience_player:
		ambience_player.pitch_scale = lerpf(0.96, 1.14, clamped)
		ambience_player.volume_db = lerpf(-9.0, -3.5, clamped)
	if heartbeat_player:
		if clamped >= 0.45:
			heartbeat_player.volume_db = lerpf(-18.0, -4.0, (clamped - 0.45) / 0.55)
			heartbeat_player.pitch_scale = lerpf(0.9, 1.35, (clamped - 0.45) / 0.55)
			if not heartbeat_player.playing:
				heartbeat_player.play()
		elif heartbeat_player.playing:
			heartbeat_player.stop()

func play_sfx(stream_id: String, volume_db: float = -3.0, pitch_min: float = 0.96, pitch_max: float = 1.04) -> void:
	var st := get_stream(stream_id)
	if st == null:
		return
	for p in sfx_pool:
		if not p.playing:
			p.stream = st
			p.volume_db = volume_db
			p.pitch_scale = _rng.randf_range(pitch_min, pitch_max)
			p.play()
			return
	var fallback := sfx_pool[0]
	fallback.stream = st
	fallback.volume_db = volume_db
	fallback.pitch_scale = _rng.randf_range(pitch_min, pitch_max)
	fallback.play()

func play_footstep() -> void:
	var idx := _rng.randi_range(1, 3)
	play_sfx("footstep_" + str(idx), -9.0, 0.90, 1.10)

func play_voice_cadence(is_phone_voice: bool = true) -> void:
	var key := "voice_phone" if is_phone_voice else "voice_whisper"
	var st := get_stream(key)
	if st != null and voice_player:
		voice_player.stream = st
		voice_player.pitch_scale = _rng.randf_range(0.92, 1.06)
		voice_player.play()

func get_stream(stream_id: String) -> AudioStreamWAV:
	if streams.has(stream_id):
		return streams[stream_id]
	var built: AudioStreamWAV = null
	match stream_id:
		"phone_ring": built = _make_phone_ring(1.1)
		"phone_pickup": built = _make_click_burst(0.14, 520.0)
		"door_locked": built = _make_click_burst(0.18, 240.0)
		"door_creak": built = _make_door_creak(0.95)
		"mirror_glitch": built = _make_mirror_glitch(0.85)
		"radio_static": built = _make_radio_static(0.75)
		"clock_tick": built = _make_click_burst(0.055, 1450.0)
		"loop_warp": built = _make_loop_warp(1.25)
		"vote_chime": built = _make_vote_chime(0.65)
		"voice_phone": built = _make_voice_murmur(0.70, true)
		"voice_whisper": built = _make_voice_murmur(0.55, false)
	if built != null:
		streams[stream_id] = built
	return built

func _generate_all_streams() -> void:
	# Synthesize startup-critical streams eagerly; secondary SFX build lazily on first use.
	streams["ambience_drone"] = _make_ambience_drone(4.0)
	streams["heartbeat"] = _make_heartbeat(1.2)
	streams["footstep_1"] = _make_footstep(0.16, 95.0, 0.2)
	streams["footstep_2"] = _make_footstep(0.15, 112.0, 0.35)
	streams["footstep_3"] = _make_footstep(0.17, 84.0, 0.15)
	streams["ui_click"] = _make_click_burst(0.05, 880.0)

func _pack_pcm16(samples: PackedFloat32Array, looped: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s := clampf(samples[i], -1.0, 1.0)
		var pcm := int(round(s * 32760.0))
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if looped:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

func _make_ambience_drone(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		# Seamless loop frequencies (multiples of 1 / duration = 0.25 Hz)
		var sub := sin(TAU * 55.0 * t) * 0.28 + sin(TAU * 55.5 * t) * 0.18
		var fifth := sin(TAU * 82.5 * t + sin(TAU * 0.5 * t) * 1.2) * 0.14
		var eerie := sin(TAU * 165.25 * t) * 0.04 * (0.5 + 0.5 * sin(TAU * 0.25 * t))
		var noise := (_rng.randf() * 2.0 - 1.0) * 0.03
		lp = lp * 0.94 + noise * 0.06
		buf[i] = (sub + fifth + eerie + lp) * 0.72
	return _pack_pcm16(buf, true)

func _make_heartbeat(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var v := 0.0
		if t < 0.18:
			var env := sin((t / 0.18) * PI)
			v += sin(TAU * 48.0 * t) * env * 0.75
		elif t >= 0.24 and t < 0.40:
			var dt := t - 0.24
			var env := sin((dt / 0.16) * PI)
			v += sin(TAU * 42.0 * dt) * env * 0.52
		buf[i] = v
	return _pack_pcm16(buf, true)

func _make_footstep(duration: float, base_freq: float, creak_amt: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 28.0)
		var thud := sin(TAU * base_freq * t * exp(-t * 8.0)) * env * 0.7
		var n := (_rng.randf() * 2.0 - 1.0) * env * 0.45
		lp = lp * 0.82 + n * 0.18
		var creak := sin(TAU * (310.0 + 40.0 * sin(t * 45.0)) * t) * exp(-t * 18.0) * creak_amt * 0.18
		buf[i] = thud + lp + creak
	return _pack_pcm16(buf, false)

func _make_phone_ring(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var active := 1.0 if (t < 0.42 or (t > 0.52 and t < 0.94)) else 0.0
		var clapper := 0.5 + 0.5 * sin(TAU * 20.0 * t)
		var bell := sin(TAU * 1180.0 * t) * 0.42 + sin(TAU * 1590.0 * t) * 0.30 + sin(TAU * 2420.0 * t) * 0.14
		var decay := exp(-fmod(t, 0.05) * 26.0)
		buf[i] = bell * clapper * decay * active * 0.65
	return _pack_pcm16(buf, false)

func _make_click_burst(duration: float, freq: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 48.0)
		var tone := sin(TAU * freq * t) * 0.55 + (_rng.randf() * 2.0 - 1.0) * 0.35
		buf[i] = tone * env * 0.7
	return _pack_pcm16(buf, false)

func _make_door_creak(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := sin(clampf(t / duration, 0.0, 1.0) * PI)
		var f := lerpf(190.0, 128.0, t / duration) + sin(TAU * 7.5 * t) * 14.0
		var stick_slip := tanh(sin(TAU * f * t) * 2.6) * 0.42
		var wood := sin(TAU * (f * 0.5) * t) * 0.25
		buf[i] = (stick_slip + wood) * env * 0.75
	return _pack_pcm16(buf, false)

func _make_mirror_glitch(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 3.4)
		# Tritone dissonant shimmer
		var glass := sin(TAU * 622.25 * t) * 0.32 + sin(TAU * 880.0 * t + sin(TAU * 33.0 * t) * 2.5) * 0.28
		var high := sin(TAU * 1760.0 * t) * 0.14 * (0.5 + 0.5 * sin(TAU * 19.0 * t))
		buf[i] = (glass + high) * env * 0.75
	return _pack_pcm16(buf, false)

func _make_radio_static(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var bp := 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := sin(clampf(t / duration, 0.0, 1.0) * PI)
		var raw := (_rng.randf() * 2.0 - 1.0) * 0.4
		bp = bp * 0.7 + raw * 0.3
		var heterodyne := sin(TAU * lerpf(1600.0, 680.0, t / duration) * t) * 0.18
		buf[i] = (bp + heterodyne) * env * 0.75
	return _pack_pcm16(buf, false)

func _make_loop_warp(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var p := t / duration
		# Reverse swell dropping into deep sub thud
		var env := pow(p, 2.2) * (1.0 - pow(maxf(0.0, (p - 0.85) / 0.15), 2.0))
		var sweep := sin(TAU * lerpf(65.0, 290.0, p * p) * t) * 0.5
		var sub := sin(TAU * 46.0 * t) * 0.38
		buf[i] = (sweep + sub) * env * 0.85
	return _pack_pcm16(buf, false)

func _make_vote_chime(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 4.5)
		var bell := sin(TAU * 440.0 * t) * 0.45 + sin(TAU * 523.25 * t) * 0.30
		buf[i] = bell * env * 0.7
	return _pack_pcm16(buf, false)

func _make_voice_murmur(duration: float, bandlimit_phone: bool) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var syllable := absf(sin(TAU * 5.2 * t)) * sin(clampf(t / duration, 0.0, 1.0) * PI)
		var formant := sin(TAU * 138.0 * t) * 0.32 + sin(TAU * 420.0 * t) * 0.24 + sin(TAU * 1120.0 * t) * 0.12
		var breath := (_rng.randf() * 2.0 - 1.0) * 0.22
		var mixed := (formant * (1.0 if bandlimit_phone else 0.35) + breath) * syllable
		lp = lp * (0.65 if bandlimit_phone else 0.85) + mixed * (0.35 if bandlimit_phone else 0.15)
		buf[i] = tanh(lp * 2.1) * 0.65
	return _pack_pcm16(buf, false)
