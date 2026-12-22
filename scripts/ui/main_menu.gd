extends Node3D

# Cinematic Noir Main Menu for ECHOES OF THE UNSEEN
# Frameless left-aligned navigation over a smooth left-to-right obsidian gradient scrim,
# letting the live 3D Room 404 breathe behind the typography.

var _bg_camera: Camera3D
var _time: float = 0.0
var _primary_box: VBoxContainer
var _mp_sub_box: VBoxContainer
var _continue_btn: Button
var _profile_btn: Button
var _notice_lbl: Label
var _menu_card: Control
var _modal_layer: CenterContainer
var _fade_rect: ColorRect
var _require_name_modal: bool = false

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

	# Require every player to enter their display name once after downloading the game
	# so friends always see real names above characters in Local Wi-Fi Multiplayer.
	if DisplayServer.get_name() != "headless" and is_instance_valid(SettingsManager) and not bool(SettingsManager.get_setting("name_confirmed", false)):
		call_deferred("_open_player_name_modal", true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(_modal_layer) and _modal_layer.visible:
			if _require_name_modal:
				return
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
	margin.add_theme_constant_override("margin_left", 44)
	margin.add_theme_constant_override("margin_right", 44)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 22)
	canvas.add_child(margin)

	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 16)
	margin.add_child(page)

	# --- Clean Top Bar: Brand Logo + Title on Left, Utility Pills on Right ---
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	page.add_child(top_bar)

	var brand_row := HBoxContainer.new()
	brand_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand_row.add_theme_constant_override("separation", 14)
	top_bar.add_child(brand_row)

	var logo_tex := load("res://assets/icons/icon_192.png")
	if logo_tex is Texture2D:
		var logo_rect := TextureRect.new()
		logo_rect.texture = logo_tex
		logo_rect.custom_minimum_size = Vector2(54, 54)
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		brand_row.add_child(logo_rect)

	var title_vb := VBoxContainer.new()
	title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	title_vb.add_theme_constant_override("separation", 2)
	brand_row.add_child(title_vb)

	var title := Label.new()
	title.text = "E C H O E S   O F   T H E   U N S E E N"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UITheme.COL_TEXT)
	title_vb.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "● REC  04:04   //   MYSTERY & DEDUCTION THRILLER   •   NO GORE • NO JUMP-SCARES"
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	title_vb.add_child(subtitle)

	var top_utils := HBoxContainer.new()
	top_utils.alignment = BoxContainer.ALIGNMENT_END
	top_utils.add_theme_constant_override("separation", 8)
	top_bar.add_child(top_utils)

	_profile_btn = Button.new()
	_profile_btn.text = "PLAYER: %s" % str(SettingsManager.get_setting("player_alias", "Sleeper")).to_upper()
	UITheme.style_button(_profile_btn, false, 38.0)
	_profile_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_open_player_name_modal(false)
	)
	top_utils.add_child(_profile_btn)

	var howto_btn := Button.new()
	howto_btn.text = "How to Play"
	UITheme.style_button(howto_btn, false, 38.0)
	howto_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_open_how_to_play()
	)
	top_utils.add_child(howto_btn)

	var intro_btn := Button.new()
	intro_btn.text = "Intro Film"
	UITheme.style_button(intro_btn, false, 38.0)
	intro_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_transition_and_call(func() -> void: GameManager.play_intro_cinematic(false))
	)
	top_utils.add_child(intro_btn)

	var settings_btn := Button.new()
	settings_btn.text = "Settings"
	UITheme.style_button(settings_btn, false, 38.0)
	settings_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_open_settings()
	)
	top_utils.add_child(settings_btn)

	var exit_btn := Button.new()
	exit_btn.text = "Exit"
	UITheme.style_button(exit_btn, false, 38.0)
	exit_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		get_tree().quit()
	)
	top_utils.add_child(exit_btn)

	# --- Main Center Stage (Hidden automatically when a modal opens) ---
	var outer := VBoxContainer.new()
	_menu_card = outer
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.alignment = BoxContainer.ALIGNMENT_CENTER
	outer.add_theme_constant_override("separation", 12)
	page.add_child(outer)

	_notice_lbl = Label.new()
	_notice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_lbl.add_theme_font_size_override("font_size", 13)
	_notice_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	_notice_lbl.visible = false
	outer.add_child(_notice_lbl)

	# --- Primary View: 3 Side-by-Side Illustrated Poster Mode Cards ---
	_primary_box = VBoxContainer.new()
	_primary_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_primary_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_primary_box.add_theme_constant_override("separation", 12)
	outer.add_child(_primary_box)

	var tagline := Label.new()
	tagline.text = "CHOOSE HOW TO INVESTIGATE  —  VOICES CAN LIE. PHYSICAL PROOF NEVER DOES."
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.add_theme_font_size_override("font_size", 12)
	tagline.add_theme_color_override("font_color", UITheme.COL_MUTED)
	_primary_box.add_child(tagline)

	var cards_row := HBoxContainer.new()
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_row.add_theme_constant_override("separation", 18)
	_primary_box.add_child(cards_row)

	var camp_run := CampaignSave.load_run() if CampaignSave.has_run() else null
	var story_badge := "SAVED  •  ECHO %02d / 12" % clampi(camp_run.chapter, 1, 12) if camp_run != null else "SOLO OFFLINE  •  12 ECHOES"
	var story_cta := "▶  CONTINUE ECHO %02d" % clampi(camp_run.chapter, 1, 12) if camp_run != null else "▶  PLAY STORY"
	cards_row.add_child(_make_poster_card(
		"res://assets/intro/facility_entry.jpg",
		story_badge,
		"THE LAST WITNESS",
		"Recover five witness recordings before ECHO resets the facility. The first recording contains your own voice.",
		story_cta,
		true,
		func() -> void:
			AudioEngine.play_sfx("ui_click", -5.0)
			_open_campaign_menu()
	))

	cards_row.add_child(_make_poster_card(
		"res://assets/intro/shot_06_printer_chairs.jpg",
		"2–5 FRIENDS  •  SAME WI-FI",
		"THE TRUST EXPERIMENT",
		"3 fast phases over local Wi-Fi: get a secret role & clock clue, debate contradictions, and vote out the liar.",
		"PLAY WITH FRIENDS",
		false,
		func() -> void:
			AudioEngine.play_sfx("ui_click", -5.0)
			_show_multiplayer_submenu(true)
	))

	cards_row.add_child(_make_poster_card(
		"res://assets/intro/isolation_phone.jpg",
		"SHORT DEMO  •  OFFLINE",
		"ROOM 404 PROLOGUE",
		"A compact standalone mystery inside one locked room with a ringing rotary phone and radio clues.",
		"PLAY PROLOGUE",
		false,
		func() -> void:
			AudioEngine.play_sfx("ui_click", -5.0)
			if SaveManager.has_active_run():
				_open_confirm_new_game()
			else:
				_transition_and_call(func() -> void: GameManager.start_single_player_new())
	))

	# --- Prequel Story Banner: MARA'S NIGHT — THE 2009 SHUTDOWN (5 Echoes) ---
	var mara_run := CampaignSave.load_run("mara") if CampaignSave.has_run("mara") else null
	var mara_cta := "▶  CONTINUE ECHO %02d/05" % clampi(mara_run.chapter, 1, 5) if mara_run != null else "▶  PLAY PREQUEL"
	_primary_box.add_child(_make_prequel_banner(
		"res://assets/intro/shot_02_mara_archive.jpg",
		"PREQUEL STORY  •  5 ECHOES  •  11 JAN 2009",
		"MARA'S NIGHT — THE 2009 SHUTDOWN",
		"Play as Mara Orlov the night Experiment 017 collapsed. Smuggle the five paper files out while ECHO locks doors and re-cuts cameras.",
		mara_cta,
		func() -> void:
			AudioEngine.play_sfx("ui_click", -5.0)
			_open_mara_menu()
	))

	_continue_btn = Button.new()
	_continue_btn.text = "▶  Continue Saved Room 404 Prologue"
	_continue_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_continue_btn, false, 36.0)
	_continue_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_transition_and_call(func() -> void: GameManager.start_single_player_continue())
	)
	_primary_box.add_child(_continue_btn)
	_refresh_continue_visibility()

	# --- Multiplayer Submenu: 2 Illustrated Poster Cards (Host / Join) ---
	_mp_sub_box = VBoxContainer.new()
	_mp_sub_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mp_sub_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_mp_sub_box.add_theme_constant_override("separation", 14)
	_mp_sub_box.visible = false
	outer.add_child(_mp_sub_box)

	var mp_header := Label.new()
	mp_header.text = "LOCAL WI-FI MULTIPLAYER  //  THE TRUST EXPERIMENT (2–5 PLAYERS ON SAME WI-FI)"
	mp_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mp_header.add_theme_font_size_override("font_size", 12)
	mp_header.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	_mp_sub_box.add_child(mp_header)

	var mp_cards := HBoxContainer.new()
	mp_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mp_cards.add_theme_constant_override("separation", 20)
	_mp_sub_box.add_child(mp_cards)

	mp_cards.add_child(_make_poster_card(
		"res://assets/intro/shot_01_dr_vale.jpg",
		"CREATE A SESSION",
		"HOST LOCAL WI-FI GAME",
		"Start a private local server on your device and share your Wi-Fi IP address & Room Code with friends.",
		"HOST GAME",
		true,
		func() -> void:
			AudioEngine.play_sfx("ui_click", -5.0)
			_open_lobby_modal(true)
	))

	mp_cards.add_child(_make_poster_card(
		"res://assets/intro/shot_05_the_double.jpg",
		"CONNECT TO HOST",
		"JOIN LOCAL WI-FI GAME",
		"Enter your friend's local Wi-Fi IP address and port to join their room and receive your secret role.",
		"JOIN GAME",
		false,
		func() -> void:
			AudioEngine.play_sfx("ui_click", -5.0)
			_open_lobby_modal(false)
	))

	var back_btn := Button.new()
	back_btn.text = "← Back to Game Modes"
	back_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(back_btn, false, 40.0)
	back_btn.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_show_multiplayer_submenu(false)
	)
	_mp_sub_box.add_child(back_btn)

	var footer_lbl := Label.new()
	footer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_lbl.text = "THINKING-FIRST DETECTIVE THRILLER   •   OFFLINE SOLO & LOCAL WI-FI   •   NO ACCOUNT REQUIRED"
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
	hdr.text = "THE LAST WITNESS — 5-ACT INVESTIGATION"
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
	var controls := "Walk with your left thumb. Swipe on the right to look, or tap a nearby clue on that side to inspect it. Tap Case File to replay a witness." if SettingsManager.should_show_touch_controls() else "Inspect objects with E. Press Tab to replay a witness in your Case File."
	info.text = "Recover five witness recordings before ECHO resets the facility. %s Endings found: %d/7." % [controls, endings.size()]
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 13)
	info.add_theme_color_override("font_color", UITheme.COL_MUTED)
	vb.add_child(info)

	if CampaignSave.has_run():
		var saved := CampaignSave.load_run()
		var lap_idx := saved.chapter if saved != null else 1
		var cont := Button.new()
		var saved_chapter := ChapterLibrary.get_chapter(lap_idx)
		cont.text = "Continue Investigation (Act %d — Echo %02d)" % [int(saved_chapter.get("act", 1)), lap_idx]
		UITheme.style_button(cont, true, 46.0)
		cont.pressed.connect(func() -> void:
			AudioEngine.play_sfx("ui_click", -5.0)
			_clear_modal()
			_transition_and_call(func() -> void: GameManager.start_campaign_continue())
		)
		vb.add_child(cont)

	var start_new := Button.new()
	start_new.text = "Start Investigation (Act 1 — The Room That Remembers You)"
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
	intro.text = "THE LAST WITNESS is a first-person mystery thriller. Recover five recordings, compare every claim with physical evidence, and decide whether ECHO deserves to survive."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 13)
	intro.add_theme_color_override("font_color", UITheme.COL_OK)
	vb.add_child(intro)

	var steps: Array[Array] = [
		["1. FOLLOW THE CASE",
		"• Android: Drag the left thumbstick to walk, drag the right side of the screen to look around, aim the center dot at any object, and tap the red action button.\n• PC: WASD to move, Mouse to look, E to interact, Tab for Case File, Esc for Menu.\n• Phones, radios, intercoms, and speakers answer back with spoken voice clues."],
		["2. VERIFY IN YOUR CASE FILE",
		"• Do not blindly trust the first voice or any red [ECHO LABEL] screen — machines can reorder footage or suggest wrong codes.\n• Open CASE FILE (top-right button or Tab) to compare claims against physical anchors: embossed notches, broken-circle seals, mechanical printer counters, and paper registers."],
		["3. COMPLETE STORY TASKS & DECIDE (SOLO OR LOCAL WI-FI)",
		"• Solo Stories (The Last Witness & Mara's Night): Follow the red beacon, complete hands-on Story Tasks (flip breakers, pull bolts, verify tapes) with zero frustrating riddles, and choose your ending.\n• Multiplayer (2–5 Friends on Same Wi-Fi): Host a room, share your local IP, compare conflicting clock clues, and vote out the liar."]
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

func _make_poster_card(img_path: String, badge_txt: String, title_txt: String, desc_txt: String, cta_txt: String, is_featured: bool, cb: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(300, 390)

	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.055, 0.07, 0.92)
	st.border_color = Color(0.92, 0.22, 0.24, 0.95) if is_featured else Color(0.30, 0.33, 0.40, 0.72)
	st.set_border_width_all(2 if is_featured else 1)
	st.set_corner_radius_all(12)
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	st.shadow_size = 14
	st.content_margin_left = 0
	st.content_margin_right = 0
	st.content_margin_top = 0
	st.content_margin_bottom = 0
	card.add_theme_stylebox_override("panel", st)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	card.add_child(vb)

	# Top Illustrated Artwork Banner
	var art_wrap := Control.new()
	art_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art_wrap.custom_minimum_size = Vector2(0, 190)
	art_wrap.clip_contents = true
	vb.add_child(art_wrap)

	var tex := load(img_path)
	if tex is Texture2D:
		var tr := TextureRect.new()
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_wrap.add_child(tr)

	# Subtle dark bottom fade into card body
	var grad_rect := ColorRect.new()
	grad_rect.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	grad_rect.offset_top = -48.0
	grad_rect.color = Color(0.05, 0.055, 0.07, 0.72)
	grad_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_wrap.add_child(grad_rect)

	# Top-left Badge Pill floating on artwork
	var badge_panel := PanelContainer.new()
	badge_panel.position = Vector2(14, 14)
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bst := StyleBoxFlat.new()
	bst.bg_color = Color(0.75, 0.12, 0.14, 0.92) if is_featured else Color(0.07, 0.08, 0.11, 0.88)
	bst.border_color = Color(1.0, 0.42, 0.44, 0.65) if is_featured else Color(0.55, 0.60, 0.68, 0.5)
	bst.set_border_width_all(1)
	bst.set_corner_radius_all(5)
	bst.content_margin_left = 10
	bst.content_margin_right = 10
	bst.content_margin_top = 4
	bst.content_margin_bottom = 4
	badge_panel.add_theme_stylebox_override("panel", bst)
	art_wrap.add_child(badge_panel)

	var b_lbl := Label.new()
	b_lbl.text = badge_txt
	b_lbl.add_theme_font_size_override("font_size", 10)
	b_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	badge_panel.add_child(b_lbl)

	# Bottom Info & CTA Section
	var info_pad := MarginContainer.new()
	info_pad.add_theme_constant_override("margin_left", 18)
	info_pad.add_theme_constant_override("margin_right", 18)
	info_pad.add_theme_constant_override("margin_top", 14)
	info_pad.add_theme_constant_override("margin_bottom", 16)
	vb.add_child(info_pad)

	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 8)
	info_pad.add_child(info_vb)

	var t_lbl := Label.new()
	t_lbl.text = title_txt
	t_lbl.add_theme_font_size_override("font_size", 19)
	t_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	info_vb.add_child(t_lbl)

	var d_lbl := Label.new()
	d_lbl.text = desc_txt
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.custom_minimum_size = Vector2(0, 54)
	d_lbl.add_theme_font_size_override("font_size", 12)
	d_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	info_vb.add_child(d_lbl)

	var cta_btn := Button.new()
	cta_btn.text = cta_txt
	UITheme.style_button(cta_btn, is_featured, 44.0)
	cta_btn.pressed.connect(cb)
	info_vb.add_child(cta_btn)

	return card

func _make_prequel_banner(img_path: String, badge_txt: String, title_txt: String, desc_txt: String, cta_txt: String, cb: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 96)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.055, 0.075, 0.92)
	st.border_color = Color(0.86, 0.36, 0.20, 0.85)
	st.set_border_width_all(1)
	st.border_width_left = 4
	st.set_corner_radius_all(10)
	st.content_margin_left = 12
	st.content_margin_right = 16
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", st)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)

	var tex := load(img_path)
	if tex is Texture2D:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(138, 76)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		row.add_child(tr)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	row.add_child(vb)

	var b_lbl := Label.new()
	b_lbl.text = badge_txt
	b_lbl.add_theme_font_size_override("font_size", 10)
	b_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	vb.add_child(b_lbl)

	var t_lbl := Label.new()
	t_lbl.text = title_txt
	t_lbl.add_theme_font_size_override("font_size", 17)
	t_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vb.add_child(t_lbl)

	var d_lbl := Label.new()
	d_lbl.text = desc_txt
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.add_theme_font_size_override("font_size", 12)
	d_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	vb.add_child(d_lbl)

	var cta_btn := Button.new()
	cta_btn.text = cta_txt
	cta_btn.custom_minimum_size = Vector2(210, 44)
	cta_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(cta_btn, true, 44.0)
	cta_btn.pressed.connect(cb)
	row.add_child(cta_btn)
	return card

func _open_mara_menu() -> void:
	_clear_modal()
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(640, 320)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_ACCENT_HI, true))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	var hdr := Label.new()
	hdr.text = "MARA'S NIGHT — THE 2009 SHUTDOWN (5-ECHO PREQUEL)"
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_size_override("font_size", 17)
	hdr.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	top.add_child(hdr)

	var back := Button.new()
	back.text = "Back"
	UITheme.style_button(back, false, 36.0)
	back.pressed.connect(_clear_modal)
	top.add_child(back)

	var endings := CampaignSave.unlocked_endings("mara")
	var info := Label.new()
	info.text = "11 JAN 2009, 02:41 AM. Play as maintenance engineer Mara Orlov during the collapse of Experiment 017. Separate save slot from The Last Witness. Endings unlocked: %d / 3." % endings.size()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 13)
	info.add_theme_color_override("font_color", UITheme.COL_MUTED)
	vb.add_child(info)

	if CampaignSave.has_run("mara"):
		var saved := CampaignSave.load_run("mara")
		var echo_idx := saved.chapter if saved != null else 1
		var cont := Button.new()
		cont.text = "Continue Mara's Night (Echo %02d / 05)" % echo_idx
		UITheme.style_button(cont, true, 46.0)
		cont.pressed.connect(func() -> void:
			AudioEngine.play_sfx("ui_click", -5.0)
			_clear_modal()
			_transition_and_call(func() -> void: GameManager.start_mara_continue())
		)
		vb.add_child(cont)

	var start_new := Button.new()
	start_new.text = "New Prequel Run (Echo 01 — The Paper Vault)"
	UITheme.style_button(start_new, not CampaignSave.has_run("mara"), 46.0)
	start_new.pressed.connect(func() -> void:
		AudioEngine.play_sfx("ui_click", -5.0)
		_clear_modal()
		_transition_and_call(func() -> void: GameManager.start_mara_new())
	)
	vb.add_child(start_new)

	_modal_layer.add_child(card)
	_modal_layer.visible = true
	if is_instance_valid(_menu_card):
		_menu_card.visible = false

func _launch_first_time_intro() -> void:
	GameManager.play_intro_cinematic(true)

func _open_player_name_modal(mandatory: bool) -> void:
	_clear_modal()
	_require_name_modal = mandatory

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(580, 310)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(false, UITheme.COL_ACCENT_HI, true))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	var tag := Label.new()
	tag.text = "WELCOME TO ECHOES OF THE UNSEEN  •  PLAYER IDENTITY" if mandatory else "CHANGE PLAYER NAME"
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	top.add_child(tag)

	if not mandatory:
		var close_btn := Button.new()
		close_btn.text = "Cancel"
		UITheme.style_button(close_btn, false, 34.0)
		close_btn.pressed.connect(func() -> void:
			_require_name_modal = false
			_clear_modal()
		)
		top.add_child(close_btn)

	var hdr := Label.new()
	hdr.text = "ENTER YOUR NAME"
	hdr.add_theme_font_size_override("font_size", 24)
	hdr.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vb.add_child(hdr)

	var desc := Label.new()
	desc.text = "Your friends will see this name above your character and in the lobby when playing Local Wi-Fi Multiplayer (2–5 players)."
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", UITheme.COL_MUTED)
	vb.add_child(desc)

	var current_alias := str(SettingsManager.get_setting("player_alias", "Sleeper"))
	var name_input := LineEdit.new()
	name_input.text = "" if (mandatory and current_alias == "Sleeper") else current_alias
	name_input.placeholder_text = "Type your name (e.g. Alex, Sara, Rohan)..."
	name_input.max_length = 16
	name_input.custom_minimum_size = Vector2(0, 48)
	UITheme.style_input(name_input)
	vb.add_child(name_input)

	var err_lbl := Label.new()
	err_lbl.text = ""
	err_lbl.visible = false
	err_lbl.add_theme_font_size_override("font_size", 12)
	err_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	vb.add_child(err_lbl)

	var save_fn := func() -> void:
		var clean := name_input.text.strip_edges()
		if clean.length() < 2:
			AudioEngine.play_sfx("door_locked", -4.0)
			err_lbl.text = "Please enter a name with at least 2 letters so your friends recognize you."
			err_lbl.visible = true
			return
		if clean.to_lower() == "sleeper" and mandatory:
			AudioEngine.play_sfx("door_locked", -4.0)
			err_lbl.text = "Please enter your real name or nickname instead of 'Sleeper'."
			err_lbl.visible = true
			return
		AudioEngine.play_sfx("ui_click", -3.0)
		SettingsManager.set_setting("player_alias", clean)
		SettingsManager.set_setting("name_confirmed", true)
		_require_name_modal = false
		if is_instance_valid(_profile_btn):
			_profile_btn.text = "PLAYER: %s" % clean.to_upper()
		_clear_modal()

	name_input.text_submitted.connect(func(_t: String) -> void: save_fn.call())

	var save_btn := Button.new()
	save_btn.text = "✓  SAVE MY NAME & ENTER" if mandatory else "✓  UPDATE NAME"
	save_btn.custom_minimum_size = Vector2(0, 48)
	UITheme.style_button(save_btn, true, 48.0)
	save_btn.pressed.connect(save_fn)
	vb.add_child(save_btn)

	_modal_layer.add_child(card)
	_modal_layer.visible = true
	if is_instance_valid(_menu_card):
		_menu_card.visible = false
	name_input.grab_focus()
