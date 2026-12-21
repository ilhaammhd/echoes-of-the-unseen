class_name ContentLoader
extends RefCounted
## Loads and validates authored campaign content (JSON manifests + ChapterLibrary).
## Never evaluates strings. Returns explicit diagnostics instead of failing silently.

const MANIFEST_PATH := "res://content/campaign_manifest.json"
const EVENTS_PATH := "res://content/director_events.json"

const SP_EFFECTS: Array[String] = ["journal_message", "cosmetic_prop_change", "npc_replay", "ambient_change"]
const MP_EFFECTS: Array[String] = ["private_clue", "evidence_challenge"]
const MODES: Array[String] = ["single", "multi", "both"]
## Flags set by the runtime rather than by authored interactions.
const RUNTIME_FLAGS: Array[String] = [
	"puzzle_open", "comparison_in_progress", "quiet_interval_elapsed", "critical_audio_playing",
	"group_claim_submitted", "vote_open", "private_terminal_ready"
]
const KINDS: Array[String] = ["read", "puzzle", "choice", "final_choice", "exit"]

static func load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "missing file %s" % path}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "cannot open %s (error %d)" % [path, FileAccess.get_open_error()]}
	var json := JSON.new()
	var err := json.parse(f.get_as_text())
	f.close()
	if err != OK:
		return {"ok": false, "error": "%s line %d: %s" % [path, json.get_error_line(), json.get_error_message()]}
	if typeof(json.data) != TYPE_DICTIONARY:
		return {"ok": false, "error": "%s root is not an object" % path}
	return {"ok": true, "data": json.data}

## Returns validated single-player-usable events (invalid entries are dropped with an error).
static func load_events() -> Array:
	var res := load_json(EVENTS_PATH)
	if not bool(res["ok"]):
		push_error("ContentLoader: " + str(res["error"]))
		return []
	var out: Array = []
	var errors: Array[String] = []
	for ev in _validate_events(res["data"], errors):
		out.append(ev)
	for e in errors:
		push_error("ContentLoader: " + e)
	return out

static func _validate_events(data: Dictionary, errors: Array[String]) -> Array:
	var out: Array = []
	var ids: Dictionary = {}
	var raw: Variant = data.get("events", [])
	if typeof(raw) != TYPE_ARRAY:
		errors.append("director_events.json: 'events' is not an array")
		return out
	for ev in raw:
		if typeof(ev) != TYPE_DICTIONARY:
			errors.append("director event is not an object")
			continue
		var d: Dictionary = ev
		var id := str(d.get("id", ""))
		if id.is_empty() or ids.has(id):
			errors.append("director event id missing or duplicated: '%s'" % id)
			continue
		ids[id] = true
		var mode := str(d.get("mode", ""))
		var fx := str(d.get("effect_type", ""))
		if not MODES.has(mode):
			errors.append("event %s: invalid mode '%s'" % [id, mode])
			continue
		if not SP_EFFECTS.has(fx) and not MP_EFFECTS.has(fx):
			errors.append("event %s: effect '%s' is not whitelisted" % [id, fx])
			continue
		if d.get("may_modify_required_clues", false) == true:
			errors.append("event %s: may_modify_required_clues must be false" % id)
			continue
		var lap: Variant = d.get("lap", null)
		if lap != null and (typeof(lap) not in [TYPE_INT, TYPE_FLOAT] or int(lap) < 1 or int(lap) > 12):
			errors.append("event %s: lap out of range" % id)
			continue
		out.append({
			"id": id, "mode": mode, "lap": (int(lap) if lap != null else 0),
			"phase": str(d.get("phase", "explore")),
			"requires_flags": _strs(d.get("requires_flags", [])),
			"blocked_by_flags": _strs(d.get("blocked_by_flags", [])),
			"excludes": _strs(d.get("excludes", [])),
			"effect_type": fx,
			"description": str(d.get("description", "")),
			"speaker": str(d.get("speaker", "ECHO")),
			"line": str(d.get("line", "")),
			"weight": maxf(0.01, float(d.get("weight", 1))),
			"max_triggers": maxi(1, int(d.get("max_triggers", 1))),
			"cooldown_seconds": maxf(0.0, float(d.get("cooldown_seconds", 60)))
		})
	return out

static func _strs(v: Variant) -> Array:
	var out: Array = []
	if typeof(v) == TYPE_ARRAY:
		for s in v:
			if typeof(s) == TYPE_STRING and not (s as String).is_empty():
				out.append(s)
	return out

## Flags a chapter can produce through authored interactions, puzzles and choices.
static func producible_flags(ch: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	out[str(ch.get("puzzle_id", "")) + "_solved"] = true
	for it in ch.get("interactables", []):
		for st in it.get("stages", []):
			for f in st.get("sets", []):
				out[str(f)] = true
	for f in ch.get("puzzle_reward", {}).get("sets", []):
		out[str(f)] = true
	var choice: Dictionary = ch.get("choice", {})
	if not choice.is_empty():
		out[str(choice.get("id", "")) + "_made"] = true
		for opt in choice.get("options", []):
			for f in opt.get("sets", []):
				out[str(f)] = true
	if ch.has("final_choice"):
		out["ending_choice_saved"] = true
	return out

## Full content validation. Returns a list of human-readable errors (empty = valid).
static func validate_all() -> Array[String]:
	var errors: Array[String] = []
	var chapters := ChapterLibrary.chapters()
	var lib := ChapterLibrary.evidence_library()

	var man := load_json(MANIFEST_PATH)
	if not bool(man["ok"]):
		errors.append(str(man["error"]))
	else:
		var mch: Array = man["data"].get("chapters", [])
		if mch.size() != chapters.size():
			errors.append("manifest has %d chapters, library has %d" % [mch.size(), chapters.size()])
		var prev_id := ""
		for i in range(mini(mch.size(), chapters.size())):
			var m: Dictionary = mch[i]
			var c: Dictionary = chapters[i]
			if str(m.get("id")) != str(c["id"]):
				errors.append("chapter %d id mismatch: manifest %s vs library %s" % [i + 1, m.get("id"), c["id"]])
			if int(m.get("index", -1)) != i + 1:
				errors.append("chapter %s index should be %d" % [m.get("id"), i + 1])
			var prereq: Variant = m.get("prerequisite_chapter")
			if (prereq == null and i != 0) or (prereq != null and str(prereq) != prev_id):
				errors.append("chapter %s prerequisite should be '%s'" % [m.get("id"), prev_id])
			if str(m.get("puzzle_id")) != str(c["puzzle_id"]):
				errors.append("chapter %s puzzle mismatch" % c["id"])
			var mflags: Array = m.get("exit_flags", [])
			var cflags: Array = c["exit_flags"]
			if mflags.size() != cflags.size() or not mflags.all(func(f: Variant) -> bool: return cflags.has(f)):
				errors.append("chapter %s exit flags differ from manifest" % c["id"])
			prev_id = str(m.get("id"))

	for c in chapters:
		var cid := str(c["id"])
		if not PuzzleLogic.is_known(str(c["puzzle_id"])):
			errors.append("%s: unknown puzzle %s" % [cid, c["puzzle_id"]])
		elif PuzzleLogic.generate(str(c["puzzle_id"]), 1).is_empty():
			errors.append("%s: puzzle failed to generate" % cid)
		var produced := producible_flags(c)
		for f in c["exit_flags"]:
			if not produced.has(f):
				errors.append("%s: exit flag '%s' is unreachable" % [cid, f])
		var ids: Dictionary = {}
		var has_exit := false
		for it in c["interactables"]:
			var iid := str(it["id"])
			if ids.has(iid):
				errors.append("%s: duplicate interactable %s" % [cid, iid])
			ids[iid] = true
			if not KINDS.has(str(it["kind"])):
				errors.append("%s/%s: invalid kind" % [cid, iid])
			if str(it["kind"]) == "exit":
				has_exit = true
			for req in it.get("requires", []):
				if not produced.has(req):
					errors.append("%s/%s: requires unreachable flag '%s'" % [cid, iid, req])
			for st in it.get("stages", []):
				for req in st.get("requires", []):
					if not produced.has(req):
						errors.append("%s/%s: stage requires unreachable flag '%s'" % [cid, iid, req])
				var ev := str(st.get("evidence", ""))
				if not ev.is_empty() and not lib.has(ev):
					errors.append("%s/%s: unknown evidence %s" % [cid, iid, ev])
		if not has_exit:
			errors.append("%s: no exit interactable" % cid)
		if not ids.has(str(c.get("puzzle_station", ""))):
			errors.append("%s: puzzle station missing" % cid)
		var rev := str(c.get("puzzle_reward", {}).get("evidence", ""))
		if not rev.is_empty() and not lib.has(rev):
			errors.append("%s: unknown reward evidence %s" % [cid, rev])
		var choice_kinds := 0
		for it in c["interactables"]:
			if str(it["kind"]) == "choice":
				choice_kinds += 1
		if choice_kinds > 0 and not c.has("choice"):
			errors.append("%s: choice station without a choice definition" % cid)

	var evres := load_json(EVENTS_PATH)
	if not bool(evres["ok"]):
		errors.append(str(evres["error"]))
	else:
		var ev_errors: Array[String] = []
		var events := _validate_events(evres["data"], ev_errors)
		errors.append_array(ev_errors)
		for ev in events:
			if str(ev["mode"]) == "multi" or int(ev["lap"]) == 0:
				continue
			var produced := producible_flags(chapters[int(ev["lap"]) - 1])
			for f in ev["requires_flags"]:
				if not produced.has(f) and not RUNTIME_FLAGS.has(f):
					errors.append("event %s: requires flag '%s' never produced in lap %d" % [ev["id"], f, ev["lap"]])
	return errors
