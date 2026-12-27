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

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _check_preview(preview: MenuCharacterPreview, member: PlayerCharacter) -> void:
	_check(preview.character == member and preview.model != member.get_node("Model"), "Preview should use an independent copy of the selected model")
	_check(preview.animation_player.current_animation == &"Cheer", "Opening or switching character should play Cheer")
	_check(preview.viewport.transparent_bg and preview.viewport.own_world_3d, "Preview should render on a transparent independent viewport")
	_check(preview.process_mode == Node.PROCESS_MODE_ALWAYS and paused, "Preview should animate while the menu pauses gameplay")
	var player := preview.animation_player
	player.advance(player.current_animation_length + 0.1)
	_check(player.current_animation == &"Idle" and player.is_playing(), "Cheer should transition to Idle")
	player.advance(player.current_animation_length + 0.1)
	_check(player.current_animation == &"Idle" and player.is_playing(), "Idle should continue after its imported clip ends")
	_check(member.animation_player.current_animation == &"Idle", "Preview animations must not change the gameplay model")

func _check_layout(screen: Control, preview: MenuCharacterPreview) -> void:
	var problems := GoStyle.audit_layout(screen)
	if screen != game.tactics_editor:
		_check(problems.is_empty(), "Menu layout should not be clipped: %s" % str(problems))
	_check(screen.get_global_rect().encloses(preview.get_global_rect()), "Preview should fit inside the menu")
	var frame := preview.get_parent() as HBoxContainer
	var content := frame.get_child(1) as Control
	_check(is_equal_approx(preview.global_position.x, frame.global_position.x) and is_equal_approx(preview.global_position.y, frame.global_position.y), "Preview should be at the top left")
	_check(preview.get_global_rect().end.x <= content.global_position.x, "Preview should not overlap menu content")
	_check(preview.size == Vector2(113, 143), "Preview should be approximately 75% of its previous size")
	_check(preview.viewport.size == Vector2i(226, 286), "Preview should render at twice its displayed dimensions")
	_check(preview.picture.texture == preview.viewport.get_texture() and preview.picture.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "Supersampled preview should be displayed with linear filtering")
	_check(preview.picture.get_global_rect() == preview.get_global_rect(), "Rendered texture should fill the preview")
	_check(screen.get_global_rect().end.y <= root.get_visible_rect().end.y, "Menu should fit on screen: %s %s" % [screen.name, screen.get_global_rect()])

func _run() -> void:
	game = GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	await process_frame
	_press(&"open_main_menu")
	_press(&"menu_down")
	_press(&"action_confirm")
	await process_frame
	await process_frame
	_check_layout(game.tactics_editor, game.tactics_editor.character_preview)
	_check(game.tactics_editor.header_label.text == "Tactics: Hero", "Tactics heading should identify the character")
	var cheer_position := game.tactics_editor.character_preview.animation_player.current_animation_position
	await create_timer(0.15).timeout
	_check(game.tactics_editor.character_preview.animation_player.current_animation_position > cheer_position, "Preview animation should advance while the game is paused")
	_check_preview(game.tactics_editor.character_preview, game.party[0])
	_press(&"tactics_next_char")
	_check(game.tactics_editor.header_label.text == "Tactics: Warrior", "Tactics heading should follow character switching")
	_check_preview(game.tactics_editor.character_preview, game.party[1])
	_press(&"action_confirm")
	_check(game.tactics_editor.character_preview.animation_player.current_animation == &"Idle", "Editing tactics should not restart the cheer")
	_press(&"action_cancel")
	_check(not game.tactics_editor.character_preview.animation_player.active, "Hidden preview animation should stop processing")
	_press(&"menu_down")
	_press(&"action_confirm")
	await process_frame
	await process_frame
	_check_layout(game.skill_grid, game.skill_grid.character_preview)
	_check(game.skill_grid.header.text == "Skills: Hero", "Skills heading should identify the character")
	_check(game.skill_grid.subheading.text.contains("SP 5") and game.skill_grid.subheading.text.contains("Jobs: None / None") and not game.skill_grid.subheading.text.contains("Lv"), "Skills subheading should show SP and jobs without level")
	for slot in [1, 2]:
		for node in SkillGrid.job_nodes(&"archer", slot):
			var offset := SkillGridScreen.GridCanvas.grid_offset(node["position"])
			_check(absf(offset.x) + SkillGridScreen.GridCanvas.CELL_RADIUS <= game.skill_grid.canvas.size.x / 2.0 and absf(offset.y) + SkillGridScreen.GridCanvas.CELL_RADIUS <= game.skill_grid.canvas.size.y / 2.0, "Outer skill cells should fit after adding the subheading")
	_check_preview(game.skill_grid.character_preview, game.party[0])
	_press(&"menu_right")
	_check(game.skill_grid.character_preview.animation_player.current_animation == &"Idle", "Navigating the grid should not restart the cheer")
	_press(&"tactics_next_char")
	_check(game.skill_grid.header.text == "Skills: Warrior", "Skills heading should follow character switching")
	_check_preview(game.skill_grid.character_preview, game.party[1])
	_press(&"action_cancel")
	_press(&"menu_up")
	_press(&"menu_up")
	_press(&"action_confirm")
	await process_frame
	await process_frame
	_check_layout(game.party_screen, game.party_screen.character_preview)
	_check(game.party_screen.header.text == "Party: Hero", "Party heading should only show the page and character")
	_check_preview(game.party_screen.character_preview, game.party[0])
	_press(&"tactics_prev_char")
	_check(game.party_screen.header.text == "Party: Mage", "Party heading should follow character switching")
	_check_preview(game.party_screen.character_preview, game.party[2])
	_press(&"action_cancel")
	_press(&"action_confirm")
	_check(game.party_screen.character_preview.character == game.party[0] and game.party_screen.character_preview.animation_player.current_animation == &"Cheer", "Reopening Party should replay the leader's cheer")
	var resizable_preview := MenuCharacterPreview.new()
	root.add_child(resizable_preview)
	resizable_preview.size = Vector2(180, 160)
	await process_frame
	_check(resizable_preview.viewport.size == Vector2i(360, 320), "Render resolution should follow changes to the preview size")
	resizable_preview.queue_free()
	game.queue_free()
	if failures == 0:
		print("Menu character preview tests passed")
		quit(0)
	else:
		push_error("%d menu character preview test(s) failed" % failures)
		quit(1)
