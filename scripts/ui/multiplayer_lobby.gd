class_name MultiplayerLobby
extends PanelContainer
## 2-Column Cinematic Noir Local Wi-Fi Lobby (Host & Join).
## Left Column: Session Setup (stacked inputs, segmented 2|3|4|5 player pills, CTA).
## Right Column: Always-visible Wi-Fi Share Card + Live Player Slots (zero dead black space).

signal closed
signal enter_match_scene

var _is_host_tab: bool = true
var _selected_max_players: int = 4

var _title_lbl: Label
var _status_badge: Label
var _name_edit: LineEdit

# Host Controls
var _host_config_box: VBoxContainer
var _player_count_btns: Dictionary = {}
var _host_port_edit: LineEdit
var _host_code_edit: LineEdit
var _host_start_server_btn: Button

# Join Controls
var _join_config_box: VBoxContainer
var _join_ip_edit: LineEdit
var _join_port_edit: LineEdit
var _join_code_edit: LineEdit
var _join_connect_btn: Button
var _lan_list_box: VBoxContainer

# Right Column: Share Card & Always-Visible Player Slots
var _share_ip_lbl: Label
var _share_code_lbl: Label
var _players_list: VBoxContainer
var _ready_btn: Button
var _start_match_btn: Button
var _disconnect_btn: Button

func setup_initial_mode(host_mode: bool) -> void:
	_is_host_tab = host_mode

func _ready() -> void:
	custom_minimum_size = Vector2(920, 520)
	var hi := bool(SettingsManager.get_setting("high_contrast_ui", false))
	add_theme_stylebox_override("panel", UITheme.make_panel_style(hi, UITheme.COL_BORDER, true))

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	add_child(outer)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	outer.add_child(header)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	header.add_child(title_col)

	_title_lbl = Label.new()
	_title_lbl.text = "HOST LOCAL WI-FI SESSION" if _is_host_tab else "JOIN LOCAL WI-FI SESSION"
	_title_lbl.add_theme_font_size_override("font_size", 20)
	_title_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	title_col.add_child(_title_lbl)

	_status_badge = Label.new()
	_status_badge.add_theme_font_size_override("font_size", 12)
	title_col.add_child(_status_badge)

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

	var hrule := ColorRect.new()
	hrule.custom_minimum_size = Vector2(0, 1)
	hrule.color = Color(0.32, 0.34, 0.40, 0.4)
	outer.add_child(hrule)

	# 2-Column Split
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 24)
	outer.add_child(split)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 12)
	split.add_child(left_col)

	var vrule := ColorRect.new()
	vrule.custom_minimum_size = Vector2(1, 0)
	vrule.color = Color(0.32, 0.34, 0.40, 0.35)
	split.add_child(vrule)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 12)
	split.add_child(right_col)

	# Left: Display Name + Host/Join Form
	left_col.add_child(_field_label("DISPLAY NAME"))
	_name_edit = LineEdit.new()
	_name_edit.text = str(SettingsManager.get_setting("player_alias", "Sleeper"))
	_name_edit.placeholder_text = "Enter your name"
	_name_edit.max_length = 16
	UITheme.style_input(_name_edit)
	_name_edit.text_changed.connect(func(new_t: String) -> void:
		var clean := new_t.strip_edges()
		if clean.length() >= 2 and is_instance_valid(SettingsManager):
			SettingsManager.set_setting("player_alias", clean)
			SettingsManager.set_setting("name_confirmed", true)
		_refresh_slots()
	)
	left_col.add_child(_name_edit)

	_build_host_section(left_col)
	_build_join_section(left_col)

	# Right: Always-visible Share Card + Player Slots + Action Footer
	_build_right_column(right_col)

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

func _field_label(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", UITheme.COL_MUTED)
	return l

func _build_host_section(parent: VBoxContainer) -> void:
	_host_config_box = VBoxContainer.new()
	_host_config_box.add_theme_constant_override("separation", 10)
	parent.add_child(_host_config_box)

	_host_config_box.add_child(_field_label("MAX PLAYERS (THE TRUST EXPERIMENT)"))
	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 8)
	_host_config_box.add_child(pills)
	for count in [2, 3, 4, 5]:
		var b := Button.new()
		b.text = "%d" % count
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_button(b, count == _selected_max_players, 40.0)
		b.pressed.connect(func() -> void: _select_max_players(count))
		pills.add_child(b)
		_player_count_btns[count] = b

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_host_config_box.add_child(row)

	var port_col := VBoxContainer.new()
	port_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	port_col.add_theme_constant_override("separation", 4)
	row.add_child(port_col)
	port_col.add_child(_field_label("UDP PORT"))
	_host_port_edit = LineEdit.new()
	_host_port_edit.text = str(NetworkManager.DEFAULT_PORT)
	UITheme.style_input(_host_port_edit)
	_host_port_edit.text_changed.connect(func(_t: String) -> void: _update_share_card())
	port_col.add_child(_host_port_edit)

	var code_col := VBoxContainer.new()
	code_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_col.add_theme_constant_override("separation", 4)
	row.add_child(code_col)
	code_col.add_child(_field_label("ROOM CODE"))
	_host_code_edit = LineEdit.new()
	_host_code_edit.text = NetworkManager.generate_room_code()
	_host_code_edit.max_length = 8
	UITheme.style_input(_host_code_edit)
	_host_code_edit.text_changed.connect(func(_t: String) -> void: _update_share_card())
	code_col.add_child(_host_code_edit)

	_host_start_server_btn = Button.new()
	_host_start_server_btn.text = "Start Local Wi-Fi Server"
	UITheme.style_button(_host_start_server_btn, true, 46.0)
	_host_start_server_btn.pressed.connect(func() -> void:
		var port := int(_host_port_edit.text.strip_edges())
		NetworkManager.host_local_game(port, _selected_max_players, _name_edit.text, _host_code_edit.text)
		_refresh_ui_state()
	)
	_host_config_box.add_child(_host_start_server_btn)

func _select_max_players(count: int) -> void:
	_selected_max_players = count
	for c in _player_count_btns.keys():
		UITheme.style_button(_player_count_btns[c], c == count, 40.0)
	_refresh_slots()

func _build_join_section(parent: VBoxContainer) -> void:
	_join_config_box = VBoxContainer.new()
	_join_config_box.add_theme_constant_override("separation", 10)
	parent.add_child(_join_config_box)

	_join_config_box.add_child(_field_label("HOST WI-FI IP ADDRESS"))
	_join_ip_edit = LineEdit.new()
	_join_ip_edit.text = "127.0.0.1"
	_join_ip_edit.placeholder_text = "e.g. 192.168.1.17"
	UITheme.style_input(_join_ip_edit)
	_join_config_box.add_child(_join_ip_edit)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_join_config_box.add_child(row)

	var pcol := VBoxContainer.new()
	pcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pcol.add_theme_constant_override("separation", 4)
	row.add_child(pcol)
	pcol.add_child(_field_label("PORT"))
	_join_port_edit = LineEdit.new()
	_join_port_edit.text = str(NetworkManager.DEFAULT_PORT)
	UITheme.style_input(_join_port_edit)
	pcol.add_child(_join_port_edit)

	var ccol := VBoxContainer.new()
	ccol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ccol.add_theme_constant_override("separation", 4)
	row.add_child(ccol)
	ccol.add_child(_field_label("ROOM CODE (OPTIONAL)"))
	_join_code_edit = LineEdit.new()
	_join_code_edit.placeholder_text = "ROOM"
	_join_code_edit.max_length = 8
	UITheme.style_input(_join_code_edit)
	ccol.add_child(_join_code_edit)

	_join_connect_btn = Button.new()
	_join_connect_btn.text = "Connect to Host"
	UITheme.style_button(_join_connect_btn, true, 46.0)
	_join_connect_btn.pressed.connect(func() -> void:
		var port := int(_join_port_edit.text.strip_edges())
		NetworkManager.join_local_game(_join_ip_edit.text, port, _name_edit.text, _join_code_edit.text)
		_refresh_ui_state()
	)
	_join_config_box.add_child(_join_connect_btn)

	_join_config_box.add_child(_field_label("DETECTED WI-FI SESSIONS"))
	_lan_list_box = VBoxContainer.new()
	_lan_list_box.add_theme_constant_override("separation", 6)
	_join_config_box.add_child(_lan_list_box)
	_on_lan_sessions_updated([])

func _build_right_column(parent: VBoxContainer) -> void:
	# Share Box
	var share_card := PanelContainer.new()
	share_card.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, true))
	parent.add_child(share_card)

	var sh_row := HBoxContainer.new()
	sh_row.add_theme_constant_override("separation", 10)
	share_card.add_child(sh_row)

	var sh_vb := VBoxContainer.new()
	sh_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh_vb.add_theme_constant_override("separation", 3)
	sh_row.add_child(sh_vb)

	var sh_hdr := _field_label("LOCAL WI-FI ADDRESS")
	sh_vb.add_child(sh_hdr)

	_share_ip_lbl = Label.new()
	_share_ip_lbl.add_theme_font_size_override("font_size", 18)
	_share_ip_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	sh_vb.add_child(_share_ip_lbl)

	_share_code_lbl = Label.new()
	_share_code_lbl.add_theme_font_size_override("font_size", 12)
	_share_code_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
	sh_vb.add_child(_share_code_lbl)

	var copy_btn := Button.new()
	copy_btn.text = "Copy IP"
	UITheme.style_button(copy_btn, false, 38.0)
	copy_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(NetworkManager.get_local_wifi_ipv4())
		_status_badge.text = "● COPIED HOST IP TO CLIPBOARD"
		_status_badge.add_theme_color_override("font_color", UITheme.COL_OK)
	)
	sh_row.add_child(copy_btn)

	parent.add_child(_field_label("CONNECTED PLAYERS"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)

	_players_list = VBoxContainer.new()
	_players_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_players_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_players_list)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	parent.add_child(footer)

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
	_ready_btn.pressed.connect(func() -> void: LobbyManager.toggle_local_ready())
	footer.add_child(_ready_btn)

	_start_match_btn = Button.new()
	_start_match_btn.text = "Start Match"
	_start_match_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(_start_match_btn, true, 44.0)
	_start_match_btn.pressed.connect(func() -> void: LobbyManager.host_start_match())
	footer.add_child(_start_match_btn)

func _update_share_card() -> void:
	var ip := NetworkManager.get_local_wifi_ipv4()
	var port := str(NetworkManager.active_port) if NetworkManager.has_active_connection() else _host_port_edit.text.strip_edges()
	var code := LobbyManager.lobby_room_code if NetworkManager.has_active_connection() else _host_code_edit.text.strip_edges().to_upper()
	_share_ip_lbl.text = "%s : %s" % [ip, port]
	_share_code_lbl.text = "ROOM CODE: %s   •   SAME WI-FI REQUIRED" % (code if not code.is_empty() else "—")

func _refresh_slots() -> void:
	if not is_instance_valid(_players_list):
		return
	for c in _players_list.get_children():
		c.queue_free()

	var connected := NetworkManager.has_active_connection()
	var max_slots := LobbyManager.lobby_max_players if connected else _selected_max_players
	var occupied: Array[Dictionary] = []

	if connected:
		var my_id := NetworkManager.get_local_peer_id()
		for pid in LobbyManager.get_sorted_peer_ids():
			var p: Dictionary = LobbyManager.players[pid]
			var badges := "  [HOST]" if bool(p.get("is_host", false)) else ""
			if pid == my_id:
				badges += "  (YOU)"
			occupied.append({
				"name": str(p.get("name", "Sleeper")) + badges,
				"ready": bool(p.get("ready", false)),
				"status": "READY" if bool(p.get("ready", false)) else "WAITING"
			})
	elif _is_host_tab:
		var alias := _name_edit.text.strip_edges()
		if alias.is_empty():
			alias = "Sleeper"
		occupied.append({"name": alias + "  [HOST]", "ready": false, "status": "STANDBY"})

	for i in range(max_slots):
		var has_p := i < occupied.size()
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.make_slot_card_style(has_p, has_p and bool(occupied[i]["ready"])))
		_players_list.add_child(card)
		var row := HBoxContainer.new()
		card.add_child(row)
		var nm := Label.new()
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.text = ("0%d   " % (i + 1)) + (str(occupied[i]["name"]) if has_p else "OPEN SLOT — WAITING FOR WI-FI PLAYER")
		nm.add_theme_font_size_override("font_size", 13)
		nm.add_theme_color_override("font_color", UITheme.COL_TEXT if has_p else UITheme.COL_MUTED)
		row.add_child(nm)
		var st := Label.new()
		st.text = str(occupied[i]["status"]) if has_p else "—"
		st.add_theme_font_size_override("font_size", 11)
		st.add_theme_color_override("font_color", UITheme.COL_OK if (has_p and bool(occupied[i]["ready"])) else UITheme.COL_MUTED)
		row.add_child(st)

func _on_lobby_error(msg: String) -> void:
	_status_badge.text = "● ERROR: " + msg
	_status_badge.add_theme_color_override("font_color", UITheme.COL_DANGER)

func _on_match_launching() -> void:
	enter_match_scene.emit()

func _on_lan_status_changed(_available: bool, msg: String) -> void:
	if is_instance_valid(_lan_list_box) and _lan_list_box.get_child_count() == 1 and _lan_list_box.get_child(0) is Label:
		(_lan_list_box.get_child(0) as Label).text = msg

func _on_lan_sessions_updated(sessions: Array[Dictionary]) -> void:
	if not is_instance_valid(_lan_list_box):
		return
	for c in _lan_list_box.get_children():
		c.queue_free()
	if sessions.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Listening for local Wi-Fi rooms — or enter Host IP manually above."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
		_lan_list_box.add_child(empty_lbl)
		return
	for s in sessions:
		var btn := Button.new()
		var ip := str(s.get("ip", ""))
		var port := int(s.get("port", 7777))
		var code := str(s.get("room_code", ""))
		btn.text = "%s  |  %s:%d  |  %s (%d/%d)" % [str(s.get("host_name", "Host")), ip, port, code, int(s.get("players", 1)), int(s.get("max_players", 4))]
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
	match st:
		NetworkManager.ConnState.IDLE:
			_status_badge.text = "● STANDBY — READY TO HOST" if _is_host_tab else "● STANDBY — ENTER HOST IP TO JOIN"
			_status_badge.add_theme_color_override("font_color", Color(0.92, 0.72, 0.34))
		NetworkManager.ConnState.CONNECTING:
			_status_badge.text = "● CONNECTING — " + NetworkManager.status_message
			_status_badge.add_theme_color_override("font_color", UITheme.COL_TEXT)
		NetworkManager.ConnState.CONNECTED:
			_status_badge.text = "● LIVE ON WI-FI — " + NetworkManager.status_message
			_status_badge.add_theme_color_override("font_color", UITheme.COL_OK)
		NetworkManager.ConnState.FAILED:
			_status_badge.text = "● CONNECTION FAILED — " + NetworkManager.status_message
			_status_badge.add_theme_color_override("font_color", UITheme.COL_DANGER)

	_name_edit.editable = not connected and st != NetworkManager.ConnState.CONNECTING
	_host_config_box.visible = _is_host_tab and not connected
	_join_config_box.visible = (not _is_host_tab) and not connected
	_join_connect_btn.disabled = (st == NetworkManager.ConnState.CONNECTING)

	_update_share_card()
	_refresh_slots()

	_disconnect_btn.visible = connected or st == NetworkManager.ConnState.CONNECTING
	var am_host := connected and NetworkManager.is_host()
	var my_id := NetworkManager.get_local_peer_id()
	_ready_btn.visible = connected and not am_host
	if _ready_btn.visible and LobbyManager.players.has(my_id):
		_ready_btn.text = "Cancel Ready" if bool(LobbyManager.players[my_id].get("ready", false)) else "Mark Ready"
	_start_match_btn.visible = am_host
	_start_match_btn.disabled = not LobbyManager.can_host_start_match()
