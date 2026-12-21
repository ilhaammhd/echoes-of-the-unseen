class_name PuzzleModal
extends PanelContainer
## Interactive, touch- and mouse-friendly puzzle UI for all 12 Experiment 017 laps.
## Supports "sequence", "classify", and "rounds" puzzle kinds using ONLY the public_view
## (never receives the canonical answer).

signal submitted(submission: Variant)
signal hint_requested
signal closed

var _view: Dictionary = {}
var _clues: Array[String] = []
var _hint_count: int = 0
var _hint_btn: Button = null
var _seq_order: Array[String] = []
var _seq_display: Label = null
var _seq_buttons: Dictionary = {}
var _classify_map: Dictionary = {}
var _classify_btns: Dictionary = {}
var _round_picks: Array[String] = []
var _round_btns: Array = []
var _feedback_lbl: Label = null
var _hint_lbl: Label = null

func setup(public_view: Dictionary, clues: Array[String] = []) -> void:
	_view = public_view
	_clues = clues
	custom_minimum_size = Vector2(780, 510)
	add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_BORDER, true))
	_build()

func show_feedback(text: String, is_error: bool = true) -> void:
	if is_instance_valid(_feedback_lbl):
		_feedback_lbl.text = text
		_feedback_lbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI if is_error else UITheme.COL_OK)
		_feedback_lbl.visible = not text.is_empty()

func show_hint(text: String) -> void:
	if is_instance_valid(_hint_lbl):
		_hint_lbl.text = "HINT: " + text
		_hint_lbl.visible = not text.is_empty()

func _build() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	var title := Label.new()
	title.text = str(_view.get("title", "PUZZLE"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	top.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Close"
	UITheme.style_button(close_btn, false, 38.0)
	close_btn.pressed.connect(func() -> void: closed.emit())
	top.add_child(close_btn)

	var prompt := Label.new()
	prompt.text = str(_view.get("prompt", ""))
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.add_theme_font_size_override("font_size", 14)
	prompt.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vb.add_child(prompt)

	if not _clues.is_empty():
		var clue_card := PanelContainer.new()
		clue_card.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, true))
		vb.add_child(clue_card)
		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 3)
		clue_card.add_child(cvb)
		var chdr := Label.new()
		chdr.text = "CLUES YOU FOUND (COMPARE BEFORE DECIDING)"
		chdr.add_theme_font_size_override("font_size", 11)
		chdr.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
		cvb.add_child(chdr)
		for cl in _clues:
			var cl_lbl := Label.new()
			cl_lbl.text = "• " + cl
			cl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cl_lbl.add_theme_font_size_override("font_size", 12)
			cl_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
			cvb.add_child(cl_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 240
	vb.add_child(scroll)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)

	match str(_view.get("kind", "")):
		PuzzleLogic.KIND_SEQUENCE:
			_build_sequence(body)
		PuzzleLogic.KIND_CLASSIFY:
			_build_classify(body)
		PuzzleLogic.KIND_ROUNDS:
			_build_rounds(body)

	_feedback_lbl = Label.new()
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_size_override("font_size", 14)
	_feedback_lbl.visible = false
	vb.add_child(_feedback_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_lbl.add_theme_font_size_override("font_size", 13)
	_hint_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
	_hint_lbl.visible = false
	vb.add_child(_hint_lbl)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	vb.add_child(footer)

	_hint_btn = Button.new()
	_hint_btn.text = "Need a Hint?"
	UITheme.style_button(_hint_btn, false, 42.0)
	_hint_btn.pressed.connect(func() -> void:
		_hint_count += 1
		_hint_btn.text = "More Help (%d/3)" % mini(_hint_count + 1, 3) if _hint_count < 3 else "Hint Shown (3/3)"
		hint_requested.emit()
	)
	footer.add_child(_hint_btn)

	if str(_view.get("kind", "")) == PuzzleLogic.KIND_SEQUENCE:
		var clr_btn := Button.new()
		clr_btn.text = "Clear Order"
		UITheme.style_button(clr_btn, false, 42.0)
		clr_btn.pressed.connect(_clear_sequence)
		footer.add_child(clr_btn)

	var submit_btn := Button.new()
	submit_btn.text = "Submit Answer"
	submit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(submit_btn, true, 42.0)
	submit_btn.pressed.connect(_on_submit)
	footer.add_child(submit_btn)

func _build_sequence(parent: VBoxContainer) -> void:
	var target_len := int(_view.get("length", 3))
	_seq_display = Label.new()
	_seq_display.text = "SELECTED ORDER (0 / %d): —" % target_len
	_seq_display.add_theme_font_size_override("font_size", 14)
	_seq_display.add_theme_color_override("font_color", UITheme.COL_OK)
	parent.add_child(_seq_display)

	for item in _view.get("items", []):
		var iid := str(item["id"])
		var btn := Button.new()
		btn.text = str(item["label"])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UITheme.style_button(btn, false, 44.0)
		btn.pressed.connect(func() -> void: _toggle_seq_item(iid, target_len))
		parent.add_child(btn)
		_seq_buttons[iid] = btn

func _toggle_seq_item(iid: String, target_len: int) -> void:
	if _seq_order.has(iid):
		_seq_order.erase(iid)
	elif _seq_order.size() < target_len:
		_seq_order.append(iid)
	_refresh_sequence(target_len)

func _clear_sequence() -> void:
	_seq_order.clear()
	_refresh_sequence(int(_view.get("length", 3)))

func _refresh_sequence(target_len: int) -> void:
	_seq_display.text = "SELECTED ORDER (%d / %d): %s" % [_seq_order.size(), target_len, " -> ".join(_seq_order) if not _seq_order.is_empty() else "—"]
	for iid in _seq_buttons.keys():
		var idx := _seq_order.find(iid)
		var btn: Button = _seq_buttons[iid]
		UITheme.style_button(btn, idx >= 0, 44.0)

func _build_classify(parent: VBoxContainer) -> void:
	var cats: Array = _view.get("categories", [])
	for item in _view.get("items", []):
		var iid := str(item["id"])
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, false))
		parent.add_child(card)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		card.add_child(box)
		var lbl := Label.new()
		lbl.text = str(item["label"])
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 13)
		box.add_child(lbl)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		box.add_child(row)
		_classify_btns[iid] = {}
		for cat in cats:
			var cid := str(cat["id"])
			var b := Button.new()
			b.text = str(cat["label"])
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UITheme.style_button(b, false, 36.0)
			b.pressed.connect(func() -> void: _pick_category(iid, cid))
			row.add_child(b)
			_classify_btns[iid][cid] = b

func _pick_category(iid: String, cid: String) -> void:
	_classify_map[iid] = cid
	for k in _classify_btns[iid].keys():
		UITheme.style_button(_classify_btns[iid][k], k == cid, 36.0)

func _build_rounds(parent: VBoxContainer) -> void:
	var rounds: Array = _view.get("rounds", [])
	_round_picks.resize(rounds.size())
	_round_btns.resize(rounds.size())
	for r in range(rounds.size()):
		_round_picks[r] = ""
		_round_btns[r] = {}
		var rd: Dictionary = rounds[r]
		var rl := Label.new()
		rl.text = str(rd.get("prompt", ""))
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rl.add_theme_font_size_override("font_size", 13)
		rl.add_theme_color_override("font_color", UITheme.COL_OK)
		parent.add_child(rl)
		for opt in rd.get("options", []):
			var oid := str(opt["id"])
			var b := Button.new()
			b.text = str(opt["label"])
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			UITheme.style_button(b, false, 40.0)
			b.pressed.connect(func() -> void: _pick_round(r, oid))
			parent.add_child(b)
			_round_btns[r][oid] = b

func _pick_round(r: int, oid: String) -> void:
	_round_picks[r] = oid
	for k in _round_btns[r].keys():
		UITheme.style_button(_round_btns[r][k], k == oid, 40.0)

func _on_submit() -> void:
	match str(_view.get("kind", "")):
		PuzzleLogic.KIND_SEQUENCE:
			var target_len := int(_view.get("length", 3))
			if _seq_order.size() < target_len:
				show_feedback("Select %d items in order before submitting." % target_len, true)
				return
			submitted.emit(_seq_order.duplicate())
		PuzzleLogic.KIND_CLASSIFY:
			if _classify_map.size() < (_view.get("items", []) as Array).size():
				show_feedback("Classify every item before submitting.", true)
				return
			submitted.emit(_classify_map.duplicate())
		PuzzleLogic.KIND_ROUNDS:
			for p in _round_picks:
				if p.is_empty():
					show_feedback("Select one option for every step before submitting.", true)
					return
			submitted.emit(_round_picks.duplicate())
