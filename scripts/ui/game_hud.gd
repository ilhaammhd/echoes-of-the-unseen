class_name GameHud
extends CanvasLayer
## In-game HUD: status, objective, crosshair/prompt, subtitles, touch controls and the modal
## overlays (pause, council drawer, ending). Pure presentation; emits signals for every action.
## Runs while the tree is paused so the pause menu stays interactive.

signal touch_move_changed(vec: Vector2)
signal touch_look_dragged(delta: Vector2)
signal touch_interact_pressed
signal pause_pressed
signal drawer_pressed
signal resume_requested
signal exit_requested
signal ending_new_game_requested
signal ending_menu_requested

## Ambient lines never replace a story line shown within this window.
const STORY_LINE_PRIORITY_MS := 7000

var top_status_label: Label
var objective_label: Label
var status_card: PanelContainer
var controls_hint_label: Label
var fps_label: Label
var crosshair_label: Label
var prompt_pill: PanelContainer
var prompt_label: Label
var speaker_label: Label
var message_label: Label
var subtitle_panel: PanelContainer
var fade_rect: ColorRect
var touch_controls: TouchControls
var pause_overlay: CenterContainer
var drawer_overlay: CenterContainer
var ending_overlay: CenterContainer

var _last_story_line_ms: int = -STORY_LINE_PRIORITY_MS

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	SettingsManager.settings_changed.connect(_on_settings_changed)
	apply_accessibility()

func _build() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vignette := TextureRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.texture = UITheme.get_vignette_texture()
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.modulate.a = 0.72
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vignette)

	fade_rect = ColorRect.new()
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade_rect)

	status_card = PanelContainer.new()
	status_card.position = Vector2(22, 18)
	status_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_card.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, true))
	root.add_child(status_card)

	var st_vb := VBoxContainer.new()
	st_vb.add_theme_constant_override("separation", 3)
	st_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_card.add_child(st_vb)

	top_status_label = Label.new()
	top_status_label.add_theme_font_size_override("font_size", 13)
	top_status_label.add_theme_color_override("font_color", UITheme.COL_TEXT)
	top_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_vb.add_child(top_status_label)

	objective_label = Label.new()
	objective_label.custom_minimum_size.x = 340
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_font_size_override("font_size", 13)
	objective_label.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	objective_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_vb.add_child(objective_label)

	fps_label = _make_label(root, Vector2(26, 94), 12, UITheme.COL_MUTED)

	crosshair_label = Label.new()
	crosshair_label.text = "+"
	crosshair_label.add_theme_font_size_override("font_size", 22)
	crosshair_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair_label.set_anchors_preset(Control.PRESET_CENTER)
	crosshair_label.offset_left = -16.0
	crosshair_label.offset_right = 16.0
	crosshair_label.offset_top = -16.0
	crosshair_label.offset_bottom = 16.0
	crosshair_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair_label)

	prompt_pill = PanelContainer.new()
	prompt_pill.set_anchors_preset(Control.PRESET_CENTER)
	prompt_pill.offset_left = -170.0
	prompt_pill.offset_right = 170.0
	prompt_pill.offset_top = 26.0
	prompt_pill.offset_bottom = 64.0
	prompt_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_pill.visible = false
	prompt_pill.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, false))
	root.add_child(prompt_pill)

	prompt_label = Label.new()
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 14)
	prompt_label.add_theme_color_override("font_color", UITheme.COL_TEXT)
	prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_pill.add_child(prompt_label)

	subtitle_panel = PanelContainer.new()
	subtitle_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	subtitle_panel.offset_left = 250
	subtitle_panel.offset_right = -290
	subtitle_panel.offset_top = -142
	subtitle_panel.offset_bottom = -28
	subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_panel.visible = false
	root.add_child(subtitle_panel)
	var sub_vb := VBoxContainer.new()
	sub_vb.add_theme_constant_override("separation", 4)
	subtitle_panel.add_child(sub_vb)
	speaker_label = Label.new()
	speaker_label.add_theme_font_size_override("font_size", 12)
	speaker_label.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	sub_vb.add_child(speaker_label)
	message_label = Label.new()
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.add_theme_color_override("font_color", UITheme.COL_TEXT)
	sub_vb.add_child(message_label)

	controls_hint_label = Label.new()
	controls_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	controls_hint_label.offset_left = 28.0
	controls_hint_label.offset_right = 760.0
	controls_hint_label.offset_top = -34.0
	controls_hint_label.offset_bottom = -12.0
	controls_hint_label.text = "WASD MOVE  |  MOUSE LOOK  |  E INTERACT  |  ESC MENU"
	controls_hint_label.add_theme_font_size_override("font_size", 12)
	controls_hint_label.add_theme_color_override("font_color", UITheme.COL_MUTED)
	root.add_child(controls_hint_label)

	touch_controls = TouchControls.new()
	touch_controls.move_vector_changed.connect(func(v: Vector2) -> void: touch_move_changed.emit(v))
	touch_controls.look_dragged.connect(func(d: Vector2) -> void: touch_look_dragged.emit(d))
	touch_controls.interact_pressed.connect(func() -> void: touch_interact_pressed.emit())
	touch_controls.pause_pressed.connect(func() -> void: pause_pressed.emit())
	touch_controls.multiplayer_drawer_pressed.connect(func() -> void: drawer_pressed.emit())
	root.add_child(touch_controls)

	pause_overlay = _make_overlay(root)
	drawer_overlay = _make_overlay(root)
	ending_overlay = _make_overlay(root)

func _make_label(parent: Control, pos: Vector2, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _make_overlay(parent: Control) -> CenterContainer:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.visible = false
	parent.add_child(c)
	return c

func _process(_delta: float) -> void:
	if fps_label.visible:
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()

# ------------------------------------------------------------------ text

func show_dialogue(speaker: String, line: String) -> void:
	_last_story_line_ms = Time.get_ticks_msec()
	_set_subtitle(speaker, line)
	if is_instance_valid(VoiceManager):
		VoiceManager.speak(speaker, line)

## Atmospheric lines are dropped if a story line is still fresh on screen.
func show_ambient_dialogue(speaker: String, line: String) -> bool:
	if Time.get_ticks_msec() - _last_story_line_ms < STORY_LINE_PRIORITY_MS:
		return false
	_set_subtitle(speaker, line)
	if is_instance_valid(VoiceManager):
		VoiceManager.speak(speaker, line)
	return true

func _set_subtitle(speaker: String, line: String) -> void:
	speaker_label.text = speaker
	speaker_label.visible = not speaker.is_empty()
	message_label.text = line
	subtitle_panel.visible = bool(SettingsManager.get_setting("subtitles_enabled", true)) and not line.is_empty()

func set_status(text: String) -> void:
	top_status_label.text = text

func set_objective(text: String) -> void:
	objective_label.text = text

func set_controls_hint(text: String) -> void:
	controls_hint_label.text = text

func update_prompt(interaction_id: String, verb_text: String) -> void:
	touch_controls.update_interact_prompt(interaction_id, verb_text)
	if interaction_id.is_empty():
		prompt_label.text = ""
		prompt_pill.visible = false
		crosshair_label.text = "·"
		crosshair_label.add_theme_color_override("font_color", Color(0.88, 0.88, 0.92, 0.65))
	else:
		var prefix := "" if SettingsManager.should_show_touch_controls() else "[E] "
		prompt_label.text = prefix + verb_text
		prompt_pill.visible = true
		crosshair_label.text = "+"
		crosshair_label.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)

## Fades to black, runs `midpoint`, then fades back in.
func fade_transition(midpoint: Callable) -> void:
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 0.96, 0.22)
	tw.tween_callback(midpoint)
	tw.tween_property(fade_rect, "color:a", 0.0, 0.45)

# ------------------------------------------------------------------ overlays

func is_pause_open() -> bool:
	return pause_overlay.visible

func is_drawer_open() -> bool:
	return drawer_overlay.visible

func is_ending_open() -> bool:
	return ending_overlay.visible

func open_pause_menu(is_multiplayer: bool) -> void:
	_clear(pause_overlay)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false))))
	pause_overlay.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var title := Label.new()
	title.text = "PAUSED" if not is_multiplayer else "MENU (THE MATCH CONTINUES)"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vb.add_child(title)

	var settings := SettingsPanel.new()
	settings.closed.connect(func() -> void: resume_requested.emit())
	vb.add_child(settings)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	row.add_child(_make_button("Resume", true, func() -> void: resume_requested.emit()))
	row.add_child(_make_button("Disconnect to Main Menu" if is_multiplayer else "Save & Exit to Main Menu", false, func() -> void: exit_requested.emit()))
	pause_overlay.visible = true
	touch_controls.set_input_blocked(true)

func close_pause_menu() -> void:
	_clear(pause_overlay)
	pause_overlay.visible = false
	touch_controls.set_input_blocked(drawer_overlay.visible or ending_overlay.visible)

func open_drawer(content: Control) -> void:
	if content.get_parent() != drawer_overlay:
		drawer_overlay.add_child(content)
	drawer_overlay.visible = true
	touch_controls.set_input_blocked(true)

func close_drawer() -> void:
	drawer_overlay.visible = false
	touch_controls.set_input_blocked(pause_overlay.visible or ending_overlay.visible)

func show_ending(ending_id: String, title_text: String, summary_text: String) -> void:
	_clear(ending_overlay)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(640, 360)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false))))
	ending_overlay.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var badge := Label.new()
	badge.text = "ENDING UNLOCKED (%d OF 3)  |  PROFILE: %s" % [SaveManager.get_unlocked_endings().size(), SaveManager.get_dominant_archetype().to_upper()]
	badge.add_theme_font_size_override("font_size", 12)
	badge.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	vb.add_child(badge)

	var hdr := Label.new()
	hdr.text = title_text
	hdr.add_theme_font_size_override("font_size", 26)
	hdr.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vb.add_child(hdr)

	var desc := Label.new()
	desc.text = summary_text
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.add_theme_font_size_override("font_size", 16)
	vb.add_child(desc)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	row.add_child(_make_button("New Game", true, func() -> void: ending_new_game_requested.emit()))
	row.add_child(_make_button("Main Menu", false, func() -> void: ending_menu_requested.emit()))
	ending_overlay.set_meta("ending_id", ending_id)
	ending_overlay.visible = true

func show_campaign_ending(ending_id: String, title_text: String, summary_text: String) -> void:
	_clear(ending_overlay)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(740, 480)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_BORDER, true))
	ending_overlay.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var badge := Label.new()
	badge.text = "EXPERIMENT 017 ENDING (%d OF 7 UNLOCKED)" % CampaignSave.unlocked_endings().size()
	badge.add_theme_font_size_override("font_size", 12)
	badge.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	vb.add_child(badge)

	var hdr := Label.new()
	hdr.text = title_text
	hdr.add_theme_font_size_override("font_size", 26)
	hdr.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vb.add_child(hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	var desc := Label.new()
	desc.text = summary_text
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 14)
	scroll.add_child(desc)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	row.add_child(_make_button("New Campaign", true, func() -> void: ending_new_game_requested.emit()))
	row.add_child(_make_button("Main Menu", false, func() -> void: ending_menu_requested.emit()))
	ending_overlay.set_meta("ending_id", ending_id)
	ending_overlay.visible = true

func _make_button(text: String, accent: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(b, accent, 44.0)
	b.pressed.connect(cb)
	return b

func _clear(container: Control) -> void:
	for c in container.get_children():
		c.queue_free()

# ------------------------------------------------------------------ settings

func _on_settings_changed(_category: String) -> void:
	apply_accessibility()

func apply_accessibility() -> void:
	var hi := bool(SettingsManager.get_setting("high_contrast_ui", false))
	message_label.add_theme_font_size_override("font_size", int(SettingsManager.get_setting("subtitle_size", 22)))
	subtitle_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(hi, UITheme.COL_BORDER, true))
	if is_instance_valid(status_card):
		status_card.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(hi, true))
	if is_instance_valid(prompt_pill):
		prompt_pill.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(hi, false))
	if message_label.text.is_empty():
		subtitle_panel.visible = false
	else:
		subtitle_panel.visible = bool(SettingsManager.get_setting("subtitles_enabled", true))
	fps_label.visible = bool(SettingsManager.get_setting("show_fps", false))
	controls_hint_label.visible = not SettingsManager.should_show_touch_controls()
