extends SceneTree

var failures := 0
var game: GameManager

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
	var caster := game.party[2]
	caster.set_physics_process(false)
	for enemy in game.enemies:
		enemy.set_physics_process(false)
	_test_passive_regeneration(caster)
	await _test_pause(caster)
	_test_spell_refund(caster, game.enemies[0])
	game.queue_free()
	paused = false
	if failures == 0:
		print("MP restoration tests passed")
		quit(0)
	else:
		push_error("%d MP restoration test(s) failed" % failures)
		quit(1)

func _test_passive_regeneration(caster: PlayerCharacter) -> void:
	caster.stats.current_mp = 10
	caster._physics_process(1.0)
	_check(caster.stats.current_mp == 10 and is_equal_approx(caster.mp_regen_progress, 0.5), "One second should accumulate half an MP")
	caster._physics_process(1.0)
	_check(caster.stats.current_mp == 11 and is_zero_approx(caster.mp_regen_progress), "Two seconds should restore one MP")
	caster.stats.current_mp = 10
	caster.mp_regen_progress = 0.0
	for tick in range(119):
		caster._physics_process(1.0 / 60.0)
	_check(caster.stats.current_mp == 10, "MP should not regenerate before two seconds")
	caster._physics_process(1.0 / 60.0)
	_check(caster.stats.current_mp == 11, "Two seconds at 60 physics ticks per second should restore one MP")
	caster.stats.current_mp = caster.stats.max_mp - 1
	caster._physics_process(5.0)
	_check(caster.stats.current_mp == caster.stats.max_mp and is_zero_approx(caster.mp_regen_progress), "Regeneration should cap at maximum without banking excess")
	caster.stats.current_mp -= 1
	caster._physics_process(1.0)
	_check(caster.stats.current_mp == caster.stats.max_mp - 1, "Excess regeneration must not carry over after spending MP")
	caster.state = PlayerCharacter.State.DEAD
	var progress := caster.mp_regen_progress
	caster._physics_process(10.0)
	_check(caster.stats.current_mp == caster.stats.max_mp - 1 and caster.mp_regen_progress == progress, "Regeneration should pause while KO")
	caster.state = PlayerCharacter.State.IDLE

func _test_pause(caster: PlayerCharacter) -> void:
	caster.stats.current_mp = 10
	caster.mp_regen_progress = 0.0
	caster.set_physics_process(true)
	await create_timer(0.2).timeout
	_check(caster.mp_regen_progress > 0.0, "Regeneration should run during ordinary play")
	paused = true
	var progress := caster.mp_regen_progress
	await create_timer(0.2, true).timeout
	_check(caster.stats.current_mp == 10 and caster.mp_regen_progress == progress, "Regeneration must stop while the game is paused")
	paused = false
	caster.set_physics_process(false)

func _test_spell_refund(caster: PlayerCharacter, enemy: Enemy) -> void:
	caster.stats.level = 5
	_check(caster.stats.select_job(1, &"red_mage") == CharacterStats.JobResult.OK, "Caster should select Red Mage")
	caster.stats.learned_skill_ids.append(&"1_red_mage_spell_pyre")
	enemy.stats.max_hp = 1000
	enemy.stats.current_hp = 1000
	enemy.stats.defense = 0
	caster.stats.current_mp = 50
	caster.start_charge("magic:pyre", enemy, 2.0)
	caster._execute_action()
	_check(enemy.stats.current_hp < 1000 and caster.stats.current_mp == 45, "Manual Pyre should spend 6 MP and refund one after damage")

	caster.stats.current_mp = 50
	var tactic := Tactic.new()
	tactic.enabled = true
	tactic.condition = Tactic.Condition.ENEMY_CLOSEST
	tactic.action = Tactic.Action.SPELL_FIRE
	var tactics: Array[Tactic] = [tactic]
	var result := TacticsEngine.evaluate(caster, tactics, game.party, game.enemies, game.party[0], game.items)
	_check(result.get("action") == "magic:pyre", "A Pyre tactic should select the learned spell")
	if not result.is_empty():
		caster.start_charge(result["action"], result["target"], result["charge_time"])
		caster._execute_action()
		_check(caster.stats.current_mp == 45, "Tactics Pyre should use the same one-MP refund")

	enemy.stats.current_hp = 0
	enemy.state = Enemy.State.DEAD
	caster.stats.current_mp = 50
	caster.start_charge("magic:pyre", enemy, 2.0)
	caster._execute_action()
	_check(caster.stats.current_mp == 50, "A spell with a dead target must be cancelled without spending MP")

	enemy.stats.current_hp = 1000
	enemy.state = Enemy.State.IDLE
	caster.stats.current_mp = 5
	caster.start_charge("magic:pyre", enemy, 2.0)
	caster._execute_action()
	_check(caster.stats.current_mp == 5 and enemy.stats.current_hp == 1000, "An unaffordable spell must not deal damage or refund MP")

	var affinities: Dictionary[StringName, int] = {&"fire": CombatDamage.Affinity.IMMUNE}
	enemy.affinities = affinities
	caster.stats.current_mp = 50
	caster.start_charge("magic:pyre", enemy, 2.0)
	caster._execute_action()
	_check(caster.stats.current_mp == 44 and enemy.stats.current_hp == 1000, "An immune target should take no damage and grant no refund")
	affinities[&"fire"] = CombatDamage.Affinity.ABSORB
	enemy.affinities = affinities
	enemy.stats.current_hp = 900
	caster.stats.current_mp = 50
	caster.start_charge("magic:pyre", enemy, 2.0)
	caster._execute_action()
	_check(caster.stats.current_mp == 44 and enemy.stats.current_hp > 900, "Absorbed spell damage should heal the enemy without an MP refund")
	affinities.clear()
	enemy.affinities = affinities

	caster.stats.current_mp = 20
	caster.start_charge("attack", enemy, 1.5)
	caster._execute_action()
	_check(caster.stats.current_mp == 20, "Weapon damage must not refund MP")
	caster.stats.current_hp = 50
	caster.start_charge("item:potion", caster, 0.75)
	caster._execute_action()
	_check(caster.stats.current_mp == 20, "Healing items must not refund MP")

	enemy.stats.current_hp = 1
	enemy.stats.level = 1
	caster.stats.current_mp = 50
	caster.stats.experience = 0
	caster.start_charge("magic:pyre", enemy, 2.0)
	caster._execute_action()
	_check(caster.stats.current_mp == 45 and caster.stats.experience == 10, "A killing spell should refund MP and award experience")
