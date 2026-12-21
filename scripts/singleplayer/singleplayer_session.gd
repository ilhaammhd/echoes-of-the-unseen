class_name SinglePlayerSession
extends Node
## Owns offline single-player runtime state: local Player, PsychologicalDirector,
## objective/status wiring, and save-on-exit.
## PROCESS_MODE_PAUSABLE so opening the pause menu pauses gameplay, ambient events, and timers.

const PLAYER_SCENE := preload("res://scenes/player.tscn")

var world: RoomController
var hud: GameHud
var player: CharacterBody3D
var director: PsychologicalDirector

func setup(p_world: RoomController, p_hud: GameHud) -> void:
	name = "SinglePlayerSession"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	world = p_world
	hud = p_hud

	player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.reset_view(PsychologicalDirector.SPAWN_POSITION, 0.0)
	player.interaction_requested.connect(_on_interaction_requested)
	player.focus_changed.connect(func(id: String, verb: String) -> void: hud.update_prompt(id, verb))

	director = PsychologicalDirector.new()
	director.name = "PsychologicalDirector"
	add_child(director)
	director.state_changed.connect(_on_director_state_changed)
	director.objective_updated.connect(func(txt: String) -> void: hud.set_objective(txt))

	var saved_run: Dictionary = {}
	if not GameManager.sp_start_fresh and SaveManager.has_active_run():
		saved_run = SaveManager.get_active_run()

	director.setup(self, 0, saved_run)
	world.apply_loop_environment(director.current_loop)
	hud.set_objective(director.get_current_objective())

	if director.restored_from_save:
		var pos_arr: Variant = saved_run.get("player_pos", [])
		var saved_yaw := float(saved_run.get("player_yaw", 0.0))
		if typeof(pos_arr) == TYPE_ARRAY and (pos_arr as Array).size() == 3:
			var a := pos_arr as Array
			player.reset_view(Vector3(float(a[0]), float(a[1]), float(a[2])), saved_yaw)
		hud.show_dialogue("THOUGHT", "Saved progress restored at Loop %d." % director.current_loop)
	else:
		hud.show_dialogue("THOUGHT", "You wake up alone in Room 404. On the desk, a black rotary telephone is ringing.")

	var phone_answered := director.has_flag("phone_answered_l%d" % director.current_loop)
	world.set_phone_ringing(not phone_answered)
	if director.has_flag("anchor_clock"):
		world.set_clock_aligned(true)
	if director.has_flag("anchor_mirror"):
		world.set_mirror_state(0.04, 0.0, 0.0)

func _process(delta: float) -> void:
	if is_instance_valid(director):
		director.tick_ambient(delta)

func set_controls_locked(locked: bool) -> void:
	if is_instance_valid(player):
		player.controls_locked = locked

func get_local_controller() -> Node:
	return player

func save_before_exit() -> void:
	# Loop transitions and endings already committed their authoritative state.
	if is_instance_valid(director) and is_instance_valid(player) and not director.is_transitioning() and not director.ended:
		SaveManager.save_active_run(director.serialize_state(), player.global_position, player.rotation.y)

func _on_interaction_requested(interaction_id: String) -> void:
	if is_instance_valid(director):
		director.handle_interaction(interaction_id)

func _on_director_state_changed(loop_idx: int, susp: int, _clar: int) -> void:
	var anchors := director.get_anchor_count() if is_instance_valid(director) else 0
	hud.set_status("LOOP %d  |  ANCHORS %d/3  |  TENSION %d" % [loop_idx, anchors, susp])
	if is_instance_valid(MusicDirector):
		MusicDirector.set_room404_mood(loop_idx, susp)

# --- Director presentation callbacks ---
func show_dialogue(speaker: String, line: String) -> void:
	hud.show_dialogue(speaker, line)

func show_ambient_dialogue(speaker: String, line: String) -> void:
	hud.show_ambient_dialogue(speaker, line)

func set_phone_ringing(ringing: bool) -> void:
	world.set_phone_ringing(ringing)

func set_door_open(is_open: bool) -> void:
	world.set_door_open(is_open)

func set_mirror_state(distortion: float, silhouette: float, fracture: float) -> void:
	world.set_mirror_state(distortion, silhouette, fracture)

func set_clock_aligned(aligned: bool) -> void:
	world.set_clock_aligned(aligned)

func trigger_light_flicker() -> void:
	world.trigger_light_flicker()

func pulse_anomaly_light() -> void:
	world.pulse_anomaly_light()

func apply_loop_environment(loop_idx: int) -> void:
	world.apply_loop_environment(loop_idx)

func reset_room_loop(new_loop: int) -> void:
	hud.fade_transition(func() -> void:
		if is_instance_valid(player):
			player.reset_view(PsychologicalDirector.SPAWN_POSITION, 0.0)
		world.set_door_open(false)
		world.set_phone_ringing(true)
		hud.show_dialogue("THOUGHT", "Cycle %d. You stand back where you began — and the rotary telephone is ringing again." % new_loop)
	)

func present_ending(ending_id: String, title_text: String, summary_text: String) -> void:
	world.set_phone_ringing(false)
	set_controls_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	world.light_threshold_for_ending(ending_id == "ending_lucid")
	hud.show_ending(ending_id, title_text, summary_text)
