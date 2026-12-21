extends Node3D

const SP_PLAYER_SCENE := preload("res://scenes/player.tscn")
const MP_PLAYER_SCENE := preload("res://scenes/multiplayer_player.tscn")

var world_refs: Dictionary = {}
var _is_multiplayer: bool = false

# Single-player state (strictly isolated from multiplayer)
var director: PsychologicalDirector = null
var player: CharacterBody3D = null

# Multiplayer state (strictly isolated from single-player saves)
var mp_players: Dictionary = {} # int peer_id -> MultiplayerPlayer
var local_mp_player: MultiplayerPlayer = null

# HUD & UI Nodes
var hud_layer: CanvasLayer
var subtitle_panel: PanelContainer
var speaker_label: Label
var message_label: Label
var prompt_label: Label
var top_status_label: Label
var objective_label: Label
var controls_hint_label: Label
var fps_label: Label
var crosshair_label: Label
var fade_rect: ColorRect
var touch_controls: TouchControls
var pause_overlay: CenterContainer
var mp_overlay: CenterContainer
var mp_hud: MultiplayerHUD
var ending_overlay: CenterContainer

# Room Animation State
var _phone_ringing: bool = false
var _phone_ring_timer: float = 0.0
var _clock_backward_mode: bool = false
var _clock_aligned: bool = false
var _door_tween: Tween = null

func _ready() -> void:
	_is_multiplayer = (GameManager.current_mode == GameManager.Mode.MULTIPLAYER)

	# Guard: Multiplayer scene cannot be entered with an invalid or disconnected peer
	if _is_multiplayer and not GameManager.is_valid_multiplayer_session():
		GameManager.return_to_main_menu("Multiplayer session invalid or disconnected.")
		return

	world_refs = RoomBuilder.build_room(self)
	_build_hud()
	SettingsManager.settings_changed.connect(_on_settings_changed)
	_apply_accessibility_and_graphics()
	AudioEngine.start_ambience()

	if _is_multiplayer:
		_setup_multiplayer_session()
	else:
		GameManager.current_mode = GameManager.Mode.SINGLE_PLAYER
		_setup_singleplayer_session()

	if not SettingsManager.should_show_touch_controls():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# --- OFFLINE SINGLE-PLAYER MODE ---
func _setup_singleplayer_session() -> void:
	player = SP_PLAYER_SCENE.instantiate()
	add_child(player)
	player.reset_view(Vector3(0.0, 0.1, 3.4), 0.0)
	player.interaction_requested.connect(_on_sp_interaction_requested)
	player.focus_changed.connect(_on_focus_changed)

	director = PsychologicalDirector.new()
	director.name = "PsychologicalDirector"
	add_child(director)
	director.state_changed.connect(_on_director_state_changed)
	director.objective_updated.connect(func(obj_txt: String) -> void:
		if is_instance_valid(objective_label):
			objective_label.text = obj_txt
	)

	var saved_run: Dictionary = {}
	if not GameManager.sp_start_fresh and SaveManager.has_active_run():
		saved_run = SaveManager.get_active_run()

	director.setup(self, 0, saved_run)
	apply_loop_environment(director.current_loop)
	objective_label.text = director.get_current_objective()

	if not saved_run.is_empty():
		var pos_arr: Variant = saved_run.get("player_pos", [])
		var saved_yaw := float(saved_run.get("player_yaw", 0.0))
		if typeof(pos_arr) == TYPE_ARRAY and (pos_arr as Array).size() == 3:
			var a := pos_arr as Array
			player.reset_view(Vector3(float(a[0]), float(a[1]), float(a[2])), saved_yaw)
		show_dialogue("THOUGHT", "Saved progress restored at Loop " + str(director.current_loop) + ".")
	else:
		show_dialogue("THOUGHT", "You wake up alone in Room 404. On the desk, a black rotary telephone is ringing.")

	var phone_answered := director.has_flag("phone_answered_l" + str(director.current_loop))
	set_phone_ringing(not phone_answered)
	if director.has_flag("anchor_clock"):
		set_clock_aligned(true)
	if director.has_flag("anchor_mirror"):
		set_mirror_state(0.04, 0.0, 0.0)

# --- LOCAL WI-FI MULTIPLAYER MODE ---
func _setup_multiplayer_session() -> void:
	set_phone_ringing(false)
	touch_controls.set_multiplayer_enabled(true)
	controls_hint_label.text = "WASD MOVE  |  MOUSE LOOK  |  E INTERACT  |  TAB ROLE & VOTING  |  ESC MENU"

	_spawn_all_multiplayer_characters()

	LobbyManager.player_disconnected_in_match.connect(_on_mp_player_disconnected)
	RoleManager.private_role_assigned.connect(func(_rid: String, rtitle: String, instr: String) -> void:
		show_dialogue("PRIVATE ROLE: " + rtitle.to_upper(), instr)
	)
	RoleManager.private_clue_received.connect(func(_tid: String, clue: String, unsettling: bool) -> void:
		AudioEngine.play_sfx("mirror_glitch" if unsettling else "ui_click", -5.0)
		show_dialogue("PRIVATE CLUE", clue)
	)
	VotingManager.phase_changed.connect(_on_mp_phase_changed)
	VotingManager.timer_ticked.connect(func(sec: int) -> void:
		_update_mp_top_banner(sec)
	)
	VotingManager.discussion_message_added.connect(func(sender: String, msg: String, is_acc: bool) -> void:
		if is_acc:
			AudioEngine.play_sfx("vote_chime", -3.0)
			show_dialogue(sender, msg)
	)
	VotingManager.outcome_revealed.connect(func(res: Dictionary) -> void:
		AudioEngine.play_sfx("loop_warp", -3.0)
		show_dialogue("OUTCOME: " + str(res.get("winner", "")), str(res.get("summary", "")))
		_toggle_mp_drawer(true)
	)

	_update_mp_top_banner(VotingManager.phase_time_left)
	if not RoleManager.my_role_title.is_empty():
		show_dialogue("PRIVATE ROLE: " + RoleManager.my_role_title.to_upper(), RoleManager.my_role_instructions)
	else:
		show_dialogue("ROOM 404", "Inspect objects with E to gather clues. Press TAB at any time to view your private role and council panel.")

func _spawn_all_multiplayer_characters() -> void:
	for pid in LobbyManager.get_sorted_peer_ids():
		if mp_players.has(pid):
			continue
		var spawn_info := LobbyManager.get_spawn_transform_for_peer(pid)
		var pname := LobbyManager.get_player_name(pid)
		var mp_char: MultiplayerPlayer = MP_PLAYER_SCENE.instantiate()
		mp_char.configure_peer(pid, pname, spawn_info["position"], float(spawn_info["yaw"]))
		add_child(mp_char)
		mp_players[pid] = mp_char
		if mp_char.is_local_player:
			local_mp_player = mp_char
			local_mp_player.local_interaction_requested.connect(_on_mp_interaction_requested)
			local_mp_player.local_focus_changed.connect(_on_focus_changed)

func _on_mp_player_disconnected(peer_id: int, player_name: String) -> void:
	if mp_players.has(peer_id):
		var node: Node = mp_players[peer_id]
		if is_instance_valid(node):
			node.queue_free()
		mp_players.erase(peer_id)
	show_dialogue("NETWORK", player_name + " disconnected from the session.")

func _on_mp_phase_changed(new_phase: int, sec_left: int, headline: String) -> void:
	_update_mp_top_banner(sec_left)
	objective_label.text = headline
	if new_phase == VotingManager.Phase.INVESTIGATION:
		# Respawn any players cleanly for rematch
		_spawn_all_multiplayer_characters()
		set_mirror_state(0.08, 0.0, 0.0)
	elif new_phase in [VotingManager.Phase.DISCUSSION, VotingManager.Phase.VOTING]:
		AudioEngine.play_sfx("vote_chime", -3.0)
		_toggle_mp_drawer(true)

func _update_mp_top_banner(sec_left: int) -> void:
	var p_str := "INVESTIGATION"
	match VotingManager.current_phase:
		VotingManager.Phase.DISCUSSION:
			p_str = "DISCUSSION"
		VotingManager.Phase.VOTING:
			p_str = "VOTING"
		VotingManager.Phase.OUTCOME:
			p_str = "OUTCOME"
	var t_part := ("  |  " + str(sec_left) + "s") if sec_left > 0 else ""
	var r_part := ("  |  ROLE: " + RoleManager.my_role_title.to_upper()) if not RoleManager.my_role_title.is_empty() else ""
	top_status_label.text = "ROOM " + LobbyManager.lobby_room_code + "  |  " + p_str + t_part + r_part

func _on_mp_interaction_requested(interaction_id: String) -> void:
	if not NetworkManager.has_active_connection():
		return
	if multiplayer.is_server():
		_server_validate_and_run_prop_interaction(1, interaction_id)
	else:
		_rpc_request_prop_interaction.rpc_id(1, interaction_id)

@rpc("any_peer", "reliable")
func _rpc_request_prop_interaction(interaction_id: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	_server_validate_and_run_prop_interaction(sender_id, interaction_id)

func _server_validate_and_run_prop_interaction(actor_peer_id: int, interaction_id: String) -> void:
	if not LobbyManager.players.has(actor_peer_id):
		return
	var interactables: Dictionary = world_refs.get("interactables", {})
	if not interactables.has(interaction_id):
		return
	if VotingManager.current_phase != VotingManager.Phase.INVESTIGATION:
		return

	# Proximity sanity check using server-tracked player node
	if mp_players.has(actor_peer_id):
		var pnode: MultiplayerPlayer = mp_players[actor_peer_id]
		var prop_body: Node3D = interactables[interaction_id]
		if pnode.global_position.distance_to(prop_body.global_position) > 5.2:
			return

	if interaction_id == "door":
		var msg := VotingManager.server_try_trigger_discussion_from_door(actor_peer_id)
		if not msg.is_empty():
			if actor_peer_id == 1:
				show_dialogue("THRESHOLD", msg)
			else:
				_rpc_private_notice.rpc_id(actor_peer_id, "THRESHOLD", msg)
		return

	VotingManager.server_record_prop_interaction()
	var outcome := RoleManager.server_process_interaction(actor_peer_id, interaction_id)
	var actor_name := LobbyManager.get_player_name(actor_peer_id)
	_rpc_broadcast_prop_feedback.rpc(actor_name, interaction_id, str(outcome.get("room_anomaly", "")))

@rpc("authority", "reliable")
func _rpc_private_notice(speaker: String, text: String) -> void:
	AudioEngine.play_sfx("door_locked", -4.0)
	show_dialogue(speaker, text)

@rpc("authority", "call_local", "reliable")
func _rpc_broadcast_prop_feedback(actor_name: String, interaction_id: String, anomaly: String) -> void:
	match interaction_id:
		"phone":
			AudioEngine.play_sfx("phone_pickup", -5.0)
		"clock":
			AudioEngine.play_sfx("clock_tick", -4.0)
		"radio":
			AudioEngine.play_sfx("radio_static", -6.0)
		_:
			AudioEngine.play_sfx("ui_click", -7.0)

	if anomaly == "flicker":
		trigger_light_flicker()
	elif anomaly == "mirror_ripple":
		set_mirror_state(0.68, 0.55, 0.22)
	elif anomaly == "radio_burst":
		pulse_anomaly_light()
		AudioEngine.play_sfx("radio_static", -4.0)

	# Subtle shared awareness log without leaking what clue or sabotage occurred
	if is_instance_valid(VotingManager) and actor_name != NetworkManager.local_player_name:
		VotingManager.discussion_log.append({"sender": "OBSERVATION", "text": actor_name + " interacted with the " + interaction_id + ".", "accusation": false})

func _process(delta: float) -> void:
	if fps_label and fps_label.visible:
		fps_label.text = str(Engine.get_frames_per_second()) + " FPS"

	if not _is_multiplayer and is_instance_valid(director):
		director.tick_ambient(delta)

	if _phone_ringing:
		_phone_ring_timer -= delta
		var handset: Node3D = world_refs.get("handset_pivot")
		if is_instance_valid(handset):
			handset.rotation.z = sin(Time.get_ticks_msec() * 0.055) * 0.045 if _phone_ring_timer > 1.4 else 0.0
		if _phone_ring_timer <= 0.0:
			_phone_ring_timer = 2.6
			var pa: AudioStreamPlayer3D = world_refs.get("phone_audio")
			if is_instance_valid(pa):
				pa.stream = AudioEngine.get_stream("phone_ring")
				pa.play()
	else:
		var handset: Node3D = world_refs.get("handset_pivot")
		if is_instance_valid(handset):
			handset.rotation.z = 0.0

	if _clock_backward_mode and not _clock_aligned:
		var min_p: Node3D = world_refs.get("minute_pivot")
		var hr_p: Node3D = world_refs.get("hour_pivot")
		if is_instance_valid(min_p) and is_instance_valid(hr_p):
			min_p.rotate_x(-delta * 1.8)
			hr_p.rotate_x(-delta * 0.15)

func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_layer.add_child(root)

	fade_rect = ColorRect.new()
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade_rect)

	top_status_label = Label.new()
	top_status_label.position = Vector2(28, 20)
	top_status_label.add_theme_font_size_override("font_size", 14)
	top_status_label.add_theme_color_override("font_color", UITheme.COL_TEXT)
	top_status_label.text = "LOOP 1  |  ANCHORS 0/3"
	root.add_child(top_status_label)

	objective_label = Label.new()
	objective_label.position = Vector2(28, 42)
	objective_label.size = Vector2(820, 28)
	objective_label.add_theme_font_size_override("font_size", 13)
	objective_label.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	root.add_child(objective_label)

	fps_label = Label.new()
	fps_label.position = Vector2(28, 66)
	fps_label.add_theme_font_size_override("font_size", 12)
	fps_label.add_theme_color_override("font_color", UITheme.COL_MUTED)
	fps_label.visible = bool(SettingsManager.get_setting("show_fps", false))
	root.add_child(fps_label)

	crosshair_label = Label.new()
	crosshair_label.text = "+"
	crosshair_label.add_theme_font_size_override("font_size", 22)
	crosshair_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair_label.set_anchors_preset(Control.PRESET_CENTER)
	crosshair_label.position = Vector2(-10, -16)
	root.add_child(crosshair_label)

	prompt_label = Label.new()
	prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	prompt_label.position = Vector2(-200, 24)
	prompt_label.size = Vector2(400, 36)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 15)
	prompt_label.add_theme_color_override("font_color", UITheme.COL_TEXT)
	root.add_child(prompt_label)

	subtitle_panel = PanelContainer.new()
	subtitle_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	subtitle_panel.offset_left = 180
	subtitle_panel.offset_right = -180
	subtitle_panel.offset_top = -175
	subtitle_panel.offset_bottom = -64
	subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false))))
	root.add_child(subtitle_panel)

	var sub_vb := VBoxContainer.new()
	sub_vb.add_theme_constant_override("separation", 4)
	subtitle_panel.add_child(sub_vb)

	speaker_label = Label.new()
	speaker_label.add_theme_font_size_override("font_size", 12)
	speaker_label.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	sub_vb.add_child(speaker_label)

	message_label = Label.new()
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.add_theme_font_size_override("font_size", int(SettingsManager.get_setting("subtitle_size", 22)))
	message_label.add_theme_color_override("font_color", UITheme.COL_TEXT)
	sub_vb.add_child(message_label)

	controls_hint_label = Label.new()
	controls_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	controls_hint_label.position = Vector2(28, -32)
	controls_hint_label.text = "WASD MOVE  |  MOUSE LOOK  |  E INTERACT  |  ESC MENU"
	controls_hint_label.add_theme_font_size_override("font_size", 12)
	controls_hint_label.add_theme_color_override("font_color", UITheme.COL_MUTED)
	root.add_child(controls_hint_label)

	touch_controls = TouchControls.new()
	touch_controls.move_vector_changed.connect(func(v: Vector2) -> void:
		var active := _get_active_local_controller()
		if active and active.has_method("set_touch_move_vector"):
			active.set_touch_move_vector(v)
	)
	touch_controls.look_dragged.connect(func(d: Vector2) -> void:
		var active := _get_active_local_controller()
		if active and active.has_method("apply_touch_look"):
			active.apply_touch_look(d)
	)
	touch_controls.interact_pressed.connect(func() -> void:
		var active := _get_active_local_controller()
		if active and active.has_method("trigger_interact"):
			active.trigger_interact()
	)
	touch_controls.pause_pressed.connect(func() -> void: _toggle_pause_menu(true))
	touch_controls.multiplayer_drawer_pressed.connect(func() -> void:
		_toggle_mp_drawer(not mp_overlay.visible)
	)
	root.add_child(touch_controls)

	pause_overlay = CenterContainer.new()
	pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_overlay.visible = false
	root.add_child(pause_overlay)

	mp_overlay = CenterContainer.new()
	mp_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	mp_overlay.visible = false
	root.add_child(mp_overlay)

	ending_overlay = CenterContainer.new()
	ending_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	ending_overlay.visible = false
	root.add_child(ending_overlay)

func _get_active_local_controller() -> Node:
	if _is_multiplayer:
		return local_mp_player
	return player

func _set_local_controls_locked(locked: bool) -> void:
	if _is_multiplayer and is_instance_valid(local_mp_player):
		local_mp_player.controls_locked = locked
	elif is_instance_valid(player):
		player.controls_locked = locked

func show_dialogue(speaker: String, line: String) -> void:
	if not is_instance_valid(subtitle_panel):
		return
	var subs_on := bool(SettingsManager.get_setting("subtitles_enabled", true))
	subtitle_panel.visible = subs_on and not line.is_empty()
	speaker_label.text = speaker
	speaker_label.visible = not speaker.is_empty()
	message_label.text = line

func show_message(message: String) -> void:
	show_dialogue("", message)

func _on_focus_changed(interaction_id: String, verb_text: String) -> void:
	if is_instance_valid(touch_controls):
		touch_controls.update_interact_prompt(interaction_id, verb_text)
	if is_instance_valid(prompt_label):
		if interaction_id.is_empty():
			prompt_label.text = ""
			crosshair_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.88, 0.65))
		else:
			var prefix := "" if SettingsManager.should_show_touch_controls() else "[E] "
			prompt_label.text = prefix + verb_text
			crosshair_label.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)

func _on_sp_interaction_requested(interaction_id: String) -> void:
	if is_instance_valid(director):
		director.handle_interaction(interaction_id)

func _on_director_state_changed(loop_idx: int, susp: int, _clar: int) -> void:
	var anchors := director.get_anchor_count() if is_instance_valid(director) else 0
	top_status_label.text = "LOOP " + str(loop_idx) + "  |  ANCHORS " + str(anchors) + "/3  |  TENSION " + str(susp)

# --- World Visual & Audio Hooks ---
func set_phone_ringing(ringing: bool) -> void:
	_phone_ringing = ringing
	_phone_ring_timer = 0.25 if ringing else 0.0
	if not ringing:
		var pa: AudioStreamPlayer3D = world_refs.get("phone_audio")
		if is_instance_valid(pa) and pa.playing:
			pa.stop()

func set_door_open(is_open: bool) -> void:
	var pivot: Node3D = world_refs.get("door_pivot")
	var body: StaticBody3D = world_refs.get("door_body")
	if is_instance_valid(body):
		var col := body.get_node_or_null("CollisionShape3D")
		if col:
			col.set_deferred("disabled", is_open)
	if is_instance_valid(pivot):
		if _door_tween and _door_tween.is_running():
			_door_tween.kill()
		_door_tween = create_tween()
		var target_y := deg_to_rad(-84.0) if is_open else 0.0
		_door_tween.tween_property(pivot, "rotation:y", target_y, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _shader_float(sm: ShaderMaterial, param: String, fallback: float) -> float:
	var val: Variant = sm.get_shader_parameter(param)
	if typeof(val) in [TYPE_FLOAT, TYPE_INT]:
		return float(val)
	return fallback

func set_mirror_state(distortion: float, silhouette: float, fracture: float) -> void:
	var sm: ShaderMaterial = world_refs.get("mirror_material")
	if is_instance_valid(sm):
		var cur_d := _shader_float(sm, "distortion_level", 0.08)
		var cur_s := _shader_float(sm, "silhouette_alpha", 0.0)
		var cur_f := _shader_float(sm, "fracture_amount", 0.0)
		var tw := create_tween().set_parallel(true)
		tw.tween_method(func(v: float) -> void: sm.set_shader_parameter("distortion_level", v), cur_d, distortion, 0.6)
		tw.tween_method(func(v: float) -> void: sm.set_shader_parameter("silhouette_alpha", v), cur_s, silhouette, 0.6)
		tw.tween_method(func(v: float) -> void: sm.set_shader_parameter("fracture_amount", v), cur_f, fracture, 0.6)

func set_clock_aligned(aligned: bool) -> void:
	_clock_aligned = aligned
	if aligned:
		var hr_p: Node3D = world_refs.get("hour_pivot")
		var min_p: Node3D = world_refs.get("minute_pivot")
		if is_instance_valid(hr_p) and is_instance_valid(min_p):
			hr_p.rotation.x = deg_to_rad(98.5)
			min_p.rotation.x = deg_to_rad(102.0)

func trigger_light_flicker() -> void:
	var ml: OmniLight3D = world_refs.get("main_light")
	if not is_instance_valid(ml):
		return
	if bool(SettingsManager.get_setting("flash_safe_mode", false)):
		var tw_safe := create_tween()
		tw_safe.tween_property(ml, "light_energy", 0.42, 0.4)
		tw_safe.tween_property(ml, "light_energy", 0.78, 0.5)
		return
	var tw := create_tween()
	tw.tween_property(ml, "light_energy", 0.12, 0.06)
	tw.tween_property(ml, "light_energy", 0.82, 0.08)
	tw.tween_property(ml, "light_energy", 0.22, 0.05)
	tw.tween_property(ml, "light_energy", 0.75, 0.14)

func pulse_anomaly_light() -> void:
	var al: OmniLight3D = world_refs.get("anomaly_light")
	if not is_instance_valid(al):
		return
	var tw := create_tween()
	tw.tween_property(al, "light_energy", 1.15, 0.28)
	tw.tween_property(al, "light_energy", 0.45, 0.75)

func apply_loop_environment(loop_idx: int) -> void:
	var ml: OmniLight3D = world_refs.get("main_light")
	var al: OmniLight3D = world_refs.get("anomaly_light")
	_clock_backward_mode = (loop_idx >= 3)
	if is_instance_valid(ml) and is_instance_valid(al):
		match loop_idx:
			1:
				ml.light_color = Color(0.78, 0.72, 0.58)
				ml.light_energy = 0.78
				al.light_energy = 0.28
			2:
				ml.light_color = Color(0.68, 0.68, 0.62)
				ml.light_energy = 0.66
				al.light_energy = 0.48
			3:
				ml.light_color = Color(0.58, 0.62, 0.68)
				ml.light_energy = 0.55
				al.light_energy = 0.72
			_:
				ml.light_color = Color(0.55, 0.50, 0.58)
				ml.light_energy = 0.50
				al.light_energy = 0.92

func reset_room_loop(new_loop: int = 2) -> void:
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 0.96, 0.22)
	tw.tween_callback(func() -> void:
		if is_instance_valid(player):
			player.reset_view(Vector3(0.0, 0.1, 3.4), 0.0)
		set_door_open(false)
		set_phone_ringing(true)
		show_dialogue("THOUGHT", "Cycle " + str(new_loop) + ". You stand back where you began — and the rotary telephone is ringing again.")
	)
	tw.tween_property(fade_rect, "color:a", 0.0, 0.45)

func present_ending(ending_id: String, title_text: String, summary_text: String) -> void:
	set_phone_ringing(false)
	_set_local_controls_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var tl: OmniLight3D = world_refs.get("threshold_light")
	if is_instance_valid(tl):
		tl.light_color = Color(1.0, 0.95, 0.84) if ending_id == "ending_lucid" else Color(0.85, 0.12, 0.10)
		create_tween().tween_property(tl, "light_energy", 2.6, 0.8)

	for c in ending_overlay.get_children():
		c.queue_free()

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(640, 360)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false))))
	ending_overlay.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var badge := Label.new()
	badge.text = "ENDING UNLOCKED (" + str(SaveManager.get_unlocked_endings().size()) + " OF 3)  |  PROFILE: " + SaveManager.get_dominant_archetype().to_upper()
	badge.add_theme_font_size_override("font_size", 12)
	badge.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	vb.add_child(badge)

	var hdr := Label.new()
	hdr.text = title_text
	hdr.add_theme_font_size_override("font_size", 26)
	hdr.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vb.add_child(hdr)

	var desc := Label.new()
	desc.text = summary_text
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.add_theme_font_size_override("font_size", 16)
	vb.add_child(desc)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)

	var replay_btn := Button.new()
	replay_btn.text = "New Game"
	replay_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(replay_btn, true, 46.0)
	replay_btn.pressed.connect(func() -> void:
		GameManager.start_single_player_new()
	)
	row.add_child(replay_btn)

	var menu_btn := Button.new()
	menu_btn.text = "Main Menu"
	menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(menu_btn, false, 46.0)
	menu_btn.pressed.connect(func() -> void:
		GameManager.return_to_main_menu()
	)
	row.add_child(menu_btn)

	ending_overlay.visible = true

# --- Pause, Settings & Multiplayer Drawer Management ---
func _toggle_pause_menu(open: bool) -> void:
	if ending_overlay.visible:
		return
	if open and mp_overlay.visible:
		_toggle_mp_drawer(false)
	for c in pause_overlay.get_children():
		c.queue_free()
	pause_overlay.visible = open
	_set_local_controls_locked(open)

	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var outer_card := PanelContainer.new()
		outer_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false))))
		pause_overlay.add_child(outer_card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 10)
		outer_card.add_child(vb)

		var settings := SettingsPanel.new()
		settings.closed.connect(func() -> void: _toggle_pause_menu(false))
		vb.add_child(settings)

		var bottom_row := HBoxContainer.new()
		bottom_row.add_theme_constant_override("separation", 12)
		vb.add_child(bottom_row)

		var resume_btn := Button.new()
		resume_btn.text = "Resume"
		resume_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_button(resume_btn, true, 44.0)
		resume_btn.pressed.connect(func() -> void: _toggle_pause_menu(false))
		bottom_row.add_child(resume_btn)

		var exit_btn := Button.new()
		exit_btn.text = "Disconnect to Main Menu" if _is_multiplayer else "Save & Exit to Main Menu"
		exit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_button(exit_btn, false, 44.0)
		exit_btn.pressed.connect(_exit_to_title)
		bottom_row.add_child(exit_btn)
	else:
		if not SettingsManager.should_show_touch_controls():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _toggle_mp_drawer(open: bool) -> void:
	if not _is_multiplayer or ending_overlay.visible:
		return
	if open and pause_overlay.visible:
		_toggle_pause_menu(false)
	mp_overlay.visible = open
	_set_local_controls_locked(open)
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if not is_instance_valid(mp_hud):
			mp_hud = MultiplayerHUD.new()
			mp_hud.closed.connect(func() -> void: _toggle_mp_drawer(false))
			mp_hud.exit_to_menu_requested.connect(_exit_to_title)
			mp_overlay.add_child(mp_hud)
		else:
			mp_hud.refresh_all()
	else:
		if not SettingsManager.should_show_touch_controls():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_to_title() -> void:
	if not _is_multiplayer and is_instance_valid(director) and is_instance_valid(player):
		SaveManager.save_active_run(director.serialize_state(), player.global_position, player.rotation.y)
	GameManager.return_to_main_menu()

func _on_settings_changed(_cat: String) -> void:
	_apply_accessibility_and_graphics()

func _apply_accessibility_and_graphics() -> void:
	if is_instance_valid(message_label):
		message_label.add_theme_font_size_override("font_size", int(SettingsManager.get_setting("subtitle_size", 22)))
	if is_instance_valid(subtitle_panel):
		subtitle_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false))))
		subtitle_panel.visible = bool(SettingsManager.get_setting("subtitles_enabled", true)) and not message_label.text.is_empty()
	if is_instance_valid(fps_label):
		fps_label.visible = bool(SettingsManager.get_setting("show_fps", false))
	var ml: OmniLight3D = world_refs.get("main_light")
	if is_instance_valid(ml):
		ml.shadow_enabled = bool(SettingsManager.get_setting("shadows_enabled", false))
	if is_instance_valid(controls_hint_label):
		controls_hint_label.visible = not SettingsManager.should_show_touch_controls()

func _unhandled_input(event: InputEvent) -> void:
	if ending_overlay and ending_overlay.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		if mp_overlay.visible:
			_toggle_mp_drawer(false)
		else:
			_toggle_pause_menu(not pause_overlay.visible)
	elif _is_multiplayer and event.is_action_pressed("toggle_mp_drawer"):
		_toggle_mp_drawer(not mp_overlay.visible)
	elif event is InputEventMouseButton and event.pressed:
		if not pause_overlay.visible and not mp_overlay.visible and not SettingsManager.should_show_touch_controls():
			if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
