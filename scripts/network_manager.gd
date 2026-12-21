extends Node

# Built-in Godot 4 ENetMultiplayerPeer manager for Local Wi-Fi sessions (2-5 players)
# Includes manual IPv4 + Port entry and optional UDP broadcast LAN session discovery.

enum ConnState {
	IDLE = 0,
	CONNECTING = 1,
	CONNECTED = 2,
	FAILED = 3
}

signal connection_state_changed(state: int, message: String)
signal peer_joined_network(peer_id: int)
signal peer_left_network(peer_id: int)
signal server_disconnected_network
signal lan_sessions_updated(sessions: Array[Dictionary])

const DEFAULT_PORT: int = 7777
const DISCOVERY_PORT: int = 7778
const DISCOVERY_MAGIC: String = "ECHOES_LAN_V1"
const CONNECT_TIMEOUT_SEC: float = 8.0

var conn_state: int = ConnState.IDLE
var status_message: String = "Not connected."
var enet_peer: ENetMultiplayerPeer = null

var local_player_name: String = "Sleeper"
var room_code: String = ""
var requested_room_code: String = ""
var active_port: int = DEFAULT_PORT
var max_players: int = 4

var _connect_timer: float = 0.0
var _udp_broadcaster: PacketPeerUDP = null
var _udp_listener: PacketPeerUDP = null
var _broadcast_accum: float = 0.0
var _discovered_sessions: Dictionary = {} # key "ip:port" -> Dictionary

func _ready() -> void:
	local_player_name = str(SettingsManager.get_setting("player_alias", "Sleeper"))
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func generate_room_code() -> String:
	const CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var code := ""
	for i in range(5):
		code += CHARS[rng.randi_range(0, CHARS.length() - 1)]
	return code

func get_local_wifi_ipv4() -> String:
	var addresses := IP.get_local_addresses()
	var fallback_lan := ""
	for addr in addresses:
		if ":" in addr or addr.begins_with("127.") or addr.begins_with("169.254."):
			continue
		if addr.begins_with("192.168.") or addr.begins_with("10."):
			return addr
		if addr.begins_with("172."):
			var parts := addr.split(".")
			if parts.size() == 4:
				var second := int(parts[1])
				if second >= 16 and second <= 31:
					return addr
		if fallback_lan.is_empty():
			fallback_lan = addr
	return fallback_lan if not fallback_lan.is_empty() else "127.0.0.1"

func get_all_local_ipv4s() -> Array[String]:
	var result: Array[String] = []
	for addr in IP.get_local_addresses():
		if ":" in addr or addr.begins_with("169.254."):
			continue
		if not result.has(addr):
			result.append(addr)
	if not result.has("127.0.0.1"):
		result.append("127.0.0.1")
	return result

func sanitize_player_name(raw_name: String) -> String:
	var cleaned := raw_name.strip_edges()
	var out := ""
	for i in range(cleaned.length()):
		var ch := cleaned[i]
		if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch in [" ", "_", "-"]:
			out += ch
	out = out.strip_edges().substr(0, 16)
	return out if not out.is_empty() else "Sleeper"

func is_valid_host_address(host: String) -> bool:
	var trimmed := host.strip_edges()
	if trimmed.is_empty():
		return false
	if trimmed == "localhost":
		return true
	var parts := trimmed.split(".")
	if parts.size() != 4:
		return false
	for p in parts:
		if not p.is_valid_int():
			return false
		var v := int(p)
		if v < 0 or v > 255:
			return false
	return true

func host_local_game(port: int, max_player_count: int, host_display_name: String, custom_room_code: String = "") -> int:
	shutdown_network()
	if port < 1024 or port > 65535:
		_set_state(ConnState.FAILED, "Invalid port. Choose a port between 1024 and 65535.")
		return ERR_INVALID_PARAMETER

	max_players = clampi(max_player_count, 2, 5)
	local_player_name = sanitize_player_name(host_display_name)
	SettingsManager.set_setting("player_alias", local_player_name, "network")
	room_code = custom_room_code.strip_edges().to_upper() if not custom_room_code.strip_edges().is_empty() else generate_room_code()
	active_port = port

	var peer := ENetMultiplayerPeer.new()
	# ENet create_server takes max remote clients (total players minus host participant = 1..4)
	var err := peer.create_server(port, max_players - 1)
	if err != OK:
		_set_state(ConnState.FAILED, "Failed to bind UDP port " + str(port) + " (Error " + str(err) + "). Check if another instance is using it.")
		return err

	enet_peer = peer
	multiplayer.multiplayer_peer = enet_peer
	_start_lan_broadcaster()

	if is_instance_valid(LobbyManager):
		LobbyManager.initialize_host_lobby(local_player_name, room_code, max_players)

	var ip := get_local_wifi_ipv4()
	_set_state(ConnState.CONNECTED, "Hosting on " + ip + ":" + str(port) + "  |  Room Code: " + room_code)
	return OK

func join_local_game(host_ip: String, port: int, client_display_name: String, expected_code: String = "") -> int:
	shutdown_network()
	var clean_ip := host_ip.strip_edges()
	if clean_ip == "localhost":
		clean_ip = "127.0.0.1"
	if not is_valid_host_address(clean_ip):
		_set_state(ConnState.FAILED, "Enter a valid IPv4 address (for example 192.168.1.25 or 127.0.0.1).")
		return ERR_INVALID_PARAMETER
	if port < 1024 or port > 65535:
		_set_state(ConnState.FAILED, "Invalid port. Enter a port between 1024 and 65535.")
		return ERR_INVALID_PARAMETER

	local_player_name = sanitize_player_name(client_display_name)
	SettingsManager.set_setting("player_alias", local_player_name, "network")
	requested_room_code = expected_code.strip_edges().to_upper()
	active_port = port

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(clean_ip, port)
	if err != OK:
		_set_state(ConnState.FAILED, "Could not start client socket (Error " + str(err) + ").")
		return err

	enet_peer = peer
	multiplayer.multiplayer_peer = enet_peer
	_connect_timer = CONNECT_TIMEOUT_SEC
	_set_state(ConnState.CONNECTING, "Connecting to " + clean_ip + ":" + str(port) + "...")
	return OK

func shutdown_network(custom_message: String = "Disconnected.") -> void:
	_stop_lan_discovery()
	_connect_timer = 0.0
	if is_instance_valid(LobbyManager):
		LobbyManager.clear_lobby_state()
	if is_instance_valid(RoleManager):
		RoleManager.clear_role_state()
	if is_instance_valid(VotingManager):
		VotingManager.clear_voting_state()
	if enet_peer != null:
		enet_peer.close()
		enet_peer = null
	multiplayer.multiplayer_peer = null
	room_code = ""
	requested_room_code = ""
	_set_state(ConnState.IDLE, custom_message)

func has_active_connection() -> bool:
	if enet_peer == null or multiplayer.multiplayer_peer == null:
		return false
	if conn_state != ConnState.CONNECTED:
		return false
	return enet_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

func is_host() -> bool:
	return has_active_connection() and multiplayer.is_server()

func get_local_peer_id() -> int:
	if not has_active_connection():
		return 0
	return multiplayer.get_unique_id()

# --- Optional UDP Broadcast LAN Discovery ---
func start_lan_listener() -> void:
	_stop_lan_listener_only()
	_discovered_sessions.clear()
	var udp := PacketPeerUDP.new()
	var err := udp.bind(DISCOVERY_PORT)
	if err == OK:
		_udp_listener = udp

func stop_lan_listener() -> void:
	_stop_lan_listener_only()

func _start_lan_broadcaster() -> void:
	_stop_lan_broadcaster_only()
	var udp := PacketPeerUDP.new()
	udp.set_broadcast_enabled(true)
	if udp.set_dest_address("255.255.255.255", DISCOVERY_PORT) == OK:
		_udp_broadcaster = udp
		_broadcast_accum = 0.0

func _stop_lan_broadcaster_only() -> void:
	if _udp_broadcaster != null:
		_udp_broadcaster.close()
		_udp_broadcaster = null

func _stop_lan_listener_only() -> void:
	if _udp_listener != null:
		_udp_listener.close()
		_udp_listener = null

func _stop_lan_discovery() -> void:
	_stop_lan_broadcaster_only()
	_stop_lan_listener_only()
	_discovered_sessions.clear()

func _process(delta: float) -> void:
	if conn_state == ConnState.CONNECTING:
		_connect_timer -= delta
		if _connect_timer <= 0.0:
			shutdown_network("")
			_set_state(ConnState.FAILED, "Connection timed out. Verify Host IP, Port, Wi-Fi network, and firewall settings.")

	# Host LAN beacon broadcast (only while lobby is open before match start)
	if _udp_broadcaster != null and is_host():
		_broadcast_accum += delta
		if _broadcast_accum >= 1.5:
			_broadcast_accum = 0.0
			var in_lobby := true
			var p_count := 1
			if is_instance_valid(LobbyManager):
				in_lobby = not LobbyManager.match_in_progress
				p_count = LobbyManager.players.size()
			if in_lobby:
				var payload := JSON.stringify({
					"magic": DISCOVERY_MAGIC,
					"room_code": room_code,
					"host_name": local_player_name,
					"port": active_port,
					"players": p_count,
					"max_players": max_players
				})
				_udp_broadcaster.put_packet(payload.to_utf8_buffer())

	# Client LAN beacon listener
	if _udp_listener != null:
		var changed := false
		var now_sec := Time.get_ticks_msec() / 1000.0
		while _udp_listener.get_available_packet_count() > 0:
			var pkt := _udp_listener.get_packet().get_string_from_utf8()
			var sender_ip := _udp_listener.get_packet_ip()
			var parsed: Variant = JSON.parse_string(pkt)
			if typeof(parsed) == TYPE_DICTIONARY:
				var d: Dictionary = parsed
				if str(d.get("magic", "")) == DISCOVERY_MAGIC and not sender_ip.is_empty():
					var p := int(d.get("port", DEFAULT_PORT))
					var key := sender_ip + ":" + str(p)
					_discovered_sessions[key] = {
						"ip": sender_ip,
						"port": p,
						"room_code": str(d.get("room_code", "")),
						"host_name": str(d.get("host_name", "Host")),
						"players": int(d.get("players", 1)),
						"max_players": int(d.get("max_players", 4)),
						"last_seen": now_sec
					}
					changed = true
		for k in _discovered_sessions.keys():
			if now_sec - float(_discovered_sessions[k].get("last_seen", 0.0)) > 5.0:
				_discovered_sessions.erase(k)
				changed = true
		if changed:
			var list: Array[Dictionary] = []
			for v in _discovered_sessions.values():
				list.append(v)
			lan_sessions_updated.emit(list)

func _on_peer_connected(id: int) -> void:
	peer_joined_network.emit(id)

func _on_peer_disconnected(id: int) -> void:
	if is_instance_valid(LobbyManager):
		LobbyManager.handle_peer_disconnected(id)
	peer_left_network.emit(id)

func _on_connected_to_server() -> void:
	_connect_timer = 0.0
	_stop_lan_listener_only()
	_set_state(ConnState.CONNECTED, "Connected to host. Registering in lobby...")
	if is_instance_valid(LobbyManager):
		LobbyManager.send_client_registration(local_player_name, requested_room_code)

func _on_connection_failed() -> void:
	shutdown_network("")
	_set_state(ConnState.FAILED, "Connection failed. Host unreachable or lobby full.")

func _on_server_disconnected() -> void:
	var was_in_match := is_instance_valid(GameManager) and GameManager.current_mode == GameManager.Mode.MULTIPLAYER
	shutdown_network("")
	_set_state(ConnState.FAILED, "Host closed the session.")
	server_disconnected_network.emit()
	if was_in_match and is_instance_valid(GameManager):
		GameManager.return_to_main_menu("Disconnected: the host closed the local Wi-Fi session.")

func _set_state(new_state: int, msg: String) -> void:
	conn_state = new_state
	status_message = msg
	connection_state_changed.emit(conn_state, status_message)
