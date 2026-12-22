class_name CharacterRig
extends Node3D
## Humanized 3D character rig with natural proportions, matte cloth/denim/wool
## materials (zero plastic shine or robot parts), layered natural hair, and
## biomechanically accurate 2-bone articulated human walking (hip + knee bend,
## shoulder + elbow bend, pelvis/spine counter-rotation, weight shift).

var hips: Node3D
var torso: Node3D
var head_pivot: Node3D
var arm_left: Node3D
var elbow_left: Node3D
var arm_right: Node3D
var elbow_right: Node3D
var leg_left: Node3D
var knee_left: Node3D
var leg_right: Node3D
var knee_right: Node3D
var hair_flow: Node3D

var _walk_cycle: float = 0.0
var _idle_time: float = 0.0
var _interact_blend: float = 0.0

func setup(profile: String = "witness", accent_color: Color = Color(0.55, 0.24, 0.20)) -> void:
	name = "VisualBody"
	var is_mara := (profile == "mara")

	# Warm, matte natural materials (high roughness, low specular -> looks like real cloth & skin, never plastic/metal)
	var jacket_col := Color(0.26, 0.29, 0.27) if is_mara else Color(0.21, 0.20, 0.21)
	if profile == "multiplayer":
		jacket_col = Color(0.20, 0.21, 0.23).lerp(accent_color, 0.16)
	var jacket_mat := _cloth_mat(jacket_col, 0.96)
	var jacket_trim_mat := _cloth_mat(jacket_col.darkened(0.24), 0.95)
	var sweater_mat := _cloth_mat(Color(0.64, 0.58, 0.51) if is_mara else Color(0.36, 0.30, 0.27), 0.98)
	var jeans_mat := _cloth_mat(Color(0.16, 0.20, 0.27) if is_mara else Color(0.15, 0.15, 0.17), 0.94)
	var boot_mat := _cloth_mat(Color(0.22, 0.15, 0.10), 0.72)
	var bag_mat := _cloth_mat(Color(0.28, 0.23, 0.18) if is_mara else Color(0.19, 0.17, 0.16), 0.95)
	var strap_mat := _cloth_mat(Color(0.18, 0.13, 0.10), 0.80)
	var skin_mat := _skin_mat(Color(0.68, 0.53, 0.43))
	var hair_mat := _cloth_mat(Color(0.14, 0.09, 0.06) if is_mara else Color(0.11, 0.09, 0.08), 0.90)

	hips = Node3D.new()
	hips.position = Vector3(0.0, 0.88, 0.0)
	add_child(hips)

	# --- NATURAL PELVIS & 2-BONE ARTICULATED LEGS ---
	var pelvis := _add_mesh(hips, _sphere(0.155, 0.24), Vector3(0, 0.0, 0), jeans_mat)
	pelvis.scale = Vector3(1.06, 0.78, 0.82)

	var left_leg_parts := _build_leg(-0.092, jeans_mat, boot_mat)
	leg_left = left_leg_parts[0]
	knee_left = left_leg_parts[1]
	hips.add_child(leg_left)

	var right_leg_parts := _build_leg(0.092, jeans_mat, boot_mat)
	leg_right = right_leg_parts[0]
	knee_right = right_leg_parts[1]
	hips.add_child(leg_right)

	# --- NATURAL HUMAN TORSO & CLOTH JACKET ---
	torso = Node3D.new()
	torso.position = Vector3(0.0, 0.06, 0.0)
	hips.add_child(torso)

	# Soft sculpted waist & ribcage (slightly oval in depth like a real human torso)
	var chest := _add_mesh(torso, _cyl(0.185, 0.142, 0.40), Vector3(0, 0.23, 0), jacket_mat)
	chest.scale = Vector3(1.08, 1.0, 0.74)

	# Sloped human trapezius & upper back (smoothly bridges torso to shoulders — NO robotic shoulder balls!)
	var upper_back := _add_mesh(torso, _sphere(0.195, 0.22), Vector3(0, 0.39, 0.0), jacket_mat)
	upper_back.scale = Vector3(1.16, 0.62, 0.68)

	# Soft jacket hem / coat tail over hips
	var hem := _add_mesh(torso, _cyl(0.152, 0.188, 0.26), Vector3(0, -0.04, 0.008), jacket_mat)
	hem.scale = Vector3(1.08, 1.0, 0.78)
	# Subtle fabric belt / jacket drawstring
	var belt := _add_mesh(torso, _cyl(0.156, 0.156, 0.036), Vector3(0, 0.055, 0), strap_mat)
	belt.scale = Vector3(1.08, 1.0, 0.78)

	# Soft knitted sweater collar & upturned cloth lapel
	var lapel := _add_mesh(torso, _cyl(0.112, 0.138, 0.072), Vector3(0, 0.455, 0.01), jacket_trim_mat)
	lapel.scale = Vector3(1.04, 1.0, 0.88)
	var sweater_neck := _add_mesh(torso, _cyl(0.082, 0.095, 0.068), Vector3(0, 0.485, 0.0), sweater_mat)
	sweater_neck.scale = Vector3(1.0, 1.0, 0.92)

	# --- NATURAL CANVAS BACKPACK (NO ANTENNA, NO LEDS) ---
	var pack := Node3D.new()
	pack.position = Vector3(0.0, 0.23, 0.165)
	torso.add_child(pack)
	var pack_body := _add_mesh(pack, _sphere(0.145, 0.34), Vector3.ZERO, bag_mat)
	pack_body.scale = Vector3(0.95, 0.92, 0.52)
	var pack_flap := _add_mesh(pack, _sphere(0.142, 0.16), Vector3(0, 0.08, 0.025), jacket_trim_mat)
	pack_flap.scale = Vector3(0.96, 0.85, 0.50)
	# Simple matte shoulder straps
	_add_mesh(torso, _box(Vector3(0.036, 0.31, 0.018)), Vector3(-0.11, 0.28, 0.135), strap_mat)
	_add_mesh(torso, _box(Vector3(0.036, 0.31, 0.018)), Vector3(0.11, 0.28, 0.135), strap_mat)

	# --- 2-BONE ARTICULATED HUMAN ARMS & HANDS ---
	var left_arm_parts := _build_arm(-0.215, jacket_mat, sweater_mat, skin_mat, false)
	arm_left = left_arm_parts[0]
	elbow_left = left_arm_parts[1]
	arm_left.rotation.z = deg_to_rad(5.0)
	torso.add_child(arm_left)

	var right_arm_parts := _build_arm(0.215, jacket_mat, sweater_mat, skin_mat, true)
	arm_right = right_arm_parts[0]
	elbow_right = right_arm_parts[1]
	arm_right.rotation.z = deg_to_rad(-5.0)
	torso.add_child(arm_right)

	# --- HUMAN NECK, HEAD & LAYERED NATURAL HAIR ---
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0.0, 0.51, 0.0)
	torso.add_child(head_pivot)

	# Realistic human neck
	_add_mesh(head_pivot, _cyl(0.052, 0.060, 0.10), Vector3(0, 0.025, 0), skin_mat)
	# Natural oval human head
	var cranium := _add_mesh(head_pivot, _sphere(0.112, 0.224), Vector3(0, 0.155, -0.008), skin_mat)
	cranium.scale = Vector3(0.88, 1.08, 0.96)
	# Subtle jaw taper
	var jaw := _add_mesh(head_pivot, _sphere(0.078, 0.13), Vector3(0, 0.092, -0.028), skin_mat)
	jaw.scale = Vector3(0.92, 0.95, 0.90)
	# Ears
	_add_mesh(head_pivot, _sphere(0.020, 0.052), Vector3(-0.098, 0.15, 0.004), skin_mat)
	_add_mesh(head_pivot, _sphere(0.020, 0.052), Vector3(0.098, 0.15, 0.004), skin_mat)

	# Full layered natural hair volume (wraps crown, temples, and nape cleanly — zero skin poke-through)
	var hair_crown := _add_mesh(head_pivot, _sphere(0.120, 0.228), Vector3(0, 0.178, 0.010), hair_mat)
	hair_crown.scale = Vector3(0.94, 0.96, 1.02)
	var hair_nape := _add_mesh(head_pivot, _sphere(0.112, 0.195), Vector3(0, 0.122, 0.036), hair_mat)
	hair_nape.scale = Vector3(0.94, 0.95, 0.86)
	var hair_side_l := _add_mesh(head_pivot, _sphere(0.062, 0.145), Vector3(-0.078, 0.142, 0.016), hair_mat)
	hair_side_l.scale = Vector3(0.70, 1.0, 0.95)
	var hair_side_r := _add_mesh(head_pivot, _sphere(0.062, 0.145), Vector3(0.078, 0.142, 0.016), hair_mat)
	hair_side_r.scale = Vector3(0.70, 1.0, 0.95)

	if is_mara:
		# Soft shoulder-length flowing back hair (natural layered drape, not a stiff peg)
		hair_flow = Node3D.new()
		hair_flow.position = Vector3(0.0, 0.10, 0.085)
		head_pivot.add_child(hair_flow)
		var drape_mid := _add_mesh(hair_flow, _sphere(0.088, 0.22), Vector3(0, -0.065, 0.015), hair_mat)
		drape_mid.scale = Vector3(1.08, 1.0, 0.56)
		var drape_low := _add_mesh(hair_flow, _sphere(0.076, 0.17), Vector3(0, -0.145, 0.022), hair_mat)
		drape_low.scale = Vector3(1.04, 1.0, 0.45)

func _build_leg(x_off: float, jeans_mat: StandardMaterial3D, boot_mat: StandardMaterial3D) -> Array[Node3D]:
	var hip_pivot := Node3D.new()
	hip_pivot.position = Vector3(x_off, -0.02, 0.0)
	# Thigh
	_add_mesh(hip_pivot, _cyl(0.078, 0.062, 0.42), Vector3(0, -0.21, 0), jeans_mat)
	# Knee pivot (bends backward naturally during walking stride)
	var knee := Node3D.new()
	knee.position = Vector3(0.0, -0.42, 0.0)
	hip_pivot.add_child(knee)
	_add_mesh(knee, _sphere(0.060, 0.120), Vector3.ZERO, jeans_mat)
	# Calf / shin
	_add_mesh(knee, _cyl(0.058, 0.048, 0.36), Vector3(0, -0.18, 0.008), jeans_mat)
	# Leather boot (ankle + toe)
	_add_mesh(knee, _cyl(0.052, 0.054, 0.10), Vector3(0, -0.37, 0.005), boot_mat)
	var foot := _add_mesh(knee, _sphere(0.058, 0.115), Vector3(0, -0.415, -0.045), boot_mat)
	foot.scale = Vector3(0.88, 0.65, 1.75)
	return [hip_pivot, knee]

func _build_arm(x_off: float, jacket_mat: StandardMaterial3D, cuff_mat: StandardMaterial3D,
		skin_mat: StandardMaterial3D, is_right: bool) -> Array[Node3D]:
	var shoulder := Node3D.new()
	shoulder.position = Vector3(x_off, 0.385, 0.0)
	# Smooth shoulder cap blending into upper back
	var cap := _add_mesh(shoulder, _sphere(0.068, 0.136), Vector3(0, -0.01, 0), jacket_mat)
	cap.scale = Vector3(0.95, 0.92, 0.92)
	# Upper arm sleeve
	_add_mesh(shoulder, _cyl(0.058, 0.048, 0.27), Vector3(0, -0.14, 0), jacket_mat)
	# Elbow pivot (natural relaxed bend + dynamic walking bend)
	var elbow := Node3D.new()
	elbow.position = Vector3(0.0, -0.275, 0.0)
	shoulder.add_child(elbow)
	_add_mesh(elbow, _sphere(0.047, 0.094), Vector3.ZERO, jacket_mat)
	# Forearm sleeve
	_add_mesh(elbow, _cyl(0.047, 0.038, 0.24), Vector3(0, -0.12, 0), jacket_mat)
	# Sweater cuff & human hand
	_add_mesh(elbow, _cyl(0.040, 0.038, 0.032), Vector3(0, -0.24, 0), cuff_mat)
	var hand := _add_mesh(elbow, _sphere(0.036, 0.088), Vector3(0, -0.285, -0.005), skin_mat)
	hand.scale = Vector3(0.75, 1.05, 0.95)
	if is_right:
		# Subtle compact matte flashlight held naturally in right hand
		var torch := _add_mesh(elbow, _cyl(0.014, 0.017, 0.11), Vector3(0, -0.29, -0.055), cuff_mat)
		torch.rotation.x = deg_to_rad(80.0)
	return [shoulder, elbow]

func update_animation(delta: float, horiz_speed: float, pitch_rad: float, interacting: bool = false, forward_sign: float = 1.0) -> void:
	_idle_time += delta
	_interact_blend = lerpf(_interact_blend, 1.0 if interacting else 0.0, clampf(12.0 * delta, 0.0, 1.0))
	var k := clampf(12.0 * delta, 0.0, 1.0)

	if horiz_speed > 0.22:
		var sf := clampf(horiz_speed / 3.2, 0.35, 1.2)
		_walk_cycle += delta * 7.8 * sf * (1.0 if forward_sign >= 0.0 else -1.0)

		var s := sin(_walk_cycle)
		var c := cos(_walk_cycle)
		var double_bob := absf(s) * 0.030 * sf

		# Natural pelvis weight shift, vertical stride bounce & counter-rotation
		if hips:
			hips.position.y = lerpf(hips.position.y, 0.865 + double_bob, k)
			hips.position.x = lerpf(hips.position.x, c * 0.022 * sf, k)
			hips.rotation.y = lerpf(hips.rotation.y, s * 0.085 * sf, k)
			hips.rotation.z = lerpf(hips.rotation.z, -c * 0.028 * sf, k)

		# Spine counter-rotation & subtle forward momentum lean
		if torso:
			torso.rotation.y = lerpf(torso.rotation.y, -s * 0.11 * sf, k)
			torso.rotation.z = lerpf(torso.rotation.z, c * 0.022 * sf, k)
			torso.rotation.x = lerpf(torso.rotation.x, -0.055 * sf, k)

		# 2-bone human leg gait: hip swings forward/back, knee bends backward on swing phase!
		if leg_left and knee_left and leg_right and knee_right:
			leg_left.rotation.x = lerpf(leg_left.rotation.x, s * 0.46 * sf, k)
			leg_right.rotation.x = lerpf(leg_right.rotation.x, -s * 0.46 * sf, k)
			var l_knee_bend := (maxf(0.0, c) * 0.68 + 0.07) * sf
			var r_knee_bend := (maxf(0.0, -c) * 0.68 + 0.07) * sf
			knee_left.rotation.x = lerpf(knee_left.rotation.x, -l_knee_bend, k)
			knee_right.rotation.x = lerpf(knee_right.rotation.x, -r_knee_bend, k)

		# 2-bone counter-phase human arm swing: elbows flex naturally on forward swing!
		if arm_left and elbow_left and arm_right and elbow_right:
			var l_arm_x := -s * 0.34 * sf
			var r_arm_x := s * 0.34 * sf
			arm_left.rotation.x = lerpf(arm_left.rotation.x, l_arm_x, k)
			arm_right.rotation.x = lerpf(arm_right.rotation.x, lerpf(r_arm_x, 0.85, _interact_blend), k)
			var l_elbow := 0.24 + maxf(0.0, l_arm_x) * 0.85
			var r_elbow := lerpf(0.24 + maxf(0.0, r_arm_x) * 0.85, 0.42, _interact_blend)
			elbow_left.rotation.x = lerpf(elbow_left.rotation.x, l_elbow, k)
			elbow_right.rotation.x = lerpf(elbow_right.rotation.x, r_elbow, k)

		if hair_flow:
			hair_flow.rotation.z = lerpf(hair_flow.rotation.z, -c * 0.06 * sf, k)
			hair_flow.rotation.x = lerpf(hair_flow.rotation.x, 0.05 + double_bob * 1.5, k)
	else:
		# Natural relaxed human standing posture with subtle breathing
		var breath := sin(_idle_time * 1.9)
		if hips:
			hips.position.y = lerpf(hips.position.y, 0.88 + breath * 0.005, k)
			hips.position.x = lerpf(hips.position.x, 0.0, k)
			hips.rotation.y = lerpf(hips.rotation.y, 0.0, k)
			hips.rotation.z = lerpf(hips.rotation.z, 0.0, k)
		if torso:
			torso.rotation.y = lerpf(torso.rotation.y, 0.0, k)
			torso.rotation.z = lerpf(torso.rotation.z, 0.0, k)
			torso.rotation.x = lerpf(torso.rotation.x, breath * 0.012, k)
		if leg_left and knee_left and leg_right and knee_right:
			leg_left.rotation.x = lerpf(leg_left.rotation.x, 0.03, k)
			leg_right.rotation.x = lerpf(leg_right.rotation.x, -0.02, k)
			knee_left.rotation.x = lerpf(knee_left.rotation.x, -0.04, k)
			knee_right.rotation.x = lerpf(knee_right.rotation.x, -0.04, k)
		if arm_left and elbow_left and arm_right and elbow_right:
			arm_left.rotation.x = lerpf(arm_left.rotation.x, -0.04 + breath * 0.015, k)
			arm_right.rotation.x = lerpf(arm_right.rotation.x, lerpf(-0.02, 0.85, _interact_blend), k)
			elbow_left.rotation.x = lerpf(elbow_left.rotation.x, 0.24, k)
			elbow_right.rotation.x = lerpf(elbow_right.rotation.x, lerpf(0.28, 0.42, _interact_blend), k)
		if hair_flow:
			hair_flow.rotation.z = lerpf(hair_flow.rotation.z, sin(_idle_time * 1.2) * 0.018, k)
			hair_flow.rotation.x = lerpf(hair_flow.rotation.x, 0.0, k)

	if head_pivot:
		head_pivot.rotation.x = lerpf(head_pivot.rotation.x, clampf(pitch_rad * 0.48, -0.38, 0.32), k)

static func _cloth_mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = 0.0
	m.metallic_specular = 0.12
	return m

static func _skin_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.78
	m.metallic = 0.0
	m.metallic_specular = 0.18
	return m

static func _cyl(top_r: float, bot_r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = h
	m.radial_segments = 16
	return m

static func _sphere(r: float, h: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 16
	m.rings = 10
	return m

static func _box(sz: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = sz
	return m

static func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
