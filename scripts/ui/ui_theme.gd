class_name UITheme
extends RefCounted

# Minimal cinematic psychological horror palette:
# Deep obsidian surfaces, crisp white typography, subtle red warning accents.
const COL_BG_DARK := Color(0.025, 0.027, 0.033, 0.94)
const COL_BG_HIGH_CONTRAST := Color(0.008, 0.008, 0.012, 0.98)
const COL_BORDER := Color(0.22, 0.23, 0.26, 0.72)
const COL_ACCENT := Color(0.76, 0.15, 0.17, 1.0)
const COL_ACCENT_HI := Color(0.92, 0.22, 0.24, 1.0)
const COL_DANGER := Color(0.84, 0.14, 0.16, 1.0)
const COL_OK := Color(0.72, 0.78, 0.74, 1.0)
const COL_TEXT := Color(0.94, 0.94, 0.95, 1.0)
const COL_MUTED := Color(0.56, 0.58, 0.62, 1.0)

static func make_panel_style(high_contrast: bool = false, border_color: Color = COL_BORDER) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_BG_HIGH_CONTRAST if high_contrast else COL_BG_DARK
	sb.border_color = COL_TEXT if high_contrast else border_color
	sb.set_border_width_all(2 if high_contrast else 1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	return sb

static func style_button(btn: Button, warning_accent: bool = false, min_h: float = 44.0) -> void:
	btn.custom_minimum_size.y = min_h
	var hi := bool(SettingsManager.get_setting("high_contrast_ui", false)) if is_instance_valid(SettingsManager) else false
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.14, 0.035, 0.045, 0.95) if warning_accent else Color(0.065, 0.07, 0.082, 0.92)
	if hi:
		normal.bg_color = Color(0.24, 0.03, 0.04, 1.0) if warning_accent else Color(0.03, 0.03, 0.04, 1.0)
	normal.border_color = COL_ACCENT_HI if warning_accent else (COL_TEXT if hi else COL_BORDER)
	normal.set_border_width_all(2 if (warning_accent or hi) else 1)
	normal.set_corner_radius_all(2)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.22, 0.05, 0.06, 0.98) if warning_accent else Color(0.12, 0.125, 0.145, 0.96)
	hover.border_color = COL_ACCENT_HI if warning_accent else COL_TEXT

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = normal.bg_color.darkened(0.2)
	pressed.border_color = COL_ACCENT_HI

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.04, 0.04, 0.05, 0.45)
	disabled.border_color = Color(0.15, 0.15, 0.17, 0.35)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.38, 0.39, 0.42))
	btn.add_theme_font_size_override("font_size", 15)
