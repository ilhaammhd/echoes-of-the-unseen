class_name MpWorldTasks
extends Node3D
## Synchronized 3D in-world co-op & sabotage stations for Local Wi-Fi Multiplayer
## ("The Trust Experiment" in Room 404). Pure presentation + 3D interactables;
## all state changes are validated authoritatively on the host in MultiplayerSession.
##
## Stations (placed in open Room 404 wall space with zero furniture collision):
##   - mp_breaker : West-South wall mechanical lever + glowing floor conduit
##   - mp_valve   : East-South wall spinning hydraulic wheel + glowing floor conduit
##   - mp_core    : South wall glowing witness energy core + glowing floor conduit
##   - mp_bell    : North-West crimson Emergency Meeting button pedestal

const STATION_IDS: Array[String] = ["mp_breaker", "mp_valve", "mp_core"]
const BELL_ID := "mp_bell"

var _stations: Dictionary = {} # station_id -> {body, anim_node, kind, bulb_mat, cable_mat, active}
var _interactables_ref: Dictionary = {}

func setup(parent: Node3D, interactables: Dictionary) -> void:
	name = "MpWorldTasks"
	_interactables_ref = interactables
	parent.add_child(self)
	_build_breaker(Vector3(-4.78, 1.35, 3.0), PI * 0.5)
	_build_valve(Vector3(4.78, 1.35, 3.0), -PI * 0.5)
	_build_core(Vector3(0.0, 1.35, 4.78), PI)
	_build_emergency_bell(Vector3(-2.6, 0.95, -4.35))

func reset_all() -> void:
	for sid in STATION_IDS:
		apply_station_state(sid, false, true)

func is_station_active(sid: String) -> bool:
	return _stations.has(sid) and bool(_stations[sid]["active"])

func restored_count() -> int:
	var c := 0
	for sid in STATION_IDS:
		if is_station_active(sid):
			c += 1
	return c

func apply_station_state(sid: String, active: bool, immediate: bool = false) -> void:
	if not _stations.has(sid):
		return
	var st: Dictionary = _stations[sid]
	st["active"] = active
	var bmat: StandardMaterial3D = st["bulb_mat"]
	var cmat: StandardMaterial3D = st["cable_mat"]
	var body: StaticBody3D = st["body"]

	if active:
		bmat.albedo_color = Color(0.22, 0.94, 0.54)
		bmat.emission = Color(0.18, 0.88, 0.48) * 1.8
		cmat.albedo_color = Color(0.22, 0.90, 0.52)
		cmat.emission = Color(0.16, 0.80, 0.44) * 1.3
		body.set_meta("action_verb", "STATION ONLINE ✓")
	else:
		bmat.albedo_color = Color(0.96, 0.18, 0.14)
		bmat.emission = Color(0.96, 0.16, 0.12) * 1.6
		cmat.albedo_color = Color(0.58, 0.10, 0.10)
		cmat.emission = Color(0.45, 0.06, 0.06)
		body.set_meta("action_verb", "RESTORE STATION")

	var anim_node: Node3D = st["anim_node"]
	var kind := str(st["kind"])
	if is_instance_valid(anim_node):
		if kind == "lever":
			var target_x := deg_to_rad(38.0) if active else deg_to_rad(-38.0)
			if immediate:
				anim_node.rotation.x = target_x
			else:
				var tw := create_tween()
				tw.tween_property(anim_node, "rotation:x", target_x, 0.25)
		elif kind == "valve" and not immediate:
			var tw := create_tween()
			tw.tween_property(anim_node, "rotation:z", anim_node.rotation.z + (TAU if active else -TAU), 0.55).set_trans(Tween.TRANS_CUBIC)
		elif kind == "core":
			var c_mesh := anim_node as MeshInstance3D
			if c_mesh and c_mesh.material_override is StandardMaterial3D:
				var cm := c_mesh.material_override as StandardMaterial3D
				cm.albedo_color = Color(0.28, 0.92, 0.98) if active else Color(0.85, 0.18, 0.16)
				cm.emission = (Color(0.22, 0.86, 0.96) if active else Color(0.75, 0.14, 0.12)) * 1.6

func _process(delta: float) -> void:
	if _stations.has("mp_core"):
		var core_node: Node3D = _stations["mp_core"]["anim_node"]
		if is_instance_valid(core_node):
			core_node.rotation.y += delta * (2.6 if bool(_stations["mp_core"]["active"]) else 0.7)

func _build_breaker(pos: Vector3, yaw: float) -> void:
	var body := _make_body("mp_breaker", "ARCHIVE BREAKER", "RESTORE STATION", pos, Vector3(0.48, 0.64, 0.22), yaw)
	_add_box(body, Vector3(0.44, 0.58, 0.14), Vector3.ZERO, _mat(Color(0.16, 0.18, 0.21), 0.55, 0.35))
	var lever := Node3D.new()
	lever.position = Vector3(0, -0.02, 0.08)
	lever.rotation.x = deg_to_rad(-38.0)
	body.add_child(lever)
	_add_box(lever, Vector3(0.04, 0.22, 0.04), Vector3(0, 0.10, 0.04), _mat(Color(0.60, 0.62, 0.66), 0.3, 0.7))
	_add_box(lever, Vector3(0.16, 0.05, 0.055), Vector3(0, 0.21, 0.04), _mat(Color(0.88, 0.64, 0.18), 0.45))

	var bmat := _mat(Color(0.96, 0.18, 0.14), 0.2, 0.0, Color(0.96, 0.16, 0.12) * 1.6)
	_add_bulb(body, Vector3(0, 0.20, 0.09), bmat)
	var cmat := _mat(Color(0.58, 0.10, 0.10), 0.4, 0.1, Color(0.45, 0.06, 0.06))
	_spawn_floor_cable(Vector3(pos.x * 0.94, 0.025, pos.z), Vector3(-0.35, 0.025, -4.65), cmat)
	_stations["mp_breaker"] = {"body": body, "anim_node": lever, "kind": "lever", "bulb_mat": bmat, "cable_mat": cmat, "active": false}

func _build_valve(pos: Vector3, yaw: float) -> void:
	var body := _make_body("mp_valve", "SIGNAL VALVE", "RESTORE STATION", pos, Vector3(0.60, 0.60, 0.24), yaw)
	_add_box(body, Vector3(0.46, 0.46, 0.10), Vector3.ZERO, _mat(Color(0.16, 0.18, 0.22), 0.5, 0.5))
	var wheel := Node3D.new()
	wheel.position = Vector3(0, 0, 0.14)
	body.add_child(wheel)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.14
	tm.outer_radius = 0.21
	tm.rings = 14
	tm.ring_segments = 10
	ring.mesh = tm
	ring.rotation.x = PI * 0.5
	ring.material_override = _mat(Color(0.84, 0.20, 0.16), 0.38, 0.45)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wheel.add_child(ring)
	_add_box(wheel, Vector3(0.34, 0.045, 0.045), Vector3.ZERO, _mat(Color(0.65, 0.68, 0.72), 0.3, 0.7))
	_add_box(wheel, Vector3(0.045, 0.34, 0.045), Vector3.ZERO, _mat(Color(0.65, 0.68, 0.72), 0.3, 0.7))

	var bmat := _mat(Color(0.96, 0.18, 0.14), 0.2, 0.0, Color(0.96, 0.16, 0.12) * 1.6)
	_add_bulb(body, Vector3(0, 0.27, 0.09), bmat)
	var cmat := _mat(Color(0.58, 0.10, 0.10), 0.4, 0.1, Color(0.45, 0.06, 0.06))
	_spawn_floor_cable(Vector3(pos.x * 0.94, 0.025, pos.z), Vector3(0.35, 0.025, -4.65), cmat)
	_stations["mp_valve"] = {"body": body, "anim_node": wheel, "kind": "valve", "bulb_mat": bmat, "cable_mat": cmat, "active": false}

func _build_core(pos: Vector3, yaw: float) -> void:
	var body := _make_body("mp_core", "WITNESS CORE", "RESTORE STATION", pos, Vector3(0.52, 0.68, 0.24), yaw)
	_add_box(body, Vector3(0.48, 0.64, 0.12), Vector3.ZERO, _mat(Color(0.14, 0.16, 0.20), 0.55, 0.4))
	var core := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.08
	cm.bottom_radius = 0.08
	cm.height = 0.34
	core.mesh = cm
	core.position = Vector3(0, -0.02, 0.11)
	core.material_override = _mat(Color(0.85, 0.18, 0.16), 0.2, 0.1, Color(0.75, 0.14, 0.12) * 1.6)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(core)

	var bmat := _mat(Color(0.96, 0.18, 0.14), 0.2, 0.0, Color(0.96, 0.16, 0.12) * 1.6)
	_add_bulb(body, Vector3(0, 0.24, 0.09), bmat)
	var cmat := _mat(Color(0.58, 0.10, 0.10), 0.4, 0.1, Color(0.45, 0.06, 0.06))
	_spawn_floor_cable(Vector3(0.0, 0.025, pos.z * 0.94), Vector3(0.0, 0.025, -4.65), cmat)
	_stations["mp_core"] = {"body": body, "anim_node": core, "kind": "core", "bulb_mat": bmat, "cable_mat": cmat, "active": false}

func _build_emergency_bell(pos: Vector3) -> void:
	# Metal pedestal + glowing crimson emergency council button
	_add_box(self, Vector3(0.42, 0.88, 0.42), Vector3(pos.x, 0.44, pos.z), _mat(Color(0.16, 0.17, 0.20), 0.6, 0.3))
	var body := _make_body(BELL_ID, "EMERGENCY MEETING", "CALL COUNCIL MEETING", pos, Vector3(0.40, 0.22, 0.40), 0.0)
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.16
	dome.mesh = sm
	dome.material_override = _mat(Color(0.96, 0.14, 0.12), 0.22, 0.1, Color(0.96, 0.12, 0.10) * 1.8)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(dome)

func _make_body(id: String, label_text: String, verb: String, pos: Vector3, sz: Vector3, yaw: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "MP_" + id
	body.position = pos
	body.rotation.y = yaw
	body.collision_layer = 1
	body.set_meta("interaction_id", id)
	body.set_meta("action_verb", verb)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	col.shape = sh
	body.add_child(col)
	add_child(body)

	var lbl := Label3D.new()
	lbl.text = label_text
	lbl.position = Vector3(0, sz.y * 0.5 + 0.24, 0.16)
	lbl.pixel_size = 0.0028
	lbl.font_size = 34
	lbl.modulate = Color(0.98, 0.92, 0.80)
	lbl.outline_modulate = Color(0.02, 0.02, 0.04, 0.95)
	lbl.outline_size = 10
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	body.add_child(lbl)

	_interactables_ref[id] = body
	return body

func _add_bulb(parent: Node3D, pos: Vector3, mat: Material) -> void:
	var b := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.042
	s.height = 0.084
	b.mesh = s
	b.position = pos
	b.material_override = mat
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(b)

func _spawn_floor_cable(p1: Vector3, p2: Vector3, mat: Material) -> void:
	var diff := p2 - p1
	var length := diff.length()
	if length < 0.05:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.04, 0.02, length)
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.look_at_from_position((p1 + p2) * 0.5, p2, Vector3.UP)

static func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

static func _mat(col: Color, rough: float, metal: float = 0.0, emit: Color = Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit != Color.BLACK:
		m.emission_enabled = true
		m.emission = emit
	return m
