extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	Engine.max_fps = 60
	var game := GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	var leader := game.party[0]
	leader.position = Vector3(0, 0.5, -5)
	for member in game.party:
		member.tactics[0].enabled = false
	for i in [1, 2]:
		game.party[i].set_physics_process(false)
		game.party[i].position = Vector3(30 + i * 2, 0.5, 0)
	var enemy := game.enemies[0]
	enemy.set_physics_process(false)
	enemy.position = Vector3(0, 0.5, 8)
	var controller := game.camera_controller
	controller.snap_to_target()
	controller.orbit_yaw = 0.0
	await physics_frame
	await physics_frame
	leader.start_charge("attack", enemy, 20.0)
	var initial_z := leader.position.z
	var min_length := controller.camera_distance
	for i in range(90):
		await physics_frame
		min_length = minf(min_length, controller.spring_arm.get_hit_length())
	_check(leader.position.z > initial_z + 3.0, "Leader must advance towards the camera while charging")
	_check(min_length > controller.camera_distance - 0.1, "The leader should not collapse the camera arm while approaching it (minimum length %.2f)" % min_length)

	var obstacle := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3, 5, 1)
	collision.shape = shape
	obstacle.add_child(collision)
	obstacle.position = leader.position + Vector3(0, 2, 3)
	game.add_child(obstacle)
	leader.set_physics_process(false)
	await physics_frame
	await physics_frame
	_check(controller.spring_arm.get_hit_length() < controller.camera_distance - 1.0, "Camera arm should still collide with environmental obstacles")

	obstacle.queue_free()
	leader.position = Vector3(30, 0.5, 0)
	var new_leader := game.party[1]
	new_leader.position = Vector3(0, 0.5, -5)
	game._switch_leader(1)
	controller.snap_to_target()
	controller.orbit_yaw = 0.0
	new_leader.set_physics_process(true)
	await physics_frame
	await physics_frame
	new_leader.start_charge("attack", enemy, 20.0)
	min_length = controller.camera_distance
	for i in range(90):
		await physics_frame
		min_length = minf(min_length, controller.spring_arm.get_hit_length())
	_check(new_leader.position.z > -2.0 and min_length > controller.camera_distance - 0.1, "The new leader should also be excluded after switching (minimum length %.2f)" % min_length)
	new_leader.set_physics_process(false)
	_check(not controller.spring_arm.remove_excluded_object(leader.get_rid()), "The previous leader should be removed from collision exclusions")
	leader.position = new_leader.position + Vector3(0, 1.4, 2.0)
	await physics_frame
	await physics_frame
	_check(controller.spring_arm.get_hit_length() < controller.camera_distance - 1.0, "The previous leader should still block the camera arm")

	game.queue_free()
	if failures == 0:
		print("Camera collision tests passed")
		quit(0)
	else:
		push_error("%d camera collision test(s) failed" % failures)
		quit(1)
