class_name CampaignSave
extends RefCounted
## Atomic, validated persistence for the Experiment 017 campaign (user://campaign_save.json).
## Separate from the Room 404 prologue save so the two can never corrupt each other.
## Refuses all writes while a multiplayer session is active.

const SAVE_PATH := "user://campaign_save.json"
const BACKUP_PATH := "user://campaign_save.json.bak"
const TEMP_PATH := "user://campaign_save.json.tmp"
const FILE_VERSION := 1

static var last_error: String = ""

static func _blocked() -> bool:
	return is_instance_valid(GameManager) and GameManager.current_mode == GameManager.Mode.MULTIPLAYER

static func _default_file() -> Dictionary:
	return {"version": FILE_VERSION, "endings": [], "run": {}}

static func _paths(slot: String) -> Array[String]:
	if slot == "mara":
		return ["user://mara_save.json", "user://mara_save.json.bak", "user://mara_save.json.tmp"]
	return [SAVE_PATH, BACKUP_PATH, TEMP_PATH]

static func _valid_endings(slot: String) -> Array[String]:
	return MaraLibrary.ENDING_IDS if slot == "mara" else ChapterLibrary.ENDING_IDS

static func _read(path: String, slot: String = "main") -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		last_error = "Campaign save unreadable (line %d: %s)." % [json.get_error_line(), json.get_error_message()]
		return {}
	var d: Dictionary = json.data
	if typeof(d.get("version")) not in [TYPE_INT, TYPE_FLOAT] or int(d["version"]) != FILE_VERSION:
		last_error = "Campaign save has an unsupported version."
		return {}
	var clean := _default_file()
	var valid_ends := _valid_endings(slot)
	if typeof(d.get("endings")) == TYPE_ARRAY:
		for e in d["endings"]:
			if typeof(e) == TYPE_STRING and valid_ends.has(e) and not (clean["endings"] as Array).has(e):
				(clean["endings"] as Array).append(e)
	var st := CampaignState.from_dict(d.get("run", {}))
	clean["run"] = st.to_dict() if st != null else {}
	return clean

static func load_file(slot: String = "main") -> Dictionary:
	last_error = ""
	var ps := _paths(slot)
	var primary := _read(ps[0], slot)
	if not primary.is_empty():
		return primary
	var backup := _read(ps[1], slot)
	if not backup.is_empty():
		push_warning("CampaignSave: primary save unreadable, restored from backup. " + last_error)
		return backup
	return _default_file()

static func _write(data: Dictionary, slot: String = "main") -> bool:
	if _blocked():
		return false
	var ps := _paths(slot)
	var f := FileAccess.open(ps[2], FileAccess.WRITE)
	if f == null:
		push_error("CampaignSave: cannot open temp file (error %d)." % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		push_error("CampaignSave: cannot open user://.")
		return false
	if dir.file_exists(ps[0].get_file()):
		if dir.file_exists(ps[1].get_file()):
			dir.remove(ps[1].get_file())
		dir.rename(ps[0].get_file(), ps[1].get_file())
	var err := dir.rename(ps[2].get_file(), ps[0].get_file())
	if err != OK:
		push_error("CampaignSave: commit failed (error %d)." % err)
		return false
	return true

static func has_run(slot: String = "main") -> bool:
	var run: Dictionary = load_file(slot).get("run", {})
	return not run.is_empty() and str(run.get("ending", "")).is_empty()

static func load_run(slot: String = "main") -> CampaignState:
	var run: Dictionary = load_file(slot).get("run", {})
	if run.is_empty():
		return null
	return CampaignState.from_dict(run)

static func save_run(state: CampaignState, slot: String = "main") -> bool:
	if state == null:
		return false
	var data := load_file(slot)
	data["run"] = state.to_dict()
	return _write(data, slot)

static func clear_run(slot: String = "main") -> bool:
	var data := load_file(slot)
	data["run"] = {}
	return _write(data, slot)

static func unlock_ending(ending_id: String, slot: String = "main") -> bool:
	if not _valid_endings(slot).has(ending_id):
		push_error("CampaignSave: unknown ending '%s'." % ending_id)
		return false
	var data := load_file(slot)
	var endings: Array = data["endings"]
	if not endings.has(ending_id):
		endings.append(ending_id)
	data["run"] = {}
	return _write(data, slot)

static func unlocked_endings(slot: String = "main") -> Array:
	return (load_file(slot).get("endings", []) as Array).duplicate()

static func reset_all(slot: String = "main") -> void:
	var dir := DirAccess.open("user://")
	if dir:
		for p in _paths(slot):
			if dir.file_exists(p.get_file()):
				dir.remove(p.get_file())
