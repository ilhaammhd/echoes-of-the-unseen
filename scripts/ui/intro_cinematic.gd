extends Node3D
## 60-Second Cinematic Opening Film: "EXPERIMENT 017 — THE INVITATION"
## Movie-grade 2.5D dual-deck cross-dissolve film compositor using 6 high-resolution
## dark-thriller concept stills, Ken Burns camera motion, CCTV surveillance shader,
## eyelid wake-up transition, 7 studio-mastered neural trailer voices, THE FORGOTTEN ECHO
## adaptive score, cinema letterbox bars, and clean theater-style subtitles.

const TOTAL_DURATION := 60.0
const CCTV_SHADER := preload("res://assets/shaders/cctv_overlay.gdshader")

const CUES: Array[Dictionary] = [
	{"t": 0.5,  "act": 0, "speaker": "NARRATOR",   "text": "We believed memories could be rewritten. We were wrong.", "clip": "res://assets/audio/intro/intro_01_2009.mp3", "sfx": "radio_static", "cam": "CAM-04  //  2009.10.17   03:14:08", "mood": MusicDirector.Mood.MYSTERY},
	{"t": 8.2,  "act": 1, "speaker": "NARRATOR",   "text": "Experiment 017 was terminated. At least, that's what the records said.", "clip": "res://assets/audio/intro/intro_02_terminated.mp3", "sfx": "mirror_glitch", "cam": "CAM-04  //  ERR: SHUTDOWN FAILURE", "mood": MusicDirector.Mood.TENSION},
	{"t": 16.2, "act": 2, "speaker": "INVITATION", "text": "You have forgotten something important. Come alone.", "clip": "res://assets/audio/intro/intro_03_invitation.mp3", "sfx": "ui_click", "cam": "YEARS LATER  //  THE INVITATION", "mood": MusicDirector.Mood.CALM},
	{"t": 24.2, "act": 3, "speaker": "VOICE",      "text": "You've been here before.", "clip": "res://assets/audio/intro/intro_04_been_here.mp3", "sfx": "door_creak", "cam": "SECTOR B  //  ABANDONED FACILITY", "mood": MusicDirector.Mood.SUSPICION},
	{"t": 32.2, "act": 4, "speaker": "NARRATOR",   "text": "What you see may not be real. What you remember may never have happened.", "clip": "res://assets/audio/intro/intro_05_not_real.mp3", "sfx": "loop_warp", "cam": "RECONSTRUCTION  //  MEMORY DRIFT", "mood": MusicDirector.Mood.BETRAYAL},
	{"t": 43.2, "act": 5, "speaker": "TELEPHONE",  "text": "Listen carefully. Whatever happens next, do not trust the person who tells you how to escape.", "clip": "res://assets/audio/intro/intro_06_telephone.mp3", "sfx": "phone_ring", "cam": "ISOLATION CHAMBER  //  04:04", "mood": MusicDirector.Mood.TENSION},
	{"t": 53.2, "act": 6, "speaker": "ECHO",       "text": "Subject identified. Previous attempts: 16. Initiating attempt 17.", "clip": "res://assets/audio/intro/intro_07_computer.mp3", "sfx": "vote_chime", "cam": "PROJECT ECHO  //  ATTEMPT 17", "mood": MusicDirector.Mood.REVELATION}
]

var _elapsed: float = 0.0
var _next_cue_idx: int = 0
var _current_act: int = -1
var _finished: bool = false
var _step_sfx_timer: float = 0.0
var _phone_ring_timer: float = 0.0
var _montage_cut_done: bool = false

# Textures (kept with `_tex_entry`, `_tex_corridor`, `_tex_logo` names for test compatibility)
var _tex_facility_2009: Texture2D
var _tex_emergency: Texture2D
var _tex_envelope: Texture2D
var _tex_entry: Texture2D
var _tex_corridor: Texture2D
var _tex_isolation: Texture2D
var _tex_logo: Texture2D

# Dual-deck cross-dissolve film layers
var _deck_a: TextureRect
var _deck_b: TextureRect
var _active_deck: TextureRect
var _deck_tween: Tween = null

var _color_wash: ColorRect
var _cctv_mat: ShaderMaterial
var _fade_rect: ColorRect
var _eyelid_top: ColorRect
var _eyelid_bot: ColorRect
var _cam_lbl: Label
var _title_card_lbl: Label
var _subtitle_lbl: Label
var _speaker_lbl: Label
var _progress_bar: ColorRect
var _voice_player: AudioStreamPlayer

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(VoiceManager):
		VoiceManager.stop()

	_tex_facility_2009 = load("res://assets/intro/facility_2009.jpg")
	_tex_emergency = load("res://assets/intro/facility_emergency.jpg")
	_tex_envelope = load("res://assets/intro/black_envelope.jpg")
	_tex_entry = load("res://assets/intro/facility_entry.jpg")
	_tex_corridor = load("res://assets/intro/impossible_corridor.jpg")
	_tex_isolation = load("res://assets/intro/isolation_phone.jpg")
	_tex_logo = load("res://assets/icons/splash_1280x720.png")

	_build_cinema_ui()
	_setup_audio()

	AudioEngine.start_ambience()
	AudioEngine.set_tension_level(0.30)
	if is_instance_valid(MusicDirector):
		MusicDirector.set_mood(MusicDirector.Mood.MYSTERY, 1.4)

	# Prime Deck A with Act 0 (2009 Facility)
	_deck_a.texture = _tex_facility_2009
	_deck_a.modulate.a = 1.0
	_active_deck = _deck_a

func _setup_audio() -> void:
	_voice_player = AudioStreamPlayer.new()
	var vbus := AudioServer.get_bus_index("Voice")
	_voice_player.bus = "Voice" if vbus != -1 else "Master"
	var vol := float(SettingsManager.get_setting("voice_volume", 0.95)) if is_instance_valid(SettingsManager) else 0.95
	_voice_player.volume_db = linear_to_db(maxf(vol, 0.0001))
	_voice_player.finished.connect(func() -> void:
		if is_instance_valid(MusicDirector):
			MusicDirector.set_voice_ducking(false)
	)
	add_child(_voice_player)

func _build_cinema_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.005, 0.005, 0.008, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(bg)

	# Dual-deck cinema layers for buttery smooth cross-dissolves
	_deck_a = _make_deck(canvas)
	_deck_b = _make_deck(canvas)

	# Dynamic atmospheric lighting / crimson alarm wash
	_color_wash = ColorRect.new()
	_color_wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_color_wash.color = Color(0.85, 0.05, 0.06, 0.0)
	_color_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_color_wash)

	# Radial cinema vignette
	var vig := TextureRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.texture = UITheme.get_vignette_texture()
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.modulate.a = 0.85
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(vig)

	# Subtle CCTV scanline & grain shader
	var cctv_rect := ColorRect.new()
	cctv_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	cctv_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cctv_mat = ShaderMaterial.new()
	_cctv_mat.shader = CCTV_SHADER
	cctv_rect.material = _cctv_mat
	canvas.add_child(cctv_rect)

	# Eyelid wake-up bars (used during Act 5 Isolation Chamber wake-up)
	_eyelid_top = ColorRect.new()
	_eyelid_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_eyelid_top.offset_bottom = 0.0
	_eyelid_top.color = Color(0, 0, 0, 1)
	_eyelid_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_eyelid_top)

	_eyelid_bot = ColorRect.new()
	_eyelid_bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_eyelid_bot.offset_top = 0.0
	_eyelid_bot.color = Color(0, 0, 0, 1)
	_eyelid_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_eyelid_bot)

	# 2.35:1 Cinema Letterbox Bars
	var bar_top := ColorRect.new()
	bar_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar_top.offset_bottom = 54.0
	bar_top.color = Color(0, 0, 0, 0.98)
	bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(bar_top)

	var bar_bot := ColorRect.new()
	bar_bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar_bot.offset_top = -54.0
	bar_bot.color = Color(0, 0, 0, 0.98)
	bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(bar_bot)

	# Thin crimson timeline progress bar
	_progress_bar = ColorRect.new()
	_progress_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_progress_bar.offset_top = -3.0
	_progress_bar.offset_bottom = 0.0
	_progress_bar.color = UITheme.COL_ACCENT_HI
	canvas.add_child(_progress_bar)

	# CCTV Timecode HUD (top-left)
	_cam_lbl = Label.new()
	_cam_lbl.position = Vector2(28, 17)
	_cam_lbl.text = "● REC  CAM-04  //  2009.10.17"
	_cam_lbl.add_theme_font_size_override("font_size", 12)
	_cam_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	canvas.add_child(_cam_lbl)

	# Opening Title Card
	_title_card_lbl = Label.new()
	_title_card_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_title_card_lbl.offset_left = -400
	_title_card_lbl.offset_right = 400
	_title_card_lbl.offset_top = -60
	_title_card_lbl.offset_bottom = 60
	_title_card_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_card_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_card_lbl.text = "E X P E R I M E N T   0 1 7\nTHE INVITATION"
	_title_card_lbl.add_theme_font_size_override("font_size", 30)
	_title_card_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	_title_card_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_title_card_lbl.add_theme_constant_override("shadow_offset_x", 0)
	_title_card_lbl.add_theme_constant_override("shadow_offset_y", 3)
	canvas.add_child(_title_card_lbl)

	# Clean Cinema Theater Subtitles (no clunky box)
	var sub_box := VBoxContainer.new()
	sub_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	sub_box.offset_left = 140
	sub_box.offset_right = -140
	sub_box.offset_top = -132
	sub_box.offset_bottom = -60
	sub_box.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(sub_box)

	_speaker_lbl = Label.new()
	_speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speaker_lbl.add_theme_font_size_override("font_size", 11)
	_speaker_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	_speaker_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	sub_box.add_child(_speaker_lbl)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_lbl.add_theme_font_size_override("font_size", int(SettingsManager.get_setting("subtitle_size", 22)))
	_subtitle_lbl.add_theme_color_override("font_color", Color(0.97, 0.97, 0.99))
	_subtitle_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	_subtitle_lbl.add_theme_constant_override("shadow_offset_x", 0)
	_subtitle_lbl.add_theme_constant_override("shadow_offset_y", 2)
	sub_box.add_child(_subtitle_lbl)

	# Skip Button (top-right)
	var skip_btn := Button.new()
	skip_btn.text = "Skip Intro  ▶"
	skip_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	skip_btn.offset_left = -156.0
	skip_btn.offset_right = -22.0
	skip_btn.offset_top = 9.0
	skip_btn.offset_bottom = 45.0
	UITheme.style_button(skip_btn, false, 36.0)
	skip_btn.pressed.connect(_finish_intro)
	canvas.add_child(skip_btn)

	# Master Fade Rect
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0, 0, 0, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_fade_rect)

func _make_deck(parent: Node) -> TextureRect:
	var tr := TextureRect.new()
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.modulate.a = 0.0
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	return tr

func _crossfade_to(tex: Texture2D, duration: float = 1.25, centered: bool = false) -> void:
	var outgoing := _active_deck
	var incoming := _deck_b if _active_deck == _deck_a else _deck_a
	_active_deck = incoming

	incoming.texture = tex
	incoming.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if centered else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	incoming.scale = Vector2.ONE
	incoming.position = Vector2.ZERO
	incoming.modulate.a = 0.0
	# Ensure incoming renders above outgoing during dissolve
	incoming.move_to_front()
	if _color_wash:
		_color_wash.move_to_front()

	if _deck_tween and _deck_tween.is_valid():
		_deck_tween.kill()
	_deck_tween = create_tween().set_parallel(true)
	_deck_tween.tween_property(incoming, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_SINE)
	_deck_tween.tween_property(outgoing, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_SINE)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		_finish_intro()

func _process(delta: float) -> void:
	if _finished:
		return
	_elapsed += delta
	_cctv_mat.set_shader_parameter("time_sec", _elapsed)

	var vp := get_viewport().get_visible_rect().size
	_progress_bar.offset_right = vp.x * clampf(_elapsed / TOTAL_DURATION, 0.0, 1.0)

	while _next_cue_idx < CUES.size() and _elapsed >= float(CUES[_next_cue_idx]["t"]):
		_trigger_cue(CUES[_next_cue_idx])
		_next_cue_idx += 1

	_update_visual_act(delta, vp)

	if _elapsed >= TOTAL_DURATION:
		_finish_intro()

func _trigger_cue(cue: Dictionary) -> void:
	_current_act = int(cue["act"])
	_cam_lbl.text = "● REC  " + str(cue["cam"])

	var subs := bool(SettingsManager.get_setting("subtitles_enabled", true))
	_speaker_lbl.visible = subs
	_subtitle_lbl.visible = subs
	_speaker_lbl.text = str(cue["speaker"])
	_subtitle_lbl.text = str(cue["text"])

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

	if is_instance_valid(MusicDirector) and cue.has("mood"):
		MusicDirector.set_mood(int(cue["mood"]), 2.0)

	# Cross-dissolve to the act's cinematic film still
	match _current_act:
		0: _crossfade_to(_tex_facility_2009, 0.8)
		1: _crossfade_to(_tex_emergency, 1.1)
		2: _crossfade_to(_tex_envelope, 1.3)
		3: _crossfade_to(_tex_entry, 1.2)
		4:
			_montage_cut_done = false
			_crossfade_to(_tex_corridor, 0.9)
		5: _crossfade_to(_tex_isolation, 1.2)
		6: _crossfade_to(_tex_logo, 1.8, true)

func _update_visual_act(delta: float, vp: Vector2) -> void:
	var flash_safe := bool(SettingsManager.get_setting("flash_safe_mode", false))
	var reduce_motion := bool(SettingsManager.get_setting("reduce_motion", false))
	var t := _elapsed

	# Master fade-in (0-1.4s) & fade-out (58.6-60s)
	var fade_a := 0.0
	if t < 1.4:
		fade_a = 1.0 - (t / 1.4)
	elif t > 58.6:
		fade_a = clampf((t - 58.6) / 1.4, 0.0, 1.0)
	_fade_rect.color.a = fade_a

	# Opening Title Card (00:00–00:04.5)
	_title_card_lbl.modulate.a = clampf(1.0 - absf(t - 2.3) / 2.1, 0.0, 1.0) if t < 4.6 else 0.0

	# Reset eyelid bars outside Act 5
	_eyelid_top.offset_bottom = 0.0
	_eyelid_bot.offset_top = 0.0
	_color_wash.color.a = 0.0

	# Smooth Ken Burns camera choreography on active deck
	if is_instance_valid(_active_deck) and not reduce_motion:
		_active_deck.pivot_offset = vp * 0.5

	if t < 8.0:
		# Act 0: Slow surveillance zoom-in on 2009 Facility
		_cctv_mat.set_shader_parameter("glitch_amount", 0.18 if not flash_safe else 0.04)
		if not reduce_motion:
			var p := t / 8.0
			_active_deck.scale = Vector2.ONE * (1.02 + p * 0.09)
	elif t < 16.0:
		# Act 1: Crimson emergency beacon pulse + surveillance tear
		var p := (t - 8.0) / 8.0
		_cctv_mat.set_shader_parameter("glitch_amount", 0.65 if not flash_safe else 0.10)
		var pulse := 0.5 + 0.5 * sin(t * (2.2 if flash_safe else 6.5))
		_color_wash.color = Color(0.85, 0.04, 0.06, pulse * (0.12 if flash_safe else 0.24))
		if not reduce_motion:
			_active_deck.scale = Vector2.ONE * (1.08 - p * 0.06)
	elif t < 24.0:
		# Act 2: Slow intimate macro push-in on the Black Envelope & Wax Seal
		var p := (t - 16.0) / 8.0
		_cctv_mat.set_shader_parameter("glitch_amount", 0.0)
		if not reduce_motion:
			_active_deck.scale = Vector2.ONE * (1.00 + p * 0.13)
	elif t < 32.0:
		# Act 3: First-person entry push-in + footsteps + lights dimming to darkness
		var p := (t - 24.0) / 8.0
		_cctv_mat.set_shader_parameter("glitch_amount", 0.08)
		if not reduce_motion:
			var sway := sin(t * 2.2) * 5.0
			_active_deck.scale = Vector2.ONE * (1.02 + p * 0.14)
			_active_deck.position = Vector2(sway, cos(t * 4.4) * 3.0)
		# Lights begin switching off after 29.5s
		if p > 0.68:
			_fade_rect.color.a = maxf(_fade_rect.color.a, clampf((p - 0.68) * 2.5, 0.0, 0.85))
		_step_sfx_timer -= delta
		if _step_sfx_timer <= 0.0 and p < 0.72:
			_step_sfx_timer = 0.85
			AudioEngine.play_footstep()
	elif t < 43.0:
		# Act 4: Impossible mirror corridor -> sudden haunting cut to 5 empty chairs
		var p := (t - 32.0) / 11.0
		_cctv_mat.set_shader_parameter("glitch_amount", 0.42 if not flash_safe else 0.08)
		if p >= 0.56 and not _montage_cut_done:
			_montage_cut_done = true
			AudioEngine.play_sfx("mirror_glitch", -4.0)
			_crossfade_to(_tex_emergency, 0.65)
		if not reduce_motion:
			_active_deck.scale = Vector2.ONE * (1.03 + p * 0.14)
	elif t < 53.0:
		# Act 5: Eyelid-opening wake-up inside locked Isolation Chamber + ringing telephone
		var p := (t - 43.0) / 10.0
		_cctv_mat.set_shader_parameter("glitch_amount", 0.05)
		if p < 0.24:
			var shut := 1.0 - (p / 0.24)
			var half_h := vp.y * 0.52 * shut
			_eyelid_top.offset_bottom = half_h
			_eyelid_bot.offset_top = -half_h
		if not reduce_motion:
			_active_deck.scale = Vector2.ONE * (1.00 + p * 0.10)
		_phone_ring_timer -= delta
		if _phone_ring_timer <= 0.0 and p < 0.22:
			_phone_ring_timer = 2.4
			AudioEngine.play_sfx("phone_ring", -3.0)
	else:
		# Act 6: Fade to black -> ECHO computerized voice -> Official Logo subtle zoom reveal
		var p := (t - 53.0) / 7.0
		_cctv_mat.set_shader_parameter("glitch_amount", 0.0)
		if not reduce_motion:
			_active_deck.scale = Vector2.ONE * (0.96 + p * 0.07)

func _finish_intro() -> void:
	if _finished:
		return
	_finished = true
	if is_instance_valid(_voice_player) and _voice_player.playing:
		_voice_player.stop()
	if is_instance_valid(MusicDirector):
		MusicDirector.set_voice_ducking(false)
	if is_instance_valid(SettingsManager):
		SettingsManager.set_setting("intro_watched", true, "general")
	if GameManager.intro_launches_gameplay:
		GameManager.intro_launches_gameplay = false
		GameManager.start_campaign_new()
	else:
		GameManager.return_to_main_menu()
