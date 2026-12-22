class_name WorldTaskController
extends Node3D
## Diegetic, 100% in-world 3D gameplay task controller (zero 2D popup quizzes,
## zero green bars!). Every Echo's core task happens physically inside the 3D room:
##   1. SWITCH_SEQUENCE : 3 physical 3D wall lever housings + glowing floor power conduits to the door
##   2. STEALTH_SABOTAGE: Rotating ceiling 3D security camera with sweeping red laser cone + 3 wall junction boxes to yank
##   3. FETCH_AND_SLOT  : 3 glowing 3D power cells/data reels scattered in the room -> physically carry & plug into 3-slot rack
##   4. LASER_BREAKERS  : Sweeping red ECHO containment beam + 3 heavy relay levers on opposite walls

signal step_progressed(done_count: int, total_count: int, message: String)
signal task_completed()
signal stealth_alert_triggered(message: String)

enum Archetype { SWITCH_SEQUENCE, STEALTH_SABOTAGE, FETCH_AND_SLOT, LASER_BREAKERS, PRESSURE_OVERRIDE }

const STEALTH_IDS := ["lap03_timeline", "lap06_pattern", "mara02_camera_cut"]
const LASER_IDS := ["lap05_power", "lap10_anchors", "mara03_wiring"]
const SWITCH_IDS := ["lap01_sequence", "lap08_release", "lap12_final_seal", "mara01_vault_seals"]
const PRESSURE_IDS := ["mara05_blast_bolt"]

var archetype: int = Archetype.SWITCH_SEQUENCE
var total_steps: int = 3
var completed_steps: int = 0
var is_done: bool = false

var _room_size := Vector2(8.0, 8.0)
var _room_height: float = 3.0
var _min_z: float = -4.0
var _exit_pos := Vector3(0.0, 1.0, -3.9)
var _exit_body: StaticBody3D = null
var _interactables_ref: Dictionary = {}
var _obstacles: Array[Dictionary] = [] # [{pos: Vector3, half: Vector3}]
var _player_ref: Node3D = null

# Switch / Breaker / Junction tracking
var _nodes: Array[Dictionary] = [] # [{id, body, lever, bulb_mat, cable_mat, done, order_idx, label}]
var _expected_order: int = 0
var _strict_order: bool = false

# Fetch & Slot tracking
var _pickups: Array[Dictionary] = [] # [{id, body, picked, label}]
var _carrying_label: String = ""
var _carrying_idx: int = -1
var _receiver_id: String = "wtask_receiver"
var _receiver_slots: Array[MeshInstance3D] = []
var _receiver_cables: Array[StandardMaterial3D] = []

# Stealth CCTV / Containment Beam tracking
var _scanner_pivot: Node3D = null
var _scanner_cone: MeshInstance3D = null
var _scanner_light: SpotLight3D = null
var _scanner_origin := Vector3.ZERO
var _scanner_sweep_time: float = 0.0
var _scanner_speed: float = 0.72
var _scanner_active: bool = false
var _alert_cooldown: float = 0.0
var _door_opened: bool = false

# Mode 5: Hydraulic Blast Valve + Live 45s Purge Countdown (Mara Echo 05 Climax)
var _valves: Array[Dictionary] = [] # [{id, body, wheel, bulb_mat, cable_mat, done, label}]
var _purge_timer: float = 0.0
var _purge_active: bool = false
var _purge_hud_accum: float = 0.0
const PURGE_DURATION_SEC := 45.0

func setup(p_parent: Node3D, p_interactables: Dictionary, p_room_size: Vector2, p_height: float,
		p_exit_body: StaticBody3D, p_puzzle_id: String, p_variant: Dictionary, already_solved: bool = false,
		p_min_z: float = -99.0, p_obstacles: Array = []) -> void:
	name = "WorldTaskController"
	_room_size = p_room_size
	_room_height = p_height
	_min_z = maxf(-p_room_size.y * 0.5 + 0.14, p_min_z)
	_exit_body = p_exit_body
	_interactables_ref = p_interactables
	_obstacles.clear()
	for ob in p_obstacles:
		if typeof(ob) == TYPE_DICTIONARY:
			_obstacles.append(ob)
	if is_instance_valid(_exit_body):
		_exit_pos = _exit_body.position
	p_parent.add_child(self)

	if p_puzzle_id in PRESSURE_IDS:
		archetype = Archetype.PRESSURE_OVERRIDE
	elif p_puzzle_id in STEALTH_IDS:
		archetype = Archetype.STEALTH_SABOTAGE
	elif p_puzzle_id in LASER_IDS:
		archetype = Archetype.LASER_BREAKERS
	elif p_puzzle_id in SWITCH_IDS:
		archetype = Archetype.SWITCH_SEQUENCE
	else:
		archetype = Archetype.FETCH_AND_SLOT

	var labels := _extract_labels(p_variant)
	match archetype:
		Archetype.PRESSURE_OVERRIDE:
			_spawn_hydraulic_valves(["NORTH PRESSURE VALVE", "WEST CRYOGENIC VALVE", "EAST HYDRAULIC VALVE"])
		Archetype.SWITCH_SEQUENCE:
			_strict_order = true
			_spawn_wall_switches(labels, false)
		Archetype.STEALTH_SABOTAGE:
			_strict_order = false
			_spawn_wall_switches(["CAM JUNCTION A", "CAM JUNCTION B", "MASTER RELAY"], true)
			_spawn_cctv_scanner(false)
		Archetype.LASER_BREAKERS:
			_strict_order = false
			_spawn_wall_switches(labels, true)
			_spawn_cctv_scanner(true)
		Archetype.FETCH_AND_SLOT:
			_spawn_fetch_and_slot(labels)

	if already_solved:
		is_done = true
		completed_steps = total_steps
		_disable_scanner()
		open_exit_door(true)

func set_player(p: Node3D) -> void:
	_player_ref = p

func _extract_labels(v: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var by_id: Dictionary = {}
	for it in v.get("items", []):
		by_id[str(it["id"])] = str(it["label"])
	var ans: Variant = v.get("answer", [])
	if typeof(ans) == TYPE_ARRAY and not (ans as Array).is_empty():
		for a in ans:
			var s := str(by_id.get(str(a), str(a)))
			if s.length() > 26:
				s = s.left(24) + ".."
			out.append(s)
	if out.size() < 3:
		for it in v.get("items", []):
			if out.size() >= 3:
				break
			var s := str(it.get("label", "UNIT"))
			if s.length() > 26:
				s = s.left(24) + ".."
			if not out.has(s):
				out.append(s)
	while out.size() < 3:
		out.append("RELAY #%d" % (out.size() + 1))
	out.resize(3)
	return out

func _clearance_score(p: Vector3, chosen: Array[Vector3]) -> float:
	var best := 99.0
	for ob in _obstacles:
		var opos: Vector3 = ob.get("pos", Vector3.ZERO)
		var ohalf: Vector3 = ob.get("half", Vector3(0.4, 0.5, 0.4))
		# Signed box distance in XZ (ignoring high ceiling props above 2.3m)
		if opos.y - ohalf.y > 2.25:
			continue
		var dx := maxf(0.0, absf(p.x - opos.x) - ohalf.x)
		var dz := maxf(0.0, absf(p.z - opos.z) - ohalf.z)
		var d := Vector2(dx, dz).length()
		if d < best:
			best = d
	for cp in chosen:
		var cd := Vector2(p.x - cp.x, p.z - cp.z).length()
		if cd < 1.8:
			best = minf(best, cd - 1.8)
	return best

func _pick_clear_wall_spots(count: int, y_height: float = 1.35) -> Array[Dictionary]:
	var hx := _room_size.x * 0.5 - 0.15
	var hz := _room_size.y * 0.5 - 0.15
	var has_partition := (_min_z > -hz + 0.6)
	var z_top := _min_z + 0.65
	var z_bot := hz - 0.65
	var cands: Array[Dictionary] = [
		{"pos": Vector3(-hx, y_height, lerpf(z_top, z_bot, 0.20)), "yaw": PI * 0.5},
		{"pos": Vector3(-hx, y_height, lerpf(z_top, z_bot, 0.50)), "yaw": PI * 0.5},
		{"pos": Vector3(-hx, y_height, lerpf(z_top, z_bot, 0.80)), "yaw": PI * 0.5},
		{"pos": Vector3(hx, y_height, lerpf(z_top, z_bot, 0.20)), "yaw": -PI * 0.5},
		{"pos": Vector3(hx, y_height, lerpf(z_top, z_bot, 0.50)), "yaw": -PI * 0.5},
		{"pos": Vector3(hx, y_height, lerpf(z_top, z_bot, 0.80)), "yaw": -PI * 0.5},
		{"pos": Vector3(-hx * 0.55, y_height, hz), "yaw": PI},
		{"pos": Vector3(hx * 0.55, y_height, hz), "yaw": PI},
		{"pos": Vector3(0.0, y_height, hz), "yaw": PI}
	]
	if not has_partition:
		cands.append({"pos": Vector3(-hx * 0.55, y_height, -hz), "yaw": 0.0})
		cands.append({"pos": Vector3(hx * 0.55, y_height, -hz), "yaw": 0.0})

	var picked: Array[Dictionary] = []
	var chosen_pos: Array[Vector3] = []
	for _k in range(count):
		var best_idx := 0
		var best_score := -999.0
		for i in range(cands.size()):
			var sc := _clearance_score(cands[i]["pos"], chosen_pos)
			if sc > best_score:
				best_score = sc
				best_idx = i
		picked.append(cands[best_idx])
		chosen_pos.append(cands[best_idx]["pos"])
		cands.remove_at(best_idx)
	return picked

func _pick_clear_floor_spots(count: int) -> Array[Vector3]:
	var hx := _room_size.x * 0.5 - 0.95
	var hz := _room_size.y * 0.5 - 0.95
	var z_top := maxf(-hz, _min_z + 0.75)
	var cands: Array[Vector3] = [
		Vector3(-hx * 0.72, 0.72, lerpf(z_top, hz, 0.25)),
		Vector3(hx * 0.72, 0.72, lerpf(z_top, hz, 0.25)),
		Vector3(-hx * 0.72, 0.72, lerpf(z_top, hz, 0.75)),
		Vector3(hx * 0.72, 0.72, lerpf(z_top, hz, 0.75)),
		Vector3(0.0, 0.72, lerpf(z_top, hz, 0.55)),
		Vector3(-hx * 0.35, 0.72, lerpf(z_top, hz, 0.85)),
		Vector3(hx * 0.35, 0.72, lerpf(z_top, hz, 0.85))
	]
	var picked: Array[Vector3] = []
	for _k in range(count):
		var best_idx := 0
		var best_score := -999.0
		for i in range(cands.size()):
			var sc := _clearance_score(cands[i], picked)
			if sc > best_score:
				best_score = sc
				best_idx = i
		picked.append(cands[best_idx])
		cands.remove_at(best_idx)
	return picked

# ==============================================================================
# 1 & 2 & 4: PHYSICAL 3D WALL BREAKER LEVERS + GLOWING FLOOR CONDUITS
# ==============================================================================
func _spawn_wall_switches(labels: Array[String], is_sabotage: bool) -> void:
	var placements := _pick_clear_wall_spots(3, 1.35)
	total_steps = 3
	for i in range(3):
		var pl: Dictionary = placements[i]
		var wid := "wtask_sw_%d" % i
		var pos: Vector3 = pl["pos"]
		var yaw: float = float(pl["yaw"])
		var verb := "CUT CABLE (%d/3)" % (i + 1) if is_sabotage else "PULL LEVER: %s" % labels[i].left(18)
		var tag := labels[i] if not _strict_order else "[%d] %s" % [i + 1, labels[i]]

		var body := _make_world_body(wid, tag, verb, pos, Vector3(0.46, 0.62, 0.20), yaw)
		# Metallic breaker box
		var housing_mat := _mat(Color(0.16, 0.18, 0.21), 0.55, 0.35)
		_add_box(body, Vector3(0.42, 0.56, 0.14), Vector3.ZERO, housing_mat)
		# Dark recessed track
		_add_box(body, Vector3(0.10, 0.30, 0.04), Vector3(0, -0.04, 0.07), _mat(Color(0.05, 0.05, 0.06), 0.9))

		# Physical animated lever handle (rotates down when pulled!)
		var lever := Node3D.new()
		lever.position = Vector3(0, -0.02, 0.08)
		lever.rotation.x = deg_to_rad(-38.0) # UP = unpulled
		body.add_child(lever)
		_add_box(lever, Vector3(0.04, 0.22, 0.04), Vector3(0, 0.10, 0.04), _mat(Color(0.55, 0.58, 0.62), 0.3, 0.7))
		var grip_col := Color(0.86, 0.22, 0.16) if is_sabotage else Color(0.88, 0.64, 0.18)
		_add_box(lever, Vector3(0.16, 0.05, 0.055), Vector3(0, 0.21, 0.04), _mat(grip_col, 0.45))

		# Glowing LED indicator bulb (RED -> EMERALD GREEN when activated!)
		var bulb_mat := _mat(Color(0.95, 0.18, 0.14), 0.2, 0.0, Color(0.95, 0.16, 0.12) * 1.6)
		var bulb := MeshInstance3D.new()
		var bs := SphereMesh.new()
		bs.radius = 0.042
		bs.height = 0.084
		bulb.mesh = bs
		bulb.position = Vector3(0, 0.19, 0.085)
		bulb.material_override = bulb_mat
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(bulb)

		# Physical glowing floor power cable running from beneath this switch straight toward the Exit Door!
		var cable_mat := _mat(Color(0.55, 0.10, 0.10), 0.4, 0.1, Color(0.42, 0.06, 0.06))
		var floor_start := Vector3(pos.x * 0.94, 0.03, pos.z)
		var floor_end := Vector3(_exit_pos.x + (i - 1) * 0.26, 0.03, _exit_pos.z + 0.18)
		_spawn_floor_cable(floor_start, floor_end, cable_mat)

		_nodes.append({
			"id": wid,
			"body": body,
			"lever": lever,
			"bulb_mat": bulb_mat,
			"cable_mat": cable_mat,
			"done": false,
			"order_idx": i,
			"label": labels[i]
		})

# ==============================================================================
# 3: PHYSICAL 3D FETCH & SLOT (PICK UP GLOWING POWER CELLS -> INSERT AT RACK)
# ==============================================================================
func _spawn_fetch_and_slot(labels: Array[String]) -> void:
	var hx := _room_size.x * 0.5
	var hz := _room_size.y * 0.5
	total_steps = 3

	# 3-Slot Receiver Rack mounted cleanly on the clearest open wall spot
	var rack_spot := _pick_clear_wall_spots(1, 1.05)[0]
	var rack_pos: Vector3 = rack_spot["pos"]
	var rack_yaw: float = float(rack_spot["yaw"])
	var rack_body := _make_world_body(_receiver_id, "POWER RECEIVER RACK (0/3)", "INSERT POWER CELL", rack_pos, Vector3(0.95, 0.72, 0.42), rack_yaw)
	_obstacles.append({"pos": rack_pos, "half": Vector3(0.65, 0.5, 0.65)})
	_add_box(rack_body, Vector3(0.92, 0.68, 0.36), Vector3.ZERO, _mat(Color(0.15, 0.17, 0.20), 0.5, 0.4))

	_receiver_slots.clear()
	_receiver_cables.clear()
	for i in range(3):
		var sx := (i - 1) * 0.26
		# Recessed glowing socket ring
		_add_box(rack_body, Vector3(0.18, 0.38, 0.06), Vector3(sx, 0.04, 0.18), _mat(Color(0.05, 0.06, 0.08), 0.8))
		# Slotted glowing energy cylinder (hidden until player physically plugs it in!)
		var cell := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.055
		cm.bottom_radius = 0.055
		cm.height = 0.30
		cell.mesh = cm
		cell.position = Vector3(sx, 0.04, 0.20)
		cell.material_override = _mat(Color(0.24, 0.92, 0.56), 0.2, 0.1, Color(0.18, 0.85, 0.48) * 1.5)
		cell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cell.visible = false
		rack_body.add_child(cell)
		_receiver_slots.append(cell)

		var cmat := _mat(Color(0.50, 0.10, 0.10), 0.4, 0.1, Color(0.38, 0.06, 0.06))
		_spawn_floor_cable(Vector3(rack_pos.x + sx, 0.03, rack_pos.z + 0.12), Vector3(_exit_pos.x + sx, 0.03, _exit_pos.z + 0.18), cmat)
		_receiver_cables.append(cmat)

	# 3 Physical Glowing Pick-Up Cells/Reels placed in wide-open collision-free floor spots
	var spots := _pick_clear_floor_spots(3)
	_pickups.clear()
	for i in range(3):
		var pid := "wtask_cell_%d" % i
		var ppos: Vector3 = spots[i]
		# Small crate stand so the cell sits clearly at waist height
		_add_box(self, Vector3(0.42, 0.66, 0.42), Vector3(ppos.x, 0.33, ppos.z), _mat(Color(0.17, 0.16, 0.15), 0.85))
		var pbody := _make_world_body(pid, "CELL %d: %s" % [i + 1, labels[i].left(16)], "PICK UP POWER CELL", Vector3(ppos.x, 0.84, ppos.z), Vector3(0.36, 0.42, 0.36), 0.0)
		var cyl := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.075
		cm.bottom_radius = 0.075
		cm.height = 0.32
		cyl.mesh = cm
		cyl.material_override = _mat(Color(0.95, 0.74, 0.24), 0.25, 0.2, Color(0.95, 0.68, 0.18) * 1.45)
		cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pbody.add_child(cyl)
		_pickups.append({"id": pid, "body": pbody, "picked": false, "label": labels[i]})

# ==============================================================================
# 5: HYDRAULIC BLAST VALVES + LIVE 45s CRYOGENIC PURGE COUNTDOWN (MARA ECHO 05)
# ==============================================================================
func _spawn_hydraulic_valves(labels: Array[String]) -> void:
	var hx := _room_size.x * 0.5 - 0.16
	var hz := _room_size.y * 0.5 - 0.16
	total_steps = 3
	_valves.clear()

	# Central heavy hydraulic manifold column pulsing amber/red
	var col_mat := _mat(Color(0.18, 0.20, 0.23), 0.5, 0.45)
	_add_box(self, Vector3(0.46, 1.35, 0.46), Vector3(0.0, 0.675, 0.4), col_mat)
	var dome := MeshInstance3D.new()
	var ds := SphereMesh.new()
	ds.radius = 0.14
	ds.height = 0.28
	dome.mesh = ds
	dome.position = Vector3(0.0, 1.42, 0.4)
	dome.material_override = _mat(Color(0.98, 0.24, 0.14), 0.2, 0.1, Color(0.98, 0.20, 0.10) * 1.8)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)

	var placements := _pick_clear_wall_spots(3, 1.28)
	for i in range(3):
		var pl: Dictionary = placements[i]
		var vid := "wtask_valve_%d" % i
		var pos: Vector3 = pl["pos"]
		var yaw: float = float(pl["yaw"])
		var body := _make_world_body(vid, labels[i], "CRANK BLAST VALVE (%d/3)" % (i + 1), pos, Vector3(0.62, 0.62, 0.26), yaw)

		# Steel pipe manifold plate
		_add_box(body, Vector3(0.48, 0.48, 0.10), Vector3.ZERO, _mat(Color(0.16, 0.18, 0.22), 0.5, 0.5))
		# 3D Red/Steel Spinning Valve Wheel (TorusMesh + 2 cross spokes!)
		var wheel := Node3D.new()
		wheel.position = Vector3(0.0, 0.0, 0.14)
		body.add_child(wheel)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.14
		tm.outer_radius = 0.22
		tm.rings = 14
		tm.ring_segments = 10
		ring.mesh = tm
		ring.rotation.x = PI * 0.5
		ring.material_override = _mat(Color(0.84, 0.20, 0.16), 0.38, 0.45)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wheel.add_child(ring)
		_add_box(wheel, Vector3(0.36, 0.045, 0.045), Vector3.ZERO, _mat(Color(0.65, 0.68, 0.72), 0.3, 0.7))
		_add_box(wheel, Vector3(0.045, 0.36, 0.045), Vector3.ZERO, _mat(Color(0.65, 0.68, 0.72), 0.3, 0.7))

		var bulb_mat := _mat(Color(0.98, 0.22, 0.14), 0.2, 0.0, Color(0.98, 0.20, 0.12) * 1.7)
		var bulb := MeshInstance3D.new()
		var bs := SphereMesh.new()
		bs.radius = 0.044
		bs.height = 0.088
		bulb.mesh = bs
		bulb.position = Vector3(0.0, 0.28, 0.09)
		bulb.material_override = bulb_mat
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(bulb)

		var cable_mat := _mat(Color(0.70, 0.14, 0.10), 0.35, 0.15, Color(0.52, 0.08, 0.06))
		_spawn_floor_cable(Vector3(pos.x * 0.92, 0.03, pos.z * 0.92), Vector3(_exit_pos.x + (i - 1) * 0.28, 0.03, _exit_pos.z + 0.18), cable_mat)

		_valves.append({
			"id": vid, "body": body, "wheel": wheel, "bulb_mat": bulb_mat, "cable_mat": cable_mat,
			"done": false, "label": labels[i]
		})

# ==============================================================================
# LIVE SWEEPING 3D SECURITY CAMERA / ECHO LASER SCANNER CONE
# ==============================================================================
func _spawn_cctv_scanner(is_laser: bool) -> void:
	_scanner_active = true
	_scanner_origin = Vector3(0.0, _room_height - 0.32, maxf(_min_z + 0.45, -_room_size.y * 0.32))
	_scanner_pivot = Node3D.new()
	_scanner_pivot.position = _scanner_origin
	add_child(_scanner_pivot)

	# Ceiling mount & camera body
	_add_box(_scanner_pivot, Vector3(0.24, 0.18, 0.36), Vector3(0, 0, 0.12), _mat(Color(0.12, 0.13, 0.16), 0.5, 0.4))
	var lens := MeshInstance3D.new()
	var ls := SphereMesh.new()
	ls.radius = 0.055
	ls.height = 0.11
	lens.mesh = ls
	lens.position = Vector3(0, -0.02, 0.31)
	lens.material_override = _mat(Color(1.0, 0.15, 0.12), 0.1, 0.0, Color(1.0, 0.12, 0.10) * 2.2)
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scanner_pivot.add_child(lens)

	# Visible translucent crimson volumetric scanner cone!
	var cone_len := minf(6.2, _room_size.y * 0.72)
	_scanner_cone = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.07
	cm.bottom_radius = 1.15 if not is_laser else 0.85
	cm.height = cone_len
	cm.radial_segments = 18
	_scanner_cone.mesh = cm
	# Orient cylinder along +Z downward toward floor
	_scanner_cone.rotation.x = deg_to_rad(-64.0)
	_scanner_cone.position = Vector3(0, -cone_len * 0.22, cone_len * 0.45)
	var cone_mat := StandardMaterial3D.new()
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cone_mat.albedo_color = Color(0.98, 0.12, 0.10, 0.16)
	_scanner_cone.material_override = cone_mat
	_scanner_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scanner_pivot.add_child(_scanner_cone)

func _disable_scanner() -> void:
	_scanner_active = false
	if is_instance_valid(_scanner_cone):
		_scanner_cone.visible = false

func _process(delta: float) -> void:
	# Gentle hover spin on uncollected power cells
	for pk in _pickups:
		if not bool(pk["picked"]) and is_instance_valid(pk["body"]):
			(pk["body"] as Node3D).rotation.y += delta * 1.4

	if _alert_cooldown > 0.0:
		_alert_cooldown = maxf(0.0, _alert_cooldown - delta)

	# Live 45-second Hydraulic Purge Countdown (Mara Echo 05 Climax!)
	if _purge_active and not is_done:
		_purge_timer -= delta
		_purge_hud_accum += delta
		if _purge_timer <= 0.0:
			# Reset valves safely with dramatic hiss so player can retry immediately!
			_purge_active = false
			completed_steps = 0
			AudioEngine.play_sfx("glitch_hit", -2.0)
			SettingsManager.trigger_haptic(55)
			for v in _valves:
				v["done"] = false
				(v["bulb_mat"] as StandardMaterial3D).albedo_color = Color(0.98, 0.22, 0.14)
				(v["bulb_mat"] as StandardMaterial3D).emission = Color(0.98, 0.20, 0.12) * 1.7
				(v["cable_mat"] as StandardMaterial3D).albedo_color = Color(0.70, 0.14, 0.10)
				(v["cable_mat"] as StandardMaterial3D).emission = Color(0.52, 0.08, 0.06)
				(v["body"] as StaticBody3D).set_meta("action_verb", "CRANK BLAST VALVE")
			step_progressed.emit(0, total_steps, "⚠ PRESSURE RE-SEALED! Crank all 3 Hydraulic Valves within 45s to override the blast bolt!")
		elif _purge_hud_accum >= 1.0:
			_purge_hud_accum = 0.0
			step_progressed.emit(completed_steps, total_steps, "⏱ BLAST PURGE: %ds LEFT — Crank remaining Hydraulic Valves (%d/3)!" % [ceili(_purge_timer), completed_steps])

	# Sweep the live 3D security scanner cone and check if player steps inside the red beam!
	if _scanner_active and is_instance_valid(_scanner_pivot):
		_scanner_sweep_time += delta * _scanner_speed
		var sweep_yaw := sin(_scanner_sweep_time) * deg_to_rad(56.0)
		_scanner_pivot.rotation.y = sweep_yaw

		if is_instance_valid(_player_ref) and _alert_cooldown <= 0.0:
			var to_p: Vector3 = _player_ref.global_position - _scanner_pivot.global_position
			var horiz := Vector2(to_p.x, to_p.z)
			var dist := horiz.length()
			if dist > 0.6 and dist < 5.6:
				var beam_dir := Vector2(sin(sweep_yaw), cos(sweep_yaw)).normalized()
				var dot_val := horiz.normalized().dot(beam_dir)
				if dot_val > 0.945: # Inside the red scanner cone!
					_alert_cooldown = 2.6
					AudioEngine.play_sfx("glitch_hit", -2.0)
					SettingsManager.trigger_haptic(55)
					stealth_alert_triggered.emit("⚠ CAUGHT IN ECHO SCANNER BEAM! Duck aside and cut the 3 wall junction boxes!")

# ==============================================================================
# IN-WORLD INTERACTION HANDLER (ZERO POPUP MENUS!)
# ==============================================================================
func handle_interaction(interaction_id: String) -> bool:
	if is_done:
		return false

	# Case A: Wall Switches / Breakers / Junction Boxes
	for n in _nodes:
		if str(n["id"]) == interaction_id:
			if bool(n["done"]):
				step_progressed.emit(completed_steps, total_steps, "Already powered on.")
				return true
			if _strict_order and int(n["order_idx"]) != _expected_order:
				AudioEngine.play_sfx("glitch_hit", -3.0)
				SettingsManager.trigger_haptic(40)
				var want_lbl := str(_nodes[_expected_order]["label"])
				step_progressed.emit(completed_steps, total_steps, "✕ Wrong order! Follow the red beacon to [%d] %s first." % [_expected_order + 1, want_lbl])
				return true
			# Physically flip the 3D lever down, turn LED green, energize floor cable!
			n["done"] = true
			completed_steps += 1
			_expected_order += 1
			AudioEngine.play_sfx("ui_click", -1.0)
			SettingsManager.trigger_haptic(28)
			var lever: Node3D = n["lever"]
			if is_instance_valid(lever):
				var tw := create_tween()
				tw.tween_property(lever, "rotation:x", deg_to_rad(38.0), 0.22)
			var bmat: StandardMaterial3D = n["bulb_mat"]
			bmat.albedo_color = Color(0.22, 0.95, 0.48)
			bmat.emission = Color(0.18, 0.90, 0.42) * 1.8
			var cmat: StandardMaterial3D = n["cable_mat"]
			cmat.albedo_color = Color(0.20, 0.88, 0.48)
			cmat.emission = Color(0.16, 0.78, 0.42) * 1.2
			var verb_lbl := (n["body"] as StaticBody3D)
			verb_lbl.set_meta("action_verb", "ACTIVE ✓")
			if completed_steps >= total_steps:
				_finish_task()
			else:
				step_progressed.emit(completed_steps, total_steps, "⚡ ENGAGED (%d/%d) — %s powered! Follow the beacon to the next switch." % [completed_steps, total_steps, str(n["label"])])
			return true

	# Case B: Pick up a physical 3D Power Cell
	for i in range(_pickups.size()):
		var pk := _pickups[i]
		if str(pk["id"]) == interaction_id:
			if bool(pk["picked"]):
				return true
			if _carrying_idx != -1:
				AudioEngine.play_sfx("door_locked", -4.0)
				step_progressed.emit(completed_steps, total_steps, "Hands full! Plug your carried Power Cell into the Receiver Rack first.")
				return true
			pk["picked"] = true
			_carrying_idx = i
			_carrying_label = str(pk["label"])
			var pbody: StaticBody3D = pk["body"]
			pbody.visible = false
			pbody.collision_layer = 0
			AudioEngine.play_sfx("ui_click", -2.0)
			SettingsManager.trigger_haptic(24)
			step_progressed.emit(completed_steps, total_steps, "HOLDING POWER CELL (%s) — Carry it to the Receiver Rack beside the exit door!" % _carrying_label)
			return true

	# Case C: Plug carried cell into the 3D Receiver Rack
	if interaction_id == _receiver_id:
		if _carrying_idx == -1:
			AudioEngine.play_sfx("door_locked", -4.0)
			step_progressed.emit(completed_steps, total_steps, "Slot empty! Follow the red beacon to pick up a glowing Power Cell first.")
			return true
		var slot_idx := completed_steps
		completed_steps += 1
		_carrying_idx = -1
		_carrying_label = ""
		AudioEngine.play_sfx("vote_chime", -3.0)
		SettingsManager.trigger_haptic(30)
		if slot_idx < _receiver_slots.size():
			_receiver_slots[slot_idx].visible = true
		if slot_idx < _receiver_cables.size():
			_receiver_cables[slot_idx].albedo_color = Color(0.20, 0.90, 0.50)
			_receiver_cables[slot_idx].emission = Color(0.16, 0.80, 0.44) * 1.3
		if _interactables_ref.has(_receiver_id):
			var rb: StaticBody3D = _interactables_ref[_receiver_id]
			var ol := rb.get_node_or_null("ObjectLabel") as Label3D
			if ol:
				ol.text = "POWER RECEIVER RACK (%d/3)" % completed_steps
		if completed_steps >= total_steps:
			_finish_task()
		else:
			step_progressed.emit(completed_steps, total_steps, "⚡ CELL %d/3 LOCKED IN! Grab the next glowing cell." % completed_steps)
		return true

	# Case D: Crank Hydraulic Blast Valve Wheels (Mara Echo 05 — 45s countdown!)
	for v in _valves:
		if str(v["id"]) == interaction_id:
			if bool(v["done"]):
				step_progressed.emit(completed_steps, total_steps, "Valve already vented!")
				return true
			if not _purge_active:
				_purge_active = true
				_purge_timer = PURGE_DURATION_SEC
				_purge_hud_accum = 0.0
			v["done"] = true
			completed_steps += 1
			AudioEngine.play_sfx("door_creak", -2.0)
			SettingsManager.trigger_haptic(34)
			var wheel: Node3D = v["wheel"]
			if is_instance_valid(wheel):
				var tw := create_tween()
				tw.tween_property(wheel, "rotation:z", wheel.rotation.z + TAU, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			var bmat: StandardMaterial3D = v["bulb_mat"]
			bmat.albedo_color = Color(0.28, 0.88, 0.98)
			bmat.emission = Color(0.20, 0.82, 0.96) * 1.9
			var cmat: StandardMaterial3D = v["cable_mat"]
			cmat.albedo_color = Color(0.26, 0.86, 0.96)
			cmat.emission = Color(0.18, 0.76, 0.92) * 1.4
			(v["body"] as StaticBody3D).set_meta("action_verb", "VENTED ✓")
			if completed_steps >= total_steps:
				_purge_active = false
				_finish_task()
			else:
				step_progressed.emit(completed_steps, total_steps, "💨 VALVE %d/3 VENTED! (%ds left — sprint to the next hydraulic wheel!)" % [completed_steps, ceili(_purge_timer)])
			return true

	return false

func _finish_task() -> void:
	is_done = true
	_disable_scanner()
	task_completed.emit()

func open_exit_door(immediate: bool = false) -> void:
	if _door_opened or not is_instance_valid(_exit_body):
		return
	_door_opened = true
	# Physically slide the heavy 3D exit door sideways & add warm escape glow behind it!
	var open_pos := _exit_body.position + Vector3(0.92, 0.0, 0.0)
	if immediate:
		_exit_body.position = open_pos
	else:
		AudioEngine.play_sfx("door_creak", -1.0)
		var tw := create_tween()
		tw.tween_property(_exit_body, "position", open_pos, 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var glow := OmniLight3D.new()
	glow.position = _exit_pos + Vector3(0.0, 0.3, 0.35)
	glow.light_color = Color(0.32, 0.92, 0.56)
	glow.light_energy = 1.6
	glow.omni_range = 4.5
	add_child(glow)

func get_next_target_id() -> String:
	if is_done:
		return ""
	if archetype == Archetype.PRESSURE_OVERRIDE:
		for v in _valves:
			if not bool(v["done"]):
				return str(v["id"])
		return ""
	if archetype == Archetype.FETCH_AND_SLOT:
		if _carrying_idx != -1:
			return _receiver_id
		for pk in _pickups:
			if not bool(pk["picked"]):
				return str(pk["id"])
		return _receiver_id
	for n in _nodes:
		if not bool(n["done"]):
			return str(n["id"])
	return ""

func get_simple_objective() -> String:
	if is_done:
		return "DOOR OPEN! Follow the green light to escape."
	match archetype:
		Archetype.PRESSURE_OVERRIDE:
			return "Crank the 3 spinning Wall Valves in 45s (%d/3 done)." % completed_steps
		Archetype.STEALTH_SABOTAGE:
			return "Dodge the red CCTV beam and cut 3 Wall Camera Boxes (%d/3 done)." % completed_steps
		Archetype.LASER_BREAKERS:
			return "Avoid the red laser and flip 3 Wall Breakers (%d/3 done)." % completed_steps
		Archetype.FETCH_AND_SLOT:
			if _carrying_idx != -1:
				return "Carry your glowing Power Cell to the Receiver Rack (%d/3 done)." % completed_steps
			return "Pick up glowing Power Cells and plug into the Receiver Rack (%d/3 done)." % completed_steps
		_:
			return "Pull the 3 glowing Wall Levers in order (%d/3 done)." % completed_steps

func get_guidance_hint() -> String:
	if is_done:
		return "Door is physically open! Walk through the exit."
	match archetype:
		Archetype.PRESSURE_OVERRIDE:
			return "Crank all 3 spinning Hydraulic Blast Valves within 45 seconds (%d/3)!" % completed_steps
		Archetype.STEALTH_SABOTAGE:
			return "Dodge the red CCTV scanner cone and yank all 3 wall junction boxes (%d/3)." % completed_steps
		Archetype.LASER_BREAKERS:
			return "Avoid the sweeping ECHO laser and pull all 3 wall relay levers (%d/3)." % completed_steps
		Archetype.FETCH_AND_SLOT:
			if _carrying_idx != -1:
				return "Carrying Power Cell — carry it to the Receiver Rack beside the exit door!"
			return "Pick up the glowing 3D Power Cells and plug them into the Receiver Rack (%d/3)." % completed_steps
		_:
			return "Pull the 3 physical wall levers in order (%d/3) to energize the floor cables." % completed_steps

# ==============================================================================
# 3D BUILD HELPERS
# ==============================================================================
func _make_world_body(id: String, label_text: String, verb: String, pos: Vector3, sz: Vector3, yaw: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "WTask_" + id
	body.position = pos
	body.rotation.y = yaw
	body.collision_layer = 1
	body.set_meta("interaction_id", id)
	body.set_meta("action_verb", verb)
	body.set_meta("box_size", sz)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	col.shape = sh
	body.add_child(col)
	add_child(body)

	var lbl := Label3D.new()
	lbl.name = "ObjectLabel"
	lbl.text = label_text.to_upper()
	lbl.position = Vector3(0.0, sz.y * 0.5 + 0.24, 0.16)
	lbl.pixel_size = 0.0028
	lbl.font_size = 34
	lbl.modulate = Color(0.98, 0.92, 0.78, 0.96)
	lbl.outline_modulate = Color(0.02, 0.02, 0.04, 0.95)
	lbl.outline_size = 10
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	body.add_child(lbl)

	_interactables_ref[id] = body
	return body

func _spawn_floor_cable(p1: Vector3, p2: Vector3, mat: StandardMaterial3D) -> void:
	var diff := p2 - p1
	var length := diff.length()
	if length < 0.05:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.045, 0.025, length)
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.look_at_from_position((p1 + p2) * 0.5, p2, Vector3.UP)

static func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _mat(col: Color, rough: float, metal: float = 0.0, emit: Color = Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit != Color.BLACK:
		m.emission_enabled = true
		m.emission = emit
	return m
