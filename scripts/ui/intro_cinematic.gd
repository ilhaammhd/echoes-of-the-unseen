extends Node3D
## 66-Second Cinematic Opening Film (V2 Cut): "EXPERIMENT 017 — THE INVITATION"
## 8 completely unique animated character scenes (Dr. Vale, Mara, Black Envelope, Sector B Entry,
## The Double, Mechanical Printer & 5 Empty Chairs, Isolation Chamber & Phone, Official Logo),
## 8 continuous neural studio voice tracks (zero silent gaps, zero repeated scenes),
## THE FORGOTTEN ECHO adaptive score with voice ducking, CCTV overlay, and theater subtitles.

const TOTAL_DURATION := 66.3
const CCTV_SHADER := preload("res://assets/shaders/cctv_overlay.gdshader")

const CUES: Array[Dictionary] = [
	{"t": 0.15,  "act": 0, "speaker": "DR. VALE",         "text": "In 2009, we built Project ECHO to recover lost memories. Instead, it learned how to rewrite them.", "clip": "res://assets/audio/intro/shot_01_vale.mp3",          "sfx": "radio_static",  "cam": "CAM-04  //  2009.10.17   03:14:08", "mood": MusicDirector.Mood.MYSTERY},
	{"t": 9.05,  "act": 1, "speaker": "MARA",             "text": "The facility was sealed the night Experiment 017 failed. Someone had to keep the real record off the machine.", "clip": "res://assets/audio/intro/shot_02_mara.mp3",          "sfx": "mirror_glitch", "cam": "SERVICE WING  //  EMERGENCY LOCKDOWN", "mood": MusicDirector.Mood.TENSION},
	{"t": 18.05, "act": 2, "speaker": "IRIS",             "text": "Years later, five strangers received the same black letter. 'You have forgotten something important. Come alone.'", "clip": "res://assets/audio/intro/shot_03_iris.mp3",          "sfx": "ui_click",      "cam": "YEARS LATER  //  THE INVITATION", "mood": MusicDirector.Mood.CALM},
	{"t": 28.15, "act": 3, "speaker": "ECHO",             "text": "Welcome back. You have been here before.", "clip": "res://assets/audio/intro/shot_04_echo_door.mp3",     "sfx": "door_creak",    "cam": "SECTOR B  //  ABANDONED FACILITY", "mood": MusicDirector.Mood.SUSPICION},
	{"t": 33.35, "act": 4, "speaker": "NARRATOR",         "text": "In here, the building changes its own testimony. What you see may not be real.", "clip": "res://assets/audio/intro/shot_05_narrator.mp3",      "sfx": "loop_warp",     "cam": "OPTICAL CHAMBER  //  THE DOUBLE", "mood": MusicDirector.Mood.BETRAYAL},
	{"t": 41.25, "act": 5, "speaker": "MARA (INTERCOM)",  "text": "Don't trust what everyone agrees on. Trust the physical seals. Trust the numbers.", "clip": "res://assets/audio/intro/shot_06_mara_intercom.mp3", "sfx": "clock_tick",    "cam": "ARCHIVE VAULT  //  PRINTER COUNTER", "mood": MusicDirector.Mood.SUSPICION},
	{"t": 49.15, "act": 6, "speaker": "IRIS (TELEPHONE)", "text": "Listen carefully. Whatever happens next, do not trust the first voice that tells you how to escape.", "clip": "res://assets/audio/intro/shot_07_iris_phone.mp3",    "sfx": "phone_ring",    "cam": "ISOLATION CHAMBER  //  04:04", "mood": MusicDirector.Mood.TENSION},
	{"t": 57.05, "act": 7, "speaker": "ECHO",             "text": "Subject identified. Previous attempts: 16. Initiating attempt 17.", "clip": "res://assets/audio/intro/shot_08_echo_final.mp3",    "sfx": "vote_chime",    "cam": "PROJECT ECHO  //  ATTEMPT 17", "mood": MusicDirector.Mood.REVELATION}
]

var _elapsed: float = 0.0
var _next_cue_idx: int = 0
var _current_act: int = -1
var _finished: bool = false
var _step_sfx_timer: float = 0.0
var _phone_ring_timer: float = 0.0

# 8 unique textures (kept `_tex_entry`, `_tex_corridor`, `_tex_logo` names for test compatibility)
var _tex_vale: Texture2D
var _tex_mara: Texture2D
var _tex_envelope: Texture2D
var _tex_entry: Texture2D
var _tex_corridor: Texture2D # Shot 5: The Double behind glass
var _tex_printer: Texture2D
var _tex_isolation: Texture2D
var _tex_logo: Texture2D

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

	_tex_vale = load("res://assets/intro/shot_01_dr_vale.jpg")
	_tex_mara = load("res://assets/intro/shot_02_mara_archive.jpg")
	_tex_envelope = load("res://assets/intro/black_envelope.jpg")
	_tex_entry = load("res://assets/intro/facility_entry.jpg")
	_tex_corridor = load("res://assets/intro/shot_05_the_double.jpg")
	_tex_printer = load("res://assets/intro/shot_06_printer_chairs.jpg")
	_tex_isolation = load("res://assets/intro/isolation_phone.jpg")
	_tex_logo = load("res://assets/icons/splash_1280x720.png")

	_build_cinema_ui()
	_setup_audio()

	AudioEngine.start_ambience()
	AudioEngine.set_tension_level(0.28)
	if is_instance_valid(MusicDirector):
		MusicDirector.set_mood(MusicDirector.Mood.MYSTERY, 1.4)

	_deck_a.texture = _tex_vale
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

	var deck_holder := Control.new()
	deck_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	deck_holder.clip_contents = true
	deck_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(deck_holder)

	_deck_a = _make_deck(deck_holder)
	_deck_b = _make_deck(deck_holder)

	_color_wash = ColorRect.new()
	_color_wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_color_wash.color = Color(0.85, 0.05, 0.06, 0.0)
	_color_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_color_wash)

	var vig := TextureRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.texture = UITheme.get_vignette_texture()
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.modulate.a = 0.85
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(vig)

	var cctv_rect := ColorRect.new()
	cctv_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	cctv_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cctv_mat = ShaderMaterial.new()
	_cctv_mat.shader = CCTV_SHADER
	cctv_rect.material = _cctv_mat
	canvas.add_child(cctv_rect)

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

	var bar_top := ColorRect.new()
	bar_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar_top.offset_bottom = 52.0
	bar_top.color = Color(0, 0, 0, 0.98)
	bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(bar_top)

	var bar_bot := ColorRect.new()
	bar_bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar_bot.offset_top = -52.0
	bar_bot.color = Color(0, 0, 0, 0.98)
	bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(bar_bot)

	_progress_bar = ColorRect.new()
	_progress_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_progress_bar.offset_top = -3.0
	_progress_bar.offset_bottom = 0.0
	_progress_bar.color = UITheme.COL_ACCENT_HI
	canvas.add_child(_progress_bar)

	_cam_lbl = Label.new()
	_cam_lbl.position = Vector2(28, 17)
	_cam_lbl.text = "● REC  CAM-04  //  2009.10.17"
	_cam_lbl.add_theme_font_size_override("font_size", 12)
	_cam_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	canvas.add_child(_cam_lbl)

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
	_title_card_lbl.add_theme_constant_override("shadow_offset_y", 3)
	canvas.add_child(_title_card_lbl)

	var sub_box := VBoxContainer.new()
	sub_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	sub_box.offset_left = 140
	sub_box.offset_right = -140
	sub_box.offset_top = -132
	sub_box.offset_bottom = -58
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
	_subtitle_lbl.add_theme_constant_override("shadow_offset_y", 2)
	sub_box.add_child(_subtitle_lbl)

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

func _crossfade_to(tex: Texture2D, duration: float = 0.85, centered: bool = false) -> void:
	var outgoing := _active_deck
	var incoming := _deck_b if _active_deck == _deck_a else _deck_a
	_active_deck = incoming

	incoming.texture = tex
	incoming.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if centered else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	incoming.scale = Vector2.ONE
	incoming.position = Vector2.ZERO
	incoming.modulate.a = 0.0
	incoming.move_to_front()

	if _deck_tween and _deck_tween.is_valid():
		_deck_tween.kill()
	_deck_tween = create_tween().set_parallel(true)
	_deck_tween.tween_property(incoming, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_SINE)
	_deck_tween.tween_property(outgoing, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_SINE)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_finish_intro()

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
		MusicDirector.set_mood(int(cue["mood"]), 1.8)

	match _current_act:
		0: _crossfade_to(_tex_vale, 0.7)
		1: _crossfade_to(_tex_mara, 0.9)
		2: _crossfade_to(_tex_envelope, 0.95)
		3: _crossfade_to(_tex_entry, 0.85)
		4: _crossfade_to(_tex_corridor, 0.9)
		5: _crossfade_to(_tex_printer, 0.9)
		6: _crossfade_to(_tex_isolation, 0.9)
		7: _crossfade_to(_tex_logo, 1.3, true)

func _update_visual_act(delta: float, vp: Vector2) -> void:
	var flash_safe := bool(SettingsManager.get_setting("flash_safe_mode", false))
	var reduce_motion := bool(SettingsManager.get_setting("reduce_motion", false))
	var t := _elapsed

	var fade_a := 0.0
	if t < 1.1:
		fade_a = 1.0 - (t / 1.1)
	elif t > TOTAL_DURATION - 1.3:
		fade_a = clampf((t - (TOTAL_DURATION - 1.3)) / 1.3, 0.0, 1.0)
	_fade_rect.color.a = fade_a

	_title_card_lbl.modulate.a = clampf(1.0 - absf(t - 2.0) / 1.9, 0.0, 1.0) if t < 4.2 else 0.0
	_eyelid_top.offset_bottom = 0.0
	_eyelid_bot.offset_top = 0.0
	_color_wash.color.a = 0.0

	if is_instance_valid(_active_deck) and not reduce_motion:
		_active_deck.pivot_offset = vp * 0.5

	match _current_act:
		0: # Dr. Vale 2009 Lab
			_cctv_mat.set_shader_parameter("glitch_amount", 0.14 if not flash_safe else 0.04)
			if not reduce_motion:
				_active_deck.scale = Vector2.ONE * (1.00 + clampf(t / 9.0, 0.0, 1.0) * 0.11)
		1: # Mara Smuggling Archive (crimson alarm pulse)
			var p := clampf((t - 9.05) / 9.0, 0.0, 1.0)
			_cctv_mat.set_shader_parameter("glitch_amount", 0.45 if not flash_safe else 0.08)
			var pulse := 0.5 + 0.5 * sin(t * (2.2 if flash_safe else 6.0))
			_color_wash.color = Color(0.85, 0.04, 0.06, pulse * (0.10 if flash_safe else 0.20))
			if not reduce_motion:
				_active_deck.scale = Vector2.ONE * (1.04 + p * 0.09)
		2: # Black Envelope
			var p := clampf((t - 18.05) / 10.1, 0.0, 1.0)
			_cctv_mat.set_shader_parameter("glitch_amount", 0.0)
			if not reduce_motion:
				_active_deck.scale = Vector2.ONE * (1.00 + p * 0.12)
		3: # Entering Sector B (handheld flashlight sway + footsteps)
			var p := clampf((t - 28.15) / 5.2, 0.0, 1.0)
			_cctv_mat.set_shader_parameter("glitch_amount", 0.08)
			if not reduce_motion:
				_active_deck.scale = Vector2.ONE * (1.02 + p * 0.13)
				_active_deck.position = Vector2(sin(t * 2.5) * 6.0, cos(t * 5.0) * 3.0)
			_step_sfx_timer -= delta
			if _step_sfx_timer <= 0.0:
				_step_sfx_timer = 0.85
				AudioEngine.play_footstep()
		4: # The Double behind observation glass
			var p := clampf((t - 33.35) / 7.9, 0.0, 1.0)
			_cctv_mat.set_shader_parameter("glitch_amount", 0.35 if not flash_safe else 0.07)
			if not reduce_motion:
				_active_deck.scale = Vector2.ONE * (1.12 - p * 0.10)
		5: # Mechanical Printer & 5 Empty Chairs
			var p := clampf((t - 41.25) / 7.9, 0.0, 1.0)
			_cctv_mat.set_shader_parameter("glitch_amount", 0.12)
			if not reduce_motion:
				_active_deck.scale = Vector2.ONE * (1.03 + p * 0.09)
		6: # Isolation Room Wake-Up (eyelid blink opening + ringing phone)
			var p := clampf((t - 49.15) / 7.9, 0.0, 1.0)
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
		7: # Official Logo Reveal
			var p := clampf((t - 57.05) / 9.2, 0.0, 1.0)
			_cctv_mat.set_shader_parameter("glitch_amount", 0.0)
			if not reduce_motion:
				_active_deck.scale = Vector2.ONE * (0.96 + p * 0.08)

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
