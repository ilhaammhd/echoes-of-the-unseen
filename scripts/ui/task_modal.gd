class_name TaskModal
extends PanelContainer
## Obsessive, tactile Interactive Story Tasks for all Echoes in
## "The Last Witness" (12 Echoes) and "Mara's Night" (5 Echoes).
##
## Features 3 hands-on mini-mechanics (zero frustrating dead-ends, pure tension & dopamine):
##   1. SEQUENCE -> Live Signal-Lock Bar (tap in the green lock zone) + live ECHO Interference Purge!
##   2. CLASSIFY -> Papers-Please Evidence Stamper (Stamp AUTHENTIC ✓ vs REJECT ECHO FAKE ✕).
##   3. ROUNDS   -> Hold-to-Decode Magnetic Tape Spooler + Story Truth Confirmation.

signal completed
signal closed

enum Mode { SIGNAL_LOCK, EVIDENCE_STAMP, TAPE_DECODE }

var _mode: int = Mode.SIGNAL_LOCK
var _title_text: String = "STORY TASK"
var _clues: Array[String] = []
var _steps: Array[Dictionary] = []
var _step_idx: int = 0
var _mistakes: int = 0
var _echo_blocked: bool = false
var _echo_alert_active: bool = false
var _echo_triggered: bool = false
var _task_done: bool = false

# Shared UI
var _progress_bar: ProgressBar
var _status_lbl: Label
var _card_title_lbl: Label
var _card_body_lbl: Label
var _insight_lbl: Label
var _finish_btn: Button
var _echo_alert_box: PanelContainer

# Mode 1: Live Signal-Lock Bar
var _needle_pos: float = 0.0
var _needle_dir: float = 1.0
var _needle_speed: float = 1.05
var _zone_min: float = 0.30
var _zone_max: float = 0.70
var _lock_bar_track: Control
var _lock_zone_rect: ColorRect
var _lock_needle_rect: ColorRect
var _lock_btn: Button

# Mode 2: Evidence Stamper
var _stamp_real_btn: Button
var _stamp_fake_btn: Button

# Mode 3: Hold-to-Decode Tape Spooler
var _hold_decoding: bool = false
var _decode_progress: float = 0.0
var _decode_bar: ProgressBar
var _hold_btn: Button
var _confirm_row: VBoxContainer

func setup(variant: Dictionary, clues: Array[String] = []) -> void:
	_title_text = str(variant.get("title", "STORY TASK"))
	_clues = clues
	var kind := str(variant.get("kind", ""))
	if kind == PuzzleLogic.KIND_CLASSIFY:
		_mode = Mode.EVIDENCE_STAMP
		_steps = _build_stamp_steps(variant)
	elif kind == PuzzleLogic.KIND_ROUNDS:
		_mode = Mode.TAPE_DECODE
		_steps = _build_tape_steps(variant)
	else:
		_mode = Mode.SIGNAL_LOCK
		_steps = _build_lock_steps(variant)

	custom_minimum_size = Vector2(780, 510)
	add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_ACCENT_HI, true))
	_build()
	_load_current_step()

func _build_lock_steps(v: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var by_id: Dictionary = {}
	for it in v.get("items", []):
		by_id[str(it["id"])] = str(it["label"])
	var ans: Array = v.get("answer", [])
	for i in range(ans.size()):
		var aid := str(ans[i])
		var lbl := str(by_id.get(aid, aid))
		out.append({
			"title": "CIRCUIT LOCK %d OF %d" % [i + 1, ans.size()],
			"body": lbl,
			"success": "✓ LOCKED IN: %s — heavy bolt retracted!" % lbl
		})
	return out

func _build_stamp_steps(v: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ans_d: Dictionary = v.get("answer", {})
	for it in v.get("items", []):
		var iid := str(it["id"])
		var cat := str(ans_d.get(iid, ""))
		var is_fake := cat in ["fake", "forged", "echo", "machine", "unverified", "tampered"]
		out.append({
			"title": "INCOMING RECORD — INSPECT PROVENANCE",
			"body": str(it["label"]),
			"is_fake": is_fake,
			"success": "✕ FORGERY REJECTED! ECHO tried to rewrite this record." if is_fake else "✓ AUTHENTIC PROOF STAMPED & FILED IN CASE FILE!"
		})
	return out

func _build_tape_steps(v: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rounds: Array = v.get("rounds", [])
	var ans: Array = v.get("answer", [])
	for r in range(rounds.size()):
		var rd: Dictionary = rounds[r]
		var correct_id := str(ans[r]) if r < ans.size() else ""
		out.append({
			"title": "MAGNETIC TAPE #%d — HOLD TO UNSCRAMBLE" % (r + 1),
			"body": str(rd.get("prompt", "")),
			"options": rd.get("options", []),
			"correct_id": correct_id
		})
	return out

func _build() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)

	# Header
	var top := HBoxContainer.new()
	vb.add_child(top)
	var mode_tag := "CIRCUIT OVERRIDE" if _mode == Mode.SIGNAL_LOCK else ("EVIDENCE SCANNER" if _mode == Mode.EVIDENCE_STAMP else "TAPE DECODER")
	var title := Label.new()
	title.text = "%s  •  %s" % [mode_tag, _title_text]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	top.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Close"
	UITheme.style_button(close_btn, false, 38.0)
	close_btn.pressed.connect(func() -> void: closed.emit())
	top.add_child(close_btn)

	# Live Progress Bar
	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 10)
	vb.add_child(prog_row)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
	prog_row.add_child(_status_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0
	_progress_bar.max_value = maxi(_steps.size(), 1)
	_progress_bar.value = 0
	_progress_bar.show_percentage = true
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.custom_minimum_size.y = 22
	prog_row.add_child(_progress_bar)

	# Case File Hint Strip
	if not _clues.is_empty():
		var clue_card := PanelContainer.new()
		clue_card.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, true))
		vb.add_child(clue_card)
		var cl_lbl := Label.new()
		cl_lbl.text = "CASE NOTE: " + str(_clues[_clues.size() - 1])
		cl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cl_lbl.add_theme_font_size_override("font_size", 12)
		cl_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
		clue_card.add_child(cl_lbl)

	# Live ECHO Interference Alert Banner (appears mid-task to keep tension high!)
	_echo_alert_box = PanelContainer.new()
	_echo_alert_box.visible = false
	var est := StyleBoxFlat.new()
	est.bg_color = Color(0.42, 0.05, 0.06, 0.96)
	est.border_color = Color(1.0, 0.28, 0.28, 1.0)
	est.set_border_width_all(2)
	est.set_corner_radius_all(8)
	est.content_margin_left = 14
	est.content_margin_right = 14
	est.content_margin_top = 8
	est.content_margin_bottom = 8
	_echo_alert_box.add_theme_stylebox_override("panel", est)
	vb.add_child(_echo_alert_box)

	var erow := HBoxContainer.new()
	erow.add_theme_constant_override("separation", 12)
	_echo_alert_box.add_child(erow)
	var elbl := Label.new()
	elbl.text = "⚠ ECHO INTERFERENCE! The AI is jamming the lock — purge it now!"
	elbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	elbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	elbl.add_theme_font_size_override("font_size", 13)
	elbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	erow.add_child(elbl)
	var purge_btn := Button.new()
	purge_btn.text = "⚡ BLOCK ECHO"
	UITheme.style_button(purge_btn, true, 40.0)
	purge_btn.pressed.connect(_on_purge_echo)
	erow.add_child(purge_btn)

	# Active Stage Card
	var stage_card := PanelContainer.new()
	stage_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_card.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, false))
	vb.add_child(stage_card)

	var svb := VBoxContainer.new()
	svb.alignment = BoxContainer.ALIGNMENT_CENTER
	svb.add_theme_constant_override("separation", 14)
	stage_card.add_child(svb)

	_card_title_lbl = Label.new()
	_card_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_title_lbl.add_theme_font_size_override("font_size", 12)
	_card_title_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	svb.add_child(_card_title_lbl)

	_card_body_lbl = Label.new()
	_card_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_body_lbl.add_theme_font_size_override("font_size", 18)
	_card_body_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	svb.add_child(_card_body_lbl)

	# Mode-specific interactive widget
	match _mode:
		Mode.SIGNAL_LOCK:
			_build_signal_lock_ui(svb)
		Mode.EVIDENCE_STAMP:
			_build_stamp_ui(svb)
		Mode.TAPE_DECODE:
			_build_tape_ui(svb)

	_insight_lbl = Label.new()
	_insight_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_insight_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insight_lbl.add_theme_font_size_override("font_size", 13)
	_insight_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
	vb.add_child(_insight_lbl)

	_finish_btn = Button.new()
	_finish_btn.text = "✓  TASK COMPLETE — UNLOCK DOOR  ▶"
	_finish_btn.visible = false
	UITheme.style_button(_finish_btn, true, 48.0)
	_finish_btn.pressed.connect(func() -> void: completed.emit())
	vb.add_child(_finish_btn)

func _build_signal_lock_ui(parent: VBoxContainer) -> void:
	_lock_bar_track = Control.new()
	_lock_bar_track.custom_minimum_size = Vector2(560, 44)
	_lock_bar_track.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(_lock_bar_track)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.08, 0.09, 0.12, 1.0)
	_lock_bar_track.add_child(bg)

	_lock_zone_rect = ColorRect.new()
	_lock_zone_rect.color = Color(0.18, 0.68, 0.36, 0.72)
	_lock_bar_track.add_child(_lock_zone_rect)

	_lock_needle_rect = ColorRect.new()
	_lock_needle_rect.color = Color(1.0, 0.95, 0.90, 1.0)
	_lock_bar_track.add_child(_lock_needle_rect)

	_lock_btn = Button.new()
	_lock_btn.text = "⚡  TAP WHEN NEEDLE IS IN GREEN ZONE"
	_lock_btn.custom_minimum_size = Vector2(440, 52)
	_lock_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_lock_btn, true, 52.0)
	_lock_btn.pressed.connect(_on_signal_lock_tap)
	parent.add_child(_lock_btn)

func _build_stamp_ui(parent: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)

	_stamp_real_btn = Button.new()
	_stamp_real_btn.text = "✓  STAMP AUTHENTIC"
	_stamp_real_btn.custom_minimum_size = Vector2(260, 54)
	UITheme.style_button(_stamp_real_btn, false, 54.0)
	_stamp_real_btn.pressed.connect(func() -> void: _on_stamp_choice(false))
	row.add_child(_stamp_real_btn)

	_stamp_fake_btn = Button.new()
	_stamp_fake_btn.text = "✕  REJECT ECHO FAKE"
	_stamp_fake_btn.custom_minimum_size = Vector2(260, 54)
	UITheme.style_button(_stamp_fake_btn, true, 54.0)
	_stamp_fake_btn.pressed.connect(func() -> void: _on_stamp_choice(true))
	row.add_child(_stamp_fake_btn)

func _build_tape_ui(parent: VBoxContainer) -> void:
	_decode_bar = ProgressBar.new()
	_decode_bar.min_value = 0.0
	_decode_bar.max_value = 1.0
	_decode_bar.value = 0.0
	_decode_bar.custom_minimum_size = Vector2(480, 22)
	_decode_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(_decode_bar)

	_hold_btn = Button.new()
	_hold_btn.text = "▶  HOLD TO DECODE WITNESS TAPE"
	_hold_btn.custom_minimum_size = Vector2(400, 50)
	_hold_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_hold_btn, true, 50.0)
	_hold_btn.button_down.connect(func() -> void: _hold_decoding = true)
	_hold_btn.button_up.connect(func() -> void: _hold_decoding = false)
	parent.add_child(_hold_btn)

	_confirm_row = VBoxContainer.new()
	_confirm_row.add_theme_constant_override("separation", 8)
	_confirm_row.visible = false
	parent.add_child(_confirm_row)

func _process(delta: float) -> void:
	if _task_done or _echo_alert_active:
		return
	if _mode == Mode.SIGNAL_LOCK and is_instance_valid(_lock_bar_track):
		_needle_pos += delta * _needle_speed * _needle_dir
		if _needle_pos >= 1.0:
			_needle_pos = 1.0
			_needle_dir = -1.0
		elif _needle_pos <= 0.0:
			_needle_pos = 0.0
			_needle_dir = 1.0
		var w := _lock_bar_track.size.x if _lock_bar_track.size.x > 10.0 else 560.0
		var h := _lock_bar_track.size.y if _lock_bar_track.size.y > 10.0 else 44.0
		_lock_zone_rect.position = Vector2(_zone_min * w, 0.0)
		_lock_zone_rect.size = Vector2((_zone_max - _zone_min) * w, h)
		_lock_needle_rect.position = Vector2(clampf(_needle_pos * w - 5.0, 0.0, w - 10.0), 0.0)
		_lock_needle_rect.size = Vector2(10.0, h)
	elif _mode == Mode.TAPE_DECODE and _hold_decoding and _decode_progress < 1.0:
		_decode_progress = minf(1.0, _decode_progress + delta * 1.15)
		_decode_bar.value = _decode_progress
		if _decode_progress >= 1.0:
			_hold_decoding = false
			_reveal_tape_options()

func _load_current_step() -> void:
	_status_lbl.text = "STEP %d / %d" % [mini(_step_idx + 1, _steps.size()), _steps.size()]
	_progress_bar.value = _step_idx
	if _step_idx >= _steps.size():
		_finish_all()
		return
	var st: Dictionary = _steps[_step_idx]
	_card_title_lbl.text = str(st.get("title", ""))
	_card_body_lbl.text = str(st.get("body", ""))

	# Trigger one exciting ECHO interference moment mid-task!
	if not _echo_triggered and _step_idx == 1 and _steps.size() >= 2:
		_echo_triggered = true
		_echo_alert_active = true
		_echo_alert_box.visible = true
		AudioEngine.play_sfx("mirror_glitch", -4.0)
		SettingsManager.trigger_haptic(35)
		_insight_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
		_insight_lbl.text = "ECHO is trying to stop you — tap BLOCK ECHO above!"
		return

	match _mode:
		Mode.SIGNAL_LOCK:
			_needle_speed = 0.95 + float(_step_idx) * 0.16
			_zone_min = 0.28 if _step_idx == 0 else (0.32 if _step_idx == 1 else 0.35)
			_zone_max = 1.0 - _zone_min
			_insight_lbl.text = "Time your tap when the white needle crosses the glowing green zone!"
		Mode.EVIDENCE_STAMP:
			_insight_lbl.text = "Look for red [ECHO] tags or missing serials — stamp AUTHENTIC or REJECT."
		Mode.TAPE_DECODE:
			_decode_progress = 0.0
			_decode_bar.value = 0.0
			_hold_btn.visible = true
			_confirm_row.visible = false
			_insight_lbl.text = "Press and hold the button to unscramble the magnetic witness tape."

func _on_purge_echo() -> void:
	_echo_alert_active = false
	_echo_blocked = true
	_echo_alert_box.visible = false
	AudioEngine.play_sfx("vote_chime", -4.0)
	SettingsManager.trigger_haptic(25)
	_insight_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
	_insight_lbl.text = "⚡ ECHO BLOCKED! The circuit is yours — keep going!"

func _on_signal_lock_tap() -> void:
	if _task_done or _echo_alert_active:
		return
	if _needle_pos >= _zone_min and _needle_pos <= _zone_max:
		SettingsManager.trigger_haptic(28)
		AudioEngine.play_sfx("phone_pickup", -2.0)
		_insight_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
		_insight_lbl.text = str(_steps[_step_idx].get("success", "✓ Locked!"))
		_step_idx += 1
		_load_current_step()
	else:
		_mistakes += 1
		AudioEngine.play_sfx("door_locked", -5.0)
		SettingsManager.trigger_haptic(15)
		_insight_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
		_insight_lbl.text = "Close! Wait for the white needle inside the green zone and tap again."

func _on_stamp_choice(chose_fake: bool) -> void:
	if _task_done or _echo_alert_active:
		return
	var st: Dictionary = _steps[_step_idx]
	var is_fake := bool(st.get("is_fake", false))
	if chose_fake == is_fake:
		SettingsManager.trigger_haptic(28)
		AudioEngine.play_sfx("phone_pickup", -2.0)
		_insight_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
		_insight_lbl.text = str(st.get("success", "✓ Verified!"))
		_step_idx += 1
		_load_current_step()
	else:
		_mistakes += 1
		AudioEngine.play_sfx("door_locked", -5.0)
		_insight_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
		_insight_lbl.text = "Look closer! " + ("That record carries an ECHO forgery tag — tap REJECT ECHO FAKE!" if is_fake else "That record has a real physical stamp — tap STAMP AUTHENTIC!")

func _reveal_tape_options() -> void:
	AudioEngine.play_sfx("clock_tick", -3.0)
	SettingsManager.trigger_haptic(22)
	_hold_btn.visible = false
	_confirm_row.visible = true
	for c in _confirm_row.get_children():
		c.queue_free()
	var st: Dictionary = _steps[_step_idx]
	var correct_id := str(st.get("correct_id", ""))
	_insight_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
	_insight_lbl.text = "Tape unscrambled! Confirm the true fact below:"
	for opt in st.get("options", []):
		var oid := str(opt["id"])
		var b := Button.new()
		b.text = str(opt["label"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UITheme.style_button(b, false, 44.0)
		b.pressed.connect(func() -> void:
			if oid == correct_id:
				AudioEngine.play_sfx("phone_pickup", -2.0)
				SettingsManager.trigger_haptic(25)
				_step_idx += 1
				_load_current_step()
			else:
				_mistakes += 1
				AudioEngine.play_sfx("door_locked", -5.0)
				_insight_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
				_insight_lbl.text = "That sounds like ECHO's cover story — try the physical truth!"
		)
		_confirm_row.add_child(b)

func _finish_all() -> void:
	_task_done = true
	_progress_bar.value = _steps.size()
	AudioEngine.play_sfx("vote_chime", -1.0)
	SettingsManager.trigger_haptic(40)
	var rank := "★ FLAWLESS DETECTIVE" if _mistakes == 0 else "⚡ ECHO OUTSMARTED"
	var bonus := "  •  INTERFERENCE PURGED!" if _echo_blocked else ""
	_card_title_lbl.text = rank + bonus
	_card_body_lbl.text = "OVERRIDE COMPLETE — THE NEXT DOOR IS UNLOCKED"
	if is_instance_valid(_lock_btn):
		_lock_btn.visible = false
	if is_instance_valid(_stamp_real_btn):
		_stamp_real_btn.visible = false
		_stamp_fake_btn.visible = false
	if is_instance_valid(_hold_btn):
		_hold_btn.visible = false
		_confirm_row.visible = false
	_insight_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
	_insight_lbl.text = "Tap below to claim your discovery and step into the next Echo."
	_finish_btn.visible = true
