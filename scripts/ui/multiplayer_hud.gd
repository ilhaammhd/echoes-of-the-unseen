class_name MultiplayerHUD
extends PanelContainer

# In-game Deception Council HUD:
# - Private Hidden Role & Secret Instructions (never exposes other players' roles)
# - Personal Clue Log
# - Discussion & Formal Accusations
# - Protector Secret Shield ability
# - Server-Authoritative Voting & Final Outcome Reveal

signal closed
signal exit_to_menu_requested

var _phase_banner: Label
var _timer_lbl: Label
var _role_title_lbl: Label
var _role_instr_lbl: Label
var _clues_box: RichTextLabel
var _players_box: VBoxContainer
var _discussion_feed: RichTextLabel
var _chat_input: LineEdit
var _skip_vote_btn: Button
var _host_advance_btn: Button
var _outcome_box: RichTextLabel
var _rematch_btn: Button
var _trust_stage_lbl: Label
var _trust_actions_row: HBoxContainer
var _trust_board_lbl: RichTextLabel

func _ready() -> void:
	custom_minimum_size = Vector2(820, 530)
	var hi := bool(SettingsManager.get_setting("high_contrast_ui", false))
	add_theme_stylebox_override("panel", UITheme.make_panel_style(hi))

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	add_child(outer)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	outer.add_child(top)

	_phase_banner = Label.new()
	_phase_banner.text = "THE TRUST EXPERIMENT  •  1. CLUES  →  2. DISCUSS  →  3. VOTE"
	_phase_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_phase_banner.add_theme_font_size_override("font_size", 16)
	_phase_banner.add_theme_color_override("font_color", UITheme.COL_TEXT)
	top.add_child(_phase_banner)

	_timer_lbl = Label.new()
	_timer_lbl.custom_minimum_size.x = 76
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_timer_lbl.add_theme_font_size_override("font_size", 16)
	_timer_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	top.add_child(_timer_lbl)

	var close_btn := Button.new()
	close_btn.text = "Return to Room"
	UITheme.style_button(close_btn, false, 36.0)
	close_btn.pressed.connect(func() -> void: closed.emit())
	top.add_child(close_btn)

	# Simple 1-Line Phase Guide (replaces cluttered 7-stage checklist)
	var guide_card := PanelContainer.new()
	guide_card.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, true))
	outer.add_child(guide_card)
	_trust_stage_lbl = Label.new()
	_trust_stage_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trust_stage_lbl.add_theme_font_size_override("font_size", 13)
	_trust_stage_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
	guide_card.add_child(_trust_stage_lbl)

	# Keep hidden references so existing TrustExperiment signals stay 100% safe
	_trust_board_lbl = RichTextLabel.new()
	_trust_board_lbl.visible = false
	outer.add_child(_trust_board_lbl)
	_trust_actions_row = HBoxContainer.new()
	_trust_actions_row.visible = false
	outer.add_child(_trust_actions_row)

	# Private Secret Role & Clock Card (Keep Hidden!)
	var role_card := PanelContainer.new()
	role_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(false, Color(0.84, 0.18, 0.20, 0.78)))
	outer.add_child(role_card)

	var role_vb := VBoxContainer.new()
	role_vb.add_theme_constant_override("separation", 4)
	role_card.add_child(role_vb)

	_role_title_lbl = Label.new()
	_role_title_lbl.add_theme_font_size_override("font_size", 16)
	_role_title_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	role_vb.add_child(_role_title_lbl)

	_role_instr_lbl = Label.new()
	_role_instr_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_role_instr_lbl.add_theme_font_size_override("font_size", 13)
	_role_instr_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	role_vb.add_child(_role_instr_lbl)

	# Main Split: Left = Players (Accuse / Shield / Vote) & Personal Clues; Right = Discussion & Outcome
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	outer.add_child(split)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	split.add_child(left_col)

	var p_hdr := Label.new()
	p_hdr.text = "PARTICIPANTS — ACCUSE OR VOTE"
	p_hdr.add_theme_font_size_override("font_size", 12)
	p_hdr.add_theme_color_override("font_color", UITheme.COL_MUTED)
	left_col.add_child(p_hdr)

	var p_scroll := ScrollContainer.new()
	p_scroll.custom_minimum_size.y = 155
	left_col.add_child(p_scroll)

	_players_box = VBoxContainer.new()
	_players_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_players_box.add_theme_constant_override("separation", 6)
	p_scroll.add_child(_players_box)

	var action_bar := HBoxContainer.new()
	action_bar.add_theme_constant_override("separation", 8)
	left_col.add_child(action_bar)

	_skip_vote_btn = Button.new()
	_skip_vote_btn.text = "Vote Uncertain (Skip)"
	_skip_vote_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(_skip_vote_btn, false, 38.0)
	_skip_vote_btn.pressed.connect(func() -> void:
		VotingManager.request_cast_vote(0)
		refresh_all()
	)
	action_bar.add_child(_skip_vote_btn)

	_host_advance_btn = Button.new()
	_host_advance_btn.text = "Begin Voting Now"
	UITheme.style_button(_host_advance_btn, true, 38.0)
	_host_advance_btn.pressed.connect(func() -> void:
		VotingManager.request_advance_to_voting()
	)
	action_bar.add_child(_host_advance_btn)

	var clue_hdr := Label.new()
	clue_hdr.text = "YOUR PRIVATE CLUES"
	clue_hdr.add_theme_font_size_override("font_size", 12)
	clue_hdr.add_theme_color_override("font_color", UITheme.COL_MUTED)
	left_col.add_child(clue_hdr)

	_clues_box = RichTextLabel.new()
	_clues_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_clues_box.scroll_following = true
	left_col.add_child(_clues_box)

	# Right Column
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	split.add_child(right_col)

	var disc_hdr := Label.new()
	disc_hdr.text = "DISCUSSION & ACCUSATIONS"
	disc_hdr.add_theme_font_size_override("font_size", 12)
	disc_hdr.add_theme_color_override("font_color", UITheme.COL_MUTED)
	right_col.add_child(disc_hdr)

	_discussion_feed = RichTextLabel.new()
	_discussion_feed.bbcode_enabled = true
	_discussion_feed.scroll_following = true
	_discussion_feed.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(_discussion_feed)

	var chat_row := HBoxContainer.new()
	chat_row.add_theme_constant_override("separation", 6)
	right_col.add_child(chat_row)

	_chat_input = LineEdit.new()
	_chat_input.placeholder_text = "State what you saw or challenge a contradiction..."
	_chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_input.text_submitted.connect(func(_t: String) -> void: _send_chat())
	chat_row.add_child(_chat_input)

	var send_btn := Button.new()
	send_btn.text = "Send"
	UITheme.style_button(send_btn, false, 36.0)
	send_btn.pressed.connect(_send_chat)
	chat_row.add_child(send_btn)

	_outcome_box = RichTextLabel.new()
	_outcome_box.bbcode_enabled = true
	_outcome_box.custom_minimum_size.y = 125
	_outcome_box.visible = false
	right_col.add_child(_outcome_box)

	# Footer
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	outer.add_child(footer)

	_rematch_btn = Button.new()
	_rematch_btn.text = "▶  Play Next Round (Shuffle Roles)"
	_rematch_btn.visible = false
	UITheme.style_button(_rematch_btn, true, 42.0)
	_rematch_btn.pressed.connect(func() -> void:
		VotingManager.host_restart_round()
	)
	footer.add_child(_rematch_btn)

	var disconnect_btn := Button.new()
	disconnect_btn.text = "Disconnect to Main Menu"
	UITheme.style_button(disconnect_btn, false, 42.0)
	disconnect_btn.pressed.connect(func() -> void:
		exit_to_menu_requested.emit()
	)
	footer.add_child(disconnect_btn)

	RoleManager.private_role_assigned.connect(_on_role_or_state_changed)
	RoleManager.private_clue_received.connect(_on_clue_received)
	RoleManager.shield_confirmed.connect(_on_shield_confirmed)
	RoleManager.shield_rejected.connect(_on_system_warning)
	VotingManager.phase_changed.connect(_on_phase_changed)
	VotingManager.timer_ticked.connect(_on_timer_ticked)
	VotingManager.discussion_message_added.connect(_append_discussion_item)
	VotingManager.vote_progress_updated.connect(_on_vote_progress)
	VotingManager.local_vote_confirmed.connect(_on_local_vote_confirmed)
	VotingManager.vote_rejected.connect(_on_system_warning)
	VotingManager.outcome_revealed.connect(_on_outcome_revealed)
	VotingManager.round_restarted.connect(_on_round_restarted)
	VotingManager.trust_stage_changed.connect(_on_trust_changed)
	VotingManager.trust_board_updated.connect(_on_trust_board_changed)
	VotingManager.trust_debrief_ready.connect(_on_trust_debrief)
	LobbyManager.lobby_updated.connect(_on_lobby_updated)

	_rebuild_discussion_log()
	refresh_all()
	_refresh_trust_panel()

func _exit_tree() -> void:
	if RoleManager.private_role_assigned.is_connected(_on_role_or_state_changed):
		RoleManager.private_role_assigned.disconnect(_on_role_or_state_changed)
	if RoleManager.private_clue_received.is_connected(_on_clue_received):
		RoleManager.private_clue_received.disconnect(_on_clue_received)
	if RoleManager.shield_confirmed.is_connected(_on_shield_confirmed):
		RoleManager.shield_confirmed.disconnect(_on_shield_confirmed)
	if RoleManager.shield_rejected.is_connected(_on_system_warning):
		RoleManager.shield_rejected.disconnect(_on_system_warning)
	if VotingManager.phase_changed.is_connected(_on_phase_changed):
		VotingManager.phase_changed.disconnect(_on_phase_changed)
	if VotingManager.timer_ticked.is_connected(_on_timer_ticked):
		VotingManager.timer_ticked.disconnect(_on_timer_ticked)
	if VotingManager.discussion_message_added.is_connected(_append_discussion_item):
		VotingManager.discussion_message_added.disconnect(_append_discussion_item)
	if VotingManager.vote_progress_updated.is_connected(_on_vote_progress):
		VotingManager.vote_progress_updated.disconnect(_on_vote_progress)
	if VotingManager.local_vote_confirmed.is_connected(_on_local_vote_confirmed):
		VotingManager.local_vote_confirmed.disconnect(_on_local_vote_confirmed)
	if VotingManager.vote_rejected.is_connected(_on_system_warning):
		VotingManager.vote_rejected.disconnect(_on_system_warning)
	if VotingManager.outcome_revealed.is_connected(_on_outcome_revealed):
		VotingManager.outcome_revealed.disconnect(_on_outcome_revealed)
	if VotingManager.round_restarted.is_connected(_on_round_restarted):
		VotingManager.round_restarted.disconnect(_on_round_restarted)
	if VotingManager.trust_stage_changed.is_connected(_on_trust_changed):
		VotingManager.trust_stage_changed.disconnect(_on_trust_changed)
	if VotingManager.trust_board_updated.is_connected(_on_trust_board_changed):
		VotingManager.trust_board_updated.disconnect(_on_trust_board_changed)
	if VotingManager.trust_debrief_ready.is_connected(_on_trust_debrief):
		VotingManager.trust_debrief_ready.disconnect(_on_trust_debrief)
	if LobbyManager.lobby_updated.is_connected(_on_lobby_updated):
		LobbyManager.lobby_updated.disconnect(_on_lobby_updated)

func _on_role_or_state_changed(_id: String, _t: String, _i: String) -> void:
	refresh_all()

func _on_clue_received(_tid: String, _c: String, _u: bool) -> void:
	_refresh_clues()

func _on_shield_confirmed(_pid: int, tname: String) -> void:
	_discussion_feed.append_text("[color=#b8c4bc][PRIVATE] Shield active on %s.[/color]\n" % tname)
	refresh_all()

func _on_system_warning(reason: String) -> void:
	_discussion_feed.append_text("[color=#e83b3f][NOTICE] %s[/color]\n" % reason)
	refresh_all()

func _on_phase_changed(_p: int, _t: int, _h: String) -> void:
	refresh_all()

func _on_timer_ticked(sec: int) -> void:
	_timer_lbl.text = ("%ds" % sec) if sec > 0 else ""

func _on_vote_progress(cast_cnt: int, total: int) -> void:
	_discussion_feed.append_text("[color=#999ca3]Ballots submitted: %d / %d[/color]\n" % [cast_cnt, total])

func _on_local_vote_confirmed(_suspect_id: int) -> void:
	refresh_all()

func _on_outcome_revealed(_res: Dictionary) -> void:
	refresh_all()

func _on_round_restarted() -> void:
	_rebuild_discussion_log()
	refresh_all()

func _on_lobby_updated(_p: Dictionary, _c: String, _m: int) -> void:
	refresh_all()

func _send_chat() -> void:
	var msg := _chat_input.text.strip_edges()
	if msg.is_empty():
		return
	VotingManager.request_send_discussion(msg)
	_chat_input.text = ""

func _rebuild_discussion_log() -> void:
	_discussion_feed.clear()
	for entry in VotingManager.discussion_log:
		_append_discussion_item(str(entry.get("sender", "")), str(entry.get("text", "")), bool(entry.get("accusation", false)))

func _append_discussion_item(sender: String, text: String, is_accusation: bool) -> void:
	if not is_instance_valid(_discussion_feed):
		return
	if is_accusation:
		_discussion_feed.append_text("[color=#e83b3f][b][" + sender + "] " + text + "[/b][/color]\n")
	else:
		_discussion_feed.append_text("[b]" + sender + ":[/b] " + text + "\n")

func _refresh_clues() -> void:
	if not is_instance_valid(_clues_box):
		return
	_clues_box.clear()
	if RoleManager.my_clue_history.is_empty():
		_clues_box.append_text("No objects inspected yet. Explore Room 404 and press E on objects.")
		return
	for line in RoleManager.my_clue_history:
		_clues_box.append_text("- " + line + "\n")

func refresh_all() -> void:
	var phase := VotingManager.current_phase
	var step_str := "PHASE 1/3: EXPLORE & CLUES"
	var guide_str := "Lock a private prediction before discussion: who will the group vote out?  Keep your screen secret! Read your role below, then tap 'Return to Room' to inspect 1–2 objects for clues."
	match phase:
		VotingManager.Phase.DISCUSSION:
			step_str = "PHASE 2/3: DISCUSS & EXPOSE"
			guide_str = "STEP 2: Talk out loud or in chat! Compare your secret clock & clues with friends to catch who is lying."
		VotingManager.Phase.VOTING:
			step_str = "PHASE 3/3: VOTE THE LIAR"
			guide_str = "STEP 3: Tap VOTE next to the friend you think is the Manipulator (or tap Skip if unsure)."
		VotingManager.Phase.OUTCOME:
			step_str = "ROUND REVEAL"
			guide_str = "CASE CLOSED! Everyone's hidden roles are revealed below — ready for another round?"

	_phase_banner.text = "ROOM " + LobbyManager.lobby_room_code + "   |   " + step_str
	_timer_lbl.text = (str(VotingManager.phase_time_left) + "s") if VotingManager.phase_time_left > 0 else ""
	if is_instance_valid(_trust_stage_lbl):
		_trust_stage_lbl.text = guide_str

	var rtitle := RoleManager.my_role_title if not RoleManager.my_role_title.is_empty() else "Assigning..."
	var pkt: Dictionary = VotingManager.trust_private
	var clock_txt := ("   •   YOUR SECRET CLOCK: " + str(pkt.get("local_clock", ""))) if not str(pkt.get("local_clock", "")).is_empty() else ""
	_role_title_lbl.text = "SECRET ROLE (HIDE SCREEN):  " + rtitle.to_upper() + clock_txt
	_role_instr_lbl.text = RoleManager.my_role_instructions
	_refresh_clues()

	_skip_vote_btn.visible = (phase == VotingManager.Phase.VOTING)
	_skip_vote_btn.disabled = VotingManager.local_has_voted
	_host_advance_btn.visible = (NetworkManager.is_host() and phase == VotingManager.Phase.DISCUSSION)

	for c in _players_box.get_children():
		c.queue_free()

	var my_id := NetworkManager.get_local_peer_id()
	for pid in LobbyManager.get_sorted_peer_ids():
		var pname := LobbyManager.get_player_name(pid)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = pname + (" (YOU)" if pid == my_id else "")
		lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
		row.add_child(lbl)

		if phase == VotingManager.Phase.INVESTIGATION and VotingManager.private_prediction == -1:
			var guess := Button.new()
			guess.text = "Predict"
			guess.tooltip_text = "Lock in who you think the group will vote out."
			UITheme.style_button(guess, false, 32.0)
			guess.pressed.connect(func() -> void:
				if VotingManager.current_phase == VotingManager.Phase.INVESTIGATION and VotingManager.private_prediction == -1:
					VotingManager.private_prediction = pid
					refresh_all()
			)
			row.add_child(guess)
		elif VotingManager.private_prediction == pid:
			lbl.text += "  • Your pick"

		if pid != my_id:
			if phase in [VotingManager.Phase.DISCUSSION, VotingManager.Phase.VOTING]:
				if phase == VotingManager.Phase.DISCUSSION:
					var ask := Button.new()
					ask.text = "Ask"
					ask.tooltip_text = "Ask this player to explain a clue in group chat."
					UITheme.style_button(ask, false, 32.0)
					ask.pressed.connect(func() -> void:
						VotingManager.request_send_discussion(pname + ", which object backs up your story?")
					)
					row.add_child(ask)
				var acc_btn := Button.new()
				acc_btn.text = "Accuse"
				UITheme.style_button(acc_btn, false, 32.0)
				acc_btn.pressed.connect(func() -> void:
					VotingManager.request_accuse_player(pid)
				)
				row.add_child(acc_btn)

			if RoleManager.my_role_id == RoleManager.ROLE_PROTECTOR and not RoleManager.my_shield_used and phase in [VotingManager.Phase.DISCUSSION, VotingManager.Phase.VOTING]:
				var sh_btn := Button.new()
				sh_btn.text = "Shield"
				UITheme.style_button(sh_btn, false, 32.0)
				sh_btn.pressed.connect(func() -> void:
					RoleManager.request_protector_shield(pid)
				)
				row.add_child(sh_btn)

			if phase == VotingManager.Phase.VOTING:
				var vote_btn := Button.new()
				vote_btn.text = "Vote"
				vote_btn.disabled = VotingManager.local_has_voted
				UITheme.style_button(vote_btn, true, 32.0)
				vote_btn.pressed.connect(func() -> void:
					VotingManager.request_cast_vote(pid)
					refresh_all()
				)
				row.add_child(vote_btn)

		_players_box.add_child(row)

	# Outcome summary & full hidden role reveal
	if phase == VotingManager.Phase.OUTCOME and not VotingManager.last_outcome.is_empty():
		_outcome_box.visible = true
		_outcome_box.clear()
		var res := VotingManager.last_outcome
		if VotingManager.private_prediction > 0:
			var verdict := "You called the vote!" if VotingManager.private_prediction == int(res.get("condemned_peer_id", 0)) else "The vote went another way."
			_outcome_box.add_text(verdict + "\n")
		_outcome_box.append_text("[b]WINNER: " + str(res.get("winner", "")) + "[/b]\n")
		_outcome_box.append_text(str(res.get("summary", "")) + "\n\n[b]REVEALED HIDDEN ROLES:[/b]\n")
		for p_var in res.get("players", []):
			if typeof(p_var) == TYPE_DICTIONARY:
				var pd: Dictionary = p_var
				var extra := " [UNKNOWN ANCHORED]" if bool(pd.get("unknown_survived", false)) else ""
				_outcome_box.append_text("- " + str(pd.get("name", "")) + ": " + str(pd.get("role_title", "")) + " (Votes: " + str(pd.get("votes_received", 0)) + ")" + extra + "\n")
		_rematch_btn.visible = NetworkManager.is_host()
	else:
		_outcome_box.visible = false
		_rematch_btn.visible = false

func _on_trust_changed(_s: int, _n: String, _h: String) -> void:
	_refresh_trust_panel()

func _on_trust_board_changed(_b: Array) -> void:
	_refresh_trust_panel()

func _on_trust_debrief(_d: Dictionary) -> void:
	_refresh_trust_panel()

func _refresh_trust_panel() -> void:
	# Kept lightweight so TrustExperiment state updates refresh the simplified 3-phase Role & Clock header cleanly.
	refresh_all()
