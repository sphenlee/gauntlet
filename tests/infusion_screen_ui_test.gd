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

func _button(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	game._input(event)

func _key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	game._input(event)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(1280, 720)
	game = GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	await process_frame
	var hero := game.party[0].stats
	hero.level = 5
	hero.select_job(1, &"knight")
	game.infusion_inventory.add(&"strength")
	game.infusion_inventory.add(&"fire")
	_button(JOY_BUTTON_Y)
	for index in range(3):
		_button(JOY_BUTTON_DPAD_DOWN)
	_button(JOY_BUTTON_A)
	await process_frame
	await process_frame
	var screen := game.infusion_screen
	_check(game.game_state == GameManager.GameState.INFUSION_SCREEN and paused, "Infusion screen should open from the paused menu")
	_check(screen.equipment_grid.slot_count == 2 and screen.inventory_grid.slot_count == 2, "Grids should show weapon slots and owned types")
	_check(screen.inventory_grid.cell(0).get("icon") == GoIconSet.SWORD and screen.inventory_grid.cell(1).get("icon") == GoGameIcons.FLAME, "Inventory should show matching infusion icons")
	_check(screen.inventory_details.text.contains("+10%"), "Selected infusion should show its effect")
	var problems := GoStyle.audit_layout(screen)
	_check(problems.is_empty(), "Infusion screen should fit its layout: %s" % str(problems))

	_check(screen.focus == InfusionScreen.Focus.WEAPON and screen.inventory_grid.selected == -1, "The weapon grid should receive initial focus")
	_button(JOY_BUTTON_A)
	_check(screen.focus == InfusionScreen.Focus.EQUIP_PICKER and screen.inventory_grid.selected == 0 and hero.equipped_infusions[0] == &"", "Confirm should open the inventory without equipping")
	_check(screen.inventory_heading.text == "SELECT INFUSION" and screen.equipment_heading.text == "TARGET SLOT", "Headings should distinguish the active inventory from the target slot")
	_button(JOY_BUTTON_DPAD_RIGHT)
	_check(screen.item_index == 1 and screen.inventory_details.text.contains("Fire"), "D-pad should move between inventory icons")
	_button(JOY_BUTTON_B)
	_check(screen.focus == InfusionScreen.Focus.WEAPON and hero.equipped_infusions[0] == &"", "Cancel should return to the selected weapon slot without changing equipment")
	_button(JOY_BUTTON_A)
	_button(JOY_BUTTON_A)
	_check(hero.equipped_infusions[0] == &"fire" and game.infusion_inventory.get_count(&"fire") == 0, "Controller should equip the chosen, non-first inventory item")
	_button(JOY_BUTTON_A)
	_button(JOY_BUTTON_A)
	_check(hero.equipped_infusions[0] == &"strength" and game.infusion_inventory.get_count(&"strength") == 0, "Controller confirm should equip from inventory")
	_check(screen.focus == InfusionScreen.Focus.WEAPON and screen.inventory_grid.selected == -1, "Equipping should return focus to the weapon")
	_check(screen.inventory_details.text.contains("Fire") and screen.equipped_details.text.contains("Strength"), "Details should refresh after equipping")
	_button(JOY_BUTTON_A)
	_button(JOY_BUTTON_A)
	_check(hero.equipped_infusions[0] == &"fire" and game.infusion_inventory.get_count(&"strength") == 1, "Replacing an infusion should return the previous copy")
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_check(hero.equipped_infusions[0] == &"strength" and game.infusion_inventory.get_count(&"fire") == 1, "Keyboard confirm should replace an equipped infusion")
	_button(JOY_BUTTON_DPAD_RIGHT)
	_button(JOY_BUTTON_A)
	_button(JOY_BUTTON_B)
	_check(screen.focus == InfusionScreen.Focus.WEAPON and screen.slot_index == 1 and hero.equipped_infusions[1] == &"", "Cancelling should retain the selected target slot")
	_button(JOY_BUTTON_A)
	_button(JOY_BUTTON_A)
	_check(hero.equipped_infusions[1] == &"fire" and screen.inventory_grid.selected == -1, "Controller should select a second slot and equip the last item")
	_button(JOY_BUTTON_A)
	_check(screen.focus == InfusionScreen.Focus.WEAPON and hero.equipped_infusions[1] == &"fire" and screen.status_label.text.contains("No infusions"), "Confirm with an empty inventory must not remove equipment or open a picker")
	_button(JOY_BUTTON_X)
	_check(hero.equipped_infusions[1] == &"" and game.infusion_inventory.get_count(&"fire") == 1, "Square should remove and return the selected infusion")
	_check(screen.visible and paused, "Remove must not close the screen")
	_button(JOY_BUTTON_A)
	_button(JOY_BUTTON_A)
	_key(KEY_R)
	_check(hero.equipped_infusions[1] == &"" and game.infusion_inventory.get_count(&"fire") == 1, "R should also remove the selected infusion")
	_button(JOY_BUTTON_A)
	_button(JOY_BUTTON_A)
	_button(JOY_BUTTON_DPAD_LEFT)
	_button(JOY_BUTTON_A)
	_check(hero.equipped_infusions[0] == &"strength", "Confirm with no inventory should not replace equipment")
	_button(JOY_BUTTON_X)
	_check(hero.equipped_infusions[0] == &"" and hero.equipped_infusions[1] == &"fire", "Removal should leave other slot positions intact")

	var data := game.saves.capture(1, 0, game.party, game.items, game.infusion_inventory)
	var result := game.saves.validate(data)
	_check(result["ok"] and result["characters"][0]["stats"].equipped_infusions == [&"", &"fire"], "Checkpoint must preserve an empty slot before an equipped infusion")
	_button(JOY_BUTTON_DPAD_RIGHT)
	_button(JOY_BUTTON_RIGHT_SHOULDER)
	_check(screen.character_index == 1 and screen.equipment_grid.slot_count == 1 and screen.slot_index == 0, "Switching characters should clamp the selected slot")
	for id in InfusionInventory.IDS:
		if game.infusion_inventory.get_count(id) == 0:
			game.infusion_inventory.add(id)
		_check(GoUi.icons().has_icon(InfusionScreen.INFUSION_ICONS[id]), "Each infusion icon must exist: %s" % id)
	screen._refresh()
	await process_frame
	await process_frame
	problems = GoStyle.audit_layout(screen)
	_check(problems.is_empty(), "A full infusion inventory should fit its layout: %s" % str(problems))
	_button(JOY_BUTTON_A)
	await process_frame
	await process_frame
	problems = GoStyle.audit_layout(screen)
	_check(problems.is_empty(), "The active infusion picker should fit its layout: %s" % str(problems))
	var origin := screen.inventory_grid.slot(screen.item_index).position
	_button(JOY_BUTTON_DPAD_RIGHT)
	_check(screen.inventory_grid.slot(screen.item_index).position.x > origin.x, "Right should move to the next inventory column")
	var upper := screen.inventory_grid.slot(screen.item_index).position
	_button(JOY_BUTTON_DPAD_DOWN)
	_check(screen.inventory_grid.slot(screen.item_index).position.y > upper.y, "Down should move to the next inventory row")
	_button(JOY_BUTTON_DPAD_UP)
	_check(screen.inventory_grid.slot(screen.item_index).position == upper, "Up should return to the previous inventory row")
	_button(JOY_BUTTON_DPAD_LEFT)
	var visited := {screen.item_index: true}
	var move_right := true
	for step in range(30):
		var before := screen.item_index
		_button(JOY_BUTTON_DPAD_RIGHT if move_right else JOY_BUTTON_DPAD_LEFT)
		if screen.item_index == before:
			_button(JOY_BUTTON_DPAD_DOWN)
			if screen.item_index == before:
				break
			move_right = not move_right
		visited[screen.item_index] = true
	_check(visited.size() == InfusionInventory.IDS.size(), "Controller navigation should reach every inventory infusion")
	_key(KEY_BACKSPACE)
	_button(JOY_BUTTON_DPAD_RIGHT)
	_check(screen.focus == InfusionScreen.Focus.INVENTORY and not game.party[1].stats.equipped_infusions.has(&"strength"), "Right of the last weapon slot should browse inventory without selecting equipment")
	_button(JOY_BUTTON_A)
	_check(game.party[1].stats.equipped_infusions.is_empty(), "Confirming while browsing must not equip an infusion")
	screen.item_index = 0
	game.infusion_inventory.add(&"strength", 2)
	screen._refresh()
	_button(JOY_BUTTON_X)
	_check(screen.dialogs.is_open() and screen.dialogs is GoDialogs, "Fusion should open a gohud dialog")
	await process_frame
	await process_frame
	var dialog_body := screen.dialogs._body
	_check(dialog_body.text.contains("3x Strength") and dialog_body.text.contains("T2") and dialog_body.text.contains("cannot be undone"), "The dialog should describe the recipe and irreversible result")
	var cancel := InputEventJoypadButton.new()
	cancel.button_index = JOY_BUTTON_B
	cancel.pressed = true
	root.push_input(cancel)
	cancel.pressed = false
	root.push_input(cancel)
	_check(not screen.dialogs.is_open() and screen.focus == InfusionScreen.Focus.INVENTORY and game.infusion_inventory.get_count(&"strength") == 3, "Cancelling the dialog must leave inventory and focus unchanged")
	_button(JOY_BUTTON_X)
	await process_frame
	await process_frame
	var yes := InputEventJoypadButton.new()
	yes.button_index = JOY_BUTTON_A
	yes.pressed = true
	root.push_input(yes)
	await process_frame
	yes.pressed = false
	root.push_input(yes)
	await process_frame
	_check(not screen.dialogs.is_open() and game.infusion_inventory.get_count(&"strength") == 0 and game.infusion_inventory.get_count(&"strength_t2") == 1, "Controller confirmation should fuse without equipping")
	_check(game.party[1].stats.equipped_infusions.is_empty(), "Fusion from the inventory must not equip anything")
	_button(JOY_BUTTON_X)
	_check(not screen.dialogs.is_open() and screen.status_label.text.contains("three"), "Insufficient copies must not open the confirmation")
	for id in InfusionInventory.all_ids():
		if game.infusion_inventory.get_count(id) == 0:
			game.infusion_inventory.add(id)
	screen._refresh()
	await process_frame
	await process_frame
	_check(screen.inventory_grid.slot_count == 36, "All three tiers should appear together in the inventory")
	var t2_index := screen.owned_ids().find(&"strength_t2")
	var t3_index := screen.owned_ids().find(&"strength_t3")
	_check(t2_index >= 0 and t3_index >= 0 and screen.inventory_grid.slot(t2_index).shortcut_label == "T2" and screen.inventory_grid.slot(t3_index).shortcut_label == "T3", "Upgraded slots should show their tiers")
	screen.item_index = t3_index
	screen._refresh()
	_button(JOY_BUTTON_X)
	_check(not screen.dialogs.is_open() and screen.status_label.text.contains("Tier 3"), "Maximum-tier infusions cannot be fused")
	await process_frame
	await process_frame
	for step in range(10):
		var before := screen.item_index
		_button(JOY_BUTTON_DPAD_DOWN)
		if screen.item_index == before:
			break
	await process_frame
	await process_frame
	_check(screen.inventory_scroll.scroll_vertical > 0, "Selecting a lower inventory row should scroll it into view")
	var selected_rect := screen.inventory_grid.slot(screen.item_index).get_global_rect()
	var scroll_rect := screen.inventory_scroll.get_global_rect()
	_check(selected_rect.position.y >= scroll_rect.position.y and selected_rect.end.y <= scroll_rect.end.y, "The selected lower-tier slot should be fully visible")
	problems = GoStyle.audit_layout(screen)
	_check(problems.is_empty(), "All tiers should fit in the scrollable inventory: %s" % str(problems))
	_button(JOY_BUTTON_B)
	_button(JOY_BUTTON_A)
	screen.item_index = 0
	screen._refresh()
	await process_frame
	await process_frame
	var all_visited := {0: true}
	move_right = true
	for step in range(80):
		var before := screen.item_index
		_button(JOY_BUTTON_DPAD_RIGHT if move_right else JOY_BUTTON_DPAD_LEFT)
		if screen.item_index == before:
			_button(JOY_BUTTON_DPAD_DOWN)
			if screen.item_index == before:
				break
			move_right = not move_right
		all_visited[screen.item_index] = true
	_check(all_visited.size() == 36, "Controller navigation should reach every tier in the combined grid")
	_button(JOY_BUTTON_B)
	_button(JOY_BUTTON_DPAD_RIGHT)
	screen.item_index = 0
	screen._refresh()
	await process_frame
	await process_frame
	_check(screen.inventory_scroll.scroll_vertical == 0, "Returning to the first row should scroll to the top")
	_button(JOY_BUTTON_DPAD_LEFT)
	_check(screen.focus == InfusionScreen.Focus.WEAPON, "Left from the first inventory column should return to the weapon")
	_button(JOY_BUTTON_A)
	screen.item_index = screen.owned_ids().find(&"strength_t2")
	screen._refresh()
	_button(JOY_BUTTON_A)
	_check(game.party[1].stats.equipped_infusions[0] == &"strength_t2" and screen.equipment_grid.slot(0).shortcut_label == "T2", "An upgraded infusion should remain equippable")
	_button(JOY_BUTTON_DPAD_RIGHT)
	screen.item_index = screen.owned_ids().find(&"fire")
	game.infusion_inventory.add(&"fire", 2)
	var existing_fire_t2 := game.infusion_inventory.get_count(&"fire_t2")
	screen._refresh()
	_key(KEY_R)
	_check(screen.dialogs.is_open(), "Keyboard fusion should open the dialog")
	await process_frame
	await process_frame
	var back := InputEventKey.new()
	back.keycode = KEY_BACKSPACE
	back.physical_keycode = KEY_BACKSPACE
	back.pressed = true
	root.push_input(back)
	back.pressed = false
	root.push_input(back)
	_check(not screen.dialogs.is_open() and screen.focus == InfusionScreen.Focus.INVENTORY and game.infusion_inventory.get_count(&"fire") == 3, "Backspace should cancel the dialog without leaving the inventory or consuming copies")
	_key(KEY_R)
	await process_frame
	await process_frame
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	enter.pressed = true
	root.push_input(enter)
	await process_frame
	enter.pressed = false
	root.push_input(enter)
	await process_frame
	_check(not screen.dialogs.is_open() and game.infusion_inventory.get_count(&"fire") == 0 and game.infusion_inventory.get_count(&"fire_t2") == existing_fire_t2 + 1, "Keyboard confirmation should fuse the selected infusion")
	_key(KEY_BACKSPACE)
	_check(screen.focus == InfusionScreen.Focus.WEAPON and screen.visible, "Backspace should cancel the inventory picker without closing the screen")
	_key(KEY_BACKSPACE)
	_check(game.game_state == GameManager.GameState.MAIN_MENU and paused, "Backspace should return to the menu without unpausing")
	_press(&"action_confirm")
	_button(JOY_BUTTON_B)
	_check(game.game_state == GameManager.GameState.MAIN_MENU and paused, "Circle should return to the menu")
	_press(&"action_cancel")
	_check(not paused, "Closing the main menu should resume gameplay")
	game.queue_free()
	if failures == 0:
		print("Infusion screen UI tests passed")
		quit(0)
	else:
		push_error("%d infusion screen UI test(s) failed" % failures)
		quit(1)
