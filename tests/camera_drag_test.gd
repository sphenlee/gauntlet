extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _simulate(controller: CameraController, direction: Vector3, steps: int, delta: float) -> float:
	controller.orbit_yaw = 0.0
	controller.is_player_moving = true
	controller.player_move_direction = direction
	for i in range(steps):
		controller._process(delta)
	return controller.orbit_yaw

func _run() -> void:
	var target := Node3D.new()
	root.add_child(target)
	var controller := CameraController.new()
	var arm := SpringArm3D.new()
	arm.add_child(Camera3D.new())
	controller.add_child(arm)
	controller.follow_target = target
	root.add_child(controller)
	controller.set_process(false)

	var lateral_yaw := _simulate(controller, Vector3.RIGHT, 60, 1.0 / 60.0)
	var target_yaw := -PI / 2.0
	var progress := absf(lateral_yaw / target_yaw)
	_check(progress > 0.20 and progress < 0.35, "After one second lateral camera drag should move only about a quarter of the way behind")
	var lower_fps_yaw := _simulate(controller, Vector3.RIGHT, 30, 1.0 / 30.0)
	_check(absf(angle_difference(lateral_yaw, lower_fps_yaw)) < 0.001, "Drag should be consistent across frame rates")
	var toward_yaw := _simulate(controller, Vector3.BACK, 60, 1.0 / 60.0)
	_check(absf(toward_yaw / PI) > 0.20 and absf(toward_yaw / PI) < 0.35, "Moving towards the camera should also recenter gradually")
	var settled_yaw := _simulate(controller, Vector3.RIGHT, 600, 1.0 / 60.0)
	_check(absf(angle_difference(settled_yaw, target_yaw)) < 0.1, "Camera should eventually settle behind sustained movement")
	var long_frame_yaw := _simulate(controller, Vector3.RIGHT, 1, 10.0)
	_check(absf(angle_difference(long_frame_yaw, target_yaw)) < 0.1, "A long frame must not overshoot the trailing direction")
	controller.is_player_moving = false
	var stopped_yaw := controller.orbit_yaw
	controller._process(1.0)
	_check(is_equal_approx(controller.orbit_yaw, stopped_yaw), "Stopping should not continue dragging the camera")

	controller.queue_free()
	target.queue_free()
	if failures == 0:
		print("Camera drag tests passed")
		quit(0)
	else:
		push_error("%d camera drag test(s) failed" % failures)
		quit(1)
