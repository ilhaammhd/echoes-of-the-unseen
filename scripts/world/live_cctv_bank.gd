class_name LiveCctvBank
extends Node3D
## Live 3-screen CCTV surveillance monitor bank for Echo 03 ("The Observer").
## - Screen 1 (Left):   LIVE 3D room surveillance feed (SubViewport + ceiling Camera3D watching the player move in real time!)
## - Screen 2 (Center): Animated ECHO security footage loop (RELAY -> DRAWER -> SEAL) with silhouette, scanlines & red splice glitch
## - Screen 3 (Right):  Live signal telemetry & PR-7100 timeline mismatch monitor
## Optimized for Android GL Compatibility: 256x160 SubViewports, no MSAA, no shadow atlas, 15 Hz update throttle.

const SCREEN_W := 1.08
const SCREEN_H := 0.68
const SCREEN_GAP := 1.16

var _live_vp: SubViewport
var _live_cam: Camera3D
var _live_hud: _CctvOverlayDraw
var _footage_vp: SubViewport
var _footage_draw: _FootageCanvas
var _telemetry_vp: SubViewport
var _telemetry_draw: _TelemetryCanvas

var _update_accum: float = 0.0
var _elapsed: float = 0.0
var _frame_num: int = 408
var _cam_world_pos: Vector3 = Vector3(4.0, 2.8, 3.6)

func setup(room_size: Vector2, room_height: float, footage_order: String = "relay -> drawer -> seal") -> void:
	name = "LiveCctvBank"
	var bezel_mat := StandardMaterial3D.new()
	bezel_mat.albedo_color = Color(0.05, 0.055, 0.065)
	bezel_mat.roughness = 0.62

	# 1. LEFT SCREEN: Live 3D Room Camera (watches the room & player in real time!)
	_live_vp = _make_vp(256, 160, false)
	add_child(_live_vp)
	if is_inside_tree():
		_live_vp.world_3d = get_world_3d()
	_live_cam = Camera3D.new()
	_live_cam.fov = 68.0
	_live_cam.current = true
	_live_vp.add_child(_live_cam)

	# Overlay HUD (scanlines + REC dot + timestamp) rendered right on top of the live 3D feed
	var live_layer := CanvasLayer.new()
	_live_vp.add_child(live_layer)
	_live_hud = _CctvOverlayDraw.new()
	_live_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_live_hud.cam_title = "CAM-01 // ARCHIVE LIVE"
	live_layer.add_child(_live_hud)

	# Position the ceiling CCTV camera in the upper right-back corner looking across the room
	_cam_world_pos = Vector3(room_size.x * 0.42, room_height - 0.35, room_size.y * 0.40)
	_live_cam.look_at_from_position(_cam_world_pos, Vector3(0.0, 1.05, -1.6), Vector3.UP)

	_mount_screen(Vector3(-SCREEN_GAP, 0.0, 0.0), _live_vp.get_texture(), bezel_mat)

	# 2. CENTER SCREEN: Animated ECHO Surveillance Footage Loop (story clip!)
	_footage_vp = _make_vp(320, 200, true)
	add_child(_footage_vp)
	_footage_draw = _FootageCanvas.new()
	_footage_draw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_footage_draw.footage_order = footage_order
	_footage_vp.add_child(_footage_draw)
	_mount_screen(Vector3(0.0, 0.0, 0.0), _footage_vp.get_texture(), bezel_mat)

	# 3. RIGHT SCREEN: Live Signal / Telemetry & Timeline Mismatch Analyzer
	_telemetry_vp = _make_vp(256, 160, true)
	add_child(_telemetry_vp)
	_telemetry_draw = _TelemetryCanvas.new()
	_telemetry_draw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_telemetry_vp.add_child(_telemetry_draw)
	_mount_screen(Vector3(SCREEN_GAP, 0.0, 0.0), _telemetry_vp.get_texture(), bezel_mat)

func _make_vp(w: int, h: int, disable_3d: bool) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.disable_3d = disable_3d
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.use_hdr_2d = false
	vp.positional_shadow_atlas_size = 0
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	return vp

func _mount_screen(local_pos: Vector3, tex: ViewportTexture, bezel_mat: StandardMaterial3D) -> void:
	# Recessed frame bezel
	var frame := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(SCREEN_W + 0.06, SCREEN_H + 0.06, 0.04)
	frame.mesh = fbox
	frame.position = local_pos + Vector3(0.0, 0.0, 0.055)
	frame.material_override = bezel_mat
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(frame)

	# Glowing emissive screen quad
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(SCREEN_W, SCREEN_H)
	quad.mesh = qm
	quad.position = local_pos + Vector3(0.0, 0.0, 0.078)
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_texture = tex
	smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	quad.material_override = smat
	add_child(quad)

func _process(delta: float) -> void:
	_elapsed += delta
	_update_accum += delta
	if _update_accum < 0.066: # ~15 FPS authentic CCTV cadence & low mobile GPU load
		return
	_update_accum = 0.0
	_frame_num += 1

	# Subtle slow CCTV pan on Screen 1
	if is_instance_valid(_live_vp) and _live_vp.world_3d == null and is_inside_tree():
		_live_vp.world_3d = get_world_3d()
	if is_instance_valid(_live_cam):
		var pan := sin(_elapsed * 0.45) * 1.15
		_live_cam.look_at_from_position(_cam_world_pos, Vector3(pan, 1.02, -1.3), Vector3.UP)
	if is_instance_valid(_live_hud):
		_live_hud.elapsed = _elapsed
		_live_hud.frame_num = _frame_num
		_live_hud.queue_redraw()
	if is_instance_valid(_live_vp):
		_live_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

	if is_instance_valid(_footage_draw):
		_footage_draw.elapsed = _elapsed
		_footage_draw.frame_num = _frame_num
		_footage_draw.queue_redraw()
	if is_instance_valid(_footage_vp):
		_footage_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

	if is_instance_valid(_telemetry_draw):
		_telemetry_draw.elapsed = _elapsed
		_telemetry_draw.frame_num = _frame_num
		_telemetry_draw.queue_redraw()
	if is_instance_valid(_telemetry_vp):
		_telemetry_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


class _CctvOverlayDraw extends Control:
	var cam_title: String = "CAM-01 // LIVE"
	var elapsed: float = 0.0
	var frame_num: int = 0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var font := ThemeDB.fallback_font
		# Subtle cold security-camera tint + scanlines
		draw_rect(Rect2(0, 0, w, h), Color(0.06, 0.14, 0.18, 0.18), true)
		for y in range(0, int(h), 4):
			draw_line(Vector2(0, y), Vector2(w, y), Color(0.0, 0.0, 0.0, 0.22), 1.0)
		# Corner brackets
		var br := Color(0.75, 0.90, 0.96, 0.65)
		draw_line(Vector2(6, 6), Vector2(22, 6), br, 1.5)
		draw_line(Vector2(6, 6), Vector2(6, 22), br, 1.5)
		draw_line(Vector2(w - 6, h - 6), Vector2(w - 22, h - 6), br, 1.5)
		draw_line(Vector2(w - 6, h - 6), Vector2(w - 6, h - 22), br, 1.5)
		# Top-left title & blinking REC dot
		draw_rect(Rect2(6, 6, w - 12, 20), Color(0.02, 0.03, 0.04, 0.65), true)
		var blink := int(elapsed * 2.0) % 2 == 0
		if blink:
			draw_circle(Vector2(15, 16), 4.0, Color(0.95, 0.16, 0.14))
		draw_string(font, Vector2(24, 20), cam_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.88, 0.96, 1.0))
		# Bottom live timestamp
		var secs := int(elapsed) % 60
		var mins := 17 + (int(elapsed) / 60) % 40
		var ts := "03:%02d:%02d  //  LIVE FEED" % [mins, secs]
		draw_string(font, Vector2(10, h - 10), ts, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.72, 0.90, 0.96))


class _FootageCanvas extends Control:
	var elapsed: float = 0.0
	var frame_num: int = 0
	var footage_order: String = "relay -> drawer -> seal"

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var font := ThemeDB.fallback_font
		# Dark surveillance room backdrop
		draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.06, 0.08), true)
		# Perspective vault walls & floor grid
		draw_rect(Rect2(24, 26, w - 48, h - 62), Color(0.09, 0.13, 0.16), true)
		draw_rect(Rect2(24, h - 64, w - 48, 28), Color(0.06, 0.08, 0.10), true)
		for gx in range(40, int(w - 30), 28):
			draw_line(Vector2(gx, h - 64), Vector2(gx + (gx - w * 0.5) * 0.25, h - 36), Color(0.14, 0.20, 0.24), 1.0)

		# 9-second looping story clip (3 phases: 0-3s RELAY, 3-6s DRAWER, 6-9s SEAL)
		var cycle := fmod(elapsed, 9.0)
		var phase := int(cycle / 3.0)
		var local_t := fmod(cycle, 3.0) / 3.0

		# Archive cabinet & drawer on the left-center
		var cab := Rect2(w * 0.22, h * 0.34, 62, 72)
		draw_rect(cab, Color(0.16, 0.20, 0.24), true)
		draw_rect(cab, Color(0.32, 0.42, 0.48), false, 1.5)
		var drawer_pull := 14.0 if phase == 1 else 0.0
		draw_rect(Rect2(cab.position.x + 6 + drawer_pull, cab.position.y + 18, 48, 18), Color(0.24, 0.32, 0.38), true)
		# Broken-circle seal indicator on right wall
		var seal_col := Color(0.95, 0.22, 0.18) if phase == 2 else Color(0.35, 0.72, 0.55)
		draw_arc(Vector2(w * 0.76, h * 0.45), 14.0, 0.4, TAU - 0.4, 20, seal_col, 2.5)

		# Moving witness silhouette walking from right -> cabinet -> seal
		var fig_x := lerpf(w * 0.72, w * 0.44, clampf(local_t * 1.4, 0.0, 1.0)) if phase == 0 else (w * 0.44 if phase == 1 else lerpf(w * 0.44, w * 0.68, local_t))
		var fig_y := h * 0.58 + sin(elapsed * 8.0) * 1.5
		draw_circle(Vector2(fig_x, fig_y - 26), 9.0, Color(0.03, 0.04, 0.05))
		draw_rect(Rect2(fig_x - 11, fig_y - 16, 22, 34), Color(0.04, 0.05, 0.06), true)
		# Reached-out sleeve during DRAWER phase
		if phase == 1:
			draw_line(Vector2(fig_x - 8, fig_y - 6), Vector2(cab.position.x + 56, cab.position.y + 27), Color(0.75, 0.82, 0.88), 4.0)

		# Glitch jump-cut bar at phase boundaries (shows ECHO edited the tape!)
		if local_t < 0.10:
			draw_rect(Rect2(0, h * 0.38, w, 14), Color(0.95, 0.15, 0.14, 0.45), true)
			draw_string(font, Vector2(w * 0.26, h * 0.47), "!! SPLICE CUT DETECTED !!", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.85, 0.85))

		# Scanlines
		for y in range(0, int(h), 4):
			draw_line(Vector2(0, y), Vector2(w, y), Color(0.0, 0.0, 0.0, 0.24), 1.0)

		# Header bar + red ECHO badge
		draw_rect(Rect2(0, 0, w, 24), Color(0.02, 0.03, 0.04, 0.82), true)
		draw_string(font, Vector2(8, 16), "CAM-02 // PLAYBACK LOOP", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.85, 0.94, 1.0))
		draw_rect(Rect2(w - 92, 4, 86, 16), Color(0.68, 0.10, 0.10, 0.92), true)
		draw_string(font, Vector2(w - 86, 15), "ECHO RE-CUT", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.92, 0.92))

		# Bottom timeline scrub bar + active clip label
		var phase_labels := ["01: RELAY TRIP", "02: DRAWER OPENED", "03: SEAL BROKEN"]
		draw_rect(Rect2(0, h - 32, w, 32), Color(0.02, 0.03, 0.04, 0.86), true)
		draw_string(font, Vector2(10, h - 18), phase_labels[phase], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.98, 0.72, 0.32) if phase == 1 else Color(0.76, 0.92, 0.98))
		draw_rect(Rect2(10, h - 10, w - 20, 5), Color(0.16, 0.20, 0.24), true)
		draw_rect(Rect2(10, h - 10, (w - 20) * (cycle / 9.0), 5), Color(0.92, 0.20, 0.18), true)


class _TelemetryCanvas extends Control:
	var elapsed: float = 0.0
	var frame_num: int = 0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.05, 0.07), true)
		draw_rect(Rect2(0, 0, w, 22), Color(0.02, 0.03, 0.04, 0.9), true)
		draw_string(font, Vector2(8, 15), "CAM-03 // SIGNAL AUDIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.76, 0.92, 0.98))

		# Live scrolling oscilloscope waveform
		var prev := Vector2(10, h * 0.44)
		for x in range(14, int(w - 10), 6):
			var t := float(x) * 0.09 + elapsed * 5.2
			var amp := 16.0 if (int(elapsed * 2.0) % 3 != 0) else 26.0
			var y := h * 0.44 + sin(t) * amp * 0.65 + cos(t * 2.3) * amp * 0.35
			var pt := Vector2(x, y)
			draw_line(prev, pt, Color(0.28, 0.84, 0.72), 1.8)
			prev = pt

		# Live frame counter & mismatch warning
		draw_string(font, Vector2(10, h * 0.72), "FRAME: #%05d  |  PR-7100 SYNC" % frame_num, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.72, 0.86, 0.92))
		var pulse := 0.55 + 0.45 * sin(elapsed * 5.0)
		draw_rect(Rect2(10, h - 32, w - 20, 22), Color(0.55, 0.08, 0.08, pulse), true)
		draw_string(font, Vector2(18, h - 17), "TIMELINE MISMATCH DETECTED", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.92, 0.92))
		for y in range(0, int(h), 4):
			draw_line(Vector2(0, y), Vector2(w, y), Color(0.0, 0.0, 0.0, 0.22), 1.0)
