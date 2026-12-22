class_name MultiplayerSession
extends Node
## Owns ENet local Wi-Fi match runtime inside main.tscn:
## - Spawns MultiplayerPlayer characters and handles peer disconnects & round restarts.
## - Validates prop interaction RPCs on the host (phase, proximity, rate limit).
## - Decouples public room anomalies from actor identity via delayed unattributed timers +
##   occasional decoy ambient anomalies so the Manipulator cannot be fingerprinted.

const MP_PLAYER_SCENE := preload("res://scenes/multiplayer_player.tscn")

signal drawer_open_requested

var world: RoomController
var hud: GameHud
var mp_tasks: MpWorldTasks = null
var mp_players: Dictionary = {} # int peer_id -> MultiplayerPlayer
var local_mp_player: MultiplayerPlayer = null

var _interact_limiter := RateLimiter.new(3, 2.0)
var _decoy_anomaly_timer: float = 19.0
var _delayed_anomaly_queue: Array[Dictionary] = [] # [{delay: float, kind: String}]
var _delayed_sabotage_queue: Array[Dictionary] = [] # [{delay: float, sid: String}]
var _truth_bonus_granted: bool = false
var _anomaly_rng := RandomNumberGenerator.new()

func setup(p_world: RoomController, p_hud: GameHud) -> void:
	name = "MultiplayerSession"
	world = p_world
	hud = p_hud
	_anomaly_rng.seed = LobbyManager.match_seed ^ 0x6C8E9CF5

	world.reset_for_multiplayer_round()
	mp_tasks = MpWorldTasks.new()
	mp_tasks.setup(world, world.get_interactables())
	hud.touch_controls.set_multiplayer_enabled(true)
	hud.set_controls_hint("WASD MOVE  |  MOUSE LOOK  |  E INTERACT  |  V CAMERA  |  TAB ROLE & VOTE  |  ESC MENU")

	_spawn_all_characters()

	LobbyManager.player_disconnected_in_match.connect(_on_player_disconnected)
	RoleManager.private_role_assigned.connect(_on_private_role_assigned)
	RoleManager.private_clue_received.connect(_on_private_clue_received)
	VotingManager.phase_changed.connect(_on_phase_changed)
	VotingManager.timer_ticked.connect(_on_timer_ticked)
	VotingManager.discussion_message_added.connect(_on_discussion_message)
	VotingManager.outcome_revealed.connect(_on_outcome_revealed)
	VotingManager.round_restarted.connect(_on_round_restarted)
	VotingManager.trust_stage_changed.connect(_on_trust_stage_changed)
	if is_instance_valid(MusicDirector):
		MusicDirector.set_multiplayer_stage_mood(VotingManager.trust_stage)

	_update_top_banner(VotingManager.phase_time_left)
	if not RoleManager.my_role_title.is_empty():
		hud.show_dialogue("PRIVATE ROLE: " + RoleManager.my_role_title.to_upper(), RoleManager.my_role_instructions)
	else:
		hud.show_dialogue("ROOM 404", "Inspect objects with E to gather clues. Press TAB to view your private role and council panel.")

	# Notify the host that this peer's main scene and characters are ready for RPCs.
	LobbyManager.local_scene_ready()

func _exit_tree() -> void:
	if LobbyManager.player_disconnected_in_match.is_connected(_on_player_disconnected):
		LobbyManager.player_disconnected_in_match.disconnect(_on_player_disconnected)
	if RoleManager.private_role_assigned.is_connected(_on_private_role_assigned):
		RoleManager.private_role_assigned.disconnect(_on_private_role_assigned)
	if RoleManager.private_clue_received.is_connected(_on_private_clue_received):
		RoleManager.private_clue_received.disconnect(_on_private_clue_received)
	if VotingManager.phase_changed.is_connected(_on_phase_changed):
		VotingManager.phase_changed.disconnect(_on_phase_changed)
	if VotingManager.timer_ticked.is_connected(_on_timer_ticked):
		VotingManager.timer_ticked.disconnect(_on_timer_ticked)
	if VotingManager.discussion_message_added.is_connected(_on_discussion_message):
		VotingManager.discussion_message_added.disconnect(_on_discussion_message)
	if VotingManager.outcome_revealed.is_connected(_on_outcome_revealed):
		VotingManager.outcome_revealed.disconnect(_on_outcome_revealed)
	if VotingManager.round_restarted.is_connected(_on_round_restarted):
		VotingManager.round_restarted.disconnect(_on_round_restarted)
	if VotingManager.trust_stage_changed.is_connected(_on_trust_stage_changed):
		VotingManager.trust_stage_changed.disconnect(_on_trust_stage_changed)

func set_controls_locked(locked: bool) -> void:
	if is_instance_valid(local_mp_player):
		local_mp_player.controls_locked = locked

func get_local_controller() -> Node:
	return local_mp_player

func _spawn_all_characters() -> void:
	for pid in LobbyManager.get_sorted_peer_ids():
		var spawn_info := LobbyManager.get_spawn_transform_for_peer(pid)
		if mp_players.has(pid) and is_instance_valid(mp_players[pid]):
			(mp_players[pid] as MultiplayerPlayer).teleport_to_spawn(spawn_info["position"], float(spawn_info["yaw"]))
			continue
		var mp_char: MultiplayerPlayer = MP_PLAYER_SCENE.instantiate()
		mp_char.configure_peer(pid, LobbyManager.get_player_name(pid), spawn_info["position"], float(spawn_info["yaw"]))
		add_child(mp_char)
		mp_players[pid] = mp_char
		if mp_char.is_local_player:
			local_mp_player = mp_char
			local_mp_player.local_interaction_requested.connect(request_prop_interaction)
			local_mp_player.local_focus_changed.connect(func(id: String, verb: String) -> void: hud.update_prompt(id, verb))
			local_mp_player.camera_mode_changed.connect(func(lbl: String) -> void: hud.touch_controls.set_camera_mode_label(lbl))

func _process(delta: float) -> void:
	if not NetworkManager.is_host() or VotingManager.current_phase != VotingManager.Phase.INVESTIGATION:
		return
	# Deliver queued tampered anomalies after a randomized delay (unattributed to any actor).
	var i := _delayed_anomaly_queue.size() - 1
	while i >= 0:
		_delayed_anomaly_queue[i]["delay"] = float(_delayed_anomaly_queue[i]["delay"]) - delta
		if float(_delayed_anomaly_queue[i]["delay"]) <= 0.0:
			var kind := str(_delayed_anomaly_queue[i]["kind"])
			_delayed_anomaly_queue.remove_at(i)
			NetBroadcast.to_scene_ready(self, &"_rpc_trigger_unattributed_anomaly", [kind], true)
		i -= 1

	# Deliver queued delayed Manipulator station sabotages (unattributed so nobody can fingerprint the saboteur!)
	var s_i := _delayed_sabotage_queue.size() - 1
	while s_i >= 0:
		_delayed_sabotage_queue[s_i]["delay"] = float(_delayed_sabotage_queue[s_i]["delay"]) - delta
		if float(_delayed_sabotage_queue[s_i]["delay"]) <= 0.0:
			var sid := str(_delayed_sabotage_queue[s_i]["sid"])
			_delayed_sabotage_queue.remove_at(s_i)
			NetBroadcast.to_scene_ready(self, &"_rpc_sync_mp_station", [sid, false, "⚠ SABOTAGE! A room station tripped offline — lights failing!"], true)
		s_i -= 1

	# Occasional decoy ambient anomaly so room effects never prove Manipulator presence alone.
	_decoy_anomaly_timer -= delta
	if _decoy_anomaly_timer <= 0.0:
		_decoy_anomaly_timer = _anomaly_rng.randf_range(16.0, 26.0)
		NetBroadcast.to_scene_ready(self, &"_rpc_trigger_unattributed_anomaly", [RoleManager.server_pick_ambient_anomaly()], true)

func request_prop_interaction(interaction_id: String) -> void:
	if not NetworkManager.has_active_connection():
		return
	if multiplayer.is_server():
		_server_validate_and_run_prop_interaction(1, interaction_id)
	else:
		_rpc_request_prop_interaction.rpc_id(1, interaction_id)

func _server_validate_and_run_prop_interaction(actor_peer_id: int, interaction_id: String) -> void:
	if not LobbyManager.players.has(actor_peer_id):
		return
	if VotingManager.current_phase != VotingManager.Phase.INVESTIGATION:
		return
	if not _interact_limiter.allow(actor_peer_id):
		return
	var interactables := world.get_interactables()
	if not interactables.has(interaction_id):
		return

	if mp_players.has(actor_peer_id) and is_instance_valid(mp_players[actor_peer_id]):
		var pnode: MultiplayerPlayer = mp_players[actor_peer_id]
		var prop_pos := world.get_interactable_position(interaction_id)
		if pnode.global_position.distance_to(prop_pos) > 5.2:
			return

	if interaction_id == "door" or interaction_id == MpWorldTasks.BELL_ID:
		var msg := VotingManager.server_try_trigger_discussion_from_door(actor_peer_id)
		if not msg.is_empty():
			if actor_peer_id == 1:
				_on_private_notice("COUNCIL BELL", msg)
			else:
				_rpc_private_notice.rpc_id(actor_peer_id, "COUNCIL BELL", msg)
		return

	if is_instance_valid(mp_tasks) and interaction_id in MpWorldTasks.STATION_IDS:
		VotingManager.server_record_prop_interaction(actor_peer_id)
		var is_manip := (RoleManager.server_get_manipulator_id() == actor_peer_id)
		if mp_tasks.is_station_active(interaction_id):
			if is_manip:
				_delayed_sabotage_queue.append({"delay": _anomaly_rng.randf_range(3.2, 5.2), "sid": interaction_id})
				var sab_msg := "Sabotage armed on %s — it will trip offline in a few seconds after you walk away." % interaction_id.to_upper()
				if actor_peer_id == 1:
					_on_private_notice("SECRET SABOTAGE", sab_msg)
				else:
					_rpc_private_notice.rpc_id(actor_peer_id, "SECRET SABOTAGE", sab_msg)
			else:
				var ok_msg := "This station is already online and feeding power to the Truth Archive."
				if actor_peer_id == 1:
					_on_private_notice("STATION ONLINE", ok_msg)
				else:
					_rpc_private_notice.rpc_id(actor_peer_id, "STATION ONLINE", ok_msg)
			return
		# Restore the 3D physical station for all players simultaneously!
		var actor_name := LobbyManager.get_player_name(actor_peer_id)
		NetBroadcast.to_scene_ready(self, &"_rpc_sync_mp_station", [interaction_id, true, "⚡ %s restored %s!" % [actor_name, interaction_id.replace("mp_", "").to_upper()]], true)
		if not _truth_bonus_granted and mp_tasks.restored_count() >= MpWorldTasks.STATION_IDS.size():
			_truth_bonus_granted = true
			var manip_id := RoleManager.server_get_manipulator_id()
			var bonus_txt := "ALL 3 ROOM STATIONS ONLINE! Verified Facility Audit: "
			if manip_id > 0:
				var suspects: Array[String] = []
				for pid in LobbyManager.get_sorted_peer_ids():
					if pid != manip_id:
						suspects.append(LobbyManager.get_player_name(pid))
				if not suspects.is_empty():
					bonus_txt += "%s's physical badge log is 100%% VERIFIED AUTHENTIC." % suspects[_anomaly_rng.randi_range(0, suspects.size() - 1)]
				else:
					bonus_txt += "All physical clock records are now locked against tampering."
			else:
				bonus_txt += "Physical room logs confirm NO Manipulator was seeded in this round!"
			NetBroadcast.to_scene_ready(self, &"_rpc_broadcast_truth_bonus", [bonus_txt], true)
		return

	VotingManager.server_record_prop_interaction(actor_peer_id)
	var outcome := RoleManager.server_process_interaction(actor_peer_id, interaction_id)
	var queued := str(outcome.get("queue_delayed_anomaly", ""))
	if not queued.is_empty():
		_delayed_anomaly_queue.append({"delay": _anomaly_rng.randf_range(2.5, 6.0), "kind": queued})

	# Broadcast only the neutral sound & peer_id observation — NEVER anomaly data tied to actor.
	NetBroadcast.to_scene_ready(self, &"_rpc_broadcast_prop_sound", [actor_peer_id, interaction_id], true)

func _on_private_notice(speaker: String, text: String) -> void:
	AudioEngine.play_sfx("door_locked", -4.0)
	hud.show_dialogue(speaker, text)

func _on_player_disconnected(peer_id: int, player_name: String) -> void:
	_interact_limiter.forget(peer_id)
	if mp_players.has(peer_id):
		var node: Node = mp_players[peer_id]
		if is_instance_valid(node):
			node.queue_free()
		mp_players.erase(peer_id)
	hud.show_dialogue("NETWORK", "%s disconnected from the session." % player_name)

func _on_private_role_assigned(_rid: String, rtitle: String, instr: String) -> void:
	_update_top_banner(VotingManager.phase_time_left)
	hud.show_dialogue("PRIVATE ROLE: " + rtitle.to_upper(), instr)

func _on_private_clue_received(_tid: String, clue: String, unsettling: bool) -> void:
	AudioEngine.play_sfx("mirror_glitch" if unsettling else "ui_click", -5.0)
	hud.show_dialogue("PRIVATE CLUE", clue)

func _on_phase_changed(new_phase: int, sec_left: int, headline: String) -> void:
	_update_top_banner(sec_left)
	hud.set_objective(headline)
	if new_phase in [VotingManager.Phase.DISCUSSION, VotingManager.Phase.VOTING]:
		AudioEngine.play_sfx("vote_chime", -3.0)
		drawer_open_requested.emit()

func _on_timer_ticked(sec: int) -> void:
	_update_top_banner(sec)

func _on_trust_stage_changed(stage: int, _sname: String, _headline: String) -> void:
	if is_instance_valid(MusicDirector):
		MusicDirector.set_multiplayer_stage_mood(stage)

func _on_discussion_message(sender: String, msg: String, is_acc: bool) -> void:
	if is_acc:
		AudioEngine.play_sfx("vote_chime", -3.0)
		hud.show_dialogue(sender, msg)

func _on_outcome_revealed(res: Dictionary) -> void:
	AudioEngine.play_sfx("loop_warp", -3.0)
	hud.show_dialogue("OUTCOME: " + str(res.get("winner", "")), str(res.get("summary", "")))
	drawer_open_requested.emit()

func _on_round_restarted() -> void:
	_delayed_anomaly_queue.clear()
	_delayed_sabotage_queue.clear()
	_truth_bonus_granted = false
	_interact_limiter.clear()
	world.reset_for_multiplayer_round()
	if is_instance_valid(mp_tasks):
		mp_tasks.reset_all()
	_spawn_all_characters()

func _update_top_banner(sec_left: int) -> void:
	var p_str := "INVESTIGATION"
	match VotingManager.current_phase:
		VotingManager.Phase.DISCUSSION:
			p_str = "DISCUSSION"
		VotingManager.Phase.VOTING:
			p_str = "VOTING"
		VotingManager.Phase.OUTCOME:
			p_str = "OUTCOME"
	var t_part := ("  |  %ds" % sec_left) if sec_left > 0 else ""
	var r_part := ("  |  ROLE: " + RoleManager.my_role_title.to_upper()) if not RoleManager.my_role_title.is_empty() else ""
	var s_part := ("  |  STATIONS %d/3" % mp_tasks.restored_count()) if is_instance_valid(mp_tasks) else ""
	hud.set_status("ROOM %s  |  %s%s%s%s" % [LobbyManager.lobby_room_code, p_str, t_part, s_part, r_part])

# --- RPCs ---
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_prop_interaction(interaction_id: String) -> void:
	if multiplayer.is_server():
		_server_validate_and_run_prop_interaction(multiplayer.get_remote_sender_id(), interaction_id)

@rpc("authority", "call_remote", "reliable")
func _rpc_private_notice(speaker: String, text: String) -> void:
	_on_private_notice(speaker, text)

@rpc("authority", "call_local", "reliable")
func _rpc_broadcast_prop_sound(actor_peer_id: int, interaction_id: String) -> void:
	match interaction_id:
		"phone":
			AudioEngine.play_sfx("phone_pickup", -5.0)
		"clock":
			AudioEngine.play_sfx("clock_tick", -4.0)
		"radio":
			AudioEngine.play_sfx("radio_static", -6.0)
		_:
			AudioEngine.play_sfx("ui_click", -7.0)
	if actor_peer_id != NetworkManager.get_local_peer_id():
		var actor_name := LobbyManager.get_player_name(actor_peer_id)
		VotingManager.discussion_log.append({"sender": "OBSERVATION", "text": "%s examined the %s." % [actor_name, interaction_id], "accusation": false})

@rpc("authority", "call_local", "reliable")
func _rpc_trigger_unattributed_anomaly(anomaly: String) -> void:
	match anomaly:
		"flicker":
			world.trigger_light_flicker()
		"mirror_ripple":
			world.set_mirror_state(0.68, 0.55, 0.22)
		"radio_burst":
			world.pulse_anomaly_light()
			AudioEngine.play_sfx("radio_static", -4.0)

@rpc("authority", "call_local", "reliable")
func _rpc_sync_mp_station(station_id: String, active: bool, notice: String) -> void:
	if is_instance_valid(mp_tasks):
		mp_tasks.apply_station_state(station_id, active, false)
	if active:
		AudioEngine.play_sfx("vote_chime", -4.0)
	else:
		AudioEngine.play_sfx("glitch_hit", -2.0)
		world.trigger_light_flicker()
		world.pulse_anomaly_light()
	_update_top_banner(VotingManager.phase_time_left)
	if not notice.is_empty():
		hud.show_coach_tip(notice, false)
		VotingManager.discussion_log.append({"sender": "ROOM POWER", "text": notice, "accusation": false})

@rpc("authority", "call_local", "reliable")
func _rpc_broadcast_truth_bonus(bonus_text: String) -> void:
	AudioEngine.play_sfx("vote_chime", -1.0)
	hud.show_dialogue("ARCHIVE AUDIT (3/3 STATIONS)", bonus_text)
	VotingManager.discussion_log.append({"sender": "ARCHIVE AUDIT", "text": bonus_text, "accusation": false})
