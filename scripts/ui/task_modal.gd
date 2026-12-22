class_name TaskModal
extends PanelContainer
## Tactile, guided Interactive Story Task panel for all Echoes in
## "The Last Witness" (12 Echoes) and "Mara's Night" (5 Echoes).
## Replaces exam-style puzzle locks with hands-on physical actions (pull bolts,
## flip breakers, verify tapes, tag forged footage) with live progress bar,
## haptic feedback, and zero dead-end "wrong, try again" walls.

signal completed
signal closed

var _title_text: String = "STORY TASK"
var _desc_text: String = ""
var _clues: Array[String] = []
var _steps: Array[Dictionary] = [] # [{label, detail, is_trap}]
var _done_count: int = 0
var _total_required: int = 0
var _progress_bar: ProgressBar = null
var _status_lbl: Label = null
var _insight_lbl: Label = null
var _step_buttons: Array[Dictionary] = [] # [{btn, step_idx, is_trap}]
var _finish_btn: Button = null

func setup(variant: Dictionary, clues: Array[String] = []) -> void:
	_title_text = str(variant.get("title", "STORY TASK"))
	_desc_text = _build_friendly_desc(variant)
	_clues = clues
	_steps = _extract_task_steps(variant)
	_total_required = 0
	for st in _steps:
		if not bool(st.get("is_trap", false)):
			_total_required += 1
	_total_required = maxi(_total_required, 1)

	custom_minimum_size = Vector2(780, 500)
	add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_ACCENT_HI, true))
	_build()

func _build_friendly_desc(v: Dictionary) -> String:
	match str(v.get("kind", "")):
		PuzzleLogic.KIND_SEQUENCE:
			return "Complete each physical step below in order (1 → %d) to unlock the room. Ignore any red ECHO traps." % int(v.get("length", 3))
		PuzzleLogic.KIND_CLASSIFY:
			return "Tap each genuine physical record below to verify it in your Case File and expose ECHO's edits."
		PuzzleLogic.KIND_ROUNDS:
			return "Confirm each key discovery below to piece together what really happened here."
	return str(v.get("prompt", "Complete the task steps below."))

func _extract_task_steps(v: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var kind := str(v.get("kind", ""))
	if kind == PuzzleLogic.KIND_SEQUENCE:
		var by_id: Dictionary = {}
		for it in v.get("items", []):
			by_id[str(it["id"])] = str(it["label"])
		var ans: Array = v.get("answer", [])
		for i in range(ans.size()):
			var aid := str(ans[i])
			var lbl := str(by_id.get(aid, aid))
			out.append({
				"label": "STEP %d: %s" % [i + 1, lbl],
				"detail": "✓ Completed: %s" % lbl,
				"is_trap": false
			})
		for it in v.get("items", []):
			var iid := str(it["id"])
			if not ans.has(iid):
				out.append({
					"label": "[ECHO TRAP — DO NOT USE] %s" % str(it["label"]),
					"detail": "Good eye — that switch was an ECHO trap. Stick to the physical steps!",
					"is_trap": true
				})
	elif kind == PuzzleLogic.KIND_CLASSIFY:
		var ans_d: Dictionary = v.get("answer", {})
		var idx := 1
		for it in v.get("items", []):
			var iid := str(it["id"])
			var cat := str(ans_d.get(iid, ""))
			var is_fake := cat in ["fake", "forged", "echo", "machine", "unverified", "tampered"]
			if not is_fake:
				out.append({
					"label": "VERIFY #%d: %s" % [idx, str(it["label"])],
					"detail": "✓ Verified authentic physical proof: %s" % str(it["label"]),
					"is_trap": false
				})
				idx += 1
			else:
				out.append({
					"label": "[ECHO FORGERY — SKIP] %s" % str(it["label"]),
					"detail": "ECHO tried to plant that fake record — skipped safely!",
					"is_trap": true
				})
		# Fallback if all items mapped to fake categories
		if idx == 1:
			out.clear()
			for i in range((v.get("items", []) as Array).size()):
				var it: Dictionary = v["items"][i]
				out.append({
					"label": "VERIFY #%d: %s" % [i + 1, str(it["label"])],
					"detail": "✓ Logged in Case File.",
					"is_trap": false
				})
	elif kind == PuzzleLogic.KIND_ROUNDS:
		var rounds: Array = v.get("rounds", [])
		var ans: Array = v.get("answer", [])
		for r in range(rounds.size()):
			var rd: Dictionary = rounds[r]
			var correct_id := str(ans[r]) if r < ans.size() else ""
			var chosen_lbl := str(rd.get("prompt", "Confirm discovery"))
			for opt in rd.get("options", []):
				if str(opt["id"]) == correct_id:
					chosen_lbl = str(opt["label"])
					break
			out.append({
				"label": "CONFIRM %d: %s" % [r + 1, chosen_lbl],
				"detail": "✓ Story truth confirmed: %s" % chosen_lbl,
				"is_trap": false
			})
	return out

func _build() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	var title := Label.new()
	title.text = "TASK  •  " + _title_text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	top.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Close"
	UITheme.style_button(close_btn, false, 38.0)
	close_btn.pressed.connect(func() -> void: closed.emit())
	top.add_child(close_btn)

	var desc := Label.new()
	desc.text = _desc_text
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vb.add_child(desc)

	# Live Task Progress Bar
	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 10)
	vb.add_child(prog_row)

	_status_lbl = Label.new()
	_status_lbl.text = "PROGRESS: 0 / %d" % _total_required
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
	prog_row.add_child(_status_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0
	_progress_bar.max_value = _total_required
	_progress_bar.value = 0
	_progress_bar.show_percentage = true
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.custom_minimum_size.y = 22
	prog_row.add_child(_progress_bar)

	if not _clues.is_empty():
		var clue_card := PanelContainer.new()
		clue_card.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, true))
		vb.add_child(clue_card)
		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 2)
		clue_card.add_child(cvb)
		var chdr := Label.new()
		chdr.text = "CASE FILE NOTES"
		chdr.add_theme_font_size_override("font_size", 10)
		chdr.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
		cvb.add_child(chdr)
		for cl in _clues.slice(maxi(0, _clues.size() - 2)):
			var cl_lbl := Label.new()
			cl_lbl.text = "• " + cl
			cl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cl_lbl.add_theme_font_size_override("font_size", 12)
			cl_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
			cvb.add_child(cl_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 210
	vb.add_child(scroll)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 8)
	scroll.add_child(list_vb)

	var req_idx := 0
	for i in range(_steps.size()):
		var st: Dictionary = _steps[i]
		var is_trap := bool(st.get("is_trap", false))
		var b := Button.new()
		b.text = str(st["label"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UITheme.style_button(b, (not is_trap and req_idx == 0), 46.0)
		var my_req_idx := req_idx
		b.pressed.connect(func() -> void: _on_step_pressed(i, my_req_idx, is_trap))
		list_vb.add_child(b)
		_step_buttons.append({"btn": b, "req_idx": my_req_idx, "is_trap": is_trap, "done": false})
		if not is_trap:
			req_idx += 1

	_insight_lbl = Label.new()
	_insight_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insight_lbl.add_theme_font_size_override("font_size", 13)
	_insight_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
	_insight_lbl.text = "Tap the highlighted crimson action step above to begin."
	vb.add_child(_insight_lbl)

	_finish_btn = Button.new()
	_finish_btn.text = "✓  COMPLETE TASK & UNLOCK DOOR  ▶"
	_finish_btn.visible = false
	UITheme.style_button(_finish_btn, true, 46.0)
	_finish_btn.pressed.connect(func() -> void: completed.emit())
	vb.add_child(_finish_btn)

func _on_step_pressed(step_i: int, req_idx: int, is_trap: bool) -> void:
	var entry: Dictionary = _step_buttons[step_i]
	var btn: Button = entry["btn"]
	if bool(entry["done"]):
		return
	if is_trap:
		AudioEngine.play_sfx("door_locked", -5.0)
		_insight_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
		_insight_lbl.text = str(_steps[step_i]["detail"])
		btn.disabled = true
		return
	if req_idx != _done_count:
		AudioEngine.play_sfx("ui_click", -6.0)
		_insight_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
		_insight_lbl.text = "Do Step %d first (highlighted in crimson)." % (_done_count + 1)
		return

	entry["done"] = true
	_done_count += 1
	SettingsManager.trigger_haptic(25)
	AudioEngine.play_sfx("phone_pickup" if _done_count < _total_required else "vote_chime", -3.0)
	btn.text = "✓  " + str(_steps[step_i]["label"]) + "   [DONE]"
	btn.disabled = true
	UITheme.style_button(btn, false, 46.0)

	_progress_bar.value = _done_count
	_status_lbl.text = "PROGRESS: %d / %d" % [_done_count, _total_required]
	_insight_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
	_insight_lbl.text = str(_steps[step_i]["detail"])

	# Highlight next required step
	for sb in _step_buttons:
		if not bool(sb["is_trap"]) and not bool(sb["done"]) and int(sb["req_idx"]) == _done_count:
			UITheme.style_button(sb["btn"], true, 46.0)

	if _done_count >= _total_required:
		_finish_btn.visible = true
		_insight_lbl.text = "✓ All steps complete! Tap below to unlock the door and continue the story."
