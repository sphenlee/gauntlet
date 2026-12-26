extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	var game := GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	var ally := game.party[0]
	var enemy := game.enemies[0]
	ally.set_physics_process(false)
	enemy.set_physics_process(false)
	var ally_world = ally.get_node("HPBar/FloatingStatusIcons")
	var enemy_world = enemy.get_node("HPBar/FloatingStatusIcons")
	var party_row = game.character_info._find_child_recursive(game.character_info.rows[0], "StatusIcons")
	game.enemy_info.show_enemy(enemy)
	var enemy_row = game.enemy_info.status_icons

	_check(not ally_world.sprite.visible and not enemy_world.sprite.visible and not party_row.visible and not enemy_row.visible, "Empty status rows should not show icons")
	_check(enemy_world.sprite.billboard == BaseMaterial3D.BILLBOARD_ENABLED and enemy_world.row.alignment == BoxContainer.ALIGNMENT_CENTER, "Floating icons should face the camera in a centered row")
	_check(enemy_world.row.get_parent().get_parent() == enemy_world.viewport, "Floating icons should share one world-space viewport")
	await process_frame
	await process_frame
	var party_height := game.character_info.rows[0].size.y
	var hp_bar := game.character_info._find_child_recursive(game.character_info.rows[0], "HPBar") as Control
	var hp_height := hp_bar.size.y
	var panel_width := game.character_info.size.x
	var hp_position := hp_bar.global_position

	ally.shell_remaining = 10.0
	enemy.darkness_remaining = 10.0
	enemy.sleep_remaining = 10.0
	enemy.weakened_remaining = 10.0
	enemy.pinned_remaining = 10.0
	ally_world._process(0.0)
	enemy_world._process(0.0)
	game.character_info._process(0.0)
	game.enemy_info._process(0.0)

	_check(ally_world.sprite.visible and enemy_world.sprite.visible, "Floating icons should appear when effects are active")
	var expected := {
		&"shell": GoIconSet.SHIELD_CHECK,
		&"darkness": GoIconSet.EYE_OFF,
		&"sleep": GoIconLibrary.ZZZ,
		&"weakened": GoIconLibrary.SWORD_OFF,
		&"pinned": GoIconLibrary.CLOCK_PAUSE,
	}
	for id in expected:
		var world_row = ally_world.row if id == &"shell" else enemy_world.row
		var panel_row = party_row if id == &"shell" else enemy_row
		var world_icon := world_row.get_node(String(id)) as TextureRect
		var panel_icon := panel_row.get_node(String(id)) as TextureRect
		_check(world_icon.visible and panel_icon.visible, "%s must appear in both displays" % id)
		_check(world_icon.texture != null and world_icon.texture == GoUi.icons().texture(expected[id]) and panel_icon.texture == world_icon.texture, "%s must use the same chosen icon in both displays" % id)
		_check(not panel_icon.tooltip_text.is_empty(), "%s should have a descriptive tooltip" % id)
	_check(enemy_world.row.active_effects == [&"darkness", &"sleep", &"weakened", &"pinned"], "All four enemy effects must appear together in stable order")
	await process_frame
	await process_frame
	var shell_icon := party_row.get_node("shell") as Control
	_check(shell_icon.size.y <= hp_height, "Party status icons must be no taller than the original HP bar")
	_check(is_equal_approx(game.character_info.rows[0].size.y, party_height), "Showing a status must not increase the party row height")
	_check(is_equal_approx(game.character_info.size.x, panel_width), "Showing a status must not change the character panel width")
	_check(hp_bar.global_position.is_equal_approx(hp_position), "Showing a status must not move the HP bar")
	var status_slot := party_row.get_parent() as Control
	_check(is_equal_approx(status_slot.size.x, shell_icon.size.x) and status_slot.get_global_rect().encloses(shell_icon.get_global_rect()), "The character panel must reserve exactly one icon-sized slot")
	var first_icon := enemy_world.row.get_node("darkness") as Control
	var last_icon := enemy_world.row.get_node("pinned") as Control
	var left_gap: float = first_icon.global_position.x
	var right_gap: float = enemy_world.viewport.size.x - (last_icon.global_position.x + last_icon.size.x)
	_check(left_gap >= 0.0 and right_gap >= 0.0 and absf(left_gap - right_gap) <= 1.0, "Four floating icons must fit and remain centered")
	paused = true
	ally.shell_remaining = 0.0
	await create_timer(0.05, true).timeout
	_check(not ally_world.sprite.visible, "Floating icons must reflect status resets even while the game is paused")
	_check(not party_row.visible and is_equal_approx(game.character_info.size.x, panel_width) and hp_bar.global_position.is_equal_approx(hp_position), "Clearing a status must keep the reserved slot and panel layout unchanged")
	paused = false
	ally.shell_remaining = 10.0
	ally_world._process(0.0)
	game.character_info._process(0.0)

	enemy.darkness_remaining = 0.1
	enemy._physics_process(0.1)
	enemy_world._process(0.0)
	game.enemy_info._process(0.0)
	_check(not enemy_world.row.get_node("darkness").visible and not enemy_row.get_node("darkness").visible, "Expired Darkness must disappear even while Sleep makes physics return early")
	_check(enemy_world.row.get_node("sleep").visible, "Other active effects should remain visible")
	enemy.sleep_remaining = 0.0
	enemy.weakened_remaining = 0.0
	enemy.pinned_remaining = 0.0
	enemy_world._process(0.0)
	game.enemy_info._process(0.0)
	_check(not enemy_world.sprite.visible and enemy_row.active_effects.is_empty(), "The icon row must disappear when the final effect expires")
	enemy.sleep_remaining = 10.0
	enemy_world._process(0.0)

	ally.stats.current_hp = 1
	ally.take_hit(1000)
	ally_world._process(0.0)
	game.character_info._process(0.0)
	_check(not ally_world.sprite.visible and not party_row.get_node("shell").visible, "KO must remove Shell from both displays")
	ally.revive(0.25)
	ally_world._process(0.0)
	_check(not ally_world.sprite.visible, "Revival must not restore Shell")

	enemy._die()
	_check(not enemy.hp_bar.visible, "Enemy death must immediately hide the bar and its icons")
	enemy_world._process(0.0)
	game.enemy_info._process(0.0)
	_check(not enemy_world.sprite.visible and enemy_row.active_effects.is_empty(), "Enemy death must clear all effect icons")

	game.queue_free()
	if failures == 0:
		print("Status icon tests passed")
		quit(0)
	else:
		push_error("%d status icon test(s) failed" % failures)
		quit(1)
