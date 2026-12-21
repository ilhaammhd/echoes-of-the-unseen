extends Node

signal save_updated

const SAVE_PATH := "user://savegame.json"
const SAVE_VERSION := 2

# Local offline single-player storage only. Never touched or mutated by multiplayer sessions.
var profile: Dictionary = {
	"version": SAVE_VERSION,
	"unlocked_endings": [],
	"completed_runs": 0,
	"total_loops_experienced": 0,
	"choice_tendencies": {
		"obedience": 0,
		"defiance": 0,
		"investigation": 0
	},
	"blocked_player_ids": [],
	"active_run": {}
}

func _ready() -> void:
	load_from_disk()

func load_from_disk() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var raw := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var dict: Dictionary = parsed
	if int(dict.get("version", 0)) not in [1, SAVE_VERSION]:
		return false
	for k in profile.keys():
		if dict.has(k):
			profile[k] = dict[k]
	profile["version"] = SAVE_VERSION
	return true

func save_to_disk() -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(profile, "\t"))
	file.close()
	save_updated.emit()
	return true

func has_active_run() -> bool:
	var run: Variant = profile.get("active_run", {})
	return typeof(run) == TYPE_DICTIONARY and not (run as Dictionary).is_empty() and bool((run as Dictionary).get("in_progress", false))

func save_active_run(run_state: Dictionary, player_pos: Vector3 = Vector3(0.0, 0.1, 3.4), player_yaw: float = 0.0) -> void:
	if is_instance_valid(GameManager) and GameManager.current_mode == GameManager.Mode.MULTIPLAYER:
		return
	var copy := run_state.duplicate(true)
	copy["in_progress"] = true
	copy["saved_unix"] = int(Time.get_unix_time_from_system())
	copy["player_pos"] = [player_pos.x, player_pos.y, player_pos.z]
	copy["player_yaw"] = player_yaw
	profile["active_run"] = copy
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
	if is_instance_valid(GameManager) and GameManager.current_mode == GameManager.Mode.MULTIPLAYER:
		return
	var tendencies: Dictionary = profile.get("choice_tendencies", {})
	tendencies[archetype] = int(tendencies.get(archetype, 0)) + amount
	profile["choice_tendencies"] = tendencies

func record_loop_increment() -> void:
	if is_instance_valid(GameManager) and GameManager.current_mode == GameManager.Mode.MULTIPLAYER:
		return
	profile["total_loops_experienced"] = int(profile.get("total_loops_experienced", 0)) + 1
	save_to_disk()

func unlock_ending(ending_id: String) -> void:
	if is_instance_valid(GameManager) and GameManager.current_mode == GameManager.Mode.MULTIPLAYER:
		return
	var endings: Array = profile.get("unlocked_endings", [])
	if not endings.has(ending_id):
		endings.append(ending_id)
	profile["unlocked_endings"] = endings
	profile["completed_runs"] = int(profile.get("completed_runs", 0)) + 1
	profile["active_run"] = {}
	save_to_disk()

func is_ending_unlocked(ending_id: String) -> bool:
	var endings: Array = profile.get("unlocked_endings", [])
	return endings.has(ending_id)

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

func block_player(peer_id: String) -> void:
	var blocked: Array = profile.get("blocked_player_ids", [])
	if not blocked.has(peer_id):
		blocked.append(peer_id)
	profile["blocked_player_ids"] = blocked
	save_to_disk()

func is_player_blocked(peer_id: String) -> bool:
	var blocked: Array = profile.get("blocked_player_ids", [])
	return blocked.has(peer_id)

func reset_all_data() -> void:
	profile = {
		"version": SAVE_VERSION,
		"unlocked_endings": [],
		"completed_runs": 0,
		"total_loops_experienced": 0,
		"choice_tendencies": {"obedience": 0, "defiance": 0, "investigation": 0},
		"blocked_player_ids": [],
		"active_run": {}
	}
	save_to_disk()
