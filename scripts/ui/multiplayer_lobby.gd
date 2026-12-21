class_name MultiplayerLobby
extends PanelContainer

signal closed
signal enter_match_scene

var _is_host_tab: bool = true

var _title_lbl: Label
var _name_edit: LineEdit
var _status_indicator: Label

# Host Controls
var _host_config_box: VBoxContainer
var _max_players_opt: OptionButton
var _host_port_edit: LineEdit
var _host_code_edit: LineEdit
var _local_ip_lbl: Label
var _host_start_server_btn: Button

# Join Controls
var _join_config_box: VBoxContainer
var _join_ip_edit: LineEdit
var _join_port_edit: LineEdit
var _join_code_edit: LineEdit
var _join_connect_btn: Button
var _lan_list_box: VBoxContainer

# Connected Lobby Roster
var _roster_panel: VBoxContainer
var _session_banner: Label
var _players_list: VBoxContainer
var _ready_btn: Button
var _start_match_btn: Button
var _disconnect_btn: Button

func setup_initial_mode(host_mode: bool) -> void:
	_is_host_tab = host_mode

func _ready() -> void:
	custom_minimum_size = Vector2(760, 520)
	var hi := bool(SettingsManager.get_setting("high_contrast_ui", false))
	add_theme_stylebox_override("panel", UITheme.make_panel_style(hi))

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	add_child(outer)

	var header := HBoxContainer.new()
	outer.add_child(header)

	_title_lbl = Label.new()
	_title_lbl.text = "HOST LOCAL WI-FI GAME" if _is_host_tab else "JOIN LOCAL WI-FI GAME"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 19)
	_title_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	header.add_child(_title_lbl)

	var back_btn := Button.new()
	back_btn.text = "Back"
	UITheme.style_button(back_btn, false, 38.0)
	back_btn.pressed.connect(func() -> void:
		NetworkManager.stop_lan_listener()
		if NetworkManager.conn_state != NetworkManager.ConnState.IDLE:
			NetworkManager.shutdown_network()
		closed.emit()
	)
	header.add_child(back_btn)

	# Display Name Row
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	outer.add_child(name_row)

	var name_lbl := Label.new()
	name_lbl.text = "Display Name:"
	name_lbl.custom_minimum_size.x = 130
	name_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	name_row.add_child(name_lbl)

	_name_edit = LineEdit.new()
	_name_edit.text = str(SettingsManager.get_setting("player_alias", "Sleeper"))
	_name_edit.placeholder_text = "Enter display name"
	_name_edit.max_length = 16
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_name_edit)

	# Connection Status Indicator
	_status_indicator = Label.new()
	_status_indicator.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_indicator.add_theme_font_size_override("font_size", 13)
	outer.add_child(_status_indicator)

	_build_host_section(outer)
	_build_join_section(outer)
	_build_roster_section(outer)

	NetworkManager.connection_state_changed.connect(_on_connection_state_changed)
	NetworkManager.lan_sessions_updated.connect(_on_lan_sessions_updated)
	NetworkManager.lan_discovery_status_changed.connect(_on_lan_status_changed)
	LobbyManager.lobby_updated.connect(_on_lobby_updated)
	LobbyManager.lobby_error.connect(_on_lobby_error)
	LobbyManager.match_launching.connect(_on_match_launching)

	if not _is_host_tab and not NetworkManager.has_active_connection():
		NetworkManager.start_lan_listener()

	_refresh_ui_state()

func _exit_tree() -> void:
	if NetworkManager.connection_state_changed.is_connected(_on_connection_state_changed):
		NetworkManager.connection_state_changed.disconnect(_on_connection_state_changed)
	if NetworkManager.lan_sessions_updated.is_connected(_on_lan_sessions_updated):
		NetworkManager.lan_sessions_updated.disconnect(_on_lan_sessions_updated)
	if NetworkManager.lan_discovery_status_changed.is_connected(_on_lan_status_changed):
		NetworkManager.lan_discovery_status_changed.disconnect(_on_lan_status_changed)
	if LobbyManager.lobby_updated.is_connected(_on_lobby_updated):
		LobbyManager.lobby_updated.disconnect(_on_lobby_updated)
	if LobbyManager.lobby_error.is_connected(_on_lobby_error):
		LobbyManager.lobby_error.disconnect(_on_lobby_error)
	if LobbyManager.match_launching.is_connected(_on_match_launching):
		LobbyManager.match_launching.disconnect(_on_match_launching)

func _on_lobby_error(msg: String) -> void:
	_status_indicator.text = "ERROR: " + msg
	_status_indicator.add_theme_color_override("font_color", UITheme.COL_DANGER)

func _on_match_launching() -> void:
	enter_match_scene.emit()

func _on_lan_status_changed(_available: bool, msg: String) -> void:
	if is_instance_valid(_lan_list_box) and _lan_list_box.get_child_count() == 1 and _lan_list_box.get_child(0) is Label:
		(_lan_list_box.get_child(0) as Label).text = msg

func _build_host_section(parent: VBoxContainer) -> void:
	_host_config_box = VBoxContainer.new()
	_host_config_box.add_theme_constant_override("separation", 10)
	parent.add_child(_host_config_box)

	var ip_row := HBoxContainer.new()
	ip_row.add_theme_constant_override("separation", 10)
	_host_config_box.add_child(ip_row)

	var detected_ip := NetworkManager.get_local_wifi_ipv4()
	_local_ip_lbl = Label.new()
	_local_ip_lbl.text = "Host Local IPv4:  " + detected_ip + "   (Same-PC test: 127.0.0.1)"
	_local_ip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_local_ip_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	ip_row.add_child(_local_ip_lbl)

	var copy_ip_btn := Button.new()
	copy_ip_btn.text = "Copy IP"
	UITheme.style_button(copy_ip_btn, false, 36.0)
	copy_ip_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(NetworkManager.get_local_wifi_ipv4())
		_status_indicator.text = "Copied host IPv4 address to clipboard."
	)
	ip_row.add_child(copy_ip_btn)

	var cfg_row := HBoxContainer.new()
	cfg_row.add_theme_constant_override("separation", 10)
	_host_config_box.add_child(cfg_row)

	var mp_lbl := Label.new()
	mp_lbl.text = "Max Players:"
	mp_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	cfg_row.add_child(mp_lbl)

	_max_players_opt = OptionButton.new()
	for count in [2, 3, 4, 5]:
		_max_players_opt.add_item(str(count) + " Players", count)
	_max_players_opt.selected = 2 # Default 4 players
	cfg_row.add_child(_max_players_opt)

	var port_lbl := Label.new()
	port_lbl.text = "Port:"
	port_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	cfg_row.add_child(port_lbl)

	_host_port_edit = LineEdit.new()
	_host_port_edit.text = str(NetworkManager.DEFAULT_PORT)
	_host_port_edit.custom_minimum_size.x = 86
	cfg_row.add_child(_host_port_edit)

	var code_lbl := Label.new()
	code_lbl.text = "Room Code:"
	code_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	cfg_row.add_child(code_lbl)

	_host_code_edit = LineEdit.new()
	_host_code_edit.text = NetworkManager.generate_room_code()
	_host_code_edit.max_length = 8
	_host_code_edit.custom_minimum_size.x = 100
	cfg_row.add_child(_host_code_edit)

	_host_start_server_btn = Button.new()
	_host_start_server_btn.text = "Start Local Wi-Fi Server"
	UITheme.style_button(_host_start_server_btn, true, 44.0)
	_host_start_server_btn.pressed.connect(func() -> void:
		var port := int(_host_port_edit.text.strip_edges())
		var max_p := _max_players_opt.get_item_id(_max_players_opt.selected)
		NetworkManager.host_local_game(port, max_p, _name_edit.text, _host_code_edit.text)
		_refresh_ui_state()
	)
	_host_config_box.add_child(_host_start_server_btn)

func _build_join_section(parent: VBoxContainer) -> void:
	_join_config_box = VBoxContainer.new()
	_join_config_box.add_theme_constant_override("separation", 10)
	parent.add_child(_join_config_box)

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 10)
	_join_config_box.add_child(join_row)

	var ip_lbl := Label.new()
	ip_lbl.text = "Host IP:"
	ip_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	join_row.add_child(ip_lbl)

	_join_ip_edit = LineEdit.new()
	_join_ip_edit.text = "127.0.0.1"
	_join_ip_edit.placeholder_text = "e.g. 192.168.1.25"
	_join_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(_join_ip_edit)

	var port_lbl := Label.new()
	port_lbl.text = "Port:"
	port_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	join_row.add_child(port_lbl)

	_join_port_edit = LineEdit.new()
	_join_port_edit.text = str(NetworkManager.DEFAULT_PORT)
	_join_port_edit.custom_minimum_size.x = 86
	join_row.add_child(_join_port_edit)

	var code_lbl := Label.new()
	code_lbl.text = "Code (Optional):"
	code_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	join_row.add_child(code_lbl)

	_join_code_edit = LineEdit.new()
	_join_code_edit.placeholder_text = "ROOM"
	_join_code_edit.max_length = 8
	_join_code_edit.custom_minimum_size.x = 96
	join_row.add_child(_join_code_edit)

	_join_connect_btn = Button.new()
	_join_connect_btn.text = "Connect to Host"
	UITheme.style_button(_join_connect_btn, true, 44.0)
	_join_connect_btn.pressed.connect(func() -> void:
		var port := int(_join_port_edit.text.strip_edges())
		NetworkManager.join_local_game(_join_ip_edit.text, port, _name_edit.text, _join_code_edit.text)
		_refresh_ui_state()
	)
	_join_config_box.add_child(_join_connect_btn)

	var lan_hdr := Label.new()
	lan_hdr.text = "DETECTED WI-FI SESSIONS (OPTIONAL LAN BROADCAST):"
	lan_hdr.add_theme_font_size_override("font_size", 11)
	lan_hdr.add_theme_color_override("font_color", UITheme.COL_MUTED)
	_join_config_box.add_child(lan_hdr)

	_lan_list_box = VBoxContainer.new()
	_lan_list_box.add_theme_constant_override("separation", 6)
	_join_config_box.add_child(_lan_list_box)
	_on_lan_sessions_updated([])

func _build_roster_section(parent: VBoxContainer) -> void:
	_roster_panel = VBoxContainer.new()
	_roster_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_roster_panel.add_theme_constant_override("separation", 8)
	parent.add_child(_roster_panel)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 1)
	divider.color = UITheme.COL_BORDER
	_roster_panel.add_child(divider)

	_session_banner = Label.new()
	_session_banner.add_theme_font_size_override("font_size", 14)
	_session_banner.add_theme_color_override("font_color", UITheme.COL_TEXT)
	_roster_panel.add_child(_session_banner)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_roster_panel.add_child(scroll)

	_players_list = VBoxContainer.new()
	_players_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_players_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_players_list)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	_roster_panel.add_child(footer)

	_disconnect_btn = Button.new()
	_disconnect_btn.text = "Disconnect"
	UITheme.style_button(_disconnect_btn, false, 44.0)
	_disconnect_btn.pressed.connect(func() -> void:
		NetworkManager.shutdown_network("Disconnected from local session.")
		if not _is_host_tab:
			NetworkManager.start_lan_listener()
		_refresh_ui_state()
	)
	footer.add_child(_disconnect_btn)

	_ready_btn = Button.new()
	_ready_btn.text = "Mark Ready"
	_ready_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(_ready_btn, true, 44.0)
	_ready_btn.pressed.connect(func() -> void:
		LobbyManager.toggle_local_ready()
	)
	footer.add_child(_ready_btn)

	_start_match_btn = Button.new()
	_start_match_btn.text = "Start Match"
	_start_match_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(_start_match_btn, true, 44.0)
	_start_match_btn.pressed.connect(func() -> void:
		LobbyManager.host_start_match()
	)
	footer.add_child(_start_match_btn)

func _on_lan_sessions_updated(sessions: Array[Dictionary]) -> void:
	if not is_instance_valid(_lan_list_box):
		return
	for c in _lan_list_box.get_children():
		c.queue_free()
	if sessions.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No automatic LAN beacons received yet — enter Host IP and Port manually above."
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
		_lan_list_box.add_child(empty_lbl)
		return
	for s in sessions:
		var btn := Button.new()
		var ip := str(s.get("ip", ""))
		var port := int(s.get("port", 7777))
		var code := str(s.get("room_code", ""))
		var hname := str(s.get("host_name", "Host"))
		var cur_p := int(s.get("players", 1))
		var max_p := int(s.get("max_players", 4))
		btn.text = hname + "  |  " + ip + ":" + str(port) + "  |  Code: " + code + "  (" + str(cur_p) + "/" + str(max_p) + ")"
		UITheme.style_button(btn, false, 36.0)
		btn.pressed.connect(func() -> void:
			_join_ip_edit.text = ip
			_join_port_edit.text = str(port)
			_join_code_edit.text = code
		)
		_lan_list_box.add_child(btn)

func _on_connection_state_changed(_state: int, _msg: String) -> void:
	_refresh_ui_state()

func _on_lobby_updated(_players: Dictionary, _code: String, _max_p: int) -> void:
	_refresh_ui_state()

func _refresh_ui_state() -> void:
	var st := NetworkManager.conn_state
	var connected := NetworkManager.has_active_connection()
	var state_prefix := "STATUS [IDLE]: "
	var state_col := UITheme.COL_MUTED
	match st:
		NetworkManager.ConnState.CONNECTING:
			state_prefix = "STATUS [CONNECTING]: "
			state_col = UITheme.COL_TEXT
		NetworkManager.ConnState.CONNECTED:
			state_prefix = "STATUS [CONNECTED]: "
			state_col = UITheme.COL_OK
		NetworkManager.ConnState.FAILED:
			state_prefix = "STATUS [FAILED]: "
			state_col = UITheme.COL_DANGER

	_status_indicator.text = state_prefix + NetworkManager.status_message
	_status_indicator.add_theme_color_override("font_color", state_col)

	_name_edit.editable = (st != NetworkManager.ConnState.CONNECTED and st != NetworkManager.ConnState.CONNECTING)
	_host_config_box.visible = _is_host_tab and not connected
	_join_config_box.visible = (not _is_host_tab) and not connected
	_join_connect_btn.disabled = (st == NetworkManager.ConnState.CONNECTING)
	_roster_panel.visible = connected or (st == NetworkManager.ConnState.CONNECTING)

	if not connected:
		_session_banner.text = "Awaiting connection..."
		_ready_btn.visible = false
		_start_match_btn.visible = false
		return

	var host_ip := NetworkManager.get_local_wifi_ipv4()
	if NetworkManager.is_host():
		_session_banner.text = "HOSTING ON " + host_ip + ":" + str(NetworkManager.active_port) + "   |   ROOM CODE: " + LobbyManager.lobby_room_code + "   |   PLAYERS: " + str(LobbyManager.players.size()) + "/" + str(LobbyManager.lobby_max_players)
	else:
		_session_banner.text = "LOBBY ROOM CODE: " + LobbyManager.lobby_room_code + "   |   PLAYERS: " + str(LobbyManager.players.size()) + "/" + str(LobbyManager.lobby_max_players)

	for c in _players_list.get_children():
		c.queue_free()

	var my_id := NetworkManager.get_local_peer_id()
	for pid in LobbyManager.get_sorted_peer_ids():
		var p: Dictionary = LobbyManager.players[pid]
		var row := HBoxContainer.new()
		var name_tag := Label.new()
		name_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var badges := "  [HOST]" if bool(p.get("is_host", false)) else ""
		if pid == my_id:
			badges += "  (YOU)"
		name_tag.text = str(p.get("name", "Sleeper")) + badges
		name_tag.add_theme_color_override("font_color", UITheme.COL_TEXT)
		row.add_child(name_tag)

		var rdy := bool(p.get("ready", false))
		var rdy_lbl := Label.new()
		rdy_lbl.text = "READY" if rdy else "NOT READY"
		rdy_lbl.add_theme_color_override("font_color", UITheme.COL_OK if rdy else UITheme.COL_ACCENT_HI)
		row.add_child(rdy_lbl)
		_players_list.add_child(row)

	var am_host := NetworkManager.is_host()
	_ready_btn.visible = not am_host
	if not am_host and LobbyManager.players.has(my_id):
		var my_rdy := bool(LobbyManager.players[my_id].get("ready", false))
		_ready_btn.text = "Cancel Ready" if my_rdy else "Mark Ready"

	_start_match_btn.visible = am_host
	_start_match_btn.disabled = not LobbyManager.can_host_start_match()
