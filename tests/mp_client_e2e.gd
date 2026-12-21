extends Node

# Real ENet Client E2E Verification Process

var _passed: int = 0
var _failed: int = 0
var _ready_sent: bool = false
var _in_match: bool = false

func _ready() -> void:
	await get_tree().create_timer(0.6).timeout
	print("=== [CLIENT E2E] JOINING ENET HOST AT 127.0.0.1:17779 ===")
	LobbyManager.lobby_updated.connect(_on_lobby_updated)
	LobbyManager.match_launching.connect(_on_match_launching)
	VotingManager.phase_changed.connect(_on_phase_changed)
	VotingManager.outcome_revealed.connect(_on_outcome_revealed)

	var err := NetworkManager.join_local_game("127.0.0.1", 17779, "ClientBob", "RM404")
	_assert(err == OK, "Client initiated ENet join to 127.0.0.1:17779")

	get_tree().create_timer(15.0).timeout.connect(func() -> void:
		printerr("  [CLIENT FAIL] Timed out waiting for E2E sequence")
		get_tree().quit(1)
	)

func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [CLIENT PASS] ", label)
	else:
		_failed += 1
		printerr("  [CLIENT FAIL] ", label)

func _on_lobby_updated(players: Dictionary, code: String, _max_p: int) -> void:
	var my_id := NetworkManager.get_local_peer_id()
	if not _ready_sent and my_id > 1 and players.has(my_id):
		_ready_sent = true
		_assert(code == "RM404" and players.size() == 2, "Client synced lobby roster and room code RM404")
		LobbyManager.toggle_local_ready()

func _on_match_launching() -> void:
	_in_match = true
	GameManager.current_mode = GameManager.Mode.MULTIPLAYER
	var main_packed: PackedScene = load("res://scenes/main.tscn")
	var main_inst := main_packed.instantiate()
	get_tree().root.add_child(main_inst)
	await get_tree().create_timer(0.3).timeout

	_assert(main_inst.mp_players.size() == 2, "Test #6 (Client): Client sees both 3D MultiplayerPlayer characters")
	_assert(not RoleManager.my_role_id.is_empty(), "Test #9a (Client): Client received private hidden role: " + RoleManager.my_role_id)
	_assert(RoleManager._server_roles.is_empty(), "Test #9b (Client): Client has ZERO access to server hidden roles dictionary")

	# Move local client character within range of mirror so Host verifies movement synchronization
	if is_instance_valid(main_inst.local_mp_player):
		main_inst.local_mp_player.global_position = Vector3(-2.2, 0.1, -2.2)
	await get_tree().create_timer(0.5).timeout

	# Client interacts with mirror to test asymmetric server-authoritative clue RPC
	main_inst._on_mp_interaction_requested("mirror")
	await get_tree().create_timer(0.4).timeout
	_assert(RoleManager.my_clue_history.size() >= 1, "Client received private server-authoritative clue after inspecting mirror")

func _on_phase_changed(new_phase: int, _sec: int, _h: String) -> void:
	if new_phase == VotingManager.Phase.VOTING:
		# Vote for peer 1
		VotingManager.request_cast_vote(1)

func _on_outcome_revealed(res: Dictionary) -> void:
	var revealed_players: Array = res.get("players", [])
	_assert(revealed_players.size() == 2, "Client received final post-vote role reveal for all 2 players")
	await get_tree().create_timer(0.3).timeout
	print("-------------------------------------------------------------------")
	print("CLIENT E2E SUMMARY: ", _passed, " passed, ", _failed, " failed.")
	NetworkManager.shutdown_network()
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(1 if _failed > 0 else 0)
