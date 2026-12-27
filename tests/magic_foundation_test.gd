extends SceneTree

var failures := 0
var game: GameManager
var caster: PlayerCharacter
var enemy: Enemy

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	game._input(event)

func _run() -> void:
	game = GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	caster = game.party[0]
	enemy = game.enemies[0]
	for member in game.party:
		member.set_physics_process(false)
		member.tactics[0].enabled = false
	enemy.set_physics_process(false)
	caster.position = Vector3.ZERO
	enemy.position = Vector3(3, 0, 0)
	_test_enemy_affinity_panel()
	_test_manual_menu()
	_test_charge_validation()
	_test_damage_scaling()
	_test_area_and_healing_resolution()
	_test_slime_affinities()
	paused = false
	game.queue_free()
	if failures == 0:
		print("Magic foundation tests passed")
		quit(0)
	else:
		push_error("%d magic foundation test(s) failed" % failures)
		quit(1)

func _test_enemy_affinity_panel() -> void:
	var original := enemy.affinities
	var other := game._create_enemy(1)
	game.enemies.append(other)
	game.add_child(other)
	other.set_physics_process(false)
	var affinities: Dictionary[StringName, int] = {
		&"fire": CombatDamage.Affinity.WEAK,
		&"ice": CombatDamage.Affinity.RESISTANT,
		&"lightning": CombatDamage.Affinity.IMMUNE,
		&"water": CombatDamage.Affinity.ABSORB,
		&"air": CombatDamage.Affinity.NEUTRAL,
	}
	enemy.set_affinities(affinities)
	other.set_affinities({})
	_press(&"enemy_select_next")
	var label := game.enemy_info.affinities_label
	_check(game.enemy_info.visible and label.text.contains("Weak: Fire") and label.text.contains("Resist: Ice") and label.text.contains("Immune: Lightning") and label.text.contains("Absorb: Water") and not label.text.contains("Air"), "Normal selection should display all non-neutral affinities")
	_press(&"enemy_select_next")
	_check(label.text == "Affinities: Neutral", "Cycling enemies should refresh affinities")
	_press(&"action_cancel")
	enemy.set_affinities({})
	game._on_action_selected("attack")
	_check(game.enemy_info.visible and label.text == "Affinities: Neutral", "Attack target selection should display neutral affinities")
	_press(&"action_cancel")
	enemy.set_affinities(original)
	game.enemies.erase(other)
	other.queue_free()

func _test_manual_menu() -> void:
	caster.tactics[0].action = Tactic.Action.SPELL_FIRE
	game.tactics_editor.open_editor()
	var row := game.tactics_editor.grid_container.get_child(0)
	var action_label := row.get_child(0).get_child(0).get_child(2) as Label
	_check(action_label.text.contains("Pyre") and action_label.text.contains("unavailable"), "Migrated unlearned Fire tactics should remain visibly unavailable")
	game.tactics_editor.visible = false
	_press(&"action_confirm")
	_check("Magic" not in game.command_menu.actions, "Characters without a magic job must not start with a spell")
	_press(&"action_cancel")
	caster.stats.level = 5
	_check(caster.stats.select_job(1, &"red_mage") == CharacterStats.JobResult.OK, "Red Mage should be selectable")
	_press(&"action_confirm")
	_check("Magic" in game.command_menu.actions, "A magic school should be available after selecting its job")
	_press(&"menu_down")
	_press(&"action_confirm")
	_check(game.command_menu.submenu_items.size() > 0 and game.command_menu.submenu_items[0]["name"] == "Red Mage", "Magic should be grouped by school")
	game._on_magic_school_selected("red_mage")
	_check(game.command_menu.submenu_items.size() > 0 and game.command_menu.submenu_items[0]["disabled"], "Unlearned Pyre must be visible but unavailable")
	_press(&"action_confirm")
	_check(game.game_state == GameManager.GameState.COMMAND_MENU, "An unlearned spell cannot enter targeting")
	_press(&"action_cancel")
	_check(game.command_menu.submenu_items.size() > 0 and game.command_menu.submenu_items[0]["name"] == "Red Mage", "Cancelling spell selection should return to schools")
	_press(&"action_cancel")
	_press(&"action_cancel")
	caster.stats.learned_skill_ids.append(&"1_red_mage_spell_pyre")
	caster.stats.current_mp = 5
	_press(&"action_confirm")
	_press(&"menu_down")
	_press(&"action_confirm")
	_press(&"action_confirm")
	_check(game.command_menu.submenu_items.size() > 0 and game.command_menu.submenu_items[0]["disabled"], "Unaffordable Pyre should be disabled")
	_press(&"action_confirm")
	_check(game.game_state == GameManager.GameState.COMMAND_MENU, "An unaffordable spell cannot enter targeting")
	_press(&"action_cancel")
	_press(&"action_cancel")
	_press(&"action_cancel")
	caster.stats.current_mp = 50
	_press(&"action_confirm")
	_press(&"menu_down")
	_press(&"action_confirm")
	_press(&"action_confirm")
	_press(&"action_confirm")
	_check(game.game_state == GameManager.GameState.TARGET_SELECT, "A learned affordable spell should select an enemy")
	_check(game.enemy_info.visible and game.enemy_info.affinities_label.text == "Affinities: Neutral", "Spell targeting should show enemy affinities")
	enemy.position = Vector3(20, 0, 0)
	_press(&"action_confirm")
	_check(game.game_state == GameManager.GameState.TARGET_SELECT and caster.state == PlayerCharacter.State.IDLE, "Manual selection must reject an out-of-range target")
	enemy.position = Vector3(3, 0, 0)
	_press(&"action_confirm")
	_check(caster.charge_action == "magic:pyre" and caster.charge_duration == 1.25, "Manual Pyre should use its shared definition")
	caster.cancel_charge()

func _test_charge_validation() -> void:
	enemy.stats.max_hp = 1000
	enemy.stats.current_hp = 1000
	caster.stats.current_mp = 50
	caster.stats.learned_skill_ids.erase(&"1_red_mage_spell_pyre")
	caster.start_charge("magic:pyre", enemy, 2.0)
	caster._handle_charging(2.0)
	_check(caster.state == PlayerCharacter.State.IDLE and caster.stats.current_mp == 50 and enemy.stats.current_hp == 1000, "An unlearned spell must not execute even when directly requested")
	caster.stats.learned_skill_ids.append(&"1_red_mage_spell_pyre")
	caster.start_charge("magic:fire", enemy, 2.5)
	caster._handle_charging(2.5)
	_check(caster.state == PlayerCharacter.State.IDLE and caster.stats.current_mp == 50, "The removed Fire prototype must not bypass Pyre's unlock")
	caster.start_charge("magic:pyre", enemy, 2.0)
	caster.velocity.x = 3.0
	enemy.stats.current_hp = 0
	enemy.state = Enemy.State.DEAD
	caster._handle_charging(2.0)
	_check(caster.state == PlayerCharacter.State.IDLE and caster.stats.current_mp == 50, "A target defeated while charging must cancel without spending MP")
	_check(is_zero_approx(caster.velocity.x), "Cancelling a spell should stop automatic approach movement")
	enemy.state = Enemy.State.IDLE
	enemy.stats.current_hp = 1000
	enemy.position = Vector3(20, 0, 0)
	caster.start_charge("magic:pyre", enemy, 2.0)
	caster._handle_charging(2.5)
	_check(caster.state == PlayerCharacter.State.CHARGING and caster.velocity.x > 0 and caster.stats.current_mp == 50, "An out-of-range charge should approach and wait")
	enemy.position = Vector3(3, 0, 0)
	caster._handle_charging(0.0)
	_check(caster.state == PlayerCharacter.State.ACTING and caster.stats.current_mp == 44 and enemy.stats.current_hp == 1000, "A completed charge should launch without immediate damage")
	_resolve_projectiles()
	_check(enemy.stats.current_hp < 1000, "A completed charge should damage its target at impact")
	caster.start_charge("magic:pyre", enemy, 2.0)
	caster.stats.current_mp = 5
	caster._handle_charging(2.0)
	_check(caster.state == PlayerCharacter.State.IDLE and caster.stats.current_mp == 5, "Losing MP while charging must cancel without spending")

func _test_damage_scaling() -> void:
	var bonus_nodes := 0
	for node in SkillGrid.job_nodes(&"red_mage", 1):
		if node["effect"] == SkillGrid.Effect.MAGIC_STRENGTH and bonus_nodes < 2:
			caster.stats.learned_skill_ids.append(node["id"])
			bonus_nodes += 1
	caster.stats.strength = 100
	caster.stats.magic = 25
	caster.stats.current_mp = 50
	enemy.stats.current_hp = 1000
	enemy.stats.defense = 9
	caster.charge_target = enemy
	seed(12345)
	var variance := randf_range(0.9, 1.1)
	var power := (2.0 * 30.0 * 1.04 + 1.5 * caster.stats.level) * variance
	var expected := maxi(1, int(floor(maxf(1.0, power - 4.5))))
	seed(12345)
	caster._execute_spell(SpellBook.definition(&"pyre"))
	_resolve_projectiles()
	_check(1000 - enemy.stats.current_hp == expected, "Pyre should use MAG, magic nodes, variance, and half-defense, independently of STR")
	caster.stats.level = 20
	caster.stats.select_job(2, &"green_mage")
	caster.stats.learned_skill_ids.append(&"2_green_mage_magic_1")
	for spell_id in [&"pyre", &"terra", &"gale"]:
		caster.stats.current_mp = 50
		enemy.stats.current_hp = 1000
		seed(54321)
		var school_variance := randf_range(0.9, 1.1)
		var school_power := (2.0 * 35.0 * 1.06 + 1.5 * caster.stats.level) * school_variance
		var school_expected := maxi(1, int(floor(maxf(1.0, school_power - 4.5))))
		seed(54321)
		caster._execute_spell(SpellBook.definition(spell_id))
		_resolve_projectiles()
		_check(1000 - enemy.stats.current_hp == school_expected, "Magic nodes from both jobs should boost %s regardless of school" % spell_id)

func _test_area_and_healing_resolution() -> void:
	var nearby := game._create_enemy(1)
	var far := game._create_enemy(2)
	_check(far.affinities.get(&"fire") == CombatDamage.Affinity.WEAK and far.affinities.get(&"ice") == CombatDamage.Affinity.RESISTANT, "Skeletons should have their documented affinities")
	for other in [nearby, far]:
		game.add_child(other)
		other.add_to_group("enemies")
		game.enemies.append(other)
		other.set_physics_process(false)
		other.stats.max_hp = 1000
		other.stats.current_hp = 1000
	nearby.position = Vector3(7, 0, 0)
	far.position = Vector3(9, 0, 0)
	enemy.stats.current_hp = 1000
	caster.charge_target = enemy
	caster.stats.current_mp = 50
	var area := SpellBook.definition(&"pyre")
	area["target"] = &"all_enemies"
	caster._execute_spell(area)
	_resolve_projectiles()
	_check(enemy.stats.current_hp < 1000 and nearby.stats.current_hp < 1000 and far.stats.current_hp == 1000, "Area damage should use the selected enemy as the five-unit center")
	_check(caster.stats.current_mp == 44, "Area spells should spend MP only once")
	enemy.stats.current_hp = 1
	nearby.stats.current_hp = 1
	enemy.stats.level = 1
	nearby.stats.level = 1
	caster.stats.experience = 0
	caster.stats.current_mp = 50
	caster._execute_spell(area)
	_resolve_projectiles()
	_check(caster.stats.experience == 20 and caster.stats.current_mp == 44, "An area killing blow should award experience for each enemy and spend MP once")
	var ally := game.party[1]
	ally.stats.current_hp = ally.stats.max_hp - 10
	var ally_spell := {"target": &"ally", "effect": &"heal"}
	_check(SpellBook.valid_target(ally_spell, ally, true) and not SpellBook.valid_target(ally_spell, enemy), "Healing should target injured living allies, not enemies")
	var revive_spell := {"target": &"ko_ally", "effect": &"revive"}
	_check(not SpellBook.valid_target(revive_spell, ally), "Revival should reject living allies")
	caster.charge_target = ally
	caster.stats.current_mp = 50
	var healing := {"id": &"test_heal", "effect": &"heal", "mp_cost": 6, "heal_fraction": 0.25}
	caster._execute_spell(healing)
	_check(ally.stats.current_hp == ally.stats.max_hp and caster.stats.current_mp == 44, "Effective healing should cap HP and spend MP")
	_check(not SpellBook.valid_target(ally_spell, ally, true), "Tactics should not heal an uninjured ally")
	caster._execute_spell(healing)
	_check(caster.stats.current_mp == 38, "Overhealing should not refund MP")

func _resolve_projectiles() -> void:
	for child in game.get_children():
		if child is FireProjectile and not child.is_queued_for_deletion():
			child._process(2.9)

func _test_slime_affinities() -> void:
	var elements: Array[StringName] = [&"earth", &"water", &"lightning", &"fire", &"air", &"ice"]
	var kinds := [CombatDamage.Affinity.ABSORB, CombatDamage.Affinity.IMMUNE, CombatDamage.Affinity.WEAK]
	var seen := {}
	seed(731)
	for i in range(256):
		var slime := game._create_enemy(3)
		var affinities := slime.affinities
		_check(affinities.size() == 1, "Each skeleton mage should have exactly one non-neutral affinity")
		for element in affinities:
			_check(element in elements and affinities[element] in kinds, "Skeleton mage affinity should use a known element and allowed kind")
			seen["%s:%d" % [element, affinities[element]]] = true
		slime.free()
	for element in elements:
		for kind in kinds:
			_check(seen.has("%s:%d" % [element, kind]), "Spawned slimes should be able to have every element and affinity combination")
