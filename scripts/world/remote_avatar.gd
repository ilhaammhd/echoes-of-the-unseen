class_name RemoteAvatar
extends Node3D

var peer_id: String = ""
var display_name: String = "Sleeper"
var target_pos: Vector3 = Vector3.ZERO
var target_yaw: float = 0.0
var name_label: Label3D
var torso_mesh: MeshInstance3D
var badge_mesh: MeshInstance3D
var _bob_t: float = 0.0

func setup(id: String, alias: String, accent_color: Color) -> void:
	peer_id = id
	display_name = alias

	torso_mesh = MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.55
	torso_mesh.mesh = cap
	torso_mesh.position = Vector3(0, 0.80, 0)
	var coat_mat := StandardMaterial3D.new()
	coat_mat.albedo_color = Color(0.08, 0.09, 0.11).lerp(accent_color, 0.25)
	coat_mat.roughness = 0.78
	torso_mesh.material_override = coat_mat
	add_child(torso_mesh)

	badge_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.16, 0.08, 0.06)
	badge_mesh.mesh = box
	badge_mesh.position = Vector3(0, 1.35, -0.26)
	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = accent_color
	visor_mat.emission_enabled = true
	visor_mat.emission = accent_color * 0.7
	badge_mesh.material_override = visor_mat
	add_child(badge_mesh)

	name_label = Label3D.new()
	name_label.text = alias
	name_label.position = Vector3(0, 1.82, 0)
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.font_size = 28
	name_label.modulate = Color(0.92, 0.90, 0.84)
	name_label.outline_size = 8
	add_child(name_label)

func apply_network_state(pos: Vector3, yaw: float) -> void:
	target_pos = pos
	target_yaw = yaw

func _process(delta: float) -> void:
	var dist := global_position.distance_to(target_pos)
	global_position = global_position.lerp(target_pos, clampf(12.0 * delta, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(12.0 * delta, 0.0, 1.0))
	if dist > 0.03 and torso_mesh:
		_bob_t += delta * 9.0
		torso_mesh.position.y = 0.80 + sin(_bob_t) * 0.025
