class_name UITheme
extends RefCounted

# Cinematic psychological mystery palette:
# Layered obsidian glass, crisp off-white typography, subtle crimson warning accents.
const COL_BG_DARK := Color(0.024, 0.027, 0.036, 0.92)
const COL_BG_PILL := Color(0.022, 0.025, 0.034, 0.80)
const COL_BG_HIGH_CONTRAST := Color(0.008, 0.008, 0.012, 0.98)
const COL_BORDER := Color(0.24, 0.26, 0.30, 0.65)
const COL_ACCENT := Color(0.76, 0.16, 0.18, 1.0)
const COL_ACCENT_HI := Color(0.94, 0.24, 0.26, 1.0)
const COL_DANGER := Color(0.86, 0.16, 0.18, 1.0)
const COL_OK := Color(0.72, 0.82, 0.75, 1.0)
const COL_TEXT := Color(0.94, 0.94, 0.96, 1.0)
const COL_MUTED := Color(0.60, 0.63, 0.68, 1.0)

static var _vignette_tex: GradientTexture2D = null
static var _scrim_tex: GradientTexture2D = null

static func get_left_scrim_texture() -> GradientTexture2D:
	if _scrim_tex != null:
		return _scrim_tex
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.36, 0.68, 1.0])
	grad.colors = PackedColorArray([
		Color(0.010, 0.012, 0.018, 0.94),
		Color(0.010, 0.012, 0.018, 0.78),
		Color(0.010, 0.012, 0.018, 0.28),
		Color(0.010, 0.012, 0.018, 0.02)
	])
	var tex := GradientTexture2D.new()
	tex.width = 256
	tex.height = 32
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.0, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	_scrim_tex = tex
	return _scrim_tex

static func style_frameless_menu_button(btn: Button, accent: bool = false, min_h: float = 46.0) -> void:
	btn.custom_minimum_size.y = min_h
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.16, 0.032, 0.042, 0.42) if accent else Color(0.0, 0.0, 0.0, 0.0)
	normal.border_color = COL_ACCENT_HI if accent else Color(0.45, 0.48, 0.54, 0.25)
	normal.border_width_left = 3 if accent else 2
	normal.border_width_top = 0
	normal.border_width_right = 0
	normal.border_width_bottom = 0
	normal.set_corner_radius_all(2)
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.24, 0.05, 0.06, 0.72) if accent else Color(0.09, 0.10, 0.13, 0.65)
	hover.border_width_left = 4
	hover.border_color = COL_ACCENT_HI
	hover.content_margin_left = 24

	var pressed := hover.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.32, 0.06, 0.075, 0.85)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_color_override("font_color", COL_TEXT if accent else Color(0.84, 0.86, 0.90))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_font_size_override("font_size", 17 if accent else 16)

static func style_input(le: LineEdit) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.015, 0.018, 0.024, 0.96)
	normal.border_color = Color(0.26, 0.28, 0.34, 0.65)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = COL_ACCENT_HI
	focus.set_border_width_all(2)
	le.add_theme_stylebox_override("normal", normal)
	le.add_theme_stylebox_override("focus", focus)
	le.add_theme_color_override("font_color", COL_TEXT)
	le.add_theme_color_override("font_placeholder_color", COL_MUTED)
	le.add_theme_font_size_override("font_size", 14)

static func make_slot_card_style(occupied: bool, is_ready: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.052, 0.066, 0.92) if occupied else Color(0.022, 0.025, 0.033, 0.55)
	sb.border_color = COL_OK if is_ready else (COL_ACCENT if occupied else Color(0.22, 0.24, 0.28, 0.35))
	sb.set_border_width_all(1)
	sb.border_width_left = 3 if occupied else 1
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	return sb

static func get_vignette_texture() -> GradientTexture2D:
	if _vignette_tex != null:
		return _vignette_tex
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.58, 1.0])
	grad.colors = PackedColorArray([
		Color(0.0, 0.0, 0.0, 0.0),
		Color(0.008, 0.010, 0.016, 0.18),
		Color(0.004, 0.005, 0.009, 0.72)
	])
	var tex := GradientTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = grad
	_vignette_tex = tex
	return _vignette_tex

static func make_panel_style(high_contrast: bool = false, border_color: Color = COL_BORDER, left_accent: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_BG_HIGH_CONTRAST if high_contrast else COL_BG_DARK
	sb.border_color = COL_TEXT if high_contrast else border_color
	sb.set_border_width_all(2 if high_contrast else 1)
	if left_accent:
		sb.border_width_left = 3
		sb.border_color = COL_ACCENT_HI
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	return sb

static func make_hud_pill_style(high_contrast: bool = false, accent_bar: bool = true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_BG_HIGH_CONTRAST if high_contrast else COL_BG_PILL
	sb.border_color = COL_TEXT if high_contrast else Color(0.28, 0.30, 0.36, 0.45)
	sb.set_border_width_all(1)
	if accent_bar:
		sb.border_width_left = 3
		sb.border_color = COL_ACCENT_HI if not high_contrast else COL_TEXT
	sb.set_corner_radius_all(5)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 8
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

static func style_button(btn: Button, warning_accent: bool = false, min_h: float = 44.0) -> void:
	btn.custom_minimum_size.y = min_h
	var hi := bool(SettingsManager.get_setting("high_contrast_ui", false)) if is_instance_valid(SettingsManager) else false
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.18, 0.042, 0.052, 0.96) if warning_accent else Color(0.068, 0.074, 0.090, 0.92)
	if hi:
		normal.bg_color = Color(0.26, 0.035, 0.045, 1.0) if warning_accent else Color(0.03, 0.03, 0.04, 1.0)
	normal.border_color = COL_ACCENT_HI if warning_accent else (COL_TEXT if hi else COL_BORDER)
	normal.set_border_width_all(2 if (warning_accent or hi) else 1)
	normal.set_corner_radius_all(5)
	normal.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	normal.shadow_size = 5
	normal.shadow_offset = Vector2(0, 2)
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.27, 0.062, 0.075, 0.98) if warning_accent else Color(0.125, 0.134, 0.160, 0.96)
	hover.border_color = Color(1.0, 0.36, 0.38) if warning_accent else COL_TEXT

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = normal.bg_color.darkened(0.22)
	pressed.border_color = COL_ACCENT_HI
	pressed.shadow_size = 1

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.04, 0.044, 0.055, 0.45)
	disabled.border_color = Color(0.16, 0.17, 0.20, 0.35)
	disabled.shadow_size = 0

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.42, 0.44, 0.48))
	btn.add_theme_font_size_override("font_size", 15)
