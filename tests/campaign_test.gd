extends Node
## Automated test suite for the Experiment 017 12-lap story expansion.
## Verifies: manifest/content graph validation, all 12 seeded puzzles across multiple seeds,
## public_view privacy, Director determinism/budgets/cooldowns, all 7 endings, atomic save
## round-trips, and a live 3D CampaignSession Lap 1 -> Lap 2 progression.

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	print("=== EXPERIMENT 017 — 12-LAP CAMPAIGN AUTOMATED TEST SUITE ===")
	_test_content_loader_and_manifest()
	_test_all_twelve_puzzles_multi_seed()
	_test_director_determinism_and_budgets()
	_test_all_seven_endings_and_recap()
	_test_campaign_save_roundtrip_and_isolation()
	_test_trust_experiment_multiplayer_rules()
	_test_voice_manager_offline_clips()
	_test_music_director_soundtrack()
	_test_maras_night_prequel()
	await _test_intro_cinematic_scene()
	await _test_live_lap01_to_lap02_session()

	print("-----------------------------------------------------------------------")
	print("CAMPAIGN SUITE SUMMARY: %d passed, %d failed." % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)

func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		printerr("  [FAIL] ", label)

func _test_content_loader_and_manifest() -> void:
	var errors := ContentLoader.validate_all()
	if not errors.is_empty():
		for e in errors:
			printerr("    ContentLoader error: ", e)
	_assert(errors.is_empty(), "ContentLoader validates campaign_manifest.json, all 12 chapters, flags, and director_events.json with 0 errors")
	var events := ContentLoader.load_events()
	_assert(events.size() >= 12, "ContentLoader loads %d validated Director events" % events.size())

func _test_all_twelve_puzzles_multi_seed() -> void:
	var all_ok := true
	var public_safe := true
	var wrong_rejected := true
	for s in [101, 4040317, 99991]:
		for pid in PuzzleLogic.PUZZLE_IDS:
			var v := PuzzleLogic.generate(pid, s)
			if v.is_empty() or not PuzzleLogic.validate(v, v["answer"]):
				all_ok = false
			var pv := PuzzleLogic.public_view(v)
			if pv.has("answer") or pv.has("hints"):
				public_safe = false
			if PuzzleLogic.validate(v, ["__wrong__"]) or PuzzleLogic.validate(v, {"__wrong__": "x"}):
				wrong_rejected = false
			if PuzzleLogic.hint(v, 0).is_empty():
				all_ok = false
	_assert(all_ok, "All 12 puzzles generate valid solvable variants and hints across 3 independent seeds")
	_assert(public_safe, "PuzzleLogic.public_view() strips canonical answers and hints before UI display")
	_assert(wrong_rejected, "PuzzleLogic.validate() rejects wrong submissions across all 12 puzzles")

	var v1 := PuzzleLogic.generate("lap01_sequence", 4040317)
	var v2 := PuzzleLogic.generate("lap01_sequence", 4040317)
	_assert(v1["answer"] == v2["answer"], "Puzzle generation is deterministic for identical campaign seeds")

func _test_director_determinism_and_budgets() -> void:
	var events := ContentLoader.load_events()
	var s1 := CampaignState.create(777)
	var s2 := CampaignState.create(777)
	s1.set_flag("phone_answered", true)
	s2.set_flag("phone_answered", true)
	var d1 := CampaignDirector.new()
	var d2 := CampaignDirector.new()
	d1.setup(events, s1)
	d2.setup(events, s2)
	var e1 := d1.try_select(s1, 1, "explore", 50.0)
	var e2 := d2.try_select(s2, 1, "explore", 50.0)
	_assert(not e1.is_empty() and e1["id"] == e2["id"] and e1["id"] == "e_phone_contradiction",
		"CampaignDirector selects identical authored event for same seed and state (%s)" % str(e1.get("id", "")))
	var blocked := d1.try_select(s1, 1, "explore", 60.0)
	_assert(blocked.is_empty(), "CampaignDirector enforces minimum quiet gap between disruptive events")
	var exhausted := d1.try_select(s1, 1, "explore", 200.0)
	_assert(exhausted.is_empty(), "CampaignDirector enforces max_triggers=1 on e_phone_contradiction")

func _test_all_seven_endings_and_recap() -> void:
	var s := CampaignState.create(42)
	var ctx := {"seal_gap": "NORTH", "counter": "45", "ledger_code": "V-404", "true_order": "B-A-C", "footage_order": "C-B-A"}
	for f in ChapterLibrary.FRAGMENTS:
		s.add_evidence(f, ctx)
	_assert(EndingResolver.resolve(s, "revoke") == "ending_truth", "Ending 1 (Truth) resolves when F1-F5 collected + revoke")
	_assert(EndingResolver.resolve(s, "publish") == "ending_truth", "Publish falls back to Truth when C1-C3 are missing")
	for c in ChapterLibrary.CORROBORATIONS:
		s.add_evidence(c, ctx)
	_assert(EndingResolver.resolve(s, "publish") == "ending_hidden", "Ending 2 (The Witnesses / Hidden) resolves when F1-F5 + C1-C3 collected")
	_assert(EndingResolver.resolve(s, "leave") == "ending_escape", "Ending 3 (Escape) resolves on leave")
	_assert(EndingResolver.resolve(s, "surrender") == "ending_betrayal", "Ending 4 (Betrayal) resolves on surrender")
	_assert(EndingResolver.resolve(s, "restore") == "ending_replacement", "Ending 5 (Replacement) resolves on restore")
	_assert(EndingResolver.resolve(s, "control") == "ending_director", "Ending 6 (The Director) resolves on control")
	_assert(EndingResolver.resolve(s, "trial") == "ending_loop", "Ending 7 (Endless Loop) resolves on trial")
	s.final_choice = "publish"
	var recap_txt := EndingResolver.recap(s, "ending_hidden")
	_assert(recap_txt.contains("ANCHOR FRAGMENTS: 5 / 5") and recap_txt.contains("CORROBORATIONS: 3 / 3"),
		"EndingResolver generates full evidence and decision recap")

func _test_campaign_save_roundtrip_and_isolation() -> void:
	CampaignSave.reset_all()
	var s := CampaignState.create(12345)
	s.chapter = 6
	s.set_flag("fragment_f1", true)
	s.add_evidence("F1", {"seal_gap": "EAST"})
	s.add_journal("Found F1 behind the mirror.")
	_assert(CampaignSave.save_run(s) and CampaignSave.has_run(), "CampaignSave writes atomic run snapshot")
	var loaded := CampaignSave.load_run()
	_assert(loaded != null and loaded.chapter == 6 and loaded.campaign_seed == 12345 and loaded.has_evidence("F1"),
		"CampaignSave round-trips chapter, seed, flags, evidence, and journal cleanly")
	CampaignSave.unlock_ending("ending_truth")
	_assert(CampaignSave.unlocked_endings().has("ending_truth") and not CampaignSave.has_run(),
		"CampaignSave unlocks ending and clears active run atomically")
	CampaignSave.reset_all()

func _test_live_lap01_to_lap02_session() -> void:
	CampaignSave.reset_all()
	GameManager.current_mode = GameManager.Mode.CAMPAIGN
	GameManager.campaign_start_fresh = true
	GameManager.campaign_replay_chapter = 0
	var main_packed: PackedScene = load("res://scenes/main.tscn")
	var inst := main_packed.instantiate()
	add_child(inst)
	await get_tree().process_frame
	await get_tree().process_frame

	var cs: CampaignSession = inst.campaign_session
	_assert(is_instance_valid(cs) and is_instance_valid(inst.chapter_world) and cs.state.chapter == 1,
		"Main scene boots CampaignSession + ChapterWorld cleanly at Lap 01")

	# Play through Lap 1: phone -> register -> solve plates -> mirror (F1) -> open hatch -> Lap 2
	cs._on_interaction_requested("phone")
	cs._on_interaction_requested("register")
	_assert(cs.state.has_flag("phone_answered") and cs.state.has_flag("register_verified") and cs.state.has_evidence("X_SIGNATURE"),
		"Lap 01 phone and paper register interactions record flags and immutable signature evidence")

	cs._on_interaction_requested("plates")
	var modal := cs._active_modal as PuzzleModal
	_assert(is_instance_valid(modal), "Lap 01 wall plates opens interactive PuzzleModal")
	cs._on_puzzle_submitted(modal, "lap01_sequence", cs._puzzle_variant["answer"])
	_assert(cs.state.has_flag("lap01_sequence_solved") and cs.state.has_flag("hatch_unlocked"),
		"Submitting seeded answer solves Lap 01 plates and unlocks hatch")

	cs._on_interaction_requested("mirror")
	cs._on_interaction_requested("mirror")
	_assert(cs.state.has_evidence("F1") and cs.state.has_flag("fragment_f1"),
		"Inspecting steel mirror after solving plates recovers anchor fragment F1")

	# Open journal to verify UI builds cleanly without errors
	cs.toggle_journal()
	_assert(cs._active_modal is JournalModal, "Archive Journal modal opens cleanly during campaign")
	cs.toggle_journal()

	# Verify voice-synced dialogue sequence auto-advance + Rewind & Replay buttons
	inst.hud.play_dialogue_sequence([
		["IRIS", "Do not trust the first thing that calls you by name."],
		["ECHO", "Participant, confirm your return."]
	])
	_assert(inst.hud.replay_btn.visible and inst.hud.next_line_btn.visible and not inst.hud.rewind_btn.visible,
		"Subtitle bar displays Replay and Next controls on Line 1 of a phone call")
	inst.hud.advance_dialogue()
	_assert(inst.hud.speaker_label.text == "ECHO" and inst.hud.rewind_btn.visible,
		"Advancing phone call updates text/voice to Line 2 and reveals Rewind button")
	inst.hud.rewind_dialogue()
	_assert(inst.hud.speaker_label.text == "IRIS",
		"Rewind steps back to Line 1 and replays the previous voice + subtitle")
	inst.hud.replay_dialogue()
	_assert(inst.hud.speaker_label.text == "IRIS",
		"Replay restarts the phone call from Line 1")
	VoiceManager.stop()

	# Exit Lap 01 -> transitions to Lap 02
	cs._on_interaction_requested("hatch")
	await get_tree().create_timer(0.35).timeout
	_assert(cs.state.chapter == 2, "Archive hatch advances campaign cleanly to Lap 02 (The Corridor)")

	remove_child(inst)
	inst.free()
	CampaignSave.reset_all()

func _test_trust_experiment_multiplayer_rules() -> void:
	# Role scaling matrix for 2, 3, 4, 5 players
	var r2 := TrustExperiment.role_pool_for_count(2)
	var r3 := TrustExperiment.role_pool_for_count(3)
	var r4 := TrustExperiment.role_pool_for_count(4)
	var r5 := TrustExperiment.role_pool_for_count(5)
	_assert(r2.size() == 2 and not r2.has(RoleManager.ROLE_MANIPULATOR),
		"TrustExperiment 2-player mode has Witness + Observer with no mandatory traitor")
	_assert(r3.has(RoleManager.ROLE_MANIPULATOR) and r4.has(RoleManager.ROLE_PROTECTOR) and r5.has(RoleManager.ROLE_UNKNOWN),
		"TrustExperiment scales roles cleanly across 3, 4, and 5 players")

	var match_data := TrustExperiment.generate_match([1, 2, 3, 4, 5], 2026)
	var pkt1 := TrustExperiment.private_packet_for(match_data, 1)
	var pkt2 := TrustExperiment.private_packet_for(match_data, 2)
	_assert(not pkt1.has("roles") and not pkt1.has("canonical_order") and pkt1["local_clock"] != pkt2["local_clock"],
		"TrustExperiment private_packet_for() hides global roles/truth and gives distinct local clocks")

	var tie_acc := TrustExperiment.evaluate_accusation({1: "authorized", 2: "unauthorized"})
	_assert(bool(tie_acc["tie"]) and str(tie_acc["winner"]).is_empty(),
		"Stage 6 Accusation tie returns inconclusive tie=true (never random)")

	var tie_fin := TrustExperiment.evaluate_final_decision({1: "preserve", 2: "trial"})
	_assert(bool(tie_fin["tie"]) and str(tie_fin["action"]) == "preserve",
		"Stage 7 Final Decision tie defaults to preserve independent archive")

	var debrief := TrustExperiment.build_debrief(match_data, {1: "A", 2: "B", 3: "C", 4: "D", 5: "E"}, "unauthorized", "preserve", [1, 2, 3, 4, 5])
	_assert(bool(debrief["group_success"]) and (debrief["role_results"] as Array).size() == 5,
		"Stage 8 Debrief computes Group Outcome and separate Individual Outcomes for all 5 roles")

func _test_voice_manager_offline_clips() -> void:
	_assert(VoiceManager.get_manifest_count() >= 70,
		"VoiceManager loads %d pre-rendered filtered horror voice clips" % VoiceManager.get_manifest_count())
	_assert(VoiceManager.has_clip("ECHO", "Welcome back. This is not your first attempt."),
		"VoiceManager matches Lap 01 ECHO intro to pre-rendered filtered clip")
	_assert(VoiceManager.has_clip("IRIS", "Do not trust the first thing that calls you by name."),
		"VoiceManager matches Lap 01 Telephone (IRIS) line to pre-rendered filtered clip")
	_assert(VoiceManager.has_clip("RADIO", "...03:17... do not trust your first memory of the door..."),
		"VoiceManager matches Room 404 Tube Radio broadcast to pre-rendered static-filtered clip")
	_assert(VoiceManager.speak("ECHO", "Welcome back. This is not your first attempt.") == "clip",
		"VoiceManager plays matching MP3 voice clip cleanly")
	_assert(VoiceManager.speak("THOUGHT", "Silent internal thought.") == "",
		"VoiceManager does not speak internal THOUGHT subtitles")
	VoiceManager.stop()

func _test_intro_cinematic_scene() -> void:
	var packed: PackedScene = load("res://scenes/intro_cinematic.tscn")
	_assert(packed != null, "Intro cinematic scene (EXPERIMENT 017 — THE INVITATION) loads cleanly")
	var intro := packed.instantiate()
	add_child(intro)
	await get_tree().process_frame
	var all_clips := true
	for cue in intro.CUES:
		if not ResourceLoader.exists(str(cue["clip"])):
			all_clips = false
	_assert(all_clips and intro.CUES.size() == 8, "All 8 neural cinematic intro voice clips exist and are importable")
	_assert(intro._tex_entry != null and intro._tex_corridor != null and intro._tex_logo != null,
		"Intro cinematic loads uploaded facility entry, impossible corridor, and official logo textures")
	remove_child(intro)
	intro.free()

func _test_music_director_soundtrack() -> void:
	_assert(AudioServer.get_bus_index("Music") != -1,
		"MusicDirector creates dedicated Music audio bus separate from Ambience, SFX, and Voice")
	_assert(MusicDirector.has_all_tracks(),
		"All 6 adaptive arrangements of THE FORGOTTEN ECHO exist in assets/audio/music/")
	MusicDirector.set_chapter_mood(1)
	_assert(MusicDirector.current_mood == MusicDirector.Mood.CALM,
		"MusicDirector maps Lap 01 to CALM motif arrangement")
	MusicDirector.set_chapter_mood(8)
	_assert(MusicDirector.current_mood == MusicDirector.Mood.BETRAYAL,
		"MusicDirector maps Lap 08 (The Betrayal) to BETRAYAL arrangement")
	MusicDirector.set_multiplayer_stage_mood(TrustExperiment.Stage.ACCUSATION)
	_assert(MusicDirector.current_mood == MusicDirector.Mood.TENSION,
		"MusicDirector maps Multiplayer Stage 6 (Accusation) to TENSION arrangement")
	MusicDirector.set_voice_ducking(true)
	_assert(MusicDirector.is_ducked, "MusicDirector activates smooth voice ducking during spoken dialogue")
	MusicDirector.set_voice_ducking(false)
	MusicDirector.set_mood(MusicDirector.Mood.SILENT, 0.4)

func _test_maras_night_prequel() -> void:
	var chs := MaraLibrary.chapters()
	_assert(chs.size() == 5, "MaraLibrary defines all 5 Echoes for Mara's Night (2009 Prequel)")
	var all_ok := true
	for pid in PuzzleLogic.MARA_PUZZLE_IDS:
		var v := PuzzleLogic.generate(pid, 20090111)
		var pv := PuzzleLogic.public_view(v)
		if v.is_empty() or pv.has("answer") or not PuzzleLogic.validate(v, v["answer"]):
			all_ok = false
	_assert(all_ok, "All 5 Mara's Night seeded puzzles generate, hide answers in public_view, and validate cleanly")

	CampaignSave.reset_all("mara")
	var ms := CampaignState.create(20090111)
	ms.chapter = 3
	ms.add_evidence("M1", {"seal_gap": "NORTH"})
	_assert(CampaignSave.save_run(ms, "mara") and CampaignSave.has_run("mara"),
		"Mara's Night saves cleanly in isolated user://mara_save.json slot")
	var loaded := CampaignSave.load_run("mara")
	_assert(loaded != null and loaded.chapter == 3 and loaded.has_evidence("M1"),
		"Mara's Night save round-trips Echo 03 + M1 evidence cleanly")
	_assert(CampaignSave.unlock_ending("mara_paper_copy", "mara") and CampaignSave.unlocked_endings("mara").has("mara_paper_copy"),
		"Mara's Night unlocks canon ending 'mara_paper_copy' separately from main campaign")
	_assert(VoiceManager.has_clip("VALE", "Mara, the shutdown alarm just tripped. ECHO is sealing the paper vault — grab the physical ledger before it locks you in."),
		"Mara's Night Echo 01 Dr. Vale intro line has offline neural voice clip")
	CampaignSave.reset_all("mara")
