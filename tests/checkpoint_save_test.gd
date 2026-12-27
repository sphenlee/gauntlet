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
	game.set_process(false)
	for member in game.party:
		member.set_physics_process(false)
	for enemy in game.enemies:
		enemy.set_physics_process(false)
	_check(paused and game.save_picker.visible, "Startup must pause for slot selection")
	_check((game.save_picker.listing.get_child(9) as Label).text.contains("10. Empty"), "Picker must show ten slots")
	game._input(_action(&"action_confirm"))
	_check(not paused and game.active_save_slot == 1, "Selecting an empty slot should start a game")
	_check(saves.read_slot(1).get("empty", false), "Starting a game should not create a checkpoint before the first victory")
	var actor := game.party[0]
	actor.stats.current_mp = 0
	var enemy := game.enemies[0]
	enemy.stats.current_hp = 1
	enemy.stats.defense = 0
	actor.start_charge("attack", enemy, 0.6)
	actor._execute_action()
	await process_frame
	var first_save := saves.read_slot(1)
	_check(first_save["ok"] and first_save["arena"] == 1, "The first victory should save the cleared arena")
	_check(first_save["characters"][0]["stats"].current_mp == 2 and first_save["characters"][0]["stats"].experience == 25, "The final attack's MP, killing-blow EXP and clear EXP should be saved")
	_check(first_save["characters"][1]["stats"].experience == 15 and first_save["characters"][2]["stats"].experience == 15, "Other living characters should receive clear EXP before saving")
	_check(game.save_confirmation.visible and game.save_confirmation.text == "Game saved", "Clearing an arena should show a save confirmation")
	_check(game.save_confirmation.anchor_left == 0.0 and game.save_confirmation.anchor_top == 0.0, "Save confirmation should be anchored at the top left")
	await create_timer(2.2).timeout
	_check(not game.save_confirmation.visible, "Save confirmation should disappear after a short time")
	_test_edit_and_restore()
	_test_invalid_saves()
	_test_grid_migration()
	_test_fusion_save()
	await _test_checkpoint_timing()
	await _test_boss_checkpoint()
	await _test_confirmation_lifecycle()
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
	_check(not game.save_confirmation.visible, "Loading a save should not display a save confirmation")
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
	var new_conditions: Array = Tactic.VULNERABLE_ELEMENTS.keys()
	new_conditions.append_array([Tactic.Condition.ENEMY_HIGHEST_HP, Tactic.Condition.ENEMY_LOWEST_HP, Tactic.Condition.ENEMY_SLEEPING, Tactic.Condition.ENEMY_BLINDED, Tactic.Condition.ENEMY_NOT_SLEEPING])
	for condition in new_conditions:
		game.party[0].tactics[0].condition = condition
		var condition_save := saves.capture(game.current_stage, game.party_leader_index, game.party, game.items)
		var condition_loaded := saves.validate(condition_save)
		_check(condition_loaded["ok"] and condition_loaded["characters"][0]["tactics"][0].condition == condition, "New enemy tactics should survive checkpoint capture and validation")
	var saved_experience: int = game.party[0].stats.experience
	game._restore_checkpoint(saves.validate(again))
	_check(game.party[0].stats.max_hp == 160 and game.party[0].stats.strength == 77 and game.party[0].stats.experience == saved_experience, "Repeated loads must not duplicate bonuses or arena rewards")
	_check(game.enemies.is_empty() and game.arena.portal_active, "Loading should restore a cleared encounter with its portal open")
	_check(saves.read_slot(1)["arena"] == 1, "Selecting and editing another slot must not change the first slot")
	game.active_save_slot = 1

func again_action(member) -> String:
	return saves.capture(game.current_stage, game.party_leader_index, game.party, game.items)["characters"][2]["tactics"][0]["action"]

func _test_fusion_save() -> void:
	var inventory := InfusionInventory.new()
	inventory.add(&"fire_t2", 2)
	inventory.add(&"dark_t3")
	var data := saves.capture(game.current_stage, game.party_leader_index, game.party, game.items, inventory)
	data["characters"][0]["equipped_infusions"][0] = "light_t3"
	var written := saves.write_slot(2, data)
	_check(written["ok"], "A tiered infusion checkpoint should write successfully")
	var restored := saves.read_slot(2)
	_check(restored["ok"] and restored["infusions"]["fire_t2"] == 2 and restored["infusions"]["dark_t3"] == 1, "Tiered inventory should round-trip through checkpoint validation")
	_check(restored["ok"] and restored["characters"][0]["stats"].has_infusion(&"light") and restored["characters"][0]["stats"].highest_infusion_tier(&"light") == 3, "Equipped tiers should round-trip and retain their spell")
	if restored["ok"]:
		game._restore_checkpoint(restored)
		_check(game.infusion_inventory.get_count(&"fire_t2") == 2 and game.infusion_inventory.get_count(&"dark_t3") == 1, "Loading should restore upgraded inventory counts")
	var old := data.duplicate(true)
	old["version"] = 4
	old["characters"][0]["equipped_infusions"][0] = "fire"
	old["infusions"] = {"fire": 3}
	var migrated := saves.validate(old)
	_check(migrated["ok"] and migrated["infusions"]["fire"] == 3 and migrated["infusions"]["fire_t2"] == 0 and migrated["characters"][0]["stats"].has_infusion(&"fire"), "Version four infusion saves should migrate without changing base infusions")
	var bad := data.duplicate(true)
	bad["characters"][0]["equipped_infusions"][0] = "fire_t4"
	_check(not saves.validate(bad)["ok"], "Unknown tiered equipment must be rejected")

func _test_grid_migration() -> void:
	var original := saves.capture(game.current_stage, game.party_leader_index, game.party, game.items)
	var legacy := original.duplicate(true)
	legacy["version"] = 2
	var hero: Dictionary = legacy["characters"][0]
	hero["learned_nodes"] = ["potion_capacity", "tactic_1", "tactic_4", "tactic_5", "1_green_mage_magic_1", "1_green_mage_magic_8", "2_knight_weapon_13"]
	hero["skill_points"] = 100
	while hero["tactics"].size() < 10:
		hero["tactics"].append({"enabled": true, "condition": "ally_ko", "action": "item_revive"})
	var loaded := saves.validate(legacy)
	_check(loaded["ok"], "Valid old grids should migrate")
	if not loaded["ok"]:
		return
	var stats: CharacterStats = loaded["characters"][0]["stats"]
	_check(stats.skill_points == 110 and stats.magic_strength_bonus() == 2, "Retired nodes must refund their original SP while surviving bonuses remain")
	_check(stats.tactic_slot_count() == 6 and loaded["characters"][0]["tactics"].size() == 6, "Legacy tactics beyond the unlocked limit must be truncated")
	_check(&"tactic_4" not in stats.learned_skill_ids and &"2_knight_weapon_13" not in stats.learned_skill_ids, "Retired IDs must not survive migration")
	var bad := legacy.duplicate(true)
	bad["characters"][0]["learned_nodes"].append("tactic_4")
	_check(not saves.validate(bad)["ok"], "Duplicate retired nodes must be rejected")
	bad = legacy.duplicate(true)
	bad["characters"][0]["learned_nodes"].append("2_knight_weapon_14")
	_check(not saves.validate(bad)["ok"], "Unknown retired-looking nodes must be rejected")
	bad = legacy.duplicate(true)
	bad["characters"][0]["learned_nodes"].append("1_green_mage_mag_1")
	_check(not saves.validate(bad)["ok"], "New nodes must not be accepted as legacy nodes")
	bad = legacy.duplicate(true)
	bad["characters"][0]["skill_points"] = CheckpointSave.MAX_NUMBER
	_check(not saves.validate(bad)["ok"], "Migration must reject refunds that exceed the save limit")
	for job in SkillGrid.JOBS:
		var id: StringName = job["id"]
		var old := legacy.duplicate(true)
		var old_hero: Dictionary = old["characters"][0]
		old_hero["primary_job"] = String(id)
		old_hero["secondary_job"] = ""
		var removed := "magic_%d" % int(CheckpointSave.LEGACY_MAGIC_NODES[id]) if CheckpointSave.LEGACY_MAGIC_NODES.has(id) else "weapon_13"
		old_hero["learned_nodes"] = ["potion_capacity", "1_%s_%s" % [id, removed]]
		for version in [1, 2]:
			old["version"] = version
			var result := saves.validate(old)
			_check(result["ok"] and result["characters"][0]["stats"].skill_points == 102, "Removed bonuses must refund for %s in version %d" % [id, version])
	game._restore_checkpoint(loaded)
	stats = game.party[0].stats
	stats.learned_skill_ids.append(&"mag_1")
	stats.magic += 2
	stats.learned_skill_ids.append(&"1_green_mage_mag_1")
	stats.magic += 2
	var migrated_save := saves.capture(game.current_stage, game.party_leader_index, game.party, game.items)
	var again := saves.validate(migrated_save)
	_check(again["ok"] and again["characters"][0]["stats"].skill_points == 110, "Saving and reloading must not refund twice")
	_check(again["ok"] and again["characters"][0]["stats"].magic == stats.magic, "Core and job flat MAG must round-trip exactly once")
	bad = migrated_save.duplicate(true)
	bad["characters"][0]["learned_nodes"].append("2_knight_technique_placeholder_1")
	_check(not saves.validate(bad)["ok"], "Unimplemented placeholders cannot be learned via save files")
	game._restore_checkpoint(saves.validate(original))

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
	_check(not saves.validate(missing_mag)["ok"], "Current checkpoints must require MAG")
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
	_check(game.current_stage == 11, "Game over after loading stage 12 should return to stage 11")
	_check(game.party[0].stats.current_mp == game.party[0].stats.max_mp, "Game-over should restore MP")
	_check(FileAccess.get_file_as_string(saves.slot_path(1)) == before, "Game-over reset must preserve the previous checkpoint")
	game.party[1].stats.current_hp = 0
	game.party[1].state = PlayerCharacter.State.DEAD
	for member in game.party:
		member.stats.experience = 0
	game.party[0].stats.current_hp = 1
	game.party[2].stats.current_hp = 1
	game.items["potion"]["count"] = 0
	for enemy in game.enemies.slice(0, -1):
		enemy.take_hit(100000)
	_check(FileAccess.get_file_as_string(saves.slot_path(1)) == before and not game.arena.portal_active, "Defeating some enemies must not save or open the portal")
	_check(game.party[0].stats.experience == 0, "Defeating some enemies must not award clear EXP")
	game.enemies.back().take_hit(100000)
	await process_frame
	_check(game.arena.portal_active and game.save_confirmation.visible, "Defeating the last enemy should open the portal and show the autosave confirmation")
	var checkpoint := saves.read_slot(1)
	_check(checkpoint["ok"] and checkpoint["arena"] == 11, "Clearing an arena should save the current stage")
	_check(checkpoint["characters"][0]["stats"].skill_points == game.party[0].stats.skill_points, "Checkpoint should include progression earned since the previous arena")
	_check(checkpoint["characters"][0]["stats"].experience == 53 and checkpoint["characters"][1]["stats"].experience == 0, "Living characters should receive stage 11 EXP before the save; KO characters should not")
	_check(checkpoint["characters"][2]["stats"].level == 2 and checkpoint["characters"][2]["stats"].experience == 3 and checkpoint["characters"][2]["stats"].skill_points == 7, "Clear EXP level-ups and 2 SP must be saved")
	_check(checkpoint["characters"][0]["stats"].current_hp == 1 and checkpoint["characters"][1]["stats"].current_hp == 0, "Checkpoint should preserve current HP and KO state")
	_check(checkpoint["items"]["potion"] == 0, "Checkpoint should preserve the current item stock")
	var preserved := FileAccess.get_file_as_string(saves.slot_path(1))
	game._open_portal_and_save(game.current_stage)
	_check(game.party[0].stats.experience == 53, "The arena-clear bonus must not be awarded twice")
	game._restore_checkpoint(checkpoint)
	await process_frame
	_check(game.enemies.is_empty() and game.arena.portal_active and game.arena.portal.monitoring, "Loading should restore a usable portal in an empty arena")
	_check(game.party[0].stats.current_hp == 1 and game.party[1].state == PlayerCharacter.State.DEAD and game.items["potion"]["count"] == 0, "Loading should preserve the saved party state and items")
	game.arena._on_portal_body_entered(game.party[game.party_leader_index])
	_check(game.current_stage == 12, "The loaded portal should advance to the next stage")
	_check(game.party[0].stats.experience == 53 and game.party[1].stats.experience == 0, "Loading and advancing must not award the clear bonus again")
	for member in game.party:
		_check(member.stats.current_hp == member.stats.max_hp and member.state != PlayerCharacter.State.DEAD, "Every party member should enter the next arena fully healed")
	_check(game.items["potion"]["count"] == game.items["potion"]["max"], "Entering the next arena should replenish items")
	_check(not game.arena.portal_active and game.enemies.size() == 3, "Entering the next arena should start a fresh encounter")
	_check(FileAccess.get_file_as_string(saves.slot_path(1)) == preserved, "Entering a new arena should not save")
	var temp_path := ProjectSettings.globalize_path(saves.slot_path(1) + ".tmp")
	_check(DirAccess.make_dir_absolute(temp_path) == OK, "Test should create a write-failure fixture")
	var result := saves.write_slot(1, saves.capture(game.current_stage, game.party_leader_index, game.party, game.items))
	_check(not result["ok"], "Write failure should be reported")
	_check(FileAccess.get_file_as_string(saves.slot_path(1)) == preserved, "Write failure must preserve the previous checkpoint")
	DirAccess.remove_absolute(temp_path)

func _test_boss_checkpoint() -> void:
	game.current_stage = 10
	game._spawn_enemies()
	for enemy in game.enemies:
		enemy.take_hit(100000)
	await process_frame
	var checkpoint := saves.read_slot(1)
	_check(checkpoint["ok"] and checkpoint["arena"] == 10, "A cleared boss arena should be saved as the boss stage")
	game._restore_checkpoint(checkpoint)
	await process_frame
	_check(game.current_stage == 10 and game.enemies.is_empty() and game.arena.portal_active and game.arena.portal.monitoring, "Loading a boss checkpoint should restore its cleared arena")
	game.arena._on_portal_body_entered(game.party[game.party_leader_index])
	_check(game.current_stage == 11 and not game.arena.portal_active and not game.enemies.is_empty(), "A loaded boss portal should lead to the post-boss stage")

func _test_confirmation_lifecycle() -> void:
	await create_timer(1.0).timeout
	game._save_checkpoint()
	await create_timer(1.2).timeout
	_check(game.save_confirmation.visible and is_equal_approx(game.save_confirmation.modulate.a, 1.0), "A repeated save should restart the confirmation duration")
	await create_timer(1.0).timeout
	_check(not game.save_confirmation.visible, "The repeated save confirmation should eventually disappear")
	game._save_checkpoint()
	var temp_path := ProjectSettings.globalize_path(saves.slot_path(1) + ".tmp")
	_check(DirAccess.make_dir_absolute(temp_path) == OK, "Test should create a failed autosave fixture")
	game._save_checkpoint()
	_check(not game.save_confirmation.visible and game.save_notice.text.begins_with("Autosave failed:"), "Failed autosaves must hide prior success and retain the error")
	DirAccess.remove_absolute(temp_path)
