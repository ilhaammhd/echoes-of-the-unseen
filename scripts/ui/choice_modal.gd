class_name ChoiceModal
extends PanelContainer
## Presents chapter choices and the Lap 11 Final Decision with clear availability
## indicators and recoverable confirmation warnings for high-consequence choices.

signal option_chosen(option_id: String)
signal closed

var _warning_box: VBoxContainer = null
var _list_box: VBoxContainer = null
var _pending_option_id: String = ""

func setup(title_text: String, prompt_text: String, options: Array, state: CampaignState = null) -> void:
	custom_minimum_size = Vector2(720, 400)
	add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_BORDER, true))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	var hdr := Label.new()
	hdr.text = title_text
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	top.add_child(hdr)

	var cancel := Button.new()
	cancel.text = "Close"
	UITheme.style_button(cancel, false, 36.0)
	cancel.pressed.connect(func() -> void: closed.emit())
	top.add_child(cancel)

	var prompt := Label.new()
	prompt.text = prompt_text
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.add_theme_font_size_override("font_size", 15)
	prompt.add_theme_color_override("font_color", UITheme.COL_TEXT)
	vb.add_child(prompt)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_box)

	for opt in options:
		var oid := str(opt["id"])
		var available := true
		var lock_reason := ""
		if state != null and not EndingResolver.is_option_available(opt, state):
			available = false
			if opt.get("requires_corroborations", false) == true and not state.has_all_corroborations():
				lock_reason = " [Requires C1, C2, C3 — %d/3 found]" % state.corroboration_count()
			elif opt.get("requires_fragments", false) == true and not state.has_all_fragments():
				lock_reason = " [Requires F1–F5 — %d/5 found]" % state.fragment_count()

		var btn := Button.new()
		btn.text = str(opt["label"]) + lock_reason
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.disabled = not available
		UITheme.style_button(btn, oid in ["revoke", "publish"], 46.0)
		var warn := str(opt.get("warning", ""))
		btn.pressed.connect(func() -> void:
			if not warn.is_empty():
				_show_warning(oid, warn)
			else:
				option_chosen.emit(oid)
		)
		_list_box.add_child(btn)

	_warning_box = VBoxContainer.new()
	_warning_box.add_theme_constant_override("separation", 10)
	_warning_box.visible = false
	vb.add_child(_warning_box)

func _show_warning(oid: String, warn_text: String) -> void:
	_pending_option_id = oid
	for c in _warning_box.get_children():
		c.queue_free()
	var wlbl := Label.new()
	wlbl.text = "WARNING: " + warn_text
	wlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wlbl.add_theme_font_size_override("font_size", 14)
	wlbl.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	_warning_box.add_child(wlbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_warning_box.add_child(row)

	var back := Button.new()
	back.text = "Reconsider"
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(back, false, 40.0)
	back.pressed.connect(func() -> void:
		_warning_box.visible = false
		_list_box.visible = true
	)
	row.add_child(back)

	var proceed := Button.new()
	proceed.text = "Confirm Decision"
	proceed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(proceed, true, 40.0)
	proceed.pressed.connect(func() -> void: option_chosen.emit(_pending_option_id))
	row.add_child(proceed)

	_list_box.visible = false
	_warning_box.visible = true
