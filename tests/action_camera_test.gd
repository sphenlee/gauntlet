extends SceneTree

var failures := 0
var game: GameManager

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	game._input(event)

func _near_angle(a: float, b: float) -> bool:
	return absf(angle_difference(a, b)) < 0.02

func _wait_for_camera() -> void:
	await create_timer(CameraController.TARGET_TWEEN_DURATION + 0.12).timeout
	await process_frame

func _run() -> void:
	Engine.max_fps = 60
	game = GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	for member in game.party:
		member.set_physics_process(false)
		member.tactics[0].enabled = false
	var leader := game.party[0]
	leader.position = Vector3.ZERO
	game.party[1].position = Vector3(-2, 0, 3)
	var first := game.enemies[0]
	first.set_physics_process(false)
	first.position = Vector3(5, 0, 0)
	var second := game._create_enemy(0)
	game.add_child(second)
	game.enemies.append(second)
	second.set_physics_process(false)
	second.position = Vector3(-5, 0, 0)
	var controller := game.camera_controller
	controller.spring_arm.collision_mask = 0
	controller.snap_to_target()
	controller.orbit_yaw = 0.0
	controller.orbit_pitch = -30.0
	await process_frame

	_press(&"action_confirm")
	_check(paused and controller.can_process(), "Camera should process while the action menu pauses combat")
	var initial_yaw := controller.orbit_yaw
	Input.action_press("camera_right")
	await create_timer(0.1).timeout
	Input.action_release("camera_right")
	await process_frame
	_check(not _near_angle(controller.orbit_yaw, initial_yaw), "Manual camera input should work in the paused action menu")
	_check(leader.position.is_equal_approx(Vector3.ZERO), "Camera input must not unpause the party")

	controller.orbit_yaw = 0.0
	controller.orbit_pitch = -30.0
	controller.is_player_moving = true
	controller.player_move_direction = Vector3.RIGHT
	await process_frame
	var original_yaw := controller.orbit_yaw
	var original_pitch := controller.orbit_pitch
	var original_height := controller.camera.global_position.y
	_press(&"tactics_next_char")
	_press(&"action_confirm")
	_check(game.game_state == GameManager.GameState.TARGET_SELECT and controller.target_view_active, "Attack should start an enemy target view")
	_check(_near_angle(controller.orbit_yaw, original_yaw), "Target view should not jump instantly")
	await _wait_for_camera()
	_check(_near_angle(controller.orbit_yaw, -PI / 2.0), "Camera should swing behind the leader towards the selected enemy")
	_check(absf(controller.camera.global_position.y - original_height) < 0.01 and is_equal_approx(controller.orbit_pitch, original_pitch), "Targeting should preserve camera height and pitch")

	_press(&"enemy_select_next")
	await _wait_for_camera()
	_check(_near_angle(controller.orbit_yaw, PI / 2.0), "Changing enemy should retarget the camera (yaw %f, selected %d, enemies %d, state %d)" % [controller.orbit_yaw, game.selected_enemy_index, game._get_alive_enemies().size(), game.game_state])
	_press(&"enemy_select_prev")
	Input.action_press("camera_right")
	await create_timer(0.1).timeout
	Input.action_release("camera_right")
	await process_frame
	var manual_yaw := controller.orbit_yaw
	await _wait_for_camera()
	_check(_near_angle(controller.orbit_yaw, manual_yaw), "Manual input should interrupt an in-progress target tween")
	Input.action_press("camera_up")
	await create_timer(0.1).timeout
	Input.action_release("camera_up")
	await process_frame
	_check(not is_equal_approx(controller.orbit_pitch, original_pitch), "Manual orbit should remain available during target selection")
	_press(&"action_cancel")
	_check(not controller.target_view_active, "Cancelling should end the target view")
	controller.is_player_moving = false
	await _wait_for_camera()
	_check(_near_angle(controller.orbit_yaw, original_yaw) and absf(controller.orbit_pitch - original_pitch) < 0.02, "Cancel should restore the original yaw and pitch")

	_press(&"action_confirm")
	_press(&"action_confirm")
	await _wait_for_camera()
	_press(&"action_confirm")
	controller.is_player_moving = false
	await _wait_for_camera()
	_check(_near_angle(controller.orbit_yaw, original_yaw) and absf(controller.orbit_pitch - original_pitch) < 0.02, "Confirm should restore the original view")

	_press(&"action_confirm")
	_press(&"action_confirm")
	await _wait_for_camera()
	first.state = Enemy.State.DEAD
	second.state = Enemy.State.DEAD
	_press(&"action_confirm")
	await _wait_for_camera()
	_check(not controller.target_view_active and _near_angle(controller.orbit_yaw, original_yaw), "Losing all targets should restore the original view")
	first.state = Enemy.State.IDLE
	second.state = Enemy.State.IDLE

	_press(&"enemy_select_next")
	await _wait_for_camera()
	_check(not controller.target_view_active and _near_angle(controller.orbit_yaw, original_yaw), "Standalone enemy selection should not move the camera")
	_press(&"action_cancel")
	_press(&"action_confirm")
	_press(&"menu_down")
	_press(&"action_confirm")
	_press(&"action_confirm")
	_check(game.game_state == GameManager.GameState.PARTY_TARGET_SELECT and not controller.target_view_active, "Ally targeting should not start an enemy camera view")
	var ally_yaw := controller.orbit_yaw
	Input.action_press("camera_left")
	await create_timer(0.1).timeout
	Input.action_release("camera_left")
	await process_frame
	_check(not _near_angle(controller.orbit_yaw, ally_yaw), "Manual camera input should work during ally targeting")
	_press(&"action_cancel")

	var pre_target_yaw := controller.orbit_yaw
	_press(&"action_confirm")
	_press(&"action_confirm")
	await _wait_for_camera()
	_press(&"action_cancel")
	_press(&"open_main_menu")
	_check(paused and not controller.can_process(), "Camera should remain paused in the main menu")
	var menu_yaw := controller.orbit_yaw
	Input.action_press("camera_right")
	await create_timer(0.1).timeout
	Input.action_release("camera_right")
	_check(_near_angle(controller.orbit_yaw, menu_yaw), "Manual camera input should not move the camera in the main menu")
	_press(&"action_cancel")
	await _wait_for_camera()
	_check(_near_angle(controller.orbit_yaw, pre_target_yaw), "The suspended camera tween should finish after closing the main menu")

	paused = false
	game.queue_free()
	if failures == 0:
		print("Action camera tests passed")
		quit(0)
	else:
		push_error("%d action camera test(s) failed" % failures)
		quit(1)
