extends Node
## ENet transport for local Wi-Fi sessions (2-5 players): owns the MultiplayerPeer,
## connection state, address helpers and optional UDP LAN discovery.
## Lobby/game rules live in LobbyManager; this script only moves bytes and reports state.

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
signal lan_discovery_status_changed(available: bool, message: String)

const DEFAULT_PORT: int = 7777
const DISCOVERY_PORT: int = 7778
const DISCOVERY_MAGIC: String = "ECHOES_LAN_V2"
const CONNECT_TIMEOUT_SEC: float = 8.0
const MIN_PORT: int = 1024
const MAX_PORT: int = 65535
## Bump whenever any RPC signature or lobby protocol changes. Mismatched builds are refused.
const PROTOCOL_VERSION: int = 2
const VIRTUAL_ADAPTER_HINTS: Array[String] = [
	"vethernet", "virtualbox", "vmware", "hyper-v", "vbox", "docker", "wsl", "utun",
	"tun", "tap", "zerotier", "tailscale", "hamachi", "loopback", "bridge", "awdl", "llw"
]

## Test hooks (left at defaults in normal play).
var protocol_version_override: int = -1
var auto_register: bool = true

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
var _discovered_sessions: Dictionary = {}

func _ready() -> void:
	local_player_name = sanitize_player_name(str(SettingsManager.get_setting("player_alias", "Sleeper")))
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func get_protocol_version() -> int:
	return protocol_version_override if protocol_version_override >= 0 else PROTOCOL_VERSION

# ------------------------------------------------------------------ validation helpers

static func generate_room_code() -> String:
	const CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var code := ""
	for i in range(5):
		code += CHARS[rng.randi_range(0, CHARS.length() - 1)]
	return code

static func sanitize_player_name(raw_name: String) -> String:
	var out := ""
	for ch in raw_name.strip_edges():
		if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch in [" ", "_", "-"]:
			out += ch
	out = out.strip_edges().substr(0, 16)
	return out if not out.is_empty() else "Sleeper"

static func sanitize_room_code(raw: String) -> String:
	var out := ""
	for ch in raw.strip_edges().to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"):
			out += ch
	return out.substr(0, 8)

static func is_valid_ipv4(host: String) -> bool:
	var parts := host.strip_edges().split(".")
	if parts.size() != 4:
		return false
	for p in parts:
		if p.is_empty() or p.length() > 3 or not p.is_valid_int():
			return false
		var v := int(p)
		if v < 0 or v > 255:
			return false
	return true

static func is_valid_host_address(host: String) -> bool:
	var trimmed := host.strip_edges()
	return trimmed == "localhost" or is_valid_ipv4(trimmed)

static func is_valid_port(port: int) -> bool:
	return port >= MIN_PORT and port <= MAX_PORT

static func is_private_ipv4(addr: String) -> bool:
	if not is_valid_ipv4(addr):
		return false
	if addr.begins_with("192.168.") or addr.begins_with("10."):
		return true
	if addr.begins_with("172."):
		var second := int(addr.split(".")[1])
		return second >= 16 and second <= 31
	return false

## Private IPv4 addresses ranked so a physical Wi-Fi/Ethernet adapter is listed first and
## virtual adapters (Hyper-V, VirtualBox, VPNs, WSL) last.
func get_lan_candidates() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for iface in IP.get_local_interfaces():
		var if_name := str(iface.get("name", ""))
		var friendly := str(iface.get("friendly", if_name))
		var lower := (if_name + " " + friendly).to_lower()
		var is_virtual := false
		for hint in VIRTUAL_ADAPTER_HINTS:
			if lower.contains(hint):
				is_virtual = true
				break
		for addr in iface.get("addresses", []):
			var a := str(addr)
			if not is_private_ipv4(a):
				continue
			var score := 0
			if is_virtual:
				score -= 100
			if lower.contains("wi-fi") or lower.contains("wifi") or lower.contains("wlan") or lower.contains("wireless") or if_name == "en0":
				score += 20
			if a.begins_with("192.168."):
				score += 5
			elif a.begins_with("10."):
				score += 3
			out.append({"ip": a, "interface": friendly if not friendly.is_empty() else if_name, "virtual": is_virtual, "score": score})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["score"]) > int(y["score"]))
	return out

func get_local_wifi_ipv4() -> String:
	var candidates := get_lan_candidates()
	return str(candidates[0]["ip"]) if not candidates.is_empty() else "127.0.0.1"

# ------------------------------------------------------------------ host / join

func host_local_game(port: int, max_player_count: int, host_display_name: String, custom_room_code: String = "") -> int:
	shutdown_network("")
	if not is_valid_port(port):
		_set_state(ConnState.FAILED, "Invalid port. Choose a port between %d and %d." % [MIN_PORT, MAX_PORT])
		return ERR_INVALID_PARAMETER
	max_players = clampi(max_player_count, 2, 5)
	local_player_name = sanitize_player_name(host_display_name)
	SettingsManager.set_setting("player_alias", local_player_name, "network")
	var clean_code := sanitize_room_code(custom_room_code)
	room_code = clean_code if not clean_code.is_empty() else generate_room_code()
	active_port = port

	var peer := ENetMultiplayerPeer.new()
	# The host is a participant, so ENet only needs (max_players - 1) remote client slots.
	var err := peer.create_server(port, max_players - 1)
	if err != OK:
		_set_state(ConnState.FAILED, "Could not open UDP port %d (error %d). Another program or game instance may be using it." % [port, err])
		return err

	enet_peer = peer
	multiplayer.multiplayer_peer = enet_peer
	LobbyManager.initialize_host_lobby(local_player_name, room_code, max_players)
	_start_lan_broadcaster()
	_set_state(ConnState.CONNECTED, "Hosting on %s:%d  |  Room Code: %s" % [get_local_wifi_ipv4(), port, room_code])
	return OK

func join_local_game(host_ip: String, port: int, client_display_name: String, expected_code: String = "") -> int:
	shutdown_network("")
	var clean_ip := host_ip.strip_edges()
	if clean_ip == "localhost":
		clean_ip = "127.0.0.1"
	if not is_valid_ipv4(clean_ip):
		_set_state(ConnState.FAILED, "Enter a valid IPv4 address (for example 192.168.1.25, or 127.0.0.1 on this PC).")
		return ERR_INVALID_PARAMETER
	if not is_valid_port(port):
		_set_state(ConnState.FAILED, "Invalid port. Enter a port between %d and %d." % [MIN_PORT, MAX_PORT])
		return ERR_INVALID_PARAMETER

	local_player_name = sanitize_player_name(client_display_name)
	SettingsManager.set_setting("player_alias", local_player_name, "network")
	requested_room_code = sanitize_room_code(expected_code)
	active_port = port

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(clean_ip, port)
	if err != OK:
		_set_state(ConnState.FAILED, "Could not start the network client (error %d)." % err)
		return err
	enet_peer = peer
	multiplayer.multiplayer_peer = enet_peer
	_connect_timer = CONNECT_TIMEOUT_SEC
	_set_state(ConnState.CONNECTING, "Connecting to %s:%d..." % [clean_ip, port])
	return OK

## Ends the session and reports `reason` as a failure.
func fail_connection(reason: String) -> void:
	shutdown_network("")
	_set_state(ConnState.FAILED, reason)

func shutdown_network(custom_message: String = "Disconnected.") -> void:
	_stop_lan_broadcaster()
	_stop_lan_listener()
	_connect_timer = 0.0
	LobbyManager.clear_lobby_state()
	RoleManager.clear_role_state()
	VotingManager.clear_voting_state()
	if enet_peer != null:
		enet_peer.close()
		enet_peer = null
	multiplayer.multiplayer_peer = null
	room_code = ""
	requested_room_code = ""
	_set_state(ConnState.IDLE, custom_message)

func has_active_connection() -> bool:
	if enet_peer == null or multiplayer.multiplayer_peer == null or conn_state != ConnState.CONNECTED:
		return false
	return enet_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

func is_host() -> bool:
	return has_active_connection() and multiplayer.is_server()

func get_local_peer_id() -> int:
	return multiplayer.get_unique_id() if has_active_connection() else 0

# ------------------------------------------------------------------ LAN discovery (optional)

func start_lan_listener() -> void:
	_stop_lan_listener()
	_discovered_sessions.clear()
	var udp := PacketPeerUDP.new()
	var err := udp.bind(DISCOVERY_PORT)
	if err != OK:
		lan_discovery_status_changed.emit(false, "Automatic LAN discovery is unavailable (UDP port %d is busy, often because another game window is open on this PC). Enter the host IP manually." % DISCOVERY_PORT)
		return
	_udp_listener = udp
	lan_discovery_status_changed.emit(true, "Listening for hosts on this Wi-Fi network...")

func stop_lan_listener() -> void:
	_stop_lan_listener()

func _start_lan_broadcaster() -> void:
	_stop_lan_broadcaster()
	var udp := PacketPeerUDP.new()
	udp.set_broadcast_enabled(true)
	var err := udp.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	if err != OK:
		push_warning("NetworkManager: LAN broadcast unavailable (error %d). Clients must enter the IP manually." % err)
		return
	_udp_broadcaster = udp
	_broadcast_accum = 0.0

func _stop_lan_broadcaster() -> void:
	if _udp_broadcaster != null:
		_udp_broadcaster.close()
		_udp_broadcaster = null

func _stop_lan_listener() -> void:
	if _udp_listener != null:
		_udp_listener.close()
		_udp_listener = null
	_discovered_sessions.clear()

func _process(delta: float) -> void:
	if conn_state == ConnState.CONNECTING:
		_connect_timer -= delta
		if _connect_timer <= 0.0:
			fail_connection("Connection timed out. Check the host IP and port, that both devices are on the same Wi-Fi, and that the firewall allows the game.")
	if _udp_broadcaster != null and is_host():
		_broadcast_accum += delta
		if _broadcast_accum >= 1.5:
			_broadcast_accum = 0.0
			if not LobbyManager.match_in_progress:
				var payload := JSON.stringify({
					"magic": DISCOVERY_MAGIC,
					"protocol": PROTOCOL_VERSION,
					"room_code": room_code,
					"host_name": local_player_name,
					"port": active_port,
					"players": LobbyManager.players.size(),
					"max_players": max_players
				})
				_udp_broadcaster.put_packet(payload.to_utf8_buffer())
	if _udp_listener != null:
		_poll_lan_listener()

func _poll_lan_listener() -> void:
	var changed := false
	var now_sec := Time.get_ticks_msec() / 1000.0
	while _udp_listener.get_available_packet_count() > 0:
		var packet := _udp_listener.get_packet()
		var sender_ip := _udp_listener.get_packet_ip()
		if packet.size() > 512 or not is_valid_ipv4(sender_ip):
			continue
		var parsed: Variant = JSON.parse_string(packet.get_string_from_utf8())
		if typeof(parsed) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = parsed
		if str(d.get("magic", "")) != DISCOVERY_MAGIC or int(d.get("protocol", -1)) != PROTOCOL_VERSION:
			continue
		var port := int(d.get("port", DEFAULT_PORT))
		if not is_valid_port(port):
			continue
		_discovered_sessions["%s:%d" % [sender_ip, port]] = {
			"ip": sender_ip,
			"port": port,
			"room_code": sanitize_room_code(str(d.get("room_code", ""))),
			"host_name": sanitize_player_name(str(d.get("host_name", "Host"))),
			"players": clampi(int(d.get("players", 1)), 0, 5),
			"max_players": clampi(int(d.get("max_players", 4)), 2, 5),
			"last_seen": now_sec
		}
		changed = true
	for k in _discovered_sessions.keys():
		if now_sec - float(_discovered_sessions[k]["last_seen"]) > 5.0:
			_discovered_sessions.erase(k)
			changed = true
	if changed:
		var list: Array[Dictionary] = []
		for v in _discovered_sessions.values():
			list.append(v)
		lan_sessions_updated.emit(list)

# ------------------------------------------------------------------ multiplayer callbacks

func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		LobbyManager.server_on_peer_connected(id)
	peer_joined_network.emit(id)

func _on_peer_disconnected(id: int) -> void:
	# Only the host owns the roster; clients learn about departures from host RPCs.
	if multiplayer.is_server():
		LobbyManager.handle_peer_disconnected(id)
	peer_left_network.emit(id)

func _on_connected_to_server() -> void:
	_connect_timer = 0.0
	_stop_lan_listener()
	_set_state(ConnState.CONNECTED, "Connected to host. Registering in the lobby...")
	if auto_register:
		LobbyManager.send_client_registration(local_player_name, requested_room_code)

func _on_connection_failed() -> void:
	# Deferred: never replace the multiplayer peer from inside its own poll callback.
	call_deferred("fail_connection", "Connection failed. The host is unreachable or the lobby is full.")

func _on_server_disconnected() -> void:
	var was_in_match := GameManager.current_mode == GameManager.Mode.MULTIPLAYER
	call_deferred("_handle_server_lost", was_in_match)

func _handle_server_lost(was_in_match: bool) -> void:
	fail_connection("The host closed the session.")
	server_disconnected_network.emit()
	if was_in_match:
		GameManager.return_to_main_menu("Disconnected: the host closed the local Wi-Fi session.")

func _set_state(new_state: int, msg: String) -> void:
	conn_state = new_state
	status_message = msg
	connection_state_changed.emit(conn_state, status_message)
