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

	_check(GoUi.preset().id == GoThemePresets.MEDIEVAL_DARK, "Game UI should use the medieval dark preset")
	for row in game.character_info.rows:
		var name_label := game.character_info._find_child_recursive(row, "NameLabel") as Label
		_check(not name_label.text.contains("Lv"), "Combat character info should not show character level")
		_check(game.character_info._find_child_recursive(row, "EXPBar") == null, "Combat character info should not show an EXP bar")
		_check(game.character_info._find_child_recursive(row, "HPLabel") != null, "Combat character info should retain HP")
		_check(game.character_info._find_child_recursive(row, "MPLabel") != null, "Combat character info should retain MP")

	var stats := game.party[0].stats
	stats.current_hp = 25
	stats.current_mp = 17
	stats.level = 2
	stats.experience = 10
	stats.skill_points = 9
	game.main_menu.open_menu()
	await process_frame
	await process_frame

	_check(game.main_menu.party_rows.size() == 3, "Top-level menu should show all three party members")
	var summary: Dictionary = game.main_menu.party_rows[0]
	_check((summary["name"] as Label).text == "Hero", "Party summary should show the character name")
	var leader_icon := summary["leader_icon"] as Control
	var other_icon := game.main_menu.party_rows[1]["leader_icon"] as Control
	_check(leader_icon.visible and not other_icon.visible, "Only the leader should have a star in the party summary")
	var name_label := summary["name"] as Label
	var name_x := name_label.position.x
	var other_name := game.main_menu.party_rows[1]["name"] as Label
	_check(is_equal_approx(name_x, other_name.position.x), "The leader indicator should reserve equal space in every summary")
	game.party[0].is_leader = false
	game.party[1].is_leader = true
	game.main_menu._update_party_summaries()
	await process_frame
	_check(not leader_icon.visible and other_icon.visible and is_equal_approx(name_x, name_label.position.x), "Changing leader should move the star without shifting names")
	game.party[0].is_leader = true
	game.party[1].is_leader = false
	game.main_menu._update_party_summaries()
	var hp_readout := summary["hp_label"] as Label
	_check(hp_readout.theme_type_variation == GoTheme.VAR_CAPTION_LABEL and not hp_readout.has_theme_font_size_override("font_size"), "Party readouts should use the theme caption role")
	var theme := hp_readout.theme
	var original_size := theme.get_font_size("font_size", GoTheme.VAR_CAPTION_LABEL)
	theme.set_font_size("font_size", GoTheme.VAR_CAPTION_LABEL, original_size + 2)
	await process_frame
	_check(hp_readout.get_theme_font_size("font_size") == original_size + 2, "Party readouts should follow theme font size changes (expected %d, got %d)" % [original_size + 2, hp_readout.get_theme_font_size("font_size")])
	theme.set_font_size("font_size", GoTheme.VAR_CAPTION_LABEL, original_size)
	_check((summary["level_sp"] as Label).text == "Lv 2  |  SP 9", "Party summary should show level and unspent SP")
	_check((summary["hp_label"] as Label).text == "HP 25/100", "Party summary should show current and maximum HP")
	_check((summary["mp_label"] as Label).text == "MP 17/50", "Party summary should show current and maximum MP")
	_check((summary["exp_label"] as Label).text == "EXP 10/141", "Party summary should show EXP progress to the next level")
	var hp_bar := summary["hp_bar"] as GoBar
	var mp_bar := summary["mp_bar"] as GoBar
	var exp_bar := summary["exp_bar"] as GoBar
	_check(hp_bar != null and hp_bar.value() == 25 and hp_bar.maximum() == 100, "Party HP should use a gohud bar with current values")
	_check(mp_bar != null and mp_bar.value() == 17 and mp_bar.maximum() == 50, "Party MP should use a gohud bar with current values")
	_check(exp_bar != null and exp_bar.value() == 10 and exp_bar.maximum() == 141, "Party EXP should use a gohud bar with current values")
	var combat_hp := game.character_info._find_child_recursive(game.character_info.rows[0], "HPBar") as GoBar
	_check(combat_hp != null and combat_hp.value() == 25 and combat_hp.maximum() == 100, "Combat HUD HP should follow changed stats")
	game.enemy_info.show_enemy(game.enemies[0])
	_check(game.enemy_info.hp_bar.value() == game.enemies[0].stats.current_hp and game.enemy_info.hp_bar.maximum() == game.enemies[0].stats.max_hp, "Enemy gohud bar should show current HP")
	_check(game.main_menu.party_summaries.global_position.x > game.main_menu.list.global_position.x, "Party summaries should appear to the right of menu options")

	game._on_skills_opened()
	_check(not game.main_menu.visible and not game.main_menu.party_summaries.is_visible_in_tree(), "Party summaries should be hidden outside the top-level menu")

	game.queue_free()
	if failures == 0:
		print("Party summary UI tests passed")
		quit(0)
	else:
		push_error("%d party summary UI test(s) failed" % failures)
		quit(1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
