extends SceneTree

var failures := 0
var game: GameManager

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	game = GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	await _test_menu_and_navigation()
	_test_purchases_and_inventory()
	_test_tactics_and_return()
	game.queue_free()
	if failures == 0:
		print("Skill grid UI tests passed")
		quit(0)
	else:
		push_error("%d skill grid UI test(s) failed" % failures)
		quit(1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _action(name: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	return event

func _press(name: StringName) -> void:
	game._input(_action(name))

func _navigate_to(target: Vector2i) -> bool:
	var screen := game.skill_grid
	var start := screen.cursor_position
	var queue: Array[Vector2i] = [start]
	var paths: Dictionary = {start: []}
	var directions: Array[StringName] = [&"menu_up", &"menu_down", &"menu_left", &"menu_right"]
	while not queue.is_empty():
		var current: Vector2i = queue.pop_front()
		if current == target:
			screen.cursor_position = start
			for action in paths[current]:
				screen.handle_input(_action(action))
			return true
		for action in directions:
			screen.cursor_position = current
			screen.handle_input(_action(action))
			var next := screen.cursor_position
			if not paths.has(next):
				var path: Array = paths[current].duplicate()
				path.append(action)
				paths[next] = path
				queue.append(next)
	screen.cursor_position = start
	return false

func _learn(id: StringName) -> void:
	var node := game.party[game.skill_grid.character_index].stats._skill_node(id)
	_check(_navigate_to(node["position"]), "Cannot navigate to %s" % id)
	_press(&"action_confirm")

func _test_menu_and_navigation() -> void:
	_press(&"open_main_menu")
	_check(game.game_state == GameManager.GameState.MAIN_MENU and paused, "Main menu should pause the game")
	_press(&"menu_up")
	_press(&"action_confirm")
	_check(game.game_state == GameManager.GameState.SKILL_GRID and paused, "Skills should open while paused")
	_check(game.skill_grid.visible and not game.main_menu.visible, "Skills should replace the main menu")
	_check(game.skill_grid.header.text == "Skills: Hero" and game.skill_grid.subheading.text.contains("SP 5"), "Grid should show character in the heading and SP below")
	_check(game.skill_grid.subheading.text.contains("Jobs: None / None"), "Grid should show unselected jobs")
	_check(game.skill_grid.details.text.contains("Job selection") and not game.skill_grid.details.text.contains("STR"), "Portrait details should focus on job selection")
	var stats := game.party[0].stats
	_check(game.party[1].stats.magic == 10 and game.party[2].stats.magic == 15, "Mage should start with more MAG than the other characters")
	_check(stats.growth_mag == 2 and game.party[1].stats.growth_mag == 1 and game.party[2].stats.growth_mag == 4, "Each character should have the intended MAG growth")
	stats.primary_job = &"archer"
	game.skill_grid._refresh()
	_check(game.skill_grid.subheading.text.contains("Jobs: Archer / None"), "Grid should show the selected primary job")
	for node in SkillGrid.job_nodes(&"archer", 1):
		if node["effect"] == SkillGrid.Effect.TECHNIQUE_PLACEHOLDER:
			game.skill_grid.cursor_position = node["position"]
			game.skill_grid._refresh()
			_check(game.skill_grid.details.text.contains("not yet implemented"), "Placeholder details must explain why it is unavailable")
			_press(&"action_confirm")
			_check(stats.skill_points == 5 and node["id"] not in stats.learned_skill_ids, "A placeholder must not spend SP")
			break
	game.skill_grid.cursor_position = Vector2i.ZERO
	stats.secondary_job = &"knight"
	game.skill_grid._refresh()
	_check(game.skill_grid.subheading.text.contains("Jobs: Archer / Knight"), "Grid should show both selected jobs")
	_check(game.skill_grid.details.text.contains("Both job slots are selected"), "Portrait should explain when both jobs are selected")
	stats.primary_job = &""
	stats.secondary_job = &""
	game.skill_grid._refresh()
	stats.primary_job = &"green_mage"
	var magic_node: Dictionary = {}
	for node in SkillGrid.job_nodes(&"green_mage", 1):
		if node["effect"] == SkillGrid.Effect.MAGIC_STRENGTH:
			magic_node = node
			break
	game.skill_grid.cursor_position = magic_node["position"]
	game.skill_grid._refresh()
	_check(game.skill_grid.details.text.contains("MAG +2%") and game.skill_grid.details.text.contains("all damage spells"), "Magic node UI should describe the global MAG bonus")
	game.skill_grid.cursor_position = SkillGrid.core_node(&"mag_1")["position"]
	game.skill_grid._refresh()
	_check(game.skill_grid.details.text.contains("MAG +2") and not game.skill_grid.details.text.contains("MAG +2%"), "Flat MAG must be distinguished from the percentage bonus")
	_test_spell_descriptions()
	stats.primary_job = &""
	game.skill_grid.cursor_position = Vector2i.ZERO
	game.skill_grid._refresh()
	await process_frame
	await process_frame
	_check(game.skill_grid.canvas.size.x >= 540 and game.skill_grid.canvas.size.y >= 440, "Grid must have enough space to draw its hexes")
	_check(_navigate_to(Vector2i(2, 0)), "Outer node should be navigable before learning")
	_check(game.skill_grid.details.text.contains("Locked"), "Non-adjacent nodes should explain why they are locked")
	_press(&"action_confirm")
	_check(game.party[0].stats.skill_points == 5, "Locked skills must not spend SP")
	game.party[0].stats.skill_points = 0
	_check(_navigate_to(Vector2i(1, 0)), "First-ring node should be navigable")
	_check(game.skill_grid.details.text.contains("Not enough SP"), "Unaffordable nodes should explain why they cannot be learned")
	_press(&"action_confirm")
	_check(game.party[0].stats.learned_skill_ids.is_empty(), "Unaffordable skills must not be learned")
	game.party[0].stats.skill_points = 5
	for node in SkillGrid.core_nodes():
		game.skill_grid.cursor_position = Vector2i.ZERO
		_check(_navigate_to(node["position"]), "Grid node must be reachable with directional input: %s" % node["id"])
	game.skill_grid.cursor_position = Vector2i.ZERO
	var wasd := InputEventKey.new()
	wasd.physical_keycode = KEY_D
	wasd.pressed = true
	game._input(wasd)
	_check(game.skill_grid.cursor_position == Vector2i.ZERO, "WASD should not navigate the skill grid")
	var left_stick := InputEventJoypadMotion.new()
	left_stick.axis = JOY_AXIS_LEFT_X
	left_stick.axis_value = 1.0
	game._input(left_stick)
	_check(game.skill_grid.cursor_position == Vector2i.ZERO, "Left stick should not navigate the skill grid")
	var dpad := InputEventJoypadButton.new()
	dpad.button_index = JOY_BUTTON_DPAD_RIGHT
	dpad.pressed = true
	game._input(dpad)
	_check(game.skill_grid.cursor_position == Vector2i(1, 0), "D-pad right should move to the adjacent hex")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_LEFT
	key.pressed = true
	game._input(key)
	_check(game.skill_grid.cursor_position == Vector2i.ZERO, "Arrow key should move back to the portrait")

func _test_spell_descriptions() -> void:
	var stats := game.party[0].stats
	var cases := [
		[&"red_mage", &"pyre", ["Tier 1", "Single enemy", "Fire damage", "MP: 6", "Cost: 2 SP"]],
		[&"red_mage", &"pyrom", ["Tier 4", "Multiple enemies", "Fire damage", "MP: 44", "Cost: 8 SP"]],
		[&"red_mage", &"astra", ["Tier 1", "Non-elemental damage"]],
		[&"green_mage", &"curara", ["Tier 2", "Single living ally", "50% of maximum HP", "MP: 12"]],
		[&"green_mage", &"arise", ["Standalone spell", "Single KO ally", "Revives with 25%", "MP: 18"]],
		[&"green_mage", &"shell", ["Standalone spell", "defense by 1.5x", "30 seconds"]],
		[&"blue_mage", &"darkness", ["Single enemy", "weapon attacks", "30 seconds"]],
		[&"blue_mage", &"sleep", ["Single enemy", "until hit by a weapon attack", "30 seconds"]],
	]
	for test_case in cases:
		stats.primary_job = test_case[0]
		var found := false
		for node in SkillGrid.job_nodes(stats.primary_job, 1):
			if node.get("spell_id") == test_case[1]:
				found = true
				game.skill_grid.cursor_position = node["position"]
				game.skill_grid._refresh()
				for text in test_case[2]:
					_check(game.skill_grid.details.text.contains(text), "%s description must contain %s" % [test_case[1], text])
				break
		_check(found, "Spell node %s must exist" % test_case[1])

func _test_purchases_and_inventory() -> void:
	for index in range(game.party.size()):
		var member := game.party[index]
		_learn(&"hp_1")
		_check(member.stats.max_hp == 110 and member.stats.current_hp == 100, "HP skill must not heal")
		_learn(&"revive_capacity")
		_check(game.items["revive"]["max"] == 2 + index, "Party capacity must include each character once")
		_check(game.items["revive"]["count"] == 1, "Capacity purchase must not immediately replenish")
		_learn(&"revive_capacity")
		_check(game.items["revive"]["max"] == 2 + index, "Repeated purchase must not duplicate capacity")
		if index < game.party.size() - 1:
			_press(&"tactics_next_char")
			_check(game.skill_grid.character_index == index + 1, "Should switch character in the grid")
	_press(&"tactics_next_char")
	_check(game.skill_grid.character_index == 0, "Character selection should wrap")
	var hero_stats := game.party[0].stats
	hero_stats.level = 5
	hero_stats.skill_points = 100
	game.skill_grid.cursor_position = Vector2i.ZERO
	_press(&"action_confirm")
	_check(game.skill_grid.job_picker_slot == 1, "Portrait should open primary-job selection at level 5")
	_press(&"menu_right")
	_press(&"menu_right")
	_press(&"action_confirm")
	_check(hero_stats.primary_job == &"archer", "Job picker should allow selecting Archer")
	_check(hero_stats.weapon_name == "Bow" and hero_stats.weapon_range == 12.0, "Primary job selection should apply its weapon mapping")
	_check(game.skill_grid.canvas._visible_nodes().size() == 54, "Primary job selection should reveal its 36-cell half")
	hero_stats.level = 20
	game.skill_grid.cursor_position = Vector2i.ZERO
	_press(&"action_confirm")
	_check(game.skill_grid.job_picker_slot == 2, "Portrait should open secondary-job selection at level 20")
	_press(&"action_confirm")
	_check(hero_stats.secondary_job == &"knight", "A different secondary job should be selectable")
	_check(hero_stats.weapon_name == "Bow" and game.skill_grid.canvas._visible_nodes().size() == 90, "Secondary job should reveal its half without replacing the primary weapon")
	game._refresh_item_capacities()
	_check(game.items["revive"]["max"] == 4 and game.items["potion"]["max"] == 3, "Capacity recalculation must be idempotent and item-specific")
	game.character_info._process(0.0)
	var hp_bar := game.character_info._find_child_recursive(game.character_info.rows[0], "HPBar") as GoBar
	_check(hp_bar.maximum() == 110 and hp_bar.value() == 100, "HP bar must use the upgraded maximum")

	var stats := game.party[0].stats
	stats.skill_points = 10000
	for id in [&"mp_1", &"str_1", &"def_1", &"agl_1", &"lck_1", &"tactic_1", &"tactic_2", &"tactic_3", &"potion_capacity", &"hi_potion_capacity"]:
		_learn(id)
		_check(id in stats.learned_skill_ids, "Grid should purchase %s" % id)
	game.character_info._process(0.0)
	var mp_bar := game.character_info._find_child_recursive(game.character_info.rows[0], "MPBar") as GoBar
	_check(mp_bar.maximum() == 55 and mp_bar.value() == 50, "MP bar must use the upgraded maximum")
	for slot in [1, 2]:
		var job_nodes := stats._selected_job_nodes(slot)
		var changed := true
		while changed:
			changed = false
			for node in job_nodes:
				if node["effect"] in [SkillGrid.Effect.TACTIC_SLOT, SkillGrid.Effect.INFUSION_SLOT, SkillGrid.Effect.TECHNIQUE_PLACEHOLDER]:
					continue
				if stats.skill_status(node["id"]) == CharacterStats.SkillResult.OK:
					stats.learn_skill(node["id"])
					changed = true
		for node in job_nodes:
			if node["effect"] == SkillGrid.Effect.TACTIC_SLOT:
				_learn(node["id"])
				_check(node["id"] in stats.learned_skill_ids, "Job tactic node should be purchasable through the grid")
	_check(game.party[0].tactics.size() == 10, "Tactic upgrades should create usable rows immediately")
	_check(game.party[0].tactics[0].enabled and game.party[0].tactics[0].action == Tactic.Action.ATTACK, "Existing tactics must be preserved")
	_check(game.items["potion"]["max"] == 4 and game.items["hi_potion"]["max"] == 2, "All item node types should update their respective maximum")

func _test_tactics_and_return() -> void:
	_press(&"action_cancel")
	_check(game.game_state == GameManager.GameState.MAIN_MENU and paused, "Closing Skills must return to the paused main menu")
	_check(game.main_menu.selected_index == game.main_menu.entries.find("Skills"), "Returning should retain the Skills menu selection")
	_press(&"menu_up")
	_press(&"action_confirm")
	_check(game.game_state == GameManager.GameState.TACTICS_EDITOR and paused, "Tactics editor should remain accessible")
	_check(game.tactics_editor.grid_container.get_child_count() == 10, "Editor should display all unlocked rows")
	_press(&"menu_up")
	_check(game.tactics_editor.cursor_row == 9, "Up from first row should wrap to the tenth row")
	_press(&"action_confirm")
	_check(game.party[0].tactics[9].enabled, "The tenth tactics row must be editable")
	_press(&"tactics_next_char")
	_check(game.tactics_editor.cursor_row == 4 and game.tactics_editor.grid_container.get_child_count() == 5, "Switching to fewer rows must clamp the cursor")
	_press(&"tactics_prev_char")
	_check(game.party[0].tactics[9].enabled and game.tactics_editor.grid_container.get_child_count() == 10, "Switching characters must preserve configured rows")
	for i in range(5):
		_press(&"menu_down")
	_press(&"menu_right")
	_press(&"action_confirm")
	_press(&"menu_down")
	_press(&"menu_down")
	_press(&"action_confirm")
	_press(&"menu_right")
	_press(&"action_confirm")
	_press(&"menu_down")
	_press(&"action_confirm")
	_check(game.party[0].tactics[9].condition == Tactic.Condition.ENEMY_CLOSEST and game.party[0].tactics[9].action == Tactic.Action.ATTACK, "The tenth row's condition and action must be selectable")
	game.party[0].tactics[0].enabled = false
	var result := TacticsEngine.evaluate(game.party[0], game.party[0].tactics, game.party, game.enemies, game.party[0], game.items)
	_check(result.get("action") == "attack", "Unlocked tactics rows must be evaluated")
	_press(&"action_cancel")
	_check(game.game_state == GameManager.GameState.MAIN_MENU and paused, "Closing tactics should return to the main menu")
	_press(&"action_cancel")
	_check(game.game_state == GameManager.GameState.NORMAL and not paused, "Closing tactics should resume play")
	game._advance_stage()
	_check(game.items["revive"]["max"] == 4 and game.items["revive"]["count"] == 4, "Arena replenishment must use upgraded capacity")
	_check(game.items["potion"]["count"] == 4 and game.items["hi_potion"]["count"] == 2, "Replenishment should use each upgraded item maximum")
	game.items["revive"]["count"] = 0
	game._finish_game_over()
	_check(game.items["revive"]["count"] == 4 and game.items["revive"]["max"] == 4, "Game-over replenishment must preserve capacity upgrades")
