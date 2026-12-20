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

	_check(game.item_stock.text == "Potion 3/3\nHi-Potion 1/1\nRevive 1/1", "Initial stock should show every item")
	var stock_panel := game.item_stock.get_parent() as Control
	_check(stock_panel.get_global_rect().end.x <= game.character_info.get_global_rect().position.x, "Stock must be to the left of character info")

	game.party[0].stats.current_hp = 25
	game.pending_item_id = "potion"
	game._use_item_on_party_member(0)
	_check(is_equal_approx(game.party[0].charge_duration, 0.45), "Manual item use should charge for 0.45 seconds")
	game.party[0].cancel_charge()
	await process_frame
	await process_frame
	_check(game.item_stock.text.contains("Potion 2/3"), "Manual item use should update the stock")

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
	_check(game.item_stock.text.contains("Potion 1/3"), "Tactic item use should update the stock")

	game.main_menu.open_menu()
	game._set_game_state(GameManager.GameState.MAIN_MENU)
	game.items["hi_potion"]["count"] = 0
	await process_frame
	await process_frame
	_check(game.item_stock.text.contains("Hi-Potion 0/1"), "Stock should update while menus pause the game")
	game.main_menu.close_menu()

	var stats := game.party[0].stats
	stats.skill_points = 5
	_check(stats.learn_skill(&"hp_1") == CharacterStats.SkillResult.OK, "HP skill should be learnable")
	_check(stats.learn_skill(&"revive_capacity") == CharacterStats.SkillResult.OK, "Revive capacity skill should be learnable")
	game._on_skill_learned(game.party[0])
	await process_frame
	await process_frame
	_check(game.item_stock.text.contains("Revive 1/2"), "Stock should show the upgraded maximum without replenishing")
	game._advance_stage()
	await process_frame
	await process_frame
	_check(game.item_stock.text.contains("Potion 3/3") and game.item_stock.text.contains("Revive 2/2"), "Arena replenishment should update the stock")
	game.items["revive"]["count"] = 0
	game._finish_game_over()
	await process_frame
	await process_frame
	_check(game.item_stock.text.contains("Revive 2/2"), "Game-over replenishment should update the stock")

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
