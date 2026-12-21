class_name RoomBuilder
extends RefCounted

const MIRROR_SHADER := preload("res://assets/shaders/mirror_surface.gdshader")

static var _material_cache: Dictionary = {}

static func build_room(parent: Node3D) -> Dictionary:
	var refs: Dictionary = {}
	var root := Node3D.new()
	root.name = "Room"
	parent.add_child(root)
	refs["root"] = root
	refs["interactables"] = {}

	# --- Core Architecture (Floor, Ceiling, Walls, Trim) ---
	_box(root, "Floor", Vector3(0, -0.15, 0), Vector3(10.0, 0.3, 10.0), Color(0.085, 0.068, 0.055), 0.82, true)
	_box(root, "AreaRug", Vector3(0, 0.008, -0.6), Vector3(4.2, 0.016, 3.4), Color(0.16, 0.055, 0.05), 0.94, false)
	_box(root, "RugBorder", Vector3(0, 0.005, -0.6), Vector3(4.45, 0.012, 3.65), Color(0.22, 0.16, 0.09), 0.92, false)
	_box(root, "Ceiling", Vector3(0, 3.2, 0), Vector3(10.0, 0.2, 10.0), Color(0.038, 0.04, 0.046), 0.9, true)

	# Ceiling beams for visual depth
	for z_beam in [-3.0, 0.0, 3.0]:
		_box(root, "Beam_" + str(z_beam), Vector3(0, 3.04, z_beam), Vector3(9.8, 0.14, 0.22), Color(0.055, 0.042, 0.035), 0.88, false)

	# North wall split around the doorway (door center at x=0, width 1.24, height 2.55)
	_box(root, "NorthWallLeft", Vector3(-2.81, 1.55, -5.0), Vector3(4.38, 3.1, 0.22), Color(0.092, 0.094, 0.102), 0.88, true)
	_box(root, "NorthWallRight", Vector3(2.81, 1.55, -5.0), Vector3(4.38, 3.1, 0.22), Color(0.092, 0.094, 0.102), 0.88, true)
	_box(root, "NorthWallHeader", Vector3(0.0, 2.84, -5.0), Vector3(1.26, 0.52, 0.22), Color(0.092, 0.094, 0.102), 0.88, true)

	# Dark threshold alcove beyond the north doorway
	_box(root, "AlcoveBack", Vector3(0, 1.4, -6.6), Vector3(2.0, 3.0, 0.2), Color(0.01, 0.01, 0.014), 0.95, true)
	_box(root, "AlcoveLeft", Vector3(-0.9, 1.4, -5.8), Vector3(0.2, 3.0, 1.6), Color(0.015, 0.015, 0.02), 0.95, true)
	_box(root, "AlcoveRight", Vector3(0.9, 1.4, -5.8), Vector3(0.2, 3.0, 1.6), Color(0.015, 0.015, 0.02), 0.95, true)
	_box(root, "AlcoveFloor", Vector3(0, -0.15, -5.8), Vector3(2.0, 0.3, 1.6), Color(0.02, 0.02, 0.025), 0.95, true)

	var threshold_light := OmniLight3D.new()
	threshold_light.name = "ThresholdLight"
	threshold_light.position = Vector3(0, 1.8, -5.9)
	threshold_light.light_color = Color(0.95, 0.88, 0.72)
	threshold_light.light_energy = 0.0
	threshold_light.visible = false # Enabled only for endings; avoids a zero-energy light cost.
	threshold_light.omni_range = 4.5
	root.add_child(threshold_light)
	refs["threshold_light"] = threshold_light

	# South, West, East walls + baseboards
	_box(root, "SouthWall", Vector3(0, 1.55, 5.0), Vector3(10.0, 3.1, 0.22), Color(0.088, 0.09, 0.098), 0.88, true)
	_box(root, "WestWall", Vector3(-5.0, 1.55, 0), Vector3(0.22, 3.1, 10.0), Color(0.072, 0.075, 0.082), 0.88, true)
	_box(root, "EastWall", Vector3(5.0, 1.55, 0), Vector3(0.22, 3.1, 10.0), Color(0.072, 0.075, 0.082), 0.88, true)

	_box(root, "BaseboardSouth", Vector3(0, 0.09, 4.86), Vector3(9.8, 0.18, 0.05), Color(0.045, 0.035, 0.028), 0.75, false)
	_box(root, "BaseboardWest", Vector3(-4.86, 0.09, 0), Vector3(0.05, 0.18, 9.8), Color(0.045, 0.035, 0.028), 0.75, false)
	_box(root, "BaseboardEast", Vector3(4.86, 0.09, 0), Vector3(0.05, 0.18, 9.8), Color(0.045, 0.035, 0.028), 0.75, false)

	# Shuttered Window with Venetian blinds on West Wall
	_box(root, "WindowFrame", Vector3(-4.86, 1.65, 0.4), Vector3(0.08, 1.55, 1.35), Color(0.05, 0.04, 0.035), 0.7, false)
	var blind_mat := StandardMaterial3D.new()
	blind_mat.albedo_color = Color(0.14, 0.16, 0.22)
	blind_mat.emission_enabled = true
	blind_mat.emission = Color(0.07, 0.10, 0.17)
	for s_i in range(9):
		var slat := _box(root, "BlindSlat_" + str(s_i), Vector3(-4.84, 1.05 + float(s_i) * 0.15, 0.4), Vector3(0.04, 0.04, 1.18), Color(0.14, 0.16, 0.22), 0.5, false)
		slat.material_override = blind_mat

	# --- 1. HINGED DOOR ("door") ---
	_box(root, "DoorFrameLeft", Vector3(-0.66, 1.3, -4.88), Vector3(0.10, 2.62, 0.16), Color(0.05, 0.035, 0.028), 0.7, false)
	_box(root, "DoorFrameRight", Vector3(0.66, 1.3, -4.88), Vector3(0.10, 2.62, 0.16), Color(0.05, 0.035, 0.028), 0.7, false)
	_box(root, "DoorFrameTop", Vector3(0.0, 2.62, -4.88), Vector3(1.42, 0.10, 0.16), Color(0.05, 0.035, 0.028), 0.7, false)
	# Room 404 brass plaque
	_box(root, "RoomPlaque", Vector3(0.0, 2.15, -4.81), Vector3(0.28, 0.10, 0.02), Color(0.55, 0.43, 0.18), 0.35, false)

	var door_pivot := Node3D.new()
	door_pivot.name = "DoorPivot"
	door_pivot.position = Vector3(-0.60, 0.0, -4.88)
	root.add_child(door_pivot)
	refs["door_pivot"] = door_pivot

	var door_body := _make_interactable(door_pivot, "Room 404 Door", Vector3(0.60, 1.29, 0.0), Vector3(1.20, 2.56, 0.10), Color(0.14, 0.068, 0.048), "door", "OPEN DOOR")
	_box(door_body, "DoorPanelUpper", Vector3(0, 0.55, 0.055), Vector3(0.84, 0.85, 0.02), Color(0.11, 0.05, 0.036), 0.75, false)
	_box(door_body, "DoorPanelLower", Vector3(0, -0.58, 0.055), Vector3(0.84, 0.88, 0.02), Color(0.11, 0.05, 0.036), 0.75, false)
	_box(door_body, "DoorKnob", Vector3(0.46, -0.05, 0.09), Vector3(0.07, 0.07, 0.09), Color(0.68, 0.54, 0.22), 0.28, false)
	refs["door_body"] = door_body
	refs["interactables"]["door"] = door_body

	# --- 2. FRAMED WALL MIRROR ("mirror") ---
	var mirror_body := _make_interactable(root, "Tarnished Mirror", Vector3(-2.75, 1.48, -4.85), Vector3(1.36, 1.88, 0.08), Color(0.06, 0.045, 0.032), "mirror", "LOOK IN MIRROR")
	var mirror_glass := MeshInstance3D.new()
	mirror_glass.name = "MirrorSurface"
	var plane_box := BoxMesh.new()
	plane_box.size = Vector3(1.18, 1.70, 0.02)
	mirror_glass.mesh = plane_box
	mirror_glass.position = Vector3(0, 0, 0.042)
	var mirror_shader_mat := ShaderMaterial.new()
	mirror_shader_mat.shader = MIRROR_SHADER
	mirror_glass.material_override = mirror_shader_mat
	mirror_body.add_child(mirror_glass)
	refs["mirror_body"] = mirror_body
	refs["mirror_material"] = mirror_shader_mat
	refs["interactables"]["mirror"] = mirror_body

	# --- WRITING DESK & BANKER LAMP ---
	_box(root, "DeskTop", Vector3(0.0, 0.88, -1.1), Vector3(2.3, 0.10, 1.05), Color(0.17, 0.11, 0.072), 0.72, true)
	_box(root, "DeskDrawerLeft", Vector3(-0.72, 0.72, -1.1), Vector3(0.68, 0.24, 0.92), Color(0.13, 0.082, 0.054), 0.78, false)
	_box(root, "DeskDrawerRight", Vector3(0.72, 0.72, -1.1), Vector3(0.68, 0.24, 0.92), Color(0.13, 0.082, 0.054), 0.78, false)
	for lx in [-1.02, 1.02]:
		for lz in [-1.52, -0.68]:
			_box(root, "DeskLeg", Vector3(lx, 0.42, lz), Vector3(0.10, 0.84, 0.10), Color(0.08, 0.055, 0.04), 0.82, false)

	# Desk chair
	_box(root, "ChairSeat", Vector3(0.0, 0.48, -0.25), Vector3(0.56, 0.07, 0.54), Color(0.11, 0.07, 0.048), 0.8, true)
	_box(root, "ChairBack", Vector3(0.0, 0.82, 0.0), Vector3(0.54, 0.62, 0.07), Color(0.11, 0.07, 0.048), 0.8, false)

	# Desk lamp
	_box(root, "LampBase", Vector3(-0.85, 0.96, -1.32), Vector3(0.18, 0.06, 0.18), Color(0.52, 0.40, 0.16), 0.35, false)
	_box(root, "LampStem", Vector3(-0.85, 1.14, -1.32), Vector3(0.04, 0.32, 0.04), Color(0.52, 0.40, 0.16), 0.35, false)
	var shade := _box(root, "LampShade", Vector3(-0.85, 1.30, -1.28), Vector3(0.28, 0.11, 0.20), Color(0.09, 0.28, 0.14), 0.35, false)
	var shade_mat := StandardMaterial3D.new()
	shade_mat.albedo_color = Color(0.10, 0.34, 0.16)
	shade_mat.emission_enabled = true
	shade_mat.emission = Color(0.08, 0.24, 0.10)
	shade.material_override = shade_mat

	# --- 3. ROTARY TELEPHONE ("phone") ---
	var phone_body := _make_interactable(root, "Rotary Telephone", Vector3(0.36, 1.01, -1.06), Vector3(0.38, 0.16, 0.30), Color(0.035, 0.035, 0.042), "phone", "ANSWER TELEPHONE")
	_box(phone_body, "RotaryDial", Vector3(0, 0.085, 0.05), Vector3(0.18, 0.025, 0.18), Color(0.72, 0.70, 0.64), 0.35, false)
	var handset_pivot := Node3D.new()
	handset_pivot.name = "HandsetPivot"
	handset_pivot.position = Vector3(0, 0.12, -0.02)
	phone_body.add_child(handset_pivot)
	_box(handset_pivot, "HandsetBar", Vector3(0, 0, 0), Vector3(0.44, 0.055, 0.08), Color(0.025, 0.025, 0.03), 0.35, false)
	_box(handset_pivot, "HandsetCupL", Vector3(-0.19, -0.03, 0), Vector3(0.10, 0.07, 0.10), Color(0.025, 0.025, 0.03), 0.35, false)
	_box(handset_pivot, "HandsetCupR", Vector3(0.19, -0.03, 0), Vector3(0.10, 0.07, 0.10), Color(0.025, 0.025, 0.03), 0.35, false)
	var phone_audio := AudioStreamPlayer3D.new()
	phone_audio.name = "PhoneAudio3D"
	phone_audio.bus = "SFX"
	phone_audio.unit_size = 4.0
	phone_audio.max_distance = 14.0
	phone_body.add_child(phone_audio)
	refs["phone_body"] = phone_body
	refs["handset_pivot"] = handset_pivot
	refs["phone_audio"] = phone_audio
	refs["interactables"]["phone"] = phone_body

	# --- 4. LEATHER JOURNAL ("journal") ---
	var journal_body := _make_interactable(root, "Leather Journal", Vector3(-0.26, 0.955, -0.96), Vector3(0.42, 0.05, 0.30), Color(0.24, 0.11, 0.07), "journal", "READ JOURNAL")
	_box(journal_body, "PageLeft", Vector3(-0.095, 0.028, 0), Vector3(0.18, 0.012, 0.26), Color(0.84, 0.80, 0.70), 0.9, false)
	_box(journal_body, "PageRight", Vector3(0.095, 0.028, 0), Vector3(0.18, 0.012, 0.26), Color(0.82, 0.78, 0.68), 0.9, false)
	refs["interactables"]["journal"] = journal_body

	# --- 5. TORN PHOTOGRAPH ("photograph") ---
	var photo_body := _make_interactable(root, "Torn Photograph", Vector3(-0.62, 1.04, -1.35), Vector3(0.24, 0.28, 0.06), Color(0.28, 0.20, 0.12), "photograph", "INSPECT PHOTOGRAPH")
	photo_body.rotation.y = deg_to_rad(18.0)
	_box(photo_body, "PhotoPrint", Vector3(0, 0, 0.032), Vector3(0.19, 0.23, 0.01), Color(0.62, 0.58, 0.50), 0.75, false)
	refs["interactables"]["photograph"] = photo_body

	# --- 6. VINTAGE TUBE RADIO ("radio") on East Side Table ---
	_box(root, "SideTable", Vector3(3.85, 0.42, -2.4), Vector3(0.95, 0.84, 0.75), Color(0.13, 0.085, 0.058), 0.82, true)
	var radio_body := _make_interactable(root, "Vacuum Tube Radio", Vector3(3.85, 1.01, -2.4), Vector3(0.54, 0.34, 0.28), Color(0.20, 0.11, 0.06), "radio", "TUNE RADIO")
	radio_body.rotation.y = deg_to_rad(-35.0)
	var dial_mesh := _box(radio_body, "RadioDial", Vector3(0.0, 0.05, 0.145), Vector3(0.36, 0.09, 0.015), Color(0.85, 0.58, 0.18), 0.3, false)
	var dial_mat := StandardMaterial3D.new()
	dial_mat.albedo_color = Color(0.92, 0.65, 0.22)
	dial_mat.emission_enabled = true
	dial_mat.emission = Color(0.65, 0.36, 0.06)
	dial_mesh.material_override = dial_mat
	_box(radio_body, "SpeakerGrille", Vector3(-0.08, -0.07, 0.145), Vector3(0.22, 0.11, 0.015), Color(0.07, 0.05, 0.04), 0.9, false)
	refs["radio_body"] = radio_body
	refs["interactables"]["radio"] = radio_body

	# --- 7. WALL PENDULUM CLOCK ("clock") on East Wall ---
	var clock_body := _make_interactable(root, "Stopped Wall Clock", Vector3(4.82, 1.72, 0.6), Vector3(0.16, 1.15, 0.52), Color(0.16, 0.085, 0.05), "clock", "EXAMINE CLOCK")
	_box(clock_body, "ClockFace", Vector3(-0.085, 0.26, 0.0), Vector3(0.02, 0.38, 0.38), Color(0.84, 0.80, 0.72), 0.65, false)
	var hour_pivot := Node3D.new()
	hour_pivot.name = "HourPivot"
	hour_pivot.position = Vector3(-0.10, 0.26, 0.0)
	clock_body.add_child(hour_pivot)
	_box(hour_pivot, "HourHand", Vector3(0, 0.055, 0), Vector3(0.015, 0.11, 0.022), Color(0.05, 0.05, 0.06), 0.4, false)

	var minute_pivot := Node3D.new()
	minute_pivot.name = "MinutePivot"
	minute_pivot.position = Vector3(-0.105, 0.26, 0.0)
	clock_body.add_child(minute_pivot)
	_box(minute_pivot, "MinuteHand", Vector3(0, 0.08, 0), Vector3(0.015, 0.16, 0.016), Color(0.05, 0.05, 0.06), 0.4, false)

	# 03:17 hand angles around X axis (clock faces -X into room)
	hour_pivot.rotation.x = deg_to_rad(98.5)
	minute_pivot.rotation.x = deg_to_rad(102.0)
	_box(clock_body, "PendulumBob", Vector3(-0.075, -0.26, 0.0), Vector3(0.03, 0.36, 0.08), Color(0.62, 0.48, 0.18), 0.3, false)
	refs["clock_body"] = clock_body
	refs["hour_pivot"] = hour_pivot
	refs["minute_pivot"] = minute_pivot
	refs["interactables"]["clock"] = clock_body

	# --- Lighting & Atmosphere ---
	_box(root, "PendantCord", Vector3(0, 2.95, -0.2), Vector3(0.03, 0.36, 0.03), Color(0.04, 0.04, 0.04), 0.8, false)
	var bulb_mesh := _box(root, "PendantShade", Vector3(0, 2.75, -0.2), Vector3(0.42, 0.10, 0.42), Color(0.24, 0.20, 0.15), 0.5, false)
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(0.95, 0.85, 0.65)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(0.65, 0.54, 0.35)
	bulb_mesh.material_override = bulb_mat

	var main_light := OmniLight3D.new()
	main_light.name = "MainLight"
	main_light.position = Vector3(0, 2.62, -0.2)
	main_light.light_color = Color(0.78, 0.72, 0.58)
	main_light.light_energy = 0.78
	main_light.omni_range = 9.0
	main_light.shadow_enabled = bool(SettingsManager.get_setting("shadows_enabled", false))
	root.add_child(main_light)
	refs["main_light"] = main_light

	var anomaly_light := OmniLight3D.new()
	anomaly_light.name = "AnomalyLight"
	anomaly_light.position = Vector3(3.6, 2.3, -4.0)
	anomaly_light.light_color = Color(0.85, 0.05, 0.03)
	anomaly_light.light_energy = 0.32
	anomaly_light.omni_range = 5.2
	root.add_child(anomaly_light)
	refs["anomaly_light"] = anomaly_light

	var moon_light := OmniLight3D.new()
	moon_light.name = "WindowLight"
	moon_light.position = Vector3(-4.2, 1.65, 0.4)
	moon_light.light_color = Color(0.32, 0.44, 0.68)
	moon_light.light_energy = 0.28
	moon_light.omni_range = 4.2
	root.add_child(moon_light)
	refs["moon_light"] = moon_light

	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.009, 0.013)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.18, 0.20, 0.24)
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.03, 0.035, 0.045)
	env.fog_density = 0.028
	world_env.environment = env
	parent.add_child(world_env)
	refs["environment"] = env

	return refs

static func _shared_material(color: Color, rough: float) -> StandardMaterial3D:
	# Static props share materials by (color, roughness) so the Compatibility renderer can
	# reuse state between draw calls. Interactables keep unique materials (highlighting mutates them).
	var key := "%s|%.2f" % [color.to_html(), rough]
	if _material_cache.has(key):
		return _material_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	_material_cache[key] = mat
	return mat

static func _box(parent: Node3D, label: String, pos: Vector3, size: Vector3, color: Color, rough: float, with_collision: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = label
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = _shared_material(color, rough)
	parent.add_child(mi)
	if with_collision:
		var sb := StaticBody3D.new()
		sb.name = label + "_Col"
		sb.position = pos
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		parent.add_child(sb)
	return mi

static func _make_interactable(parent: Node3D, display_name: String, pos: Vector3, size: Vector3, color: Color, id: String, verb: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = display_name.replace(" ", "")
	body.position = pos
	body.set_meta("interaction_id", id)
	body.set_meta("display_name", display_name)
	body.set_meta("action_verb", verb)

	var mi := MeshInstance3D.new()
	mi.name = "PrimaryMesh"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.48
	mi.material_override = mat
	body.add_child(mi)
	body.set_meta("base_material", mat)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)
	return body
