class_name TargetArc
extends MeshInstance3D

var lifetime: float = 2.0
var elapsed: float = 0.0
var arc_material: ShaderMaterial
var from_node: Node3D
var to_node: Node3D
var from_position: Vector3
var to_position: Vector3

const ARC_SHADER = preload("res://shaders/target_arc.gdshader")
const RIBBON_WIDTH := 0.1
const ENDPOINT_OFFSET := Vector3(0, 1.0, 0)

func setup(source: Node3D, target: Node3D, color: Color) -> void:
	from_node = source
	to_node = target
	arc_material = ShaderMaterial.new()
	arc_material.shader = ARC_SHADER
	arc_material.set_shader_parameter("arc_color", color)
	arc_material.set_shader_parameter("ribbon_width", RIBBON_WIDTH)
	arc_material.set_shader_parameter("fade", 1.0)
	mesh = ImmediateMesh.new()
	extra_cull_margin = RIBBON_WIDTH * 0.5
	_update_arc()

func _update_arc() -> void:
	from_position = to_local(from_node.global_position + ENDPOINT_OFFSET)
	to_position = to_local(to_node.global_position + ENDPOINT_OFFSET)
	var im := mesh as ImmediateMesh
	im.clear_surfaces()
	var segments = 20
	var arc_height := 1.5

	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(segments + 1):
		var t := float(i) / float(segments)
		var pos := from_position.lerp(to_position, t)
		pos.y += arc_height * 4.0 * t * (1.0 - t)
		var tangent := to_position - from_position + Vector3.UP * arc_height * 4.0 * (1.0 - 2.0 * t)
		if tangent.length_squared() < 0.000001:
			tangent = Vector3.UP
		im.surface_set_normal(tangent.normalized())
		for side in range(2):
			im.surface_set_uv(Vector2(t, float(side)))
			im.surface_add_vertex(pos)
	im.surface_end()
	set_surface_override_material(0, arc_material)

func _process(delta: float) -> void:
	if not is_instance_valid(from_node) or not is_instance_valid(to_node) \
			or from_node.is_queued_for_deletion() or to_node.is_queued_for_deletion():
		queue_free()
		return

	elapsed += delta
	if elapsed >= lifetime:
		queue_free()
		return

	if to_local(from_node.global_position + ENDPOINT_OFFSET) != from_position \
			or to_local(to_node.global_position + ENDPOINT_OFFSET) != to_position:
		_update_arc()

	# Fade out
	var alpha = 1.0 - (elapsed / lifetime)
	if arc_material:
		arc_material.set_shader_parameter("fade", alpha)
