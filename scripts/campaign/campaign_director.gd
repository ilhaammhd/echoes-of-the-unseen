class_name CampaignDirector
extends RefCounted
## Invisible Director for the offline campaign.
##
## Selects authored events (content/director_events.json) through explicit, testable rules:
## mode, lap, phase, required/blocking flags, exclusions, max triggers, per-event cooldown,
## a global quiet gap and a per-lap budget. Selection is a seeded weighted roll over
## eligible events sorted by id, so the same seed + state always yields the same event.
## Effects are whitelisted presentation only; the Director can never touch puzzle answers,
## mandatory evidence or exit flags.

const MIN_GAP_SECONDS := 40.0
const MAX_EVENTS_PER_LAP := 3
const RNG_SALT := 0x0E17

var events: Array = []
var rng := RandomNumberGenerator.new()
var _last_any_fire: float = -1000000.0

func setup(event_list: Array, state: CampaignState) -> void:
	events = event_list.duplicate(true)
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["id"]) < str(b["id"]))
	rng.seed = hash("%d|director|%d" % [state.campaign_seed, RNG_SALT])
	var rs := str(state.director.get("rng_state", ""))
	if rs.is_valid_int():
		rng.state = rs.to_int()
	_last_any_fire = -1000000.0
	for k in state.director.get("last_fire", {}).keys():
		_last_any_fire = maxf(_last_any_fire, float(state.director["last_fire"][k]))

func _events_fired_in_lap(state: CampaignState, lap: int) -> int:
	var n := 0
	var prefix := "%d:" % lap
	for h in state.director.get("history", []):
		if str(h).begins_with(prefix):
			n += 1
	return n

func is_eligible(ev: Dictionary, state: CampaignState, lap: int, phase: String, now: float) -> bool:
	if str(ev["mode"]) == "multi":
		return false
	if int(ev["lap"]) != 0 and int(ev["lap"]) != lap:
		return false
	if str(ev["phase"]) != phase:
		return false
	var counts: Dictionary = state.director.get("counts", {})
	if int(counts.get(ev["id"], 0)) >= int(ev["max_triggers"]):
		return false
	var last: Dictionary = state.director.get("last_fire", {})
	if last.has(ev["id"]) and now - float(last[ev["id"]]) < float(ev["cooldown_seconds"]):
		return false
	for f in ev["requires_flags"]:
		if not state.has_flag(str(f)):
			return false
	for f in ev["blocked_by_flags"]:
		if state.has_flag(str(f)):
			return false
	for ex in ev.get("excludes", []):
		if int(counts.get(ex, 0)) > 0:
			return false
	return true

func eligible_events(state: CampaignState, lap: int, phase: String, now: float) -> Array:
	var out: Array = []
	for ev in events:
		if is_eligible(ev, state, lap, phase, now):
			out.append(ev)
	return out

## Picks and records at most one event. Returns {} when nothing is eligible or the budget is spent.
func try_select(state: CampaignState, lap: int, phase: String, now: float) -> Dictionary:
	if now - _last_any_fire < MIN_GAP_SECONDS:
		return {}
	if _events_fired_in_lap(state, lap) >= MAX_EVENTS_PER_LAP:
		return {}
	var pool := eligible_events(state, lap, phase, now)
	if pool.is_empty():
		return {}
	var total := 0.0
	for ev in pool:
		total += float(ev["weight"])
	var roll := rng.randf() * total
	var chosen: Dictionary = pool[pool.size() - 1]
	var acc := 0.0
	for ev in pool:
		acc += float(ev["weight"])
		if roll <= acc:
			chosen = ev
			break
	_record(chosen, state, lap, now)
	return chosen

func _record(ev: Dictionary, state: CampaignState, lap: int, now: float) -> void:
	var counts: Dictionary = state.director.get("counts", {})
	counts[ev["id"]] = int(counts.get(ev["id"], 0)) + 1
	state.director["counts"] = counts
	var last: Dictionary = state.director.get("last_fire", {})
	last[ev["id"]] = now
	state.director["last_fire"] = last
	var hist: Array = state.director.get("history", [])
	hist.append("%d:%s" % [lap, ev["id"]])
	if hist.size() > CampaignState.MAX_DIRECTOR_HISTORY:
		hist = hist.slice(hist.size() - CampaignState.MAX_DIRECTOR_HISTORY)
	state.director["history"] = hist
	state.director["rng_state"] = str(rng.state)
	_last_any_fire = now
