extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _press(editor: TacticsEditor, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	editor.handle_input(event)

func _press_key(editor: TacticsEditor, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	editor.handle_input(event)

func _press_joypad_button(editor: TacticsEditor, button: int) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	editor.handle_input(event)

func _selection_visible(editor: TacticsEditor) -> bool:
	var option := editor.picker_list.get_child(editor.picker_index) as Control
	var viewport := editor.picker_scroll.get_global_rect()
	var rect := option.get_global_rect()
	return rect.position.y >= viewport.position.y - 1.0 and rect.end.y <= viewport.end.y + 1.0

func _column_rects(editor: TacticsEditor) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for cell in editor.column_header.get_children():
		rects.append((cell as Control).get_global_rect())
	return rects

func _tab_names(editor: TacticsEditor) -> Array[String]:
	var names: Array[String] = []
	for index in range(editor.picker_tabs.tab_bar.tab_count):
		names.append(editor.picker_tabs.tab_bar.get_tab_title(index))
	return names

func _check_columns(editor: TacticsEditor, expected: Array[Rect2]) -> void:
	for row in editor.grid_container.get_children():
		var cells := row.get_child(0).get_child(0)
		for i in range(expected.size()):
			var rect := (cells.get_child(i) as Control).get_global_rect()
			_check(absf(rect.position.x - expected[i].position.x) < 1.0 and absf(rect.size.x - expected[i].size.x) < 1.0, "Each tactics cell should align with its header")
	var actual := _column_rects(editor)
	for i in range(expected.size()):
		_check(absf(actual[i].position.x - expected[i].position.x) < 1.0 and absf(actual[i].size.x - expected[i].size.x) < 1.0, "Opening a picker should not move or resize tactics columns")

func _run() -> void:
	var game := GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	var editor := game.tactics_editor
	editor.open_editor()
	await process_frame
	await process_frame
	var columns := _column_rects(editor)
	_check_columns(editor, columns)
	var toggle := editor.grid_container.get_child(0).get_child(0).get_child(0).get_child(0) as Label
	var icon := toggle.get_node("ToggleIcon") as TextureRect
	_check(toggle.text.is_empty() and icon.texture == GoUi.icons().texture(GoIconSet.CHECK) and toggle.tooltip_text == "Enabled", "An enabled tactic should show the enabled icon")
	_press(editor, &"action_confirm")
	toggle = editor.grid_container.get_child(0).get_child(0).get_child(0).get_child(0) as Label
	icon = toggle.get_node("ToggleIcon") as TextureRect
	_check(toggle.text.is_empty() and icon.texture == GoUi.icons().texture(GoIconSet.CLOSE) and toggle.tooltip_text == "Disabled", "A disabled tactic should show the disabled icon")
	_press(editor, &"action_confirm")
	_check(editor.swap_hint_label.get_global_rect().end.y <= editor.get_global_rect().end.y and editor.swap_hint_label.get_global_rect().position.y > editor.grid_container.get_global_rect().end.y, "Controller and keyboard hints should be at the bottom of the editor")
	for mapping in ["D-pad", "arrows", "X / Enter", "□ / S", "L1/R1 / Q/E", "Circle / Backspace"]:
		_check(editor.swap_hint_label.text.contains(mapping), "The footer should show the %s mapping" % mapping)
	editor.cursor_col = TacticsEditor.Column.CONDITION
	_press(editor, &"action_confirm")
	await process_frame
	await process_frame
	_check_columns(editor, columns)
	_check(editor.picker_panel.get_global_rect().position.x >= editor.grid_container.get_global_rect().end.x, "Condition picker should be to the right of the tactics rows")
	_check(editor.picker_tabs is GoTabView, "Picker categories should use the gohud tab view")
	_check(_tab_names(editor) == ["None / Ally", "Enemy", "Elements"], "Condition picker should group choices into ally, enemy, and element tabs")
	while editor.picker_tabs.current() != 2:
		_press(editor, &"menu_right")
	_press(editor, &"menu_left")
	_check(editor.picker_tabs.current() == 1, "Left D-pad should switch to the previous condition tab")
	_press(editor, &"menu_right")
	_check(editor.picker_tabs.current() == 2, "Right D-pad should switch to the next condition tab")
	var fire_index := editor.picker_options.find(Tactic.Condition.ENEMY_WEAK_TO_FIRE)
	for i in range(fire_index):
		_press(editor, &"menu_down")
	await process_frame
	await process_frame
	_check(editor.picker_list.get_child(fire_index).text.contains("Enemy - Weak to Fire") and _selection_visible(editor), "Weakness condition should be visible in the scrolling picker")
	_press(editor, &"action_confirm")
	_check(game.party[0].tactics[0].condition == Tactic.Condition.ENEMY_WEAK_TO_FIRE and game.party[0].tactics[0].enabled, "Choosing a weakness should configure and enable the tactic")
	_press(editor, &"action_confirm")
	_check(editor.picker_tabs.current() == 2, "Reopening the picker should stay on the selected condition tab")
	_press(editor, &"menu_up")
	await process_frame
	await process_frame
	_check(_selection_visible(editor), "Wrapping to the last condition should keep it visible")
	_press(editor, &"action_cancel")

	var new_conditions: Array = Tactic.VULNERABLE_ELEMENTS.keys()
	new_conditions.append_array([Tactic.Condition.ENEMY_HIGHEST_HP, Tactic.Condition.ENEMY_LOWEST_HP, Tactic.Condition.ENEMY_SLEEPING, Tactic.Condition.ENEMY_BLINDED, Tactic.Condition.ENEMY_NOT_SLEEPING])
	for condition in new_conditions:
		_check(Tactic.condition_is_enemy(condition), "New condition should be classified as an enemy condition")
		_press(editor, &"action_confirm")
		var index := editor.picker_options.find(condition)
		var tabs_checked := 0
		while index < 0 and tabs_checked < editor.picker_tabs.tab_bar.tab_count:
			_press(editor, &"menu_right")
			index = editor.picker_options.find(condition)
			tabs_checked += 1
		_check(index >= 0, "New condition should appear in the picker")
		if index >= 0:
			_check(editor.picker_list.get_child(index).text.contains(Tactic.condition_name(condition)), "Picker should display the condition name")
			editor.picker_index = index
			editor._update_picker_cursor()
			_press(editor, &"action_confirm")
			_check(game.party[0].tactics[0].condition == condition and game.party[0].tactics[0].enabled, "Choosing the condition should configure and enable the tactic")
		else:
			_press(editor, &"action_cancel")

	var stats := game.party[0].stats
	stats.primary_job = &"red_mage"
	stats.secondary_job = &"green_mage"
	for slot in [1, 2]:
		var job := stats.primary_job if slot == 1 else stats.secondary_job
		for node in SkillGrid.job_nodes(job, slot):
			if node["effect"] == SkillGrid.Effect.SPELL:
				stats.learned_skill_ids.append(node["id"])
	editor.cursor_col = TacticsEditor.Column.ACTION
	_press(editor, &"action_confirm")
	await process_frame
	await process_frame
	_check_columns(editor, columns)
	_check(editor.picker_panel.get_global_rect().position.x >= editor.grid_container.get_global_rect().end.x, "Action picker should be to the right of the tactics rows")
	_check(_tab_names(editor) == ["Basic", "Red Magic", "Green Magic"], "Action picker should hide unavailable schools and group learned magic")
	_press(editor, &"menu_right")
	_press(editor, &"menu_left")
	_check(editor.picker_tabs.current() == 0, "Left D-pad should return to basic actions")
	_press(editor, &"menu_right")
	_check(editor.picker_list.get_child_count() > 5, "Red Magic tab should show the character's learned red spells")
	var sixth := editor.picker_list.get_child(5) as Control
	_check(sixth.get_global_rect().end.y <= editor.picker_scroll.get_global_rect().end.y, "Action picker should use available space beyond five options")
	editor.offset_bottom = -300
	await process_frame
	await process_frame
	_press(editor, &"menu_up")
	await process_frame
	await process_frame
	_check(editor.picker_scroll.scroll_vertical > 0 and _selection_visible(editor), "Wrapping to the last action should scroll it into view")
	await process_frame
	await process_frame
	_check(_selection_visible(editor), "Resizing should keep the selected action visible")
	_press(editor, &"menu_down")
	await process_frame
	await process_frame
	_check(editor.picker_scroll.scroll_vertical == 0 and _selection_visible(editor), "Wrapping back to the first action should scroll to the top")
	_press(editor, &"action_cancel")
	_check(not editor.picker_panel.visible and editor.editor_state == TacticsEditor.EditorState.GRID, "Cancel should return to the tactics rows")

	stats.secondary_job = &"knight"
	for node in SkillGrid.job_nodes(&"knight", 2):
		if node["effect"] == SkillGrid.Effect.TECHNIQUE:
			stats.learned_skill_ids.append(node["id"])
			break
	_press(editor, &"action_confirm")
	_check(_tab_names(editor) == ["Basic", "Red Magic", "Techniques"], "The Techniques tab should appear only when the character has a learned technique")
	_press(editor, &"menu_right")
	_press(editor, &"menu_right")
	_check(editor.picker_list.get_child_count() == 1 and editor.picker_list.get_child(0).text.begins_with("Technique:"), "Learned techniques should be listed in their own tab")
	_press(editor, &"action_cancel")

	editor.cursor_row = 0
	var tactics := game.party[0].tactics
	var first_tactic := tactics[0]
	var second_tactic := tactics[1]
	_check(editor.swap_hint_label.text.contains("□") and editor.swap_hint_label.text.contains("S"), "The editor should show the Square / S swap hint")
	_press_key(editor, KEY_S)
	_check(tactics[0] == second_tactic and tactics[1] == first_tactic, "S should swap the selected tactic with the row beneath")
	_press_joypad_button(editor, JOY_BUTTON_X)
	_check(tactics[0] == first_tactic and tactics[1] == second_tactic, "Square should swap the selected tactic with the row beneath")
	editor.cursor_row = game.party[0].stats.tactic_slot_count() - 1
	var last_tactic := tactics[tactics.size() - 1]
	_press(editor, &"tactics_swap_down")
	_check(tactics[tactics.size() - 1] == last_tactic, "The last tactic row should remain unchanged when swapped down")
	var swap_key_bound := false
	var square_button_bound := false
	for event in InputMap.action_get_events(&"tactics_swap_down"):
		if event is InputEventKey and event.physical_keycode == KEY_S:
			swap_key_bound = true
		elif event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X:
			square_button_bound = true
	_check(swap_key_bound and square_button_bound, "Tactics row swap should bind S and the Square controller button")

	editor.offset_bottom = 0
	for node in SkillGrid.core_nodes():
		if node["effect"] == SkillGrid.Effect.TACTIC_SLOT:
			game.party[0].stats.learned_skill_ids.append(node["id"])
	game.party[0].stats.primary_job = &"knight"
	game.party[0].stats.secondary_job = &"archer"
	for slot in [1, 2]:
		for node in game.party[0].stats._selected_job_nodes(slot):
			if node["effect"] == SkillGrid.Effect.TACTIC_SLOT:
				game.party[0].stats.learned_skill_ids.append(node["id"])
	editor._refresh_display()
	await process_frame
	await process_frame
	_check(editor.grid_container.get_child_count() == 10, "All unlocked tactics rows should be displayed")
	_check_columns(editor, columns)
	_check(editor.swap_hint_label.get_global_rect().position.y >= editor.grid_container.get_global_rect().end.y and editor.swap_hint_label.get_global_rect().end.y <= editor.get_global_rect().end.y, "All ten tactics rows and the footer should fit in the editor")
	_check(editor.get_global_rect().end.x <= root.get_visible_rect().end.x and editor.swap_hint_label.get_global_rect().end.x <= editor.get_global_rect().end.x, "Control mappings should fit inside the editor and viewport")
	editor.cursor_col = TacticsEditor.Column.CONDITION
	_press(editor, &"action_confirm")
	await process_frame
	await process_frame
	_check_columns(editor, columns)
	_check(editor.picker_panel.get_global_rect().end.x <= editor.get_global_rect().end.x and editor.swap_hint_label.get_global_rect().position.y >= editor.grid_container.get_global_rect().end.y, "The picker and footer should fit alongside ten tactics rows")

	game.queue_free()
	if failures == 0:
		print("Tactics editor UI tests passed")
		quit(0)
	else:
		push_error("%d tactics editor UI test(s) failed" % failures)
		quit(1)
