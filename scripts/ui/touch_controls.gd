class_name TouchControls
extends Control

signal move_vector_changed(vec: Vector2)
signal look_dragged(delta: Vector2)
signal interact_pressed
signal pause_pressed
signal multiplayer_drawer_pressed

var interact_btn: Button
var pause_btn: Button
var mp_btn: Button

var _base_radius: float = 68.0
var _knob_radius: float = 28.0
var _joy_center := Vector2(130, 560)
var _joy_knob := Vector2(130, 560)
var _joy_touch_idx: int = -1
var _look_touch_idx: int = -1
var _mouse_joy_active: bool = false
var _mouse_look_active: bool = false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS

	pause_btn = Button.new()
	pause_btn.text = "MENU"
	pause_btn.custom_minimum_size = Vector2(96, 48)
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.position = Vector2(-116, 18)
	UITheme.style_button(pause_btn, false, 48.0)
	pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	add_child(pause_btn)

	mp_btn = Button.new()
	mp_btn.text = "ROLE & VOTE"
	mp_btn.custom_minimum_size = Vector2(136, 48)
	mp_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mp_btn.position = Vector2(-264, 18)
	mp_btn.visible = false
	UITheme.style_button(mp_btn, true, 48.0)
	mp_btn.pressed.connect(func() -> void: multiplayer_drawer_pressed.emit())
	add_child(mp_btn)

	interact_btn = Button.new()
	interact_btn.text = "INTERACT"
	interact_btn.custom_minimum_size = Vector2(210, 64)
	interact_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	interact_btn.position = Vector2(-236, -104)
	interact_btn.disabled = true
	UITheme.style_button(interact_btn, true, 64.0)
	interact_btn.pressed.connect(func() -> void: interact_pressed.emit())
	add_child(interact_btn)

	resized.connect(_reposition_joystick)
	_reposition_joystick()
	refresh_visibility()
	SettingsManager.settings_changed.connect(func(_cat: String) -> void:
		_reposition_joystick()
		refresh_visibility()
	)

func set_multiplayer_enabled(enabled: bool) -> void:
	if mp_btn:
		mp_btn.visible = enabled

func update_interact_prompt(interaction_id: String, verb_text: String) -> void:
	if not interact_btn:
		return
	var has_target := not interaction_id.is_empty()
	interact_btn.disabled = not has_target
	interact_btn.text = verb_text if has_target else "LOOK TO INTERACT"
	interact_btn.modulate.a = 1.0 if has_target else 0.55

func refresh_visibility() -> void:
	visible = SettingsManager.should_show_touch_controls()
	if not visible:
		_reset_joystick()

func _reposition_joystick() -> void:
	var sc := clampf(float(SettingsManager.get_setting("joystick_scale", 1.0)), 0.75, 1.4)
	_base_radius = 68.0 * sc
	_knob_radius = 28.0 * sc
	var vp_size := size if size.y > 100.0 else Vector2(1280, 720)
	_joy_center = Vector2(44.0 + _base_radius, vp_size.y - 44.0 - _base_radius)
	if _joy_touch_idx == -1 and not _mouse_joy_active:
		_joy_knob = _joy_center
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	var half_x := (size.x if size.x > 0 else 1280.0) * 0.45

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if st.position.x <= half_x and _joy_touch_idx == -1:
				_joy_touch_idx = st.index
				_update_knob(st.position)
				accept_event()
			elif st.position.x > half_x and _look_touch_idx == -1:
				_look_touch_idx = st.index
				accept_event()
		else:
			if st.index == _joy_touch_idx:
				_reset_joystick()
				accept_event()
			elif st.index == _look_touch_idx:
				_look_touch_idx = -1
				accept_event()

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _joy_touch_idx:
			_update_knob(sd.position)
			accept_event()
		elif sd.index == _look_touch_idx:
			look_dragged.emit(sd.relative)
			accept_event()

	# Allow desktop mouse simulation when TouchMode.ALWAYS_ON is active and mouse is visible
	elif event is InputEventMouseButton and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if mb.position.distance_to(_joy_center) <= _base_radius * 1.45:
					_mouse_joy_active = true
					_update_knob(mb.position)
					accept_event()
				elif mb.position.x > half_x:
					_mouse_look_active = true
					accept_event()
			else:
				if _mouse_joy_active:
					_mouse_joy_active = false
					_reset_joystick()
					accept_event()
				if _mouse_look_active:
					_mouse_look_active = false
					accept_event()

	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		var mm := event as InputEventMouseMotion
		if _mouse_joy_active:
			_update_knob(mm.position)
			accept_event()
		elif _mouse_look_active:
			look_dragged.emit(mm.relative)
			accept_event()

func _update_knob(pos: Vector2) -> void:
	var offset := pos - _joy_center
	var clamped := offset.limit_length(_base_radius)
	_joy_knob = _joy_center + clamped
	var norm := clamped / maxf(_base_radius, 1.0)
	if norm.length() < 0.14:
		norm = Vector2.ZERO
	move_vector_changed.emit(norm)
	queue_redraw()

func _reset_joystick() -> void:
	_joy_touch_idx = -1
	_joy_knob = _joy_center
	move_vector_changed.emit(Vector2.ZERO)
	queue_redraw()

func _draw() -> void:
	if not visible:
		return
	draw_circle(_joy_center, _base_radius, Color(0.06, 0.07, 0.09, 0.52))
	draw_arc(_joy_center, _base_radius, 0.0, TAU, 48, Color(0.82, 0.64, 0.32, 0.65), 2.2)
	draw_circle(_joy_knob, _knob_radius, Color(0.85, 0.68, 0.36, 0.85))
