extends CharacterBody3D
## Offline single-player first-person controller (WASD, mouse look, touch input, E interaction).
## Pausable: stops processing completely while the pause menu is open.

signal interaction_requested(interaction_id: String)
signal focus_changed(interaction_id: String, prompt_text: String)

@export var move_speed: float = 3.3
@export var gravity: float = 18.0

var camera: Camera3D
var ray: RayCast3D
var pitch: float = 0.0
var controls_locked: bool = false

var _touch_move := Vector2.ZERO
var _focused_body: Node = null
var _focused_id: String = ""
var _pending_tap := Vector2.INF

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

func _exit_tree() -> void:
	if is_instance_valid(SettingsManager) and SettingsManager.settings_changed.is_connected(_sync_look_settings):
		SettingsManager.settings_changed.disconnect(_sync_look_settings)

	var capsule := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.72
	capsule.shape = shape
	capsule.position.y = 0.86
	add_child(capsule)

	camera = Camera3D.new()
	camera.position = Vector3(0, 1.56, 0)
	camera.current = true
	camera.fov = 74.0
	add_child(camera)

	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -3.6)
	ray.enabled = true
	camera.add_child(ray)

func set_touch_move_vector(vec: Vector2) -> void:
	_touch_move = vec.limit_length(1.0)

func apply_touch_look(delta_px: Vector2) -> void:
	if controls_locked:
		return
	rotate_y(-delta_px.x * _touch_sens)
	pitch = clampf(pitch - delta_px.y * _touch_sens * _invert_sign, deg_to_rad(-80.0), deg_to_rad(80.0))
	if camera:
		camera.rotation.x = pitch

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
	if camera:
		camera.rotation.x = 0.0

func _unhandled_input(event: InputEvent) -> void:
	if controls_locked:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * _mouse_sens)
		pitch = clampf(pitch - event.relative.y * _mouse_sens * _invert_sign, deg_to_rad(-80.0), deg_to_rad(80.0))
		camera.rotation.x = pitch
	elif event.is_action_pressed("interact"):
		trigger_interact()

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
	if is_on_floor() and horiz_speed > 0.35:
		_stride_accum += horiz_speed * delta
		if _stride_accum >= 1.55:
			_stride_accum = 0.0
			AudioEngine.play_footstep()
		if not bool(SettingsManager.get_setting("reduce_motion", false)):
			_bob_phase += horiz_speed * delta * 4.2
			camera.position.y = 1.56 + sin(_bob_phase) * 0.026
		else:
			camera.position.y = 1.56
	else:
		camera.position.y = lerpf(camera.position.y, 1.56, 10.0 * delta)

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
