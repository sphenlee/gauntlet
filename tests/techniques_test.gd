extends SceneTree

var failures := 0
var game: GameManager
var actor: PlayerCharacter
var first: Enemy
var second: Enemy

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	game = GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	for member in game.party:
		member.set_physics_process(false)
		member.tactics[0].enabled = false
	actor = game.party[0]
	actor.position = Vector3.ZERO
	actor.stats.level = 20
	actor.stats.max_mp = 100
	actor.stats.current_mp = 100
	actor.stats.strength = 100
	actor.stats.luck = 0
	actor.stats.weapon_range = 12.0
	first = game.enemies[0]
	first.set_physics_process(false)
	first.position = Vector3(1, 0, 0)
	first.stats.max_hp = 10000
	first.stats.current_hp = 10000
	first.stats.defense = 40
	second = game._create_enemy(0)
	game.add_child(second)
	second.add_to_group("enemies")
	game.enemies.append(second)
	second.set_physics_process(false)
	second.position = Vector3(4, 0, 0)
	second.stats.max_hp = 10000
	second.stats.current_hp = 10000
	second.stats.defense = 5

	_test_grid()
	_test_combat()
	_test_tactics()
	_test_menu_and_save()
	game.queue_free()
	paused = false
	if failures == 0:
		print("Technique tests passed")
		quit(0)
	else:
		push_error("%d technique test(s) failed" % failures)
		quit(1)

func _equip(job: StringName, secondary := false) -> void:
	actor.stats.primary_job = &"red_mage" if secondary else job
	actor.stats.secondary_job = job if secondary else &""
	actor.stats.learned_skill_ids.clear()
	for technique in TechniqueBook.TECHNIQUES:
		if technique["job"] == job:
			actor.stats.learned_skill_ids.append(StringName("%d_%s_technique_%s" % [2 if secondary else 1, job, technique["id"]]))
	actor.stats.current_mp = 100

func _cast(id: StringName, enemy: Enemy = first) -> void:
	var technique := TechniqueBook.definition(id)
	actor.start_charge("technique:" + String(id), enemy, technique["charge_time"])
	actor._execute_action()

func _test_grid() -> void:
	for job in [&"knight", &"two_handed_sword", &"archer"]:
		for slot in [1, 2]:
			var nodes := SkillGrid.job_nodes(job, slot)
			var techniques := 0
			var powers := 0
			for node in nodes:
				if node["effect"] == SkillGrid.Effect.TECHNIQUE:
					techniques += 1
					_check(node["cost"] == 3 and not TechniqueBook.definition(node["technique_id"]).is_empty(), "Technique nodes must have catalog entries and cost 3 SP")
				elif node["effect"] == SkillGrid.Effect.WEAPON_POWER:
					powers += 1
			_check(nodes.size() == 36 and techniques == 2 and powers == 4, "Each weapon grid must retain two implemented techniques and four power nodes")
			var stats := CharacterStats.new()
			stats.level = 20
			stats.skill_points = 100
			stats.select_job(1, &"red_mage" if slot == 2 else job)
			if slot == 2:
				stats.select_job(2, job)
			for core in SkillGrid.CORE_NODES:
				stats.learned_skill_ids.append(core["id"])
			var selected: Dictionary = {}
			for node in nodes:
				if node["effect"] == SkillGrid.Effect.TECHNIQUE and selected.is_empty():
					selected = node
				elif node["effect"] not in [SkillGrid.Effect.INFUSION_SLOT, SkillGrid.Effect.TECHNIQUE_PLACEHOLDER]:
					stats.learned_skill_ids.append(node["id"])
			_check(stats.learn_skill(selected["id"]) == CharacterStats.SkillResult.OK and stats.skill_points == 97 and TechniqueBook.is_learned(stats, selected["technique_id"]), "Technique nodes must be learnable in either job slot")
	_equip(&"knight", true)
	_check(TechniqueBook.is_learned(actor.stats, &"disrupting_strike"), "Secondary job should unlock techniques with the primary weapon")
	_check(not TechniqueBook.is_learned(actor.stats, &"heavy_blow"), "Unlearned techniques must be unavailable")

func _test_combat() -> void:
	_equip(&"knight")
	first.state = Enemy.State.CHARGING
	first.charge_time = 1.0
	_cast(&"disrupting_strike")
	_check(is_zero_approx(first.charge_time) and actor.stats.current_mp == 88, "Disrupting Strike should reset charge and spend MP")
	first.state = Enemy.State.ACTING
	_cast(&"disrupting_strike")
	_check(actor.stats.current_mp == 76 and first.state == Enemy.State.ACTING, "Disruption should still hit after an enemy stops charging")
	_cast(&"weakening_strike")
	_check(first.weakened_remaining == 12.0 and actor.stats.current_mp == 60, "Weakening Strike should apply its status")
	seed(42)
	var weakened := first._calculate_damage()
	first.weakened_remaining = 0.0
	seed(42)
	var normal := first._calculate_damage()
	_check(weakened < normal, "Weakening must reduce enemy attack damage")

	_equip(&"archer", true)
	_cast(&"pinning_shot")
	_check(first.pinned_remaining == 12.0 and actor.stats.current_mp == 84, "Pinning Shot should apply its charge-speed status")
	first.state = Enemy.State.CHARGING
	first.charge_target = actor
	first.charge_duration = 20.0
	first.charge_time = 0.0
	first._physics_process(1.0)
	_check(is_equal_approx(first.charge_time, 0.5) and is_equal_approx(first.pinned_remaining, 11.0), "Pinning should halve charge progress, not pause the charge")
	first.pinned_remaining = 0.5
	first._physics_process(1.0)
	_check(is_equal_approx(first.charge_time, 1.25) and is_zero_approx(first.pinned_remaining), "Pinning expiry should account for the remainder of the frame")
	first.state = Enemy.State.IDLE
	first.position = Vector3(1, 0, 0)
	var hp := first.stats.current_hp
	seed(10)
	_cast(&"piercing_shot")
	var pierced := hp - first.stats.current_hp
	hp = first.stats.current_hp
	seed(10)
	actor.start_charge("attack", first, 0.6)
	actor._execute_action()
	var ordinary := hp - first.stats.current_hp
	_check(pierced - ordinary == 20 and actor.stats.current_mp == 70, "Piercing should ignore half DEF and only the ordinary attack should restore MP")

	_equip(&"two_handed_sword")
	hp = first.stats.current_hp
	first.sleep_remaining = 5.0
	seed(15)
	_cast(&"heavy_blow")
	_check(is_zero_approx(first.sleep_remaining), "Technique weapon hits must wake sleeping enemies")
	var heavy := hp - first.stats.current_hp
	hp = first.stats.current_hp
	seed(15)
	actor.start_charge("attack", first, 0.6)
	actor._execute_action()
	_check(heavy > hp - first.stats.current_hp, "Heavy Blow should deal more damage than the same normal hit")
	var second_hp := second.stats.current_hp
	_cast(&"sweeping_strike")
	_check(second.stats.current_hp < second_hp, "Sweeping Strike should include enemies on its radius boundary")
	second.position = Vector3(4.01, 0, 0)
	second_hp = second.stats.current_hp
	_cast(&"sweeping_strike")
	_check(second.stats.current_hp == second_hp, "Sweeping Strike should exclude enemies outside its radius")
	actor.stats.current_mp = 0
	hp = first.stats.current_hp
	_cast(&"heavy_blow")
	_check(first.stats.current_hp == hp and actor.stats.current_mp == 0 and actor.state == PlayerCharacter.State.IDLE, "Unaffordable techniques must cancel without damage or MP use")
	actor.stats.current_mp = 100
	actor.start_charge("technique:heavy_blow", first, 1.2)
	actor.stats.learned_skill_ids.erase(&"1_two_handed_sword_technique_heavy_blow")
	actor._handle_charging(0.1)
	_check(actor.state == PlayerCharacter.State.IDLE and actor.stats.current_mp == 100, "A technique that becomes unlearned while charging must cancel without spending MP")
	actor.stats.learned_skill_ids.append(&"1_two_handed_sword_technique_heavy_blow")
	actor.start_charge("technique:heavy_blow", first, 1.2)
	first.state = Enemy.State.DEAD
	actor._handle_charging(0.1)
	_check(actor.state == PlayerCharacter.State.IDLE and actor.stats.current_mp == 100, "A defeated target must cancel a technique without spending MP")
	first.state = Enemy.State.IDLE

func _test_tactics() -> void:
	_equip(&"knight")
	var tactic := Tactic.new()
	tactic.enabled = true
	tactic.condition = Tactic.Condition.ENEMY_HIGHEST_DEF
	tactic.action = Tactic.Action.TECHNIQUE
	tactic.spell_id = &"disrupting_strike"
	var fallback := Tactic.new()
	fallback.enabled = true
	fallback.condition = Tactic.Condition.ENEMY_CLOSEST
	fallback.action = Tactic.Action.ATTACK
	var rows: Array[Tactic] = [tactic, fallback]
	first.state = Enemy.State.CHARGING
	var result := TacticsEngine.evaluate(actor, rows, game.party, game.enemies, actor, game.items)
	_check(result.get("action") == "technique:disrupting_strike" and result.get("target") == first, "Tactics should choose the highest-DEF charging enemy")
	first.state = Enemy.State.IDLE
	result = TacticsEngine.evaluate(actor, rows, game.party, game.enemies, actor, game.items)
	_check(result.get("action") == "attack", "Disruption should fall through if the target is not charging")
	tactic.spell_id = &"weakening_strike"
	first.weakened_remaining = 5.0
	result = TacticsEngine.evaluate(actor, rows, game.party, game.enemies, actor, game.items)
	_check(result.get("action") == "attack", "Tactics should not refresh an active weakening status")
	_equip(&"archer")
	tactic.spell_id = &"pinning_shot"
	first.pinned_remaining = 5.0
	result = TacticsEngine.evaluate(actor, rows, game.party, game.enemies, actor, game.items)
	_check(result.get("action") == "attack", "Tactics should not refresh an active pinning status")
	game.enemy_info.show_enemy(first)
	var weakened := game.enemy_info.status_icons.get_node("weakened") as TextureRect
	var pinned := game.enemy_info.status_icons.get_node("pinned") as TextureRect
	_check(weakened.visible and pinned.visible and weakened.texture == GoUi.icons().texture(GoIconLibrary.SWORD_OFF) and pinned.texture == GoUi.icons().texture(GoIconLibrary.CLOCK_PAUSE), "Enemy info should show the Weakened and Pinned icons")
	_equip(&"two_handed_sword")
	tactic.spell_id = &"sweeping_strike"
	second.position = Vector3(4.01, 0, 0)
	result = TacticsEngine.evaluate(actor, rows, game.party, game.enemies, actor, game.items)
	_check(result.get("action") == "attack", "Sweep tactics should reject enemies beyond the 3-unit radius")
	second.position = Vector3(4, 0, 0)
	result = TacticsEngine.evaluate(actor, rows, game.party, game.enemies, actor, game.items)
	_check(result.get("action") == "technique:sweeping_strike", "Sweep tactics should accept two enemies at the radius boundary")
	var one_enemy: Array[Enemy] = [first]
	result = TacticsEngine.evaluate(actor, rows, game.party, one_enemy, actor, game.items)
	_check(result.get("action") == "attack", "Sweep tactics should count only enemies supplied to the tactics engine")
	actor.stats.current_mp = 0
	result = TacticsEngine.evaluate(actor, rows, game.party, game.enemies, actor, game.items)
	_check(result.get("action") == "attack", "Unaffordable tactics must fall back to Attack")

func _test_menu_and_save() -> void:
	_equip(&"knight", true)
	game.command_actor_index = 0
	game._open_actor_menu()
	_check("Techniques" in game.command_menu.actions and "Magic" in game.command_menu.actions, "Techniques should be a separate command alongside Magic")
	game._on_action_selected("techniques")
	_check(game.command_menu.submenu_items.size() == 2 and game.command_menu.submenu_items[0]["mp_cost"] == 12, "Technique menu should list learned techniques and MP costs")
	actor.stats.current_mp = 11
	game._on_action_selected("techniques")
	_check(game.command_menu.submenu_items[0]["disabled"], "Unaffordable techniques should be disabled in the command menu")
	var confirm := InputEventAction.new()
	confirm.action = &"action_confirm"
	confirm.pressed = true
	game.command_menu.handle_input(confirm)
	_check(game.pending_item_id.is_empty(), "An unaffordable technique must not enter targeting")
	actor.stats.current_mp = 100
	game._on_action_selected("techniques")
	game.command_menu.handle_input(confirm)
	_check(game.pending_item_id == "technique:disrupting_strike" and game.game_state == GameManager.GameState.TARGET_SELECT, "Selecting a technique should begin enemy targeting")
	first.position = Vector3(20, 0, 0)
	game._handle_target_select_input(confirm)
	_check(game.game_state == GameManager.GameState.TARGET_SELECT and game.spell_notice.text.contains("range"), "Manual technique selection should reject out-of-range targets")
	first.position = Vector3(1, 0, 0)
	game._handle_target_select_input(confirm)
	_check(actor.charge_action == "technique:disrupting_strike" and is_equal_approx(actor.charge_duration, 0.8) and actor.stats.current_mp == 100, "Manual confirmation should start the technique charge without spending MP")
	actor.cancel_charge()
	actor.tactics[0].enabled = true
	actor.tactics[0].condition = Tactic.Condition.ENEMY_HIGHEST_DEF
	actor.tactics[0].action = Tactic.Action.TECHNIQUE
	actor.tactics[0].spell_id = &"disrupting_strike"
	var saves := CheckpointSave.new()
	var data := saves.capture(game.current_stage, game.party_leader_index, game.party, game.items)
	var result := saves.validate(data)
	_check(result["ok"], "Technique nodes and tactics must produce a valid checkpoint")
	if result["ok"]:
		var restored: Tactic = result["characters"][0]["tactics"][0]
		var restored_stats: CharacterStats = result["characters"][0]["stats"]
		_check(restored.action == Tactic.Action.TECHNIQUE and restored.spell_id == &"disrupting_strike" and restored.condition == Tactic.Condition.ENEMY_HIGHEST_DEF and TechniqueBook.is_learned(restored_stats, &"disrupting_strike"), "Technique unlocks and tactics must round-trip")
