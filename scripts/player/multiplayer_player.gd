class_name MultiplayerPlayer
extends CharacterBody3D
## First-person multiplayer character (2-5 players in Room 404).
##
## Synchronization & security:
## - Local owner sends transform updates only after the scene-ready handshake (`local_sync_enabled`).
## - Host validates sender identity, rejects non-finite (NaN/Inf) coordinates and rotations,
##   clamps movement to Room 404 bounds, enforces a max travel speed per interval (preventing
##   instant cross-room teleports), and relays updates only to other scene-ready peers (never
##   echoing back to the sender).

signal local_interaction_requested(interaction_id: String)
signal local_focus_changed(interaction_id: String, prompt_text: String)
signal camera_mode_changed(mode_label: String)

enum CameraMode { FIRST_PERSON, THIRD_PERSON, WIDE_ANGLE }
const CAMERA_LABELS: Array[String] = ["1ST", "3RD", "WIDE"]

@export var move_speed: float = 3.25
@export var gravity: float = 18.0

## Generous slack above `move_speed` to absorb LAN jitter while rejecting cross-room teleports.
const MAX_SERVER_SPEED := 7.5
const MAX_STEP_FLOOR := 0.85

var peer_id: int = 1
var display_name: String = "Sleeper"
var is_local_player: bool = false
var controls_locked: bool = false

var camera_pivot: Node3D
var camera_arm: SpringArm3D
var camera: Camera3D
var ray: RayCast3D
var visual_root: Node3D
var body_mesh: MeshInstance3D
var head_pivot: Node3D
var arm_left: MeshInstance3D
var arm_right: MeshInstance3D
var name_label: Label3D

var camera_mode: int = CameraMode.FIRST_PERSON
var pitch: float = 0.0
var anim_state: String = "idle"

var _touch_move := Vector2.ZERO
var _focused_body: Node = null
var _focused_id: String = ""
var _stride_accum: float = 0.0
var _sync_accum: float = 0.0
var _interact_anim_timer: float = 0.0

# Remote interpolation & server-side anti-teleport tracking
var _net_pos: Vector3 = Vector3.ZERO
var _net_yaw: float = 0.0
var _net_pitch: float = 0.0
var _net_anim: String = "idle"
var _walk_cycle: float = 0.0
var _last_server_update_ms: int = 0

func configure_peer(id: int, p_name: String, spawn_pos: Vector3, spawn_yaw: float) -> void:
	peer_id = id
	name = "Peer_%d" % id
	display_name = p_name
	is_local_player = (NetworkManager.get_local_peer_id() == id)
	_net_pos = spawn_pos
	_net_yaw = spawn_yaw
	_last_server_update_ms = Time.get_ticks_msec()
	if is_inside_tree():
		_apply_spawn_and_mode()

func teleport_to_spawn(spawn_pos: Vector3, spawn_yaw: float) -> void:
	_net_pos = spawn_pos
	_net_yaw = spawn_yaw
	_net_pitch = 0.0
	pitch = 0.0
	velocity = Vector3.ZERO
	global_position = spawn_pos
	rotation = Vector3(0.0, spawn_yaw, 0.0)
	_last_server_update_ms = Time.get_ticks_msec()
	if camera_pivot:
		camera_pivot.rotation.x = 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1

	var capsule := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.30
	shape.height = 1.70
	capsule.shape = shape
	capsule.position.y = 0.85
	add_child(capsule)

	camera_pivot = Node3D.new()
	camera_pivot.name = "CameraPivot"
	camera_pivot.position = Vector3(0.0, 1.56, 0.0)
	add_child(camera_pivot)

	camera_arm = SpringArm3D.new()
	camera_arm.name = "CameraArm"
	camera_arm.collision_mask = 1
	camera_arm.spring_length = 0.0
	camera_arm.margin = 0.12
	var arm_shape := SphereShape3D.new()
	arm_shape.radius = 0.14
	camera_arm.shape = arm_shape
	camera_arm.add_excluded_object(get_rid())
	camera_pivot.add_child(camera_arm)

	camera = Camera3D.new()
	camera.position = Vector3.ZERO
	camera.fov = 74.0
	camera_arm.add_child(camera)

	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -3.2)
	ray.collision_mask = 1
	ray.add_exception(self)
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
		name_label.visible = not is_local_player
	if camera and ray and visual_root:
		camera.current = is_local_player
		ray.enabled = is_local_player
		visual_root.visible = (not is_local_player) or (camera_mode != CameraMode.FIRST_PERSON)

func get_camera_mode_label() -> String:
	return CAMERA_LABELS[clampi(camera_mode, 0, CAMERA_LABELS.size() - 1)]

func cycle_camera_mode() -> String:
	if not is_local_player:
		return get_camera_mode_label()
	return set_camera_mode((camera_mode + 1) % CAMERA_LABELS.size())

func set_camera_mode(mode: int) -> String:
	camera_mode = posmod(mode, CAMERA_LABELS.size())
	if is_instance_valid(visual_root) and is_local_player:
		visual_root.visible = (camera_mode != CameraMode.FIRST_PERSON)
	if is_instance_valid(ray):
		var rlen := 5.0 if camera_mode == CameraMode.THIRD_PERSON else (6.0 if camera_mode == CameraMode.WIDE_ANGLE else 3.2)
		ray.target_position = Vector3(0, 0, -rlen)
	SettingsManager.trigger_haptic(14)
	var lbl := get_camera_mode_label()
	camera_mode_changed.emit(lbl)
	return lbl

func set_touch_move_vector(vec: Vector2) -> void:
	if is_local_player:
		_touch_move = vec.limit_length(1.0)

func apply_touch_look(delta_px: Vector2) -> void:
	if not is_local_player or controls_locked:
		return
	var sens := float(SettingsManager.get_setting("touch_look_sensitivity", 0.0042))
	var inv := -1.0 if bool(SettingsManager.get_setting("invert_y", false)) else 1.0
	rotate_y(-delta_px.x * sens)
	var min_p := deg_to_rad(-65.0) if camera_mode != CameraMode.FIRST_PERSON else deg_to_rad(-80.0)
	var max_p := deg_to_rad(32.0) if camera_mode != CameraMode.FIRST_PERSON else deg_to_rad(80.0)
	pitch = clampf(pitch - delta_px.y * sens * inv, min_p, max_p)
	if camera_pivot:
		camera_pivot.rotation.x = pitch

func trigger_interact() -> void:
	if not is_local_player or controls_locked or _focused_id.is_empty():
		return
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
		var min_p := deg_to_rad(-65.0) if camera_mode != CameraMode.FIRST_PERSON else deg_to_rad(-80.0)
		var max_p := deg_to_rad(32.0) if camera_mode != CameraMode.FIRST_PERSON else deg_to_rad(80.0)
		pitch = clampf(pitch - event.relative.y * sens * inv, min_p, max_p)
		if camera_pivot:
			camera_pivot.rotation.x = pitch
	elif event.is_action_pressed("interact"):
		trigger_interact()
	elif event.is_action_pressed("camera_toggle"):
		cycle_camera_mode()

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

	var t := clampf(10.0 * delta, 0.0, 1.0)
	var tgt_pos := Vector3(0.42, 1.62, 0.0) if camera_mode == CameraMode.THIRD_PERSON else (Vector3(0.0, 1.88, 0.0) if camera_mode == CameraMode.WIDE_ANGLE else Vector3(0.0, 1.56, 0.0))
	var tgt_len := 1.85 if camera_mode == CameraMode.THIRD_PERSON else (2.55 if camera_mode == CameraMode.WIDE_ANGLE else 0.0)
	var tgt_fov := 76.0 if camera_mode == CameraMode.THIRD_PERSON else (84.0 if camera_mode == CameraMode.WIDE_ANGLE else 74.0)
	if camera_pivot:
		camera_pivot.position = camera_pivot.position.lerp(tgt_pos, t)
		var desired_pitch := pitch if camera_mode != CameraMode.WIDE_ANGLE else clampf(pitch - deg_to_rad(8.0), deg_to_rad(-55.0), deg_to_rad(14.0))
		camera_pivot.rotation.x = lerpf(camera_pivot.rotation.x, desired_pitch, t)
	if camera_arm:
		camera_arm.spring_length = lerpf(camera_arm.spring_length, tgt_len, t)
	if camera:
		camera.fov = lerpf(camera.fov, tgt_fov, t)

	_sync_accum += delta
	if _sync_accum >= 0.05 and NetworkManager.has_active_connection() and LobbyManager.local_sync_enabled:
		_sync_accum = 0.0
		if multiplayer.is_server():
			NetBroadcast.to_scene_ready(self, &"_rpc_receive_authoritative_transform", [global_position, rotation.y, pitch, anim_state], false, 1)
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

static func _is_finite_vec3(v: Vector3) -> bool:
	return is_finite(v.x) and is_finite(v.y) and is_finite(v.z)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_submit_transform_to_host(pos: Vector3, yaw_val: float, pitch_val: float, anim: String) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != peer_id:
		return
	if not _is_finite_vec3(pos) or not is_finite(yaw_val) or not is_finite(pitch_val):
		return

	var bounded := Vector3(clampf(pos.x, -4.65, 4.65), clampf(pos.y, -0.2, 2.2), clampf(pos.z, -4.65, 4.65))
	# Enforce speed cap against last accepted server position so clients cannot teleport.
	var now_ms := Time.get_ticks_msec()
	var dt := clampf(float(now_ms - _last_server_update_ms) / 1000.0, 0.02, 1.5)
	_last_server_update_ms = now_ms
	var max_step := maxf(MAX_STEP_FLOOR, MAX_SERVER_SPEED * dt)
	var delta_vec := bounded - _net_pos
	if delta_vec.length() > max_step:
		bounded = _net_pos + delta_vec.normalized() * max_step

	var valid_anim := anim if anim in ["idle", "walk", "interact"] else "idle"
	_net_pos = bounded
	_net_yaw = wrapf(yaw_val, -PI, PI)
	_net_pitch = clampf(pitch_val, deg_to_rad(-80.0), deg_to_rad(80.0))
	_net_anim = valid_anim

	# Relay only to OTHER scene-ready peers (never echo back to the sender).
	NetBroadcast.to_scene_ready(self, &"_rpc_receive_authoritative_transform", [bounded, _net_yaw, _net_pitch, valid_anim], false, peer_id)

@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_receive_authoritative_transform(pos: Vector3, yaw_val: float, pitch_val: float, anim: String) -> void:
	if is_local_player or not _is_finite_vec3(pos) or not is_finite(yaw_val) or not is_finite(pitch_val):
		return
	_net_pos = pos
	_net_yaw = yaw_val
	_net_pitch = pitch_val
	_net_anim = anim
