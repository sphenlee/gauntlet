extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	var parent := Node3D.new()
	parent.position = Vector3(10, 2, -4)
	parent.rotation.y = 0.7
	root.add_child(parent)

	var projectile := FireProjectile.new()
	parent.add_child(projectile)
	projectile.set_process(false)
	var target := Vector3(3, 0, 5)
	var color := Color(0.2, 0.5, 1.0)
	projectile.setup(target + Vector3(0, -0.5, 0), target, color)
	projectile._process(0.01)

	_check(projectile.is_queued_for_deletion(), "The projectile should be removed after reaching its target")
	_check(parent.get_child_count() == 2, "The projectile should spawn a flash")
	if parent.get_child_count() == 2:
		var flash := parent.get_child(1) as MeshInstance3D
		_check(flash.global_position.is_equal_approx(target + Vector3(0, 0.5, 0)), "The flash should appear at the world-space target")
		var material := flash.get_surface_override_material(0) as StandardMaterial3D
		_check(material.emission == color, "The flash should retain the spell color")
		await create_timer(0.8).timeout
		_check(not is_instance_valid(flash), "The flash should disappear after fading")

	parent.queue_free()
	if failures == 0:
		print("Fire projectile tests passed")
		quit(0)
	else:
		push_error("%d fire projectile test(s) failed" % failures)
		quit(1)
