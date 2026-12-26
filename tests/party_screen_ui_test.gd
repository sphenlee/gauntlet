extends SceneTree

var failures := 0
var game: GameManager

func _initialize() -> void:
	call_deferred("_run")

func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	game._input(event)

func _run() -> void:
	game = GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	await process_frame
	var hero := game.party[0].stats
	hero.current_hp = 25
	hero.current_mp = 17
	hero.experience = 10
	hero.skill_points = 9
	hero.primary_job = &"archer"
	hero.secondary_job = &"green_mage"
	hero.weapon_name = "Bow"
	hero.weapon_pow = 100
	hero.weapon_range = 12.0
	for node in SkillGrid.job_nodes(hero.primary_job, 1):
		if node["effect"] == SkillGrid.Effect.WEAPON_POWER:
			hero.learned_skill_ids.append(node["id"])
			break
	for node in SkillGrid.job_nodes(hero.secondary_job, 2):
		if node["effect"] == SkillGrid.Effect.MAGIC_STRENGTH:
			hero.learned_skill_ids.append(node["id"])
			break
	game.party[2].stats.magic = 37

	_press(&"open_main_menu")
	_press(&"menu_down")
	_press(&"menu_down")
	_press(&"action_confirm")
	await process_frame
	await process_frame
	var screen := game.party_screen
	_check(game.game_state == GameManager.GameState.PARTY_SCREEN and paused and screen.visible and not game.main_menu.visible, "Party should replace the menu without unpausing")
	_check(screen.header.text == "Party: Hero", "Party should open on the leader with only their name in the heading")
	_check(screen.level_sp.text.contains("Level 1") and screen.level_sp.text.contains("9 SP"), "Party should show level and SP")
	_check((screen.bars["HP"]["label"] as Label).text == "HP  25 / 100" and (screen.bars["HP"]["bar"] as GoBar).value() == 25, "Party should show current HP and maximum")
	_check((screen.bars["MP"]["bar"] as GoBar).value() == 17 and (screen.bars["EXP"]["bar"] as GoBar).value() == 10, "Party should show MP and EXP progress")
	_check(screen.jobs.text.contains("Archer") and screen.jobs.text.contains("Green Mage"), "Party should show both selected jobs")
	_check(screen.weapon.text.contains("Bow") and screen.weapon.text.contains("POW 102") and screen.weapon.text.contains("12.0") and screen.weapon.text.contains("Slots 2"), "Party should show effective weapon stats")
	_check(screen.stats_readout.text.contains("MAG %.2f" % hero.get_magic_power()), "Party should show effective MAG")
	_check(screen.radar is GoRadar and is_equal_approx(screen.radar.values["MAG"], hero.get_magic_power() / 40.0), "Radar should use effective MAG and the common party scale")
	_check(screen.scale_label.text.contains("40"), "Radar should show its outer-ring scale")
	_check(screen.radar.size.x >= 280 and screen.radar.size.y >= 280, "Radar should have space to render")
	var layout_problems := GoStyle.audit_layout(screen)
	_check(layout_problems.is_empty(), "Party screen should fit its layout: %s" % str(layout_problems))

	_press(&"tactics_prev_char")
	_check(screen.character_index == 2 and screen.header.text.contains("Mage"), "Previous character should wrap")
	_check(is_equal_approx(screen.radar.values["MAG"], 37.0 / 40.0), "Radar should refresh for the selected character on the same scale")
	_press(&"tactics_next_char")
	_check(screen.character_index == 0 and screen.header.text.contains("Hero"), "Next character should wrap")
	_press(&"action_cancel")
	_check(game.game_state == GameManager.GameState.MAIN_MENU and paused and game.main_menu.selected_index == 2, "Back should restore the paused menu and selection")
	_press(&"action_cancel")
	_check(game.game_state == GameManager.GameState.NORMAL and not paused, "Closing the main menu should resume gameplay")
	game.queue_free()
	if failures == 0:
		print("Party screen UI tests passed")
		quit(0)
	else:
		push_error("%d party screen UI test(s) failed" % failures)
		quit(1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
