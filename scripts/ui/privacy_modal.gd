class_name PrivacyModal
extends PanelContainer

signal closed
signal data_reset

func _ready() -> void:
	custom_minimum_size = Vector2(700, 440)
	var hi := bool(SettingsManager.get_setting("high_contrast_ui", false))
	add_theme_stylebox_override("panel", UITheme.make_panel_style(hi))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	add_child(vb)

	var header := HBoxContainer.new()
	vb.add_child(header)
	var title := Label.new()
	title.text = "PRIVACY POLICY, DATA SAFETY & MULTIPLAYER MODERATION"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UITheme.COL_ACCENT)
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	UITheme.style_button(close_btn, false, 40.0)
	close_btn.pressed.connect(func() -> void: closed.emit())
	header.add_child(close_btn)

	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.text = "[b]1. Zero Personal Device Harvesting[/b]\n" \
		+ "Echoes of the Unseen tracks only in-game narrative choices (Compliance, Defiance, and Investigation counts) stored locally in [code]user://savegame.json[/code]. No device IDs, advertising identifiers, contacts, location data, or external analytics telemetry are ever collected.\n\n" \
		+ "[b]2. Friends-Only Invite Rooms[/b]\n" \
		+ "Multiplayer rooms are private and accessible exclusively via 6-character invite codes shared directly among friends. Ephemeral session tokens allow reconnects during a match without requiring email or phone registration.\n\n" \
		+ "[b]3. Authoritative Security, Chat Filtering & Abuse Reporting[/b]\n" \
		+ "• Hidden psychological roles, secret objectives, votes, and match outcomes are computed strictly on the authoritative server.\n" \
		+ "• In-game chat passes through automated rate-limiting and profanity/abuse filtering.\n" \
		+ "• You can Mute/Block any player locally or submit an Abuse Report directly from the in-game Role & Vote drawer.\n"
	vb.add_child(body)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	vb.add_child(footer)

	var status_lbl := Label.new()
	status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	status_lbl.text = "Local save location: user://savegame.json"
	footer.add_child(status_lbl)

	var wipe_btn := Button.new()
	wipe_btn.text = "ERASE ALL LOCAL SAVE DATA"
	UITheme.style_button(wipe_btn, false, 42.0)
	wipe_btn.pressed.connect(func() -> void:
		SaveManager.reset_all_data()
		status_lbl.text = "All local progress, choice stats, and blocklists erased."
		data_reset.emit()
	)
	footer.add_child(wipe_btn)
