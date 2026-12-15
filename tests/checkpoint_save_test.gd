extends SceneTree

var failures := 0
var game: GameManager
var saves: CheckpointSave
var directory: String

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _action(name: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	return event

func _run() -> void:
	directory = "user://checkpoint_test_%d" % OS.get_process_id()
	saves = CheckpointSave.new(directory)
	game = GameManager.new()
	game.saves = saves
	root.add_child(game)
	_check(paused and game.save_picker.visible, "Startup must pause for slot selection")
	_check(game.save_picker.listing.text.contains("10. Empty"), "Picker must show ten slots")
	game._input(_action(&"action_confirm"))
	_check(not paused and game.active_save_slot == 1, "Selecting an empty slot should start a game")
	_check(saves.read_slot(1)["ok"], "Starting a game should create its initial checkpoint")
	_test_edit_and_restore()
	_test_invalid_saves()
	_test_checkpoint_timing()
	game.queue_free()
	paused = false
	for slot in [1, 2]:
		var path := ProjectSettings.globalize_path(saves.slot_path(slot))
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(directory))
	if failures == 0:
		print("Checkpoint save tests passed")
		quit(0)
	else:
		push_error("%d checkpoint save test(s) failed" % failures)
		quit(1)

func _test_edit_and_restore() -> void:
	var data := saves.capture(game.current_stage, game.party_leader_index, game.party, game.items)
	data["arena"] = 12
	data["leader"] = "mage"
	var hero: Dictionary = data["characters"][0]
	hero["level"] = 20
	hero["skill_points"] = 321
	hero["base_stats"]["strength"] = 77
	hero["base_stats"]["magic"] = 35
	hero["growth"]["growth_mag"] = 7
	hero["base_stats"]["max_hp"] = 150
	hero["current_hp"] = 140
	hero["current_mp"] = 40
	hero["mp_regen_progress"] = 0.75
	hero["primary_job"] = "green_mage"
	hero["secondary_job"] = "knight"
	hero["learned_nodes"] = ["hp_2", "potion_capacity", "1_green_mage_spell_terra", "1_green_mage_magic_1", "1_green_mage_slot_1", "2_knight_weapon_1"]
	hero["tactics"].append({"enabled": true, "condition": "ally_ko", "action": "item_revive"})
	data["characters"][1]["level"] = 20
	data["characters"][1]["primary_job"] = "archer"
	data["characters"][1]["secondary_job"] = "red_mage"
	data["characters"][1]["learned_nodes"] = ["2_red_mage_spell_pyre"]
	data["characters"][1]["current_hp"] = 0
	data["items"]["potion"] = 4
	data["characters"][2]["tactics"][0] = {"enabled": true, "condition": "enemy_any", "action": "spell_fire"}
	var edited_text := JSON.stringify(data, "\t") + "\n"
	var file := FileAccess.open(saves.slot_path(2), FileAccess.WRITE)
	file.store_string(edited_text)
	file.close()
	var loaded := saves.read_slot(2)
	_check(loaded["ok"], "Externally edited JSON with disconnected nodes and base stats should load")
	if not loaded["ok"]:
		return
	game.save_picker.visible = true
	game._set_game_state(GameManager.GameState.SAVE_PICKER)
	game.save_picker.selected = 2
	game._input(_action(&"action_confirm"))
	_check(game.active_save_slot == 2 and not paused, "Selecting an occupied slot should load it")
	_check(FileAccess.get_file_as_string(saves.slot_path(2)) == edited_text, "Loading an edited slot must not rewrite it")
	_check(game.current_stage == 12 and game.party_leader_index == 2, "Arena and leader should restore")
	var stats := game.party[0].stats
	_check(stats.strength == 77 and stats.max_hp == 160 and stats.current_hp == 140, "Base stats and learned bonuses should reconstruct exactly once")
	_check(stats.magic == 35 and stats.growth_mag == 7 and is_equal_approx(stats.get_magic_power(), 40.8), "MAG, growth, job and node bonuses should restore")
	_check(stats.current_mp == 40, "Legacy fractional MP regeneration must not change restored MP")
	_check(stats.weapon_name == "Rod" and stats.secondary_job == &"knight" and stats.infusion_slot_count() == 3, "Jobs, weapon and slot effects should restore")
	_check(game.items["potion"]["max"] == 4 and game.items["potion"]["count"] == 4, "Item capacity and stock should restore")
	_check(game.party[1].state == PlayerCharacter.State.DEAD, "A zero-HP party member should remain KO")
	_check(game.party[1].stats.weapon_name == "Bow" and &"2_red_mage_spell_pyre" in game.party[1].stats.learned_skill_ids, "Each character's independent job build should restore")
	_check(game.party[2].tactics[0].action == Tactic.Action.SPELL and game.party[2].tactics[0].spell_id == &"pyre" and game.party[2].tactics[0].enabled, "Legacy spell_fire tactics should migrate to Pyre")
	_check(again_action(game.party[2]) == "spell_pyre", "Migrated Pyre tactics should save canonically")
	_check(game.party[0].tactics.size() == 6 and game.party[0].tactics[5].action == Tactic.Action.ITEM_REVIVE, "Configured extra tactic rows should be preserved")
	var again := saves.capture(game.current_stage, game.party_leader_index, game.party, game.items)
	_check(not again["characters"][0].has("mp_regen_progress"), "New checkpoints should not retain fractional MP regeneration")
	_check(saves.validate(again)["ok"], "Restored state should remain serializable")
	for condition in Tactic.WEAKNESS_ELEMENTS:
		game.party[0].tactics[0].condition = condition
		var weakness_save := saves.capture(game.current_stage, game.party_leader_index, game.party, game.items)
		var weakness_loaded := saves.validate(weakness_save)
		_check(weakness_loaded["ok"] and weakness_loaded["characters"][0]["tactics"][0].condition == condition, "Weakness tactics should survive checkpoint capture and validation")
	for condition in [Tactic.Condition.ENEMY_HP_LT_50, Tactic.Condition.ENEMY_CLUSTERED]:
		game.party[0].tactics[0].condition = condition
		var situational_save := saves.capture(game.current_stage, game.party_leader_index, game.party, game.items)
		var situational_loaded := saves.validate(situational_save)
		_check(situational_loaded["ok"] and situational_loaded["characters"][0]["tactics"][0].condition == condition, "Situational tactics should survive checkpoint capture and validation")
	var saved_experience: int = game.party[0].stats.experience
	game._restore_checkpoint(saves.validate(again))
	_check(game.party[0].stats.max_hp == 160 and game.party[0].stats.strength == 77 and game.party[0].stats.experience == saved_experience, "Repeated loads must not duplicate bonuses or arena rewards")
	_check(game.enemies.size() >= 2 and game.enemies.size() <= 4 and not game.arena.portal_active, "Loading should start a fresh encounter without a victory portal")
	_check(saves.read_slot(1)["arena"] == 1, "Selecting and editing another slot must not change the first slot")
	game.active_save_slot = 1

func again_action(member) -> String:
	return saves.capture(game.current_stage, game.party_leader_index, game.party, game.items)["characters"][2]["tactics"][0]["action"]

func _test_invalid_saves() -> void:
	var valid := saves.capture(game.current_stage, game.party_leader_index, game.party, game.items)
	var legacy := valid.duplicate(true)
	legacy["version"] = 1
	for character in legacy["characters"]:
		character["base_stats"].erase("magic")
		character["growth"].erase("growth_mag")
	var migrated := saves.validate(legacy)
	_check(migrated["ok"], "Version 1 checkpoints should migrate MAG")
	if migrated["ok"]:
		_check(migrated["characters"][0]["stats"].magic == 48 and migrated["characters"][0]["stats"].growth_mag == 2, "Legacy MAG should use the character defaults and saved level")
		_check(migrated["characters"][2]["stats"].magic == 15 and migrated["characters"][2]["stats"].growth_mag == 4, "Legacy Mage should use Mage MAG defaults")
	var high_level := legacy.duplicate(true)
	high_level["characters"][2]["level"] = 1000000
	var high_result := saves.validate(high_level)
	_check(high_result["ok"] and high_result["characters"][2]["stats"].magic == 1000000, "Legacy MAG migration should respect the save format's maximum")
	var missing_mag := valid.duplicate(true)
	missing_mag["characters"][0]["base_stats"].erase("magic")
	_check(not saves.validate(missing_mag)["ok"], "Version 2 checkpoints must require MAG")
	var old_save := valid.duplicate(true)
	old_save["characters"][0].erase("mp_regen_progress")
	var old_result := saves.validate(old_save)
	_check(old_result["ok"], "Checkpoints without MP regeneration progress should remain compatible")
	for progress in [-0.1, 1.0, "0.5"]:
		var bad_progress := valid.duplicate(true)
		bad_progress["characters"][0]["mp_regen_progress"] = progress
		_check(not saves.validate(bad_progress)["ok"], "Invalid fractional MP regeneration progress should be rejected")
	var invalid := valid.duplicate(true)
	invalid["characters"][0]["learned_nodes"].append("missing_node")
	_check(not saves.validate(invalid)["ok"], "Unknown nodes should fail validation")
	invalid = valid.duplicate(true)
	invalid["characters"][0]["secondary_job"] = "green_mage"
	_check(not saves.validate(invalid)["ok"], "Duplicate jobs should fail validation")
	invalid = valid.duplicate(true)
	invalid["characters"][0]["learned_nodes"].append_array(["1_green_mage_slot_2", "1_green_mage_slot_3", "2_knight_slot_1"])
	_check(not saves.validate(invalid)["ok"], "Slot nodes beyond the cap should fail validation")
	invalid = valid.duplicate(true)
	invalid["characters"][0]["current_hp"] = 99999
	_check(not saves.validate(invalid)["ok"], "HP above the derived maximum should fail validation")
	invalid = valid.duplicate(true)
	invalid["leader"] = "warrior"
	_check(not saves.validate(invalid)["ok"], "A KO leader should fail validation")
	invalid = valid.duplicate(true)
	invalid["characters"][0]["tactics"][0]["action"] = "unknown"
	_check(not saves.validate(invalid)["ok"], "Unknown tactic IDs should fail validation")
	_check(game.party[0].stats.max_hp == 160 and game.current_stage == 12, "Validation failure must not change live game state")
	var file := FileAccess.open(saves.slot_path(2), FileAccess.WRITE)
	file.store_string("{invalid json")
	file.close()
	var broken := saves.read_slot(2)
	_check(not broken["ok"] and not broken["empty"], "Malformed JSON must not look like an empty slot")
	game.save_picker.visible = true
	game._set_game_state(GameManager.GameState.SAVE_PICKER)
	game.save_picker.selected = 2
	game._input(_action(&"action_confirm"))
	_check(game.save_picker.visible and game.save_picker.message.text.contains("JSON"), "Invalid slot should show an error and stay at the picker")
	_check(FileAccess.get_file_as_string(saves.slot_path(2)) == "{invalid json", "Invalid slot selection must not overwrite the file")
	game.save_picker.visible = false
	game._set_game_state(GameManager.GameState.NORMAL)

func _test_checkpoint_timing() -> void:
	var before := FileAccess.get_file_as_string(saves.slot_path(1))
	game.party[0].stats.skill_points += 8
	game.items["potion"]["count"] = 0
	_check(FileAccess.get_file_as_string(saves.slot_path(1)) == before, "Mid-arena changes must not autosave")
	game.party[0].stats.current_mp = 0
	game._finish_game_over()
	_check(game.party[0].stats.current_mp == game.party[0].stats.max_mp, "Game-over should restore MP")
	_check(FileAccess.get_file_as_string(saves.slot_path(1)) == before, "Game-over reset must preserve the previous checkpoint")
	game.party[1].stats.current_hp = 0
	game.party[1].state = PlayerCharacter.State.DEAD
	game.party[0].stats.current_hp = 1
	game.party[2].stats.current_hp = 1
	game._on_portal_entered()
	var checkpoint := saves.read_slot(1)
	_check(checkpoint["ok"] and checkpoint["arena"] == 2, "Entering the next arena should update the active slot")
	_check(checkpoint["characters"][0]["stats"].skill_points == game.party[0].stats.skill_points, "Checkpoint should include progression earned since the previous arena")
	for member in game.party:
		_check(member.stats.current_hp == member.stats.max_hp and member.state != PlayerCharacter.State.DEAD, "Every party member should enter the next arena fully healed")
	_check(checkpoint["characters"][1]["stats"].current_hp == game.party[1].stats.max_hp, "Checkpoint should record revived party members at full HP")
	_check(checkpoint["items"]["potion"] == game.items["potion"]["max"], "Checkpoint should reflect normal item replenishment")
	_check(not game.arena.portal_active and game.enemies.size() == 2, "A checkpoint must begin with a fresh encounter")
	var preserved := FileAccess.get_file_as_string(saves.slot_path(1))
	var temp_path := ProjectSettings.globalize_path(saves.slot_path(1) + ".tmp")
	_check(DirAccess.make_dir_absolute(temp_path) == OK, "Test should create a write-failure fixture")
	var result := saves.write_slot(1, saves.capture(game.current_stage, game.party_leader_index, game.party, game.items))
	_check(not result["ok"], "Write failure should be reported")
	_check(FileAccess.get_file_as_string(saves.slot_path(1)) == preserved, "Write failure must preserve the previous checkpoint")
	DirAccess.remove_absolute(temp_path)
