extends Node
## Comprehensive Offline Unit, Regression & Architecture Verification Suite.

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	print("=== ECHOES OF THE UNSEEN — COMPREHENSIVE OFFLINE & REGRESSION SUITE ===")
	_test_settings_defaults_and_coercion()
	_test_rate_limiter()
	await _test_main_menu_and_confirm_dialog()
	await _test_single_player_offline_pause_and_subtitles()
	_test_director_determinism_cooldowns_fallbacks_and_endings()
	_test_loop_transition_commit_and_corrupt_save_recovery()
	_test_save_isolation_and_invalid_network_guards()
	_test_procedural_audio_and_five_roles()

	print("-----------------------------------------------------------------------")
	print("OFFLINE SUITE SUMMARY: %d passed, %d failed. (Audio startup: %d ms)" % [_passed, _failed, AudioEngine.startup_generation_ms])
	get_tree().quit(1 if _failed > 0 else 0)

func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		printerr("  [FAIL] ", label)

func _test_settings_defaults_and_coercion() -> void:
	_assert(int(SettingsManager.DEFAULTS["quality_preset"]) == SettingsManager.QualityPreset.BALANCED and not bool(SettingsManager.DEFAULTS["shadows_enabled"]),
		"H5: Default preset is Balanced with dynamic shadows disabled for integrated GPUs")
	_assert(not SettingsManager.should_show_touch_controls() or SettingsManager.is_mobile_platform(),
		"H4: AUTO touch controls do not force virtual joystick on desktop OS")
	_assert(SettingsManager.coerce_value("master_volume", 5.0) == 1.0 and SettingsManager.coerce_value("master_volume", "bad") == null,
		"Settings coercion clamps out-of-range floats and rejects wrong types")

func _test_rate_limiter() -> void:
	var rl := RateLimiter.new(2, 1.0)
	_assert(rl.allow(10, 1000) and rl.allow(10, 1200) and not rl.allow(10, 1500) and rl.allow(10, 2100),
		"H2: RateLimiter enforces sliding window and re-allows after window elapses")

func _test_main_menu_and_confirm_dialog() -> void:
	SaveManager.reset_all_data()
	var menu_packed: PackedScene = load("res://scenes/main_menu.tscn")
	_assert(menu_packed != null, "Main menu scene loads cleanly")

	var menu1 := menu_packed.instantiate()
	add_child(menu1)
	await get_tree().process_frame
	_assert(not menu1._continue_btn.visible, "Main Menu hides 'Continue' when no saved game exists")
	menu1._show_multiplayer_submenu(true)
	_assert(menu1._mp_sub_box.visible and not menu1._primary_box.visible, "Main Menu switches to Host Game / Join Game / Back submenu")
	remove_child(menu1)
	menu1.free()

	SaveManager.save_active_run({"current_loop": 2, "run_seed": 404}, Vector3(1.0, 0.1, 2.0), 0.5)
	var menu2 := menu_packed.instantiate()
	add_child(menu2)
	await get_tree().process_frame
	_assert(menu2._continue_btn.visible, "Main Menu shows 'Continue' when saved game exists")
	menu2._open_confirm_new_game()
	_assert(menu2._modal_layer.visible and menu2._modal_layer.get_child_count() == 1, "M5: New Game opens overwrite confirmation when save exists")
	remove_child(menu2)
	menu2.free()
	SaveManager.reset_all_data()

func _test_single_player_offline_pause_and_subtitles() -> void:
	NetworkManager.shutdown_network()
	_assert(not NetworkManager.has_active_connection(), "Network is offline before single-player boot")

	GameManager.current_mode = GameManager.Mode.SINGLE_PLAYER
	GameManager.sp_start_fresh = true
	var main_packed: PackedScene = load("res://scenes/main.tscn")
	var main_inst := main_packed.instantiate()
	add_child(main_inst)
	await get_tree().process_frame

	_assert(is_instance_valid(main_inst.sp_session) and is_instance_valid(main_inst.sp_session.player) and is_instance_valid(main_inst.sp_session.director),
		"Test #1: Single-player starts offline with SinglePlayerSession, Player, and Director")

	var dir: PsychologicalDirector = main_inst.sp_session.director
	var ev_locked := dir.handle_interaction("door")
	var ev_phone := dir.handle_interaction("phone")
	var ev_mirror := dir.handle_interaction("mirror")
	_assert(ev_locked != null and ev_locked.id == "l1_door_locked" and ev_phone != null and ev_phone.id == "l1_phone_opening" and ev_mirror != null and ev_mirror.id == "l1_mirror_defiance",
		"Test #2: Single-player door, phone, and mirror interactions trigger branching Director events")
	_assert(not main_inst.hud.objective_label.text.is_empty(), "Story objective updates dynamically")

	# M6: Ambient subtitle cannot overwrite fresh story dialogue
	main_inst.hud.show_dialogue("VOICE", "Important story line.")
	var ambient_shown: bool = main_inst.hud.show_ambient_dialogue("THOUGHT", "Ambient noise.")
	_assert(not ambient_shown and main_inst.hud.message_label.text == "Important story line.",
		"M6: Ambient subtitle respects story dialogue priority window")

	# H6: Real SceneTree pause in single-player
	main_inst._toggle_pause_menu(true)
	_assert(get_tree().paused and main_inst.sp_session.process_mode == Node.PROCESS_MODE_PAUSABLE and main_inst.world.process_mode == Node.PROCESS_MODE_PAUSABLE,
		"H6: Pause menu genuinely pauses single-player session and world animations")
	main_inst._toggle_pause_menu(false)
	_assert(not get_tree().paused, "Resuming unpauses SceneTree")

	# Android touch controls regression: buttons inside viewport & real ScreenTouch/Drag moves player
	var tc: TouchControls = main_inst.hud.touch_controls
	tc.visible = true
	await get_tree().process_frame
	var vp_rect := tc.get_viewport_rect()
	_assert(vp_rect.encloses(tc.interact_btn.get_global_rect()) and vp_rect.encloses(tc.pause_btn.get_global_rect()),
		"Android TouchControls INTERACT (%s) and MENU (%s) sit inside viewport (%s)" % [str(tc.interact_btn.get_global_rect()), str(tc.pause_btn.get_global_rect()), str(vp_rect)])
	var start_pos: Vector3 = main_inst.sp_session.player.global_position
	var st_down := InputEventScreenTouch.new()
	st_down.index = 0; st_down.pressed = true; st_down.position = Vector2(150, 540)
	tc._input(st_down)
	var st_drag := InputEventScreenDrag.new()
	st_drag.index = 0; st_drag.position = Vector2(150, 470); st_drag.relative = Vector2(0, -70)
	tc._input(st_drag)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_assert(main_inst.sp_session.player.global_position.distance_to(start_pos) > 0.01,
		"Android ScreenTouch + ScreenDrag on left thumbstick moves the player forward")
	var st_up := InputEventScreenTouch.new()
	st_up.index = 0; st_up.pressed = false; st_up.position = Vector2(150, 470)
	tc._input(st_up)

	remove_child(main_inst)
	main_inst.free()

func _test_director_determinism_cooldowns_fallbacks_and_endings() -> void:
	var d1 := PsychologicalDirector.new()
	var d2 := PsychologicalDirector.new()
	add_child(d1)
	add_child(d2)

	# M7: Mirror before phone twice never dead-ends
	d1.setup(null, 555)
	var m1 := d1.handle_interaction("mirror")
	var m2 := d1.handle_interaction("mirror")
	_assert(m1 != null and m2 != null, "M7: Repeated mirror interaction before phone call always has a fallback event")

	# Deterministic replay across identical seeds
	var seq := ["journal", "clock", "phone", "mirror", "phone", "radio", "photograph"]
	d1.setup(null, 1337404)
	d2.setup(null, 1337404)
	for action in seq:
		d1.handle_interaction(action)
		d2.handle_interaction(action)
	_assert(d1.event_history == d2.event_history, "Deterministic seed produces identical event history on replay")

	# Cooldown verification
	var ca := DirectorEvent.new()
	ca.id = "ev_a"; ca.target_id = "phone"; ca.priority = 10; ca.cooldown_steps = 2
	var cb := DirectorEvent.new()
	cb.id = "ev_b"; cb.target_id = "phone"; cb.priority = 5
	d1.load_custom_events([ca, cb], 42)
	var r1 := d1.handle_interaction("phone")
	var r2 := d1.handle_interaction("phone")
	var r3 := d1.handle_interaction("phone")
	var r4 := d1.handle_interaction("phone")
	_assert(r1.id == "ev_a" and r2.id == "ev_b" and r3.id == "ev_b" and r4.id == "ev_a", "Cooldown steps suppress and re-enable events")

	# All 3 endings reachable in Loop 4
	d1.setup(null, 404); d1.current_loop = 3
	d1.handle_interaction("clock"); d1.handle_interaction("radio"); d1.handle_interaction("mirror")
	d1.current_loop = 4
	_assert(d1.select_event_for_target("door").id == "l4_ending_lucid", "Ending 1 (Lucid Awakening) selectable when 3 anchors aligned")

	d1.setup(null, 404); d1.current_loop = 4; d1.suspicion = 6
	_assert(d1.select_event_for_target("door").id == "l4_ending_fracture", "Ending 2 (Shattered Glass) selectable under high suspicion")

	d1.setup(null, 404); d1.current_loop = 4; d1.handle_interaction("phone")
	_assert(d1.select_event_for_target("door").id == "l4_ending_cycle", "Ending 3 (The Obedient Echo) selectable after final call")

	remove_child(d1); remove_child(d2)
	d1.free(); d2.free()

func _test_loop_transition_commit_and_corrupt_save_recovery() -> void:
	# C1: Live loop transition commits current_loop = 2 immediately before animation completes
	SaveManager.reset_all_data()
	var d := PsychologicalDirector.new()
	add_child(d)
	d.setup(null, 404)
	d.handle_interaction("phone")
	d.handle_interaction("door")
	_assert(d.current_loop == 2 and int(SaveManager.get_active_run().get("current_loop", 0)) == 2,
		"C1a: Loop transition commits loop 2 to disk before transition timer completes")

	# C1b: Legacy mid-transition save repair
	var broken_legacy := {
		"current_loop": 1, "run_seed": 404, "flags": {"door_unlocked_l1": true, "obeyed_l1": true},
		"event_history": ["l1_phone_opening", "l1_door_exit_obedient"], "loop_event_history": ["l1_phone_opening", "l1_door_exit_obedient"]
	}
	var repaired := d.deserialize_state(broken_legacy)
	_assert(repaired and d.current_loop == 2, "C1b: Interrupted mid-transition save is automatically repaired to Loop 2")

	# H3: Corrupt JSON primary save falls back to .bak; malformed schema never crashes
	SaveManager.save_active_run({"current_loop": 2, "run_seed": 777}, Vector3.ZERO, 0.0)
	SaveManager.save_active_run({"current_loop": 3, "run_seed": 888}, Vector3.ZERO, 0.0) # rotates loop 2 into .bak
	var f := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
	f.store_string("{corrupted_json:::")
	f.close()
	var recovered := SaveManager.load_from_disk()
	_assert(recovered and int(SaveManager.get_active_run().get("current_loop", 0)) == 2,
		"H3a: Corrupt primary save recovers cleanly from .bak backup")

	var bad_types := {"current_loop": 2, "run_seed": 99, "flags": "not_a_dict", "last_triggered_step": 123, "player_pos": [NAN, 0, 0]}
	_assert(d.deserialize_state(bad_types) and d.flags.is_empty(),
		"H3b: Malformed field types and NaN coordinates are sanitized without crashing")

	remove_child(d)
	d.free()
	SaveManager.reset_all_data()

func _test_save_isolation_and_invalid_network_guards() -> void:
	SaveManager.save_active_run({"current_loop": 1, "run_seed": 111}, Vector3.ZERO, 0.0)
	GameManager.current_mode = GameManager.Mode.MULTIPLAYER
	SaveManager.save_active_run({"current_loop": 9}, Vector3.ZERO, 0.0)
	SaveManager.unlock_ending("ending_lucid")
	_assert(int(SaveManager.get_active_run().get("current_loop", 0)) == 1 and not SaveManager.is_ending_unlocked("ending_lucid"),
		"Mode isolation: Multiplayer never mutates single-player saves")
	GameManager.current_mode = GameManager.Mode.NONE

	NetworkManager.shutdown_network()
	_assert(not GameManager.enter_multiplayer_match(), "Test #12a: Blocks multiplayer entry without active ENet connection")
	_assert(NetworkManager.join_local_game("999.999.1.1", 7777, "Tester") != OK, "Test #12b: Rejects malformed IPv4")
	_assert(NetworkManager.host_local_game(80, 4, "Tester") != OK, "Test #12c: Rejects privileged port")
	SaveManager.reset_all_data()

func _test_procedural_audio_and_five_roles() -> void:
	var required := ["ambience_drone", "heartbeat", "footstep_1", "phone_ring", "door_creak", "mirror_glitch", "radio_static", "loop_warp", "voice_phone"]
	var ok := true
	for k in required:
		var wav: AudioStreamWAV = AudioEngine.get_stream(k)
		if wav == null or wav.data.size() < 200:
			ok = false
	_assert(ok, "All procedural 16-bit PCM horror audio streams synthesized cleanly")

	var roles := ["OBSERVER", "WITNESS", "MANIPULATOR", "PROTECTOR", "UNKNOWN"]
	var all_roles := true
	for r in roles:
		if not RoleManager.role_definitions.has(r):
			all_roles = false
	_assert(all_roles, "All 5 hidden deception roles are registered in RoleManager")
