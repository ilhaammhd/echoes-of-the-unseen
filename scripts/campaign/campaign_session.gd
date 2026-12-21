class_name CampaignSession
extends Node
## Offline 12-lap Experiment 017 single-player campaign controller.
## Coordinates ChapterWorld, local Player, PuzzleLogic, CampaignDirector,
## CampaignState/CampaignSave, and the Puzzle/Choice/Journal modal overlays.
## PROCESS_MODE_PAUSABLE so opening the pause menu pauses gameplay and Director timers.

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const DIRECTOR_TICK_SEC := 12.0

var world: ChapterWorld
var hud: GameHud
var player: CharacterBody3D
var state: CampaignState
var director: CampaignDirector

var _chapter_def: Dictionary = {}
var _puzzle_variant: Dictionary = {}
var _context: Dictionary = {}
var _dialogue_queue: Array = []
var _dialogue_timer: float = 0.0
var _director_timer: float = DIRECTOR_TICK_SEC
var _active_modal: Control = null
var _transition_busy: bool = false
var _noncanonical_replay: bool = false

func setup(p_world: ChapterWorld, p_hud: GameHud, replay_chapter: int = 0) -> void:
	name = "CampaignSession"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	world = p_world
	hud = p_hud
	_noncanonical_replay = replay_chapter > 0

	player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.interaction_requested.connect(_on_interaction_requested)
	player.focus_changed.connect(func(id: String, verb: String) -> void: hud.update_prompt(id, verb))

	if replay_chapter > 0:
		state = CampaignState.create(_resolve_seed())
		state.chapter = clampi(replay_chapter, 1, ChapterLibrary.chapters().size())
		# Pre-populate prior fragments so later chapters (e.g. Lap 10/11/12) are solvable in replay
		for i in range(1, state.chapter):
			if i == 1: state.add_evidence("F1", _base_context(state.campaign_seed))
			elif i == 3: state.add_evidence("F2", _base_context(state.campaign_seed))
			elif i == 4: state.add_evidence("F3", _base_context(state.campaign_seed))
			elif i == 7: state.add_evidence("F4", _base_context(state.campaign_seed))
			elif i == 9: state.add_evidence("F5", _base_context(state.campaign_seed))
	elif not GameManager.campaign_start_fresh and CampaignSave.has_run():
		state = CampaignSave.load_run()
		if state == null:
			state = CampaignState.create(_resolve_seed())
	else:
		state = CampaignState.create(_resolve_seed())
		CampaignSave.save_run(state)

	director = CampaignDirector.new()
	director.setup(ContentLoader.load_events(), state)

	hud.touch_controls.set_drawer_button("JOURNAL", true)
	hud.set_controls_hint("WASD MOVE  |  MOUSE LOOK  |  E INTERACT  |  TAB JOURNAL  |  ESC MENU")

	_load_current_chapter(false)

func _resolve_seed() -> int:
	var custom := int(SettingsManager.get_setting("custom_seed", 0)) if is_instance_valid(SettingsManager) else 0
	if custom != 0:
		return custom
	var generated := int(Time.get_ticks_usec() & 0x7FFFFFFF)
	return generated if generated != 0 else 4040317

func _base_context(seed_val: int) -> Dictionary:
	var anc := PuzzleLogic.anchors(seed_val)
	return {
		"seal_gap": str(anc["seal_gap"]),
		"counter": str(anc["counter"]),
		"ledger_code": str(anc["ledger_code"]),
		"phone_order": "A-B-C",
		"true_order": "B-A-C",
		"footage_order": "relay -> drawer -> seal",
		"reflection_pattern": "TRIANGLE CIRCLE SQUARE CROSS",
		"diagram_order": "K1 -> K2 -> K3",
		"plate_A": "", "plate_B": "", "plate_C": ""
	}

func _build_chapter_context(ch: Dictionary, variant: Dictionary) -> Dictionary:
	var ctx := _base_context(state.campaign_seed)
	var vctx: Dictionary = variant.get("context", {})
	for k in vctx.keys():
		ctx[str(k)] = str(vctx[k])
	if str(ch.get("puzzle_id", "")) == "lap01_sequence":
		for item in variant.get("items", []):
			var iid := str(item["id"])
			var lbl := str(item["label"])
			var parts := lbl.split("|")
			var notch_txt := parts[1].strip_edges().split(" ")[0] if parts.size() > 1 else ""
			ctx["plate_" + iid] = "[%s]" % notch_txt
	return ctx

func _load_current_chapter(with_fade: bool) -> void:
	_chapter_def = ChapterLibrary.get_chapter(state.chapter)
	if _chapter_def.is_empty():
		return
	var pid := str(_chapter_def["puzzle_id"])
	_puzzle_variant = PuzzleLogic.generate(pid, state.campaign_seed)
	_context = _build_chapter_context(_chapter_def, _puzzle_variant)

	var apply_fn := func() -> void:
		world.load_chapter(_chapter_def, _context)
		var sp: Array = _chapter_def.get("spawn", [0.0, 3.0])
		player.reset_view(Vector3(float(sp[0]), 0.1, float(sp[1])), deg_to_rad(float(_chapter_def.get("spawn_yaw", 0.0))))
		if state.has_flag("phone_answered"):
			world.set_phone_ringing(false)
		_refresh_hud()
		_queue_lines(_chapter_def.get("intro", []))
		_transition_busy = false

	if with_fade:
		_transition_busy = true
		hud.fade_transition(apply_fn)
	else:
		apply_fn.call()

func _process(delta: float) -> void:
	if state != null and not _transition_busy and state.ending.is_empty():
		state.playtime += delta
	if not _dialogue_queue.is_empty():
		_dialogue_timer -= delta
		if _dialogue_timer <= 0.0:
			_pop_dialogue()
	if not _transition_busy and _active_modal == null and state != null and state.ending.is_empty():
		_director_timer -= delta
		if _director_timer <= 0.0:
			_director_timer = DIRECTOR_TICK_SEC
			_tick_director()

func _tick_director() -> void:
	state.set_flag("quiet_interval_elapsed", state.playtime >= 25.0)
	var ev := director.try_select(state, state.chapter, "explore", state.playtime)
	if ev.is_empty():
		return
	var fx := str(ev.get("effect_type", ""))
	match fx:
		"journal_message":
			var line := str(ev.get("line", ev.get("description", ""))).format(_context)
			hud.show_ambient_dialogue(str(ev.get("speaker", "ECHO")), line)
			state.add_journal("[ECHO] " + line)
		"cosmetic_prop_change":
			world.trigger_cosmetic_shift()
			hud.show_ambient_dialogue(str(ev.get("speaker", "THOUGHT")), str(ev.get("line", "")))
		"npc_replay":
			world.trigger_npc_replay()
			hud.show_ambient_dialogue(str(ev.get("speaker", "THOUGHT")), str(ev.get("line", "")))
		"ambient_change":
			world.trigger_ambient_silence()
			hud.show_ambient_dialogue(str(ev.get("speaker", "THOUGHT")), str(ev.get("line", "")))
	_persist()

func _queue_lines(lines: Array) -> void:
	_dialogue_queue.clear()
	for pair in lines:
		if typeof(pair) == TYPE_ARRAY and (pair as Array).size() >= 2:
			_dialogue_queue.append([str(pair[0]), str(pair[1]).format(_context)])
	if not _dialogue_queue.is_empty():
		_pop_dialogue()

func _pop_dialogue() -> void:
	if _dialogue_queue.is_empty():
		return
	var pair: Array = _dialogue_queue.pop_front()
	hud.show_dialogue(str(pair[0]), str(pair[1]))
	if str(pair[0]) in ["ECHO", "IRIS", "MARA", "VALE"]:
		AudioEngine.play_voice_cadence(str(pair[0]) in ["IRIS", "ECHO"])
	_dialogue_timer = 4.2

func get_current_objective() -> String:
	for pair in _chapter_def.get("objectives", []):
		var flag := str(pair[0])
		var text := str(pair[1])
		if flag.is_empty() or not state.has_flag(flag):
			return text
	return "Proceed to the exit."

func _refresh_hud() -> void:
	var tag := " [REPLAY]" if _noncanonical_replay else ""
	hud.set_status("LAP %02d/12 — %s%s  |  FRAGMENTS %d/5  |  C %d/3" % [
		state.chapter, str(_chapter_def.get("title", "")).to_upper(), tag, state.fragment_count(), state.corroboration_count()
	])
	hud.set_objective("OBJECTIVE: " + get_current_objective())

func set_controls_locked(locked: bool) -> void:
	if is_instance_valid(player):
		player.controls_locked = locked or _active_modal != null

func get_local_controller() -> Node:
	return player

func save_before_exit() -> void:
	_persist()

func _persist() -> void:
	if not _noncanonical_replay and state != null and state.ending.is_empty():
		CampaignSave.save_run(state)

# ------------------------------------------------------------------ interactions

func _find_interactable(interaction_id: String) -> Dictionary:
	for it in _chapter_def.get("interactables", []):
		if str(it["id"]) == interaction_id:
			return it
	return {}

func _on_interaction_requested(interaction_id: String) -> void:
	if _transition_busy or _active_modal != null or not state.ending.is_empty():
		return
	var it := _find_interactable(interaction_id)
	if it.is_empty():
		return
	var reqs: Array = it.get("requires", [])
	if not state.has_all(reqs):
		AudioEngine.play_sfx("door_locked", -4.0)
		hud.show_dialogue("THOUGHT", str(it.get("locked", "Not yet.")).format(_context))
		return

	match str(it.get("kind", "read")):
		"read":
			_handle_read(it)
		"puzzle":
			_open_puzzle()
		"choice":
			_open_chapter_choice()
		"final_choice":
			_open_final_choice()
		"exit":
			_handle_exit(it)

func _handle_read(it: Dictionary) -> void:
	AudioEngine.play_sfx("ui_click", -5.0)
	if bool(it.get("ringing", false)):
		world.set_phone_ringing(false)
		AudioEngine.play_sfx("phone_pickup", -3.0)
	var played := false
	for st in it.get("stages", []):
		if not state.has_all(st.get("requires", [])):
			continue
		var sets: Array = st.get("sets", [])
		if not sets.is_empty() and state.has_all(sets):
			continue
		for f in sets:
			state.set_flag(str(f), true)
		var ev_id := str(st.get("evidence", ""))
		if not ev_id.is_empty():
			state.add_evidence(ev_id, _context)
		var jtxt := str(st.get("journal", "")).format(_context)
		if not jtxt.is_empty():
			state.add_journal(jtxt)
		_queue_lines(st.get("lines", []))
		played = true
		break
	if not played:
		_queue_lines(it.get("repeat", [["THOUGHT", "Nothing else to note."]]))
	_refresh_hud()
	_persist()

func _open_puzzle() -> void:
	var pid := str(_chapter_def["puzzle_id"])
	if state.has_flag(pid + "_solved"):
		hud.show_dialogue("THOUGHT", "Already solved.")
		return
	var modal := PuzzleModal.new()
	modal.setup(PuzzleLogic.public_view(_puzzle_variant))
	modal.closed.connect(_close_modal)
	modal.hint_requested.connect(func() -> void:
		var att := int(state.puzzle_attempts.get(pid, 0))
		modal.show_hint(PuzzleLogic.hint(_puzzle_variant, att))
	)
	modal.submitted.connect(func(sub: Variant) -> void: _on_puzzle_submitted(modal, pid, sub))
	_show_modal(modal)

func _on_puzzle_submitted(modal: PuzzleModal, pid: String, sub: Variant) -> void:
	if PuzzleLogic.validate(_puzzle_variant, sub):
		AudioEngine.play_sfx("vote_chime", -2.0)
		state.set_flag(pid + "_solved", true)
		var rew: Dictionary = _chapter_def.get("puzzle_reward", {})
		for f in rew.get("sets", []):
			state.set_flag(str(f), true)
		var ev_id := str(rew.get("evidence", ""))
		if not ev_id.is_empty():
			state.add_evidence(ev_id, _context)
		var jtxt := str(rew.get("journal", "")).format(_context)
		if not jtxt.is_empty():
			state.add_journal(jtxt)
		_close_modal()
		_queue_lines(rew.get("lines", [["THOUGHT", "Verified."]]))
		_refresh_hud()
		_persist()
	else:
		AudioEngine.play_sfx("door_locked", -3.0)
		var att := state.note_attempt(pid)
		var sc := PuzzleLogic.score(_puzzle_variant, sub)
		modal.show_feedback("Not quite (%d correct). Check your journal and try again." % sc, true)
		if att >= 2:
			modal.show_hint(PuzzleLogic.hint(_puzzle_variant, att - 2))
		_persist()

func _open_chapter_choice() -> void:
	var ch_def: Dictionary = _chapter_def.get("choice", {})
	if ch_def.is_empty():
		return
	var cid := str(ch_def["id"])
	if state.choices.has(cid):
		hud.show_dialogue("THOUGHT", "I already made that call.")
		return
	var modal := ChoiceModal.new()
	modal.setup("DECISION", str(ch_def["prompt"]), ch_def["options"])
	modal.closed.connect(_close_modal)
	modal.option_chosen.connect(func(oid: String) -> void:
		for opt in ch_def["options"]:
			if str(opt["id"]) == oid:
				state.record_choice(cid, oid, opt.get("trust", {}))
				state.set_flag(cid + "_made", true)
				for f in opt.get("sets", []):
					state.set_flag(str(f), true)
				var ev_id := str(opt.get("evidence", ""))
				if not ev_id.is_empty():
					state.add_evidence(ev_id, _context)
				var jtxt := str(opt.get("journal", "")).format(_context)
				if not jtxt.is_empty():
					state.add_journal(jtxt)
				_close_modal()
				_queue_lines(opt.get("lines", []))
				_refresh_hud()
				_persist()
				return
	)
	_show_modal(modal)

func _open_final_choice() -> void:
	var fc: Dictionary = _chapter_def.get("final_choice", {})
	if fc.is_empty():
		return
	var modal := ChoiceModal.new()
	modal.setup("THE FINAL DECISION", str(fc["prompt"]), fc["options"], state)
	modal.closed.connect(_close_modal)
	modal.option_chosen.connect(func(oid: String) -> void:
		state.final_choice = oid
		state.set_flag("ending_choice_saved", true)
		state.add_journal("Final decision committed: " + oid.to_upper())
		_close_modal()
		hud.show_dialogue("ECHO", "Decision recorded. Walk to the last door.")
		_refresh_hud()
		_persist()
	)
	_show_modal(modal)

func _handle_exit(it: Dictionary) -> void:
	var exits: Array = _chapter_def.get("exit_flags", [])
	if not state.has_all(exits):
		AudioEngine.play_sfx("door_locked", -3.0)
		hud.show_dialogue("THOUGHT", str(it.get("locked", "The exit is still sealed.")).format(_context))
		return
	AudioEngine.play_sfx("door_creak", -2.0)
	if state.chapter >= ChapterLibrary.chapters().size():
		_resolve_ending()
	else:
		state.chapter += 1
		_persist()
		AudioEngine.play_sfx("loop_warp", -4.0)
		_load_current_chapter(true)

func _resolve_ending() -> void:
	var choice_id := state.final_choice if not state.final_choice.is_empty() else "leave"
	var ending_id := EndingResolver.resolve(state, choice_id)
	if ending_id.is_empty():
		ending_id = "ending_escape"
	state.ending = ending_id
	if not _noncanonical_replay:
		CampaignSave.unlock_ending(ending_id)
	var edef: Dictionary = ChapterLibrary.endings().get(ending_id, {})
	var full_summary := "%s\n\n%s" % [str(edef.get("summary", "")), EndingResolver.recap(state, ending_id)]
	set_controls_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.show_campaign_ending(ending_id, str(edef.get("title", "ENDING")), full_summary)

# ------------------------------------------------------------------ journal & modals

func toggle_journal() -> void:
	if _transition_busy or not state.ending.is_empty():
		return
	if _active_modal is JournalModal:
		_close_modal()
		return
	if _active_modal != null:
		return
	var modal := JournalModal.new()
	modal.setup(state, get_current_objective())
	modal.closed.connect(_close_modal)
	_show_modal(modal)

func has_open_modal() -> bool:
	return _active_modal != null

func _show_modal(modal: Control) -> void:
	_close_modal()
	_active_modal = modal
	player.controls_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.open_drawer(modal)

func _close_modal() -> void:
	if is_instance_valid(_active_modal):
		_active_modal.queue_free()
	_active_modal = null
	hud.close_drawer()
	if is_instance_valid(player):
		player.controls_locked = false
	if not SettingsManager.should_show_touch_controls():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
