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
	var enemy := game.enemies[0]
	caster.set_physics_process(false)
	enemy.set_physics_process(false)
	caster.position = Vector3.ZERO
	enemy.position = Vector3(2, 0, 0)
	enemy.stats.max_hp = 100000
	enemy.stats.current_hp = enemy.stats.max_hp
	enemy.stats.defense = 0
	caster.stats.level = 5
	caster.stats.select_job(1, &"red_mage")
	caster.stats.learned_skill_ids.append_array([&"1_red_mage_spell_pyre", &"1_red_mage_spell_pyrara"])

	caster.stats.current_mp = 10
	caster._physics_process(60.0)
	_check(caster.stats.current_mp == 10, "Waiting must not restore MP")
	caster.start_charge("magic:pyre", enemy, 1.25)
	caster._execute_action()
	_check(caster.stats.current_mp == 4, "Damaging spells should spend their full cost")
	caster.start_charge("attack", enemy, 2.0)
	caster._execute_action()
	_check(caster.stats.current_mp == 6, "A damaging weapon attack should restore 2 MP")
	caster.stats.current_mp = caster.stats.max_mp - 1
	caster.start_charge("attack", enemy, 2.0)
	caster._execute_action()
	_check(caster.stats.current_mp == caster.stats.max_mp, "Attack recovery must not exceed maximum MP")
	enemy.stats.current_hp = 0
	enemy.state = Enemy.State.DEAD
	caster.stats.current_mp = 0
	caster.start_charge("attack", enemy, 2.0)
	caster._execute_action()
	_check(caster.stats.current_mp == 0, "A hit on a defeated enemy must not restore MP")

	enemy.stats.current_hp = enemy.stats.max_hp
	enemy.state = Enemy.State.IDLE
	caster.stats.current_mp = 50
	for i in range(2):
		caster.start_charge("magic:pyrara", enemy, 3.0)
		caster._execute_action()
	_check(caster.stats.current_mp == 2, "Repeated high-tier spells must exhaust a 50 MP pool")
	caster.start_charge("magic:pyrara", enemy, 3.0)
	caster._handle_charging(3.0)
	_check(caster.stats.current_mp == 2 and caster.state == PlayerCharacter.State.IDLE, "Unaffordable spells must cancel")
	caster.start_charge("attack", enemy, 2.0)
	caster._execute_action()
	_check(caster.stats.current_mp == 4, "Attacks must restore MP after exhaustion")
	caster.start_charge("attack", enemy, 2.0)
	caster._execute_action()
	caster.start_charge("magic:pyre", enemy, 1.25)
	caster._execute_action()
	_check(caster.stats.current_mp == 0, "Weapon attacks should make an affordable basic spell usable again")
	caster.stats.max_mp = 200
	caster.stats.current_mp = 200
	for i in range(8):
		caster.start_charge("magic:pyrara", enemy, 3.0)
		caster._execute_action()
	_check(caster.stats.current_mp == 8, "Repeated high-tier spells must also exhaust a larger MP pool")
	caster.start_charge("magic:pyrara", enemy, 3.0)
	caster._handle_charging(3.0)
	_check(caster.stats.current_mp == 8 and caster.state == PlayerCharacter.State.IDLE, "Higher maximum MP must not make repeated spells free")
	caster.stats.current_mp = 1
	caster.stats.experience = caster.stats.exp_to_next_level() - 1
	caster.gain_exp(1)
	_check(caster.stats.current_mp == 1, "Leveling up in an arena must not refill MP")
	game._advance_stage()
	_check(caster.stats.current_mp == caster.stats.max_mp, "Entering a new arena must refill MP")

	game.queue_free()
	if failures == 0:
		print("MP restoration tests passed")
		quit(0)
	else:
		push_error("%d MP restoration test(s) failed" % failures)
		quit(1)
