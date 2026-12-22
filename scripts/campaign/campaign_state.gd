class_name CampaignState
extends RefCounted
## Durable state of one Experiment 017 campaign run (offline single-player only).
##
## Evidence is logged as an immutable *view*: the formatted payload is frozen the moment it
## is recorded, so later laps or the Director can never rewrite what the player already saw.
## Authenticity is never stored in the view; it is looked up from ChapterLibrary only for
## the ending recap.

const SCHEMA_VERSION := 1
const MAX_CHAPTER := 12
const MAX_JOURNAL := 400
const MAX_DIRECTOR_HISTORY := 200
const TRUST_KEYS: Array[String] = ["echo", "autonomy", "inquiry", "mara"]

var campaign_seed: int = 0
var chapter: int = 1
var flags: Dictionary = {}
var choices: Dictionary = {}
var trust: Dictionary = {"echo": 0, "autonomy": 0, "inquiry": 0, "mara": 0}
var evidence: Array = []
var journal: Array = []
var puzzle_attempts: Dictionary = {}
var director: Dictionary = {"rng_state": "", "counts": {}, "last_fire": {}, "history": []}
var final_choice: String = ""
var ending: String = ""
var playtime: float = 0.0

static func create(new_seed: int) -> CampaignState:
	var s := CampaignState.new()
	s.campaign_seed = new_seed if new_seed != 0 else 4040317
	return s

# ------------------------------------------------------------------ flags / choices

func has_flag(flag_name: String) -> bool:
	return flags.get(flag_name, false) == true

func has_all(flag_list: Array) -> bool:
	for f in flag_list:
		if not str(f).is_empty() and not has_flag(str(f)):
			return false
	return true

func set_flag(flag_name: String, val: bool = true) -> void:
	if flag_name.is_empty():
		return
	if val:
		flags[flag_name] = true
	else:
		flags.erase(flag_name)

func record_choice(choice_id: String, option_id: String, trust_delta: Dictionary = {}) -> bool:
	if choices.has(choice_id):
		return false
	choices[choice_id] = option_id
	for k in trust_delta.keys():
		if TRUST_KEYS.has(str(k)):
			trust[str(k)] = int(trust.get(str(k), 0)) + int(trust_delta[k])
	return true

# ------------------------------------------------------------------ evidence / journal

func has_evidence(evidence_id: String) -> bool:
	for e in evidence:
		if str(e.get("id", "")) == evidence_id:
			return true
	return false

## Logs an evidence view. Returns false (and changes nothing) if it was already logged.
func add_evidence(evidence_id: String, context: Dictionary) -> bool:
	if has_evidence(evidence_id):
		return false
	var lib := ChapterLibrary.evidence_library()
	if not lib.has(evidence_id):
		lib = MaraLibrary.evidence_library()
	if not lib.has(evidence_id):
		push_error("CampaignState: unknown evidence id '%s'." % evidence_id)
		return false
	var src: Dictionary = lib[evidence_id]
	evidence.append({
		"id": evidence_id,
		"title": str(src["title"]).format(context),
		"source_type": str(src["source_type"]),
		"issuer": str(src["issuer"]),
		"serial": str(src["serial"]).format(context),
		"payload": str(src["payload"]).format(context),
		"echo": bool(src["echo"]),
		"chapter": chapter
	})
	return true

func add_journal(text: String) -> void:
	if text.is_empty():
		return
	journal.append({"chapter": chapter, "text": text})
	if journal.size() > MAX_JOURNAL:
		journal = journal.slice(journal.size() - MAX_JOURNAL)

func fragment_count() -> int:
	var n := 0
	for f in ChapterLibrary.FRAGMENTS:
		if has_evidence(f):
			n += 1
	return n

func corroboration_count() -> int:
	var n := 0
	for c in ChapterLibrary.CORROBORATIONS:
		if has_evidence(c):
			n += 1
	return n

func has_all_fragments() -> bool:
	return fragment_count() == ChapterLibrary.FRAGMENTS.size()

func has_all_corroborations() -> bool:
	return corroboration_count() == ChapterLibrary.CORROBORATIONS.size()

func note_attempt(puzzle_id: String) -> int:
	puzzle_attempts[puzzle_id] = int(puzzle_attempts.get(puzzle_id, 0)) + 1
	return int(puzzle_attempts[puzzle_id])

# ------------------------------------------------------------------ persistence

func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"campaign_seed": campaign_seed,
		"chapter": chapter,
		"flags": flags.duplicate(true),
		"choices": choices.duplicate(true),
		"trust": trust.duplicate(true),
		"evidence": evidence.duplicate(true),
		"journal": journal.duplicate(true),
		"puzzle_attempts": puzzle_attempts.duplicate(true),
		"director": director.duplicate(true),
		"final_choice": final_choice,
		"ending": ending,
		"playtime": playtime
	}

static func _num(v: Variant) -> bool:
	return typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v))

static func _str(v: Variant, max_len: int = 400) -> String:
	return (v as String).substr(0, max_len) if typeof(v) == TYPE_STRING else ""

## Validates untrusted save data. Returns null when the snapshot cannot be used.
static func from_dict(raw: Variant) -> CampaignState:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var r: Dictionary = raw
	if not _num(r.get("schema_version")) or int(r["schema_version"]) < 1 or int(r["schema_version"]) > SCHEMA_VERSION:
		return null
	if not _num(r.get("campaign_seed")) or not _num(r.get("chapter")):
		return null
	var s := CampaignState.new()
	s.campaign_seed = int(r["campaign_seed"])
	s.chapter = clampi(int(r["chapter"]), 1, MAX_CHAPTER)

	var raw_flags: Variant = r.get("flags", {})
	if typeof(raw_flags) == TYPE_DICTIONARY:
		for k in (raw_flags as Dictionary).keys():
			if typeof(k) == TYPE_STRING and raw_flags[k] == true:
				s.flags[k] = true

	var raw_choices: Variant = r.get("choices", {})
	if typeof(raw_choices) == TYPE_DICTIONARY:
		for k in (raw_choices as Dictionary).keys():
			if typeof(k) == TYPE_STRING and typeof(raw_choices[k]) == TYPE_STRING:
				s.choices[k] = _str(raw_choices[k], 64)

	var raw_trust: Variant = r.get("trust", {})
	if typeof(raw_trust) == TYPE_DICTIONARY:
		for k in TRUST_KEYS:
			var tv: Variant = (raw_trust as Dictionary).get(k, 0)
			s.trust[k] = clampi(int(tv), -50, 50) if _num(tv) else 0

	var lib := ChapterLibrary.evidence_library()
	lib.merge(MaraLibrary.evidence_library(), true)
	var seen: Dictionary = {}
	var raw_ev: Variant = r.get("evidence", [])
	if typeof(raw_ev) == TYPE_ARRAY:
		for e in raw_ev:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var eid := _str((e as Dictionary).get("id"), 32)
			if eid.is_empty() or not lib.has(eid) or seen.has(eid):
				continue
			seen[eid] = true
			s.evidence.append({
				"id": eid,
				"title": _str(e.get("title")),
				"source_type": _str(e.get("source_type"), 64),
				"issuer": _str(e.get("issuer"), 64),
				"serial": _str(e.get("serial"), 64),
				"payload": _str(e.get("payload"), 600),
				"echo": e.get("echo", false) == true,
				"chapter": clampi(int(e.get("chapter", 1)) if _num(e.get("chapter")) else 1, 1, MAX_CHAPTER)
			})

	var raw_j: Variant = r.get("journal", [])
	if typeof(raw_j) == TYPE_ARRAY:
		for j in raw_j:
			if typeof(j) == TYPE_DICTIONARY and typeof((j as Dictionary).get("text")) == TYPE_STRING:
				s.journal.append({"chapter": clampi(int(j.get("chapter", 1)) if _num(j.get("chapter")) else 1, 1, MAX_CHAPTER), "text": _str(j["text"], 400)})
		if s.journal.size() > MAX_JOURNAL:
			s.journal = s.journal.slice(s.journal.size() - MAX_JOURNAL)

	var raw_pa: Variant = r.get("puzzle_attempts", {})
	if typeof(raw_pa) == TYPE_DICTIONARY:
		for k in (raw_pa as Dictionary).keys():
			if typeof(k) == TYPE_STRING and PuzzleLogic.is_known(k) and _num(raw_pa[k]):
				s.puzzle_attempts[k] = clampi(int(raw_pa[k]), 0, 9999)

	var raw_d: Variant = r.get("director", {})
	if typeof(raw_d) == TYPE_DICTIONARY:
		var d: Dictionary = raw_d
		var rs: Variant = d.get("rng_state", "")
		s.director["rng_state"] = rs if typeof(rs) == TYPE_STRING and ((rs as String).is_empty() or (rs as String).is_valid_int()) else ""
		var counts: Dictionary = {}
		if typeof(d.get("counts")) == TYPE_DICTIONARY:
			for k in (d["counts"] as Dictionary).keys():
				if typeof(k) == TYPE_STRING and _num(d["counts"][k]):
					counts[k] = clampi(int(d["counts"][k]), 0, 99)
		s.director["counts"] = counts
		var last: Dictionary = {}
		if typeof(d.get("last_fire")) == TYPE_DICTIONARY:
			for k in (d["last_fire"] as Dictionary).keys():
				if typeof(k) == TYPE_STRING and _num(d["last_fire"][k]):
					last[k] = float(d["last_fire"][k])
		s.director["last_fire"] = last
		var hist: Array = []
		if typeof(d.get("history")) == TYPE_ARRAY:
			for h in d["history"]:
				if typeof(h) == TYPE_STRING:
					hist.append(_str(h, 64))
		if hist.size() > MAX_DIRECTOR_HISTORY:
			hist = hist.slice(hist.size() - MAX_DIRECTOR_HISTORY)
		s.director["history"] = hist

	s.final_choice = _str(r.get("final_choice"), 32)
	var end_id := _str(r.get("ending"), 32)
	s.ending = end_id if (ChapterLibrary.ENDING_IDS.has(end_id) or MaraLibrary.ENDING_IDS.has(end_id)) else ""
	s.playtime = maxf(0.0, float(r["playtime"])) if _num(r.get("playtime")) else 0.0
	return s
