extends SceneTree

class TestInventory extends InfusionInventory:
	var drops: Array[StringName] = [&"", &"fire", &"ice"]
	var normal_rolls := 0
	var boss_rolls := 0
	var last_drop_chance := -1.0

	func enemy_drop(chance: float = ENEMY_DROP_CHANCE, _rng: RandomNumberGenerator = null) -> StringName:
		normal_rolls += 1
		last_drop_chance = chance
		var id: StringName = drops.pop_front()
		if id != &"":
			add(id)
		return id

	func boss_reward(_rng: RandomNumberGenerator = null) -> StringName:
		boss_rolls += 1
		add(&"dark")
		return &"dark"

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _message(game: GameManager) -> String:
	var label := game.infusion_notice.get_node("InfusionNoticeContent/Message") as Label
	return label.text

func _press(game: GameManager, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	game._input(event)

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(1280, 720)
	var inventory := TestInventory.new()
	var game := GameManager.new()
	game.show_startup_picker = false
	game.current_stage = 3
	game.infusion_inventory = inventory
	root.add_child(game)
	game.set_process(false)
	for member in game.party:
		member.set_physics_process(false)
	for enemy in game.enemies:
		enemy.set_physics_process(false)
	await process_frame

	game.enemies[0].take_hit(9999)
	_check(not game.infusion_notice.visible and inventory.normal_rolls == 1 and is_equal_approx(inventory.last_drop_chance, 0.20), "Normal enemy deaths must roll once at 20%, without a notice on no drop")
	game.enemies[1].take_hit(9999)
	_check(game.infusion_notice.visible and _message(game) == "Fire Infusion acquired", "A normal enemy drop should immediately show its name")
	_check(inventory.get_count(&"fire") == 1, "The announced infusion must already be in the inventory")
	_check(game.infusion_notice.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED and game.infusion_notice.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED, "The notice must not intercept input")
	var icon := game.infusion_notice.get_node("InfusionNoticeContent/Icon") as TextureRect
	_check(icon.texture == GoUi.icons().texture(InfusionScreen.INFUSION_ICONS[&"fire"]), "The notice should use the infusion's existing icon")
	game.enemies[2].take_hit(9999)
	await process_frame
	await process_frame
	_check(game.arena.portal_active and _message(game) == "Fire Infusion acquired", "The final enemy's drop must not interrupt the current notice")
	_check(game.infusion_notice_queue == [&"ice"] and inventory.get_count(&"ice") == 1, "The final enemy's drop should be queued and added once")
	_check(is_equal_approx(game.infusion_notice_timer.wait_time, 3.0), "Each notice should last three seconds")
	var anchor := game.infusion_notice.get_parent() as GoHudAnchor
	_check(anchor.spot == GoHudAnchor.Spot.TOP_CENTER and game.infusion_notice.size.x > 0 and game.infusion_notice.size.y > 0, "The notice should have a visible top-centre layout")
	var problems := GoStyle.audit_layout(game.infusion_notice)
	_check(problems.is_empty(), "Infusion notice should fit its content: %s" % str(problems))

	_press(game, &"open_main_menu")
	var remaining := game.infusion_notice_timer.time_left
	await create_timer(0.15).timeout
	_check(paused and is_equal_approx(game.infusion_notice_timer.time_left, remaining), "Notice lifetime should pause while the menu covers it")
	_press(game, &"action_cancel")
	_check(not paused, "Closing the menu should resume the notice timer")

	game.current_stage = 10
	game._spawn_enemies()
	for enemy in game.enemies:
		enemy.set_physics_process(false)
	game.enemies[0].take_hit(9999)
	_check(inventory.boss_rolls == 1 and inventory.get_count(&"dark") == 1, "Boss rewards should also enter the inventory")
	_check(game.infusion_notice_queue == [&"ice", &"dark"], "Normal and boss drops should remain queued in order")
	await create_timer(2.5).timeout
	_check(_message(game) == "Fire Infusion acquired", "The first notice must remain visible for at least 2.5 seconds")
	await create_timer(0.8).timeout
	_check(game.infusion_notice.visible and _message(game) == "Ice Infusion acquired", "The next notice should appear after the first expires")
	game.infusion_notice_timer.stop()
	game.infusion_notice_timer.timeout.emit()
	_check(_message(game) == "Dark Infusion acquired", "Queued boss rewards should be shown after earlier drops")
	game.infusion_notice_timer.stop()
	game.infusion_notice_timer.timeout.emit()
	_check(not game.infusion_notice.visible and game.infusion_notice_queue.is_empty(), "The notice should hide after the queue is exhausted")
	game.infusion_notice_queue.append(&"fire_t2")
	game._show_next_infusion_notice()
	_check(_message(game) == "Fire Infusion T2 acquired", "Tiered notices should use the base icon and upgraded name")
	game.infusion_notice_timer.stop()
	game.infusion_notice.hide()

	game._spawn_enemies()
	game.enemies[0].take_hit(9999)
	game._spawn_enemies()
	game.enemies[0].take_hit(9999)
	var checkpoint := game.saves.validate(game.saves.capture(game.current_stage, game.party_leader_index, game.party, game.items, inventory))
	_check(checkpoint["ok"], "The game state should be valid for checkpoint restoration")
	if checkpoint["ok"]:
		game._restore_checkpoint(checkpoint)
		_check(not game.infusion_notice.visible and game.infusion_notice_queue.is_empty() and game.infusion_notice_timer.is_stopped(), "Loading a checkpoint should clear stale notices")

	game.queue_free()
	if failures == 0:
		print("Infusion notice tests passed")
		quit(0)
	else:
		push_error("%d infusion notice test(s) failed" % failures)
		quit(1)
