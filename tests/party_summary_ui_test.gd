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
	_check((summary["level_sp"] as Label).text == "Lv 2  |  SP 9", "Party summary should show level and unspent SP")
	_check((summary["hp_label"] as Label).text == "HP 25/100", "Party summary should show current and maximum HP")
	_check((summary["mp_label"] as Label).text == "MP 17/50", "Party summary should show current and maximum MP")
	_check((summary["exp_label"] as Label).text == "EXP 10/141", "Party summary should show EXP progress to the next level")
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
