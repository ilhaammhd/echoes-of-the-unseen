class_name ChapterWorld
extends Node3D
## Builds and manages the 3D environment for any of the 12 Experiment 017 laps.
## Lightweight, modular, GL Compatibility-friendly, with zero recursive mirrors.
## Supports safe cosmetic Director anomalies without altering colliders or required clues.

const PHONE_RING_INTERVAL := 2.6

var _chapter_root: Node3D = null
var _world_env: WorldEnvironment = null
var _main_light: OmniLight3D = null
var _accent_light: OmniLight3D = null
var _phone_audio: AudioStreamPlayer3D = null
var _phone_ringing: bool = false
var _phone_ring_timer: float = 0.0
var _cosmetic_nodes: Array[Node3D] = []
var _double_node: Node3D = null
var _double_waypoints: Array = []
var _replay_tween: Tween = null
var _interactables: Dictionary = {}
var _beacon_node: Node3D = null
var _beacon_base_y: float = 0.0
var _beacon_time: float = 0.0
var _beacon_target_id: String = ""
var _beacon_target_pos: Vector3 = Vector3.ZERO
var _beacon_target_name: String = ""
var _exit_body: StaticBody3D = null
var world_task: WorldTaskController = null
var _room_size_vec := Vector2(8.0, 8.0)
var _room_height_val: float = 3.0
var _playable_min_z: float = -4.0
var _room_obstacles: Array = []

func _ready() -> void:
	name = "ChapterWorld"
	process_mode = Node.PROCESS_MODE_PAUSABLE

func _process(delta: float) -> void:
	if _phone_ringing and is_instance_valid(_phone_audio):
		_phone_ring_timer -= delta
		if _phone_ring_timer <= 0.0:
			_phone_ring_timer = PHONE_RING_INTERVAL
			_phone_audio.stream = AudioEngine.get_stream("phone_ring")
			_phone_audio.play()
	if is_instance_valid(_beacon_node) and _beacon_node.visible:
		_beacon_time += delta * 2.8
		_beacon_node.position.y = _beacon_base_y + sin(_beacon_time) * 0.08
		_beacon_node.rotation.y += delta * 1.6

func load_chapter(ch: Dictionary, ctx: Dictionary) -> void:
	clear_world()
	_chapter_root = Node3D.new()
	_chapter_root.name = "Lap_%02d" % int(ch.get("index", 1))
	add_child(_chapter_root)

	var rm: Dictionary = ch.get("room", {})
	var sz_arr: Array = rm.get("size", [10.0, 10.0])
	var sx := float(sz_arr[0])
	var sz := float(sz_arr[1])
	var h := float(rm.get("height", 3.2))
	_room_size_vec = Vector2(sx, sz)
	_room_height_val = h
	_playable_min_z = -sz * 0.5 + 0.14
	_room_obstacles.clear()
	var trans_names: Array = ch.get("transparent", [])
	for pr in ch.get("props", []):
		var ppos: Array = pr[1]
		var psize: Array = pr[2]
		_room_obstacles.append({"pos": _vec3(ppos), "half": _vec3(psize) * 0.5})
		if str(pr[0]) in trans_names:
			if float(psize[0]) >= sx * 0.7:
				_playable_min_z = maxf(_playable_min_z, float(ppos[2]) + 0.35)

	var mat_wall := _textured_mat(str(rm.get("wall", "concrete")), _col(rm.get("wall_tint", [0.8, 0.8, 0.85])), 0.85, Vector3(maxf(2.0, sx * 0.35), maxf(1.2, h * 0.45), 1.0))
	var mat_floor := _textured_mat(str(rm.get("floor", "floor_tile")), _col(rm.get("floor_tint", [0.75, 0.75, 0.78])), 0.78, Vector3(maxf(2.0, sx * 0.4), maxf(2.0, sz * 0.4), 1.0))
	var mat_ceil := _flat_mat(Color(0.06, 0.065, 0.075), 0.92)
	var mat_trim := _flat_mat(Color(0.07, 0.065, 0.06), 0.72)

	# Floor, ceiling, and four enclosing walls with collision
	_tbox(_chapter_root, "Floor", Vector3(0.0, -0.15, 0.0), Vector3(sx, 0.3, sz), mat_floor, true)
	_tbox(_chapter_root, "Ceiling", Vector3(0.0, h + 0.1, 0.0), Vector3(sx, 0.2, sz), mat_ceil, true)
	_tbox(_chapter_root, "NorthWall", Vector3(0.0, h * 0.5, -sz * 0.5), Vector3(sx, h, 0.2), mat_wall, true)
	_tbox(_chapter_root, "SouthWall", Vector3(0.0, h * 0.5, sz * 0.5), Vector3(sx, h, 0.2), mat_wall, true)
	_tbox(_chapter_root, "WestWall", Vector3(-sx * 0.5, h * 0.5, 0.0), Vector3(0.2, h, sz), mat_wall, true)
	_tbox(_chapter_root, "EastWall", Vector3(sx * 0.5, h * 0.5, 0.0), Vector3(0.2, h, sz), mat_wall, true)

	# Subtle ceiling ribs & baseboards for architectural depth
	_tbox(_chapter_root, "BaseN", Vector3(0.0, 0.08, -sz * 0.5 + 0.12), Vector3(sx - 0.2, 0.16, 0.05), mat_trim, false)
	_tbox(_chapter_root, "BaseS", Vector3(0.0, 0.08, sz * 0.5 - 0.12), Vector3(sx - 0.2, 0.16, 0.05), mat_trim, false)
	_tbox(_chapter_root, "BaseW", Vector3(-sx * 0.5 + 0.12, 0.08, 0.0), Vector3(0.05, 0.16, sz - 0.2), mat_trim, false)
	_tbox(_chapter_root, "BaseE", Vector3(sx * 0.5 - 0.12, 0.08, 0.0), Vector3(0.05, 0.16, sz - 0.2), mat_trim, false)

	_build_ceiling_fixtures(sx, sz, h, mat_trim, _col(rm.get("light", [0.9, 0.9, 0.85])))
	var transparent_names: Array = ch.get("transparent", [])
	for p in ch.get("props", []):
		var pname := str(p[0])
		var pos := _vec3(p[1])
		var size := _vec3(p[2])
		var col := _col(p[3])
		if pname in ["ClockA", "ClockB"]:
			var dial := Sprite3D.new()
			dial.texture = preload("res://assets/evidence/clock_0317.png")
			dial.pixel_size = 0.55 / 512.0
			dial.position = pos + Vector3(-signf(pos.x) * 0.05, 0, 0)
			dial.rotation.y = -signf(pos.x) * PI / 2
			_chapter_root.add_child(dial)
		elif transparent_names.has(pname):
			var gmat := StandardMaterial3D.new()
			gmat.albedo_color = Color(col.r, col.g, col.b, 0.26)
			gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gmat.roughness = 0.15
			_tbox(_chapter_root, pname, pos, size, gmat, true)
		else:
			_tbox(_chapter_root, pname, pos, size, _flat_mat(col, 0.72), true)

	for cp in ch.get("cosmetic", []):
		var mi := _tbox(_chapter_root, str(cp[0]), _vec3(cp[1]), _vec3(cp[2]), _flat_mat(_col(cp[3]), 0.78), false)
		_cosmetic_nodes.append(mi)

	# 3D architectural labels / engraved signs formatted with seeded context
	for sg in ch.get("signs", []):
		var lbl := Label3D.new()
		lbl.text = str(sg[0]).format(ctx)
		lbl.position = _vec3(sg[1])
		lbl.rotation.y = deg_to_rad(float(sg[2]))
		lbl.pixel_size = 0.004
		lbl.font_size = int(clampf(float(sg[3]) * 180.0, 20.0, 96.0))
		lbl.modulate = _col(sg[4])
		lbl.outline_modulate = Color(0.02, 0.02, 0.03, 0.9)
		lbl.outline_size = 8
		lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		_chapter_root.add_child(lbl)

	# Optional NPC figure (Mara behind glass in Lap 5)
	if ch.has("npc"):
		var npc_d: Dictionary = ch["npc"]
		_spawn_silhouette(_chapter_root, str(npc_d.get("name", "NPC")), _vec3(npc_d["pos"]), Color(0.22, 0.26, 0.30))

	# Optional projection Double (Lap 6 / replay zone)
	if ch.has("double_zone"):
		_double_waypoints = ch["double_zone"]
		var start_wp: Array = _double_waypoints[0]
		_double_node = _spawn_silhouette(_chapter_root, "RECONSTRUCTION", Vector3(float(start_wp[0]), 0.0, float(start_wp[1])), Color(0.32, 0.42, 0.65), true)

	# Interactables
	for it in ch.get("interactables", []):
		var body := _make_interactable(_chapter_root, it)
		_interactables[str(it["id"])] = body
		_room_obstacles.append({"pos": _vec3(it["pos"]), "half": _vec3(it["size"]) * 0.5 + Vector3(0.35, 0.2, 0.35)})
		if str(it.get("kind", "")) == "exit":
			_exit_body = body
		if it["id"] == "mirror":
			var reflection := preload("res://scripts/world/live_mirror.gd").new()
			reflection.position.z = 0.037
			body.add_child(reflection)
			reflection.setup(Vector2(0.94, 1.34))
		elif it["id"] == "photo":
			var photo_label := body.get_node("ObjectLabel") as Label3D
			photo_label.position.x = -signf(body.position.x) * 0.30
			var print_face := Sprite3D.new()
			print_face.texture = preload("res://assets/evidence/north_corridor.jpg") if int(ch["index"]) == 2 else preload("res://assets/intro/shot_02_mara_archive.jpg")
			print_face.pixel_size = float(it["size"][2]) * 0.94 / print_face.texture.get_width()
			print_face.rotation.y = -signf(body.position.x) * PI / 2
			print_face.position.x = -signf(body.position.x) * 0.04
			body.add_child(print_face)
		elif it["id"] == "monitors":
			var cctv := LiveCctvBank.new()
			body.add_child(cctv)
			cctv.setup(Vector2(sx, sz), h, str(ctx.get("footage_order", "relay -> drawer -> seal")))
		elif it["id"] == "glass":
			var surface := body.get_meta("base_material") as StandardMaterial3D
			surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			surface.albedo_color = Color(0.40, 0.58, 0.63, 0.18)
			var symbols := Label3D.new()
			symbols.text = str(ctx.get("reflection_pattern", "")).replace(" ", "   ")
			symbols.font_size = 28
			symbols.pixel_size = 0.002
			symbols.position.z = 0.065
			body.add_child(symbols)
		if bool(it.get("ringing", false)):
			_phone_audio = AudioStreamPlayer3D.new()
			_phone_audio.name = "PhoneAudio3D"
			_phone_audio.bus = "SFX"
			_phone_audio.unit_size = 4.0
			_phone_audio.max_distance = 14.0
			body.add_child(_phone_audio)
			set_phone_ringing(true)

	# Lighting (bright enough for mobile screens while keeping atmospheric contrast)
	_main_light = OmniLight3D.new()
	_main_light.name = "ChapterMainLight"
	_main_light.position = Vector3(0.0, h - 0.35, 0.0)
	_main_light.light_color = _col(rm.get("light", [0.88, 0.86, 0.82]))
	_main_light.light_energy = float(rm.get("light_energy", 1.6)) * 1.25
	_main_light.omni_range = maxf(sx, sz) * 1.35
	_main_light.shadow_enabled = bool(SettingsManager.get_setting("shadows_enabled", false))
	_chapter_root.add_child(_main_light)

	# Secondary fill light for elongated corridors/vaults
	if sz > 10.5:
		for z_off in [-sz * 0.28, sz * 0.28]:
			var fill := OmniLight3D.new()
			fill.position = Vector3(0.0, h - 0.4, z_off)
			fill.light_color = _main_light.light_color
			fill.light_energy = 1.25
			fill.omni_range = 9.0
			_chapter_root.add_child(fill)

	_accent_light = OmniLight3D.new()
	_accent_light.name = "ChapterAccentLight"
	_accent_light.position = Vector3(sx * 0.25, h * 0.65, -sz * 0.32)
	_accent_light.light_color = _col(rm.get("accent", [0.9, 0.14, 0.12]))
	_accent_light.light_energy = 0.75
	_accent_light.omni_range = 8.0
	_chapter_root.add_child(_accent_light)

	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.024, 0.032)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.36, 0.42)
	env.ambient_light_energy = 1.15
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.03, 0.035, 0.045)
	env.fog_density = 0.014
	_world_env.environment = env
	_chapter_root.add_child(_world_env)

func _build_ceiling_fixtures(width: float, depth: float, height: float, trim: Material, tint: Color) -> void:
	var diffuser := _flat_mat(tint, 0.35)
	diffuser.emission_enabled = true
	diffuser.emission = tint
	diffuser.emission_energy_multiplier = 1.35
	var fixture_width := minf(2.2, width * 0.45)
	var count := clampi(ceili(depth / 5.0), 2, 5)
	for i in range(count):
		var z := depth * ((i + 0.5) / count - 0.5)
		_tbox(_chapter_root, "CeilingRail", Vector3(0, height - 0.14, z), Vector3(width - 0.2, 0.10, 0.12), trim, false)
		_tbox(_chapter_root, "LampHousing", Vector3(0, height - 0.21, z), Vector3(fixture_width + 0.14, 0.12, 0.44), trim, false)
		for offset: float in [-0.11, 0.11]:
			_tbox(_chapter_root, "Tube", Vector3(0, height - 0.28, z + offset), Vector3(fixture_width, 0.035, 0.065), diffuser, false)

func clear_world() -> void:
	_phone_ringing = false
	_phone_audio = null
	_beacon_node = null
	_exit_body = null
	world_task = null
	_cosmetic_nodes.clear()
	_double_node = null
	_double_waypoints.clear()
	_interactables.clear()
	if _replay_tween and _replay_tween.is_valid():
		_replay_tween.kill()
	if is_instance_valid(_chapter_root):
		_chapter_root.queue_free()
		_chapter_root = null

func setup_world_task(puzzle_id: String, variant: Dictionary, already_solved: bool, player_node: Node3D) -> WorldTaskController:
	if is_instance_valid(world_task):
		world_task.queue_free()
	world_task = WorldTaskController.new()
	world_task.setup(_chapter_root, _interactables, _room_size_vec, _room_height_val, _exit_body, puzzle_id, variant, already_solved, _playable_min_z, _room_obstacles)
	world_task.set_player(player_node)
	return world_task

## Highlights the current objective interactable with an unmissable vertical light pillar
## (emerald when Exit Door unlocks, crimson/gold for active clues/switches) and dims non-active labels.
func set_objective_target(interaction_id: String) -> void:
	if is_instance_valid(_beacon_node):
		_beacon_node.queue_free()
		_beacon_node = null
	_beacon_target_id = ""
	_beacon_target_name = ""
	_beacon_target_pos = Vector3.ZERO

	# Declutter the room: highlight ONLY the active objective label brightly, keep others subtle
	for oid in _interactables.keys():
		var ob: Node = _interactables[oid]
		if is_instance_valid(ob):
			var ol := ob.get_node_or_null("ObjectLabel") as Label3D
			if ol:
				var is_active := (str(oid) == interaction_id)
				ol.modulate = Color(1.0, 0.96, 0.80, 1.0) if is_active else Color(0.82, 0.84, 0.88, 0.36)
				ol.scale = Vector3.ONE * (1.16 if is_active else 0.88)

	if interaction_id.is_empty() or not _interactables.has(interaction_id) or not is_instance_valid(_chapter_root):
		return
	var target: StaticBody3D = _interactables[interaction_id]
	if not is_instance_valid(target):
		return
	_beacon_target_id = interaction_id
	_beacon_target_pos = target.global_position
	var lbl_node := target.get_node_or_null("ObjectLabel") as Label3D
	_beacon_target_name = lbl_node.text if lbl_node else interaction_id.to_upper()
	var is_exit := (target == _exit_body)
	var beacon_col := Color(0.22, 0.95, 0.52) if is_exit else Color(1.0, 0.28, 0.22)

	var sz: Vector3 = target.get_meta("box_size", Vector3(0.4, 0.4, 0.4))
	_beacon_node = Node3D.new()
	_beacon_node.name = "ObjectiveBeacon"
	_beacon_base_y = target.position.y + sz.y * 0.5 + 0.54
	_beacon_node.position = Vector3(target.position.x, _beacon_base_y, target.position.z)

	# Floating pointer diamond
	var diamond := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.18, 0.24, 0.18)
	diamond.mesh = pm
	diamond.rotation.x = PI
	var mat := StandardMaterial3D.new()
	mat.albedo_color = beacon_col
	mat.emission_enabled = true
	mat.emission = beacon_col
	mat.emission_energy_multiplier = 2.6
	diamond.material_override = mat
	diamond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_node.add_child(diamond)

	# Translucent vertical guiding light pillar so you spot the target instantly across the room
	var pillar := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.055
	cm.bottom_radius = 0.16
	cm.height = 1.65
	pillar.mesh = cm
	pillar.position = Vector3(0, 0.65, 0)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.albedo_color = Color(beacon_col.r, beacon_col.g, beacon_col.b, 0.16)
	pillar.material_override = pmat
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_node.add_child(pillar)

	_chapter_root.add_child(_beacon_node)

func get_objective_target_info() -> Dictionary:
	var is_ex: bool = (not _beacon_target_id.is_empty() and _interactables.get(_beacon_target_id) == _exit_body)
	return {"id": _beacon_target_id, "name": _beacon_target_name, "pos": _beacon_target_pos, "is_exit": is_ex}

func trigger_discovery_pulse(is_lie: bool = false) -> void:
	if not is_instance_valid(_accent_light):
		return
	var orig_col := _accent_light.light_color
	var orig_e := _accent_light.light_energy
	var pulse_col := Color(1.0, 0.14, 0.12) if is_lie else Color(0.95, 0.78, 0.34)
	_accent_light.light_color = pulse_col
	var tw := create_tween()
	tw.tween_property(_accent_light, "light_energy", orig_e + 1.85, 0.20)
	tw.tween_property(_accent_light, "light_energy", orig_e, 0.65)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_accent_light):
			_accent_light.light_color = orig_col
	)

func set_phone_ringing(ringing: bool) -> void:
	_phone_ringing = ringing
	_phone_ring_timer = 0.3 if ringing else 0.0
	if not ringing and is_instance_valid(_phone_audio) and _phone_audio.playing:
		_phone_audio.stop()

func apply_shadow_setting() -> void:
	if is_instance_valid(_main_light):
		_main_light.shadow_enabled = bool(SettingsManager.get_setting("shadows_enabled", false))

# ------------------------------------------------------------------ Director safe effects

func trigger_cosmetic_shift() -> void:
	for n in _cosmetic_nodes:
		if is_instance_valid(n):
			n.rotation.y += PI
	if is_instance_valid(_accent_light) and not bool(SettingsManager.get_setting("flash_safe_mode", false)):
		var base := _accent_light.light_energy
		var tw := create_tween()
		tw.tween_property(_accent_light, "light_energy", base * 2.1, 0.25)
		tw.tween_property(_accent_light, "light_energy", base, 0.65)

func trigger_npc_replay() -> void:
	if not is_instance_valid(_double_node):
		# Spawn a temporary labelled reconstruction silhouette in the corridor if none exists
		_double_node = _spawn_silhouette(_chapter_root, "RECONSTRUCTION", Vector3(0.0, 0.0, 1.5), Color(0.35, 0.45, 0.7), true)
		_double_waypoints = [[0.0, 1.5], [0.0, -4.5]]
	if _double_waypoints.size() < 2 or bool(SettingsManager.get_setting("reduce_motion", false)):
		return
	var a: Array = _double_waypoints[0]
	var b: Array = _double_waypoints[1]
	_double_node.position = Vector3(float(a[0]), 0.0, float(a[1]))
	if _replay_tween and _replay_tween.is_valid():
		_replay_tween.kill()
	_replay_tween = create_tween()
	_replay_tween.tween_property(_double_node, "position", Vector3(float(b[0]), 0.0, float(b[1])), 3.8).set_trans(Tween.TRANS_SINE)

func trigger_ambient_silence() -> void:
	AudioEngine.set_tension_level(0.02)
	if is_inside_tree():
		get_tree().create_timer(3.2, false).timeout.connect(func() -> void:
			AudioEngine.set_tension_level(0.28)
		)

# ------------------------------------------------------------------ builders

func _spawn_silhouette(parent: Node3D, label_txt: String, pos: Vector3, color: Color, translucent: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "Silhouette_" + label_txt
	root.position = pos
	parent.add_child(root)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, 0.55 if translucent else 1.0)
	if translucent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = color * 0.45
	var torso := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.24
	cap.height = 1.45
	torso.mesh = cap
	torso.position = Vector3(0.0, 0.85, 0.0)
	torso.material_override = mat
	root.add_child(torso)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.16
	head.mesh = sph
	head.position = Vector3(0.0, 1.68, 0.0)
	head.material_override = mat
	root.add_child(head)
	var tag := Label3D.new()
	tag.text = label_txt
	tag.position = Vector3(0.0, 2.02, 0.0)
	tag.pixel_size = 0.0035
	tag.font_size = 34
	tag.modulate = Color(0.92, 0.92, 0.96, 0.9)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(tag)
	return root

func _make_interactable(parent: Node3D, it: Dictionary) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "IT_" + str(it["id"])
	body.position = _vec3(it["pos"])
	body.set_meta("interaction_id", str(it["id"]))
	body.set_meta("display_name", str(it["name"]))
	body.set_meta("action_verb", str(it["verb"]))

	var mat := StandardMaterial3D.new()
	mat.albedo_color = _col(it["color"])
	mat.roughness = 0.48
	if it.has("emissive"):
		mat.emission_enabled = true
		mat.emission = _col(it["emissive"])
		mat.emission_energy_multiplier = 1.2

	var size := _vec3(it["size"])
	body.set_meta("box_size", size)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	body.set_meta("base_material", mat)
	if it["id"] == "register":
		var paper := _flat_mat(Color(0.88, 0.79, 0.60), 0.92)
		var ink := _flat_mat(Color(0.17, 0.18, 0.17), 0.85)
		for side: float in [-1.0, 1.0]:
			var page := _tbox(body, "Page", Vector3(side * 0.118, size.y / 2 + 0.008, 0), Vector3(0.226, 0.014, 0.36), paper, false)
			page.rotation.z = side * -0.035
			for line in range(5):
				_tbox(page, "Entry", Vector3(0, 0.008, -0.10 + line * 0.043), Vector3(0.16 - (line % 3) * 0.022, 0.002, 0.004), ink, false)

	# Clean floating object label so players can immediately recognize interactables in 3D space
	var name_tag := Label3D.new()
	name_tag.name = "ObjectLabel"
	name_tag.text = str(it.get("name", "")).to_upper()
	name_tag.position = Vector3(0.0, size.y * 0.5 + 0.22, 0.0)
	name_tag.pixel_size = 0.0026
	name_tag.font_size = 34
	name_tag.modulate = Color(0.95, 0.94, 0.90, 0.88)
	name_tag.outline_modulate = Color(0.02, 0.02, 0.04, 0.92)
	name_tag.outline_size = 10
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	body.add_child(name_tag)

	# Give ringing telephones a recognizable handset silhouette, crimson indicator LED, and local glow
	if bool(it.get("ringing", false)):
		var handset_mat := _flat_mat(Color(0.14, 0.15, 0.18), 0.38)
		var bar := MeshInstance3D.new()
		var bar_m := BoxMesh.new()
		bar_m.size = Vector3(size.x * 1.15, 0.06, 0.07)
		bar.mesh = bar_m
		bar.position = Vector3(0.0, size.y * 0.5 + 0.05, 0.0)
		bar.material_override = handset_mat
		body.add_child(bar)
		for side in [-1.0, 1.0]:
			var cup := MeshInstance3D.new()
			var cup_m := CylinderMesh.new()
			cup_m.top_radius = 0.045
			cup_m.bottom_radius = 0.055
			cup_m.height = 0.06
			cup.mesh = cup_m
			cup.position = Vector3(side * size.x * 0.48, size.y * 0.5 + 0.03, 0.0)
			cup.material_override = handset_mat
			body.add_child(cup)
		var led := MeshInstance3D.new()
		var led_m := SphereMesh.new()
		led_m.radius = 0.024
		led_m.height = 0.048
		led.mesh = led_m
		var led_mat := StandardMaterial3D.new()
		led_mat.albedo_color = Color(1.0, 0.22, 0.22)
		led_mat.emission_enabled = true
		led_mat.emission = Color(1.0, 0.16, 0.16)
		led_mat.emission_energy_multiplier = 2.6
		led.material_override = led_mat
		led.position = Vector3(0.0, size.y * 0.5 + 0.015, size.z * 0.38)
		body.add_child(led)
		var phone_glow := OmniLight3D.new()
		phone_glow.light_color = Color(1.0, 0.35, 0.28)
		phone_glow.light_energy = 0.85
		phone_glow.omni_range = 2.4
		phone_glow.position = Vector3(0.0, size.y + 0.25, 0.0)
		body.add_child(phone_glow)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	# Generous mobile-friendly raycast hitbox for small props & thin wall plaques
	bs.size = Vector3(maxf(size.x + 0.16, 0.42), maxf(size.y + 0.16, 0.42), maxf(size.z + 0.16, 0.42))
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)
	return body

func _tbox(parent: Node3D, label: String, pos: Vector3, size: Vector3, mat: Material, with_collision: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = label
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	if not with_collision:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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

var _tex_mat_cache: Dictionary = {}

func _textured_mat(tex_id: String, tint: Color, rough: float, uv_scale: Vector3) -> StandardMaterial3D:
	var key := "%s_%d_%d_%d_%d_%.2f_%.2f" % [tex_id, int(tint.r * 255.0), int(tint.g * 255.0), int(tint.b * 255.0), int(rough * 100.0), uv_scale.x, uv_scale.y]
	if _tex_mat_cache.has(key):
		return _tex_mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ProceduralTextures.get_texture(tex_id)
	mat.albedo_color = tint
	mat.roughness = rough
	mat.uv1_scale = uv_scale
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tex_mat_cache[key] = mat
	return mat

var _flat_mat_cache: Dictionary = {}

func _flat_mat(color: Color, rough: float) -> StandardMaterial3D:
	var key := "%d_%d_%d_%d" % [int(color.r * 255.0), int(color.g * 255.0), int(color.b * 255.0), int(rough * 100.0)]
	if _flat_mat_cache.has(key):
		return _flat_mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	_flat_mat_cache[key] = mat
	return mat

static func _vec3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

static func _col(a: Array) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2]))
