extends SceneTree

var failures := 0
var game: GameManager

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	game = GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	await process_frame
	await process_frame

	_check_stock("potion", "3/3", false)
	_check_stock("hi_potion", "1/1", false)
	_check_stock("revive", "1/1", false)
	for pair in [["potion", GoIconSet.POTION], ["hi_potion", GoGameIcons.FLASK], ["revive", GoIconSet.HEART]]:
		var slot := game.item_slots[pair[0]] as GoSlot
		var count := game.item_stock_counts[pair[0]] as Label
		_check(slot.icon_name == pair[1] and GoUi.icons().texture(slot.icon_name) != null, "%s should have its requested icon" % pair[0])
		_check(slot.get_node("Face/IconSlot").get_child_count() == 1, "%s icon should be built into its slot" % pair[0])
		_check(count.get_global_rect().position.y >= slot.get_global_rect().end.y, "%s count should appear below its icon" % pair[0])
		_check(slot.mouse_filter == Control.MOUSE_FILTER_IGNORE and slot.focus_mode == Control.FOCUS_NONE, "HUD slots should not intercept gameplay input")
	var stock_panel := game.item_stock.get_parent() as Control
	_check(stock_panel.get_global_rect().end.x <= game.character_info.get_global_rect().position.x, "Stock must be to the left of character info")
	_check(stock_panel.get_global_rect().position.x >= 0 and stock_panel.get_global_rect().end.y <= root.get_visible_rect().end.y, "Stock slots should fit on screen")

	game.party[0].stats.current_hp = 25
	game.pending_item_id = "potion"
	game._use_item_on_party_member(0)
	_check(is_equal_approx(game.party[0].charge_duration, 0.45), "Manual item use should charge for 0.45 seconds")
	game.party[0].cancel_charge()
	await process_frame
	await process_frame
	_check_stock("potion", "2/3", false)

	for member in game.party:
		member.tactic_cooldown = 100.0
	var user := game.party[1]
	user.cancel_charge()
	user.tactic_cooldown = 0.0
	user.tactics[0].condition = Tactic.Condition.ALLY_HP_LT_50
	user.tactics[0].action = Tactic.Action.ITEM_POTION
	game._handle_tactics(0.0)
	await process_frame
	await process_frame
	_check_stock("potion", "1/3", false)

	game.main_menu.open_menu()
	game._set_game_state(GameManager.GameState.MAIN_MENU)
	game.items["hi_potion"]["count"] = 0
	await process_frame
	await process_frame
	_check_stock("hi_potion", "0/1", true)
	_check((game.item_slots["hi_potion"] as GoSlot).accessibility_name.contains("0/1"), "Disabled stock should expose the current and maximum counts")
	game.items["hi_potion"]["count"] = 1
	await process_frame
	await process_frame
	_check_stock("hi_potion", "1/1", false)
	game.main_menu.close_menu()

	var stats := game.party[0].stats
	stats.skill_points = 5
	_check(stats.learn_skill(&"hp_1") == CharacterStats.SkillResult.OK, "HP skill should be learnable")
	_check(stats.learn_skill(&"revive_capacity") == CharacterStats.SkillResult.OK, "Revive capacity skill should be learnable")
	game._on_skill_learned(game.party[0])
	await process_frame
	await process_frame
	_check_stock("revive", "1/2", false)
	game._advance_stage()
	await process_frame
	await process_frame
	_check_stock("potion", "3/3", false)
	_check_stock("revive", "2/2", false)
	game.items["revive"]["count"] = 0
	game._update_item_stock()
	_check_stock("revive", "0/2", true)
	game._finish_game_over()
	await process_frame
	await process_frame
	_check_stock("revive", "2/2", false)

	game.queue_free()
	if failures == 0:
		print("Item stock UI tests passed")
		quit(0)
	else:
		push_error("%d item stock UI test(s) failed" % failures)
		quit(1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _check_stock(item_id: String, expected: String, disabled: bool) -> void:
	var slot := game.item_slots[item_id] as GoSlot
	var count := game.item_stock_counts[item_id] as Label
	_check(count.text == expected and slot.disabled == disabled, "%s should show %s and disabled=%s" % [item_id, expected, disabled])
