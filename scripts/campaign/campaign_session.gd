class_name CampaignSession
extends Node
## Offline 12-lap Experiment 017 single-player campaign controller.
## Coordinates ChapterWorld, local Player, PuzzleLogic, CampaignDirector,
## CampaignState/CampaignSave, and the Puzzle/Choice/Journal modal overlays.
## PROCESS_MODE_PAUSABLE so opening the pause menu pauses gameplay and Director timers.

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const DIRECTOR_TICK_SEC := 12.0
const CASE_MISSION := "RECOVER THE FIVE WITNESS RECORDINGS BEFORE ECHO RESETS THE FACILITY"

const LAP_CLIFFHANGERS: Dictionary = {
	1: ["Yesterday's visitor", "There it is in the register. I even crossed out a letter the way I always do.", "Someone walked out of this room yesterday. Can I follow them?"],
	2: ["One real corridor", "The hall changed three times. The mark on the real door held its shape.", "Surveillance kept a recording. I want to see who came through."],
	3: ["The missing seconds", "The seal broke first. Someone cut the film to put my hand on the drawer too early.", "If someone can edit a recording of me, what else have I accepted as mine?"],
	4: ["A request in my handwriting", "In the ledger I find my own request to have my name taken out of my memory.", "There's someone on the other side of the maintenance glass. Did she know me before?"],
	5: ["A voice on my side", "The archive lights come on first. Then the intercom. For once I can hear Mara without the glass between us.", "There's a figure in the next room. From behind, it looks exactly like me."],
	6: ["The second silhouette", "The playback log has a start time. I'm watching a route I already walked.", "Somewhere in Personnel there's a card for the person who walked it."],
	7: ["My old job", "Archive technician. When the witnesses disagreed, my job was to keep the original record safe.", "A gate comes down on the way to the archive. Mara has the controls."],
	8: ["What the gate protects", "Mara closed the gate to keep the paper archive beyond ECHO's reach. I can follow the manual release through.", "Inside is the room where the trials were supposed to end."],
	9: ["The last authorized trial", "Vale signed the stop order in 2009. My signature could bring me back once. It couldn't keep me here forever.", "I have the order. Now I have to get it to the control room."],
	10: ["A way to the controls", "The seal, the counter and the ledger held up at all three crossings. The control room is ahead.", "Once I enter the order, whose hands do I leave the archive in?"],
	11: ["My decision", "The terminal prints my decision. I fold the slip and put it in my pocket.", "One last door. Would I recognize the real way out?"]
}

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
var _is_mara: bool = false
var _save_slot: String = "main"
var _coach_stage: int = 0
var _spawn_pos: Vector3 = Vector3.ZERO
var _hint_step: int = 0
var _contradiction_shown: bool = false
var _dist_accum: float = 0.0

func _chapter_list() -> Array:
	return MaraLibrary.chapters() if _is_mara else ChapterLibrary.chapters()

func _chapter_for(idx: int) -> Dictionary:
	return MaraLibrary.get_chapter(idx) if _is_mara else ChapterLibrary.get_chapter(idx)

func setup(p_world: ChapterWorld, p_hud: GameHud, replay_chapter: int = 0) -> void:
	name = "CampaignSession"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	world = p_world
	hud = p_hud
	_noncanonical_replay = replay_chapter > 0
	_is_mara = is_instance_valid(GameManager) and GameManager.campaign_slot == "mara"
	_save_slot = "mara" if _is_mara else "main"

	player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.interaction_requested.connect(_on_interaction_requested)
	hud.touch_controls.world_tapped.connect(player.queue_inspect_tap)
	player.focus_changed.connect(func(id: String, verb: String) -> void: hud.update_prompt(id, verb))
	player.camera_mode_changed.connect(func(lbl: String) -> void: hud.touch_controls.set_camera_mode_label(lbl))

	if replay_chapter > 0:
		state = CampaignState.create(_resolve_seed())
		state.chapter = clampi(replay_chapter, 1, _chapter_list().size())
		# Pre-populate prior fragments so later chapters (e.g. Lap 10/11/12) are solvable in replay
		if not _is_mara:
			for i in range(1, state.chapter):
				if i == 1: state.add_evidence("F1", _base_context(state.campaign_seed))
				elif i == 3: state.add_evidence("F2", _base_context(state.campaign_seed))
				elif i == 4: state.add_evidence("F3", _base_context(state.campaign_seed))
				elif i == 7: state.add_evidence("F4", _base_context(state.campaign_seed))
				elif i == 9: state.add_evidence("F5", _base_context(state.campaign_seed))
	elif not GameManager.campaign_start_fresh and CampaignSave.has_run(_save_slot):
		state = CampaignSave.load_run(_save_slot)
		if state == null:
			state = CampaignState.create(_resolve_seed())
	else:
		state = CampaignState.create(_resolve_seed())
		CampaignSave.save_run(state, _save_slot)

	director = CampaignDirector.new()
	director.setup(ContentLoader.load_events(), state)

	hud.touch_controls.set_drawer_button("CASE FILE", true)
	hud.set_controls_hint("WASD MOVE  |  MOUSE LOOK  |  E INTERACT  |  V CAMERA  |  TAB CASE FILE  |  ESC MENU")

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
	_chapter_def = _chapter_for(state.chapter)
	if _chapter_def.is_empty():
		return
	var pid := str(_chapter_def["puzzle_id"])
	_puzzle_variant = PuzzleLogic.generate(pid, state.campaign_seed)
	_context = _build_chapter_context(_chapter_def, _puzzle_variant)

	var apply_fn := func() -> void:
		world.load_chapter(_chapter_def, _context)
		var sp: Array = _chapter_def.get("spawn", [0.0, 3.0])
		_spawn_pos = Vector3(float(sp[0]), 0.1, float(sp[1]))
		player.reset_view(_spawn_pos, deg_to_rad(float(_chapter_def.get("spawn_yaw", 0.0))))
		var wt := world.setup_world_task(pid, _puzzle_variant, state.has_flag(pid + "_solved"), player)
		wt.step_progressed.connect(_on_world_task_progress)
		wt.task_completed.connect(func() -> void: _complete_story_task(pid))
		wt.stealth_alert_triggered.connect(_on_stealth_alert)
		if state.has_flag("phone_answered") or state.has_flag("intercom_checked"):
			world.set_phone_ringing(false)
		if is_instance_valid(MusicDirector):
			MusicDirector.set_chapter_mood(state.chapter)
		if _is_mara:
			_coach_stage = 0
		else:
			_coach_stage = 1 if (state.chapter == 1 and not state.has_flag("phone_answered")) else 0
		_hint_step = 0
		_refresh_hud()
		if _is_mara and state.chapter == 1 and not state.has_flag("intercom_checked"):
			hud.show_coach_tip("02:41 AM — Follow the red beacon to Dr. Vale's WALL INTERCOM, then grab the Paper Binder.")
		else:
			_update_coach_tip()
		var start_intro := func() -> void:
			if not with_fade and not GameManager.campaign_start_fresh and not state.journal.is_empty():
				var last_note: Dictionary = state.journal.back()
				_queue_lines([["LAST CASE NOTE", str(last_note["text"])], ["NEXT", get_current_objective()]])
			else:
				_queue_lines(_chapter_def.get("intro", []))
		if DisplayServer.get_name() != "headless":
			var brief := StoryBriefingModal.create_echo_briefing(
				state.chapter,
				_chapter_list().size(),
				str(_chapter_def.get("title", "")),
				str(_chapter_def.get("location", "")),
				_is_mara
			)
			brief.dismissed.connect(func() -> void:
				_close_modal()
				start_intro.call()
			)
			_show_modal(brief)
		else:
			start_intro.call()
		_transition_busy = false

	if with_fade:
		_transition_busy = true
		hud.fade_transition(apply_fn)
	else:
		apply_fn.call()

func _process(delta: float) -> void:
	if state != null and not _transition_busy and state.ending.is_empty():
		state.playtime += delta
		if _coach_stage == 1 and is_instance_valid(player) and player.position.distance_to(_spawn_pos) > 0.75:
			_coach_stage = 2
			_update_coach_tip()
	if not _transition_busy and _active_modal == null and state != null and state.ending.is_empty():
		_dist_accum += delta
		if _dist_accum >= 0.12 and is_instance_valid(world) and is_instance_valid(player):
			_dist_accum = 0.0
			var tinfo := world.get_objective_target_info()
			var tname := str(tinfo.get("name", ""))
			if not tname.is_empty():
				var tpos: Vector3 = tinfo.get("pos", Vector3.ZERO)
				var to_t := Vector3(tpos.x - player.global_position.x, 0.0, tpos.z - player.global_position.z)
				var dist := to_t.length()
				var fwd := Vector3(-player.global_transform.basis.z.x, 0.0, -player.global_transform.basis.z.z).normalized()
				var right := Vector3(player.global_transform.basis.x.x, 0.0, player.global_transform.basis.x.z).normalized()
				var dir_n := to_t.normalized() if dist > 0.05 else fwd
				var f_dot := fwd.dot(dir_n)
				var r_dot := right.dot(dir_n)
				var is_exit := bool(tinfo.get("is_exit", false))
				var arrow_txt := ""
				if f_dot >= 0.78:
					arrow_txt = "▲  STRAIGHT AHEAD (%.1fm)  •  %s" % [dist, tname]
				elif f_dot <= -0.55:
					arrow_txt = "▼  TURN AROUND (%.1fm)  •  %s" % [dist, tname]
				elif r_dot < 0.0:
					arrow_txt = "◀  TURN LEFT (%.1fm)  •  %s" % [dist, tname]
				else:
					arrow_txt = "%s  •  (%.1fm)  TURN RIGHT  ▶" % [tname, dist]
				if is_exit:
					arrow_txt = "✓ EXIT OPEN  |  " + arrow_txt
				hud.set_compass(arrow_txt, is_exit)
			else:
				hud.clear_compass()
		_director_timer -= delta
		if _director_timer <= 0.0:
			_director_timer = DIRECTOR_TICK_SEC
			_tick_director()

func _update_coach_tip() -> void:
	if not is_instance_valid(hud):
		return
	var touch := SettingsManager.should_show_touch_controls()
	if _coach_stage == 1:
		hud.show_coach_tip("STEP 1: Drag the LEFT circle to walk toward the glowing red TELEPHONE" if touch else "STEP 1: Use WASD to walk toward the glowing red TELEPHONE")
	elif _coach_stage == 2:
		hud.show_coach_tip("Tap the nearby phone on the right, or aim at it and tap ANSWER TELEPHONE." if touch else "STEP 2: Aim at the TELEPHONE and press E to answer")
	elif _coach_stage == 3:
		hud.show_coach_tip("STEP 3: Follow the red beacon to the PAPER REGISTER — don't trust the voice yet!")
	else:
		hud.clear_coach_tip()

func _tick_director() -> void:
	state.set_flag("quiet_interval_elapsed", state.playtime >= 25.0)
	var ev := director.try_select(state, state.chapter, "explore", state.playtime)
	if ev.is_empty():
		return
	var fx := str(ev.get("effect_type", ""))
	if is_instance_valid(MusicDirector) and fx in ["cosmetic_prop_change", "npc_replay"]:
		MusicDirector.on_psychological_event(fx == "npc_replay")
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
	var formatted: Array = []
	for pair in lines:
		if typeof(pair) == TYPE_ARRAY and (pair as Array).size() >= 2:
			formatted.append([str(pair[0]), str(pair[1]).format(_context)])
	if not formatted.is_empty():
		hud.play_dialogue_sequence(formatted)

func _play_discovery(lines: Array, evidence_id: String) -> void:
	var tape: Dictionary = preload("res://scripts/campaign/witness_tapes.gd").ENTRIES.get(evidence_id, {})
	if tape.is_empty():
		_queue_lines(lines)
		return
	var sequence := [[tape["speaker"], tape["line"]]]
	sequence.append_array(lines)
	_queue_lines(sequence)
	hud.show_coach_tip("Tape recovered · %s · Replay in Case File" % tape["title"], false)

func get_current_objective() -> String:
	var pid := str(_chapter_def.get("puzzle_id", ""))
	for pair in _chapter_def.get("objectives", []):
		var flag := str(pair[0])
		var text := str(pair[1])
		if flag.is_empty() or not state.has_flag(flag):
			if flag == pid + "_solved" and is_instance_valid(world) and is_instance_valid(world.world_task):
				return world.world_task.get_simple_objective()
			return text
	return "Walk through the open Exit Door!"

func _refresh_hud() -> void:
	var tag := " [REPLAY]" if _noncanonical_replay else ""
	var objs: Array = _chapter_def.get("objectives", [])
	var done_steps := 0
	var next_flag := ""
	for pair in objs:
		var fl := str(pair[0])
		if not fl.is_empty() and state.has_flag(fl):
			done_steps += 1
		elif next_flag.is_empty():
			next_flag = fl
	var step_num := mini(done_steps + 1, maxi(objs.size(), 1))
	if _is_mara:
		hud.set_status("MARA'S NIGHT  |  ECHO %02d/05 — %s  |  FILES %d/5" % [
			state.chapter, str(_chapter_def.get("title", "")).to_upper(), state.evidence.size()
		])
	else:
		hud.set_status("ECHO %02d/12 — %s%s  |  TAPES %d/5" % [
			state.chapter, str(_chapter_def.get("title", "")).to_upper(), tag, state.fragment_count()
		])
	hud.set_objective("STEP %d/%d:  %s" % [step_num, maxi(objs.size(), 1), get_current_objective()])
	var exits: Array = _chapter_def.get("exit_flags", [])
	if state.has_all(exits) and is_instance_valid(world) and is_instance_valid(world.world_task):
		world.world_task.open_exit_door(false)
		next_flag = ""
	_update_objective_beacon(next_flag)

func _update_objective_beacon(next_flag: String) -> void:
	if not is_instance_valid(world):
		return
	var target_id := ""
	if next_flag.is_empty():
		for it in _chapter_def.get("interactables", []):
			if str(it.get("kind", "")) == "exit":
				target_id = str(it["id"])
				break
	else:
		var pid := str(_chapter_def.get("puzzle_id", ""))
		if next_flag == pid + "_solved" or next_flag in _chapter_def.get("puzzle_reward", {}).get("sets", []):
			if is_instance_valid(world.world_task) and not world.world_task.is_done:
				target_id = world.world_task.get_next_target_id()
			if target_id.is_empty():
				target_id = str(_chapter_def.get("puzzle_station", ""))
		else:
			for it in _chapter_def.get("interactables", []):
				for st in it.get("stages", []):
					if (st.get("sets", []) as Array).has(next_flag):
						target_id = str(it["id"])
						break
				if not target_id.is_empty():
					break
				if (str(it.get("kind", "")) == "choice" and next_flag.ends_with("_made")) or (str(it.get("kind", "")) == "final_choice" and next_flag in ["ending_choice_saved", "mara_final_decision_made"]):
					target_id = str(it["id"])
					break
	world.set_objective_target(target_id)

func set_controls_locked(locked: bool) -> void:
	if is_instance_valid(player):
		player.controls_locked = locked or _active_modal != null

func get_local_controller() -> Node:
	return player

func save_before_exit() -> void:
	_persist()

func _persist() -> void:
	if not _noncanonical_replay and state != null and state.ending.is_empty():
		CampaignSave.save_run(state, _save_slot)

# ------------------------------------------------------------------ interactions

func _find_interactable(interaction_id: String) -> Dictionary:
	for it in _chapter_def.get("interactables", []):
		if str(it["id"]) == interaction_id:
			return it
	return {}

func _on_interaction_requested(interaction_id: String) -> void:
	if _transition_busy or _active_modal != null or not state.ending.is_empty():
		return
	if is_instance_valid(world) and is_instance_valid(world.world_task) and world.world_task.handle_interaction(interaction_id):
		_refresh_hud()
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
			world.trigger_discovery_pulse(false)
			if DisplayServer.get_name() != "headless" and (ev_id.begins_with("F") or ev_id.begins_with("M")):
				for ev_rec in state.evidence:
					if str(ev_rec.get("id", "")) == ev_id:
						var ev_modal := StoryBriefingModal.create_evidence_popup(
							str(ev_rec.get("title", ev_id)),
							str(ev_rec.get("issuer", "ARCHIVE")),
							str(ev_rec.get("payload", "")),
							bool(ev_rec.get("echo", false))
						)
						ev_modal.dismissed.connect(_close_modal)
						_show_modal(ev_modal)
						break
		var jtxt := str(st.get("journal", "")).format(_context)
		if not jtxt.is_empty():
			state.add_journal(jtxt)
		_play_discovery(st.get("lines", []), ev_id)
		played = true
		break
	if not played:
		_queue_lines(it.get("repeat", [["THOUGHT", "Nothing else to note."]]))
	if state.chapter == 1:
		if state.has_flag("phone_answered") and not state.has_flag("register_verified"):
			_coach_stage = 3
			_update_coach_tip()
		elif state.has_flag("register_verified"):
			_coach_stage = 0
			_update_coach_tip()
			if not _contradiction_shown and DisplayServer.get_name() != "headless":
				_contradiction_shown = true
				_show_contradiction_card()
	_refresh_hud()
	_persist()

func _collect_puzzle_clues() -> Array[String]:
	var out: Array[String] = []
	var jsize := state.journal.size()
	for i in range(maxi(0, jsize - 4), jsize):
		var item: Variant = state.journal[i]
		out.append(str(item.get("text", "")) if typeof(item) == TYPE_DICTIONARY else str(item))
	return out

func _on_world_task_progress(_done: int, _total: int, msg: String) -> void:
	hud.show_coach_tip(msg, false)
	_refresh_hud()

func _on_stealth_alert(msg: String) -> void:
	world.trigger_discovery_pulse(true)
	hud.show_coach_tip(msg, false)
	hud.show_dialogue("ECHO", "Intruder detected in security scan. Stay out of the red beam.")

func _open_puzzle() -> void:
	var pid := str(_chapter_def["puzzle_id"])
	if state.has_flag(pid + "_solved"):
		hud.show_dialogue("THOUGHT", "Mechanism already bypassed — the exit door is open.")
		return
	# Diegetic in-world 3D gameplay: NO 2D question popups or green bars!
	# Guide the player directly to the live 3D wall levers / power cells / camera junction boxes in the room.
	if is_instance_valid(world) and is_instance_valid(world.world_task):
		AudioEngine.play_sfx("ui_click", -3.0)
		world.trigger_discovery_pulse(false)
		var hint := world.world_task.get_guidance_hint()
		hud.show_coach_tip(hint, false)
		hud.show_dialogue("THOUGHT", hint)
		_refresh_hud()

func _complete_story_task(pid: String) -> void:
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
	world.trigger_discovery_pulse(true)
	hud.show_coach_tip("✓ TASK COMPLETE! Follow the red beacon to continue the story.", false)
	_play_discovery(rew.get("lines", [["THOUGHT", "Task complete."]]), ev_id)
	_refresh_hud()
	_persist()

func _on_puzzle_submitted(modal: Control, pid: String, sub: Variant) -> void:
	if PuzzleLogic.validate(_puzzle_variant, sub):
		_complete_story_task(pid)
	else:
		AudioEngine.play_sfx("door_locked", -3.0)
		var att := state.note_attempt(pid)
		var sc := PuzzleLogic.score(_puzzle_variant, sub)
		if modal is PuzzleModal:
			(modal as PuzzleModal).show_feedback("Not quite (%d correct). Check your Case File and try again." % sc, true)
			if att >= 2:
				(modal as PuzzleModal).show_hint(PuzzleLogic.hint(_puzzle_variant, att - 2))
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
		if _is_mara:
			state.set_flag("mara_final_decision_made", true)
		state.add_journal("Final decision committed: " + oid.to_upper())
		_close_modal()
		hud.show_dialogue("MARA" if _is_mara else "ECHO", "Decision locked. Step through the Service Exit." if _is_mara else "Decision recorded. Walk to the last door.")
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
	if state.chapter >= _chapter_list().size():
		_resolve_ending()
	else:
		var finished_lap := state.chapter
		state.chapter += 1
		_persist()
		AudioEngine.play_sfx("loop_warp", -4.0)
		var cliffs: Dictionary = MaraLibrary.CLIFFHANGERS if _is_mara else LAP_CLIFFHANGERS
		if DisplayServer.get_name() != "headless" and cliffs.has(finished_lap):
			_show_lap_cliffhanger(finished_lap)
		else:
			_load_current_chapter(true)

func _show_contradiction_card() -> void:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(720, 340)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_ACCENT_HI, true))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "CONTRADICTION FOUND — HOW TO SOLVE THIS GAME"
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	vb.add_child(hdr)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	vb.add_child(cols)

	var left_box := PanelContainer.new()
	left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_box.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, true))
	cols.add_child(left_box)
	var ll := Label.new()
	ll.text = "TELEPHONE VOICE CLAIMED:\n\"Press the wall plates %s.\"\n\nStatus: UNVERIFIED VOICE" % str(_context.get("phone_order", "A-B-C"))
	ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ll.add_theme_font_size_override("font_size", 13)
	ll.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	left_box.add_child(ll)

	var right_box := PanelContainer.new()
	right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_box.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, false))
	cols.add_child(right_box)
	var rl := Label.new()
	rl.text = "PAPER REGISTER PROVES:\n\"Press plates in ascending notch count [1] → [2] → [3].\"\n\nStatus: PHYSICAL PROOF"
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rl.add_theme_font_size_override("font_size", 13)
	rl.add_theme_color_override("font_color", UITheme.COL_OK)
	right_box.add_child(rl)

	var rule := Label.new()
	rule.text = "DETECTIVE RULE: Voices and red ECHO screens can mislead you. Physical numbers, paper logs, and broken-circle seals never lie. Now head to the WALL PLATES."
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule.add_theme_font_size_override("font_size", 13)
	rule.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vb.add_child(rule)

	var ok_btn := Button.new()
	ok_btn.text = "Got It — Inspect the Wall Plates ▶"
	UITheme.style_button(ok_btn, true, 44.0)
	ok_btn.pressed.connect(_close_modal)
	vb.add_child(ok_btn)
	_show_modal(card)

func _show_lap_cliffhanger(finished_lap: int) -> void:
	var cliffs: Dictionary = MaraLibrary.CLIFFHANGERS if _is_mara else LAP_CLIFFHANGERS
	var total_echoes := _chapter_list().size()
	var info: Array = cliffs.get(finished_lap, ["ECHO SOLVED", "Clue recorded.", "Continue deeper into the facility."])
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(720, 340)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_ACCENT_HI, true))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var badge := Label.new()
	badge.text = ("MARA'S NIGHT (2009)  •  ECHO %02d OF %02d COMPLETE" if _is_mara else "CASE UPDATE  •  ECHO %02d OF %02d COMPLETE") % [finished_lap, total_echoes]
	badge.add_theme_font_size_override("font_size", 12)
	badge.add_theme_color_override("font_color", UITheme.COL_OK)
	vb.add_child(badge)

	var title := Label.new()
	title.text = str(info[0])
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vb.add_child(title)

	var recap := Label.new()
	recap.text = str(info[1])
	recap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	recap.add_theme_font_size_override("font_size", 14)
	recap.add_theme_color_override("font_color", UITheme.COL_MUTED)
	vb.add_child(recap)

	var hook_box := PanelContainer.new()
	hook_box.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, true))
	vb.add_child(hook_box)
	var hook := Label.new()
	hook.text = str(info[2])
	hook.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hook.add_theme_font_size_override("font_size", 14)
	hook.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	hook_box.add_child(hook)

	var next_btn := Button.new()
	next_btn.text = "Enter Echo %02d  ▶" % state.chapter
	UITheme.style_button(next_btn, true, 46.0)
	next_btn.pressed.connect(func() -> void:
		_close_modal()
		_load_current_chapter(true)
	)
	vb.add_child(next_btn)
	_show_modal(card)

func _resolve_ending() -> void:
	if _is_mara:
		var m_end := state.final_choice if MaraLibrary.ENDING_IDS.has(state.final_choice) else "mara_paper_copy"
		state.ending = m_end
		if not _noncanonical_replay:
			CampaignSave.unlock_ending(m_end, "mara")
		var medef: Dictionary = MaraLibrary.endings().get(m_end, {})
		var unlocked_cnt := CampaignSave.unlocked_endings("mara").size()
		var m_summary := "%s\n\nFiles Smuggled: %d / 5  |  Prequel Endings Unlocked: %d / 3" % [
			str(medef.get("summary", "")), state.evidence.size(), unlocked_cnt
		]
		set_controls_locked(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if is_instance_valid(MusicDirector):
			MusicDirector.on_ending_reached()
		hud.show_campaign_ending(m_end, str(medef.get("title", "MARA'S NIGHT ENDING")), m_summary)
		return
	var choice_id := state.final_choice if not state.final_choice.is_empty() else "leave"
	var ending_id := EndingResolver.resolve(state, choice_id)
	if ending_id.is_empty():
		ending_id = "ending_escape"
	state.ending = ending_id
	if not _noncanonical_replay:
		CampaignSave.unlock_ending(ending_id, "main")
	var edef: Dictionary = ChapterLibrary.endings().get(ending_id, {})
	var full_summary := "%s\n\n%s" % [str(edef.get("summary", "")), EndingResolver.recap(state, ending_id)]
	set_controls_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(MusicDirector):
		MusicDirector.on_ending_reached()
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
	modal.setup(state, str(_chapter_def["question"]) + "\nNext step: " + get_current_objective())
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
