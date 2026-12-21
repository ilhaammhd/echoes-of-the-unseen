class_name PsychologicalDirector
extends Node
## Offline single-player narrative Director.
##
## Rules are data-driven (DirectorEvent): eligibility is a pure function of state, so
## selection is deterministic for a given seed and interaction sequence.
##
## Two independent RNG streams:
## - `rng`         : interaction event selection (part of saved state, reproducible).
## - `ambient_rng` : wall-clock ambient atmosphere; kept separate so idle time can never
##                   change which story events a replay selects.
##
## Loop transitions are COMMITTED before the door animation plays. A save, quit or crash
## during the animation therefore always yields a consistent state.

signal event_triggered(event: DirectorEvent)
signal state_changed(loop_index: int, suspicion: int, clarity: int)
signal objective_updated(objective_text: String)

const SPAWN_POSITION := Vector3(0.0, 0.1, 3.4)
const LOOP_TRANSITION_SEC := 1.85
const ENDING_REVEAL_SEC := 1.5
const AMBIENT_MIN_SEC := 18.0
const AMBIENT_MAX_SEC := 30.0

## Events whose effect is "advance the loop". Used to repair saves written by builds that
## saved mid-transition (loop not yet incremented but the advance event already consumed).
const LOOP_ADVANCE_EVENTS: Dictionary = {
	1: ["l1_door_exit_obedient", "l1_door_exit_defiant"],
	2: ["l2_door_advance"],
	3: ["l3_door_advance"]
}

var game: Node = null
var events: Array[DirectorEvent] = []
var rng := RandomNumberGenerator.new()
var ambient_rng := RandomNumberGenerator.new()
var run_seed: int = 0

var current_loop: int = 1
var suspicion: int = 0
var clarity: int = 0
var step_counter: int = 0
var ended: bool = false
## True when setup() successfully restored a saved run (false = fresh run).
var restored_from_save: bool = false

var flags: Dictionary = {}
var event_history: Array[String] = []
var loop_event_history: Array[String] = []
var last_triggered_step: Dictionary = {}
var replay_log: Array[Dictionary] = []

var _transition_busy: bool = false
var _ambient_timer: float = AMBIENT_MAX_SEC

func setup(main_game: Node, initial_seed: int = 0, saved_state: Dictionary = {}) -> void:
	game = main_game
	events = EventCatalog.load_all_events()
	ended = false
	_transition_busy = false
	var restored := false
	if not saved_state.is_empty():
		restored = deserialize_state(saved_state)
		if not restored:
			push_warning("PsychologicalDirector: saved state rejected; starting a new run.")
	if not restored:
		_reset_run(_resolve_seed(initial_seed))
	restored_from_save = restored
	ambient_rng.seed = run_seed ^ 0x2F5A1D3
	_ambient_timer = ambient_rng.randf_range(AMBIENT_MIN_SEC, AMBIENT_MAX_SEC)
	state_changed.emit(current_loop, suspicion, clarity)
	objective_updated.emit(get_current_objective())

func _resolve_seed(initial_seed: int) -> int:
	if initial_seed != 0:
		return initial_seed
	var custom := int(SettingsManager.get_setting("custom_seed", 0)) if is_instance_valid(SettingsManager) else 0
	if custom != 0:
		return custom
	var generated := int(Time.get_ticks_usec() & 0x7FFFFFFF)
	return generated if generated != 0 else 4040317

func _reset_run(new_seed: int) -> void:
	run_seed = new_seed
	rng.seed = run_seed
	current_loop = 1
	suspicion = 0
	clarity = 0
	step_counter = 0
	flags.clear()
	event_history.clear()
	loop_event_history.clear()
	last_triggered_step.clear()
	replay_log.clear()

## Test helper: replaces the catalog with a custom event list and resets to a fixed seed.
func load_custom_events(custom_list: Array[DirectorEvent], deterministic_seed: int) -> void:
	events = custom_list.duplicate()
	_reset_run(deterministic_seed)

func is_transitioning() -> bool:
	return _transition_busy

# ------------------------------------------------------------------ objectives

func get_current_objective() -> String:
	match current_loop:
		1:
			if not has_flag("phone_answered_l1"):
				return "OBJECTIVE: Answer the ringing rotary telephone on the desk."
			return "OBJECTIVE: Decide whether to obey the Voice and leave through the door, or inspect the room."
		2:
			if not has_flag("phone_answered_l2"):
				return "OBJECTIVE: Answer the telephone again. Something in the room has shifted."
			if not has_flag("l2_clue_found"):
				return "OBJECTIVE: Cross-examine the tube radio or the mirror to expose the contradiction."
			return "OBJECTIVE: Step through the Room 404 doorway."
		3:
			if get_anchor_count() == 3:
				return "OBJECTIVE: All three anchors aligned. Cross the threshold to face the final cycle."
			if not has_flag("door_unlocked_l3"):
				return "OBJECTIVE: Read the journal to align the 3 anchors (Clock, Radio, Mirror) or answer the phone."
			return "OBJECTIVE: Align the 3 reality anchors (%d/3) or use the door." % get_anchor_count()
		_:
			if get_anchor_count() == 3:
				return "OBJECTIVE: Open the door to break the illusion of Room 404."
			return "OBJECTIVE: Align the remaining anchors (%d/3) for the truth, or answer the final call." % get_anchor_count()

# ------------------------------------------------------------------ ambient

## Called every frame by the single-player session (pausable, so it stops while paused).
func tick_ambient(delta: float) -> void:
	if _transition_busy or ended or not is_instance_valid(game):
		return
	_ambient_timer -= delta
	if _ambient_timer > 0.0:
		return
	_ambient_timer = ambient_rng.randf_range(AMBIENT_MIN_SEC, AMBIENT_MAX_SEC)
	match ambient_rng.randi_range(0, 3):
		0:
			_call_game("trigger_light_flicker")
			_say_ambient("THOUGHT", "The overhead filament dims, as if something drew power behind the wall.")
		1:
			AudioEngine.play_sfx("clock_tick", -5.0)
			_say_ambient("THOUGHT", "Across the room, the stopped pendulum clicks once on its own.")
		2:
			if suspicion >= 2 and not has_flag("anchor_mirror"):
				_call_game("set_mirror_state", [0.55, 0.45, 0.15])
				_say_ambient("THOUGHT", "From the corner of your eye, the mirror surface ripples.")
		3:
			AudioEngine.play_sfx("radio_static", -8.0)
			_say_ambient("RADIO", "...03:17... do not trust your first memory of the door...")

# ------------------------------------------------------------------ rules

func has_flag(flag_name: String) -> bool:
	return flags.get(flag_name, false) == true

func set_flag(flag_name: String, val: bool = true) -> void:
	if val:
		flags[flag_name] = true
	else:
		flags.erase(flag_name)

func get_anchor_count() -> int:
	var count := 0
	for f in ["anchor_clock", "anchor_radio", "anchor_mirror"]:
		if has_flag(f):
			count += 1
	return count

func is_event_eligible(ev: DirectorEvent, target_id: String) -> bool:
	if ev.target_id != target_id:
		return false
	if current_loop < ev.min_loop or current_loop > ev.max_loop:
		return false
	if suspicion < ev.min_suspicion or suspicion > ev.max_suspicion:
		return false
	if clarity < ev.min_clarity:
		return false
	if ev.once_per_run and event_history.has(ev.id):
		return false
	if ev.once_per_loop and loop_event_history.has(ev.id):
		return false
	if ev.cooldown_steps > 0 and last_triggered_step.has(ev.id):
		if step_counter - int(last_triggered_step[ev.id]) <= ev.cooldown_steps:
			return false
	for req in ev.required_flags:
		if not req.is_empty() and not has_flag(req):
			return false
	for forb in ev.forbidden_flags:
		if not forb.is_empty() and has_flag(forb):
			return false
	for excl in ev.mutually_exclusive_events:
		if not excl.is_empty() and event_history.has(excl):
			return false
	return true

func get_eligible_events(target_id: String) -> Array[DirectorEvent]:
	var matches: Array[DirectorEvent] = []
	for ev in events:
		if is_event_eligible(ev, target_id):
			matches.append(ev)
	return matches

## Highest priority wins; ties are broken by weighted roll on the seeded `rng`.
func select_event_for_target(target_id: String) -> DirectorEvent:
	var eligible := get_eligible_events(target_id)
	if eligible.is_empty():
		return null
	var highest := -999999
	for ev in eligible:
		highest = maxi(highest, ev.priority)
	var top_tier: Array[DirectorEvent] = []
	var total_weight := 0.0
	for ev in eligible:
		if ev.priority == highest:
			top_tier.append(ev)
			total_weight += maxf(ev.weight, 0.001)
	if top_tier.size() == 1:
		return top_tier[0]
	var roll := rng.randf() * total_weight
	var accum := 0.0
	for ev in top_tier:
		accum += maxf(ev.weight, 0.001)
		if roll <= accum:
			return ev
	return top_tier[top_tier.size() - 1]

func handle_interaction(interaction_id: String) -> DirectorEvent:
	if _transition_busy or ended:
		return null
	step_counter += 1
	var chosen := select_event_for_target(interaction_id)
	if chosen == null:
		push_warning("PsychologicalDirector: no eligible event for '%s' in loop %d." % [interaction_id, current_loop])
		_say("", "Nothing stirs.")
		return null
	_apply_event(chosen, interaction_id)
	return chosen

func _apply_event(ev: DirectorEvent, target_id: String) -> void:
	for f in ev.sets_flags:
		if not f.is_empty():
			set_flag(f, true)
	for cf in ev.clears_flags:
		if not cf.is_empty():
			set_flag(cf, false)

	suspicion = clampi(suspicion + ev.suspicion_delta, 0, 20)
	clarity = clampi(clarity + ev.clarity_delta, 0, 20)
	event_history.append(ev.id)
	loop_event_history.append(ev.id)
	last_triggered_step[ev.id] = step_counter
	replay_log.append({"step": step_counter, "loop": current_loop, "target": target_id, "event_id": ev.id})
	if replay_log.size() > SaveManager.MAX_REPLAY_LOG:
		replay_log.pop_front()

	if not ev.choice_archetype.is_empty():
		SaveManager.record_choice_tendency(ev.choice_archetype, 1)

	_say(ev.speaker, ev.dialogue)
	state_changed.emit(current_loop, suspicion, clarity)
	objective_updated.emit(get_current_objective())
	event_triggered.emit(ev)

	AudioEngine.set_tension_level(clampf(float(suspicion) / 8.0 + float(current_loop - 1) * 0.15, 0.0, 1.0))
	if ev.speaker == "VOICE":
		AudioEngine.play_voice_cadence(true)
	elif ev.speaker == "THOUGHT" and ev.suspicion_delta > 0:
		AudioEngine.play_voice_cadence(false)

	_execute_world_effects(ev.world_effects)

	# Loop advances and endings persist their own (already committed) state.
	if not _transition_busy and not ended and is_instance_valid(game):
		_save_progress()

func _save_progress() -> void:
	var pos := SPAWN_POSITION
	var yaw := 0.0
	if "player" in game and is_instance_valid(game.player):
		pos = game.player.global_position
		yaw = game.player.rotation.y
	SaveManager.save_active_run(serialize_state(), pos, yaw)

func _execute_world_effects(effects: PackedStringArray) -> void:
	for fx in effects:
		match fx:
			"stop_phone_ring":
				_call_game("set_phone_ringing", [false])
			"sfx_phone_pickup":
				AudioEngine.play_sfx("phone_pickup", -4.0)
			"sfx_door_locked":
				AudioEngine.play_sfx("door_locked", -3.0)
			"sfx_clock_tick":
				AudioEngine.play_sfx("clock_tick", -2.0)
			"sfx_radio_static":
				AudioEngine.play_sfx("radio_static", -4.0)
			"sfx_ui_click":
				AudioEngine.play_sfx("ui_click", -6.0)
			"sfx_vote_chime":
				AudioEngine.play_sfx("vote_chime", -3.0)
			"shimmer_mirror":
				_call_game("set_mirror_state", [0.25, 0.1, 0.0])
			"distort_mirror":
				AudioEngine.play_sfx("mirror_glitch", -3.0)
				_call_game("set_mirror_state", [0.75, 0.65, 0.2])
			"crack_mirror":
				AudioEngine.play_sfx("mirror_glitch", -1.5)
				_call_game("set_mirror_state", [0.95, 0.88, 0.85])
			"stabilize_mirror":
				_call_game("set_mirror_state", [0.04, 0.0, 0.0])
			"align_clock_anchor":
				_call_game("set_clock_aligned", [true])
			"flicker_lights":
				_call_game("trigger_light_flicker")
			"pulse_red_light":
				_call_game("pulse_anomaly_light")
			"open_door_and_advance_loop":
				_begin_loop_transition()
			"trigger_ending_lucid":
				_complete_ending("ending_lucid", "LUCID AWAKENING", "You cross-examined the stopped clock, the 104.4 MHz tape and your own reflection. Exposed as a self-made memory loop, Room 404 dissolved into morning light.")
			"trigger_ending_fracture":
				_complete_ending("ending_fracture", "SHATTERED GLASS", "Driven by suspicion and defiance, you pushed the anomaly past its breaking point. The mirror fractured, and your reflection stepped through the doorway in your place.")
			"trigger_ending_cycle":
				_complete_ending("ending_cycle", "THE OBEDIENT ECHO", "Following the Voice to the very end, you stepped into the switchboard booth behind the wall and became the next Voice on the line for a new sleeper.")
			_:
				push_warning("PsychologicalDirector: unknown world effect '%s'." % fx)

func _begin_loop_transition() -> void:
	_transition_busy = true
	AudioEngine.play_sfx("door_creak", -2.0)
	_call_game("set_door_open", [true])
	# Commit first, animate second.
	current_loop += 1
	loop_event_history.clear()
	SaveManager.record_loop_increment()
	SaveManager.save_active_run(serialize_state(), SPAWN_POSITION, 0.0)
	state_changed.emit(current_loop, suspicion, clarity)
	objective_updated.emit(get_current_objective())
	if is_inside_tree():
		# Connected (not awaited) so a freed Director never resumes a stale coroutine.
		get_tree().create_timer(LOOP_TRANSITION_SEC, false).timeout.connect(_finish_loop_transition)
	else:
		_finish_loop_transition()

func _finish_loop_transition() -> void:
	AudioEngine.play_sfx("loop_warp", -2.0)
	_call_game("apply_loop_environment", [current_loop])
	_call_game("reset_room_loop", [current_loop])
	_transition_busy = false

func _complete_ending(ending_id: String, title: String, summary: String) -> void:
	ended = true
	_transition_busy = true
	AudioEngine.play_sfx("door_creak", -2.0)
	_call_game("set_door_open", [true])
	SaveManager.unlock_ending(ending_id)
	if is_inside_tree():
		get_tree().create_timer(ENDING_REVEAL_SEC, false).timeout.connect(_present_ending.bind(ending_id, title, summary))
	else:
		_present_ending(ending_id, title, summary)

func _present_ending(ending_id: String, title: String, summary: String) -> void:
	_transition_busy = false
	_call_game("present_ending", [ending_id, title, summary])

func _call_game(method: String, args: Array = []) -> void:
	if is_instance_valid(game) and game.has_method(method):
		game.callv(method, args)

func _say(speaker: String, line: String) -> void:
	_call_game("show_dialogue", [speaker, line])

func _say_ambient(speaker: String, line: String) -> void:
	if is_instance_valid(game) and game.has_method("show_ambient_dialogue"):
		game.show_ambient_dialogue(speaker, line)

# ------------------------------------------------------------------ persistence

func serialize_state() -> Dictionary:
	return {
		"run_seed": run_seed,
		"rng_state": str(rng.state),
		"current_loop": current_loop,
		"suspicion": suspicion,
		"clarity": clarity,
		"step_counter": step_counter,
		"flags": flags.duplicate(true),
		"event_history": event_history.duplicate(),
		"loop_event_history": loop_event_history.duplicate(),
		"last_triggered_step": last_triggered_step.duplicate(true),
		"replay_log": replay_log.duplicate(true)
	}

## Restores a run. Input is sanitized first; returns false if the snapshot is unusable.
func deserialize_state(raw_state: Dictionary) -> bool:
	var state := SaveManager.sanitize_run_state(raw_state)
	if state.is_empty():
		return false
	run_seed = int(state["run_seed"])
	rng.seed = run_seed
	if state.has("rng_state"):
		rng.state = (state["rng_state"] as String).to_int()
	current_loop = int(state["current_loop"])
	suspicion = int(state["suspicion"])
	clarity = int(state["clarity"])
	step_counter = int(state["step_counter"])
	flags = (state["flags"] as Dictionary).duplicate(true)
	event_history.clear()
	for e in state["event_history"]:
		event_history.append(str(e))
	loop_event_history.clear()
	for le in state["loop_event_history"]:
		loop_event_history.append(str(le))
	last_triggered_step = (state["last_triggered_step"] as Dictionary).duplicate(true)
	replay_log.clear()
	for item in state["replay_log"]:
		replay_log.append(item)
	if repair_interrupted_transition():
		push_warning("PsychologicalDirector: repaired a save written mid loop-transition (now loop %d)." % current_loop)
	return true

## Older builds could save after consuming a loop-advance event but before incrementing
## the loop, leaving the door with no eligible event (soft-lock). Detect and complete it.
func repair_interrupted_transition() -> bool:
	var advance_ids: Array = LOOP_ADVANCE_EVENTS.get(current_loop, [])
	for id in advance_ids:
		var consumed := event_history.has(id) if current_loop == 1 else loop_event_history.has(id)
		if consumed:
			current_loop += 1
			loop_event_history.clear()
			return true
	return false
