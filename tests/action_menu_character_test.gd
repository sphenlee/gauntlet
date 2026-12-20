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

func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = true
	game._input(event)

func _button(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	game._input(event)

func _run() -> void:
	game = GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	for member in game.party:
		member.set_physics_process(false)
		member.tactics[0].enabled = false
	game.enemies[0].set_physics_process(false)
	var leader := game.party[0]
	var actor := game.party[1]
	var enemy := game.enemies[0]
	actor.stats.primary_job = &"red_mage"
	actor.stats.secondary_job = &"green_mage"
	actor.stats.learned_skill_ids.append(&"1_red_mage_spell_pyre")
	actor.stats.learned_skill_ids.append(&"2_green_mage_spell_cure")
	leader.position = Vector3(0, 0.5, 0)
	actor.position = Vector3(2, 0.5, 0)
	enemy.position = Vector3(4, 0.5, 0)
	leader.start_charge("attack", enemy, 3.0)
	actor.start_charge("attack", enemy, 4.0)

	_press(&"action_confirm")
	_check(paused and game.command_actor_index == 0 and game.command_cursor.visible, "Menu should pause and mark the leader")
	_check(game.command_cursor.global_position.is_equal_approx(leader.global_position + game.COMMAND_CURSOR_OFFSET), "Marker should initially be above the leader")
	_check(leader.charge_duration == 3.0 and actor.charge_duration == 4.0, "Opening must preserve charges")
	_key(KEY_E)
	_check(game.command_actor_index == 1 and game.command_cursor.global_position.is_equal_approx(leader.global_position + game.COMMAND_CURSOR_OFFSET), "E should switch actors without an instant marker jump")
	_check("Magic" in game.command_menu.actions and leader.is_leader and game.camera_controller.follow_target == leader, "Actor actions should update without changing leader or camera")
	await create_timer(0.3).timeout
	_check(game.command_cursor.global_position.distance_to(actor.global_position + game.COMMAND_CURSOR_OFFSET) < 0.01, "Marker tween must finish while paused")

	_press(&"menu_down")
	_press(&"action_confirm")
	_press(&"action_confirm")
	_check(game.command_menu.in_submenu and not game.command_menu.submenu_stack.is_empty(), "Magic school and spell menus should be nested")
	_button(JOY_BUTTON_LEFT_SHOULDER)
	_check(game.command_actor_index == 0 and not game.command_menu.in_submenu and game.command_menu.submenu_stack.is_empty() and "Magic" not in game.command_menu.actions, "L1 should reset nested menus and refresh actions")
	_key(KEY_Q)
	_check(game.command_actor_index == 2, "Q should wrap to the previous member")
	_button(JOY_BUTTON_RIGHT_SHOULDER)
	_check(game.command_actor_index == 0, "R1 should wrap to the next member")
	await create_timer(0.3).timeout
	_check(game.command_cursor.global_position.distance_to(leader.global_position + game.COMMAND_CURSOR_OFFSET) < 0.01, "Rapid switches must finish at the latest actor")

	game.party[2].state = PlayerCharacter.State.DEAD
	_key(KEY_Q)
	_check(game.command_actor_index == 1, "Cycling should skip knocked-out members")
	_press(&"action_cancel")
	_check(not game.command_cursor.visible and leader.charge_duration == 3.0 and actor.charge_duration == 4.0, "Cancelling should hide the marker and preserve both charges")

	_press(&"action_confirm")
	_key(KEY_E)
	_press(&"action_confirm")
	_check(game.game_state == GameManager.GameState.TARGET_SELECT and not game.command_cursor.visible, "Attack targeting should hide the actor marker")
	game._update_selection_cursor()
	_check(game.selection_cursor.visible, "Enemy targeting should retain its target ring")
	_key(KEY_E)
	_check(game.command_actor_index == 1, "Actor switching should not occur during target selection")
	_press(&"action_confirm")
	_check(actor.charge_action == "attack" and is_equal_approx(actor.charge_duration, 0.6) and leader.charge_duration == 3.0, "Confirmed attack should replace only the selected actor's charge with a 0.6-second charge")

	_press(&"action_confirm")
	_key(KEY_E)
	_press(&"menu_down")
	_press(&"menu_down")
	_press(&"action_confirm")
	_press(&"action_confirm")
	_check(game.game_state == GameManager.GameState.PARTY_TARGET_SELECT, "Item should enter party targeting")
	var count: int = game.items["potion"]["count"]
	game.party[2].state = PlayerCharacter.State.IDLE
	game.party[2].start_charge("item:potion", leader, 1.0)
	_press(&"action_confirm")
	_check(game.items["potion"]["count"] == count and is_equal_approx(actor.charge_duration, 0.6), "A reserved item target must not consume stock or replace the actor's charge")
	game.party[2].cancel_charge()
	game.party[2].state = PlayerCharacter.State.DEAD
	_press(&"action_confirm")
	_check(game.items["potion"]["count"] == count - 1 and actor.charge_action == "item:potion" and actor.charge_target == leader and is_equal_approx(actor.charge_duration, 0.45), "Selected actor should charge an item for 0.45 seconds on the chosen party member")

	_press(&"action_confirm")
	_key(KEY_E)
	game._on_magic_selected("pyre")
	enemy.position = Vector3(50, 0.5, 0)
	_press(&"action_confirm")
	_check(actor.charge_action == "item:potion" and game.game_state == GameManager.GameState.TARGET_SELECT, "Invalid spell target must preserve the previous charge")
	enemy.position = Vector3(4, 0.5, 0)
	_press(&"action_confirm")
	_check(actor.charge_action == "magic:pyre" and actor.charge_target == enemy, "Selected actor should cast offensive magic")

	_press(&"action_confirm")
	_key(KEY_E)
	game._on_magic_selected("cure")
	_press(&"action_confirm")
	_check(actor.charge_action == "magic:cure" and actor.charge_target == leader, "Selected actor should cast support magic")
	_check(leader.charge_duration == 3.0, "Other characters' charges must remain unchanged")

	_press(&"action_confirm")
	_key(KEY_E)
	_press(&"menu_down")
	_press(&"menu_down")
	_press(&"action_confirm")
	_check(game.command_menu.in_submenu, "Item should open a submenu")
	_button(JOY_BUTTON_RIGHT_SHOULDER)
	_check(game.command_actor_index == 0 and not game.command_menu.in_submenu, "Switching from the item submenu should return to top-level actions")
	_press(&"action_cancel")

	game.party[2].state = PlayerCharacter.State.IDLE
	game._switch_leader(2)
	_press(&"action_confirm")
	_check(game.command_actor_index == 2 and game.command_cursor.global_position.is_equal_approx(game.party[2].global_position + game.COMMAND_CURSOR_OFFSET), "Reopening should select the current leader, not the previously commanded actor")
	_press(&"action_cancel")
	_press(&"enemy_select_next")
	_press(&"action_confirm")
	_check(game.party[2].charge_action == "attack" and actor.charge_action == "magic:cure", "Standalone enemy selection should still command the leader")
	paused = false
	game.queue_free()
	if failures == 0:
		print("Action menu character tests passed")
		quit(0)
	else:
		push_error("%d action menu character test(s) failed" % failures)
		quit(1)
