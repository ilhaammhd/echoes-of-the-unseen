class_name MultiplayerPlayer
extends CharacterBody3D

# First-person multiplayer character supporting 2-5 synchronized players in Room 404.
# Local owner drives WASD + Mouse Look + Interaction Ray; Host validates & relays state to remote peers.

signal local_interaction_requested(interaction_id: String)
signal local_focus_changed(interaction_id: String, prompt_text: String)

@export var move_speed: float = 3.25
@export var gravity: float = 18.0

var peer_id: int = 1
var display_name: String = "Sleeper"
var is_local_player: bool = false
var controls_locked: bool = false

var camera: Camera3D
var ray: RayCast3D
var visual_root: Node3D
var body_mesh: MeshInstance3D
var head_pivot: Node3D
var arm_left: MeshInstance3D
var arm_right: MeshInstance3D
var name_label: Label3D

var pitch: float = 0.0
var anim_state: String = "idle" # idle | walk | interact

var _touch_move := Vector2.ZERO
var _focused_body: Node = null
var _focused_id: String = ""
var _stride_accum: float = 0.0
var _sync_accum: float = 0.0
var _interact_anim_timer: float = 0.0

# Remote interpolation targets
var _net_pos: Vector3 = Vector3.ZERO
var _net_yaw: float = 0.0
var _net_pitch: float = 0.0
var _net_anim: String = "idle"
var _walk_cycle: float = 0.0

func configure_peer(id: int, p_name: String, spawn_pos: Vector3, spawn_yaw: float) -> void:
	peer_id = id
	name = "Peer_" + str(id)
	display_name = p_name
	is_local_player = (NetworkManager.get_local_peer_id() == id)
	_net_pos = spawn_pos
	_net_yaw = spawn_yaw
	if is_inside_tree():
		_apply_spawn_and_mode()

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 # Collide with Room 404 architecture without blocking other players in narrow doorways

	var capsule := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.30
	shape.height = 1.70
	capsule.shape = shape
	capsule.position.y = 0.85
	add_child(capsule)

	camera = Camera3D.new()
	camera.position = Vector3(0, 1.56, 0)
	camera.fov = 74.0
	add_child(camera)

	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -3.2)
	ray.collision_mask = 1
	camera.add_child(ray)

	_build_character_visuals()
	_apply_spawn_and_mode()

func _build_character_visuals() -> void:
	visual_root = Node3D.new()
	visual_root.name = "VisualBody"
	add_child(visual_root)

	var accent_palette: Array[Color] = [
		Color(0.75, 0.20, 0.22),
		Color(0.52, 0.62, 0.68),
		Color(0.68, 0.56, 0.36),
		Color(0.46, 0.64, 0.52),
		Color(0.60, 0.48, 0.66)
	]
	var badge_col := accent_palette[absi(peer_id) % accent_palette.size()]

	body_mesh = MeshInstance3D.new()
	var torso_cap := CapsuleMesh.new()
	torso_cap.radius = 0.25
	torso_cap.height = 1.18
	body_mesh.mesh = torso_cap
	body_mesh.position = Vector3(0, 0.72, 0)
	var coat_mat := StandardMaterial3D.new()
	coat_mat.albedo_color = Color(0.07, 0.075, 0.09)
	coat_mat.roughness = 0.86
	body_mesh.material_override = coat_mat
	visual_root.add_child(body_mesh)

	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0, 1.46, 0)
	visual_root.add_child(head_pivot)

	var head_mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.32
	head_mesh.mesh = sphere
	head_mesh.material_override = coat_mat
	head_pivot.add_child(head_mesh)

	# Subtle visor/gaze indicator so players can see who a peer is staring at
	var visor := MeshInstance3D.new()
	var vbox := BoxMesh.new()
	vbox.size = Vector3(0.16, 0.045, 0.05)
	visor.mesh = vbox
	visor.position = Vector3(0, 0.02, -0.14)
	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = badge_col
	visor_mat.emission_enabled = true
	visor_mat.emission = badge_col * 0.55
	visor.material_override = visor_mat
	head_pivot.add_child(visor)

	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.10, 0.56, 0.10)
	arm_left = MeshInstance3D.new()
	arm_left.mesh = arm_mesh
	arm_left.position = Vector3(-0.31, 0.92, 0)
	arm_left.material_override = coat_mat
	visual_root.add_child(arm_left)

	arm_right = MeshInstance3D.new()
	arm_right.mesh = arm_mesh
	arm_right.position = Vector3(0.31, 0.92, 0)
	arm_right.material_override = coat_mat
	visual_root.add_child(arm_right)

	name_label = Label3D.new()
	name_label.position = Vector3(0, 1.84, 0)
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.font_size = 26
	name_label.modulate = Color(0.92, 0.92, 0.94)
	name_label.outline_size = 7
	visual_root.add_child(name_label)

func _apply_spawn_and_mode() -> void:
	is_local_player = (NetworkManager.get_local_peer_id() == peer_id)
	global_position = _net_pos
	rotation = Vector3(0.0, _net_yaw, 0.0)
	if name_label:
		name_label.text = display_name
	if camera and ray and visual_root:
		camera.current = is_local_player
		ray.enabled = is_local_player
		visual_root.visible = not is_local_player

func set_touch_move_vector(vec: Vector2) -> void:
	if is_local_player:
		_touch_move = vec.limit_length(1.0)

func apply_touch_look(delta_px: Vector2) -> void:
	if not is_local_player or controls_locked:
		return
	var sens := float(SettingsManager.get_setting("touch_look_sensitivity", 0.0042))
	var inv := -1.0 if bool(SettingsManager.get_setting("invert_y", false)) else 1.0
	rotate_y(-delta_px.x * sens)
	pitch = clampf(pitch - delta_px.y * sens * inv, deg_to_rad(-80.0), deg_to_rad(80.0))
	camera.rotation.x = pitch

func trigger_interact() -> void:
	if not is_local_player or controls_locked:
		return
	if not _focused_id.is_empty():
		_interact_anim_timer = 0.35
		anim_state = "interact"
		local_interaction_requested.emit(_focused_id)

func _unhandled_input(event: InputEvent) -> void:
	if not is_local_player or controls_locked:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := float(SettingsManager.get_setting("mouse_sensitivity", 0.0022))
		var inv := -1.0 if bool(SettingsManager.get_setting("invert_y", false)) else 1.0
		rotate_y(-event.relative.x * sens)
		pitch = clampf(pitch - event.relative.y * sens * inv, deg_to_rad(-80.0), deg_to_rad(80.0))
		camera.rotation.x = pitch
	elif event.is_action_pressed("interact"):
		trigger_interact()

func _physics_process(delta: float) -> void:
	if is_local_player:
		_process_local_movement(delta)
	else:
		_process_remote_interpolation(delta)

func _process_local_movement(delta: float) -> void:
	if _interact_anim_timer > 0.0:
		_interact_anim_timer -= delta

	if controls_locked:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		anim_state = "idle"
	else:
		var kb := Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_backward") - Input.get_action_strength("move_forward")
		)
		var combined := (kb + _touch_move).limit_length(1.0)
		var world_dir := (transform.basis * Vector3(combined.x, 0.0, combined.y))
		world_dir.y = 0.0
		if world_dir.length() > 1.0:
			world_dir = world_dir.normalized()

		velocity.x = move_toward(velocity.x, world_dir.x * move_speed, 18.0 * delta)
		velocity.z = move_toward(velocity.z, world_dir.z * move_speed, 18.0 * delta)
		if not is_on_floor():
			velocity.y -= gravity * delta
		else:
			velocity.y = 0.0
		move_and_slide()

		var hspeed := Vector2(velocity.x, velocity.z).length()
		if _interact_anim_timer <= 0.0:
			anim_state = "walk" if hspeed > 0.28 else "idle"
		if is_on_floor() and hspeed > 0.35:
			_stride_accum += hspeed * delta
			if _stride_accum >= 1.55:
				_stride_accum = 0.0
				AudioEngine.play_footstep()
		_update_focus()

	# Synchronize transform & animation state at 20 Hz
	_sync_accum += delta
	if _sync_accum >= 0.05 and NetworkManager.has_active_connection():
		_sync_accum = 0.0
		if multiplayer.is_server():
			_rpc_receive_authoritative_transform.rpc(global_position, rotation.y, pitch, anim_state)
		else:
			_rpc_submit_transform_to_host.rpc_id(1, global_position, rotation.y, pitch, anim_state)

func _process_remote_interpolation(delta: float) -> void:
	global_position = global_position.lerp(_net_pos, clampf(14.0 * delta, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, _net_yaw, clampf(14.0 * delta, 0.0, 1.0))
	if head_pivot:
		head_pivot.rotation.x = lerp_angle(head_pivot.rotation.x, _net_pitch, clampf(14.0 * delta, 0.0, 1.0))

	if _net_anim == "walk":
		_walk_cycle += delta * 9.5
		if body_mesh:
			body_mesh.position.y = 0.72 + absf(sin(_walk_cycle)) * 0.03
		if arm_left and arm_right:
			arm_left.rotation.x = sin(_walk_cycle) * 0.38
			arm_right.rotation.x = -sin(_walk_cycle) * 0.38
	elif _net_anim == "interact":
		if arm_right:
			arm_right.rotation.x = lerpf(arm_right.rotation.x, -0.95, 12.0 * delta)
	else:
		if body_mesh:
			body_mesh.position.y = lerpf(body_mesh.position.y, 0.72, 10.0 * delta)
		if arm_left and arm_right:
			arm_left.rotation.x = lerpf(arm_left.rotation.x, 0.0, 10.0 * delta)
			arm_right.rotation.x = lerpf(arm_right.rotation.x, 0.0, 10.0 * delta)

func _update_focus() -> void:
	var new_body: Node = null
	var new_id := ""
	var new_prompt := ""
	if ray and ray.is_colliding():
		var col := ray.get_collider()
		if col is Node and col.has_meta("interaction_id"):
			new_body = col
			new_id = str(col.get_meta("interaction_id"))
			new_prompt = str(col.get_meta("action_verb", "INSPECT"))

	if new_body != _focused_body:
		_focused_body = new_body
	if new_id != _focused_id:
		_focused_id = new_id
		local_focus_changed.emit(_focused_id, new_prompt)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_submit_transform_to_host(pos: Vector3, yaw_val: float, pitch_val: float, anim: String) -> void:
	if not multiplayer.is_server():
		return
	# Server validation: ensure sender only updates their own assigned MultiplayerPlayer node
	if multiplayer.get_remote_sender_id() != peer_id:
		return
	var clamped_pos := Vector3(
		clampf(pos.x, -4.65, 4.65),
		clampf(pos.y, -0.2, 2.2),
		clampf(pos.z, -4.65, 4.65)
	)
	var valid_anim := anim if anim in ["idle", "walk", "interact"] else "idle"
	_net_pos = clamped_pos
	_net_yaw = yaw_val
	_net_pitch = clampf(pitch_val, deg_to_rad(-80.0), deg_to_rad(80.0))
	_net_anim = valid_anim
	_rpc_receive_authoritative_transform.rpc(clamped_pos, _net_yaw, _net_pitch, valid_anim)

@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_receive_authoritative_transform(pos: Vector3, yaw_val: float, pitch_val: float, anim: String) -> void:
	if is_local_player:
		return
	_net_pos = pos
	_net_yaw = yaw_val
	_net_pitch = pitch_val
	_net_anim = anim
