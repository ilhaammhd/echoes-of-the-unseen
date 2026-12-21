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

	# Shared textured PBR materials (fast batching on Compatibility renderer)
	var mat_wall := _textured_mat("wallpaper", Color(0.92, 0.93, 0.96), 0.86, Vector3(3.2, 1.4, 1.0))
	var mat_wall_side := _textured_mat("wallpaper", Color(0.82, 0.84, 0.88), 0.88, Vector3(3.4, 1.4, 1.0))
	var mat_floor := _textured_mat("floor_wood", Color(0.92, 0.90, 0.88), 0.72, Vector3(4.0, 4.0, 1.0))
	var mat_walnut := _textured_mat("walnut_wood", Color(0.95, 0.92, 0.88), 0.62, Vector3(1.5, 1.5, 1.0))
	var mat_rug := _textured_mat("vintage_rug", Color(0.96, 0.94, 0.92), 0.94, Vector3(1.0, 1.0, 1.0))
	var mat_door := _textured_mat("mahogany_door", Color(0.96, 0.94, 0.92), 0.56, Vector3(1.0, 1.0, 1.0))
	var mat_trim := _shared_material(Color(0.055, 0.042, 0.034), 0.68)
	var mat_brass := _shared_material(Color(0.68, 0.53, 0.22), 0.28, 0.72)

	# --- Core Architecture ---
	_tbox(root, "Floor", Vector3(0, -0.15, 0), Vector3(10.0, 0.3, 10.0), mat_floor, true)
	_tbox(root, "AreaRug", Vector3(0, 0.009, -0.6), Vector3(4.4, 0.018, 3.6), mat_rug, false)
	_box(root, "Ceiling", Vector3(0, 3.2, 0), Vector3(10.0, 0.2, 10.0), Color(0.04, 0.042, 0.048), 0.92, true)

	for z_beam in [-3.0, 0.0, 3.0]:
		_tbox(root, "Beam_" + str(z_beam), Vector3(0, 3.04, z_beam), Vector3(9.8, 0.14, 0.22), mat_trim, false)

	# North wall around doorway
	_tbox(root, "NorthWallLeft", Vector3(-2.81, 1.55, -5.0), Vector3(4.38, 3.1, 0.22), mat_wall, true)
	_tbox(root, "NorthWallRight", Vector3(2.81, 1.55, -5.0), Vector3(4.38, 3.1, 0.22), mat_wall, true)
	_tbox(root, "NorthWallHeader", Vector3(0.0, 2.84, -5.0), Vector3(1.26, 0.52, 0.22), mat_wall, true)

	# Dark threshold alcove beyond north doorway
	_box(root, "AlcoveBack", Vector3(0, 1.4, -6.6), Vector3(2.0, 3.0, 0.2), Color(0.01, 0.01, 0.014), 0.95, true)
	_box(root, "AlcoveLeft", Vector3(-0.9, 1.4, -5.8), Vector3(0.2, 3.0, 1.6), Color(0.015, 0.015, 0.02), 0.95, true)
	_box(root, "AlcoveRight", Vector3(0.9, 1.4, -5.8), Vector3(0.2, 3.0, 1.6), Color(0.015, 0.015, 0.02), 0.95, true)
	_box(root, "AlcoveFloor", Vector3(0, -0.15, -5.8), Vector3(2.0, 0.3, 1.6), Color(0.02, 0.02, 0.025), 0.95, true)

	var threshold_light := OmniLight3D.new()
	threshold_light.name = "ThresholdLight"
	threshold_light.position = Vector3(0, 1.8, -5.9)
	threshold_light.light_color = Color(0.95, 0.88, 0.72)
	threshold_light.light_energy = 0.0
	threshold_light.visible = false
	threshold_light.omni_range = 4.5
	root.add_child(threshold_light)
	refs["threshold_light"] = threshold_light

	# South, West, East walls + baseboards + crown molding
	_tbox(root, "SouthWall", Vector3(0, 1.55, 5.0), Vector3(10.0, 3.1, 0.22), mat_wall, true)
	_tbox(root, "WestWall", Vector3(-5.0, 1.55, 0), Vector3(0.22, 3.1, 10.0), mat_wall_side, true)
	_tbox(root, "EastWall", Vector3(5.0, 1.55, 0), Vector3(0.22, 3.1, 10.0), mat_wall_side, true)

	_tbox(root, "BaseboardSouth", Vector3(0, 0.10, 4.86), Vector3(9.8, 0.20, 0.06), mat_trim, false)
	_tbox(root, "BaseboardWest", Vector3(-4.86, 0.10, 0), Vector3(0.06, 0.20, 9.8), mat_trim, false)
	_tbox(root, "BaseboardEast", Vector3(4.86, 0.10, 0), Vector3(0.06, 0.20, 9.8), mat_trim, false)
	_tbox(root, "CrownNorth", Vector3(0, 3.04, -4.86), Vector3(9.8, 0.12, 0.07), mat_trim, false)
	_tbox(root, "CrownSouth", Vector3(0, 3.04, 4.86), Vector3(9.8, 0.12, 0.07), mat_trim, false)
	_tbox(root, "CrownWest", Vector3(-4.86, 3.04, 0), Vector3(0.07, 0.12, 9.8), mat_trim, false)
	_tbox(root, "CrownEast", Vector3(4.86, 3.04, 0), Vector3(0.07, 0.12, 9.8), mat_trim, false)

	# Shuttered Window with Venetian blinds & soft moonlight shaft on West Wall
	_tbox(root, "WindowFrame", Vector3(-4.86, 1.65, 0.4), Vector3(0.09, 1.62, 1.42), mat_trim, false)
	var blind_mat := StandardMaterial3D.new()
	blind_mat.albedo_color = Color(0.18, 0.22, 0.30)
	blind_mat.emission_enabled = true
	blind_mat.emission = Color(0.12, 0.17, 0.28)
	blind_mat.emission_energy_multiplier = 1.2
	for s_i in range(9):
		_tbox(root, "BlindSlat_" + str(s_i), Vector3(-4.83, 1.05 + float(s_i) * 0.15, 0.4), Vector3(0.04, 0.04, 1.22), blind_mat, false)

	var moon_beam := MeshInstance3D.new()
	moon_beam.name = "MoonlightShaft"
	var beam_quad := QuadMesh.new()
	beam_quad.size = Vector2(1.4, 3.2)
	moon_beam.mesh = beam_quad
	moon_beam.position = Vector3(-3.7, 1.05, 0.4)
	moon_beam.rotation = Vector3(0.0, deg_to_rad(90.0), deg_to_rad(-38.0))
	var beam_mat := StandardMaterial3D.new()
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.albedo_color = Color(0.24, 0.34, 0.56, 0.045)
	moon_beam.material_override = beam_mat
	root.add_child(moon_beam)

	# --- 1. HINGED DOOR ("door") ---
	_tbox(root, "DoorFrameLeft", Vector3(-0.66, 1.3, -4.88), Vector3(0.11, 2.64, 0.18), mat_trim, false)
	_tbox(root, "DoorFrameRight", Vector3(0.66, 1.3, -4.88), Vector3(0.11, 2.64, 0.18), mat_trim, false)
	_tbox(root, "DoorFrameTop", Vector3(0.0, 2.63, -4.88), Vector3(1.44, 0.11, 0.18), mat_trim, false)

	var plaque_mat := _textured_mat("room_plaque", Color(1, 1, 1), 0.32, Vector3.ONE)
	plaque_mat.metallic = 0.65
	_tbox(root, "RoomPlaque", Vector3(0.0, 2.15, -4.80), Vector3(0.30, 0.11, 0.025), plaque_mat, false)

	var door_pivot := Node3D.new()
	door_pivot.name = "DoorPivot"
	door_pivot.position = Vector3(-0.60, 0.0, -4.88)
	root.add_child(door_pivot)
	refs["door_pivot"] = door_pivot

	var door_body := _make_interactable_mat(door_pivot, "Room 404 Door", Vector3(0.60, 1.29, 0.0), Vector3(1.20, 2.56, 0.10), mat_door.duplicate(), "door", "OPEN DOOR")
	_tbox(door_body, "DoorKnob", Vector3(0.46, -0.05, 0.09), Vector3(0.075, 0.075, 0.10), mat_brass, false)
	_tbox(door_body, "DoorPlate", Vector3(0.46, -0.05, 0.055), Vector3(0.06, 0.22, 0.015), mat_brass, false)
	refs["door_body"] = door_body
	refs["interactables"]["door"] = door_body

	# --- 2. FRAMED WALL MIRROR ("mirror") ---
	var mirror_body := _make_interactable(root, "Tarnished Mirror", Vector3(-2.75, 1.48, -4.85), Vector3(1.40, 1.92, 0.09), Color(0.065, 0.048, 0.034), "mirror", "LOOK IN MIRROR")
	_tbox(mirror_body, "MirrorTrimTop", Vector3(0, 0.94, 0.04), Vector3(1.44, 0.06, 0.04), mat_brass, false)
	_tbox(mirror_body, "MirrorTrimBot", Vector3(0, -0.94, 0.04), Vector3(1.44, 0.06, 0.04), mat_brass, false)
	var mirror_glass := MeshInstance3D.new()
	mirror_glass.name = "MirrorSurface"
	var plane_box := BoxMesh.new()
	plane_box.size = Vector3(1.18, 1.70, 0.02)
	mirror_glass.mesh = plane_box
	mirror_glass.position = Vector3(0, 0, 0.046)
	var mirror_shader_mat := ShaderMaterial.new()
	mirror_shader_mat.shader = MIRROR_SHADER
	mirror_glass.material_override = mirror_shader_mat
	mirror_body.add_child(mirror_glass)
	refs["mirror_body"] = mirror_body
	refs["mirror_material"] = mirror_shader_mat
	refs["interactables"]["mirror"] = mirror_body

	# --- WRITING DESK & WARM BANKER LAMP ---
	_tbox(root, "DeskTop", Vector3(0.0, 0.88, -1.1), Vector3(2.35, 0.10, 1.08), mat_walnut, true)
	_tbox(root, "DeskDrawerLeft", Vector3(-0.72, 0.72, -1.1), Vector3(0.68, 0.24, 0.92), mat_walnut, false)
	_tbox(root, "DeskDrawerRight", Vector3(0.72, 0.72, -1.1), Vector3(0.68, 0.24, 0.92), mat_walnut, false)
	_tbox(root, "DrawerPullL", Vector3(-0.72, 0.72, -0.63), Vector3(0.14, 0.03, 0.03), mat_brass, false)
	_tbox(root, "DrawerPullR", Vector3(0.72, 0.72, -0.63), Vector3(0.14, 0.03, 0.03), mat_brass, false)
	for lx in [-1.04, 1.04]:
		for lz in [-1.52, -0.68]:
			_tbox(root, "DeskLeg", Vector3(lx, 0.42, lz), Vector3(0.10, 0.84, 0.10), mat_trim, false)

	_tbox(root, "ChairSeat", Vector3(0.0, 0.48, -0.25), Vector3(0.56, 0.07, 0.54), mat_walnut, true)
	_tbox(root, "ChairBack", Vector3(0.0, 0.82, 0.0), Vector3(0.54, 0.62, 0.07), mat_walnut, false)

	_tbox(root, "LampBase", Vector3(-0.88, 0.96, -1.32), Vector3(0.19, 0.06, 0.19), mat_brass, false)
	_tbox(root, "LampStem", Vector3(-0.88, 1.15, -1.32), Vector3(0.04, 0.34, 0.04), mat_brass, false)
	var shade_mat := StandardMaterial3D.new()
	shade_mat.albedo_color = Color(0.10, 0.38, 0.18)
	shade_mat.roughness = 0.25
	shade_mat.emission_enabled = true
	shade_mat.emission = Color(0.16, 0.48, 0.22)
	shade_mat.emission_energy_multiplier = 1.35
	_tbox(root, "LampShade", Vector3(-0.88, 1.31, -1.28), Vector3(0.30, 0.11, 0.22), shade_mat, false)

	# Focused warm pool light over the desk props
	var desk_light := OmniLight3D.new()
	desk_light.name = "DeskLampLight"
	desk_light.position = Vector3(-0.78, 1.28, -1.18)
	desk_light.light_color = Color(0.98, 0.85, 0.60)
	desk_light.light_energy = 1.25
	desk_light.omni_range = 4.2
	root.add_child(desk_light)

	# --- 3. ROTARY TELEPHONE ("phone") ---
	var phone_body := _make_interactable(root, "Rotary Telephone", Vector3(0.36, 1.01, -1.06), Vector3(0.38, 0.16, 0.30), Color(0.04, 0.04, 0.048), "phone", "ANSWER TELEPHONE")
	_tbox(phone_body, "RotaryDial", Vector3(0, 0.086, 0.05), Vector3(0.19, 0.025, 0.19), mat_brass, false)
	var handset_pivot := Node3D.new()
	handset_pivot.name = "HandsetPivot"
	handset_pivot.position = Vector3(0, 0.125, -0.02)
	phone_body.add_child(handset_pivot)
	_box(handset_pivot, "HandsetBar", Vector3(0, 0, 0), Vector3(0.45, 0.055, 0.08), Color(0.03, 0.03, 0.035), 0.30, false)
	_box(handset_pivot, "HandsetCupL", Vector3(-0.19, -0.03, 0), Vector3(0.10, 0.07, 0.10), Color(0.03, 0.03, 0.035), 0.30, false)
	_box(handset_pivot, "HandsetCupR", Vector3(0.19, -0.03, 0), Vector3(0.10, 0.07, 0.10), Color(0.03, 0.03, 0.035), 0.30, false)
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
	var journal_body := _make_interactable(root, "Leather Journal", Vector3(-0.26, 0.955, -0.96), Vector3(0.44, 0.05, 0.32), Color(0.24, 0.10, 0.065), "journal", "READ JOURNAL")
	var pages_mat := _textured_mat("journal_pages", Color(1, 1, 1), 0.88, Vector3.ONE)
	_tbox(journal_body, "JournalSpread", Vector3(0.0, 0.028, 0.0), Vector3(0.39, 0.014, 0.27), pages_mat, false)
	refs["interactables"]["journal"] = journal_body

	# --- 5. TORN PHOTOGRAPH ("photograph") ---
	var photo_body := _make_interactable(root, "Torn Photograph", Vector3(-0.62, 1.06, -1.35), Vector3(0.25, 0.30, 0.06), Color(0.26, 0.18, 0.11), "photograph", "INSPECT PHOTOGRAPH")
	photo_body.rotation.y = deg_to_rad(18.0)
	var photo_mat := _textured_mat("torn_photo", Color(1, 1, 1), 0.72, Vector3.ONE)
	_tbox(photo_body, "PhotoPrint", Vector3(0, 0, 0.033), Vector3(0.20, 0.25, 0.01), photo_mat, false)
	refs["interactables"]["photograph"] = photo_body

	# --- 6. VINTAGE TUBE RADIO ("radio") ---
	_tbox(root, "SideTable", Vector3(3.85, 0.42, -2.4), Vector3(0.95, 0.84, 0.75), mat_walnut, true)
	var radio_body := _make_interactable_mat(root, "Vacuum Tube Radio", Vector3(3.85, 1.01, -2.4), Vector3(0.56, 0.36, 0.30), mat_walnut.duplicate(), "radio", "TUNE RADIO")
	radio_body.rotation.y = deg_to_rad(-35.0)
	var dial_mat := _textured_mat("radio_dial", Color(1, 1, 1), 0.28, Vector3.ONE)
	dial_mat.emission_enabled = true
	dial_mat.emission_texture = ProceduralTextures.get_texture("radio_dial")
	dial_mat.emission = Color(1.0, 0.78, 0.42)
	dial_mat.emission_energy_multiplier = 1.15
	_tbox(radio_body, "RadioDial", Vector3(0.0, 0.06, 0.155), Vector3(0.40, 0.10, 0.015), dial_mat, false)
	_box(radio_body, "SpeakerGrille", Vector3(-0.08, -0.07, 0.155), Vector3(0.24, 0.12, 0.015), Color(0.06, 0.045, 0.038), 0.9, false)
	_tbox(radio_body, "RadioKnobL", Vector3(0.14, -0.07, 0.165), Vector3(0.05, 0.05, 0.03), mat_brass, false)
	_tbox(radio_body, "RadioKnobR", Vector3(0.22, -0.07, 0.165), Vector3(0.05, 0.05, 0.03), mat_brass, false)
	refs["radio_body"] = radio_body
	refs["interactables"]["radio"] = radio_body

	# --- 7. WALL PENDULUM CLOCK ("clock") ---
	var clock_body := _make_interactable_mat(root, "Stopped Wall Clock", Vector3(4.82, 1.72, 0.6), Vector3(0.16, 1.18, 0.54), mat_walnut.duplicate(), "clock", "EXAMINE CLOCK")
	var clock_mat := _textured_mat("clock_face", Color(1, 1, 1), 0.55, Vector3.ONE)
	_tbox(clock_body, "ClockFace", Vector3(-0.086, 0.26, 0.0), Vector3(0.02, 0.40, 0.40), clock_mat, false)
	var hour_pivot := Node3D.new()
	hour_pivot.name = "HourPivot"
	hour_pivot.position = Vector3(-0.102, 0.26, 0.0)
	clock_body.add_child(hour_pivot)
	_box(hour_pivot, "HourHand", Vector3(0, 0.055, 0), Vector3(0.015, 0.11, 0.022), Color(0.04, 0.04, 0.05), 0.4, false)

	var minute_pivot := Node3D.new()
	minute_pivot.name = "MinutePivot"
	minute_pivot.position = Vector3(-0.108, 0.26, 0.0)
	clock_body.add_child(minute_pivot)
	_box(minute_pivot, "MinuteHand", Vector3(0, 0.082, 0), Vector3(0.015, 0.165, 0.016), Color(0.04, 0.04, 0.05), 0.4, false)

	hour_pivot.rotation.x = deg_to_rad(98.5)
	minute_pivot.rotation.x = deg_to_rad(102.0)
	_tbox(clock_body, "PendulumBob", Vector3(-0.075, -0.26, 0.0), Vector3(0.03, 0.36, 0.085), mat_brass, false)
	refs["clock_body"] = clock_body
	refs["hour_pivot"] = hour_pivot
	refs["minute_pivot"] = minute_pivot
	refs["interactables"]["clock"] = clock_body

	# --- Lighting, Dust Motes & Atmosphere ---
	_box(root, "PendantCord", Vector3(0, 2.95, -0.2), Vector3(0.03, 0.36, 0.03), Color(0.04, 0.04, 0.04), 0.8, false)
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(0.95, 0.85, 0.65)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(0.85, 0.70, 0.46)
	bulb_mat.emission_energy_multiplier = 1.3
	_tbox(root, "PendantShade", Vector3(0, 2.75, -0.2), Vector3(0.44, 0.10, 0.44), bulb_mat, false)

	var main_light := OmniLight3D.new()
	main_light.name = "MainLight"
	main_light.position = Vector3(0, 2.62, -0.2)
	main_light.light_color = Color(0.88, 0.80, 0.64)
	main_light.light_energy = 1.85
	main_light.omni_range = 12.0
	main_light.shadow_enabled = bool(SettingsManager.get_setting("shadows_enabled", false))
	root.add_child(main_light)
	refs["main_light"] = main_light

	var anomaly_light := OmniLight3D.new()
	anomaly_light.name = "AnomalyLight"
	anomaly_light.position = Vector3(3.6, 2.3, -4.0)
	anomaly_light.light_color = Color(0.90, 0.10, 0.08)
	anomaly_light.light_energy = 0.65
	anomaly_light.omni_range = 6.5
	root.add_child(anomaly_light)
	refs["anomaly_light"] = anomaly_light

	var moon_light := OmniLight3D.new()
	moon_light.name = "WindowLight"
	moon_light.position = Vector3(-4.0, 1.70, 0.4)
	moon_light.light_color = Color(0.42, 0.58, 0.88)
	moon_light.light_energy = 1.05
	moon_light.omni_range = 6.5
	root.add_child(moon_light)
	refs["moon_light"] = moon_light

	var north_fill := OmniLight3D.new()
	north_fill.name = "NorthWallFill"
	north_fill.position = Vector3(-1.35, 2.05, -3.2)
	north_fill.light_color = Color(0.76, 0.72, 0.68)
	north_fill.light_energy = 0.72
	north_fill.omni_range = 5.6
	root.add_child(north_fill)

	# Lightweight drifting dust motes (28 particles, mobile-friendly)
	var dust := CPUParticles3D.new()
	dust.name = "DustMotes"
	dust.position = Vector3(0.0, 1.7, -0.5)
	dust.amount = 28
	dust.lifetime = 8.0
	dust.preprocess = 4.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(3.8, 1.2, 3.8)
	dust.gravity = Vector3(0.0, -0.015, 0.0)
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.06
	var mote_mesh := QuadMesh.new()
	mote_mesh.size = Vector2(0.022, 0.022)
	var mote_mat := StandardMaterial3D.new()
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mote_mat.albedo_color = Color(0.88, 0.82, 0.70, 0.24)
	mote_mesh.material = mote_mat
	dust.mesh = mote_mesh
	dust.emitting = not bool(SettingsManager.get_setting("reduce_motion", false))
	root.add_child(dust)
	refs["dust_motes"] = dust

	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.010, 0.015)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.26, 0.34)
	env.ambient_light_energy = 0.88
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.025, 0.030, 0.042)
	env.fog_density = 0.018
	world_env.environment = env
	parent.add_child(world_env)
	refs["environment"] = env

	return refs

static func _shared_material(color: Color, rough: float, metallic: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), rough, metallic]
	if _material_cache.has(key):
		return _material_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = metallic
	_material_cache[key] = mat
	return mat

static func _textured_mat(tex_id: String, tint: Color, rough: float, uv_scale: Vector3) -> StandardMaterial3D:
	var key := "tex|%s|%s|%.2f|%s" % [tex_id, tint.to_html(), rough, str(uv_scale)]
	if _material_cache.has(key):
		return _material_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ProceduralTextures.get_texture(tex_id)
	mat.albedo_color = tint
	mat.roughness = rough
	mat.uv1_scale = uv_scale
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_material_cache[key] = mat
	return mat

static func _tbox(parent: Node3D, label: String, pos: Vector3, size: Vector3, mat: Material, with_collision: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = label
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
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

static func _box(parent: Node3D, label: String, pos: Vector3, size: Vector3, color: Color, rough: float, with_collision: bool) -> MeshInstance3D:
	return _tbox(parent, label, pos, size, _shared_material(color, rough), with_collision)

static func _make_interactable(parent: Node3D, display_name: String, pos: Vector3, size: Vector3, color: Color, id: String, verb: String) -> StaticBody3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.46
	return _make_interactable_mat(parent, display_name, pos, size, mat, id, verb)

static func _make_interactable_mat(parent: Node3D, display_name: String, pos: Vector3, size: Vector3, mat: StandardMaterial3D, id: String, verb: String) -> StaticBody3D:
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
