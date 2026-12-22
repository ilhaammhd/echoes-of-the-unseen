extends Node
## Hybrid Offline Spoken Voice System for ECHOES OF THE UNSEEN.
##
## Plays pre-rendered, device-filtered horror voice clips (telephone handset, AM tube radio
## with static, ECHO facility PA, Mara intercom, Dr. Vale tape recorder) for all authored
## lines across Room 404 and the 12-lap Experiment 017 campaign.
##
## If a line is dynamically generated (e.g., seeded code or multiplayer clue) and has no
## pre-rendered clip, falls back to Godot's free built-in DisplayServer.tts_speak() so
## every phone, radio, intercom, and speaker always answers back cleanly offline.

const MANIFEST_PATH := "res://assets/audio/voices/voice_manifest.json"
const SPOKEN_SPEAKERS: Array[String] = ["VOICE", "RADIO", "ECHO", "IRIS", "MARA", "VALE", "RECORDED VOICE", "ARCHIVIST", "NIGHT GUARD", "INTAKE CLERK"]

signal voice_finished

const MAX_STREAM_CACHE := 16

var _manifest: Dictionary = {} # sha1_key -> res:// path
var _stream_cache: Dictionary = {} # res:// path -> AudioStream
var _stream_cache_order: Array[String] = []
var _player: AudioStreamPlayer = null
var _tts_voice_id: String = ""
var _tts_checked: bool = false
var _tts_active: bool = false
var _manual_stop: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_manifest()
	_setup_player()
	if is_instance_valid(SettingsManager):
		SettingsManager.settings_changed.connect(_on_settings_changed)
	_apply_volume()

func _exit_tree() -> void:
	stop()
	if is_instance_valid(SettingsManager) and SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.disconnect(_on_settings_changed)

func _setup_player() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "VoiceStreamPlayer"
	var voice_bus := AudioServer.get_bus_index("Voice")
	_player.bus = "Voice" if voice_bus != -1 else "Master"
	_player.finished.connect(_on_player_finished)
	add_child(_player)

func _on_player_finished() -> void:
	if is_instance_valid(MusicDirector):
		MusicDirector.set_voice_ducking(false)
	if not _manual_stop:
		voice_finished.emit()

func is_speaking() -> bool:
	return is_instance_valid(_player) and _player.playing

func _load_manifest() -> void:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var f := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if f == null:
		return
	var json := JSON.new()
	if json.parse(f.get_as_text()) == OK and typeof(json.data) == TYPE_DICTIONARY:
		_manifest = json.data
	f.close()

func _on_settings_changed(_cat: String) -> void:
	_apply_volume()
	if not is_enabled():
		stop()

func _apply_volume() -> void:
	if not is_instance_valid(_player):
		return
	var vol := float(SettingsManager.get_setting("voice_volume", 0.92)) if is_instance_valid(SettingsManager) else 0.92
	_player.volume_db = linear_to_db(maxf(vol, 0.0001))

func is_enabled() -> bool:
	return bool(SettingsManager.get_setting("spoken_voices_enabled", true)) if is_instance_valid(SettingsManager) else true

func is_spoken_speaker(speaker: String) -> bool:
	var sp := speaker.strip_edges().to_upper()
	if SPOKEN_SPEAKERS.has(sp):
		return true
	return sp.begins_with("PRIVATE CLUE") or sp.begins_with("PRIVATE ROLE")

static var _ws_regex: RegEx = null

static func compute_key(speaker: String, text: String) -> String:
	if _ws_regex == null:
		_ws_regex = RegEx.new()
		_ws_regex.compile("\\s+")
	var collapsed := _ws_regex.sub(text.strip_edges(), " ", true).to_lower()
	var raw := "%s|%s" % [speaker.strip_edges().to_upper(), collapsed]
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA1)
	ctx.update(raw.to_utf8_buffer())
	return "v_" + ctx.finish().hex_encode().substr(0, 10)

func has_clip(speaker: String, text: String) -> bool:
	return _manifest.has(compute_key(speaker, text))

func get_manifest_count() -> int:
	return _manifest.size()

## Speaks a line aloud if the speaker is a phone, radio, intercom, ECHO, or character.
## Returns "clip", "tts", or "" (if disabled / non-spoken speaker like THOUGHT).
func speak(speaker: String, text: String) -> String:
	if not is_enabled() or text.strip_edges().is_empty():
		return ""
	if not is_spoken_speaker(speaker):
		return ""
	stop()

	var sp := speaker.strip_edges().to_upper()
	var key := compute_key(sp, text)
	if _manifest.has(key):
		var path := str(_manifest[key])
		var stream := _get_stream(path)
		if stream != null and is_instance_valid(_player):
			_manual_stop = false
			_player.stream = stream
			_player.play()
			if is_instance_valid(MusicDirector):
				MusicDirector.set_voice_ducking(true)
			return "clip"

	# Fallback: free built-in OS TTS on Android / Windows / macOS for dynamic seeded lines
	if _speak_via_tts(sp, text):
		return "tts"
	return ""

func _is_tts_enabled() -> bool:
	return bool(ProjectSettings.get_setting("audio/general/text_to_speech", false)) and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)

func stop() -> void:
	_manual_stop = true
	if is_instance_valid(MusicDirector):
		MusicDirector.set_voice_ducking(false)
	if is_instance_valid(_player) and _player.playing:
		_player.stop()
	if _tts_active and _is_tts_enabled():
		_tts_active = false
		DisplayServer.tts_stop()

func _get_stream(path: String) -> AudioStream:
	if _stream_cache.has(path):
		return _stream_cache[path]
	var res := load(path)
	if res is AudioStream:
		_stream_cache[path] = res
		_stream_cache_order.append(path)
		while _stream_cache_order.size() > MAX_STREAM_CACHE:
			var oldest: String = _stream_cache_order.pop_front()
			_stream_cache.erase(oldest)
		return res
	return null

func _speak_via_tts(speaker: String, text: String) -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if not _is_tts_enabled():
		return false
	if not _tts_checked:
		_tts_checked = true
		var voices := DisplayServer.tts_get_voices_for_language("en")
		if not voices.is_empty():
			_tts_voice_id = voices[0]
	if _tts_voice_id.is_empty():
		return false
	var vol_pct := int(clampf(float(SettingsManager.get_setting("voice_volume", 0.92)) * 100.0, 0.0, 100.0))
	var pitch := 0.85 if speaker in ["ECHO", "VALE", "VOICE"] else 1.05
	var rate := 0.92 if speaker in ["ECHO", "RADIO", "VALE"] else 1.0
	_tts_active = true
	DisplayServer.tts_speak(text, _tts_voice_id, vol_pct, pitch, rate, 0, true)
	return true
