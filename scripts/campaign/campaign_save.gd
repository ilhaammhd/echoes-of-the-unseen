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

static func _read(path: String) -> Dictionary:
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
	if typeof(d.get("endings")) == TYPE_ARRAY:
		for e in d["endings"]:
			if typeof(e) == TYPE_STRING and ChapterLibrary.ENDING_IDS.has(e) and not (clean["endings"] as Array).has(e):
				(clean["endings"] as Array).append(e)
	var st := CampaignState.from_dict(d.get("run", {}))
	clean["run"] = st.to_dict() if st != null else {}
	return clean

static func load_file() -> Dictionary:
	last_error = ""
	var primary := _read(SAVE_PATH)
	if not primary.is_empty():
		return primary
	var backup := _read(BACKUP_PATH)
	if not backup.is_empty():
		push_warning("CampaignSave: primary save unreadable, restored from backup. " + last_error)
		return backup
	return _default_file()

static func _write(data: Dictionary) -> bool:
	if _blocked():
		return false
	var f := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if f == null:
		push_error("CampaignSave: cannot open temp file (error %d)." % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		push_error("CampaignSave: cannot open user://.")
		return false
	if dir.file_exists(SAVE_PATH.get_file()):
		if dir.file_exists(BACKUP_PATH.get_file()):
			dir.remove(BACKUP_PATH.get_file())
		dir.rename(SAVE_PATH.get_file(), BACKUP_PATH.get_file())
	var err := dir.rename(TEMP_PATH.get_file(), SAVE_PATH.get_file())
	if err != OK:
		push_error("CampaignSave: commit failed (error %d)." % err)
		return false
	return true

static func has_run() -> bool:
	var run: Dictionary = load_file().get("run", {})
	return not run.is_empty() and str(run.get("ending", "")).is_empty()

static func load_run() -> CampaignState:
	var run: Dictionary = load_file().get("run", {})
	if run.is_empty():
		return null
	return CampaignState.from_dict(run)

static func save_run(state: CampaignState) -> bool:
	if state == null:
		return false
	var data := load_file()
	data["run"] = state.to_dict()
	return _write(data)

static func clear_run() -> bool:
	var data := load_file()
	data["run"] = {}
	return _write(data)

static func unlock_ending(ending_id: String) -> bool:
	if not ChapterLibrary.ENDING_IDS.has(ending_id):
		push_error("CampaignSave: unknown ending '%s'." % ending_id)
		return false
	var data := load_file()
	var endings: Array = data["endings"]
	if not endings.has(ending_id):
		endings.append(ending_id)
	data["run"] = {}
	return _write(data)

static func unlocked_endings() -> Array:
	return (load_file().get("endings", []) as Array).duplicate()

static func reset_all() -> void:
	var dir := DirAccess.open("user://")
	if dir:
		for p in [SAVE_PATH, BACKUP_PATH, TEMP_PATH]:
			if dir.file_exists(p.get_file()):
				dir.remove(p.get_file())
