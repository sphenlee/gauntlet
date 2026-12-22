extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _press(target: Node, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	target.handle_input(event)

func _selected(label: Label) -> bool:
	return (label.get_node("SelectionChevron") as Control).visible

func _indicator_fits(label: Label) -> bool:
	var icon := label.get_node("SelectionChevron") as Control
	return icon.size.x > 0 and icon.size.y > 0 and label.get_global_rect().encloses(icon.get_global_rect())

func _run() -> void:
	var game := GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)

	game.main_menu.open_menu()
	await process_frame
	await process_frame
	var first := game.main_menu.list.get_child(0) as Label
	var second := game.main_menu.list.get_child(1) as Label
	var first_width := first.size.x
	_check(first.text == "Tactics" and second.text == "Skills" and _selected(first), "Main menu should show an independent chevron without changing text")
	_check(_indicator_fits(first), "Chevron should be laid out inside the reserved space")
	_press(game.main_menu, &"menu_down")
	await process_frame
	await process_frame
	_check(first.text == "Tactics" and second.text == "Skills" and not _selected(first) and _selected(second), "Main menu chevron should follow selection")
	_check(is_equal_approx(first.size.x, first_width), "Main menu width should not change when moving selection")

	game.main_menu.close_menu()
	game.command_menu.open_menu()
	var items: Array[Dictionary] = []
	for i in range(12):
		items.append({"name": "A particularly long option outside the initial viewport" if i == 11 else "Item %d" % i, "count": 1})
	items[1]["disabled"] = true
	game.command_menu.open_submenu(items)
	await process_frame
	await process_frame
	var menu_width := game.command_menu.size.x
	first = game.command_menu.list.get_child(0) as Label
	first_width = first.size.x
	_press(game.command_menu, &"menu_down")
	_check((game.command_menu.list.get_child(1) as Label).text == "Item 1 x1", "Disabled item text should remain unchanged")
	_check((game.command_menu.list.get_child(1) as Label).get_theme_color("font_color") == GoUi.color(GoTheme.MUTED), "Disabled items should use the theme's muted ink")
	_check(_selected(game.command_menu.list.get_child(1) as Label), "Disabled items should still show the selection chevron")
	for i in range(10):
		_press(game.command_menu, &"menu_down")
	await process_frame
	await process_frame
	var last := game.command_menu.list.get_child(11) as Label
	_check(_selected(last) and not _selected(first), "Chevron should follow selection through a scrolling submenu")
	_check(is_equal_approx(game.command_menu.size.x, menu_width) and is_equal_approx(last.size.x, first_width), "Scrolling should not change menu or item widths")
	game.command_menu.lock_selection()
	_check((last.get_node("SelectionLock") as Control).visible and _selected(last), "Locked commands should keep the chevron and show a lock icon")

	game.character_info.selected_index = 1
	game.character_info._process(0.0)
	var member := game.character_info._find_child_recursive(game.character_info.rows[1], "NameLabel") as Label
	_check(member.text == game.party[1].stats.character_name and _selected(member), "Party targeting should show a chevron without changing the name")
	game.character_info.selected_index = -1
	game.character_info._process(0.0)
	_check(not _selected(member), "Party targeting chevron should disappear when targeting ends")

	game.tactics_editor.open_editor()
	var row := game.tactics_editor.grid_container.get_child(0).get_child(0).get_child(0) as HBoxContainer
	first = row.get_child(0) as Label
	second = row.get_child(1) as Label
	var first_text := first.text
	_press(game.tactics_editor, &"menu_right")
	_check(first.text == first_text and not _selected(first) and _selected(second), "Tactics grid chevron should move without changing cell text")
	_press(game.tactics_editor, &"action_confirm")
	first = game.tactics_editor.picker_list.get_child(0) as Label
	second = game.tactics_editor.picker_list.get_child(1) as Label
	first_text = first.text
	_press(game.tactics_editor, &"menu_down")
	_check(first.text == first_text and not _selected(first) and _selected(second), "Tactics picker chevron should move without changing option text")

	game.save_picker.visible = true
	game.save_picker.refresh()
	await process_frame
	await process_frame
	first = game.save_picker.listing.get_child(0) as Label
	second = game.save_picker.listing.get_child(1) as Label
	first_text = first.text
	_check(_indicator_fits(first), "Save picker chevron should fit alongside the slot text")
	_check(game.save_picker.get_global_rect().end.y <= root.get_visible_rect().end.y, "Save slots should fit on screen")
	_press(game.save_picker, &"menu_down")
	_check(first.text == first_text and not _selected(first) and _selected(second), "Save picker chevron should move without changing slot text")

	game.queue_free()
	paused = false
	if failures == 0:
		print("Selection chevron UI tests passed")
		quit(0)
	else:
		push_error("%d selection chevron UI test(s) failed" % failures)
		quit(1)
