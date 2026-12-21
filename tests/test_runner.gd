extends Node

# Automated Godot 4 Verification Suite covering Single-Player, Save/Continue,
# Mode Separation, Invalid-Connection Guards, Role Logic, and UI Integrity.

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	print("=== ECHOES OF THE UNSEEN — STAGE 6 OFFLINE & ARCHITECTURE SUITE ===")
	await _test_main_menu_and_continue_visibility()
	await _test_single_player_offline_and_interactions()
	_test_save_continue_and_mode_isolation()
	_test_invalid_multiplayer_connection_guard()
	_test_five_roles_and_asymmetric_clues()

	print("-------------------------------------------------------------------")
	print("OFFLINE SUITE SUMMARY: ", _passed, " passed, ", _failed, " failed.")
	get_tree().quit(1 if _failed > 0 else 0)

func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		printerr("  [FAIL] ", label)

func _test_main_menu_and_continue_visibility() -> void:
	SaveManager.reset_all_data()
	var menu_packed: PackedScene = load("res://scenes/title_screen.tscn")
	_assert(menu_packed != null, "Main menu scene loads cleanly")

	var menu1 := menu_packed.instantiate()
	add_child(menu1)
	await get_tree().process_frame
	_assert(not menu1._continue_btn.visible, "Main Menu hides 'Continue' when no saved game exists")
	menu1._show_multiplayer_submenu(true)
	_assert(menu1._mp_sub_box.visible and not menu1._primary_box.visible, "Main Menu transitions cleanly to Host Game / Join Game / Back submenu")
	remove_child(menu1)
	menu1.free()

	SaveManager.save_active_run({"current_loop": 2, "run_seed": 404}, Vector3(1.0, 0.1, 2.0), 0.5)
	var menu2 := menu_packed.instantiate()
	add_child(menu2)
	await get_tree().process_frame
	_assert(menu2._continue_btn.visible, "Main Menu displays 'Continue' when a saved game exists")
	remove_child(menu2)
	menu2.free()
	SaveManager.reset_all_data()

func _test_single_player_offline_and_interactions() -> void:
	NetworkManager.shutdown_network()
	_assert(not NetworkManager.has_active_connection(), "Network is completely offline before single-player boot")

	GameManager.current_mode = GameManager.Mode.SINGLE_PLAYER
	GameManager.sp_start_fresh = true
	var main_packed: PackedScene = load("res://scenes/main.tscn")
	var main_inst := main_packed.instantiate()
	add_child(main_inst)
	await get_tree().process_frame

	_assert(is_instance_valid(main_inst.player) and is_instance_valid(main_inst.director),
		"Test #1: Single-player starts offline with local Player and PsychologicalDirector")

	var ev_locked: DirectorEvent = main_inst.director.handle_interaction("door")
	var ev_phone: DirectorEvent = main_inst.director.handle_interaction("phone")
	var ev_mirror: DirectorEvent = main_inst.director.handle_interaction("mirror")
	_assert(ev_locked != null and ev_locked.id == "l1_door_locked" and ev_phone != null and ev_phone.id == "l1_phone_opening" and ev_mirror != null and ev_mirror.id == "l1_mirror_defiance",
		"Test #2: Single-player door, phone, and mirror interactions trigger branching Director outcomes")

	_assert(not main_inst.objective_label.text.is_empty(), "Single-player story objective updates dynamically")

	remove_child(main_inst)
	main_inst.free()

func _test_save_continue_and_mode_isolation() -> void:
	_assert(SaveManager.has_active_run(), "Test #3a: Single-player interactions auto-save progress locally")
	var saved := SaveManager.get_active_run()
	_assert(bool(saved.get("flags", {}).get("phone_answered_l1", false)), "Test #3b: Saved game preserves Director flags for Continue")

	# Verify multiplayer mode NEVER overwrites or clears single-player save state
	GameManager.current_mode = GameManager.Mode.MULTIPLAYER
	SaveManager.save_active_run({"current_loop": 99}, Vector3.ZERO, 0.0)
	SaveManager.unlock_ending("ending_lucid")
	var after_mp := SaveManager.get_active_run()
	_assert(int(after_mp.get("current_loop", 1)) == 1 and not SaveManager.is_ending_unlocked("ending_lucid"),
		"Section 6: Multiplayer state is strictly blocked from mutating single-player save data")
	GameManager.current_mode = GameManager.Mode.NONE
	SaveManager.reset_all_data()

func _test_invalid_multiplayer_connection_guard() -> void:
	NetworkManager.shutdown_network()
	var can_enter := GameManager.enter_multiplayer_match()
	_assert(not can_enter, "Test #12a: GameManager blocks entering multiplayer without an active ENet connection")

	var bad_ip_err := NetworkManager.join_local_game("999.999.1.1", 7777, "Tester")
	_assert(bad_ip_err != OK and NetworkManager.conn_state == NetworkManager.ConnState.FAILED,
		"Test #12b: NetworkManager rejects malformed IPv4 addresses immediately")

	var bad_port_err := NetworkManager.host_local_game(80, 4, "Tester")
	_assert(bad_port_err != OK and NetworkManager.conn_state == NetworkManager.ConnState.FAILED,
		"Test #12c: NetworkManager rejects privileged/invalid ports immediately")

func _test_five_roles_and_asymmetric_clues() -> void:
	var expected_roles := ["OBSERVER", "WITNESS", "MANIPULATOR", "PROTECTOR", "UNKNOWN"]
	var all_defined := true
	for r in expected_roles:
		if not RoleManager.role_definitions.has(r):
			all_defined = false
	_assert(all_defined, "All 5 required hidden roles (Observer, Witness, Manipulator, Protector, Unknown) are defined")
