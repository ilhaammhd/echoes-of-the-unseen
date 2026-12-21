class_name PsychologicalDirector
extends Node

signal event_triggered(event: DirectorEvent)
signal state_changed(loop_index: int, suspicion: int, clarity: int)
signal objective_updated(objective_text: String)

var game: Node = null
var events: Array[DirectorEvent] = []
var rng := RandomNumberGenerator.new()
var run_seed: int = 0

var current_loop: int = 1
var suspicion: int = 0
var clarity: int = 0
var step_counter: int = 0
var _ambient_timer: float = 18.0

var flags: Dictionary = {}
var event_history: Array[String] = []
var loop_event_history: Array[String] = []
var last_triggered_step: Dictionary = {}
var replay_log: Array[Dictionary] = []
var _transition_busy: bool = false

func setup(main_game: Node, initial_seed: int = 0, saved_state: Dictionary = {}) -> void:
	game = main_game
	events = EventCatalog.load_all_events()
	if not saved_state.is_empty():
		deserialize_state(saved_state)
	else:
		if initial_seed != 0:
			run_seed = initial_seed
		else:
			var custom := int(SettingsManager.get_setting("custom_seed", 0)) if is_instance_valid(SettingsManager) else 0
			run_seed = custom if custom != 0 else int(Time.get_ticks_usec() & 0x7FFFFFFF)
		if run_seed == 0:
			run_seed = 4040317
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
	_ambient_timer = rng.randf_range(16.0, 26.0)
	state_changed.emit(current_loop, suspicion, clarity)
	objective_updated.emit(get_current_objective())

func load_custom_events(custom_list: Array[DirectorEvent], deterministic_seed: int) -> void:
	events = custom_list.duplicate()
	run_seed = deterministic_seed
	rng.seed = deterministic_seed
	current_loop = 1
	suspicion = 0
	clarity = 0
	step_counter = 0
	flags.clear()
	event_history.clear()
	loop_event_history.clear()
	last_triggered_step.clear()
	replay_log.clear()

func get_current_objective() -> String:
	match current_loop:
		1:
			if not has_flag("phone_answered_l1"):
				return "OBJECTIVE: Answer the ringing rotary telephone on the desk."
			return "OBJECTIVE: Decide whether to obey the Voice and exit through the door, or inspect the room."
		2:
			if not has_flag("phone_answered_l2"):
				return "OBJECTIVE: Answer the telephone again — something in the room has shifted."
			if not has_flag("l2_clue_found"):
				return "OBJECTIVE: Cross-examine the tube radio or tarnished mirror to expose the contradiction."
			return "OBJECTIVE: Step through the Room 404 doorway."
		3:
			if get_anchor_count() == 3:
				return "OBJECTIVE: All three anchors aligned. Cross the threshold to confront the final cycle."
			if not has_flag("door_unlocked_l3"):
				return "OBJECTIVE: Read the journal to align the 3 anchors (Clock, Radio, Mirror) or answer the phone."
			return "OBJECTIVE: Align the 3 reality anchors (" + str(get_anchor_count()) + "/3) or use the door."
		_:
			if get_anchor_count() == 3:
				return "OBJECTIVE: Open the door to break the illusion of Room 404."
			return "OBJECTIVE: Align remaining anchors (" + str(get_anchor_count()) + "/3) for the truth, or answer the final call."

func tick_ambient(delta: float) -> void:
	if _transition_busy or not is_instance_valid(game):
		return
	_ambient_timer -= delta
	if _ambient_timer > 0.0:
		return
	_ambient_timer = rng.randf_range(18.0, 30.0)
	var roll := rng.randi_range(0, 3)
	match roll:
		0:
			if game.has_method("trigger_light_flicker"):
				game.trigger_light_flicker()
			_say("THOUGHT", "The overhead filament dims momentarily, as if something drew power behind the wall.")
		1:
			if is_instance_valid(AudioEngine):
				AudioEngine.play_sfx("clock_tick", -5.0)
			_say("THOUGHT", "From across the room, the stopped pendulum clicks once on its own.")
		2:
			if suspicion >= 2 and game.has_method("set_mirror_state") and not has_flag("anchor_mirror"):
				game.set_mirror_state(0.55, 0.45, 0.15)
				_say("THOUGHT", "Out of the corner of your eye, the mirror surface ripples.")
		3:
			if is_instance_valid(AudioEngine):
				AudioEngine.play_sfx("radio_static", -8.0)
			_say("RADIO", "...03:17... do not trust your first memory of the door...")

func has_flag(flag_name: String) -> bool:
	return bool(flags.get(flag_name, false))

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
		var elapsed := step_counter - int(last_triggered_step[ev.id])
		if elapsed <= ev.cooldown_steps:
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

func select_event_for_target(target_id: String) -> DirectorEvent:
	var eligible := get_eligible_events(target_id)
	if eligible.is_empty():
		return null
	var highest_priority := -999999
	for ev in eligible:
		if ev.priority > highest_priority:
			highest_priority = ev.priority
	var top_tier: Array[DirectorEvent] = []
	var total_weight := 0.0
	for ev in eligible:
		if ev.priority == highest_priority:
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
	if _transition_busy:
		return null
	step_counter += 1
	var chosen := select_event_for_target(interaction_id)
	if chosen == null:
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
	replay_log.append({
		"step": step_counter,
		"loop": current_loop,
		"target": target_id,
		"event_id": ev.id
	})

	if not ev.choice_archetype.is_empty() and is_instance_valid(SaveManager):
		SaveManager.record_choice_tendency(ev.choice_archetype, 1)

	_say(ev.speaker, ev.dialogue)
	state_changed.emit(current_loop, suspicion, clarity)
	objective_updated.emit(get_current_objective())
	event_triggered.emit(ev)

	if is_instance_valid(AudioEngine):
		AudioEngine.set_tension_level(clampf(float(suspicion) / 8.0 + float(current_loop - 1) * 0.15, 0.0, 1.0))
		if ev.speaker == "VOICE":
			AudioEngine.play_voice_cadence(true)
		elif ev.speaker == "THOUGHT" and ev.suspicion_delta > 0:
			AudioEngine.play_voice_cadence(false)

	_execute_world_effects(ev.world_effects)

	if is_instance_valid(game) and not _is_ending_effect_list(ev.world_effects):
		var p_pos := Vector3(0.0, 0.1, 3.4)
		var p_yaw := 0.0
		if "player" in game and is_instance_valid(game.player):
			p_pos = game.player.global_position
			p_yaw = game.player.rotation.y
		SaveManager.save_active_run(serialize_state(), p_pos, p_yaw)

func _is_ending_effect_list(effects: PackedStringArray) -> bool:
	for fx in effects:
		if fx.begins_with("trigger_ending_"):
			return true
	return false

func _execute_world_effects(effects: PackedStringArray) -> void:
	if not is_instance_valid(game):
		return
	for fx in effects:
		match fx:
			"stop_phone_ring":
				if game.has_method("set_phone_ringing"):
					game.set_phone_ringing(false)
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
				if game.has_method("set_mirror_state"):
					game.set_mirror_state(0.25, 0.1, 0.0)
			"distort_mirror":
				AudioEngine.play_sfx("mirror_glitch", -3.0)
				if game.has_method("set_mirror_state"):
					game.set_mirror_state(0.75, 0.65, 0.2)
			"crack_mirror":
				AudioEngine.play_sfx("mirror_glitch", -1.5)
				if game.has_method("set_mirror_state"):
					game.set_mirror_state(0.95, 0.88, 0.85)
			"stabilize_mirror":
				if game.has_method("set_mirror_state"):
					game.set_mirror_state(0.04, 0.0, 0.0)
			"align_clock_anchor":
				if game.has_method("set_clock_aligned"):
					game.set_clock_aligned(true)
			"flicker_lights":
				if game.has_method("trigger_light_flicker"):
					game.trigger_light_flicker()
			"pulse_red_light":
				if game.has_method("pulse_anomaly_light"):
					game.pulse_anomaly_light()
			"open_door_and_advance_loop":
				_advance_loop_sequence()
			"trigger_ending_lucid":
				_complete_ending("ending_lucid", "LUCID AWAKENING", "You cross-examined the stopped clock, the 104.4 MHz tape log, and your own reflection. Exposed as a self-inflicted memory loop, Room 404 dissolved into morning light.")
			"trigger_ending_fracture":
				_complete_ending("ending_fracture", "SHATTERED GLASS", "Driven by mounting suspicion and defiance, you pushed the anomaly past its breaking point. The mirror fractured — and your reflection stepped through the doorway in your place.")
			"trigger_ending_cycle":
				_complete_ending("ending_cycle", "THE OBEDIENT ECHO", "Following the Voice's instructions to the very end, you stepped into the switchboard booth behind the wall — becoming the next Voice on the line for a new sleeper.")

func _advance_loop_sequence() -> void:
	_transition_busy = true
	AudioEngine.play_sfx("door_creak", -2.0)
	if is_instance_valid(game) and game.has_method("set_door_open"):
		game.set_door_open(true)
	await get_tree().create_timer(1.85).timeout
	if not is_instance_valid(game):
		_transition_busy = false
		return
	AudioEngine.play_sfx("loop_warp", -2.0)
	current_loop += 1
	loop_event_history.clear()
	SaveManager.record_loop_increment()
	state_changed.emit(current_loop, suspicion, clarity)
	objective_updated.emit(get_current_objective())
	if game.has_method("apply_loop_environment"):
		game.apply_loop_environment(current_loop)
	if game.has_method("reset_room_loop"):
		game.reset_room_loop(current_loop)
	SaveManager.save_active_run(serialize_state(), Vector3(0.0, 0.1, 3.4), 0.0)
	_transition_busy = false

func _complete_ending(ending_id: String, title: String, summary: String) -> void:
	_transition_busy = true
	AudioEngine.play_sfx("door_creak", -2.0)
	if is_instance_valid(game) and game.has_method("set_door_open"):
		game.set_door_open(true)
	SaveManager.unlock_ending(ending_id)
	await get_tree().create_timer(1.5).timeout
	_transition_busy = false
	if is_instance_valid(game) and game.has_method("present_ending"):
		game.present_ending(ending_id, title, summary)

func _say(speaker: String, line: String) -> void:
	if not is_instance_valid(game):
		return
	if game.has_method("show_dialogue"):
		game.show_dialogue(speaker, line)
	elif game.has_method("show_message"):
		var prefix := (speaker + ": ") if not speaker.is_empty() else ""
		game.show_message(prefix + line)

func serialize_state() -> Dictionary:
	return {
		"run_seed": run_seed,
		"rng_state": rng.state,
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

func deserialize_state(state: Dictionary) -> void:
	run_seed = int(state.get("run_seed", 4040317))
	rng.seed = run_seed
	if state.has("rng_state"):
		rng.state = int(state["rng_state"])
	current_loop = int(state.get("current_loop", 1))
	suspicion = int(state.get("suspicion", 0))
	clarity = int(state.get("clarity", 0))
	step_counter = int(state.get("step_counter", 0))
	flags = (state.get("flags", {}) as Dictionary).duplicate(true)
	event_history.clear()
	for e in state.get("event_history", []):
		event_history.append(str(e))
	loop_event_history.clear()
	for le in state.get("loop_event_history", []):
		loop_event_history.append(str(le))
	last_triggered_step = (state.get("last_triggered_step", {}) as Dictionary).duplicate(true)
	replay_log.clear()
	for item in state.get("replay_log", []):
		if typeof(item) == TYPE_DICTIONARY:
			replay_log.append(item)
