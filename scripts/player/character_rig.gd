class_name CharacterRig
extends Node3D
## Detailed procedural 3D character rig for Over-the-Shoulder (3RD), Wide-Angle (WIDE),
## and Multiplayer views. Built with realistic proportions, layered trenchcoat / field
## jacket, tactical satchel/radio pack, sculpted neck/head/hair, articulated legs & arms,
## breathing idle, and full counter-phase walk animation — lightweight for Android.

var hips: Node3D
var torso: Node3D
var head_pivot: Node3D
var arm_left: Node3D
var arm_right: Node3D
var leg_left: Node3D
var leg_right: Node3D
var ponytail: Node3D
var status_led: MeshInstance3D

var _walk_cycle: float = 0.0
var _idle_time: float = 0.0
var _interact_blend: float = 0.0

func setup(profile: String = "witness", accent_color: Color = Color(0.68, 0.16, 0.18)) -> void:
	name = "VisualBody"
	var is_mara := (profile == "mara")

	# PBR Materials — muted, realistic psychological-thriller palette
	var coat_mat := _mat(Color(0.14, 0.16, 0.19) if is_mara else Color(0.11, 0.12, 0.14), 0.82, 0.04)
	var coat_dark_mat := _mat(Color(0.08, 0.09, 0.11), 0.86, 0.05)
	var pants_mat := _mat(Color(0.09, 0.10, 0.12), 0.88, 0.02)
	var leather_mat := _mat(Color(0.14, 0.11, 0.09) if is_mara else Color(0.08, 0.07, 0.07), 0.36, 0.14)
	var pack_mat := _mat(Color(0.17, 0.15, 0.12) if is_mara else Color(0.12, 0.13, 0.15), 0.78, 0.06)
	var metal_mat := _mat(Color(0.55, 0.57, 0.60), 0.28, 0.82)
	var skin_mat := _mat(Color(0.58, 0.46, 0.38), 0.72, 0.0)
	var hair_mat := _mat(Color(0.08, 0.06, 0.05) if is_mara else Color(0.10, 0.09, 0.08), 0.68, 0.08)
	var scarf_mat := _mat(accent_color.darkened(0.32), 0.90, 0.0)
	var trim_mat := _mat(accent_color, 0.45, 0.15, accent_color * 0.25)

	hips = Node3D.new()
	hips.position = Vector3(0.0, 0.86, 0.0)
	add_child(hips)

	# --- PELVIS & ARTICULATED LEGS ---
	_add_mesh(hips, _cyl(0.165, 0.155, 0.18), Vector3(0, 0.0, 0), pants_mat)

	leg_left = _build_leg(-0.105, pants_mat, leather_mat)
	hips.add_child(leg_left)
	leg_right = _build_leg(0.105, pants_mat, leather_mat)
	hips.add_child(leg_right)

	# --- TORSO, LAYERED COAT & BELT ---
	torso = Node3D.new()
	torso.position = Vector3(0.0, 0.08, 0.0)
	hips.add_child(torso)

	# Upper chest (tapered athletic silhouette)
	_add_mesh(torso, _cyl(0.215, 0.160, 0.44), Vector3(0, 0.24, 0), coat_mat)
	# Broad sculpted shoulders
	_add_mesh(torso, _sphere(0.115, 0.22), Vector3(-0.20, 0.40, 0), coat_mat)
	_add_mesh(torso, _sphere(0.115, 0.22), Vector3(0.20, 0.40, 0), coat_mat)
	# Coat flared lower hem / trench skirt
	_add_mesh(torso, _cyl(0.172, 0.225, 0.34), Vector3(0, -0.10, 0.01), coat_dark_mat)
	# Leather belt & brushed-steel buckle
	_add_mesh(torso, _cyl(0.170, 0.170, 0.055), Vector3(0, 0.05, 0), leather_mat)
	_add_mesh(torso, _box(Vector3(0.075, 0.065, 0.04)), Vector3(0, 0.05, -0.165), metal_mat)
	# Subtle vertical coat back seam & shoulder epaulettes
	_add_mesh(torso, _box(Vector3(0.018, 0.48, 0.02)), Vector3(0, 0.14, 0.178), coat_dark_mat)
	_add_mesh(torso, _box(Vector3(0.11, 0.024, 0.065)), Vector3(-0.19, 0.475, 0), leather_mat)
	_add_mesh(torso, _box(Vector3(0.11, 0.024, 0.065)), Vector3(0.19, 0.475, 0), leather_mat)

	# Layered upturned collar & muted scarf/lanyard
	_add_mesh(torso, _cyl(0.132, 0.155, 0.095), Vector3(0, 0.485, 0.01), coat_dark_mat)
	_add_mesh(torso, _cyl(0.102, 0.115, 0.075), Vector3(0, 0.515, 0.0), scarf_mat)

	# --- TACTICAL FIELD PACK / INVESTIGATOR SATCHEL (BACK SILHOUETTE) ---
	var pack := Node3D.new()
	pack.position = Vector3(0.0, 0.24, 0.215)
	torso.add_child(pack)
	# Main pack body
	_add_mesh(pack, _box(Vector3(0.27, 0.33, 0.13)), Vector3.ZERO, pack_mat)
	# Top flap & lower pocket
	_add_mesh(pack, _box(Vector3(0.285, 0.07, 0.145)), Vector3(0, 0.14, 0.005), leather_mat)
	_add_mesh(pack, _box(Vector3(0.22, 0.13, 0.045)), Vector3(0, -0.07, 0.075), coat_dark_mat)
	# Twin leather straps & steel buckles
	_add_mesh(pack, _box(Vector3(0.032, 0.24, 0.025)), Vector3(-0.075, 0.02, 0.072), leather_mat)
	_add_mesh(pack, _box(Vector3(0.032, 0.24, 0.025)), Vector3(0.075, 0.02, 0.072), leather_mat)
	_add_mesh(pack, _box(Vector3(0.040, 0.030, 0.030)), Vector3(-0.075, -0.02, 0.080), metal_mat)
	_add_mesh(pack, _box(Vector3(0.040, 0.030, 0.030)), Vector3(0.075, -0.02, 0.080), metal_mat)
	# Shoulder harness straps wrapping over chest
	_add_mesh(torso, _box(Vector3(0.042, 0.36, 0.03)), Vector3(-0.12, 0.28, 0.165), leather_mat)
	_add_mesh(torso, _box(Vector3(0.042, 0.36, 0.03)), Vector3(0.12, 0.28, 0.165), leather_mat)
	# Compact radio antenna + subtle status LED on top-left of pack
	_add_mesh(pack, _cyl(0.006, 0.009, 0.22), Vector3(-0.11, 0.26, 0.0), metal_mat)
	var led_mat := _mat(Color(0.22, 0.85, 0.45) if is_mara else accent_color, 0.2, 0.1,
		(Color(0.18, 0.75, 0.38) if is_mara else accent_color) * 1.1)
	status_led = _add_mesh(pack, _sphere(0.014, 0.028), Vector3(-0.105, 0.145, 0.082), led_mat)
	# Subtle identity patch / armband on left sleeve
	_add_mesh(pack, _box(Vector3(0.08, 0.028, 0.01)), Vector3(0.06, 0.14, 0.08), trim_mat)

	# --- ARTICULATED ARMS, SLEEVES, GLOVES & TORCH ---
	arm_left = _build_arm(-0.245, coat_mat, leather_mat, skin_mat, trim_mat, false)
	torso.add_child(arm_left)
	arm_right = _build_arm(0.245, coat_mat, leather_mat, skin_mat, metal_mat, true)
	torso.add_child(arm_right)

	# --- SCULPTED NECK, HEAD & HAIR ---
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0.0, 0.56, 0.0)
	torso.add_child(head_pivot)

	# Neck connecting cleanly into collar
	_add_mesh(head_pivot, _cyl(0.056, 0.064, 0.11), Vector3(0, 0.01, 0), skin_mat)
	# Cranium (anatomical proportions)
	var cranium := _add_mesh(head_pivot, _sphere(0.122, 0.244), Vector3(0, 0.145, -0.005), skin_mat)
	cranium.scale = Vector3(0.92, 1.08, 0.98)
	# Ears
	_add_mesh(head_pivot, _sphere(0.024, 0.056), Vector3(-0.112, 0.14, 0.005), skin_mat)
	_add_mesh(head_pivot, _sphere(0.024, 0.056), Vector3(0.112, 0.14, 0.005), skin_mat)
	# Layered hair cap (wraps back & top cleanly)
	var hair_top := _add_mesh(head_pivot, _sphere(0.129, 0.240), Vector3(0, 0.172, 0.014), hair_mat)
	hair_top.scale = Vector3(0.95, 0.96, 1.02)
	var hair_back := _add_mesh(head_pivot, _sphere(0.118, 0.200), Vector3(0, 0.125, 0.042), hair_mat)
	hair_back.scale = Vector3(0.94, 0.92, 0.82)

	if is_mara:
		# Mara Orlov's signature tied-back ponytail with dark crimson hair tie
		ponytail = Node3D.new()
		ponytail.position = Vector3(0.0, 0.125, 0.135)
		head_pivot.add_child(ponytail)
		_add_mesh(ponytail, _cyl(0.028, 0.028, 0.024), Vector3.ZERO, trim_mat)
		var tail := _add_mesh(ponytail, _cyl(0.032, 0.014, 0.18), Vector3(0, -0.085, 0.03), hair_mat)
		tail.rotation.x = deg_to_rad(18.0)

	# Subtle visor/glasses rim on front face (visible in multiplayer & mirrors)
	var visor := _add_mesh(head_pivot, _box(Vector3(0.14, 0.032, 0.035)), Vector3(0, 0.155, -0.112), trim_mat)
	visor.visible = (profile == "multiplayer")

func _build_leg(x_off: float, pants_mat: StandardMaterial3D, boot_mat: StandardMaterial3D) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(x_off, -0.04, 0.0)
	# Thigh
	_add_mesh(pivot, _cyl(0.082, 0.068, 0.42), Vector3(0, -0.21, 0), pants_mat)
	# Knee joint
	_add_mesh(pivot, _sphere(0.066, 0.132), Vector3(0, -0.42, 0), pants_mat)
	# Lower leg / shin
	_add_mesh(pivot, _cyl(0.064, 0.052, 0.34), Vector3(0, -0.59, 0), pants_mat)
	# Tactical leather boot
	_add_mesh(pivot, _box(Vector3(0.105, 0.10, 0.21)), Vector3(0, -0.77, -0.04), boot_mat)
	return pivot

func _build_arm(x_off: float, coat_mat: StandardMaterial3D, leather_mat: StandardMaterial3D,
		skin_mat: StandardMaterial3D, accent_mat: StandardMaterial3D, with_torch: bool) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(x_off, 0.40, 0.0)
	# Upper sleeve
	_add_mesh(pivot, _cyl(0.064, 0.054, 0.28), Vector3(0, -0.14, 0), coat_mat)
	# Left-arm subtle badge band
	if not with_torch:
		_add_mesh(pivot, _cyl(0.062, 0.060, 0.045), Vector3(0, -0.11, 0), accent_mat)
	# Elbow
	_add_mesh(pivot, _sphere(0.052, 0.104), Vector3(0, -0.28, 0), coat_mat)
	# Forearm sleeve
	_add_mesh(pivot, _cyl(0.052, 0.044, 0.25), Vector3(0, -0.40, -0.015), coat_mat)
	# Cuff & gloved hand
	_add_mesh(pivot, _cyl(0.048, 0.046, 0.045), Vector3(0, -0.515, -0.025), leather_mat)
	_add_mesh(pivot, _sphere(0.044, 0.092), Vector3(0, -0.565, -0.03), skin_mat if not with_torch else leather_mat)
	if with_torch:
		# Compact tactical flashlight in right hand
		var torch := _add_mesh(pivot, _cyl(0.018, 0.022, 0.14), Vector3(0, -0.57, -0.085), accent_mat)
		torch.rotation.x = deg_to_rad(82.0)
		var lens_mat := _mat(Color(1.0, 0.94, 0.80), 0.1, 0.0, Color(0.95, 0.86, 0.65) * 1.4)
		_add_mesh(pivot, _sphere(0.017, 0.034), Vector3(0, -0.575, -0.155), lens_mat)
	return pivot

func update_animation(delta: float, horiz_speed: float, pitch_rad: float, interacting: bool = false) -> void:
	_idle_time += delta
	_interact_blend = lerpf(_interact_blend, 1.0 if interacting else 0.0, clampf(12.0 * delta, 0.0, 1.0))

	if horiz_speed > 0.25:
		var speed_factor := clampf(horiz_speed / 3.2, 0.4, 1.25)
		_walk_cycle += delta * 8.6 * speed_factor
		var swing := sin(_walk_cycle)
		var bounce := absf(sin(_walk_cycle)) * 0.028 * speed_factor

		if hips:
			hips.position.y = 0.86 + bounce
		if torso:
			torso.rotation.z = swing * 0.035 * speed_factor
			torso.rotation.x = lerpf(torso.rotation.x, -0.045 * speed_factor, 8.0 * delta)
		if leg_left and leg_right:
			leg_left.rotation.x = swing * 0.52 * speed_factor
			leg_right.rotation.x = -swing * 0.52 * speed_factor
		if arm_left and arm_right:
			arm_left.rotation.x = -swing * 0.42 * speed_factor
			var right_walk := swing * 0.42 * speed_factor
			arm_right.rotation.x = lerpf(right_walk, -0.95, _interact_blend)
		if ponytail:
			ponytail.rotation.z = -swing * 0.14 * speed_factor
			ponytail.rotation.x = 0.12 + bounce * 3.0
	else:
		# Subtle breathing idle
		var breath := sin(_idle_time * 2.1)
		if hips:
			hips.position.y = lerpf(hips.position.y, 0.86 + breath * 0.006, 8.0 * delta)
		if torso:
			torso.rotation.z = lerpf(torso.rotation.z, 0.0, 8.0 * delta)
			torso.rotation.x = lerpf(torso.rotation.x, breath * 0.012, 8.0 * delta)
		if leg_left and leg_right:
			leg_left.rotation.x = lerpf(leg_left.rotation.x, 0.0, 10.0 * delta)
			leg_right.rotation.x = lerpf(leg_right.rotation.x, 0.0, 10.0 * delta)
		if arm_left and arm_right:
			arm_left.rotation.x = lerpf(arm_left.rotation.x, 0.04 + breath * 0.015, 10.0 * delta)
			arm_right.rotation.x = lerpf(arm_right.rotation.x, lerpf(0.08, -0.95, _interact_blend), 10.0 * delta)
		if ponytail:
			ponytail.rotation.z = lerpf(ponytail.rotation.z, sin(_idle_time * 1.4) * 0.03, 6.0 * delta)
			ponytail.rotation.x = lerpf(ponytail.rotation.x, 0.0, 6.0 * delta)

	if head_pivot:
		head_pivot.rotation.x = lerpf(head_pivot.rotation.x, clampf(pitch_rad * 0.52, -0.40, 0.35), clampf(12.0 * delta, 0.0, 1.0))

static func _mat(col: Color, rough: float, metal: float = 0.0, emit: Color = Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit != Color.BLACK:
		m.emission_enabled = true
		m.emission = emit
	return m

static func _cyl(top_r: float, bot_r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = h
	m.radial_segments = 14
	return m

static func _sphere(r: float, h: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 14
	m.rings = 8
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
