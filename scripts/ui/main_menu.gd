extends Node3D

# Cinematic Main Menu for ECHOES OF THE UNSEEN
# Primary Menu: New Game, Continue (conditional), Multiplayer, Settings, Exit
# Multiplayer Submenu: Host Game, Join Game, Back

var _bg_camera: Camera3D
var _time: float = 0.0
var _primary_box: VBoxContainer
var _mp_sub_box: VBoxContainer
var _continue_btn: Button
var _notice_lbl: Label
var _menu_card: PanelContainer
var _modal_layer: CenterContainer
var _fade_rect: ColorRect

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	RoomBuilder.build_room(self)
	_bg_camera = Camera3D.new()
	_bg_camera.position = Vector3(1.75, 1.62, 3.15)
	_bg_camera.current = true
	_bg_camera.fov = 60.0
	add_child(_bg_camera)
	_bg_camera.look_at(Vector3(-0.55, 1.24, -2.6), Vector3.UP)

	AudioEngine.start_ambience()
	AudioEngine.set_tension_level(0.18)
	_build_ui()

	if is_instance_valid(GameManager) and not GameManager.last_abort_reason.is_empty():
		_notice_lbl.text = GameManager.last_abort_reason
		_notice_lbl.visible = true
		GameManager.last_abort_reason = ""
	elif is_instance_valid(SaveManager) and not SaveManager.last_load_error.is_empty():
		_notice_lbl.text = SaveManager.last_load_error
		_notice_lbl.visible = true
		SaveManager.last_load_error = ""

func _process(delta: float) -> void:
	if _bg_camera and not bool(SettingsManager.get_setting("reduce_motion", false)):
		_time += delta * 0.22
		_bg_camera.position.x = 1.65 + sin(_time) * 0.38
		_bg_camera.position.y = 1.60 + cos(_time * 0.65) * 0.05
		_bg_camera.look_at(Vector3(-0.55, 1.22, -2.6), Vector3.UP)

func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var vignette := TextureRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.texture = UITheme.get_vignette_texture()
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(vignette)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.008, 0.010, 0.015, 0.36)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 64)
	margin.add_theme_constant_override("margin_right", 64)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_bottom", 48)
	canvas.add_child(margin)

	var hbox := HBoxContainer.new()
	margin.add_child(hbox)

	var card := PanelContainer.new()
	_menu_card = card
	card.custom_minimum_size = Vector2(430, 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_BORDER, true))
	hbox.add_child(card)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	card.add_child(outer)

	var subtitle := Label.new()
	subtitle.text = "PSYCHOLOGICAL HORROR"
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	outer.add_child(subtitle)

	var title := Label.new()
	title.text = "ECHOES OF THE UNSEEN"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UITheme.COL_TEXT)
	outer.add_child(title)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = Color(0.76, 0.15, 0.17, 0.55)
	outer.add_child(sep)

	_notice_lbl = Label.new()
	_notice_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_lbl.add_theme_font_size_override("font_size", 13)
	_notice_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	_notice_lbl.visible = false
	outer.add_child(_notice_lbl)

	# --- Primary Menu ---
	_primary_box = VBoxContainer.new()
	_primary_box.add_theme_constant_override("separation", 10)
	outer.add_child(_primary_box)

	var campaign_btn := Button.new()
	campaign_btn.text = "Experiment 017 (12-Lap Story)"
	UITheme.style_button(campaign_btn, true, 46.0)
	campaign_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_open_campaign_menu()
	)
	_primary_box.add_child(campaign_btn)

	var new_game_btn := Button.new()
	new_game_btn.text = "New Game"
	UITheme.style_button(new_game_btn, false, 44.0)
	new_game_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		if SaveManager.has_active_run():
			_open_confirm_new_game()
		else:
			_transition_and_call(func() -> void: GameManager.start_single_player_new())
	)
	_primary_box.add_child(new_game_btn)

	_continue_btn = Button.new()
	_continue_btn.text = "Continue"
	UITheme.style_button(_continue_btn, true, 46.0)
	_continue_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_transition_and_call(func() -> void: GameManager.start_single_player_continue())
	)
	_primary_box.add_child(_continue_btn)
	_refresh_continue_visibility()

	var mp_btn := Button.new()
	mp_btn.text = "Multiplayer"
	UITheme.style_button(mp_btn, false, 46.0)
	mp_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_show_multiplayer_submenu(true)
	)
	_primary_box.add_child(mp_btn)

	var settings_btn := Button.new()
	settings_btn.text = "Settings"
	UITheme.style_button(settings_btn, false, 44.0)
	settings_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_open_settings()
	)
	_primary_box.add_child(settings_btn)

	var exit_btn := Button.new()
	exit_btn.text = "Exit"
	UITheme.style_button(exit_btn, false, 44.0)
	exit_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		get_tree().quit()
	)
	_primary_box.add_child(exit_btn)

	# --- Multiplayer Submenu (Host Game / Join Game / Back) ---
	_mp_sub_box = VBoxContainer.new()
	_mp_sub_box.add_theme_constant_override("separation", 10)
	_mp_sub_box.visible = false
	outer.add_child(_mp_sub_box)

	var mp_header := Label.new()
	mp_header.text = "LOCAL WI-FI SESSION"
	mp_header.add_theme_font_size_override("font_size", 12)
	mp_header.add_theme_color_override("font_color", UITheme.COL_MUTED)
	_mp_sub_box.add_child(mp_header)

	var host_btn := Button.new()
	host_btn.text = "Host Game"
	UITheme.style_button(host_btn, true, 46.0)
	host_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_open_lobby_modal(true)
	)
	_mp_sub_box.add_child(host_btn)

	var join_btn := Button.new()
	join_btn.text = "Join Game"
	UITheme.style_button(join_btn, false, 46.0)
	join_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_open_lobby_modal(false)
	)
	_mp_sub_box.add_child(join_btn)

	var back_btn := Button.new()
	back_btn.text = "Back"
	UITheme.style_button(back_btn, false, 44.0)
	back_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_show_multiplayer_submenu(false)
	)
	_mp_sub_box.add_child(back_btn)

	_modal_layer = CenterContainer.new()
	_modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.visible = false
	canvas.add_child(_modal_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.85)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_fade_rect)
	create_tween().tween_property(_fade_rect, "color:a", 0.0, 0.45)

func _refresh_continue_visibility() -> void:
	var has_save := SaveManager.has_active_run()
	_continue_btn.visible = has_save

func _show_multiplayer_submenu(show_mp: bool) -> void:
	_primary_box.visible = not show_mp
	_mp_sub_box.visible = show_mp

func _transition_and_call(action: Callable) -> void:
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.25)
	tw.tween_callback(action)

func _clear_modal() -> void:
	for c in _modal_layer.get_children():
		c.queue_free()
	_modal_layer.visible = false
	if is_instance_valid(_menu_card):
		_menu_card.visible = true

func _open_settings() -> void:
	_clear_modal()
	var panel := SettingsPanel.new()
	panel.closed.connect(func() -> void:
		_clear_modal()
		_refresh_continue_visibility()
	)
	_modal_layer.add_child(panel)
	_modal_layer.visible = true
	if is_instance_valid(_menu_card):
		_menu_card.visible = false

func _open_confirm_new_game() -> void:
	_clear_modal()
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460, 200)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_ACCENT))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "OVERWRITE SAVED GAME?"
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	vb.add_child(hdr)

	var body := Label.new()
	body.text = "Starting a New Game will erase your current single-player progress. Unlocked endings remain recorded."
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vb.add_child(body)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(cancel_btn, false, 42.0)
	cancel_btn.pressed.connect(_clear_modal)
	row.add_child(cancel_btn)

	var confirm_btn := Button.new()
	confirm_btn.text = "Start New Game"
	confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(confirm_btn, true, 42.0)
	confirm_btn.pressed.connect(func() -> void:
		_clear_modal()
		_transition_and_call(func() -> void: GameManager.start_single_player_new())
	)
	row.add_child(confirm_btn)

	_modal_layer.add_child(card)
	_modal_layer.visible = true
	if is_instance_valid(_menu_card):
		_menu_card.visible = false

func _open_lobby_modal(is_host_mode: bool) -> void:
	_clear_modal()
	var lobby := MultiplayerLobby.new()
	lobby.setup_initial_mode(is_host_mode)
	lobby.closed.connect(_clear_modal)
	lobby.enter_match_scene.connect(func() -> void:
		_transition_and_call(func() -> void: GameManager.enter_multiplayer_match())
	)
	_modal_layer.add_child(lobby)
	_modal_layer.visible = true
	if is_instance_valid(_menu_card):
		_menu_card.visible = false

func _open_campaign_menu() -> void:
	_clear_modal()
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 360)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_BORDER, true))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	var hdr := Label.new()
	hdr.text = "EXPERIMENT 017 — 12-LAP CAMPAIGN"
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	top.add_child(hdr)

	var back := Button.new()
	back.text = "Back"
	UITheme.style_button(back, false, 36.0)
	back.pressed.connect(_clear_modal)
	top.add_child(back)

	var endings := CampaignSave.unlocked_endings()
	var info := Label.new()
	info.text = "Offline first-person deduction thriller. 12 laps, seeded puzzles, immutable evidence journal, 7 endings (%d/7 unlocked)." % endings.size()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 13)
	info.add_theme_color_override("font_color", UITheme.COL_MUTED)
	vb.add_child(info)

	if CampaignSave.has_run():
		var saved := CampaignSave.load_run()
		var lap_idx := saved.chapter if saved != null else 1
		var cont := Button.new()
		cont.text = "Continue Campaign (Lap %02d / 12)" % lap_idx
		UITheme.style_button(cont, true, 46.0)
		cont.pressed.connect(func() -> void:
			AudioEngine.play_sfx("ui_click", -5.0)
			_clear_modal()
			_transition_and_call(func() -> void: GameManager.start_campaign_continue())
		)
		vb.add_child(cont)

	var start_new := Button.new()
	start_new.text = "New Campaign (Lap 01 — The Awakening)"
	UITheme.style_button(start_new, not CampaignSave.has_run(), 46.0)
	start_new.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_clear_modal()
		_transition_and_call(func() -> void: GameManager.start_campaign_new())
	)
	vb.add_child(start_new)

	if not endings.is_empty():
		var rep_lbl := Label.new()
		rep_lbl.text = "CHAPTER REPLAY (NON-CANONICAL):"
		rep_lbl.add_theme_font_size_override("font_size", 12)
		rep_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
		vb.add_child(rep_lbl)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		vb.add_child(row)
		var picker := OptionButton.new()
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for ch in ChapterLibrary.chapters():
			picker.add_item("Lap %02d — %s" % [int(ch["index"]), str(ch["title"])], int(ch["index"]))
		row.add_child(picker)
		var go := Button.new()
		go.text = "Replay Lap"
		UITheme.style_button(go, false, 40.0)
		go.pressed.connect(func() -> void:
			var idx := picker.get_selected_id()
			_clear_modal()
			_transition_and_call(func() -> void: GameManager.start_campaign_chapter_replay(idx))
		)
		row.add_child(go)

	_modal_layer.add_child(card)
	_modal_layer.visible = true
	if is_instance_valid(_menu_card):
		_menu_card.visible = false
