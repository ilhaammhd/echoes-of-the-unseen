class_name JournalModal
extends PanelContainer
## In-game Evidence History & Story Journal for the Experiment 017 campaign.
## Shows immutable player observations, red ECHO provenance tags, anchor fragment
## progress (F1-F5) and optional corroborations (C1-C3). Never reveals hidden truth fields.

signal closed

func setup(state: CampaignState, current_objective: String) -> void:
	custom_minimum_size = Vector2(780, 500)
	add_theme_stylebox_override("panel", UITheme.make_panel_style(bool(SettingsManager.get_setting("high_contrast_ui", false)), UITheme.COL_BORDER, true))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	var hdr := Label.new()
	hdr.text = "ARCHIVE JOURNAL  |  LAP %02d / 12  |  FRAGMENTS %d/5  |  CORROBORATIONS %d/3" % [
		state.chapter, state.fragment_count(), state.corroboration_count()
	]
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_size_override("font_size", 15)
	hdr.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI)
	top.add_child(hdr)

	var close_btn := Button.new()
	close_btn.text = "Close"
	UITheme.style_button(close_btn, false, 36.0)
	close_btn.pressed.connect(func() -> void: closed.emit())
	top.add_child(close_btn)

	var obj := Label.new()
	obj.text = "CURRENT OBJECTIVE: " + current_objective
	obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	obj.add_theme_font_size_override("font_size", 13)
	obj.add_theme_color_override("font_color", UITheme.COL_OK)
	vb.add_child(obj)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(tabs)

	# Tab 1: Evidence Cards
	var ev_scroll := ScrollContainer.new()
	ev_scroll.name = "Evidence (%d)" % state.evidence.size()
	tabs.add_child(ev_scroll)
	var ev_vb := VBoxContainer.new()
	ev_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ev_vb.add_theme_constant_override("separation", 8)
	ev_scroll.add_child(ev_vb)

	if state.evidence.is_empty():
		var empty := Label.new()
		empty.text = "No evidence logged yet. Inspect physical registers, seals, and terminals."
		empty.add_theme_color_override("font_color", UITheme.COL_MUTED)
		ev_vb.add_child(empty)
	else:
		for e in state.evidence:
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", UITheme.make_hud_pill_style(false, bool(e.get("echo", false))))
			ev_vb.add_child(card)
			var cvb := VBoxContainer.new()
			cvb.add_theme_constant_override("separation", 3)
			card.add_child(cvb)
			var tag := "  [RED ECHO LABEL — MACHINE AUTHORED]" if bool(e.get("echo", false)) else "  [PHYSICAL / ARCHIVE]"
			var t := Label.new()
			t.text = "%s%s" % [str(e.get("title", "")), tag]
			t.add_theme_font_size_override("font_size", 14)
			t.add_theme_color_override("font_color", UITheme.COL_ACCENT_HI if bool(e.get("echo", false)) else UITheme.COL_TEXT)
			cvb.add_child(t)
			var meta := Label.new()
			meta.text = "Lap %02d  |  Source: %s  |  Issuer: %s  |  Serial: %s" % [
				int(e.get("chapter", 1)), str(e.get("source_type", "")), str(e.get("issuer", "")), str(e.get("serial", ""))
			]
			meta.add_theme_font_size_override("font_size", 11)
			meta.add_theme_color_override("font_color", UITheme.COL_MUTED)
			cvb.add_child(meta)
			var p := Label.new()
			p.text = str(e.get("payload", ""))
			p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			p.add_theme_font_size_override("font_size", 13)
			cvb.add_child(p)

	# Tab 2: Journal Log
	var j_scroll := ScrollContainer.new()
	j_scroll.name = "Journal Log (%d)" % state.journal.size()
	tabs.add_child(j_scroll)
	var j_vb := VBoxContainer.new()
	j_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	j_vb.add_theme_constant_override("separation", 6)
	j_scroll.add_child(j_vb)
	if state.journal.is_empty():
		var empty_j := Label.new()
		empty_j.text = "No observations recorded yet."
		empty_j.add_theme_color_override("font_color", UITheme.COL_MUTED)
		j_vb.add_child(empty_j)
	else:
		for i in range(state.journal.size() - 1, -1, -1):
			var item: Dictionary = state.journal[i]
			var jl := Label.new()
			jl.text = "[Lap %02d]  %s" % [int(item.get("chapter", 1)), str(item.get("text", ""))]
			jl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			jl.add_theme_font_size_override("font_size", 13)
			j_vb.add_child(jl)

	# Tab 3: Seed & Run Summary
	var sum_vb := VBoxContainer.new()
	sum_vb.name = "Run Info"
	sum_vb.add_theme_constant_override("separation", 8)
	tabs.add_child(sum_vb)
	var info := Label.new()
	info.text = "Campaign Seed: %d\nUnlocked Endings: %d / 7\nFragments Collected: %s\nCorroborations Collected: %s\n\nRule Reminder: A red ECHO label indicates machine-authored material. Cross-verify claims against broken-circle seals, mechanical counters, and independent ledgers." % [
		state.campaign_seed,
		CampaignSave.unlocked_endings().size(),
		", ".join(ChapterLibrary.FRAGMENTS.filter(func(f: String) -> bool: return state.has_evidence(f))),
		", ".join(ChapterLibrary.CORROBORATIONS.filter(func(c: String) -> bool: return state.has_evidence(c)))
	]
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 14)
	sum_vb.add_child(info)
