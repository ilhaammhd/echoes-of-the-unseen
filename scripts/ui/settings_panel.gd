class_name SettingsPanel
extends PanelContainer

signal closed

var _tabs: TabContainer
var _seed_edit: LineEdit

func _ready() -> void:
	custom_minimum_size = Vector2(760, 500)
	_rebuild_style()

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	add_child(outer)

	var header := HBoxContainer.new()
	outer.add_child(header)
	var title := Label.new()
	title.text = "SETTINGS, MOBILE PROFILE & ACCESSIBILITY"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UITheme.COL_ACCENT)
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	UITheme.style_button(close_btn, false, 40.0)
	close_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -6.0)
		closed.emit()
	)
	header.add_child(close_btn)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(_tabs)

	_build_controls_tab()
	_build_graphics_tab()
	_build_audio_tab()
	_build_accessibility_tab()

func _rebuild_style() -> void:
	var hi := bool(SettingsManager.get_setting("high_contrast_ui", false))
	add_theme_stylebox_override("panel", UITheme.make_panel_style(hi))

func _make_tab_vbox(tab_title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = tab_title
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 12)
	scroll.add_child(vb)
	return vb

func _build_controls_tab() -> void:
	var vb := _make_tab_vbox("Controls & Touch")

	var touch_opt := OptionButton.new()
	touch_opt.add_item("Auto (Detect Android / Touchscreen)", 0)
	touch_opt.add_item("Always Show Virtual Joystick & Buttons", 1)
	touch_opt.add_item("Hidden (Keyboard & Mouse Only)", 2)
	touch_opt.selected = int(SettingsManager.get_setting("touch_mode", 0))
	touch_opt.item_selected.connect(func(idx: int) -> void:
		SettingsManager.set_setting("touch_mode", idx, "controls")
	)
	_add_labeled_row(vb, "On-Screen Touch Controls", touch_opt)

	_add_slider_row(vb, "Touch Look Sensitivity", 0.0015, 0.0090, 0.0003,
		float(SettingsManager.get_setting("touch_look_sensitivity", 0.0042)),
		func(val: float) -> void: SettingsManager.set_setting("touch_look_sensitivity", val, "controls")
	)
	_add_slider_row(vb, "Desktop Mouse Sensitivity", 0.0008, 0.0055, 0.0002,
		float(SettingsManager.get_setting("mouse_sensitivity", 0.0022)),
		func(val: float) -> void: SettingsManager.set_setting("mouse_sensitivity", val, "controls")
	)
	_add_slider_row(vb, "Virtual Joystick Scale", 0.75, 1.35, 0.05,
		float(SettingsManager.get_setting("joystick_scale", 1.0)),
		func(val: float) -> void: SettingsManager.set_setting("joystick_scale", val, "controls")
	)
	_add_toggle_row(vb, "Invert Vertical Look (Y-Axis)", bool(SettingsManager.get_setting("invert_y", false)),
		func(on: bool) -> void: SettingsManager.set_setting("invert_y", on, "controls")
	)
	_add_toggle_row(vb, "Mobile Haptic Vibration Feedback", bool(SettingsManager.get_setting("haptics_enabled", true)),
		func(on: bool) -> void: SettingsManager.set_setting("haptics_enabled", on, "controls")
	)

func _build_graphics_tab() -> void:
	var vb := _make_tab_vbox("Mobile & Graphics")

	var preset_opt := OptionButton.new()
	preset_opt.add_item("Low — Android Battery Saver (70% Scale, 30 FPS)", 0)
	preset_opt.add_item("Balanced — Mobile Default (88% Scale, 60 FPS)", 1)
	preset_opt.add_item("High — Desktop / Flagship (100% Scale, Shadows, 60 FPS)", 2)
	preset_opt.selected = int(SettingsManager.get_setting("quality_preset", 1))
	preset_opt.item_selected.connect(func(idx: int) -> void:
		SettingsManager.apply_preset(idx)
	)
	_add_labeled_row(vb, "Performance Profile", preset_opt)

	_add_slider_row(vb, "3D Render Resolution Scale", 0.55, 1.0, 0.05,
		float(SettingsManager.get_setting("resolution_scale", 0.9)),
		func(val: float) -> void: SettingsManager.set_setting("resolution_scale", val, "graphics")
	)
	_add_toggle_row(vb, "Dynamic OmniLight Shadows", bool(SettingsManager.get_setting("shadows_enabled", false)),
		func(on: bool) -> void: SettingsManager.set_setting("shadows_enabled", on, "graphics")
	)
	_add_toggle_row(vb, "Show Performance FPS Overlay", bool(SettingsManager.get_setting("show_fps", false)),
		func(on: bool) -> void: SettingsManager.set_setting("show_fps", on, "graphics")
	)

func _build_audio_tab() -> void:
	var vb := _make_tab_vbox("Audio")
	_add_toggle_row(vb, "Mute All Audio", bool(SettingsManager.get_setting("mute_all", false)),
		func(on: bool) -> void: SettingsManager.set_setting("mute_all", on, "audio")
	)
	_add_slider_row(vb, "Master Volume", 0.0, 1.0, 0.05,
		float(SettingsManager.get_setting("master_volume", 0.85)),
		func(val: float) -> void: SettingsManager.set_setting("master_volume", val, "audio")
	)
	_add_slider_row(vb, "Music Soundtrack Volume (The Forgotten Echo)", 0.0, 1.0, 0.05,
		float(SettingsManager.get_setting("music_volume", 0.72)),
		func(val: float) -> void: SettingsManager.set_setting("music_volume", val, "audio")
	)
	_add_slider_row(vb, "Room Ambience & Tension Volume", 0.0, 1.0, 0.05,
		float(SettingsManager.get_setting("ambience_volume", 0.80)),
		func(val: float) -> void: SettingsManager.set_setting("ambience_volume", val, "audio")
	)
	_add_slider_row(vb, "Sound Effects Volume", 0.0, 1.0, 0.05,
		float(SettingsManager.get_setting("sfx_volume", 0.90)),
		func(val: float) -> void: SettingsManager.set_setting("sfx_volume", val, "audio")
	)
	_add_toggle_row(vb, "Spoken Voice Feedback (Phone, Radio, Intercom & ECHO)", bool(SettingsManager.get_setting("spoken_voices_enabled", true)),
		func(on: bool) -> void: SettingsManager.set_setting("spoken_voices_enabled", on, "audio")
	)
	_add_slider_row(vb, "Voice Volume", 0.0, 1.0, 0.05,
		float(SettingsManager.get_setting("voice_volume", 0.95)),
		func(val: float) -> void: SettingsManager.set_setting("voice_volume", val, "audio")
	)

func _build_accessibility_tab() -> void:
	var vb := _make_tab_vbox("Accessibility & Seed")
	_add_toggle_row(vb, "Subtitles & Speaker Captions", bool(SettingsManager.get_setting("subtitles_enabled", true)),
		func(on: bool) -> void: SettingsManager.set_setting("subtitles_enabled", on, "accessibility")
	)
	_add_slider_row(vb, "Subtitle Font Size", 16.0, 32.0, 2.0,
		float(SettingsManager.get_setting("subtitle_size", 22)),
		func(val: float) -> void: SettingsManager.set_setting("subtitle_size", int(val), "accessibility")
	)
	_add_toggle_row(vb, "High-Contrast UI & Object Highlights", bool(SettingsManager.get_setting("high_contrast_ui", false)),
		func(on: bool) -> void:
			SettingsManager.set_setting("high_contrast_ui", on, "accessibility")
			_rebuild_style()
	)
	_add_toggle_row(vb, "Reduce Motion (Disable Head-Bob & Camera Drift)", bool(SettingsManager.get_setting("reduce_motion", false)),
		func(on: bool) -> void: SettingsManager.set_setting("reduce_motion", on, "accessibility")
	)
	_add_toggle_row(vb, "Photosensitivity / Flash-Safe Lighting", bool(SettingsManager.get_setting("flash_safe_mode", false)),
		func(on: bool) -> void: SettingsManager.set_setting("flash_safe_mode", on, "accessibility")
	)

	_seed_edit = LineEdit.new()
	_seed_edit.placeholder_text = "0 = Random per run (enter integer for deterministic replay)"
	_seed_edit.text = str(int(SettingsManager.get_setting("custom_seed", 0)))
	_seed_edit.custom_minimum_size.x = 260
	_seed_edit.text_changed.connect(func(new_text: String) -> void:
		SettingsManager.set_setting("custom_seed", int(new_text.strip_edges()), "general")
	)
	_add_labeled_row(vb, "Deterministic Director Seed", _seed_edit)

func _add_labeled_row(parent: VBoxContainer, label_text: String, widget: Control) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 40
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	row.add_child(lbl)
	widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(widget)
	parent.add_child(row)

func _add_toggle_row(parent: VBoxContainer, label_text: String, initial: bool, cb: Callable) -> void:
	var chk := CheckButton.new()
	chk.button_pressed = initial
	chk.toggled.connect(cb)
	_add_labeled_row(parent, label_text, chk)

func _add_slider_row(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step_v: float, initial: float, cb: Callable) -> void:
	var box := HBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.value = initial
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 32
	var val_lbl := Label.new()
	val_lbl.custom_minimum_size.x = 64
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.text = String.num(initial, 4 if step_v < 0.01 else 2)
	slider.value_changed.connect(func(v: float) -> void:
		val_lbl.text = String.num(v, 4 if step_v < 0.01 else 2)
		cb.call(v)
	)
	box.add_child(slider)
	box.add_child(val_lbl)
	_add_labeled_row(parent, label_text, box)
