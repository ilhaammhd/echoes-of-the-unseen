extends Node
## Real ENet Host E2E Verification Process (runs against separate Client Godot process over UDP).

var _passed: int = 0
var _failed: int = 0
var _match_scene_loaded: bool = false
var _vote_triggered: bool = false

func _ready() -> void:
	print("=== [HOST E2E] STARTING ENET HOST ON PORT 17779 ===")
	var err := NetworkManager.host_local_game(17779, 4, "HostAlice", "RM404")
	_assert(err == OK and NetworkManager.is_host(), "Test #4: Host creates local ENet server on port 17779")

	LobbyManager.lobby_updated.connect(_on_lobby_updated)
	LobbyManager.match_launching.connect(_on_match_launching)
	LobbyManager.player_disconnected_in_match.connect(_on_player_disconnected)
	VotingManager.outcome_revealed.connect(_on_outcome_revealed)

	get_tree().create_timer(16.0).timeout.connect(func() -> void:
		printerr("  [HOST FAIL] Timed out waiting for E2E sequence")
		get_tree().quit(1)
	)

func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [HOST PASS] ", label)
	else:
		_failed += 1
		printerr("  [HOST FAIL] ", label)

func _on_lobby_updated(players: Dictionary, _code: String, _max_p: int) -> void:
	if not _match_scene_loaded and players.size() == 2 and LobbyManager.can_host_start_match():
		_assert(true, "Test #5 & #8a: Second Godot peer joined over UDP and marked Ready")
		_assert(LobbyManager.host_start_match(), "Test #8b: Host starts authoritative match")

func _on_match_launching() -> void:
	_match_scene_loaded = true
	GameManager.current_mode = GameManager.Mode.MULTIPLAYER
	var main_packed: PackedScene = load("res://scenes/main.tscn")
	var main_inst := main_packed.instantiate()
	get_tree().root.add_child(main_inst)
	await get_tree().create_timer(0.8).timeout

	var mp: MultiplayerSession = main_inst.mp_session
	_assert(mp != null and mp.mp_players.size() == 2, "Test #6 (Host): Host sees both 3D MultiplayerPlayer characters")
	_assert(LobbyManager.local_sync_enabled and LobbyManager.get_scene_ready_client_ids().size() == 1,
		"H7: Scene-ready handshake completed for Host and Client")

	var peer_ids := LobbyManager.get_sorted_peer_ids()
	var client_id := peer_ids[1]
	var host_role := RoleManager.server_get_role(1)
	var client_role := RoleManager.server_get_role(client_id)
	_assert(not host_role.is_empty() and not client_role.is_empty() and host_role != client_role,
		"Test #9 (Host): Server assigned distinct private hidden roles (%s vs %s)" % [host_role, client_role])

	# Wait for client's legitimate movement + NaN spoof test (final waypoint is near desk: -1.1, 0.1, 0.2)
	await get_tree().create_timer(0.9).timeout
	var client_avatar: MultiplayerPlayer = mp.mp_players.get(client_id)
	_assert(client_avatar != null and is_finite(client_avatar.global_position.x) and client_avatar.global_position.distance_to(Vector3(-1.1, 0.1, 0.2)) < 0.7,
		"Test #7 & H1: Client movement synced to desk and NaN spoof rejected (%s)" % str(client_avatar.global_position))

	# Move Host near desk & north door, interact twice, then convene Discussion
	if is_instance_valid(mp.local_mp_player):
		mp.local_mp_player.global_position = Vector3(0.0, 0.1, -1.8)
	await get_tree().create_timer(0.15).timeout
	mp.request_prop_interaction("journal")
	mp.request_prop_interaction("phone")
	await get_tree().create_timer(0.25).timeout
	mp.request_prop_interaction("door")
	await get_tree().create_timer(0.25).timeout
	_assert(VotingManager.current_phase == VotingManager.Phase.DISCUSSION, "Discussion phase convened via Door interaction")

	VotingManager.request_accuse_player(client_id)
	VotingManager.request_advance_to_voting()
	await get_tree().create_timer(0.25).timeout
	if not _vote_triggered:
		_vote_triggered = true
		VotingManager.request_cast_vote(client_id)

func _on_outcome_revealed(res: Dictionary) -> void:
	_assert(str(res.get("winner", "")) in ["INVESTIGATORS", "MANIPULATOR"],
		"Test #10: Authoritative voting completed with outcome: " + str(res.get("winner", "")))

func _on_player_disconnected(_pid: int, pname: String) -> void:
	_assert(true, "Test #11: Client (%s) disconnect handled cleanly without crash" % pname)
	print("-------------------------------------------------------------------")
	print("HOST E2E SUMMARY: %d passed, %d failed." % [_passed, _failed])
	NetworkManager.shutdown_network()
	get_tree().quit(1 if _failed > 0 else 0)
