extends Node3D

# Cinematic Noir Main Menu for ECHOES OF THE UNSEEN
# Frameless left-aligned navigation over a smooth left-to-right obsidian gradient scrim,
# letting the live 3D Room 404 breathe behind the typography.

var _bg_camera: Camera3D
var _time: float = 0.0
var _primary_box: VBoxContainer
var _mp_sub_box: VBoxContainer
var _continue_btn: Button
var _notice_lbl: Label
var _menu_card: Control
var _modal_layer: CenterContainer
var _fade_rect: ColorRect

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Auto-play the 60-second cinematic intro once on first launch (skipped in headless automated tests)
	if DisplayServer.get_name() != "headless" and is_instance_valid(SettingsManager) and not bool(SettingsManager.get_setting("intro_watched", false)):
		call_deferred("_launch_first_time_intro")
		return
	RoomBuilder.build_room(self)
	_bg_camera = Camera3D.new()
	_bg_camera.position = Vector3(1.75, 1.62, 3.15)
	_bg_camera.current = true
	_bg_camera.fov = 60.0
	add_child(_bg_camera)
	_bg_camera.look_at(Vector3(-0.55, 1.24, -2.6), Vector3.UP)

	AudioEngine.start_ambience()
	AudioEngine.set_tension_level(0.18)
	if is_instance_valid(MusicDirector):
		MusicDirector.set_mood(MusicDirector.Mood.CALM, 2.2)
	_build_ui()

	if is_instance_valid(GameManager) and not GameManager.last_abort_reason.is_empty():
		_notice_lbl.text = GameManager.last_abort_reason
		_notice_lbl.visible = true
		GameManager.last_abort_reason = ""
	elif is_instance_valid(SaveManager) and not SaveManager.last_load_error.is_empty():
		_notice_lbl.text = SaveManager.last_load_error
		_notice_lbl.visible = true
		SaveManager.last_load_error = ""

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(_modal_layer) and _modal_layer.visible:
			AudioEngine.play_sfx("ui_click", -5.0)
			_clear_modal()
		elif is_instance_valid(_mp_sub_box) and _mp_sub_box.visible:
			AudioEngine.play_sfx("ui_click", -5.0)
			_mp_sub_box.visible = false
			_primary_box.visible = true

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

	# Smooth left-to-right obsidian gradient scrim (no hard box around the menu)
	var scrim := TextureRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.texture = UITheme.get_left_scrim_texture()
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(scrim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 72)
	margin.add_theme_constant_override("margin_right", 64)
	margin.add_theme_constant_override("margin_top", 54)
	margin.add_theme_constant_override("margin_bottom", 40)
	canvas.add_child(margin)

	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(page)

	# Top atmospheric status bar + clean utility pills (keeps Play buttons uncluttered)
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	page.add_child(top_bar)
	var rec_lbl := Label.new()
	rec_lbl.text = "● REC  04:04   //   EXPERIMENT 017"
	rec_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rec_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rec_lbl.add_theme_font_size_override("font_size", 11)
	rec_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	top_bar.add_child(rec_lbl)

	var top_utils := HBoxContainer.new()
	top_utils.add_theme_constant_override("separation", 8)
	top_bar.add_child(top_utils)

	var howto_btn := Button.new()
	howto_btn.text = "How to Play"
	UITheme.style_button(howto_btn, false, 36.0)
	howto_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_open_how_to_play()
	)
	top_utils.add_child(howto_btn)

	var intro_btn := Button.new()
	intro_btn.text = "Intro Film"
	UITheme.style_button(intro_btn, false, 36.0)
	intro_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_transition_and_call(func() -> void: GameManager.play_intro_cinematic(false))
	)
	top_utils.add_child(intro_btn)

	var settings_btn := Button.new()
	settings_btn.text = "Settings"
	UITheme.style_button(settings_btn, false, 36.0)
	settings_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_open_settings()
	)
	top_utils.add_child(settings_btn)

	var exit_btn := Button.new()
	exit_btn.text = "Exit"
	UITheme.style_button(exit_btn, false, 36.0)
	exit_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		get_tree().quit()
	)
	top_utils.add_child(exit_btn)

	var spacer_top := Control.new()
	spacer_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(spacer_top)

	# Frameless left-aligned title & clear mode cards
	var outer := VBoxContainer.new()
	_menu_card = outer
	outer.custom_minimum_size = Vector2(540, 0)
	outer.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	outer.add_theme_constant_override("separation", 12)
	page.add_child(outer)

	var subtitle := Label.new()
	subtitle.text = "MYSTERY & DEDUCTION THRILLER  •  NO GORE  •  NO JUMP-SCARES"
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	outer.add_child(subtitle)

	var brand_row := HBoxContainer.new()
	brand_row.add_theme_constant_override("separation", 16)
	outer.add_child(brand_row)

	var logo_tex := load("res://assets/icons/icon_192.png")
	if logo_tex is Texture2D:
		var logo_rect := TextureRect.new()
		logo_rect.texture = logo_tex
		logo_rect.custom_minimum_size = Vector2(78, 78)
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		brand_row.add_child(logo_rect)

	var title := Label.new()
	title.text = "E C H O E S\nO F   T H E   U N S E E N"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", UITheme.COL_TEXT)
	brand_row.add_child(title)

	var tagline := Label.new()
	tagline.text = "Voices can lie. Physical proof never does. Solve 12 Echoes solo — or expose the liar with friends."
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline.add_theme_font_size_override("font_size", 13)
	tagline.add_theme_color_override("font_color", UITheme.COL_MUTED)
	outer.add_child(tagline)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(260, 2)
	sep.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sep.color = Color(0.88, 0.20, 0.22, 0.85)
	outer.add_child(sep)

	_notice_lbl = Label.new()
	_notice_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_lbl.add_theme_font_size_override("font_size", 13)
	_notice_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	_notice_lbl.visible = false
	outer.add_child(_notice_lbl)

	# --- Primary Menu: 2 Unmistakable Hero Mode Cards + Subtle Bonus Demo Row ---
	_primary_box = VBoxContainer.new()
	_primary_box.add_theme_constant_override("separation", 10)
	outer.add_child(_primary_box)

	var camp_run := CampaignSave.load_run() if CampaignSave.has_run() else null
	var story_badge := "SAVED PROGRESS  •  ECHO %02d / 12" % clampi(camp_run.chapter, 1, 12) if camp_run != null else "START HERE  •  SOLO OFFLINE"
	var story_title := "▶  CONTINUE STORY — ECHO %02d" % clampi(camp_run.chapter, 1, 12) if camp_run != null else "▶  PLAY STORY — EXPERIMENT 017"
	var story_sub := "12 Mystery Echoes  •  Spoken Clues  •  Case File  •  7 Endings"
	_primary_box.add_child(_make_mode_card(story_badge, story_title, story_sub, true, func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_open_campaign_menu()
	))

	_primary_box.add_child(_make_mode_card(
		"2–5 FRIENDS  •  SAME WI-FI",
		"PLAY WITH FRIENDS — LOCAL WI-FI",
		"Secret Roles  •  Conflicting Clues  •  Accuse & Vote Together",
		false,
		func() -> void:
			AudioEngine.play_sfx("ui_click", -5.0)
			_show_multiplayer_submenu(true)
	))

	var bonus_row := HBoxContainer.new()
	bonus_row.add_theme_constant_override("separation", 8)
	_primary_box.add_child(bonus_row)

	var new_game_btn := Button.new()
	new_game_btn.text = "Short Demo: Room 404 Prologue"
	new_game_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(new_game_btn, false, 38.0)
	new_game_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		if SaveManager.has_active_run():
			_open_confirm_new_game()
		else:
			_transition_and_call(func() -> void: GameManager.start_single_player_new())
	)
	bonus_row.add_child(new_game_btn)

	_continue_btn = Button.new()
	_continue_btn.text = "Continue Room 404"
	UITheme.style_button(_continue_btn, true, 38.0)
	_continue_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_transition_and_call(func() -> void: GameManager.start_single_player_continue())
	)
	bonus_row.add_child(_continue_btn)
	_refresh_continue_visibility()

	# --- Multiplayer Submenu (Host Game / Join Game / Back) ---
	_mp_sub_box = VBoxContainer.new()
	_mp_sub_box.add_theme_constant_override("separation", 10)
	_mp_sub_box.visible = false
	outer.add_child(_mp_sub_box)

	var mp_header := Label.new()
	mp_header.text = "LOCAL WI-FI  //  THE TRUST EXPERIMENT (2–5 PLAYERS)"
	mp_header.add_theme_font_size_override("font_size", 11)
	mp_header.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	_mp_sub_box.add_child(mp_header)

	_mp_sub_box.add_child(_make_mode_card(
		"CREATE A SESSION",
		"HOST LOCAL WI-FI GAME",
		"Start a server on your phone and share your local IP & Room Code",
		true,
		func() -> void:
			AudioEngine.play_sfx("ui_click", -5.0)
			_open_lobby_modal(true)
	))

	_mp_sub_box.add_child(_make_mode_card(
		"CONNECT TO HOST",
		"JOIN LOCAL WI-FI GAME",
		"Enter your friend's local IP address and port on the same Wi-Fi",
		false,
		func() -> void:
			AudioEngine.play_sfx("ui_click", -5.0)
			_open_lobby_modal(false)
	))

	var back_btn := Button.new()
	back_btn.text = "← Back to Main Menu"
	UITheme.style_button(back_btn, false, 40.0)
	back_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_show_multiplayer_submenu(false)
	)
	_mp_sub_box.add_child(back_btn)

	var spacer_bot := Control.new()
	spacer_bot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(spacer_bot)

	var footer_lbl := Label.new()
	footer_lbl.text = "NO GORE   •   NO JUMP-SCARES   •   PURE LOGIC & DEDUCTION   •   OFFLINE & LOCAL WI-FI"
	footer_lbl.add_theme_font_size_override("font_size", 11)
	footer_lbl.add_theme_color_override("font_color", Color(0.55, 0.58, 0.64, 0.78))
	page.add_child(footer_lbl)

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
	_continue_btn.visible = SaveManager.has_active_run()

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
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_ACCENT, true))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "OVERWRITE SAVED GAME?"
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	vb.add_child(hdr)

	var body := Label.new()
	body.text = "Starting a New Game will erase your current Room 404 progress. Unlocked endings remain recorded."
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
	card.custom_minimum_size = Vector2(580, 360)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_BORDER, true))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	var hdr := Label.new()
	hdr.text = "EXPERIMENT 017 — 12-ECHO CAMPAIGN"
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
	info.text = "Offline first-person deduction thriller. 12 Echoes, seeded puzzles, immutable Case File, 7 endings (%d/7 unlocked)." % endings.size()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 13)
	info.add_theme_color_override("font_color", UITheme.COL_MUTED)
	vb.add_child(info)

	if CampaignSave.has_run():
		var saved := CampaignSave.load_run()
		var lap_idx := saved.chapter if saved != null else 1
		var cont := Button.new()
		cont.text = "Continue Campaign (Echo %02d / 12)" % lap_idx
		UITheme.style_button(cont, true, 46.0)
		cont.pressed.connect(func() -> void:
			AudioEngine.play_sfx("ui_click", -5.0)
			_clear_modal()
			_transition_and_call(func() -> void: GameManager.start_campaign_continue())
		)
		vb.add_child(cont)

	var start_new := Button.new()
	start_new.text = "New Campaign (Echo 01 — The Awakening)"
	UITheme.style_button(start_new, not CampaignSave.has_run(), 46.0)
	start_new.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_clear_modal()
		_transition_and_call(func() -> void: GameManager.start_campaign_new())
	)
	vb.add_child(start_new)

	if not endings.is_empty():
		var rep_lbl := Label.new()
		rep_lbl.text = "ECHO REPLAY (NON-CANONICAL):"
		rep_lbl.add_theme_font_size_override("font_size", 12)
		rep_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
		vb.add_child(rep_lbl)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		vb.add_child(row)
		var picker := OptionButton.new()
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for ch in ChapterLibrary.chapters():
			picker.add_item("Echo %02d — %s" % [int(ch["index"]), str(ch["title"])], int(ch["index"]))
		row.add_child(picker)
		var go := Button.new()
		go.text = "Replay Echo"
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

func _open_how_to_play() -> void:
	_clear_modal()
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(760, 470)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_BORDER, true))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	var hdr := Label.new()
	hdr.text = "HOW TO PLAY — MYSTERY & DEDUCTION GUIDE"
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	top.add_child(hdr)

	var close_btn := Button.new()
	close_btn.text = "Got It"
	UITheme.style_button(close_btn, true, 38.0)
	close_btn.pressed.connect(_clear_modal)
	top.add_child(close_btn)

	var intro := Label.new()
	intro.text = "ECHOES OF THE UNSEEN is a safe, thinking-first detective thriller. No gore, no jump-scares — every puzzle has a fair, logical answer."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 13)
	intro.add_theme_color_override("font_color", UITheme.COL_OK)
	vb.add_child(intro)

	var steps: Array[Array] = [
		["1. EXPLORE & LISTEN",
		"• Android: Drag the left thumbstick to walk, drag the right side of the screen to look around, aim the center dot at any object, and tap the red action button.\n• PC: WASD to move, Mouse to look, E to interact, Tab for Case File, Esc for Menu.\n• Phones, radios, intercoms, and speakers answer back with spoken voice clues."],
		["2. VERIFY IN YOUR CASE FILE",
		"• Do not blindly trust the first voice or any red [ECHO LABEL] screen — machines can reorder footage or suggest wrong codes.\n• Open CASE FILE (top-right button or Tab) to compare claims against physical anchors: embossed notches, broken-circle seals, mechanical printer counters, and paper registers."],
		["3. SOLVE & DECIDE (SOLO OR LOCAL WI-FI)",
		"• Solo (Experiment 017): Solve 12 escalating mystery Echoes and choose from 7 endings. If stuck, tap 'Need a Hint?' inside any puzzle.\n• Multiplayer (2–5 Friends on Same Wi-Fi): Host a room, share your local IP, compare conflicting observations on the shared Evidence Board, and vote together."]
	]

	for st in steps:
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, true))
		vb.add_child(box)
		var svb := VBoxContainer.new()
		svb.add_theme_constant_override("separation", 4)
		box.add_child(svb)
		var sh := Label.new()
		sh.text = str(st[0])
		sh.add_theme_font_size_override("font_size", 13)
		sh.add_theme_color_override("font_color", UITheme.COL_TEXT)
		svb.add_child(sh)
		var sb := Label.new()
		sb.text = str(st[1])
		sb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sb.add_theme_font_size_override("font_size", 12)
		sb.add_theme_color_override("font_color", UITheme.COL_MUTED)
		svb.add_child(sb)

	_modal_layer.add_child(card)
	_modal_layer.visible = true
	if is_instance_valid(_menu_card):
		_menu_card.visible = false

func _make_mode_card(badge_txt: String, title_txt: String, sub_txt: String, is_primary: bool, cb: Callable) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(540, 84)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.18, 0.04, 0.05, 0.84) if is_primary else Color(0.06, 0.065, 0.08, 0.80)
	normal.border_color = Color(0.92, 0.22, 0.24, 0.92) if is_primary else Color(0.32, 0.35, 0.42, 0.65)
	normal.border_width_left = 4 if is_primary else 2
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 1
	normal.corner_radius_top_left = 8
	normal.corner_radius_top_right = 8
	normal.corner_radius_bottom_left = 8
	normal.corner_radius_bottom_right = 8
	var hover := normal.duplicate()
	hover.bg_color = Color(0.28, 0.06, 0.075, 0.94) if is_primary else Color(0.11, 0.12, 0.15, 0.92)
	hover.border_color = Color(1.0, 0.34, 0.36, 1.0) if is_primary else Color(0.75, 0.78, 0.86, 0.9)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", hover)

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 18)
	pad.add_theme_constant_override("margin_right", 16)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 10)
	btn.add_child(pad)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 3)
	pad.add_child(vb)

	var b_lbl := Label.new()
	b_lbl.text = badge_txt
	b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_lbl.add_theme_font_size_override("font_size", 10)
	b_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI if is_primary else UITheme.COL_OK)
	vb.add_child(b_lbl)

	var t_lbl := Label.new()
	t_lbl.text = title_txt
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_lbl.add_theme_font_size_override("font_size", 17)
	t_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vb.add_child(t_lbl)

	var s_lbl := Label.new()
	s_lbl.text = sub_txt
	s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_lbl.add_theme_font_size_override("font_size", 12)
	s_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	vb.add_child(s_lbl)

	btn.pressed.connect(cb)
	return btn

func _launch_first_time_intro() -> void:
	GameManager.play_intro_cinematic(true)
