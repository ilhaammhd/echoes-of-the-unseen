extends Node

# Server-authoritative lobby registry, ready state synchronization, and match launch validation.

signal lobby_updated(players_dict: Dictionary, room_code: String, max_players: int)
signal lobby_error(message: String)
signal match_launching
signal player_disconnected_in_match(peer_id: int, player_name: String)

const SPAWN_POSITIONS: Array[Vector3] = [
	Vector3(0.0, 0.1, 3.3),
	Vector3(-2.1, 0.1, 2.5),
	Vector3(2.1, 0.1, 2.5),
	Vector3(-2.3, 0.1, 0.4),
	Vector3(2.3, 0.1, 0.4)
]

const SPAWN_YAWS: Array[float] = [
	0.0,
	-0.48,
	0.48,
	-1.10,
	1.10
]

var players: Dictionary = {} # int peer_id -> Dictionary
var lobby_room_code: String = ""
var lobby_max_players: int = 4
var match_in_progress: bool = false

func clear_lobby_state() -> void:
	players.clear()
	lobby_room_code = ""
	match_in_progress = false
	lobby_updated.emit(players, lobby_room_code, lobby_max_players)

func initialize_host_lobby(host_name: String, code: String, max_p: int) -> void:
	players.clear()
	lobby_room_code = code
	lobby_max_players = clampi(max_p, 2, 5)
	match_in_progress = false
	players[1] = {
		"peer_id": 1,
		"name": host_name,
		"ready": true,
		"is_host": true,
		"spawn_index": 0
	}
	lobby_updated.emit(players, lobby_room_code, lobby_max_players)

func send_client_registration(display_name: String, expected_code: String) -> void:
	if not NetworkManager.has_active_connection() or multiplayer.is_server():
		return
	_rpc_register_player.rpc_id(1, display_name, expected_code)

func toggle_local_ready() -> void:
	if not NetworkManager.has_active_connection():
		return
	var my_id := multiplayer.get_unique_id()
	if my_id == 1:
		return
	var current_ready := bool(players.get(my_id, {}).get("ready", false))
	_rpc_set_ready.rpc_id(1, not current_ready)

func can_host_start_match() -> bool:
	if not NetworkManager.is_host() or match_in_progress:
		return false
	if players.size() < 2 or players.size() > 5:
		return false
	for p_val in players.values():
		var p: Dictionary = p_val
		if not bool(p.get("ready", false)):
			return false
	return true

func host_start_match() -> bool:
	if not NetworkManager.is_host():
		lobby_error.emit("Only the host can start the match.")
		return false
	if players.size() < 2:
		lobby_error.emit("At least 2 connected players are required to start.")
		return false
	if not can_host_start_match():
		lobby_error.emit("Wait until all connected players mark READY.")
		return false

	match_in_progress = true
	var peer_ids := get_sorted_peer_ids()
	for idx in range(peer_ids.size()):
		var pid := peer_ids[idx]
		players[pid]["spawn_index"] = idx

	_broadcast_lobby()

	if is_instance_valid(RoleManager):
		RoleManager.server_assign_roles(peer_ids)
	if is_instance_valid(VotingManager):
		VotingManager.server_initialize_round(peer_ids)

	_rpc_begin_match.rpc()
	return true

func get_sorted_peer_ids() -> Array[int]:
	var ids: Array[int] = []
	for k in players.keys():
		ids.append(int(k))
	ids.sort()
	return ids

func get_player_name(peer_id: int) -> String:
	if players.has(peer_id):
		return str(players[peer_id].get("name", "Player " + str(peer_id)))
	return "Player " + str(peer_id)

func get_spawn_transform_for_peer(peer_id: int) -> Dictionary:
	var idx := int(players.get(peer_id, {}).get("spawn_index", 0))
	idx = clampi(idx, 0, SPAWN_POSITIONS.size() - 1)
	return {
		"position": SPAWN_POSITIONS[idx],
		"yaw": SPAWN_YAWS[idx]
	}

func handle_peer_disconnected(peer_id: int) -> void:
	var old_name := get_player_name(peer_id)
	var existed := players.has(peer_id)
	players.erase(peer_id)
	if NetworkManager.is_host():
		_broadcast_lobby()
		if match_in_progress and existed:
			_rpc_notify_player_left.rpc(peer_id, old_name)
			if is_instance_valid(VotingManager):
				VotingManager.server_handle_player_disconnected(peer_id, old_name)
	elif existed and match_in_progress:
		player_disconnected_in_match.emit(peer_id, old_name)

func _deduplicate_name(desired: String, requester_id: int) -> String:
	var base := NetworkManager.sanitize_player_name(desired)
	var candidate := base
	var suffix := 2
	while true:
		var collision := false
		for pid in players.keys():
			if int(pid) != requester_id and str(players[pid].get("name", "")).to_lower() == candidate.to_lower():
				collision = true
				break
		if not collision:
			return candidate
		candidate = base + " " + str(suffix)
		suffix += 1
	return base

func _next_available_spawn_index() -> int:
	var used: Dictionary = {}
	for p in players.values():
		used[int((p as Dictionary).get("spawn_index", 0))] = true
	for i in range(5):
		if not used.has(i):
			return i
	return 0

func _broadcast_lobby() -> void:
	if not NetworkManager.is_host():
		return
	_rpc_sync_lobby.rpc(players.duplicate(true), lobby_room_code, lobby_max_players, match_in_progress)

@rpc("any_peer", "reliable")
func _rpc_register_player(desired_name: String, submitted_code: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 1:
		return
	if match_in_progress:
		_rpc_registration_rejected.rpc_id(sender_id, "Match is already in progress.")
		if NetworkManager.enet_peer != null:
			NetworkManager.enet_peer.disconnect_peer(sender_id, true)
		return
	if players.size() >= lobby_max_players:
		_rpc_registration_rejected.rpc_id(sender_id, "Lobby is full (" + str(lobby_max_players) + " players max).")
		if NetworkManager.enet_peer != null:
			NetworkManager.enet_peer.disconnect_peer(sender_id, true)
		return
	var trimmed_sub := submitted_code.strip_edges().to_upper()
	if not trimmed_sub.is_empty() and trimmed_sub != lobby_room_code:
		_rpc_registration_rejected.rpc_id(sender_id, "Room code mismatch. Verify the host's room code.")
		if NetworkManager.enet_peer != null:
			NetworkManager.enet_peer.disconnect_peer(sender_id, true)
		return

	var unique_name := _deduplicate_name(desired_name, sender_id)
	players[sender_id] = {
		"peer_id": sender_id,
		"name": unique_name,
		"ready": false,
		"is_host": false,
		"spawn_index": _next_available_spawn_index()
	}
	_broadcast_lobby()

@rpc("authority", "reliable")
func _rpc_registration_rejected(reason: String) -> void:
	NetworkManager.shutdown_network("")
	NetworkManager._set_state(NetworkManager.ConnState.FAILED, reason)
	lobby_error.emit(reason)

@rpc("any_peer", "reliable")
func _rpc_set_ready(is_ready: bool) -> void:
	if not multiplayer.is_server() or match_in_progress:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 1 or not players.has(sender_id):
		return
	players[sender_id]["ready"] = is_ready
	_broadcast_lobby()

@rpc("authority", "call_local", "reliable")
func _rpc_sync_lobby(roster_dict: Dictionary, code: String, max_p: int, in_progress: bool) -> void:
	var snapshot := roster_dict.duplicate(true)
	players.clear()
	for k in snapshot.keys():
		players[int(k)] = (snapshot[k] as Dictionary).duplicate(true)
	lobby_room_code = code
	lobby_max_players = max_p
	match_in_progress = in_progress
	NetworkManager.room_code = code
	lobby_updated.emit(players, lobby_room_code, lobby_max_players)

@rpc("authority", "call_local", "reliable")
func _rpc_begin_match() -> void:
	match_in_progress = true
	match_launching.emit()

@rpc("authority", "call_local", "reliable")
func _rpc_notify_player_left(peer_id: int, player_name: String) -> void:
	players.erase(peer_id)
	player_disconnected_in_match.emit(peer_id, player_name)
	lobby_updated.emit(players, lobby_room_code, lobby_max_players)
