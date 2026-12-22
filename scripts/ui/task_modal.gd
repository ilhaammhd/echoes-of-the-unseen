class_name TaskModal
extends PanelContainer
## Four distinct, story-driven detective mini-games replacing the repetitive green bar:
##   1. KEYPAD_CRACKER : Physical Wall Keypad / Lock Sequence (shows Case File clue + LED code slots)
##   2. CCTV_SCRUBBER  : Live Security Video Timeline Scrubber (drag slider to catch ECHO's splice cut!)
##   3. SPOT_THE_LIE   : Side-by-Side Contradiction Confrontation (Authenticate Proof vs Expose ECHO Lie)
##   4. WIRE_BYPASS    : Interactive Relay Fuse-Box Patching (connect source terminals to matching sockets)

signal completed
signal closed

enum Mode { KEYPAD_CRACKER, CCTV_SCRUBBER, SPOT_THE_LIE, WIRE_BYPASS }

const SCRUBBER_IDS := ["lap03_timeline", "lap06_route", "mara02_camera_cut"]
const WIRE_IDS := ["lap05_intercom", "lap10_triad", "mara03_wiring", "mara04_desk_lock"]
const KEYPAD_IDS := ["lap01_sequence", "lap08_gate", "mara01_vault_seals", "mara05_service_exit"]

var _mode: int = Mode.KEYPAD_CRACKER
var _title_text: String = "DETECTIVE TASK"
var _clues: Array[String] = []
var _steps: Array[Dictionary] = []
var _step_idx: int = 0
var _mistakes: int = 0
var _task_done: bool = false

# Shared UI
var _progress_bar: ProgressBar
var _status_lbl: Label
var _insight_lbl: Label
var _finish_btn: Button
var _body_box: VBoxContainer

# Mode 1: Keypad Cracker
var _keypad_slots: Array[Label] = []
var _keypad_btns: Array[Button] = []
var _keypad_items: Array = []
var _keypad_answer: Array = []

# Mode 2: CCTV Scrubber
var _scrub_slider: HSlider
var _scrub_canvas: _ScrubFrameCanvas
var _scrub_mark_btn: Button
var _scrub_targets: Array[float] = [0.28, 0.62, 0.84]
var _scrub_time_lbl: Label

# Mode 3: Spot the Lie
var _lie_title_lbl: Label
var _lie_body_lbl: Label
var _lie_real_btn: Button
var _lie_fake_btn: Button

# Mode 4: Wire Bypass
var _wire_canvas: _WireBoardCanvas
var _wire_left_btns: Array[Button] = []
var _wire_right_btns: Array[Button] = []
var _wire_selected_left: int = -1
var _wire_pairs: Array[Vector2i] = []
var _wire_labels: Array[String] = []
var _wire_right_order: Array[int] = []

func setup(variant: Dictionary, clues: Array[String] = []) -> void:
	_title_text = str(variant.get("title", "DETECTIVE TASK"))
	_clues = clues
	var pid := str(variant.get("id", ""))
	var kind := str(variant.get("kind", ""))

	if pid in SCRUBBER_IDS:
		_mode = Mode.CCTV_SCRUBBER
		_steps = _build_scrubber_steps(variant)
	elif pid in WIRE_IDS:
		_mode = Mode.WIRE_BYPASS
		_steps = _build_wire_steps(variant)
	elif pid in KEYPAD_IDS or kind == PuzzleLogic.KIND_SEQUENCE:
		_mode = Mode.KEYPAD_CRACKER
		_steps = _build_keypad_steps(variant)
	else:
		_mode = Mode.SPOT_THE_LIE
		_steps = _build_lie_steps(variant)

	custom_minimum_size = Vector2(780, 520)
	add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_ACCENT_HI, true))
	_build()
	_refresh_mode_ui()

func _build_keypad_steps(v: Dictionary) -> Array[Dictionary]:
	_keypad_items = v.get("items", []).duplicate(true)
	_keypad_answer = v.get("answer", []).duplicate(true)
	var out: Array[Dictionary] = []
	var by_id: Dictionary = {}
	for it in _keypad_items:
		by_id[str(it["id"])] = str(it["label"])
	for i in range(_keypad_answer.size()):
		var aid := str(_keypad_answer[i])
		out.append({"id": aid, "label": str(by_id.get(aid, aid))})
	return out

func _build_scrubber_steps(v: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var items: Array = v.get("items", [])
	var count := clampi(items.size(), 2, 3)
	var targets := [0.24, 0.58, 0.84]
	for i in range(count):
		var lbl := str(items[i].get("label", "Clip #%d" % (i + 1))) if i < items.size() else "Splice Cut #%d" % (i + 1)
		out.append({
			"target": targets[i % targets.size()],
			"label": lbl,
			"caption": "SPLICE #%d: %s" % [i + 1, lbl]
		})
	return out

func _build_wire_steps(v: Dictionary) -> Array[Dictionary]:
	_wire_labels.clear()
	var by_id: Dictionary = {}
	for it in v.get("items", []):
		by_id[str(it["id"])] = str(it["label"])
	var ans: Array = v.get("answer", [])
	if ans.size() >= 2:
		for a in ans:
			_wire_labels.append(str(by_id.get(str(a), str(a))))
	else:
		for it in v.get("items", []):
			_wire_labels.append(str(it["label"]))
	if _wire_labels.size() > 4:
		_wire_labels.resize(4)
	if _wire_labels.is_empty():
		_wire_labels = ["Archive Bus", "Intercom Line", "Fire Door Relay"]
	_wire_right_order.clear()
	for i in range(_wire_labels.size()):
		_wire_right_order.append(i)
	# Deterministic non-trivial shuffle so wires cross visibly
	if _wire_right_order.size() >= 3:
		var first := _wire_right_order[0]
		_wire_right_order.remove_at(0)
		_wire_right_order.append(first)
	var out: Array[Dictionary] = []
	for l in _wire_labels:
		out.append({"label": l})
	return out

func _build_lie_steps(v: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var kind := str(v.get("kind", ""))
	if kind == PuzzleLogic.KIND_CLASSIFY:
		var ans_d: Dictionary = v.get("answer", {})
		for it in v.get("items", []):
			var iid := str(it["id"])
			var cat := str(ans_d.get(iid, ""))
			var is_fake := cat in ["fake", "forged", "echo", "machine", "unverified", "tampered"]
			out.append({
				"title": "RECORD INSPECTION — AUTHENTIC OR FORGED?",
				"body": str(it["label"]),
				"is_fake": is_fake,
				"reason": "✕ ECHO FORGERY EXPOSED! This record fails physical provenance." if is_fake else "✓ AUTHENTIC PHYSICAL PROOF! Filed into your Case File."
			})
	elif kind == PuzzleLogic.KIND_ROUNDS:
		var rounds: Array = v.get("rounds", [])
		var ans: Array = v.get("answer", [])
		for r in range(rounds.size()):
			var rd: Dictionary = rounds[r]
			var cid := str(ans[r]) if r < ans.size() else ""
			var corr_lbl := ""
			var fake_lbl := ""
			for op in rd.get("options", []):
				if str(op["id"]) == cid:
					corr_lbl = str(op["label"])
				elif fake_lbl.is_empty():
					fake_lbl = str(op["label"])
			out.append({
				"title": "ROUND %d — SPOT THE CONTRADICTION" % (r + 1),
				"body": "%s\n\nCANDIDATE CLAIM: %s" % [str(rd.get("prompt", "")), corr_lbl],
				"is_fake": false,
				"reason": "✓ VERIFIED AGAINST PHYSICAL RECORD: %s" % corr_lbl
			})
	if out.is_empty():
		out.append({"title": "VERIFY PHYSICAL PROOF", "body": _title_text, "is_fake": false, "reason": "✓ Physical evidence verified."})
	return out

func _mode_badge() -> String:
	match _mode:
		Mode.CCTV_SCRUBBER: return "CCTV TAPE SCRUBBER"
		Mode.WIRE_BYPASS: return "RELAY FUSE-BOX BYPASS"
		Mode.SPOT_THE_LIE: return "CONTRADICTION AUDIT"
		_: return "PHYSICAL KEYPAD LOCK"

func _build() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)

	# Header
	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var title_lbl := Label.new()
	title_lbl.text = "%s  •  %s" % [_mode_badge(), _title_text.to_upper()]
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 17)
	title_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	hdr.add_child(title_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(78, 36)
	UITheme.style_button(close_btn, false, 36.0)
	close_btn.pressed.connect(func() -> void: closed.emit())
	hdr.add_child(close_btn)

	# Progress bar
	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 10)
	vb.add_child(prog_row)
	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	prog_row.add_child(_status_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.custom_minimum_size = Vector2(0, 18)
	_progress_bar.max_value = maxf(1.0, float(_steps.size()))
	_progress_bar.value = 0.0
	prog_row.add_child(_progress_bar)

	# Optional Case File Clue sticky strip (so the player ALWAYS knows what clue to use!)
	if not _clues.is_empty():
		var clue_pill := PanelContainer.new()
		clue_pill.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, false))
		vb.add_child(clue_pill)
		var cl := Label.new()
		cl.text = "CASE FILE CLUE:  %s" % _clues[_clues.size() - 1]
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cl.add_theme_font_size_override("font_size", 12)
		cl.add_theme_color_override("font_color", Color(0.96, 0.86, 0.56))
		clue_pill.add_child(cl)

	# Interactive Stage Panel
	var stage := PanelContainer.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.055, 0.07, 0.96)
	st.border_color = Color(0.24, 0.28, 0.34)
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(14)
	stage.add_theme_stylebox_override("panel", st)
	vb.add_child(stage)

	_body_box = VBoxContainer.new()
	_body_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_body_box.add_theme_constant_override("separation", 12)
	stage.add_child(_body_box)

	match _mode:
		Mode.KEYPAD_CRACKER: _build_keypad_ui(_body_box)
		Mode.CCTV_SCRUBBER: _build_scrubber_ui(_body_box)
		Mode.SPOT_THE_LIE: _build_lie_ui(_body_box)
		Mode.WIRE_BYPASS: _build_wire_ui(_body_box)

	_insight_lbl = Label.new()
	_insight_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_insight_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insight_lbl.add_theme_font_size_override("font_size", 13)
	_insight_lbl.add_theme_color_override("font_color", Color(0.86, 0.88, 0.92))
	vb.add_child(_insight_lbl)

	_finish_btn = Button.new()
	_finish_btn.text = "✓  TASK COMPLETE — UNLOCK DOOR ▶"
	_finish_btn.custom_minimum_size = Vector2(0, 50)
	_finish_btn.visible = false
	UITheme.style_button(_finish_btn, true, 50.0)
	_finish_btn.pressed.connect(func() -> void: completed.emit())
	vb.add_child(_finish_btn)

# ==============================================================================
# MODE 1: PHYSICAL KEYPAD / WALL PLATE CRACKER
# ==============================================================================
func _build_keypad_ui(parent: VBoxContainer) -> void:
	var prompt := Label.new()
	prompt.text = "PRESS THE PHYSICAL PLATES IN THE EXACT ORDER PROVED BY YOUR CLUES"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 12)
	prompt.add_theme_color_override("font_color", UITheme.COL_MUTED)
	parent.add_child(prompt)

	var slots_row := HBoxContainer.new()
	slots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slots_row.add_theme_constant_override("separation", 14)
	parent.add_child(slots_row)
	_keypad_slots.clear()
	for i in range(_steps.size()):
		var slot_box := PanelContainer.new()
		slot_box.custom_minimum_size = Vector2(150, 48)
		slot_box.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, true))
		slots_row.add_child(slot_box)
		var sl := Label.new()
		sl.text = "SLOT %d:  [ ___ ]" % (i + 1)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sl.add_theme_font_size_override("font_size", 13)
		sl.add_theme_color_override("font_color", UITheme.COL_TEXT)
		slot_box.add_child(sl)
		_keypad_slots.append(sl)

	var btn_grid := GridContainer.new()
	btn_grid.columns = 2 if _keypad_items.size() >= 4 else 1
	btn_grid.add_theme_constant_override("h_separation", 12)
	btn_grid.add_theme_constant_override("v_separation", 10)
	parent.add_child(btn_grid)
	_keypad_btns.clear()
	for it in _keypad_items:
		var iid := str(it["id"])
		var ilbl := str(it["label"])
		var b := Button.new()
		b.text = "▸  %s" % ilbl
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(260, 50)
		UITheme.style_button(b, false, 50.0)
		b.pressed.connect(func() -> void: _on_keypad_pressed(iid, ilbl, b))
		btn_grid.add_child(b)
		_keypad_btns.append(b)

func _on_keypad_pressed(iid: String, ilbl: String, btn: Button) -> void:
	if _task_done or _step_idx >= _steps.size():
		return
	var expected_id := str(_steps[_step_idx]["id"])
	if iid == expected_id:
		AudioEngine.play_sfx("ui_click", -2.0)
		SettingsManager.trigger_haptic(20)
		btn.disabled = true
		btn.text = "✓  %s  [LOCKED]" % ilbl
		if _step_idx < _keypad_slots.size():
			_keypad_slots[_step_idx].text = "✓  %s" % ilbl.left(18)
			_keypad_slots[_step_idx].add_theme_color_override("font_color", UITheme.COL_OK)
		_insight_lbl.text = "✓ BOLT %d RETRACTED! (%s)" % [_step_idx + 1, ilbl]
		_insight_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
		_step_idx += 1
		_check_complete()
	else:
		_mistakes += 1
		AudioEngine.play_sfx("glitch_hit", -5.0)
		SettingsManager.trigger_haptic(35)
		_insight_lbl.text = "✕ WRONG PLATE — Hint: Look for \"%s\" next!" % str(_steps[_step_idx]["label"])
		_insight_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)

# ==============================================================================
# MODE 2: INTERACTIVE CCTV SECURITY TAPE SCRUBBER
# ==============================================================================
func _build_scrubber_ui(parent: VBoxContainer) -> void:
	_scrub_canvas = _ScrubFrameCanvas.new()
	_scrub_canvas.custom_minimum_size = Vector2(560, 175)
	_scrub_canvas.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(_scrub_canvas)

	_scrub_time_lbl = Label.new()
	_scrub_time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scrub_time_lbl.add_theme_font_size_override("font_size", 13)
	_scrub_time_lbl.add_theme_color_override("font_color", Color(0.74, 0.90, 0.98))
	parent.add_child(_scrub_time_lbl)

	_scrub_slider = HSlider.new()
	_scrub_slider.min_value = 0.0
	_scrub_slider.max_value = 1.0
	_scrub_slider.step = 0.005
	_scrub_slider.value = 0.05
	_scrub_slider.custom_minimum_size = Vector2(540, 34)
	_scrub_slider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_scrub_slider.value_changed.connect(_on_scrub_changed)
	parent.add_child(_scrub_slider)

	_scrub_mark_btn = Button.new()
	_scrub_mark_btn.text = "⚑  MARK TAMPERED FRAME"
	_scrub_mark_btn.custom_minimum_size = Vector2(360, 50)
	_scrub_mark_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(_scrub_mark_btn, true, 50.0)
	_scrub_mark_btn.pressed.connect(_on_scrub_mark_pressed)
	parent.add_child(_scrub_mark_btn)

func _on_scrub_changed(val: float) -> void:
	if not is_instance_valid(_scrub_canvas) or _step_idx >= _steps.size():
		return
	var tgt := float(_steps[_step_idx]["target"])
	var dist := absf(val - tgt)
	_scrub_canvas.scrub_pos = val
	_scrub_canvas.target_pos = tgt
	_scrub_canvas.caption = str(_steps[_step_idx]["caption"])
	_scrub_canvas.queue_redraw()
	var sec := val * 10.0
	if dist <= 0.085:
		_scrub_time_lbl.text = "03:17:%05.2f  —  ⚠ RED SPLICE DETECTED! TAP MARK BELOW!" % sec
		_scrub_time_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	else:
		_scrub_time_lbl.text = "03:17:%05.2f  —  Drag slider to find the red glitch frame..." % sec
		_scrub_time_lbl.add_theme_color_override("font_color", Color(0.74, 0.90, 0.98))

func _on_scrub_mark_pressed() -> void:
	if _task_done or _step_idx >= _steps.size():
		return
	var tgt := float(_steps[_step_idx]["target"])
	if absf(_scrub_slider.value - tgt) <= 0.095:
		AudioEngine.play_sfx("ui_click", -2.0)
		SettingsManager.trigger_haptic(24)
		_insight_lbl.text = "✓ ECHO SPLICE LOGGED! (%s)" % str(_steps[_step_idx]["label"])
		_insight_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
		_step_idx += 1
		_check_complete()
		if not _task_done:
			_on_scrub_changed(_scrub_slider.value)
	else:
		_mistakes += 1
		AudioEngine.play_sfx("glitch_hit", -5.0)
		SettingsManager.trigger_haptic(30)
		var dir := "RIGHT ▶" if _scrub_slider.value < tgt else "◀ LEFT"
		_insight_lbl.text = "No splice here — scrub %s until the screen flashes red!" % dir
		_insight_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)

# ==============================================================================
# MODE 3: SIDE-BY-SIDE CONTRADICTION CONFRONTATION ("SPOT THE LIE")
# ==============================================================================
func _build_lie_ui(parent: VBoxContainer) -> void:
	_lie_title_lbl = Label.new()
	_lie_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lie_title_lbl.add_theme_font_size_override("font_size", 13)
	_lie_title_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	parent.add_child(_lie_title_lbl)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(600, 120)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, true))
	parent.add_child(card)
	_lie_body_lbl = Label.new()
	_lie_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lie_body_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lie_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lie_body_lbl.add_theme_font_size_override("font_size", 16)
	_lie_body_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	card.add_child(_lie_body_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)

	_lie_real_btn = Button.new()
	_lie_real_btn.text = "✓  AUTHENTIC PROOF"
	_lie_real_btn.custom_minimum_size = Vector2(265, 56)
	UITheme.style_button(_lie_real_btn, false, 56.0)
	_lie_real_btn.pressed.connect(func() -> void: _on_lie_judge(false))
	row.add_child(_lie_real_btn)

	_lie_fake_btn = Button.new()
	_lie_fake_btn.text = "✕  EXPOSE ECHO LIE"
	_lie_fake_btn.custom_minimum_size = Vector2(265, 56)
	UITheme.style_button(_lie_fake_btn, true, 56.0)
	_lie_fake_btn.pressed.connect(func() -> void: _on_lie_judge(true))
	row.add_child(_lie_fake_btn)

func _on_lie_judge(claimed_fake: bool) -> void:
	if _task_done or _step_idx >= _steps.size():
		return
	var stp: Dictionary = _steps[_step_idx]
	if claimed_fake == bool(stp.get("is_fake", false)):
		AudioEngine.play_sfx("ui_click", -2.0)
		SettingsManager.trigger_haptic(22)
		_insight_lbl.text = str(stp.get("reason", "✓ Verified!"))
		_insight_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
		_step_idx += 1
		_check_complete()
		if not _task_done:
			_refresh_mode_ui()
	else:
		_mistakes += 1
		AudioEngine.play_sfx("glitch_hit", -5.0)
		SettingsManager.trigger_haptic(35)
		_insight_lbl.text = "✕ Look closer — %s" % ("ECHO forged this one! Tap EXPOSE ECHO LIE." if bool(stp.get("is_fake", false)) else "This one is real physical proof! Tap AUTHENTIC PROOF.")
		_insight_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)

# ==============================================================================
# MODE 4: INTERACTIVE RELAY FUSE-BOX WIRE PATCHING
# ==============================================================================
func _build_wire_ui(parent: VBoxContainer) -> void:
	var tip := Label.new()
	tip.text = "TAP A LEFT POWER TERMINAL, THEN TAP ITS MATCHING RIGHT SOCKET TO BYPASS ECHO"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 12)
	tip.add_theme_color_override("font_color", UITheme.COL_MUTED)
	parent.add_child(tip)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 8)
	parent.add_child(hbox)

	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 10)
	hbox.add_child(left_col)

	_wire_canvas = _WireBoardCanvas.new()
	_wire_canvas.custom_minimum_size = Vector2(180, maxf(160.0, float(_wire_labels.size()) * 58.0))
	hbox.add_child(_wire_canvas)

	var right_col := VBoxContainer.new()
	right_col.add_theme_constant_override("separation", 10)
	hbox.add_child(right_col)

	_wire_left_btns.clear()
	_wire_right_btns.clear()
	for i in range(_wire_labels.size()):
		var lb := Button.new()
		lb.text = "%d. %s  ●" % [i + 1, _wire_labels[i].left(20)]
		lb.custom_minimum_size = Vector2(225, 48)
		UITheme.style_button(lb, false, 48.0)
		var idx_l := i
		lb.pressed.connect(func() -> void: _on_wire_left(idx_l))
		left_col.add_child(lb)
		_wire_left_btns.append(lb)

		var target_idx := _wire_right_order[i]
		var rb := Button.new()
		rb.text = "●  SOCKET #%d (%s)" % [target_idx + 1, _wire_labels[target_idx].left(12)]
		rb.custom_minimum_size = Vector2(225, 48)
		UITheme.style_button(rb, false, 48.0)
		var idx_r := i
		rb.pressed.connect(func() -> void: _on_wire_right(idx_r, target_idx))
		right_col.add_child(rb)
		_wire_right_btns.append(rb)

func _on_wire_left(idx: int) -> void:
	if _task_done or _wire_left_btns[idx].disabled:
		return
	_wire_selected_left = idx
	AudioEngine.play_sfx("ui_click", -5.0)
	_insight_lbl.text = "Selected wire #%d (%s) — now tap SOCKET #%d on the right!" % [idx + 1, _wire_labels[idx], idx + 1]
	_insight_lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.50))

func _on_wire_right(slot_row: int, target_idx: int) -> void:
	if _task_done or _wire_selected_left == -1:
		_insight_lbl.text = "First tap a glowing wire terminal on the LEFT side!"
		return
	if _wire_selected_left == target_idx:
		AudioEngine.play_sfx("ui_click", -2.0)
		SettingsManager.trigger_haptic(24)
		_wire_pairs.append(Vector2i(_wire_selected_left, slot_row))
		_wire_left_btns[_wire_selected_left].disabled = true
		_wire_right_btns[slot_row].disabled = true
		_wire_canvas.total_rows = _wire_labels.size()
		_wire_canvas.pairs = _wire_pairs.duplicate()
		_wire_canvas.queue_redraw()
		_insight_lbl.text = "⚡ CIRCUIT #%d BRIDGED OUTSIDE ECHO CONTROL!" % (target_idx + 1)
		_insight_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
		_wire_selected_left = -1
		_step_idx += 1
		_check_complete()
	else:
		_mistakes += 1
		AudioEngine.play_sfx("glitch_hit", -5.0)
		SettingsManager.trigger_haptic(32)
		_insight_lbl.text = "✕ Short circuit! Wire #%d connects to SOCKET #%d." % [_wire_selected_left + 1, _wire_selected_left + 1]
		_insight_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)

# ==============================================================================
# SHARED PROGRESS & COMPLETION
# ==============================================================================
func _refresh_mode_ui() -> void:
	_progress_bar.value = float(_step_idx)
	_status_lbl.text = "STEP %d / %d" % [mini(_step_idx + 1, _steps.size()), _steps.size()]
	if _mode == Mode.CCTV_SCRUBBER and _step_idx < _steps.size():
		_on_scrub_changed(_scrub_slider.value)
	elif _mode == Mode.SPOT_THE_LIE and _step_idx < _steps.size():
		var stp: Dictionary = _steps[_step_idx]
		_lie_title_lbl.text = str(stp.get("title", "AUDIT"))
		_lie_body_lbl.text = str(stp.get("body", ""))
		_insight_lbl.text = "Compare against your Case File clues and pass judgment."
	elif _mode == Mode.KEYPAD_CRACKER:
		_insight_lbl.text = "Tap the first physical plate in order."
	elif _mode == Mode.WIRE_BYPASS:
		_insight_lbl.text = "Tap a left power terminal, then tap its matching socket on the right."

func _check_complete() -> void:
	_progress_bar.value = float(_step_idx)
	if _step_idx >= _steps.size():
		_task_done = true
		_status_lbl.text = "COMPLETED (%d / %d)" % [_steps.size(), _steps.size()]
		var rank := "★ FLAWLESS DETECTIVE" if _mistakes == 0 else "⚡ ECHO OUTSMARTED"
		_insight_lbl.text = "%s  —  THE NEXT DOOR IS NOW UNLOCKED!" % rank
		_insight_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.44))
		_finish_btn.visible = true
		if is_instance_valid(_scrub_mark_btn):
			_scrub_mark_btn.visible = false
		if is_instance_valid(_lie_real_btn):
			_lie_real_btn.disabled = true
			_lie_fake_btn.disabled = true
	else:
		_status_lbl.text = "STEP %d / %d" % [_step_idx + 1, _steps.size()]


class _ScrubFrameCanvas extends Control:
	var scrub_pos: float = 0.05
	var target_pos: float = 0.5
	var caption: String = ""

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var font := ThemeDB.fallback_font
		var near := absf(scrub_pos - target_pos) <= 0.095
		draw_rect(Rect2(0, 0, w, h), Color(0.14, 0.04, 0.05) if near else Color(0.03, 0.05, 0.07), true)
		# Surveillance room silhouette moving smoothly with scrub_pos
		draw_rect(Rect2(26, 28, w - 52, h - 54), Color(0.10, 0.14, 0.17), true)
		var fig_x := lerpf(70.0, w - 70.0, scrub_pos)
		draw_circle(Vector2(fig_x, h * 0.45), 14.0, Color(0.03, 0.04, 0.05))
		draw_rect(Rect2(fig_x - 16, h * 0.45 + 14, 32, 46), Color(0.04, 0.05, 0.06), true)
		if near:
			draw_rect(Rect2(0, h * 0.34, w, 24), Color(0.95, 0.14, 0.14, 0.55), true)
			draw_string(font, Vector2(w * 0.24, h * 0.45), "!! ECHO SPLICE CUT DETECTED !!", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.94, 0.94))
		for y in range(0, int(h), 4):
			draw_line(Vector2(0, y), Vector2(w, y), Color(0.0, 0.0, 0.0, 0.22), 1.0)
		draw_string(font, Vector2(12, 20), "CCTV PLAYBACK  //  %s" % caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.86, 0.94, 1.0))
		draw_rect(Rect2(0, 0, w, h), Color(0.95, 0.20, 0.18) if near else Color(0.28, 0.36, 0.42), false, 2.0)


class _WireBoardCanvas extends Control:
	var total_rows: int = 3
	var pairs: Array[Vector2i] = []

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.04, 0.05), true)
		var cols := [Color(0.95, 0.72, 0.22), Color(0.32, 0.88, 0.58), Color(0.45, 0.78, 0.98), Color(0.94, 0.42, 0.42)]
		var step_y := h / maxf(1.0, float(total_rows))
		for p in pairs:
			var y1 := (float(p.x) + 0.5) * step_y
			var y2 := (float(p.y) + 0.5) * step_y
			var col: Color = cols[p.x % cols.size()]
			draw_line(Vector2(4, y1), Vector2(w - 4, y2), col, 5.0, true)
			draw_circle(Vector2(8, y1), 6.0, col)
			draw_circle(Vector2(w - 8, y2), 6.0, col)
