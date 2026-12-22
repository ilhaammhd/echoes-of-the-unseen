extends Node3D
## Thin scene coordinator for scenes/main.tscn.
## Composes RoomController + GameHud + either SinglePlayerSession or MultiplayerSession.
## Enforces real SceneTree pausing in single-player while keeping multiplayer live.

var world: RoomController = null
var chapter_world: ChapterWorld = null
var hud: GameHud
var sp_session: SinglePlayerSession = null
var campaign_session: CampaignSession = null
var mp_session: MultiplayerSession = null
var mp_hud: MultiplayerHUD = null
var _is_multiplayer: bool = false
var _is_campaign: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_is_multiplayer = (GameManager.current_mode == GameManager.Mode.MULTIPLAYER)
	_is_campaign = (GameManager.current_mode == GameManager.Mode.CAMPAIGN)

	if _is_multiplayer and not GameManager.is_valid_multiplayer_session():
		GameManager.return_to_main_menu("Multiplayer session invalid or disconnected.")
		return

	if _is_campaign:
		chapter_world = ChapterWorld.new()
		add_child(chapter_world)
	else:
		world = RoomController.new()
		add_child(world)

	hud = GameHud.new()
	add_child(hud)
	hud.touch_move_changed.connect(_on_touch_move)
	hud.touch_look_dragged.connect(_on_touch_look)
	hud.touch_interact_pressed.connect(_on_touch_interact)
	hud.pause_pressed.connect(func() -> void: _toggle_pause_menu(true))
	hud.drawer_pressed.connect(_on_drawer_pressed)
	hud.camera_toggle_pressed.connect(_on_camera_toggle)
	hud.resume_requested.connect(func() -> void: _toggle_pause_menu(false))
	hud.exit_requested.connect(_exit_to_title)
	hud.ending_new_game_requested.connect(func() -> void:
		if _is_campaign:
			GameManager.start_campaign_new()
		else:
			GameManager.start_single_player_new()
	)
	hud.ending_menu_requested.connect(func() -> void: GameManager.return_to_main_menu())

	SettingsManager.settings_changed.connect(_on_settings_changed)
	AudioEngine.start_ambience()

	if _is_multiplayer:
		mp_session = MultiplayerSession.new()
		add_child(mp_session)
		mp_session.setup(world, hud)
		mp_session.drawer_open_requested.connect(func() -> void: _toggle_mp_drawer(true))
	elif _is_campaign:
		campaign_session = CampaignSession.new()
		add_child(campaign_session)
		campaign_session.setup(chapter_world, hud, GameManager.campaign_replay_chapter)
	else:
		GameManager.current_mode = GameManager.Mode.SINGLE_PLAYER
		sp_session = SinglePlayerSession.new()
		add_child(sp_session)
		sp_session.setup(world, hud)

	if not SettingsManager.should_show_touch_controls():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _exit_tree() -> void:
	get_tree().paused = false
	if SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.disconnect(_on_settings_changed)

func _on_settings_changed(_category: String) -> void:
	if is_instance_valid(world):
		world.apply_shadow_setting()
	if is_instance_valid(chapter_world):
		chapter_world.apply_shadow_setting()

func _on_drawer_pressed() -> void:
	if _is_campaign and is_instance_valid(campaign_session):
		campaign_session.toggle_journal()
	elif _is_multiplayer:
		_toggle_mp_drawer(not hud.is_drawer_open())

func _get_active_controller() -> Node:
	if _is_multiplayer and is_instance_valid(mp_session):
		return mp_session.get_local_controller()
	if _is_campaign and is_instance_valid(campaign_session):
		return campaign_session.get_local_controller()
	if is_instance_valid(sp_session):
		return sp_session.get_local_controller()
	return null

func _set_controls_locked(locked: bool) -> void:
	if _is_multiplayer and is_instance_valid(mp_session):
		mp_session.set_controls_locked(locked)
	elif _is_campaign and is_instance_valid(campaign_session):
		campaign_session.set_controls_locked(locked)
	elif is_instance_valid(sp_session):
		sp_session.set_controls_locked(locked)

func _on_touch_move(v: Vector2) -> void:
	var ctrl := _get_active_controller()
	if ctrl and ctrl.has_method("set_touch_move_vector"):
		ctrl.set_touch_move_vector(v)

func _on_touch_look(d: Vector2) -> void:
	var ctrl := _get_active_controller()
	if ctrl and ctrl.has_method("apply_touch_look"):
		ctrl.apply_touch_look(d)

func _on_touch_interact() -> void:
	var ctrl := _get_active_controller()
	if ctrl and ctrl.has_method("trigger_interact"):
		ctrl.trigger_interact()

func _on_camera_toggle() -> void:
	var ctrl := _get_active_controller()
	if ctrl and ctrl.has_method("cycle_camera_mode"):
		var lbl := str(ctrl.cycle_camera_mode())
		if is_instance_valid(hud) and is_instance_valid(hud.touch_controls):
			hud.touch_controls.set_camera_mode_label(lbl)

func _toggle_pause_menu(open: bool) -> void:
	if hud.is_ending_open():
		return
	if open and hud.is_drawer_open():
		_toggle_mp_drawer(false)
	_set_controls_locked(open)
	if not _is_multiplayer:
		get_tree().paused = open
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		hud.open_pause_menu(_is_multiplayer)
	else:
		hud.close_pause_menu()
		if not SettingsManager.should_show_touch_controls():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _toggle_mp_drawer(open: bool) -> void:
	if not _is_multiplayer or hud.is_ending_open():
		return
	if open and hud.is_pause_open():
		_toggle_pause_menu(false)
	_set_controls_locked(open)
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if not is_instance_valid(mp_hud):
			mp_hud = MultiplayerHUD.new()
			mp_hud.closed.connect(func() -> void: _toggle_mp_drawer(false))
			mp_hud.exit_to_menu_requested.connect(_exit_to_title)
		else:
			mp_hud.refresh_all()
		hud.open_drawer(mp_hud)
	else:
		hud.close_drawer()
		if not SettingsManager.should_show_touch_controls():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_to_title() -> void:
	if is_instance_valid(VoiceManager):
		VoiceManager.stop()
	get_tree().paused = false
	if _is_campaign and is_instance_valid(campaign_session):
		campaign_session.save_before_exit()
	elif not _is_multiplayer and is_instance_valid(sp_session):
		sp_session.save_before_exit()
	GameManager.return_to_main_menu()

func _unhandled_input(event: InputEvent) -> void:
	if hud.is_ending_open():
		return
	if event.is_action_pressed("ui_cancel"):
		if _is_campaign and is_instance_valid(campaign_session) and campaign_session.has_open_modal():
			campaign_session._close_modal()
		elif hud.is_drawer_open():
			_toggle_mp_drawer(false)
		else:
			_toggle_pause_menu(not hud.is_pause_open())
	elif event.is_action_pressed("toggle_mp_drawer"):
		if _is_campaign and is_instance_valid(campaign_session) and not hud.is_pause_open():
			campaign_session.toggle_journal()
		elif _is_multiplayer:
			_toggle_mp_drawer(not hud.is_drawer_open())
	elif event is InputEventMouseButton and event.pressed:
		if not hud.is_pause_open() and not hud.is_drawer_open() and not SettingsManager.should_show_touch_controls():
			if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
