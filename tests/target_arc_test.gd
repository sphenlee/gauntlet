extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	var color := Color(0.2, 0.5, 1.0)
	var source := Node3D.new()
	var target := Node3D.new()
	root.add_child(source)
	root.add_child(target)
	source.position = Vector3(1, 1, 3)
	target.position = Vector3(5, 1, 3)
	var arc := TargetArc.new()
	root.add_child(arc)
	arc.position = Vector3(2, 0, -1)
	arc.rotation.y = 0.4
	arc.set_process(false)
	arc.setup(source, target, color)
	var from := source.global_position + TargetArc.ENDPOINT_OFFSET
	var to := target.global_position + TargetArc.ENDPOINT_OFFSET

	_check(RenderingServer.mesh_get_surface(arc.mesh.get_rid(), 0)["primitive"] == Mesh.PRIMITIVE_TRIANGLE_STRIP, "The arc should use a triangle strip")
	var arrays := arc.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	_check(vertices.size() == 42, "The arc should have two vertices at each of its 21 samples")
	if vertices.size() == 42 and uvs.size() == 42:
		_check(arc.to_global(vertices[0]).is_equal_approx(from) and arc.to_global(vertices[41]).is_equal_approx(to), "The ribbon should retain the arc endpoints")
		_check(arc.to_global(vertices[20]).is_equal_approx(from.lerp(to, 0.5) + Vector3.UP * 1.5), "The ribbon should retain the parabolic arc height")
		_check(uvs[0].y == 0.0 and uvs[1].y == 1.0, "Ribbon vertices should span the shader's edge gradient")
	_check(arc.extra_cull_margin >= TargetArc.RIBBON_WIDTH * 0.5, "Shader expansion should fit within culling bounds")
	_check(arc.arc_material.get_shader_parameter("arc_color") == color, "The material should retain the requested color")

	var other := TargetArc.new()
	root.add_child(other)
	other.set_process(false)
	other.setup(source, source, Color.RED)
	var other_arrays := other.mesh.surface_get_arrays(0)
	var other_normals: PackedVector3Array = other_arrays[Mesh.ARRAY_NORMAL]
	for normal in other_normals:
		_check(normal.is_finite() and normal.length_squared() > 0.5, "Coincident endpoints should have valid ribbon tangents")
	_check(normals.size() == vertices.size(), "Every ribbon vertex should have a tangent")
	source.position += Vector3(0, 0, 2)
	target.position += Vector3(1, 1, 0)
	arc._process(1.0)
	arrays = arc.mesh.surface_get_arrays(0)
	vertices = arrays[Mesh.ARRAY_VERTEX]
	_check(arc.to_global(vertices[0]).is_equal_approx(source.global_position + TargetArc.ENDPOINT_OFFSET), "The ribbon should follow the source")
	_check(arc.to_global(vertices[41]).is_equal_approx(target.global_position + TargetArc.ENDPOINT_OFFSET), "The ribbon should follow the target")
	_check(is_equal_approx(arc.arc_material.get_shader_parameter("fade"), 0.5), "The arc should fade over two seconds")
	_check(is_equal_approx(other.arc_material.get_shader_parameter("fade"), 1.0), "Each arc should fade independently")
	arc._process(1.0)
	_check(arc.is_queued_for_deletion(), "The arc should be removed after its lifetime")
	source.queue_free()
	other._process(0.1)
	_check(other.is_queued_for_deletion(), "The arc should be removed when an endpoint is removed")

	var new_source := Node3D.new()
	root.add_child(new_source)
	var lost_target_arc := TargetArc.new()
	root.add_child(lost_target_arc)
	lost_target_arc.set_process(false)
	lost_target_arc.setup(new_source, target, Color.BLUE)
	target.free()
	lost_target_arc._process(0.1)
	_check(lost_target_arc.is_queued_for_deletion(), "The arc should be removed if the target has already been freed")

	arc.queue_free()
	other.queue_free()
	lost_target_arc.queue_free()
	new_source.queue_free()
	if failures == 0:
		print("Target arc tests passed")
		quit(0)
	else:
		push_error("%d target arc test(s) failed" % failures)
		quit(1)
