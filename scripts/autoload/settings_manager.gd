extends Node

signal settings_changed(category: String)

const SETTINGS_PATH := "user://settings.cfg"

enum QualityPreset {
	LOW_MOBILE = 0,
	BALANCED_MOBILE = 1,
	HIGH_DESKTOP = 2
}

enum TouchMode {
	AUTO = 0,
	ALWAYS_ON = 1,
	ALWAYS_OFF = 2
}

var data: Dictionary = {
	# Audio
	"master_volume": 0.85,
	"ambience_volume": 0.80,
	"sfx_volume": 0.90,
	"voice_volume": 0.95,
	"mute_all": false,
	# Controls & Mobile
	"mouse_sensitivity": 0.0022,
	"touch_look_sensitivity": 0.0042,
	"invert_y": false,
	"touch_mode": TouchMode.AUTO,
	"joystick_scale": 1.0,
	"haptics_enabled": true,
	# Graphics & Mobile Performance Profile
	"quality_preset": QualityPreset.BALANCED_MOBILE,
	"resolution_scale": 0.9,
	"shadows_enabled": false,
	"target_fps": 60,
	"show_fps": false,
	# Accessibility
	"subtitles_enabled": true,
	"subtitle_size": 22,
	"high_contrast_ui": false,
	"reduce_motion": false,
	"flash_safe_mode": false,
	"interact_highlight": true,
	# Network & Replay
	"server_url": "ws://127.0.0.1:8787",
	"player_alias": "Sleeper",
	"custom_seed": 0
}

func _ready() -> void:
	if OS.get_name() in ["macOS", "Windows", "Linux"] and not DisplayServer.is_touchscreen_available():
		data["quality_preset"] = QualityPreset.HIGH_DESKTOP
		data["resolution_scale"] = 1.0
		data["shadows_enabled"] = true
	load_settings()
	apply_all()

func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SETTINGS_PATH)
	if err != OK:
		return
	for key in data.keys():
		if cfg.has_section_key("settings", key):
			data[key] = cfg.get_value("settings", key, data[key])

func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in data.keys():
		cfg.set_value("settings", key, data[key])
	cfg.save(SETTINGS_PATH)

func get_setting(key: String, default_val: Variant = null) -> Variant:
	return data.get(key, default_val)

func set_setting(key: String, value: Variant, category: String = "general") -> void:
	data[key] = value
	apply_category(category)
	save_settings()
	settings_changed.emit(category)

func apply_preset(preset: int) -> void:
	data["quality_preset"] = preset
	match preset:
		QualityPreset.LOW_MOBILE:
			data["resolution_scale"] = 0.70
			data["shadows_enabled"] = false
			data["target_fps"] = 30
		QualityPreset.BALANCED_MOBILE:
			data["resolution_scale"] = 0.88
			data["shadows_enabled"] = false
			data["target_fps"] = 60
		QualityPreset.HIGH_DESKTOP:
			data["resolution_scale"] = 1.0
			data["shadows_enabled"] = true
			data["target_fps"] = 60
	apply_all()
	save_settings()
	settings_changed.emit("graphics")

func apply_all() -> void:
	apply_category("audio")
	apply_category("graphics")
	apply_category("accessibility")
	apply_category("controls")

func apply_category(category: String) -> void:
	if category in ["audio", "all", "general"]:
		_apply_bus_volume("Master", float(data["master_volume"]), bool(data["mute_all"]))
		_apply_bus_volume("Ambience", float(data["ambience_volume"]), false)
		_apply_bus_volume("SFX", float(data["sfx_volume"]), false)
		_apply_bus_volume("Voice", float(data["voice_volume"]), false)
	if category in ["graphics", "all", "general"]:
		var fps := int(data["target_fps"])
		Engine.max_fps = fps if fps > 0 else 0
		var vp := get_viewport()
		if vp:
			vp.scaling_3d_scale = clampf(float(data["resolution_scale"]), 0.5, 1.0)

func _apply_bus_volume(bus_name: String, linear: float, muted: bool) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, muted or linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))

func should_show_touch_controls() -> bool:
	var mode := int(data.get("touch_mode", TouchMode.AUTO))
	if mode == TouchMode.ALWAYS_ON:
		return true
	if mode == TouchMode.ALWAYS_OFF:
		return false
	return DisplayServer.is_touchscreen_available() or OS.get_name() in ["Android", "iOS"]

func trigger_haptic(duration_ms: int = 25) -> void:
	if bool(data.get("haptics_enabled", true)) and OS.get_name() in ["Android", "iOS"]:
		Input.vibrate_handheld(duration_ms)
