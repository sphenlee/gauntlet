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

func _selection_visible(editor: TacticsEditor) -> bool:
	var option := editor.picker_list.get_child(editor.picker_index) as Control
	var viewport := editor.picker_scroll.get_global_rect()
	var rect := option.get_global_rect()
	return rect.position.y >= viewport.position.y - 1.0 and rect.end.y <= viewport.end.y + 1.0

func _run() -> void:
	var game := GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	var editor := game.tactics_editor
	editor.open_editor()
	editor.cursor_col = TacticsEditor.Column.CONDITION
	_press(editor, &"action_confirm")
	await process_frame
	await process_frame
	_check(editor.picker_panel.get_global_rect().position.x >= editor.grid_container.get_global_rect().end.x, "Condition picker should be to the right of the tactics rows")
	var fire_index := Tactic.all_conditions().find(Tactic.Condition.ENEMY_WEAK_TO_FIRE)
	for i in range(fire_index):
		_press(editor, &"menu_down")
	await process_frame
	await process_frame
	_check(editor.picker_list.get_child(fire_index).text.contains("Enemy - Weak to Fire") and _selection_visible(editor), "Weakness condition should be visible in the scrolling picker")
	_press(editor, &"action_confirm")
	_check(game.party[0].tactics[0].condition == Tactic.Condition.ENEMY_WEAK_TO_FIRE and game.party[0].tactics[0].enabled, "Choosing a weakness should configure and enable the tactic")
	_press(editor, &"action_confirm")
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
		var index := Tactic.all_conditions().find(condition)
		_check(index >= 0, "New condition should appear in the picker")
		if index >= 0:
			editor.picker_index = index
			editor._update_picker_cursor()
			_check(editor.picker_list.get_child(index).text.contains(Tactic.condition_name(condition)), "Picker should display the condition name")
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
	_check(editor.picker_panel.get_global_rect().position.x >= editor.grid_container.get_global_rect().end.x, "Action picker should be to the right of the tactics rows")
	var sixth := editor.picker_list.get_child(5) as Control
	_check(sixth.get_global_rect().end.y <= editor.picker_scroll.get_global_rect().end.y, "Action picker should use available space beyond five options")
	_press(editor, &"menu_up")
	await process_frame
	await process_frame
	_check(editor.picker_scroll.scroll_vertical > 0 and _selection_visible(editor), "Wrapping to the last action should scroll it into view")
	editor.offset_bottom = -300
	await process_frame
	await process_frame
	_check(_selection_visible(editor), "Resizing should keep the selected action visible")
	_press(editor, &"menu_down")
	await process_frame
	await process_frame
	_check(editor.picker_scroll.scroll_vertical == 0 and _selection_visible(editor), "Wrapping back to the first action should scroll to the top")
	_press(editor, &"action_cancel")
	_check(not editor.picker_panel.visible and editor.editor_state == TacticsEditor.EditorState.GRID, "Cancel should return to the tactics rows")

	game.queue_free()
	if failures == 0:
		print("Tactics editor UI tests passed")
		quit(0)
	else:
		push_error("%d tactics editor UI test(s) failed" % failures)
		quit(1)
