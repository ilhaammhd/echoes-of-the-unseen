extends Node
## Offline single-player persistence (user://savegame.json).
##
## Integrity guarantees:
## - Every load is parsed with JSON.parse (with error reporting) and schema-sanitized.
## - Writes are atomic: data goes to a temp file, the previous good save is kept as .bak,
##   then the temp file is renamed into place. An unreadable primary save falls back to .bak.
## - An unreadable save is preserved as savegame.corrupt.json for diagnosis, never overwritten
##   into the backup slot.
## - Multiplayer sessions can never write to this profile.
## Only narrative progress and anonymous choice counts are stored. No personal/device data.

signal save_updated
signal save_load_failed(reason: String)

const SAVE_PATH := "user://savegame.json"
const BACKUP_PATH := "user://savegame.json.bak"
const TEMP_PATH := "user://savegame.json.tmp"
const CORRUPT_PATH := "user://savegame.corrupt.json"
const SAVE_VERSION := 3
const MIN_SUPPORTED_VERSION := 1
const MAX_LOOP := 10
const MAX_REPLAY_LOG := 500
const KNOWN_ENDINGS: Array[String] = ["ending_lucid", "ending_fracture", "ending_cycle"]
const ARCHETYPES: Array[String] = ["obedience", "defiance", "investigation"]
const ROOM_HALF_EXTENT := 4.8
const DEFAULT_SPAWN := Vector3(0.0, 0.1, 3.4)

var profile: Dictionary = default_profile()
var last_load_error: String = ""

static func default_profile() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"unlocked_endings": [],
		"completed_runs": 0,
		"total_loops_experienced": 0,
		"choice_tendencies": {"obedience": 0, "defiance": 0, "investigation": 0},
		"active_run": {}
	}

func _ready() -> void:
	load_from_disk()

func _is_multiplayer_mode() -> bool:
	return is_instance_valid(GameManager) and GameManager.current_mode == GameManager.Mode.MULTIPLAYER

# ---------------------------------------------------------------- loading

func load_from_disk() -> bool:
	last_load_error = ""
	if not FileAccess.file_exists(SAVE_PATH) and not FileAccess.file_exists(BACKUP_PATH):
		profile = default_profile()
		return false

	var primary := _read_profile_file(SAVE_PATH)
	if bool(primary["ok"]):
		profile = primary["profile"]
		return true

	var primary_error := str(primary["error"])
	if FileAccess.file_exists(SAVE_PATH):
		_quarantine_corrupt_primary()

	var backup := _read_profile_file(BACKUP_PATH)
	if bool(backup["ok"]):
		profile = backup["profile"]
		last_load_error = "Save file was unreadable (%s). Progress restored from backup." % primary_error
		push_warning("SaveManager: " + last_load_error)
		save_load_failed.emit(last_load_error)
		return true

	profile = default_profile()
	last_load_error = "Save data could not be read (%s). A fresh profile was started." % primary_error
	push_error("SaveManager: " + last_load_error)
	save_load_failed.emit(last_load_error)
	return false

func _read_profile_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "file missing"}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "open failed (error %d)" % FileAccess.get_open_error()}
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	var parse_err := json.parse(text)
	if parse_err != OK:
		return {"ok": false, "error": "JSON error on line %d: %s" % [json.get_error_line(), json.get_error_message()]}
	if typeof(json.data) != TYPE_DICTIONARY:
		return {"ok": false, "error": "root is not an object"}
	var sanitized := sanitize_profile(json.data)
	if sanitized.is_empty():
		return {"ok": false, "error": "unsupported version or invalid schema"}
	return {"ok": true, "profile": sanitized}

func _quarantine_corrupt_primary() -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	if dir.file_exists(CORRUPT_PATH.get_file()):
		dir.remove(CORRUPT_PATH.get_file())
	var err := dir.rename(SAVE_PATH.get_file(), CORRUPT_PATH.get_file())
	if err != OK:
		push_warning("SaveManager: could not quarantine corrupt save (error %d)." % err)

# ---------------------------------------------------------------- validation

static func _is_number(v: Variant) -> bool:
	return typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v))

static func _non_negative_int(v: Variant, fallback: int = 0) -> int:
	return maxi(0, int(v)) if _is_number(v) else fallback

## Returns a cleaned copy of a raw profile dictionary, or {} if it cannot be trusted.
static func sanitize_profile(raw: Dictionary) -> Dictionary:
	if not _is_number(raw.get("version")):
		return {}
	var version := int(raw["version"])
	if version < MIN_SUPPORTED_VERSION or version > SAVE_VERSION:
		return {}
	var clean := default_profile()

	var endings: Array = []
	var raw_endings: Variant = raw.get("unlocked_endings", [])
	if typeof(raw_endings) == TYPE_ARRAY:
		for e in raw_endings:
			if typeof(e) == TYPE_STRING and KNOWN_ENDINGS.has(e) and not endings.has(e):
				endings.append(e)
	clean["unlocked_endings"] = endings
	clean["completed_runs"] = _non_negative_int(raw.get("completed_runs"))
	clean["total_loops_experienced"] = _non_negative_int(raw.get("total_loops_experienced"))

	var tendencies: Dictionary = {"obedience": 0, "defiance": 0, "investigation": 0}
	var raw_t: Variant = raw.get("choice_tendencies", {})
	if typeof(raw_t) == TYPE_DICTIONARY:
		for k in ARCHETYPES:
			tendencies[k] = _non_negative_int((raw_t as Dictionary).get(k))
	clean["choice_tendencies"] = tendencies

	var raw_run: Variant = raw.get("active_run", {})
	clean["active_run"] = sanitize_run_state(raw_run) if typeof(raw_run) == TYPE_DICTIONARY else {}
	return clean

## Validates a single-player run snapshot. Returns {} when required fields are missing/invalid.
static func sanitize_run_state(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY or (raw as Dictionary).is_empty():
		return {}
	var r: Dictionary = raw
	if not _is_number(r.get("current_loop")) or not _is_number(r.get("run_seed")):
		return {}
	var clean: Dictionary = {}
	clean["current_loop"] = clampi(int(r["current_loop"]), 1, MAX_LOOP)
	clean["run_seed"] = int(r["run_seed"])
	clean["suspicion"] = clampi(_non_negative_int(r.get("suspicion")), 0, 20)
	clean["clarity"] = clampi(_non_negative_int(r.get("clarity")), 0, 20)
	clean["step_counter"] = _non_negative_int(r.get("step_counter"))

	# rng_state is stored as a decimal string because JSON numbers lose 64-bit precision.
	var rs: Variant = r.get("rng_state", null)
	if typeof(rs) == TYPE_STRING and (rs as String).is_valid_int():
		clean["rng_state"] = rs
	elif _is_number(rs):
		clean["rng_state"] = str(int(rs))

	var flags: Dictionary = {}
	var raw_flags: Variant = r.get("flags", {})
	if typeof(raw_flags) == TYPE_DICTIONARY:
		for k in raw_flags.keys():
			if typeof(k) == TYPE_STRING and (raw_flags[k] == true):
				flags[k] = true
	clean["flags"] = flags

	clean["event_history"] = _string_array(r.get("event_history", []))
	clean["loop_event_history"] = _string_array(r.get("loop_event_history", []))

	var steps: Dictionary = {}
	var raw_steps: Variant = r.get("last_triggered_step", {})
	if typeof(raw_steps) == TYPE_DICTIONARY:
		for k in raw_steps.keys():
			if typeof(k) == TYPE_STRING and _is_number(raw_steps[k]):
				steps[k] = int(raw_steps[k])
	clean["last_triggered_step"] = steps

	var log_entries: Array = []
	var raw_log: Variant = r.get("replay_log", [])
	if typeof(raw_log) == TYPE_ARRAY:
		for entry in raw_log:
			if typeof(entry) == TYPE_DICTIONARY:
				log_entries.append(entry)
	if log_entries.size() > MAX_REPLAY_LOG:
		log_entries = log_entries.slice(log_entries.size() - MAX_REPLAY_LOG)
	clean["replay_log"] = log_entries

	var pos := DEFAULT_SPAWN
	var raw_pos: Variant = r.get("player_pos", [])
	if typeof(raw_pos) == TYPE_ARRAY and (raw_pos as Array).size() == 3:
		var a: Array = raw_pos
		if _is_number(a[0]) and _is_number(a[1]) and _is_number(a[2]):
			pos = Vector3(
				clampf(float(a[0]), -ROOM_HALF_EXTENT, ROOM_HALF_EXTENT),
				clampf(float(a[1]), -0.2, 2.0),
				clampf(float(a[2]), -ROOM_HALF_EXTENT, ROOM_HALF_EXTENT))
	clean["player_pos"] = [pos.x, pos.y, pos.z]
	clean["player_yaw"] = float(r["player_yaw"]) if _is_number(r.get("player_yaw")) else 0.0
	clean["in_progress"] = r.get("in_progress", false) == true
	if r.has("saved_unix") and _is_number(r["saved_unix"]):
		clean["saved_unix"] = int(r["saved_unix"])
	return clean

static func _string_array(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) == TYPE_ARRAY:
		for v in raw:
			if typeof(v) == TYPE_STRING:
				out.append(v)
	return out

# ---------------------------------------------------------------- writing

func save_to_disk() -> bool:
	var text := JSON.stringify(profile, "\t")
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: cannot open temp save file (error %d)." % FileAccess.get_open_error())
		return false
	file.store_string(text)
	file.close()

	var dir := DirAccess.open("user://")
	if dir == null:
		push_error("SaveManager: cannot open user:// directory.")
		return false
	if dir.file_exists(SAVE_PATH.get_file()):
		if dir.file_exists(BACKUP_PATH.get_file()):
			dir.remove(BACKUP_PATH.get_file())
		var backup_err := dir.rename(SAVE_PATH.get_file(), BACKUP_PATH.get_file())
		if backup_err != OK:
			push_warning("SaveManager: could not rotate backup (error %d)." % backup_err)
	var commit_err := dir.rename(TEMP_PATH.get_file(), SAVE_PATH.get_file())
	if commit_err != OK:
		push_error("SaveManager: failed to commit save (error %d)." % commit_err)
		return false
	save_updated.emit()
	return true

# ---------------------------------------------------------------- public API

func has_active_run() -> bool:
	var run: Variant = profile.get("active_run", {})
	return typeof(run) == TYPE_DICTIONARY and not (run as Dictionary).is_empty() and (run as Dictionary).get("in_progress", false) == true

func save_active_run(run_state: Dictionary, player_pos: Vector3 = DEFAULT_SPAWN, player_yaw: float = 0.0) -> void:
	if _is_multiplayer_mode():
		return
	var copy := run_state.duplicate(true)
	copy["in_progress"] = true
	copy["saved_unix"] = int(Time.get_unix_time_from_system())
	copy["player_pos"] = [player_pos.x, player_pos.y, player_pos.z]
	copy["player_yaw"] = player_yaw
	var clean := sanitize_run_state(copy)
	if clean.is_empty():
		push_error("SaveManager: refused to save an invalid run state.")
		return
	profile["active_run"] = clean
	save_to_disk()

func get_active_run() -> Dictionary:
	var run: Variant = profile.get("active_run", {})
	if typeof(run) == TYPE_DICTIONARY:
		return (run as Dictionary).duplicate(true)
	return {}

func clear_active_run() -> void:
	profile["active_run"] = {}
	save_to_disk()

func record_choice_tendency(archetype: String, amount: int = 1) -> void:
	if _is_multiplayer_mode() or not ARCHETYPES.has(archetype):
		return
	var tendencies: Dictionary = profile.get("choice_tendencies", {})
	tendencies[archetype] = int(tendencies.get(archetype, 0)) + amount
	profile["choice_tendencies"] = tendencies

## Increments the loop counter in memory only; persisted by the next save_active_run().
func record_loop_increment() -> void:
	if _is_multiplayer_mode():
		return
	profile["total_loops_experienced"] = int(profile.get("total_loops_experienced", 0)) + 1

func unlock_ending(ending_id: String) -> void:
	if _is_multiplayer_mode():
		return
	if not KNOWN_ENDINGS.has(ending_id):
		push_error("SaveManager: unknown ending id '%s'." % ending_id)
		return
	var endings: Array = profile.get("unlocked_endings", [])
	if not endings.has(ending_id):
		endings.append(ending_id)
	profile["unlocked_endings"] = endings
	profile["completed_runs"] = int(profile.get("completed_runs", 0)) + 1
	profile["active_run"] = {}
	save_to_disk()

func is_ending_unlocked(ending_id: String) -> bool:
	return (profile.get("unlocked_endings", []) as Array).has(ending_id)

func get_unlocked_endings() -> Array:
	return (profile.get("unlocked_endings", []) as Array).duplicate()

func get_dominant_archetype() -> String:
	var t: Dictionary = profile.get("choice_tendencies", {})
	var ob := int(t.get("obedience", 0))
	var df := int(t.get("defiance", 0))
	var iv := int(t.get("investigation", 0))
	if iv >= ob and iv >= df and iv > 0:
		return "Lucid Investigator"
	if df > ob:
		return "Defiant Skeptic"
	if ob > 0:
		return "Compliant Listener"
	return "Unwritten Sleeper"

## Erases the profile, its backup and any quarantined corrupt copy.
func reset_all_data() -> void:
	var dir := DirAccess.open("user://")
	if dir:
		for p in [SAVE_PATH, BACKUP_PATH, TEMP_PATH, CORRUPT_PATH]:
			if dir.file_exists(p.get_file()):
				dir.remove(p.get_file())
	profile = default_profile()
	last_load_error = ""
	save_to_disk()
