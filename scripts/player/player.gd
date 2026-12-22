extends CharacterBody3D
## Offline single-player controller (WASD, mouse look, touch input, E interaction)
## with smooth 3-angle camera switching: First-Person (1ST), Over-the-Shoulder (3RD),
## and High-Angle Detective CCTV (WIDE), using SpringArm3D wall anti-clipping.
## Pausable: stops processing completely while the pause menu is open.

signal interaction_requested(interaction_id: String)
signal focus_changed(interaction_id: String, prompt_text: String)
signal camera_mode_changed(mode_label: String)

enum CameraMode { FIRST_PERSON, THIRD_PERSON, WIDE_ANGLE }
const CAMERA_LABELS: Array[String] = ["1ST", "3RD", "WIDE"]

@export var move_speed: float = 3.3
@export var gravity: float = 18.0

var camera_pivot: Node3D
var camera_arm: SpringArm3D
var camera: Camera3D
var ray: RayCast3D
var visual_root: Node3D
var body_mesh: MeshInstance3D
var head_pivot: Node3D
var arm_left: MeshInstance3D
var arm_right: MeshInstance3D
var camera_mode: int = CameraMode.FIRST_PERSON
var pitch: float = 0.0
var controls_locked: bool = false

var _touch_move := Vector2.ZERO
var _focused_body: Node = null
var _focused_id: String = ""
var _pending_tap := Vector2.INF
var _walk_cycle: float = 0.0

func queue_inspect_tap(screen_position: Vector2) -> void:
	if not controls_locked:
		_pending_tap = screen_position
var _stride_accum: float = 0.0
var _bob_phase: float = 0.0
var _mouse_sens: float = 0.0022
var _touch_sens: float = 0.0042
var _invert_sign: float = 1.0

func _sync_look_settings(_cat: String = "") -> void:
	_mouse_sens = float(SettingsManager.get_setting("mouse_sensitivity", 0.0022))
	_touch_sens = float(SettingsManager.get_setting("touch_look_sensitivity", 0.0042))
	_invert_sign = -1.0 if bool(SettingsManager.get_setting("invert_y", false)) else 1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 1
	collision_mask = 1
	_sync_look_settings()
	if is_instance_valid(SettingsManager) and not SettingsManager.settings_changed.is_connected(_sync_look_settings):
		SettingsManager.settings_changed.connect(_sync_look_settings)

	var capsule := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.72
	capsule.shape = shape
	capsule.position.y = 0.86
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
	camera.current = true
	camera.fov = 74.0
	camera_arm.add_child(camera)

	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -3.6)
	ray.enabled = true
	ray.add_exception(self)
	camera.add_child(ray)

	_build_character_visuals()
	_apply_camera_mode_immediate()

func _build_character_visuals() -> void:
	visual_root = Node3D.new()
	visual_root.name = "VisualBody"
	visual_root.visible = false
	add_child(visual_root)

	var coat_mat := StandardMaterial3D.new()
	coat_mat.albedo_color = Color(0.11, 0.12, 0.15)
	coat_mat.roughness = 0.86

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.42, 0.35, 0.30)
	skin_mat.roughness = 0.78

	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = Color(0.74, 0.18, 0.20)
	accent_mat.emission_enabled = true
	accent_mat.emission = Color(0.45, 0.10, 0.12)

	body_mesh = MeshInstance3D.new()
	var torso := CapsuleMesh.new()
	torso.radius = 0.24
	torso.height = 1.16
	body_mesh.mesh = torso
	body_mesh.position = Vector3(0, 0.72, 0)
	body_mesh.material_override = coat_mat
	body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual_root.add_child(body_mesh)

	var collar := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(0.28, 0.09, 0.24)
	collar.mesh = cbox
	collar.position = Vector3(0, 1.30, 0)
	collar.material_override = accent_mat
	collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual_root.add_child(collar)

	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0, 1.48, 0)
	visual_root.add_child(head_pivot)

	var head_mesh := MeshInstance3D.new()
	var hsphere := SphereMesh.new()
	hsphere.radius = 0.15
	hsphere.height = 0.30
	head_mesh.mesh = hsphere
	head_mesh.material_override = skin_mat
	head_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head_pivot.add_child(head_mesh)

	var hair_mesh := MeshInstance3D.new()
	var hair_s := SphereMesh.new()
	hair_s.radius = 0.158
	hair_s.height = 0.24
	hair_mesh.mesh = hair_s
	hair_mesh.position = Vector3(0, 0.04, 0.02)
	hair_mesh.material_override = coat_mat
	hair_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head_pivot.add_child(hair_mesh)

	var arm_box := BoxMesh.new()
	arm_box.size = Vector3(0.10, 0.54, 0.10)
	arm_left = MeshInstance3D.new()
	arm_left.mesh = arm_box
	arm_left.position = Vector3(-0.30, 0.90, 0)
	arm_left.material_override = coat_mat
	arm_left.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual_root.add_child(arm_left)

	arm_right = MeshInstance3D.new()
	arm_right.mesh = arm_box
	arm_right.position = Vector3(0.30, 0.90, 0)
	arm_right.material_override = coat_mat
	arm_right.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual_root.add_child(arm_right)

func get_camera_mode_label() -> String:
	return CAMERA_LABELS[clampi(camera_mode, 0, CAMERA_LABELS.size() - 1)]

func cycle_camera_mode() -> String:
	return set_camera_mode((camera_mode + 1) % CAMERA_LABELS.size())

func set_camera_mode(mode: int) -> String:
	camera_mode = posmod(mode, CAMERA_LABELS.size())
	if is_instance_valid(visual_root):
		visual_root.visible = (camera_mode != CameraMode.FIRST_PERSON)
	if is_instance_valid(ray):
		ray.target_position = Vector3(0, 0, -_target_ray_len())
	SettingsManager.trigger_haptic(14)
	var lbl := get_camera_mode_label()
	camera_mode_changed.emit(lbl)
	return lbl

func _apply_camera_mode_immediate() -> void:
	if is_instance_valid(visual_root):
		visual_root.visible = (camera_mode != CameraMode.FIRST_PERSON)
	if is_instance_valid(camera_pivot):
		camera_pivot.position = _target_pivot_pos()
	if is_instance_valid(camera_arm):
		camera_arm.spring_length = _target_arm_len()
	if is_instance_valid(camera):
		camera.fov = _target_fov()
	if is_instance_valid(ray):
		ray.target_position = Vector3(0, 0, -_target_ray_len())

func _target_pivot_pos() -> Vector3:
	match camera_mode:
		CameraMode.THIRD_PERSON:
			return Vector3(0.42, 1.62, 0.0)
		CameraMode.WIDE_ANGLE:
			return Vector3(0.0, 1.88, 0.0)
		_:
			return Vector3(0.0, 1.56, 0.0)

func _target_arm_len() -> float:
	match camera_mode:
		CameraMode.THIRD_PERSON:
			return 1.85
		CameraMode.WIDE_ANGLE:
			return 2.55
		_:
			return 0.0

func _target_fov() -> float:
	match camera_mode:
		CameraMode.THIRD_PERSON:
			return 76.0
		CameraMode.WIDE_ANGLE:
			return 84.0
		_:
			return 74.0

func _target_ray_len() -> float:
	match camera_mode:
		CameraMode.THIRD_PERSON:
			return 5.4
		CameraMode.WIDE_ANGLE:
			return 6.5
		_:
			return 3.6

func _exit_tree() -> void:
	if is_instance_valid(SettingsManager) and SettingsManager.settings_changed.is_connected(_sync_look_settings):
		SettingsManager.settings_changed.disconnect(_sync_look_settings)

func set_touch_move_vector(vec: Vector2) -> void:
	_touch_move = vec.limit_length(1.0)

func apply_touch_look(delta_px: Vector2) -> void:
	if controls_locked:
		return
	rotate_y(-delta_px.x * _touch_sens)
	var min_p := deg_to_rad(-65.0) if camera_mode != CameraMode.FIRST_PERSON else deg_to_rad(-80.0)
	var max_p := deg_to_rad(32.0) if camera_mode != CameraMode.FIRST_PERSON else deg_to_rad(80.0)
	pitch = clampf(pitch - delta_px.y * _touch_sens * _invert_sign, min_p, max_p)
	if camera_pivot:
		camera_pivot.rotation.x = pitch

func trigger_interact() -> void:
	if controls_locked or _focused_id.is_empty():
		return
	SettingsManager.trigger_haptic(22)
	interaction_requested.emit(_focused_id)

func reset_view(pos: Vector3, yaw_rad: float = 0.0) -> void:
	global_position = pos
	rotation = Vector3(0.0, yaw_rad, 0.0)
	pitch = 0.0
	velocity = Vector3.ZERO
	if camera_pivot:
		camera_pivot.rotation.x = 0.0

func _unhandled_input(event: InputEvent) -> void:
	if controls_locked:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * _mouse_sens)
		var min_p := deg_to_rad(-65.0) if camera_mode != CameraMode.FIRST_PERSON else deg_to_rad(-80.0)
		var max_p := deg_to_rad(32.0) if camera_mode != CameraMode.FIRST_PERSON else deg_to_rad(80.0)
		pitch = clampf(pitch - event.relative.y * _mouse_sens * _invert_sign, min_p, max_p)
		if camera_pivot:
			camera_pivot.rotation.x = pitch
	elif event.is_action_pressed("interact"):
		trigger_interact()
	elif event.is_action_pressed("camera_toggle"):
		cycle_camera_mode()

func _physics_process(delta: float) -> void:
	if _pending_tap != Vector2.INF:
		var tap := _pending_tap
		_pending_tap = Vector2.INF
		if not controls_locked:
			var origin := camera.project_ray_origin(tap)
			var end := origin + camera.project_ray_normal(tap) * ray.target_position.length()
			var query := PhysicsRayQueryParameters3D.create(origin, end, ray.collision_mask, [get_rid()])
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			var object := hit.get("collider") as Node
			if object and object.has_meta("interaction_id"):
				SettingsManager.trigger_haptic(22)
				interaction_requested.emit(str(object.get_meta("interaction_id")))
	if controls_locked:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var kb_dir := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_backward") - Input.get_action_strength("move_forward")
	)
	var combined := (kb_dir + _touch_move).limit_length(1.0)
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

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var tgt_pos := _target_pivot_pos()
	if is_on_floor() and horiz_speed > 0.35:
		_stride_accum += horiz_speed * delta
		if _stride_accum >= 1.55:
			_stride_accum = 0.0
			AudioEngine.play_footstep()
		if camera_mode == CameraMode.FIRST_PERSON and not bool(SettingsManager.get_setting("reduce_motion", false)):
			_bob_phase += horiz_speed * delta * 4.2
			tgt_pos.y += sin(_bob_phase) * 0.026
		if visual_root and visual_root.visible:
			_walk_cycle += delta * 9.5
			if body_mesh:
				body_mesh.position.y = 0.72 + absf(sin(_walk_cycle)) * 0.025
			if arm_left and arm_right:
				arm_left.rotation.x = sin(_walk_cycle) * 0.36
				arm_right.rotation.x = -sin(_walk_cycle) * 0.36
	else:
		if visual_root and visual_root.visible:
			if body_mesh:
				body_mesh.position.y = lerpf(body_mesh.position.y, 0.72, 10.0 * delta)
			if arm_left and arm_right:
				arm_left.rotation.x = lerpf(arm_left.rotation.x, 0.0, 10.0 * delta)
				arm_right.rotation.x = lerpf(arm_right.rotation.x, 0.0, 10.0 * delta)

	if head_pivot and visual_root and visual_root.visible:
		head_pivot.rotation.x = clampf(pitch * 0.55, -0.42, 0.42)

	var t := clampf(10.0 * delta, 0.0, 1.0)
	if camera_pivot:
		camera_pivot.position = camera_pivot.position.lerp(tgt_pos, t)
		var desired_pitch := pitch if camera_mode != CameraMode.WIDE_ANGLE else clampf(pitch - deg_to_rad(8.0), deg_to_rad(-55.0), deg_to_rad(14.0))
		camera_pivot.rotation.x = lerpf(camera_pivot.rotation.x, desired_pitch, t)
	if camera_arm:
		camera_arm.spring_length = lerpf(camera_arm.spring_length, _target_arm_len(), t)
	if camera:
		camera.fov = lerpf(camera.fov, _target_fov(), t)

	_update_focus()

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
		_set_body_highlight(_focused_body, false)
		_focused_body = new_body
		_set_body_highlight(_focused_body, true)

	if new_id != _focused_id:
		_focused_id = new_id
		focus_changed.emit(_focused_id, new_prompt)

func _set_body_highlight(body: Node, highlighted: bool) -> void:
	if not is_instance_valid(body) or not body.has_meta("base_material"):
		return
	if not bool(SettingsManager.get_setting("interact_highlight", true)):
		return
	var mat: Variant = body.get_meta("base_material")
	if mat is StandardMaterial3D:
		var sm := mat as StandardMaterial3D
		if highlighted:
			var hi := bool(SettingsManager.get_setting("high_contrast_ui", false))
			sm.emission_enabled = true
			sm.emission = Color(0.55, 0.46, 0.22) if hi else Color(0.18, 0.15, 0.09)
		else:
			sm.emission_enabled = false
