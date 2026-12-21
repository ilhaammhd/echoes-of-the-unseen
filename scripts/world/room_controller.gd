class_name RoomController
extends Node3D
## Owns the Room 404 geometry and all world-side presentation effects (phone, door, mirror,
## clock, lights). Contains no game rules: sessions call these methods.
## Pausable: when the tree is paused, the phone stops ringing and the clock stops spinning.

const PHONE_RING_INTERVAL := 2.6

var refs: Dictionary = {}

var _phone_ringing: bool = false
var _phone_ring_timer: float = 0.0
var _clock_backward_mode: bool = false
var _clock_aligned: bool = false
var _door_tween: Tween = null
var _mirror_tween: Tween = null
var _flicker_tween: Tween = null
var _pulse_tween: Tween = null
var _main_light_base: float = 0.78
var _anomaly_light_base: float = 0.32

func _ready() -> void:
	name = "World"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	refs = RoomBuilder.build_room(self)
	apply_shadow_setting()

func get_interactables() -> Dictionary:
	return refs.get("interactables", {})

func get_interactable_position(interaction_id: String) -> Vector3:
	var body: Node3D = get_interactables().get(interaction_id)
	return body.global_position if is_instance_valid(body) else Vector3.INF

func apply_shadow_setting() -> void:
	var ml: OmniLight3D = refs.get("main_light")
	if is_instance_valid(ml):
		ml.shadow_enabled = bool(SettingsManager.get_setting("shadows_enabled", false))

func _process(delta: float) -> void:
	var handset: Node3D = refs.get("handset_pivot")
	if _phone_ringing:
		_phone_ring_timer -= delta
		if is_instance_valid(handset):
			handset.rotation.z = sin(Time.get_ticks_msec() * 0.055) * 0.045 if _phone_ring_timer > 1.4 else 0.0
		if _phone_ring_timer <= 0.0:
			_phone_ring_timer = PHONE_RING_INTERVAL
			var pa: AudioStreamPlayer3D = refs.get("phone_audio")
			if is_instance_valid(pa):
				pa.stream = AudioEngine.get_stream("phone_ring")
				pa.play()
	elif is_instance_valid(handset) and handset.rotation.z != 0.0:
		handset.rotation.z = 0.0

	if _clock_backward_mode and not _clock_aligned:
		var min_p: Node3D = refs.get("minute_pivot")
		var hr_p: Node3D = refs.get("hour_pivot")
		if is_instance_valid(min_p) and is_instance_valid(hr_p):
			min_p.rotate_x(-delta * 1.8)
			hr_p.rotate_x(-delta * 0.15)

func set_phone_ringing(ringing: bool) -> void:
	_phone_ringing = ringing
	_phone_ring_timer = 0.25 if ringing else 0.0
	if not ringing:
		var pa: AudioStreamPlayer3D = refs.get("phone_audio")
		if is_instance_valid(pa) and pa.playing:
			pa.stop()

func is_phone_ringing() -> bool:
	return _phone_ringing

func set_door_open(is_open: bool) -> void:
	var pivot: Node3D = refs.get("door_pivot")
	var body: StaticBody3D = refs.get("door_body")
	if is_instance_valid(body):
		var col := body.get_node_or_null("CollisionShape3D")
		if col:
			col.set_deferred("disabled", is_open)
	if is_instance_valid(pivot):
		if _door_tween and _door_tween.is_valid():
			_door_tween.kill()
		_door_tween = create_tween()
		var target_y := deg_to_rad(-84.0) if is_open else 0.0
		_door_tween.tween_property(pivot, "rotation:y", target_y, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _shader_float(sm: ShaderMaterial, param: String, fallback: float) -> float:
	var val: Variant = sm.get_shader_parameter(param)
	return float(val) if typeof(val) in [TYPE_FLOAT, TYPE_INT] else fallback

func set_mirror_state(distortion: float, silhouette: float, fracture: float) -> void:
	var sm: ShaderMaterial = refs.get("mirror_material")
	if not is_instance_valid(sm):
		return
	if _mirror_tween and _mirror_tween.is_valid():
		_mirror_tween.kill()
	var cur_d := _shader_float(sm, "distortion_level", 0.08)
	var cur_s := _shader_float(sm, "silhouette_alpha", 0.0)
	var cur_f := _shader_float(sm, "fracture_amount", 0.0)
	_mirror_tween = create_tween().set_parallel(true)
	_mirror_tween.tween_method(func(v: float) -> void: sm.set_shader_parameter("distortion_level", v), cur_d, distortion, 0.6)
	_mirror_tween.tween_method(func(v: float) -> void: sm.set_shader_parameter("silhouette_alpha", v), cur_s, silhouette, 0.6)
	_mirror_tween.tween_method(func(v: float) -> void: sm.set_shader_parameter("fracture_amount", v), cur_f, fracture, 0.6)

func set_clock_aligned(aligned: bool) -> void:
	_clock_aligned = aligned
	if aligned:
		var hr_p: Node3D = refs.get("hour_pivot")
		var min_p: Node3D = refs.get("minute_pivot")
		if is_instance_valid(hr_p) and is_instance_valid(min_p):
			hr_p.rotation.x = deg_to_rad(98.5)
			min_p.rotation.x = deg_to_rad(102.0)

func trigger_light_flicker() -> void:
	var ml: OmniLight3D = refs.get("main_light")
	if not is_instance_valid(ml):
		return
	if _flicker_tween and _flicker_tween.is_valid():
		_flicker_tween.kill()
	var base := _main_light_base
	_flicker_tween = create_tween()
	if bool(SettingsManager.get_setting("flash_safe_mode", false)):
		_flicker_tween.tween_property(ml, "light_energy", base * 0.55, 0.4)
		_flicker_tween.tween_property(ml, "light_energy", base, 0.5)
		return
	_flicker_tween.tween_property(ml, "light_energy", base * 0.15, 0.06)
	_flicker_tween.tween_property(ml, "light_energy", base * 1.05, 0.08)
	_flicker_tween.tween_property(ml, "light_energy", base * 0.28, 0.05)
	_flicker_tween.tween_property(ml, "light_energy", base, 0.14)

func pulse_anomaly_light() -> void:
	var al: OmniLight3D = refs.get("anomaly_light")
	if not is_instance_valid(al):
		return
	if _pulse_tween and _pulse_tween.is_valid():
		_pulse_tween.kill()
	var base := _anomaly_light_base
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(al, "light_energy", maxf(base, 0.3) * 2.6, 0.28)
	_pulse_tween.tween_property(al, "light_energy", base, 0.75)

func apply_loop_environment(loop_idx: int) -> void:
	var ml: OmniLight3D = refs.get("main_light")
	var al: OmniLight3D = refs.get("anomaly_light")
	_clock_backward_mode = loop_idx >= 3
	var color := Color(0.55, 0.50, 0.58)
	match loop_idx:
		1:
			color = Color(0.78, 0.72, 0.58)
			_main_light_base = 0.78
			_anomaly_light_base = 0.28
		2:
			color = Color(0.68, 0.68, 0.62)
			_main_light_base = 0.66
			_anomaly_light_base = 0.48
		3:
			color = Color(0.58, 0.62, 0.68)
			_main_light_base = 0.55
			_anomaly_light_base = 0.72
		_:
			_main_light_base = 0.50
			_anomaly_light_base = 0.92
	if is_instance_valid(ml):
		ml.light_color = color
		ml.light_energy = _main_light_base
	if is_instance_valid(al):
		al.light_energy = _anomaly_light_base

func light_threshold_for_ending(is_good_ending: bool) -> void:
	var tl: OmniLight3D = refs.get("threshold_light")
	if not is_instance_valid(tl):
		return
	tl.visible = true
	tl.light_color = Color(1.0, 0.95, 0.84) if is_good_ending else Color(0.85, 0.12, 0.10)
	create_tween().tween_property(tl, "light_energy", 2.6, 0.8)

func reset_for_multiplayer_round() -> void:
	set_door_open(false)
	set_phone_ringing(false)
	set_mirror_state(0.08, 0.0, 0.0)
