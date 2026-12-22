extends Node
## Persistent user settings (user://settings.cfg).
## Every loaded value is type-checked and range-clamped against DEFAULTS, so a hand-edited
## or corrupted settings file can never inject invalid values into the game.

signal settings_changed(category: String)

const SETTINGS_PATH := "user://settings.cfg"

enum QualityPreset {
	LOW = 0,
	BALANCED = 1,
	HIGH = 2
}

enum TouchMode {
	AUTO = 0,
	ALWAYS_ON = 1,
	ALWAYS_OFF = 2
}

const DEFAULTS: Dictionary = {
	# Audio
	"master_volume": 0.85,
	"music_volume": 0.72,
	"ambience_volume": 0.80,
	"sfx_volume": 0.90,
	"voice_volume": 0.95,
	"spoken_voices_enabled": true,
	"mute_all": false,
	# Controls
	"mouse_sensitivity": 0.0022,
	"touch_look_sensitivity": 0.0042,
	"invert_y": false,
	"touch_mode": TouchMode.AUTO,
	"joystick_scale": 1.0,
	"haptics_enabled": true,
	# Graphics (defaults tuned for integrated GPUs / Compatibility renderer)
	"quality_preset": QualityPreset.BALANCED,
	"resolution_scale": 1.0,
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
	# Identity & debugging
	"player_alias": "Sleeper",
	"name_confirmed": false,
	"custom_seed": 0,
	"intro_watched": false
}

const RANGES: Dictionary = {
	"master_volume": Vector2(0.0, 1.0),
	"music_volume": Vector2(0.0, 1.0),
	"ambience_volume": Vector2(0.0, 1.0),
	"sfx_volume": Vector2(0.0, 1.0),
	"voice_volume": Vector2(0.0, 1.0),
	"mouse_sensitivity": Vector2(0.0005, 0.01),
	"touch_look_sensitivity": Vector2(0.001, 0.012),
	"touch_mode": Vector2(0, 2),
	"joystick_scale": Vector2(0.75, 1.4),
	"quality_preset": Vector2(0, 2),
	"resolution_scale": Vector2(0.5, 1.0),
	"target_fps": Vector2(0, 240),
	"subtitle_size": Vector2(14, 36),
	"custom_seed": Vector2(0, 2147483647)
}

var data: Dictionary = {}

func _ready() -> void:
	data = DEFAULTS.duplicate(true)
	_apply_preset_values(QualityPreset.BALANCED)
	load_settings()
	apply_all()

static func is_mobile_platform() -> bool:
	return OS.has_feature("mobile") or OS.get_name() in ["Android", "iOS"]

func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SETTINGS_PATH)
	if err == ERR_FILE_NOT_FOUND:
		return
	if err != OK:
		push_warning("SettingsManager: could not read %s (error %d). Using defaults." % [SETTINGS_PATH, err])
		return
	for key in DEFAULTS.keys():
		if not cfg.has_section_key("settings", key):
			continue
		var coerced: Variant = coerce_value(key, cfg.get_value("settings", key))
		if coerced == null:
			push_warning("SettingsManager: ignoring invalid value for '%s' in %s." % [key, SETTINGS_PATH])
		else:
			data[key] = coerced

func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in data.keys():
		cfg.set_value("settings", key, data[key])
	var err := cfg.save(SETTINGS_PATH)
	if err != OK:
		push_error("SettingsManager: failed to save %s (error %d)." % [SETTINGS_PATH, err])

## Converts `value` to the type of DEFAULTS[key] and clamps it. Returns null if incompatible.
static func coerce_value(key: String, value: Variant) -> Variant:
	if not DEFAULTS.has(key):
		return null
	var default_val: Variant = DEFAULTS[key]
	var result: Variant = null
	match typeof(default_val):
		TYPE_BOOL:
			if typeof(value) == TYPE_BOOL:
				result = value
		TYPE_INT:
			if typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)):
				result = int(value)
		TYPE_FLOAT:
			if typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)):
				result = float(value)
		TYPE_STRING:
			if typeof(value) == TYPE_STRING:
				result = (value as String).substr(0, 32)
	if result == null:
		return null
	if RANGES.has(key):
		var r: Vector2 = RANGES[key]
		if typeof(result) == TYPE_INT:
			result = clampi(int(result), int(r.x), int(r.y))
		else:
			result = clampf(float(result), r.x, r.y)
	return result

func get_setting(key: String, default_val: Variant = null) -> Variant:
	return data.get(key, default_val)

func set_setting(key: String, value: Variant, category: String = "general") -> void:
	var coerced: Variant = coerce_value(key, value)
	if coerced == null:
		push_error("SettingsManager: rejected invalid value for '%s'." % key)
		return
	data[key] = coerced
	apply_category(category)
	save_settings()
	settings_changed.emit(category)

func _apply_preset_values(preset: int) -> void:
	data["quality_preset"] = preset
	var mobile := is_mobile_platform()
	match preset:
		QualityPreset.LOW:
			data["resolution_scale"] = 0.75
			data["shadows_enabled"] = false
			data["target_fps"] = 30
		QualityPreset.HIGH:
			data["resolution_scale"] = 1.0
			data["shadows_enabled"] = true
			data["target_fps"] = 60
		_:
			data["resolution_scale"] = 0.88 if mobile else 1.0
			data["shadows_enabled"] = false
			data["target_fps"] = 60

func apply_preset(preset: int) -> void:
	_apply_preset_values(clampi(preset, QualityPreset.LOW, QualityPreset.HIGH))
	apply_all()
	save_settings()
	settings_changed.emit("graphics")

func apply_all() -> void:
	apply_category("audio")
	apply_category("graphics")

func apply_category(category: String) -> void:
	if category in ["audio", "all", "general"]:
		_apply_bus_volume("Master", float(data["master_volume"]), bool(data["mute_all"]))
		_apply_bus_volume("Ambience", float(data["ambience_volume"]), false)
		_apply_bus_volume("SFX", float(data["sfx_volume"]), false)
		_apply_bus_volume("Voice", float(data["voice_volume"]), false)
	if category in ["graphics", "all", "general"]:
		Engine.max_fps = int(data["target_fps"])
		var vp := get_viewport()
		if vp:
			vp.scaling_3d_scale = float(data["resolution_scale"])

func _apply_bus_volume(bus_name: String, linear: float, muted: bool) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, muted or linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))

## AUTO mode only shows touch controls on mobile platforms (or touch-capable web builds).
## Windows touchscreen laptops keep keyboard/mouse by default; players can force ALWAYS_ON.
func should_show_touch_controls() -> bool:
	var mode := int(data.get("touch_mode", TouchMode.AUTO))
	if mode == TouchMode.ALWAYS_ON:
		return true
	if mode == TouchMode.ALWAYS_OFF:
		return false
	if is_mobile_platform():
		return true
	return OS.has_feature("web") and DisplayServer.is_touchscreen_available()

func trigger_haptic(duration_ms: int = 25) -> void:
	if bool(data.get("haptics_enabled", true)) and is_mobile_platform():
		Input.vibrate_handheld(duration_ms)
