extends SceneTree

var failures := 0
var game: GameManager

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _eval(caster: PlayerCharacter, condition: Tactic.Condition) -> Dictionary:
	var tactic := Tactic.new()
	tactic.enabled = true
	tactic.condition = condition
	tactic.action = Tactic.Action.SPELL
	tactic.spell_id = &"pyre"
	var fallback := Tactic.new()
	fallback.enabled = true
	fallback.condition = Tactic.Condition.ENEMY_CLOSEST
	fallback.action = Tactic.Action.ATTACK
	var tactics: Array[Tactic] = [tactic, fallback]
	return TacticsEngine.evaluate(caster, tactics, game.party, game.enemies, game.party[0], game.items)

func _input(editor: TacticsEditor, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	editor.handle_input(event)

func _test_leader_target() -> void:
	var leader := game.party[0]
	var follower := game.party[1]
	var first := game._create_enemy(0)
	var second := game._create_enemy(1)
	game.add_child(first)
	game.add_child(second)
	first.stats.current_hp = 1000
	second.stats.current_hp = 1000
	var tactic := Tactic.new()
	tactic.enabled = true
	tactic.condition = Tactic.Condition.ENEMY_LEADER_TARGET
	tactic.action = Tactic.Action.ATTACK
	var tactics: Array[Tactic] = [tactic]

	_check(TacticsEngine.evaluate(follower, tactics, game.party, game.enemies, leader, game.items).is_empty(), "No leader target should leave the tactic unmatched")
	leader.start_charge("attack", first, 1.0)
	_check(TacticsEngine.evaluate(follower, tactics, game.party, game.enemies, leader, game.items).get("target") == first, "A leader's active target should be available to followers")
	leader._execute_action()
	_check(leader.charge_target == null and TacticsEngine.evaluate(follower, tactics, game.party, game.enemies, leader, game.items).get("target") == first, "Followers should remember the target after an attack completes")
	var saved_tactics := follower.tactics
	follower.tactics = tactics
	follower.tactic_cooldown = 0.0
	game.party[2].tactic_cooldown = 100.0
	game._handle_tactics(0.0)
	_check(follower.state == PlayerCharacter.State.CHARGING and follower.charge_target == first, "A follower should start its tactic during the leader's gap between attacks")
	follower.cancel_charge()
	follower.tactics = saved_tactics
	leader._handle_acting(leader.acting_duration)
	leader.start_charge("attack", first, 1.0)
	leader.cancel_charge()
	leader.start_charge("item:potion", follower, 1.0)
	_check(TacticsEngine.evaluate(follower, tactics, game.party, game.enemies, leader, game.items).get("target") == first, "Cancelling a charge or targeting an ally must not erase the last enemy")
	leader.start_charge("magic:pyre", second, 1.0)
	_check(TacticsEngine.evaluate(follower, tactics, game.party, game.enemies, leader, game.items).get("target") == second, "Selecting another enemy with a spell should update the target")
	first.take_hit(2000)
	_check(leader.last_enemy_target == second, "An old target dying must not clear the new target")

	follower.start_charge("attack", second, 1.0)
	follower.cancel_charge()
	game._switch_leader(1)
	_check(TacticsEngine.evaluate(leader, tactics, game.party, game.enemies, follower, game.items).get("target") == second, "The current leader's own remembered target should be used after switching")
	second.take_hit(2000)
	_check(leader.last_enemy_target == null and follower.last_enemy_target == null, "Enemy death should clear every character's remembered target")
	_check(TacticsEngine.evaluate(leader, tactics, game.party, game.enemies, follower, game.items).is_empty(), "A defeated leader target must not match")
	game._switch_leader(0)
	leader.cancel_charge()

	var removed := game._create_enemy(2)
	game.add_child(removed)
	leader.start_charge("attack", removed, 1.0)
	game.remove_child(removed)
	_check(leader.last_enemy_target == null, "Removing an enemy should clear stale target references")
	removed.free()
	leader.cancel_charge()

func _test_action_picker(caster: PlayerCharacter) -> void:
	var editor := game.tactics_editor
	editor.character_index = 2
	editor.open_editor()
	editor.cursor_col = TacticsEditor.Column.ACTION
	_input(editor, &"action_confirm")
	_check(editor.picker_list.get_child_count() == Tactic.all_actions().size(), "Unlearned spells must not appear in the action picker")
	_input(editor, &"menu_up")
	_input(editor, &"action_confirm")
	_check(caster.tactics[0].action == Tactic.Action.ITEM_REVIVE, "Picker navigation must select the displayed non-spell action")

	caster.stats.level = 5
	_check(caster.stats.select_job(1, &"red_mage") == CharacterStats.JobResult.OK, "Caster should select Red Mage")
	_input(editor, &"action_confirm")
	_check(editor.picker_list.get_child_count() == Tactic.all_actions().size(), "Selecting a job alone must not show unlearned spells")
	_input(editor, &"action_cancel")
	caster.stats.learned_skill_ids.append(&"1_red_mage_spell_pyre")
	caster.stats.current_mp = 0
	_input(editor, &"action_confirm")
	var last := editor.picker_list.get_child_count() - 1
	_check(last == Tactic.all_actions().size() and editor.picker_list.get_child(last).text.contains("Pyre"), "Learned spells should appear even with insufficient MP")
	_input(editor, &"menu_up")
	_input(editor, &"action_confirm")
	_check(caster.tactics[0].action == Tactic.Action.SPELL and caster.tactics[0].spell_id == &"pyre", "Selecting the displayed learned spell should configure that spell")
	_input(editor, &"tactics_prev_char")
	_input(editor, &"action_confirm")
	_check(editor.picker_list.get_child_count() == Tactic.all_actions().size(), "The picker should use the current character's learned spells")
	_input(editor, &"action_cancel")
	editor.visible = false

func _test_weakness_conditions() -> void:
	var caster := game.party[1]
	var neutral := game._create_enemy(0)
	var weak := game._create_enemy(1)
	var dead := game._create_enemy(2)
	game.add_child(neutral)
	game.add_child(weak)
	game.add_child(dead)
	dead.state = Enemy.State.DEAD
	var enemies: Array[Enemy] = [neutral, dead, weak]
	var tactic := Tactic.new()
	tactic.enabled = true
	tactic.action = Tactic.Action.ATTACK
	var fallback := Tactic.new()
	fallback.enabled = true
	fallback.condition = Tactic.Condition.ENEMY_CLOSEST
	fallback.action = Tactic.Action.ATTACK
	var tactics: Array[Tactic] = [tactic, fallback]
	for condition in Tactic.WEAKNESS_ELEMENTS:
		var element: StringName = Tactic.WEAKNESS_ELEMENTS[condition]
		var affinity: Dictionary[StringName, int] = {element: CombatDamage.Affinity.WEAK}
		weak.set_affinities(affinity)
		dead.set_affinities(affinity)
		tactic.condition = condition
		_check(Tactic.condition_is_enemy(condition) and condition in Tactic.all_conditions(), "Weakness conditions should be available as enemy conditions")
		_check(TacticsEngine.evaluate(caster, tactics, game.party, enemies, game.party[0], game.items).get("target") == weak, "Weakness condition should choose a living enemy weak to %s" % element)
		affinity[element] = CombatDamage.Affinity.RESISTANT
		weak.set_affinities(affinity)
		var without_fallback: Array[Tactic] = [tactic]
		_check(TacticsEngine.evaluate(caster, without_fallback, game.party, enemies, game.party[0], game.items).is_empty(), "Neutral, resistant and defeated enemies must not match %s weakness" % element)
		_check(not TacticsEngine.evaluate(caster, tactics, game.party, enemies, game.party[0], game.items).is_empty(), "A nonmatching weakness should fall through")
	neutral.queue_free()
	weak.queue_free()
	dead.queue_free()

func _test_situational_conditions() -> void:
	var first := game._create_enemy(0)
	var second := game._create_enemy(0)
	var dead := game._create_enemy(0)
	for enemy in [first, second, dead]:
		game.add_child(enemy)
		enemy.set_physics_process(false)
		enemy.stats.max_hp = 100
		enemy.stats.current_hp = 100
	first.position = Vector3.ZERO
	second.position = Vector3(SpellBook.AREA_RADIUS, 0, 0)
	dead.position = Vector3.ZERO
	dead.stats.current_hp = 0
	dead.state = Enemy.State.DEAD
	var enemies: Array[Enemy] = [first, second, dead]
	var tactic := Tactic.new()
	tactic.enabled = true
	tactic.action = Tactic.Action.ATTACK
	var tactics: Array[Tactic] = [tactic]
	tactic.condition = Tactic.Condition.ENEMY_CLUSTERED
	_check(TacticsEngine.evaluate(game.party[0], tactics, game.party, enemies, game.party[0], game.items).get("target") == first, "Enemies exactly at the area boundary should form a group")
	second.position.x += 0.01
	_check(TacticsEngine.evaluate(game.party[0], tactics, game.party, enemies, game.party[0], game.items).is_empty(), "Dead and out-of-radius enemies must not form a group")
	tactic.condition = Tactic.Condition.ENEMY_HP_LT_50
	first.stats.current_hp = 50
	second.stats.current_hp = 49
	_check(TacticsEngine.evaluate(game.party[0], tactics, game.party, enemies, game.party[0], game.items).get("target") == second, "Wounded condition must exclude exactly 50% HP")
	first.stats.current_hp = 10
	_check(TacticsEngine.evaluate(game.party[0], tactics, game.party, enemies, game.party[0], game.items).get("target") == first, "Wounded condition should prioritize the lowest HP percentage")
	for enemy in [first, second, dead]:
		enemy.queue_free()

func _run() -> void:
	game = GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	_test_leader_target()
	_test_weakness_conditions()
	_test_situational_conditions()
	var caster := game.party[2]
	var legacy := Tactic.new()
	legacy.enabled = true
	legacy.action = Tactic.Action.SPELL_FIRE
	_check(legacy.action == Tactic.Action.SPELL and legacy.spell_id == &"pyre" and legacy.enabled, "Legacy SPELL_FIRE should migrate to Pyre")

	caster.stats.current_mp = 50
	_check(not legacy.is_available(caster.stats), "Unlearned Pyre should be unavailable")
	_check(_eval(caster, Tactic.Condition.ENEMY_CLOSEST).get("action") == "attack", "Unlearned Pyre should fall through")
	_test_action_picker(caster)
	caster.stats.current_mp = 50
	_check(legacy.is_available(caster.stats), "Learned Pyre should be available")
	var result := _eval(caster, Tactic.Condition.ENEMY_CLOSEST)
	_check(result.get("action") == "magic:pyre" and result["target"] is Enemy and is_equal_approx(result["charge_time"], 1.25), "Learned Pyre should target an enemy using catalog timing")
	caster.stats.current_mp = 5
	_check(_eval(caster, Tactic.Condition.ENEMY_CLOSEST).get("action") == "attack", "Unaffordable Pyre should fall through")
	caster.stats.current_mp = 50
	_check(_eval(caster, Tactic.Condition.ALLY_ANY).get("action") == "attack", "Pyre must not target allies")
	_check(_eval(caster, Tactic.Condition.ALLY_KO).get("action") == "attack", "Pyre must not target KO allies")
	for enemy in game.enemies:
		enemy.state = Enemy.State.DEAD
	_check(_eval(caster, Tactic.Condition.ENEMY_ANY).is_empty(), "No living enemy should mean no action")

	game.queue_free()
	if failures == 0:
		print("Tactics spell tests passed")
		quit(0)
	else:
		push_error("%d tactics spell test(s) failed" % failures)
		quit(1)
