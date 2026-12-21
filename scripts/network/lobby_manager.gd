extends Node
## Server-authoritative lobby: registration, unique names, ready state, spawn slots,
## match start and the scene-ready handshake.
##
## Rules enforced on the host:
## - Only registered peers receive lobby or match traffic (see NetBroadcast).
## - A connection that does not register within `registration_timeout_sec` is disconnected.
## - Registration is refused on protocol mismatch, full lobby, wrong room code or match in progress.
## - Rejected peers are told why, then disconnected after a short delay so the message arrives.
## - In-match node RPCs only flow after the scene-ready handshake.

signal lobby_updated(players_dict: Dictionary, room_code: String, max_players: int)
signal lobby_error(message: String)
signal match_launching
signal player_disconnected_in_match(peer_id: int, player_name: String)
signal scene_sync_enabled
## Host-side diagnostics.
signal peer_rejected(peer_id: int, reason: String)
signal peer_registration_timed_out(peer_id: int)

const SPAWN_POSITIONS: Array[Vector3] = [
	Vector3(0.0, 0.1, 3.3),
	Vector3(-2.1, 0.1, 2.5),
	Vector3(2.1, 0.1, 2.5),
	Vector3(-2.3, 0.1, 0.4),
	Vector3(2.3, 0.1, 0.4)
]
const SPAWN_YAWS: Array[float] = [0.0, -0.48, 0.48, -1.10, 1.10]
const KICK_DELAY_SEC := 0.5

var registration_timeout_sec: float = 10.0

var players: Dictionary = {} # int peer_id -> {peer_id, name, ready, is_host, spawn_index}
var lobby_room_code: String = ""
var lobby_max_players: int = 4
var match_in_progress: bool = false
## Host-only. Seeds role assignment and anomalies. Never sent to clients (it would reveal roles).
var match_seed: int = 0
## True once this peer may send/receive in-match node RPCs.
var local_sync_enabled: bool = false

var _pending_registration: Dictionary = {} # peer_id -> connected_at_ms (host)
var _scene_ready_peers: Dictionary = {}    # peer_id -> true (host)
var _pending_scene_acks: Dictionary = {}   # peer_id -> true (host, waiting for host scene)
var _host_scene_ready: bool = false
var _ready_limiter := RateLimiter.new(6, 3.0)

func clear_lobby_state() -> void:
	players.clear()
	lobby_room_code = ""
	match_in_progress = false
	match_seed = 0
	local_sync_enabled = false
	_pending_registration.clear()
	_scene_ready_peers.clear()
	_pending_scene_acks.clear()
	_host_scene_ready = false
	_ready_limiter.clear()
	lobby_updated.emit(players, lobby_room_code, lobby_max_players)

func initialize_host_lobby(host_name: String, code: String, max_p: int) -> void:
	clear_lobby_state()
	lobby_room_code = code
	lobby_max_players = clampi(max_p, 2, 5)
	players[1] = {"peer_id": 1, "name": host_name, "ready": true, "is_host": true, "spawn_index": 0}
	lobby_updated.emit(players, lobby_room_code, lobby_max_players)

# ------------------------------------------------------------------ queries

func get_sorted_peer_ids() -> Array[int]:
	var ids: Array[int] = []
	for k in players.keys():
		ids.append(int(k))
	ids.sort()
	return ids

func get_registered_client_ids() -> Array[int]:
	var ids: Array[int] = []
	for k in players.keys():
		if int(k) != 1:
			ids.append(int(k))
	return ids

func get_scene_ready_client_ids() -> Array[int]:
	var ids: Array[int] = []
	for k in _scene_ready_peers.keys():
		if players.has(k) and int(k) != 1:
			ids.append(int(k))
	return ids

func is_peer_scene_ready(peer_id: int) -> bool:
	return peer_id == 1 or _scene_ready_peers.has(peer_id)

func get_pending_registration_count() -> int:
	return _pending_registration.size()

func get_player_name(peer_id: int) -> String:
	if players.has(peer_id):
		return str(players[peer_id].get("name", "Player %d" % peer_id))
	return "Player %d" % peer_id

func get_spawn_transform_for_peer(peer_id: int) -> Dictionary:
	var idx := clampi(int(players.get(peer_id, {}).get("spawn_index", 0)), 0, SPAWN_POSITIONS.size() - 1)
	return {"position": SPAWN_POSITIONS[idx], "yaw": SPAWN_YAWS[idx]}

func can_host_start_match() -> bool:
	if not NetworkManager.is_host() or match_in_progress:
		return false
	if players.size() < 2 or players.size() > 5:
		return false
	for p in players.values():
		if not bool((p as Dictionary).get("ready", false)):
			return false
	return true

# ------------------------------------------------------------------ host lifecycle

func server_on_peer_connected(peer_id: int) -> void:
	if NetworkManager.is_host():
		_pending_registration[peer_id] = Time.get_ticks_msec()

func _process(_delta: float) -> void:
	if _pending_registration.is_empty() or not NetworkManager.is_host():
		return
	var now := Time.get_ticks_msec()
	var limit_ms := int(registration_timeout_sec * 1000.0)
	for pid in _pending_registration.keys():
		if now - int(_pending_registration[pid]) > limit_ms:
			_pending_registration.erase(pid)
			push_warning("LobbyManager: peer %d did not register in time; disconnecting." % pid)
			peer_registration_timed_out.emit(pid)
			_kick_peer(pid)

func host_start_match() -> bool:
	if not NetworkManager.is_host():
		lobby_error.emit("Only the host can start the match.")
		return false
	if players.size() < 2:
		lobby_error.emit("At least 2 connected players are required to start.")
		return false
	if not can_host_start_match():
		lobby_error.emit("Wait until every connected player is READY.")
		return false

	match_in_progress = true
	match_seed = _choose_match_seed()
	_scene_ready_peers.clear()
	_pending_scene_acks.clear()
	_host_scene_ready = false
	local_sync_enabled = false
	var peer_ids := get_sorted_peer_ids()
	for idx in range(peer_ids.size()):
		players[peer_ids[idx]]["spawn_index"] = idx
	_broadcast_lobby()
	RoleManager.server_assign_roles(peer_ids, match_seed)
	VotingManager.server_initialize_round(peer_ids)
	NetBroadcast.to_registered(self, &"_rpc_begin_match", [], true)
	return true

func _choose_match_seed() -> int:
	var custom := int(SettingsManager.get_setting("custom_seed", 0))
	if custom != 0:
		return custom
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return maxi(1, rng.randi() & 0x7FFFFFFF)

## Host-side handling of a departed peer (called by NetworkManager).
func handle_peer_disconnected(peer_id: int) -> void:
	_pending_registration.erase(peer_id)
	_scene_ready_peers.erase(peer_id)
	_pending_scene_acks.erase(peer_id)
	if not players.has(peer_id):
		return
	var old_name := get_player_name(peer_id)
	players.erase(peer_id)
	_broadcast_lobby()
	if match_in_progress:
		NetBroadcast.to_registered(self, &"_rpc_notify_player_left", [peer_id, old_name], true)
		VotingManager.server_handle_player_disconnected(peer_id, old_name)
		RoleManager.server_forget_peer(peer_id)

func _reject(peer_id: int, reason: String) -> void:
	push_warning("LobbyManager: rejecting peer %d: %s" % [peer_id, reason])
	peer_rejected.emit(peer_id, reason)
	_rpc_registration_rejected.rpc_id(peer_id, reason)
	get_tree().create_timer(KICK_DELAY_SEC).timeout.connect(_kick_peer.bind(peer_id))

func _kick_peer(peer_id: int) -> void:
	if NetworkManager.enet_peer != null and NetworkManager.is_host() and multiplayer.get_peers().has(peer_id):
		NetworkManager.enet_peer.disconnect_peer(peer_id)

func _deduplicate_name(desired: String, requester_id: int) -> String:
	var base := NetworkManager.sanitize_player_name(desired)
	var candidate := base
	var suffix := 2
	while suffix < 100:
		var collision := false
		for pid in players.keys():
			if int(pid) != requester_id and str(players[pid].get("name", "")).to_lower() == candidate.to_lower():
				collision = true
				break
		if not collision:
			return candidate
		candidate = "%s %d" % [base.substr(0, 13), suffix]
		suffix += 1
	return "%s %d" % [base.substr(0, 10), requester_id % 100000]

func _next_available_spawn_index() -> int:
	var used: Dictionary = {}
	for p in players.values():
		used[int((p as Dictionary).get("spawn_index", 0))] = true
	for i in range(SPAWN_POSITIONS.size()):
		if not used.has(i):
			return i
	return 0

func _broadcast_lobby() -> void:
	if NetworkManager.is_host():
		NetBroadcast.to_registered(self, &"_rpc_sync_lobby", [players.duplicate(true), lobby_room_code, lobby_max_players, match_in_progress], true)

# ------------------------------------------------------------------ client API

func send_client_registration(display_name: String, expected_code: String) -> void:
	if NetworkManager.has_active_connection() and not multiplayer.is_server():
		_rpc_register_player.rpc_id(1, display_name, expected_code, NetworkManager.get_protocol_version())

func toggle_local_ready() -> void:
	if not NetworkManager.has_active_connection():
		return
	var my_id := multiplayer.get_unique_id()
	if my_id == 1 or not players.has(my_id):
		return
	_rpc_set_ready.rpc_id(1, not bool(players[my_id].get("ready", false)))

## Called by the multiplayer session once main.tscn has spawned its characters.
func local_scene_ready() -> void:
	if not NetworkManager.has_active_connection():
		return
	if multiplayer.is_server():
		_host_scene_ready = true
		local_sync_enabled = true
		for pid in _pending_scene_acks.keys():
			_ack_scene_ready(int(pid))
		_pending_scene_acks.clear()
		scene_sync_enabled.emit()
	else:
		_rpc_client_scene_ready.rpc_id(1)

func _ack_scene_ready(peer_id: int) -> void:
	if players.has(peer_id):
		_scene_ready_peers[peer_id] = true
		_rpc_scene_sync_enabled.rpc_id(peer_id)

# ------------------------------------------------------------------ RPC endpoints

@rpc("any_peer", "call_remote", "reliable")
func _rpc_register_player(desired_name: String, submitted_code: String, protocol_version: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 1 or players.has(sender):
		return # Duplicate registrations are ignored; the first one stands.
	_pending_registration.erase(sender)
	var code := NetworkManager.sanitize_room_code(submitted_code)
	var reason := ""
	if protocol_version != NetworkManager.PROTOCOL_VERSION:
		reason = "Game version mismatch (host uses protocol %d, you use %d). Both players need the same build." % [NetworkManager.PROTOCOL_VERSION, protocol_version]
	elif match_in_progress:
		reason = "The match is already in progress."
	elif players.size() >= lobby_max_players:
		reason = "The lobby is full (%d players max)." % lobby_max_players
	elif not code.is_empty() and code != lobby_room_code:
		reason = "Room code mismatch. Check the host's room code."
	if not reason.is_empty():
		_reject(sender, reason)
		return
	players[sender] = {
		"peer_id": sender,
		"name": _deduplicate_name(desired_name, sender),
		"ready": false,
		"is_host": false,
		"spawn_index": _next_available_spawn_index()
	}
	_broadcast_lobby()

@rpc("authority", "call_remote", "reliable")
func _rpc_registration_rejected(reason: String) -> void:
	lobby_error.emit(reason)
	NetworkManager.call_deferred("fail_connection", reason)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_set_ready(is_ready: bool) -> void:
	if not multiplayer.is_server() or match_in_progress:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 1 or not players.has(sender) or not _ready_limiter.allow(sender):
		return
	players[sender]["ready"] = is_ready
	_broadcast_lobby()

@rpc("authority", "call_local", "reliable")
func _rpc_sync_lobby(roster_dict: Dictionary, code: String, max_p: int, in_progress: bool) -> void:
	var snapshot := roster_dict.duplicate(true)
	players.clear()
	for k in snapshot.keys():
		if typeof(snapshot[k]) == TYPE_DICTIONARY:
			players[int(k)] = (snapshot[k] as Dictionary).duplicate(true)
	lobby_room_code = code
	lobby_max_players = clampi(max_p, 2, 5)
	match_in_progress = in_progress
	NetworkManager.room_code = code
	lobby_updated.emit(players, lobby_room_code, lobby_max_players)

@rpc("authority", "call_local", "reliable")
func _rpc_begin_match() -> void:
	match_in_progress = true
	local_sync_enabled = false
	match_launching.emit()

@rpc("authority", "call_local", "reliable")
func _rpc_notify_player_left(peer_id: int, player_name: String) -> void:
	players.erase(peer_id)
	player_disconnected_in_match.emit(peer_id, player_name)
	lobby_updated.emit(players, lobby_room_code, lobby_max_players)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_client_scene_ready() -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if not players.has(sender) or not match_in_progress:
		return
	if _host_scene_ready:
		_ack_scene_ready(sender)
	else:
		_pending_scene_acks[sender] = true

@rpc("authority", "call_remote", "reliable")
func _rpc_scene_sync_enabled() -> void:
	local_sync_enabled = true
	scene_sync_enabled.emit()
