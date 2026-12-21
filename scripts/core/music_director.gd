extends Node
## Dynamic Audio Director for "THE FORGOTTEN ECHO" — the original adaptive soundtrack of
## ECHOES OF THE UNSEEN (built around the 4-note D-harmonic-minor motif: D4 - F4 - E4 - C#4).
##
## Features:
## - Dedicated "Music" audio bus with independent volume control (SettingsManager "music_volume").
## - Dual-deck seamless looping with smooth crossfades (zero clicks or abrupt volume jumps).
## - Automatic music ducking (-7.5 dB) whenever spoken dialogue/phone/radio voices play.
## - Context-aware transitions for Chapters (Laps 1-12), Room 404 loops, puzzles, psychological
##   events, 7-stage Multiplayer, choices, and endings.

enum Mood {
	SILENT = 0,
	CALM = 1,
	MYSTERY = 2,
	SUSPICION = 3,
	TENSION = 4,
	BETRAYAL = 5,
	REVELATION = 6
}

signal mood_changed(new_mood: int, track_name: String)

const TRACK_PATHS: Dictionary = {
	Mood.CALM: "res://assets/audio/music/calm_motif.mp3",
	Mood.MYSTERY: "res://assets/audio/music/mystery_investigation.mp3",
	Mood.SUSPICION: "res://assets/audio/music/suspicion_pulse.mp3",
	Mood.TENSION: "res://assets/audio/music/tension_collapse.mp3",
	Mood.BETRAYAL: "res://assets/audio/music/betrayal_dissonance.mp3",
	Mood.REVELATION: "res://assets/audio/music/revelation_finale.mp3"
}

const MIN_DB := -44.0
const DUCK_DB := -7.5

var current_mood: int = Mood.SILENT
var is_ducked: bool = false

var _deck_a: AudioStreamPlayer
var _deck_b: AudioStreamPlayer
var _active_is_a: bool = true
var _stream_cache: Dictionary = {}
var _crossfade_tween: Tween = null
var _duck_tween: Tween = null
var _duck_offset_db: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_music_bus()
	_deck_a = _make_deck("MusicDeckA")
	_deck_b = _make_deck("MusicDeckB")
	if is_instance_valid(SettingsManager):
		SettingsManager.settings_changed.connect(_on_settings_changed)
	_apply_bus_volume()

func _exit_tree() -> void:
	if is_instance_valid(SettingsManager) and SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.disconnect(_on_settings_changed)

func _ensure_music_bus() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "Music")
		AudioServer.set_bus_send(idx, "Master")

func _make_deck(deck_name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = deck_name
	p.bus = "Music"
	p.volume_db = MIN_DB
	add_child(p)
	return p

func _on_settings_changed(_cat: String) -> void:
	_apply_bus_volume()

func _apply_bus_volume() -> void:
	var bus_idx := AudioServer.get_bus_index("Music")
	if bus_idx == -1:
		return
	var muted := bool(SettingsManager.get_setting("mute_all", false)) if is_instance_valid(SettingsManager) else false
	var vol := float(SettingsManager.get_setting("music_volume", 0.72)) if is_instance_valid(SettingsManager) else 0.72
	var base_db := linear_to_db(maxf(vol, 0.0001)) if not muted else -80.0
	AudioServer.set_bus_volume_db(bus_idx, base_db + _duck_offset_db)

func _get_looping_stream(mood: int) -> AudioStream:
	if not TRACK_PATHS.has(mood):
		return null
	var path := str(TRACK_PATHS[mood])
	if _stream_cache.has(path):
		return _stream_cache[path]
	var res := load(path)
	if res is AudioStreamMP3:
		(res as AudioStreamMP3).loop = true
		_stream_cache[path] = res
		return res
	if res is AudioStream:
		_stream_cache[path] = res
		return res
	return null

func has_all_tracks() -> bool:
	for path in TRACK_PATHS.values():
		if not ResourceLoader.exists(str(path)):
			return false
	return true

# ------------------------------------------------------------------ transitions & ducking

func set_mood(new_mood: int, fade_sec: float = 2.6) -> void:
	if new_mood == current_mood:
		return
	current_mood = new_mood

	if _crossfade_tween and _crossfade_tween.is_valid():
		_crossfade_tween.kill()

	var outgoing := _deck_a if _active_is_a else _deck_b
	var incoming := _deck_b if _active_is_a else _deck_a

	if new_mood == Mood.SILENT:
		_crossfade_tween = create_tween()
		_crossfade_tween.tween_property(outgoing, "volume_db", MIN_DB, maxf(0.4, fade_sec))
		_crossfade_tween.tween_callback(func() -> void: outgoing.stop())
		mood_changed.emit(current_mood, "SILENT")
		return

	var stream := _get_looping_stream(new_mood)
	if stream == null:
		return

	_active_is_a = not _active_is_a
	incoming.stream = stream
	incoming.volume_db = MIN_DB
	# Preserve playback phase so bar boundaries stay aligned across arrangements
	var phase := fmod(outgoing.get_playback_position(), 16.0) if outgoing.playing else 0.0
	incoming.play(phase)

	_crossfade_tween = create_tween().set_parallel(true)
	_crossfade_tween.tween_property(incoming, "volume_db", 0.0, maxf(0.4, fade_sec)).set_trans(Tween.TRANS_SINE)
	if outgoing.playing:
		_crossfade_tween.tween_property(outgoing, "volume_db", MIN_DB, maxf(0.4, fade_sec)).set_trans(Tween.TRANS_SINE)
		_crossfade_tween.chain().tween_callback(func() -> void: outgoing.stop())

	mood_changed.emit(current_mood, str(TRACK_PATHS[new_mood]).get_file())

func set_voice_ducking(active: bool) -> void:
	if is_ducked == active:
		return
	is_ducked = active
	var target := DUCK_DB if active else 0.0
	var dur := 0.32 if active else 0.85
	if _duck_tween and _duck_tween.is_valid():
		_duck_tween.kill()
	if not is_inside_tree():
		_duck_offset_db = target
		_apply_bus_volume()
		return
	_duck_tween = create_tween()
	_duck_tween.tween_method(func(v: float) -> void:
		_duck_offset_db = v
		_apply_bus_volume()
	, _duck_offset_db, target, dur).set_trans(Tween.TRANS_SINE)

# ------------------------------------------------------------------ gameplay adapters

func set_chapter_mood(lap_index: int) -> void:
	match lap_index:
		1: set_mood(Mood.CALM, 2.8)
		2, 3, 4: set_mood(Mood.MYSTERY, 2.8)
		5, 6, 7: set_mood(Mood.SUSPICION, 2.8)
		8: set_mood(Mood.BETRAYAL, 2.6)
		9, 10: set_mood(Mood.TENSION, 2.6)
		11, 12: set_mood(Mood.REVELATION, 3.0)
		_: set_mood(Mood.MYSTERY, 2.6)

func set_room404_mood(loop_idx: int, suspicion: int) -> void:
	if suspicion >= 6 or loop_idx >= 4:
		set_mood(Mood.TENSION, 2.5)
	elif suspicion >= 3 or loop_idx == 3:
		set_mood(Mood.SUSPICION, 2.5)
	elif loop_idx == 2:
		set_mood(Mood.MYSTERY, 2.5)
	else:
		set_mood(Mood.CALM, 2.5)

func set_multiplayer_stage_mood(stage: int) -> void:
	match stage:
		TrustExperiment.Stage.ISOLATION, TrustExperiment.Stage.REUNION:
			set_mood(Mood.MYSTERY, 2.4)
		TrustExperiment.Stage.INVESTIGATION, TrustExperiment.Stage.MANIPULATION:
			set_mood(Mood.SUSPICION, 2.4)
		TrustExperiment.Stage.SEPARATION, TrustExperiment.Stage.ACCUSATION:
			set_mood(Mood.TENSION, 2.2)
		TrustExperiment.Stage.FINAL_DECISION, TrustExperiment.Stage.DEBRIEF:
			set_mood(Mood.REVELATION, 2.8)
		_:
			set_mood(Mood.MYSTERY, 2.4)

func on_psychological_event(is_intense: bool = false) -> void:
	set_mood(Mood.TENSION if is_intense else Mood.SUSPICION, 1.8)

func on_ending_reached() -> void:
	set_mood(Mood.REVELATION, 3.0)
