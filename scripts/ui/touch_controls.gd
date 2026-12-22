class_name TouchControls
extends Control
## Multi-touch mobile overlay (left-half virtual joystick, right-half look drag,
## anchored INTERACT / MENU / ROLE & VOTE buttons).
## Uses _input() for InputEventScreenTouch and InputEventScreenDrag (Godot 4 does not
## dispatch screen touch events to _gui_input()).

signal move_vector_changed(vec: Vector2)
signal look_dragged(delta: Vector2)
signal world_tapped(position: Vector2)
signal interact_pressed
signal pause_pressed
signal multiplayer_drawer_pressed
signal camera_toggle_pressed

var interact_btn: Button
var pause_btn: Button
var mp_btn: Button
var cam_btn: Button
var input_blocked: bool = false
var _extra_buttons: Array[Control] = []

var _base_radius: float = 72.0
var _knob_radius: float = 30.0
var _joy_home := Vector2(140, 560)
var _joy_center := Vector2(140, 560)
var _joy_knob := Vector2(140, 560)
var _joy_touch_idx: int = -1
var _look_touch_idx: int = -1
var _tap_start := Vector2.ZERO
var _tap_time := 0
var _drag_distance := 0.0
var _mouse_joy_active: bool = false
var _mouse_look_active: bool = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	pause_btn = Button.new()
	pause_btn.text = "MENU"
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pause_btn.offset_left = -124.0
	pause_btn.offset_right = -20.0
	pause_btn.offset_top = 18.0
	pause_btn.offset_bottom = 66.0
	UITheme.style_button(pause_btn, false, 48.0)
	pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	add_child(pause_btn)

	mp_btn = Button.new()
	mp_btn.text = "ROLE & VOTE"
	mp_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mp_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	mp_btn.offset_left = -284.0
	mp_btn.offset_right = -136.0
	mp_btn.offset_top = 18.0
	mp_btn.offset_bottom = 66.0
	mp_btn.visible = false
	UITheme.style_button(mp_btn, true, 48.0)
	mp_btn.pressed.connect(func() -> void: multiplayer_drawer_pressed.emit())
	add_child(mp_btn)

	cam_btn = Button.new()
	cam_btn.text = "CAM: 1ST"
	cam_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	cam_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	cam_btn.offset_left = -260.0
	cam_btn.offset_right = -136.0
	cam_btn.offset_top = 18.0
	cam_btn.offset_bottom = 66.0
	UITheme.style_button(cam_btn, false, 48.0)
	cam_btn.pressed.connect(func() -> void: camera_toggle_pressed.emit())
	add_child(cam_btn)

	interact_btn = Button.new()
	interact_btn.text = "LOOK AT OBJECT"
	interact_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	interact_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	interact_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	interact_btn.offset_left = -260.0
	interact_btn.offset_right = -24.0
	interact_btn.offset_top = -104.0
	interact_btn.offset_bottom = -32.0
	interact_btn.disabled = true
	UITheme.style_button(interact_btn, true, 72.0)
	interact_btn.pressed.connect(func() -> void: interact_pressed.emit())
	add_child(interact_btn)

	resized.connect(_reposition_joystick)
	_reposition_joystick()
	refresh_visibility()
	SettingsManager.settings_changed.connect(_on_settings_changed)

func _exit_tree() -> void:
	if SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.disconnect(_on_settings_changed)

func _on_settings_changed(_cat: String) -> void:
	_reposition_joystick()
	refresh_visibility()

func set_multiplayer_enabled(enabled: bool) -> void:
	if mp_btn:
		mp_btn.text = "ROLE & VOTE"
		mp_btn.visible = enabled
	_layout_cam_button()

func set_drawer_button(label_text: String, enabled: bool) -> void:
	if mp_btn:
		mp_btn.text = label_text
		mp_btn.visible = enabled
	_layout_cam_button()

func set_camera_mode_label(mode_label: String) -> void:
	if cam_btn:
		cam_btn.text = "CAM: %s" % mode_label

func _layout_cam_button() -> void:
	if not cam_btn:
		return
	if mp_btn and mp_btn.visible:
		cam_btn.offset_left = -418.0
		cam_btn.offset_right = -296.0
	else:
		cam_btn.offset_left = -258.0
		cam_btn.offset_right = -136.0

func set_input_blocked(blocked: bool) -> void:
	input_blocked = blocked
	if blocked:
		_reset_joystick()
		_look_touch_idx = -1
		_mouse_joy_active = false
		_mouse_look_active = false

func update_interact_prompt(interaction_id: String, verb_text: String) -> void:
	if not interact_btn:
		return
	var has_target := not interaction_id.is_empty()
	interact_btn.disabled = not has_target
	interact_btn.text = verb_text if has_target else "LOOK AT OBJECT"
	interact_btn.modulate.a = 1.0 if has_target else 0.55

func refresh_visibility() -> void:
	visible = SettingsManager.should_show_touch_controls()
	if not visible:
		_reset_joystick()

func _reposition_joystick() -> void:
	var sc := clampf(float(SettingsManager.get_setting("joystick_scale", 1.0)), 0.75, 1.4)
	_base_radius = 72.0 * sc
	_knob_radius = 30.0 * sc
	var vp_size := get_viewport_rect().size
	if vp_size.y < 100.0:
		vp_size = Vector2(1280, 720)
	_joy_home = Vector2(56.0 + _base_radius, vp_size.y - 48.0 - _base_radius)
	if _joy_touch_idx == -1 and not _mouse_joy_active:
		_joy_center = _joy_home
		_joy_knob = _joy_home
	queue_redraw()

func register_extra_button(btn: Control) -> void:
	if is_instance_valid(btn) and not _extra_buttons.has(btn):
		_extra_buttons.append(btn)

func _is_point_on_button(pos: Vector2) -> bool:
	for btn in [pause_btn, mp_btn, cam_btn, interact_btn]:
		if is_instance_valid(btn) and btn.visible and btn.get_global_rect().grow(12.0).has_point(pos):
			return true
	for eb in _extra_buttons:
		if is_instance_valid(eb) and eb.is_visible_in_tree() and eb.get_global_rect().grow(16.0).has_point(pos):
			return true
	return false

func _input(event: InputEvent) -> void:
	if not visible or input_blocked:
		return
	var vp_size := get_viewport_rect().size
	var half_x := (vp_size.x if vp_size.x > 0.0 else 1280.0) * 0.45

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _is_point_on_button(st.position):
				return
			if st.position.x <= half_x and _joy_touch_idx == -1:
				_joy_touch_idx = st.index
				# Anchor joystick dynamically where the thumb lands for effortless movement
				_joy_center = Vector2(
					clampf(st.position.x, _base_radius + 16.0, half_x - 20.0),
					clampf(st.position.y, _base_radius + 80.0, vp_size.y - _base_radius - 16.0)
				)
				_update_knob(st.position)
				get_viewport().set_input_as_handled()
			elif st.position.x > half_x and _look_touch_idx == -1:
				_look_touch_idx = st.index
				_tap_start = st.position
				_tap_time = Time.get_ticks_msec()
				_drag_distance = 0.0
				get_viewport().set_input_as_handled()
		else:
			if st.index == _joy_touch_idx:
				_reset_joystick()
				get_viewport().set_input_as_handled()
			elif st.index == _look_touch_idx:
				_look_touch_idx = -1
				if not st.canceled and _drag_distance < 18.0 and st.position.distance_to(_tap_start) < 18.0 and Time.get_ticks_msec() - _tap_time < 400 and not _is_point_on_button(st.position):
					world_tapped.emit(st.position)
				get_viewport().set_input_as_handled()

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _joy_touch_idx:
			_update_knob(sd.position)
			get_viewport().set_input_as_handled()
		elif sd.index == _look_touch_idx:
			_drag_distance += sd.relative.length()
			look_dragged.emit(sd.relative)
			get_viewport().set_input_as_handled()

	# Desktop mouse fallback only when not running on a real touchscreen mobile OS
	elif not SettingsManager.is_mobile_platform() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					if _is_point_on_button(mb.position):
						return
					if mb.position.x <= half_x:
						_mouse_joy_active = true
						_joy_center = _joy_home
						_update_knob(mb.position)
					else:
						_mouse_look_active = true
				else:
					if _mouse_joy_active:
						_mouse_joy_active = false
						_reset_joystick()
					_mouse_look_active = false
		elif event is InputEventMouseMotion:
			var mm := event as InputEventMouseMotion
			if _mouse_joy_active:
				_update_knob(mm.position)
			elif _mouse_look_active:
				look_dragged.emit(mm.relative)

func _update_knob(pos: Vector2) -> void:
	var offset := pos - _joy_center
	var clamped := offset.limit_length(_base_radius)
	_joy_knob = _joy_center + clamped
	var norm := clamped / maxf(_base_radius, 1.0)
	if norm.length() < 0.12:
		norm = Vector2.ZERO
	move_vector_changed.emit(norm)
	queue_redraw()

func _reset_joystick() -> void:
	_joy_touch_idx = -1
	_joy_center = _joy_home
	_joy_knob = _joy_home
	move_vector_changed.emit(Vector2.ZERO)
	queue_redraw()

func _draw() -> void:
	if not visible:
		return
	# Outer translucent pad + double hairline rim + cardinal directional notches
	draw_circle(_joy_center, _base_radius, Color(0.03, 0.035, 0.045, 0.56))
	draw_arc(_joy_center, _base_radius, 0.0, TAU, 48, Color(0.86, 0.88, 0.92, 0.42), 2.0)
	draw_arc(_joy_center, _base_radius * 0.62, 0.0, TAU, 36, Color(0.86, 0.88, 0.92, 0.14), 1.0)
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var p1: Vector2 = _joy_center + dir * (_base_radius - 10.0)
		var p2: Vector2 = _joy_center + dir * (_base_radius - 3.0)
		draw_line(p1, p2, Color(0.92, 0.92, 0.95, 0.35), 2.0)
	# Tactile inner thumb puck with crimson accent rim
	draw_circle(_joy_knob, _knob_radius + 3.0, Color(0.0, 0.0, 0.0, 0.35))
	draw_circle(_joy_knob, _knob_radius, Color(0.16, 0.045, 0.055, 0.92))
	draw_arc(_joy_knob, _knob_radius, 0.0, TAU, 32, Color(0.94, 0.24, 0.26, 0.92), 2.4)
