extends Node3D
## 60-Second Cinematic Opening Film: "EXPERIMENT 017 — THE INVITATION"
## Real-time 3D + 2.5D hybrid sequence built for Godot 4.3 GL Compatibility (Android & Windows).
## Runs 100% offline with 7 neural studio voice tracks, synchronized SFX, CCTV shader,
## cinema letterbox bars, Skip button, and first-launch persistence.

const TOTAL_DURATION := 60.0
const CCTV_SHADER := preload("res://assets/shaders/cctv_overlay.gdshader")

# Storyboard timing cues (seconds)
const CUES: Array[Dictionary] = [
	{"t": 0.4,  "act": 0, "speaker": "NARRATOR",   "text": "We believed memories could be rewritten. We were wrong.", "clip": "res://assets/audio/intro/intro_01_2009.mp3", "sfx": "radio_static", "cam": "CAM-04 // 2009.10.17  03:14:08"},
	{"t": 8.2,  "act": 1, "speaker": "NARRATOR",   "text": "Experiment 017 was terminated. At least, that's what the records said.", "clip": "res://assets/audio/intro/intro_02_terminated.mp3", "sfx": "mirror_glitch", "cam": "CAM-04 // ERR: TIMECODE CONFLICT"},
	{"t": 16.2, "act": 2, "speaker": "INVITATION", "text": "You have forgotten something important. Come alone.", "clip": "res://assets/audio/intro/intro_03_invitation.mp3", "sfx": "ui_click", "cam": "YEARS LATER // ARCHIVE ENVELOPE"},
	{"t": 24.2, "act": 3, "speaker": "VOICE",      "text": "You've been here before.", "clip": "res://assets/audio/intro/intro_04_been_here.mp3", "sfx": "door_creak", "cam": "SECTOR B // ENTRY THRESHOLD"},
	{"t": 32.2, "act": 4, "speaker": "NARRATOR",   "text": "What you see may not be real. What you remember may never have happened.", "clip": "res://assets/audio/intro/intro_05_not_real.mp3", "sfx": "loop_warp", "cam": "RECONSTRUCTION // OVERLAY ACTIVE"},
	{"t": 43.2, "act": 5, "speaker": "TELEPHONE",  "text": "Listen carefully. Whatever happens next, do not trust the person who tells you how to escape.", "clip": "res://assets/audio/intro/intro_06_telephone.mp3", "sfx": "phone_ring", "cam": "ISOLATION CHAMBER // 04:04"},
	{"t": 53.2, "act": 6, "speaker": "ECHO",       "text": "Subject identified. Previous attempts: 16. Initiating attempt 17.", "clip": "res://assets/audio/intro/intro_07_computer.mp3", "sfx": "vote_chime", "cam": "ECHO SYSTEM // ATTEMPT 17"}
]

var _elapsed: float = 0.0
var _next_cue_idx: int = 0
var _current_act: int = 0
var _finished: bool = false
var _step_sfx_timer: float = 0.0
var _phone_ring_timer: float = 0.0

var _camera: Camera3D
var _main_light: OmniLight3D
var _emergency_light: OmniLight3D
var _envelope_root: Node3D
var _isolation_root: Node3D
var _facility_root: Node3D
var _voice_player: AudioStreamPlayer

# 2D Cinema & Overlay UI
var _art_layer: TextureRect
var _tex_entry: Texture2D
var _tex_corridor: Texture2D
var _tex_logo: Texture2D
var _cctv_mat: ShaderMaterial
var _fade_rect: ColorRect
var _cam_lbl: Label
var _title_card_lbl: Label
var _subtitle_panel: PanelContainer
var _speaker_lbl: Label
var _subtitle_lbl: Label
var _progress_bar: ColorRect

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(VoiceManager):
		VoiceManager.stop()
	_tex_entry = load("res://assets/intro/facility_entry.jpg")
	_tex_corridor = load("res://assets/intro/impossible_corridor.jpg")
	_tex_logo = load("res://assets/icons/splash_1280x720.png")

	_build_3d_sets()
	_build_cinema_ui()
	_setup_audio()

	AudioEngine.start_ambience()
	AudioEngine.set_tension_level(0.32)
	if is_instance_valid(MusicDirector):
		MusicDirector.set_mood(MusicDirector.Mood.MYSTERY, 1.5)
	_voice_player.finished.connect(func() -> void:
		if is_instance_valid(MusicDirector):
			MusicDirector.set_voice_ducking(false)
	)

func _setup_audio() -> void:
	_voice_player = AudioStreamPlayer.new()
	var vbus := AudioServer.get_bus_index("Voice")
	_voice_player.bus = "Voice" if vbus != -1 else "Master"
	var vol := float(SettingsManager.get_setting("voice_volume", 0.95)) if is_instance_valid(SettingsManager) else 0.95
	_voice_player.volume_db = linear_to_db(maxf(vol, 0.0001))
	add_child(_voice_player)

func _build_3d_sets() -> void:
	_camera = Camera3D.new()
	_camera.current = true
	_camera.fov = 58.0
	add_child(_camera)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.006, 0.007, 0.010)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.20, 0.22, 0.28)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.02, 0.022, 0.030)
	env.fog_density = 0.025
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_main_light = OmniLight3D.new()
	_main_light.position = Vector3(0.0, 3.2, 0.0)
	_main_light.light_color = Color(0.75, 0.84, 0.96)
	_main_light.light_energy = 1.6
	_main_light.omni_range = 14.0
	add_child(_main_light)

	_emergency_light = OmniLight3D.new()
	_emergency_light.position = Vector3(0.0, 2.8, -2.0)
	_emergency_light.light_color = Color(0.95, 0.10, 0.08)
	_emergency_light.light_energy = 0.0
	_emergency_light.omni_range = 14.0
	add_child(_emergency_light)

	# --- SET A: 2009 Underground Experiment 017 Chamber (5 Chairs + Participants + Scientists) ---
	_facility_root = Node3D.new()
	add_child(_facility_root)
	var mat_conc := _tex_mat("concrete", Color(0.7, 0.72, 0.78), 0.85, Vector3(3.0, 1.5, 1.0))
	var mat_tile := _tex_mat("floor_tile", Color(0.65, 0.68, 0.72), 0.75, Vector3(4.0, 4.0, 1.0))
	_box(_facility_root, Vector3(0, -0.15, 0), Vector3(12, 0.3, 12), mat_tile)
	_box(_facility_root, Vector3(0, 3.8, 0), Vector3(12, 0.2, 12), mat_conc)
	_box(_facility_root, Vector3(0, 1.9, -6), Vector3(12, 3.8, 0.2), mat_conc)
	_box(_facility_root, Vector3(-6, 1.9, 0), Vector3(0.2, 3.8, 12), mat_conc)
	_box(_facility_root, Vector3(6, 1.9, 0), Vector3(0.2, 3.8, 12), mat_conc)

	var chair_mat := _flat_mat(Color(0.26, 0.08, 0.09), 0.6)
	var sil_mat := _flat_mat(Color(0.08, 0.09, 0.12), 0.5)
	var lab_mat := _flat_mat(Color(0.72, 0.74, 0.78), 0.7)
	for i in range(5):
		var ang := deg_to_rad(-64.0 + float(i) * 32.0)
		var pos := Vector3(sin(ang) * 2.7, 0.0, -cos(ang) * 2.4)
		_box(_facility_root, pos + Vector3(0, 0.45, 0), Vector3(0.55, 0.08, 0.55), chair_mat)
		_box(_facility_root, pos + Vector3(0, 0.82, -0.24), Vector3(0.55, 0.75, 0.08), chair_mat)
		# Participant silhouette seated in 2009 acts
		var p := _silhouette(pos + Vector3(0, 0.32, 0), sil_mat)
		p.name = "Participant_%d" % i
		_facility_root.add_child(p)
	# Two scientists behind observation glass
	_facility_root.add_child(_silhouette(Vector3(-1.4, 0.0, -4.8), lab_mat))
	_facility_root.add_child(_silhouette(Vector3(1.5, 0.0, -4.8), lab_mat))

	var sign_017 := Label3D.new()
	sign_017.text = "PROJECT ECHO  //  EXPERIMENT 017"
	sign_017.position = Vector3(0, 3.1, -5.85)
	sign_017.font_size = 56
	sign_017.modulate = Color(0.92, 0.22, 0.22)
	_facility_root.add_child(sign_017)

	# --- SET B: Mysterious Black Envelope & Invitation Card (Act 2: 00:16–00:24) ---
	_envelope_root = Node3D.new()
	_envelope_root.position = Vector3(0, 0, -25.0)
	add_child(_envelope_root)
	var desk_mat := _tex_mat("walnut_wood", Color(0.7, 0.66, 0.62), 0.55, Vector3(2.0, 2.0, 1.0))
	_box(_envelope_root, Vector3(0, 0.0, 0), Vector3(4.0, 0.1, 3.0), desk_mat)
	_box(_envelope_root, Vector3(0, 0.07, 0.0), Vector3(0.92, 0.03, 0.62), _flat_mat(Color(0.03, 0.032, 0.04), 0.45))
	var seal_mat := _flat_mat(Color(0.76, 0.09, 0.11), 0.35)
	seal_mat.emission_enabled = true
	seal_mat.emission = Color(0.55, 0.06, 0.08)
	_box(_envelope_root, Vector3(0, 0.095, 0.0), Vector3(0.14, 0.025, 0.14), seal_mat)
	var card_lbl := Label3D.new()
	card_lbl.text = "YOU HAVE FORGOTTEN\nSOMETHING IMPORTANT.\n\nCOME ALONE."
	card_lbl.position = Vector3(0, 0.10, -0.58)
	card_lbl.rotation.x = deg_to_rad(-90.0)
	card_lbl.font_size = 38
	card_lbl.modulate = Color(0.92, 0.90, 0.86)
	_envelope_root.add_child(card_lbl)
	var env_spot := OmniLight3D.new()
	env_spot.position = Vector3(0.0, 1.4, -0.2)
	env_spot.light_color = Color(0.95, 0.86, 0.72)
	env_spot.light_energy = 1.8
	env_spot.omni_range = 4.5
	_envelope_root.add_child(env_spot)

	# --- SET C: Locked Isolation Room + Ringing Rotary Telephone (Act 5: 00:43–00:53) ---
	_isolation_root = Node3D.new()
	_isolation_root.position = Vector3(0, 0, -55.0)
	add_child(_isolation_root)
	_box(_isolation_root, Vector3(0, -0.15, 0), Vector3(8, 0.3, 8), mat_tile)
	_box(_isolation_root, Vector3(0, 3.1, 0), Vector3(8, 0.2, 8), mat_conc)
	_box(_isolation_root, Vector3(0, 1.5, -4), Vector3(8, 3.1, 0.2), mat_conc)
	_box(_isolation_root, Vector3(-4, 1.5, 0), Vector3(0.2, 3.1, 8), mat_conc)
	_box(_isolation_root, Vector3(4, 1.5, 0), Vector3(0.2, 3.1, 8), mat_conc)
	_box(_isolation_root, Vector3(0.0, 0.45, -1.6), Vector3(1.5, 0.9, 0.8), _flat_mat(Color(0.20, 0.21, 0.24), 0.55))
	# Black rotary telephone on table
	_box(_isolation_root, Vector3(0.0, 0.98, -1.6), Vector3(0.38, 0.16, 0.30), _flat_mat(Color(0.04, 0.04, 0.05), 0.35))
	_box(_isolation_root, Vector3(0.0, 1.10, -1.6), Vector3(0.46, 0.06, 0.08), _flat_mat(Color(0.03, 0.03, 0.04), 0.3))
	var iso_light := OmniLight3D.new()
	iso_light.position = Vector3(0.0, 2.6, -1.4)
	iso_light.light_color = Color(0.86, 0.90, 0.98)
	iso_light.light_energy = 1.9
	iso_light.omni_range = 8.0
	_isolation_root.add_child(iso_light)

func _build_cinema_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	# 2.5D Ken Burns artwork & logo layer
	_art_layer = TextureRect.new()
	_art_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art_layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_layer.modulate.a = 0.0
	_art_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_art_layer)

	# Surveillance CRT / scanline shader overlay
	var cctv_rect := ColorRect.new()
	cctv_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	cctv_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cctv_mat = ShaderMaterial.new()
	_cctv_mat.shader = CCTV_SHADER
	cctv_rect.material = _cctv_mat
	canvas.add_child(cctv_rect)

	# Cinema Letterbox Bars (top & bottom)
	var bar_top := ColorRect.new()
	bar_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar_top.offset_bottom = 52.0
	bar_top.color = Color(0, 0, 0, 0.96)
	bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(bar_top)

	var bar_bot := ColorRect.new()
	bar_bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar_bot.offset_top = -52.0
	bar_bot.color = Color(0, 0, 0, 0.96)
	bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(bar_bot)

	# Thin crimson progress line along bottom letterbox edge
	_progress_bar = ColorRect.new()
	_progress_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_progress_bar.offset_top = -3.0
	_progress_bar.offset_bottom = 0.0
	_progress_bar.color = UITheme.COL_ACCENT_HI
	canvas.add_child(_progress_bar)

	# CCTV Timecode HUD (top-left)
	_cam_lbl = Label.new()
	_cam_lbl.position = Vector2(28, 16)
	_cam_lbl.text = "● REC  CAM-04 // 2009.10.17"
	_cam_lbl.add_theme_font_size_override("font_size", 12)
	_cam_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	canvas.add_child(_cam_lbl)

	# Opening Title Card (centered, fades in/out during 00:00-00:05)
	_title_card_lbl = Label.new()
	_title_card_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_title_card_lbl.offset_left = -360
	_title_card_lbl.offset_right = 360
	_title_card_lbl.offset_top = -60
	_title_card_lbl.offset_bottom = 60
	_title_card_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_card_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_card_lbl.text = "EXPERIMENT 017\nTHE INVITATION"
	_title_card_lbl.add_theme_font_size_override("font_size", 28)
	_title_card_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	canvas.add_child(_title_card_lbl)

	# Skip Button (top-right, touch & mouse friendly)
	var skip_btn := Button.new()
	skip_btn.text = "Skip Intro  ▶"
	skip_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	skip_btn.offset_left = -156.0
	skip_btn.offset_right = -22.0
	skip_btn.offset_top = 8.0
	skip_btn.offset_bottom = 44.0
	UITheme.style_button(skip_btn, false, 36.0)
	skip_btn.pressed.connect(_finish_intro)
	canvas.add_child(skip_btn)

	# Subtitle Bar
	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle_panel.offset_left = 180
	_subtitle_panel.offset_right = -180
	_subtitle_panel.offset_top = -138
	_subtitle_panel.offset_bottom = -60
	_subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(false, UITheme.COL_BORDER, true))
	_subtitle_panel.visible = false
	canvas.add_child(_subtitle_panel)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 3)
	_subtitle_panel.add_child(svb)
	_speaker_lbl = Label.new()
	_speaker_lbl.add_theme_font_size_override("font_size", 11)
	_speaker_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	svb.add_child(_speaker_lbl)
	_subtitle_lbl = Label.new()
	_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_lbl.add_theme_font_size_override("font_size", int(SettingsManager.get_setting("subtitle_size", 20)))
	_subtitle_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	svb.add_child(_subtitle_lbl)

	# Master Fade Rect
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0, 0, 0, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_fade_rect)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		_finish_intro()

func _process(delta: float) -> void:
	if _finished:
		return
	_elapsed += delta
	_cctv_mat.set_shader_parameter("time_sec", _elapsed)

	var vp_w := get_viewport().get_visible_rect().size.x
	_progress_bar.offset_right = vp_w * clampf(_elapsed / TOTAL_DURATION, 0.0, 1.0)

	# Trigger storyboard cues
	while _next_cue_idx < CUES.size() and _elapsed >= float(CUES[_next_cue_idx]["t"]):
		_trigger_cue(CUES[_next_cue_idx])
		_next_cue_idx += 1

	_update_visual_act(delta)

	if _elapsed >= TOTAL_DURATION:
		_finish_intro()

func _trigger_cue(cue: Dictionary) -> void:
	_current_act = int(cue["act"])
	_cam_lbl.text = "● REC  " + str(cue["cam"])
	_speaker_lbl.text = str(cue["speaker"])
	_subtitle_lbl.text = str(cue["text"])
	_subtitle_panel.visible = bool(SettingsManager.get_setting("subtitles_enabled", true))

	var sfx := str(cue.get("sfx", ""))
	if not sfx.is_empty():
		AudioEngine.play_sfx(sfx, -4.0)

	if bool(SettingsManager.get_setting("spoken_voices_enabled", true)):
		var stream := load(str(cue["clip"]))
		if stream is AudioStream and is_instance_valid(_voice_player):
			_voice_player.stream = stream
			_voice_player.play()
			if is_instance_valid(MusicDirector):
				MusicDirector.set_voice_ducking(true)

	if is_instance_valid(MusicDirector):
		match _current_act:
			0: MusicDirector.set_mood(MusicDirector.Mood.MYSTERY, 2.0)
			1: MusicDirector.set_mood(MusicDirector.Mood.TENSION, 1.5)
			2, 3: MusicDirector.set_mood(MusicDirector.Mood.SUSPICION, 2.0)
			4: MusicDirector.set_mood(MusicDirector.Mood.BETRAYAL, 1.8)
			5: MusicDirector.set_mood(MusicDirector.Mood.TENSION, 1.8)
			6: MusicDirector.set_mood(MusicDirector.Mood.REVELATION, 2.0)

func _update_visual_act(delta: float) -> void:
	var flash_safe := bool(SettingsManager.get_setting("flash_safe_mode", false))
	var reduce_motion := bool(SettingsManager.get_setting("reduce_motion", false))
	var t := _elapsed

	# Fade-in at 00:00 and fade-out at 00:59
	var fade_a := 0.0
	if t < 1.2:
		fade_a = 1.0 - (t / 1.2)
	elif t > 58.6:
		fade_a = clampf((t - 58.6) / 1.4, 0.0, 1.0)
	_fade_rect.color.a = fade_a

	# Opening title card (00:00–00:04.5)
	_title_card_lbl.modulate.a = clampf(1.0 - absf(t - 2.2) / 2.2, 0.0, 1.0) if t < 4.8 else 0.0

	if t < 8.0:
		# Act 0: 2009 Underground Facility Surveillance Pan
		_art_layer.modulate.a = 0.0
		_cctv_mat.set_shader_parameter("glitch_amount", 0.25 if not flash_safe else 0.05)
		_emergency_light.light_energy = 0.15
		_main_light.light_energy = 1.5
		var pan := (t / 8.0) * 1.4 if not reduce_motion else 0.7
		_camera.position = Vector3(-1.8 + pan, 2.4, 3.6 - pan * 0.4)
		_camera.look_at(Vector3(0.0, 1.1, -2.8), Vector3.UP)

	elif t < 16.0:
		# Act 1: Emergency Lights & Shutdown Failure
		_art_layer.modulate.a = 0.0
		_cctv_mat.set_shader_parameter("glitch_amount", 0.75 if not flash_safe else 0.12)
		var pulse := 0.5 + 0.5 * sin(t * (2.5 if flash_safe else 8.0))
		_emergency_light.light_energy = 0.8 + pulse * 2.4
		_main_light.light_energy = 0.45
		AudioEngine.set_tension_level(0.75)
		var p := (t - 8.0) / 8.0
		_camera.position = Vector3(1.6 - p * 1.8, 2.2, 2.8 - p * 1.2)
		_camera.look_at(Vector3(0.0, 1.2, -3.5), Vector3.UP)

	elif t < 24.0:
		# Act 2: Years Later — Black Envelope & Invitation Card
		_art_layer.modulate.a = 0.0
		_cctv_mat.set_shader_parameter("glitch_amount", 0.0)
		_emergency_light.light_energy = 0.0
		var p := (t - 16.0) / 8.0
		_camera.position = Vector3(0.0, 1.45 - p * 0.45, -24.1 - p * 0.35)
		_camera.look_at(Vector3(0.0, 0.08, -25.25), Vector3.UP)

	elif t < 32.0:
		# Act 3: First-Person Entering Abandoned Facility (uploaded artwork + footsteps + lights off)
		_art_layer.texture = _tex_entry
		var p := (t - 24.0) / 8.0
		_art_layer.modulate.a = clampf(1.0 - maxf(0.0, (p - 0.72) * 3.5), 0.0, 1.0)
		if not reduce_motion:
			var sc := 1.0 + p * 0.12
			_art_layer.scale = Vector2(sc, sc)
			_art_layer.pivot_offset = _art_layer.size * 0.5
		_cctv_mat.set_shader_parameter("glitch_amount", 0.12)
		_step_sfx_timer -= delta
		if _step_sfx_timer <= 0.0 and p < 0.7:
			_step_sfx_timer = 0.85
			AudioEngine.play_footstep()

	elif t < 43.0:
		# Act 4: Impossible Corridors (uploaded mirror corridor) + 5 Empty Chairs glimpses
		var p := (t - 32.0) / 11.0
		_cctv_mat.set_shader_parameter("glitch_amount", 0.45 if not flash_safe else 0.08)
		if p < 0.55:
			_art_layer.texture = _tex_corridor
			_art_layer.modulate.a = 1.0
			if not reduce_motion:
				var sc := 1.02 + p * 0.16
				_art_layer.scale = Vector2(sc, sc)
				_art_layer.pivot_offset = _art_layer.size * 0.5
		else:
			# Cut to 5 EMPTY chairs in the facility ring (hide silhouettes!)
			_art_layer.modulate.a = 0.0
			for i in range(5):
				var node := _facility_root.get_node_or_null("Participant_%d" % i)
				if node:
					node.visible = false
			_main_light.light_energy = 1.2
			_emergency_light.light_energy = 0.9
			_camera.position = Vector3(sin(t * 0.7) * 2.2, 1.5, 2.2)
			_camera.look_at(Vector3(0.0, 0.7, -1.8), Vector3.UP)

	elif t < 53.0:
		# Act 5: Waking up in Locked Isolation Room + Ringing Rotary Telephone
		_art_layer.modulate.a = 0.0
		_cctv_mat.set_shader_parameter("glitch_amount", 0.08)
		var p := (t - 43.0) / 10.0
		_camera.position = Vector3(0.0, 0.85 + p * 0.75, -52.4 - p * 1.1)
		_camera.look_at(Vector3(0.0, 1.02, -56.6), Vector3.UP)
		_phone_ring_timer -= delta
		if _phone_ring_timer <= 0.0 and p < 0.25:
			_phone_ring_timer = 2.4
			AudioEngine.play_sfx("phone_ring", -3.0)

	else:
		# Act 6 (00:53–01:00): Fade to black -> ECHO computerized voice -> Official Logo Reveal
		var p := (t - 53.0) / 7.0
		_art_layer.texture = _tex_logo
		_art_layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_art_layer.scale = Vector2.ONE
		_art_layer.modulate.a = clampf((p - 0.35) * 2.2, 0.0, 1.0)
		_cctv_mat.set_shader_parameter("glitch_amount", 0.0)

func _finish_intro() -> void:
	if _finished:
		return
	_finished = true
	if is_instance_valid(_voice_player) and _voice_player.playing:
		_voice_player.stop()
	if is_instance_valid(SettingsManager):
		SettingsManager.set_setting("intro_watched", true, "general")
	if GameManager.intro_launches_gameplay:
		GameManager.intro_launches_gameplay = false
		GameManager.start_campaign_new()
	else:
		GameManager.return_to_main_menu()

# ------------------------------------------------------------------ 3D helpers

func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _silhouette(pos: Vector3, mat: Material) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	var torso := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.22
	cap.height = 1.35
	torso.mesh = cap
	torso.position = Vector3(0, 0.85, 0)
	torso.material_override = mat
	n.add_child(torso)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.16
	head.mesh = sph
	head.position = Vector3(0, 1.66, 0)
	head.material_override = mat
	n.add_child(head)
	return n

func _tex_mat(id: String, tint: Color, rough: float, uv: Vector3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = ProceduralTextures.get_texture(id)
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_scale = uv
	return m

func _flat_mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m
