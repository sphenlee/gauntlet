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

	var combat_row := game.character_info.rows[0]
	var combat_icon := game.character_info._find_child_recursive(combat_row, "LeaderIcon") as Control
	var other_combat_icon := game.character_info._find_child_recursive(game.character_info.rows[1], "LeaderIcon") as Control
	_check(combat_icon.visible and not other_combat_icon.visible, "Only the party leader should have a star in the combat HUD")
	_check(combat_icon.has_meta(&"go_icon") and combat_icon.get_parent().size == other_combat_icon.get_parent().size, "Combat leader stars should use equally sized reserved icon slots")
	for row in game.character_info.rows:
		_check((row.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a == 0.0, "Combat rows should not highlight the leader")
	game.character_info.set_process(false)
	var charge_label := game.character_info._find_child_recursive(combat_row, "ChargeLabel") as Label
	charge_label.text = "Charging"
	var compact_theme := charge_label.theme
	var compact_size := compact_theme.get_font_size("font_size", GoTheme.VAR_COMPACT_LABEL)
	for font_size in [compact_size, compact_size + 8]:
		compact_theme.set_font_size("font_size", GoTheme.VAR_COMPACT_LABEL, font_size)
		await process_frame
		await process_frame
		for names in [["ChargeBar", "ChargeLabel"], ["HPBar", "HPLabel"], ["MPBar", "MPLabel"]]:
			var bar := game.character_info._find_child_recursive(combat_row, names[0]) as Control
			var fill := bar.get_node("Column/Fill") as Control
			var frame := bar.get_node("Column/Frame") as Control
			var track := fill if fill.visible else frame
			var label := game.character_info._find_child_recursive(combat_row, names[1]) as Label
			var bar_center := track.global_position.y + track.size.y / 2.0
			var label_center := label.global_position.y + label.size.y / 2.0
			_check(absf(bar_center - label_center) <= 0.5, "%s text should be centered vertically on its bar at font size %d" % [names[1], font_size])
	compact_theme.set_font_size("font_size", GoTheme.VAR_COMPACT_LABEL, compact_size)
	game.character_info.set_process(true)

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
	_check((summary["jobs"] as Label).text == "Jobs: None / None", "Party summary should show empty job slots")
	var leader_icon := summary["leader_icon"] as Control
	var other_icon := game.main_menu.party_rows[1]["leader_icon"] as Control
	_check(leader_icon.visible and not other_icon.visible, "Only the leader should have a star in the party summary")
	if combat_icon is TextureRect and leader_icon is TextureRect:
		_check((combat_icon as TextureRect).texture == (leader_icon as TextureRect).texture, "Combat HUD should use the main menu's star icon")
	var name_label := summary["name"] as Label
	var name_x := name_label.position.x
	var other_name := game.main_menu.party_rows[1]["name"] as Label
	_check(is_equal_approx(name_x, other_name.position.x), "The leader indicator should reserve equal space in every summary")
	game.party[0].is_leader = false
	game.party[1].is_leader = true
	game.main_menu._update_party_summaries()
	game.character_info._process(0.0)
	await process_frame
	_check(not leader_icon.visible and other_icon.visible and is_equal_approx(name_x, name_label.position.x), "Changing leader should move the star without shifting names")
	_check(not combat_icon.visible and other_combat_icon.visible, "Changing leader should move the combat HUD star")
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

	stats.level = 20
	_check(stats.select_job(1, &"two_handed_sword") == CharacterStats.JobResult.OK, "Primary job should be selectable")
	game.party[1].stats.level = 5
	_check(game.party[1].stats.select_job(1, &"archer") == CharacterStats.JobResult.OK, "Second character should select a different job")
	await process_frame
	_check((summary["jobs"] as Label).text == "Jobs: Two-handed sword / None", "Main menu should update after selecting a primary job")
	_check((game.main_menu.party_rows[1]["jobs"] as Label).text == "Jobs: Archer / None", "Each summary should show its own jobs")
	_check(stats.select_job(2, &"green_mage") == CharacterStats.JobResult.OK, "Secondary job should be selectable")
	await process_frame
	await process_frame
	_check((summary["jobs"] as Label).text == "Jobs: Two-handed sword / Green Mage", "Main menu should show both selected jobs")
	var jobs_label := summary["jobs"] as Label
	_check(jobs_label.size.x >= jobs_label.get_minimum_size().x, "Long job names should fit the summary")
	_check(game.main_menu.get_global_rect().encloses(game.main_menu.party_summaries.get_global_rect()), "Job labels should fit in the main menu")
	game._on_party_opened()
	_check(game.party_screen.jobs.text == "Primary: Two-handed sword\nSecondary: Green Mage", "Party screen should show both selected jobs")
	_check(not game.party_screen.weapon_affinities.visible, "Weapon without elemental infusions should not show affinity icons")
	stats.weapon_pow = 100
	for node in SkillGrid.job_nodes(stats.primary_job, 1):
		if node["effect"] == SkillGrid.Effect.WEAPON_POWER:
			stats.learned_skill_ids.append(node["id"])
			break
	game.party_screen._refresh()
	_check(game.party_screen.weapon.text.contains("POW 102"), "Weapon power should include the learned skill without infusions")
	for node in SkillGrid.job_nodes(stats.primary_job, 1):
		if node["effect"] == SkillGrid.Effect.INFUSION_SLOT:
			stats.learned_skill_ids.append(node["id"])
	_check(stats.infusion_slot_count() == 5, "Test weapon should have enough infusion slots")
	for index in range(5):
		_check(stats.equip_infusion(index, [&"strength", &"strength", &"fire", &"ice", &"fire"][index]), "Infusion should fit its unlocked slot")
	game.party_screen._refresh()
	_check(game.party_screen.weapon.text.contains("POW 122"), "Weapon power should include learned skills and stacked Strength infusions")
	_check(game.party_screen.weapon_affinities.get_child_count() == 3, "Each distinct weapon element should have one icon")
	for element in [&"fire", &"ice"]:
		var icon := game.party_screen.weapon_affinities.get_node_or_null(String(element).capitalize()) as Control
		_check(icon != null and icon.has_meta(&"go_icon") and icon.accessibility_name == "%s weapon affinity" % String(element).capitalize(), "Weapon affinity icon should identify %s" % element)
	await process_frame
	await process_frame
	_check(GoStyle.audit_layout(game.party_screen).is_empty(), "Party screen should fit its weapon affinity icons")
	var next := InputEventAction.new()
	next.action = &"tactics_next_char"
	next.pressed = true
	game.party_screen.handle_input(next)
	_check(game.party_screen.jobs.text == "Primary: Archer\nSecondary: None", "Party screen should update jobs when switching characters")
	_check(not game.party_screen.weapon_affinities.visible, "Switching characters should clear the previous weapon affinities")
	_check(game.party_screen.weapon.text.contains("POW %d" % game.party[1].stats.get_weapon_power()), "Switching characters should refresh weapon power")
	game.party_screen.handle_input(next)
	_check(game.party_screen.jobs.text == "Primary: None\nSecondary: None", "Party screen should show empty job slots")
	var back := InputEventAction.new()
	back.action = &"action_cancel"
	back.pressed = true
	game.party_screen.handle_input(back)
	for index in range(5):
		_check(stats.equip_infusion(index, [&"water", &"lightning", &"air", &"earth", &"light"][index]), "Replacement infusion should fit")
	game._on_party_opened()
	for element in [&"water", &"lightning", &"air", &"earth"]:
		_check(game.party_screen.weapon_affinities.has_node(String(element).capitalize()), "Weapon should display the %s affinity icon" % element)
	_check(game.party_screen.weapon_affinities.get_child_count() == 5, "Spell-granting infusions should not add an elemental icon")
	game.party_screen.handle_input(back)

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
