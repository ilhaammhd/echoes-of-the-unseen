extends MeshInstance3D
## A square capture looking out through the mirror plane. The shader crops the
## reflected view to the glass according to the viewer's position.
const FACE_LAYER := 1 << 18
const FIGURE_LAYER := 1 << 19
var capture := SubViewport.new()
var lens := Camera3D.new()
var figure := Node3D.new()
var silver := ShaderMaterial.new()
var dimensions: Vector2

func setup(extent: Vector2) -> void:
	dimensions = extent
	var pane := QuadMesh.new()
	pane.size = extent
	mesh = pane
	layers = FACE_LAYER
	silver.shader = preload("res://assets/shaders/mirror_surface.gdshader")
	material_override = silver
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	capture.size = Vector2i(640, 640)
	capture.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(capture)
	capture.world_3d = get_world_3d()
	capture.add_child(lens)
	lens.cull_mask &= ~FACE_LAYER
	lens.current = true
	silver.set_shader_parameter("reflection", capture.get_texture())
	add_child(figure)
	for part in [[0.80, 0.25, 1.05], [1.53, 0.145, 0.32]]:
		var shape := CapsuleMesh.new()
		shape.radius = part[1]
		shape.height = part[2]
		var model := MeshInstance3D.new()
		model.mesh = shape
		model.layers = FIGURE_LAYER
		model.position.y = part[0]
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = Color(0.19, 0.22, 0.21) if part[0] < 1 else Color(0.45, 0.38, 0.32)
		model.material_override = cloth
		figure.add_child(model)

func _process(_delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	eye.cull_mask &= ~FIGURE_LAYER
	var pos := to_local(eye.global_position)
	if pos.z < 0.05 or not eye.is_position_in_frustum(global_position) and pos.length() > 2.0:
		capture.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	capture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var half_span := maxf(absf(pos.x) + dimensions.x * 0.5, absf(pos.y) + dimensions.y * 0.5)
	lens.global_transform = global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(pos.x, pos.y, -pos.z))
	lens.set_perspective(rad_to_deg(2.0 * atan(half_span / pos.z)), pos.z + 0.003, pos.z + 55.0)
	figure.global_position = eye.global_position - Vector3.UP * 1.56
	silver.set_shader_parameter("crop", Vector4(dimensions.x, dimensions.y, pos.x, pos.y) / (2.0 * half_span))
