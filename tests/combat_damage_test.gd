extends SceneTree

const Damage = preload("res://resources/combat_damage.gd")
const EnemyScript = preload("res://scripts/enemy.gd")

var failures := 0
var hp_events := 0
var damage_events: Array[int] = []
var heal_events: Array[int] = []
var deaths := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	var enemy := EnemyScript.new()
	enemy.stats = CharacterStats.new()
	enemy.stats.max_hp = 100
	enemy.stats.current_hp = 100
	enemy.stats.defense = 5
	root.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.hp_changed.connect(func(_enemy): hp_events += 1)
	enemy.damage_taken.connect(func(_enemy, amount, _critical): damage_events.append(amount))
	enemy.healed.connect(func(_enemy, amount): heal_events.append(amount))
	enemy.died.connect(func(_enemy): deaths += 1)

	_check(enemy.take_hit(12) == 7, "Physical damage uses full defense")
	_check(enemy.take_hit(0) == 1, "Physical damage retains the minimum of one")
	_check(enemy.take_spell_hit(10.0) == 7, "Spell damage uses half defense and floors after calculation")
	_check(enemy.take_spell_hit(2.0) == 1, "Spell damage clamps before affinity")
	_check(enemy.take_spell_hit(4.4, [&"unknown"]) == 1, "Unknown elements are neutral and fractional power is retained")
	var config: Dictionary[StringName, int] = {
		&"fire": Damage.Affinity.WEAK,
		&"ice": Damage.Affinity.RESISTANT,
		&"water": Damage.Affinity.ABSORB,
		&"lightning": Damage.Affinity.IMMUNE,
	}
	_check(enemy.set_affinities(config), "Valid affinities should be accepted")
	config[&"fire"] = Damage.Affinity.IMMUNE
	_check(enemy.affinities[&"fire"] == Damage.Affinity.WEAK, "Configuration must be copied")
	var exposed := enemy.affinities
	exposed[&"fire"] = Damage.Affinity.IMMUNE
	_check(enemy.affinities[&"fire"] == Damage.Affinity.WEAK, "Reading affinities must not bypass validation")
	var invalid: Dictionary[StringName, int] = {&"water": Damage.Affinity.ABSORB, &"fire": Damage.Affinity.ABSORB}
	_check(not enemy.set_affinities(invalid) and enemy.affinities.size() == 4, "Reject multiple absorptions without changing configuration")
	invalid = {&"fire": 99}
	_check(not enemy.set_affinities(invalid), "Reject invalid affinity values")
	invalid = {&"": Damage.Affinity.WEAK}
	_check(not enemy.set_affinities(invalid), "Reject empty element names")
	enemy.affinities = enemy.affinities
	_check(enemy.affinities.size() == 4, "Exported affinity property accepts valid configuration")

	enemy.stats.current_hp = 100
	_check(enemy.take_hit(15, [&"fire", &"ice", &"fire"]) == 7, "Distinct physical affinities multiply once")
	_check(enemy.take_spell_hit(12.5, [&"fire", &"ice", &"ice"]) == 7, "Distinct spell affinities multiply once")
	_check(enemy.take_spell_hit(7.4, [&"fire"]) == 7, "Fractional spell power is preserved until after affinity")
	_check(enemy.take_hit(5, [&"ice"]) == 1, "Nonzero fractional physical damage rounds up to minimum one")
	_check(enemy.take_spell_hit(3.0, [&"ice"]) == 1, "Nonzero fractional spell damage rounds up to minimum one")
	var before_events := hp_events
	_check(enemy.take_hit(100, [&"water", &"lightning"]) == 0, "Immunity overrides physical absorption")
	_check(enemy.take_spell_hit(100.0, [&"lightning", &"fire"]) == 0, "Immunity overrides spell minimum and weakness")
	_check(hp_events == before_events, "Immunity emits no HP change")

	enemy.stats.current_hp = 80
	_check(enemy.take_hit(15, [&"water", &"fire", &"water"]) == -15, "Absorption heals with distinct weakness multiplier")
	_check(enemy.take_spell_hit(12.5, [&"water", &"fire"]) == -5, "Absorption healing is capped at maximum HP")
	_check(heal_events == [15, 5], "Healing signal reports actual restored HP")
	before_events = hp_events
	_check(enemy.take_spell_hit(10.0, [&"water"]) == 0 and hp_events == before_events, "Overhealing emits no signal")

	enemy.stats.current_hp = 3
	_check(enemy.take_hit(100) == 3, "Killing damage returns actual remaining HP")
	_check(enemy.state == EnemyScript.State.DEAD and deaths == 1, "Killing damage marks dead and emits death synchronously")
	_check(damage_events.back() == 3, "Damage signal reports actual killing damage")
	before_events = hp_events
	_check(enemy.take_hit(100) == 0 and enemy.take_spell_hit(100.0, [&"water"]) == 0, "Dead enemies ignore damage and absorption")
	_check(deaths == 1 and hp_events == before_events, "Dead enemies emit no further events")

	enemy.queue_free()
	_test_killing_blow_exp()
	_test_critical_hits()
	if failures == 0:
		print("Combat damage tests passed")
		quit(0)
	else:
		push_error("%d combat damage test(s) failed" % failures)
		quit(1)

func _test_killing_blow_exp() -> void:
	var enemy := EnemyScript.new()
	enemy.stats = CharacterStats.new()
	enemy.stats.current_hp = 1
	enemy.stats.level = 2
	root.add_child(enemy)
	enemy.set_physics_process(false)
	var attacker := PlayerCharacter.new()
	attacker.stats = CharacterStats.new()
	root.add_child(attacker)
	attacker.set_physics_process(false)
	attacker.start_charge("attack", enemy, 1.0)
	attacker._execute_action()
	_check(enemy.state == EnemyScript.State.DEAD and attacker.stats.experience == 20, "Existing attack caller awards killing-blow EXP")
	var next_enemy := EnemyScript.new()
	next_enemy.stats = CharacterStats.new()
	next_enemy.stats.current_hp = 100
	root.add_child(next_enemy)
	next_enemy.set_physics_process(false)
	attacker.start_charge("attack", next_enemy, 1.0)
	attacker._execute_action()
	attacker._handle_acting(attacker.acting_duration)
	_check(attacker.state == PlayerCharacter.State.IDLE, "An attack should not auto-repeat after its action completes")
	attacker.is_leader = true
	attacker.position = Vector3.ZERO
	next_enemy.stats.current_hp = 100
	next_enemy.position = Vector3(20, 0, 0)
	attacker.start_charge("attack", next_enemy, 1.0)
	attacker.apply_leader_input(Vector2(-1, 0), Basis.IDENTITY)
	attacker._handle_charging(1.0)
	_check(attacker.state == PlayerCharacter.State.CHARGING and attacker.charge_time >= attacker.charge_duration, "A fully charged attack should wait while its target is out of range")
	_check(next_enemy.stats.current_hp == 100, "An out-of-range attack should not damage its target")
	_check(attacker.velocity.x < 0, "Leader input should override auto-approach movement")
	attacker.apply_leader_input(Vector2.ZERO, Basis.IDENTITY)
	attacker._handle_charging(0.0)
	_check(attacker.state == PlayerCharacter.State.CHARGING and attacker.velocity.x > 0, "Auto-approach should resume when leader movement input stops")
	next_enemy.position = Vector3(2, 0, 0)
	attacker._handle_charging(0.0)
	_check(attacker.state == PlayerCharacter.State.ACTING and next_enemy.stats.current_hp < 100, "A fully charged attack should execute when its target is back in range")
	enemy.queue_free()
	next_enemy.queue_free()
	attacker.queue_free()

func _test_critical_hits() -> void:
	var stats := CharacterStats.new()
	_check(is_equal_approx(stats.critical_hit_chance(), 0.01), "Starting Luck should give 1% critical chance")
	stats.luck = -10
	_check(stats.critical_hit_chance() == 0.0 and not stats.roll_critical_hit(), "Critical chance should clamp at zero")
	stats.luck = 111
	_check(is_equal_approx(stats.critical_hit_chance(), 0.505), "Critical chance should scale linearly with Luck")
	seed(456)
	var expected_rolls: Array[bool] = []
	for _roll in range(32):
		expected_rolls.append(randf() < stats.critical_hit_chance())
	seed(456)
	var actual_rolls: Array[bool] = []
	for _roll in range(32):
		actual_rolls.append(stats.roll_critical_hit())
	_check(actual_rolls == expected_rolls and true in actual_rolls and false in actual_rolls, "Critical hits should independently use Luck against a random roll")
	stats.luck = 217
	_check(stats.critical_hit_chance() == 1.0 and stats.roll_critical_hit(), "Maximum reference Luck should guarantee a critical hit")
	stats.luck = 300
	_check(stats.critical_hit_chance() == 1.0, "Critical chance should clamp at 100%")

	var game := GameManager.new()
	var mage := game._create_player_character("Mage", Color.WHITE)
	for _level in range(99):
		mage.stats.level_up()
	mage.stats.select_job(1, &"green_mage")
	mage.stats.select_job(2, &"blue_mage")
	for node in SkillGrid.CORE_NODES + SkillGrid.job_nodes(&"green_mage", 1) + SkillGrid.job_nodes(&"blue_mage", 2):
		if node["effect"] == SkillGrid.Effect.LUCK:
			mage.stats.luck += node["amount"]
	_check(mage.stats.luck == 217 and mage.stats.critical_hit_chance() == 1.0, "Level 100 Mage with all available Luck bonuses should reach 100%")
	mage.free()
	game.free()

	var attacker := PlayerCharacter.new()
	attacker.stats = CharacterStats.new()
	attacker.stats.luck = 217
	root.add_child(attacker)
	attacker.set_physics_process(false)
	var enemy := EnemyScript.new()
	enemy.stats = CharacterStats.new()
	enemy.stats.max_hp = 1000
	enemy.stats.current_hp = 1000
	root.add_child(enemy)
	enemy.set_physics_process(false)

	seed(125)
	var attack_damage := maxi(1, attacker._calculate_damage() - enemy.stats.defense)
	seed(125)
	attacker.start_charge("attack", enemy, 1.0)
	attacker._execute_action()
	_check(1000 - enemy.stats.current_hp == int(floor(attack_damage * 1.5)), "Player weapon criticals should multiply damage after defense")

	enemy.stats.current_hp = 1000
	attacker.stats.level = 5
	attacker.stats.select_job(1, &"red_mage")
	attacker.stats.learned_skill_ids.append(&"1_red_mage_spell_pyre")
	attacker.charge_target = enemy
	seed(125)
	var power := (2.0 * attacker.stats.get_magic_power() + 1.5 * attacker.stats.level) * randf_range(0.9, 1.1)
	var spell_damage := Damage.resolve(power, enemy.stats.defense, 0.5, [&"fire"], {})
	seed(125)
	attacker._execute_spell(SpellBook.definition(&"pyre"))
	for child in root.get_children():
		if child is FireProjectile and not child.is_queued_for_deletion():
			child._process(2.9)
	_check(1000 - enemy.stats.current_hp == int(floor(spell_damage * 1.5)), "Spell criticals should multiply damage after defense")
	var affinity: Dictionary[StringName, int] = {&"fire": Damage.Affinity.IMMUNE}
	enemy.set_affinities(affinity)
	_check(enemy.take_spell_hit(100.0, [&"fire"], true) == 0, "Critical hits cannot bypass immunity")
	affinity[&"fire"] = Damage.Affinity.ABSORB
	enemy.set_affinities(affinity)
	enemy.stats.current_hp = 500
	_check(enemy.take_spell_hit(12.5, [&"fire"], true) == -10, "Critical hits must not amplify absorption healing")

	attacker.stats.current_hp = 100
	attacker.position = Vector3.ZERO
	enemy.position = Vector3.ZERO
	enemy.stats.luck = 217
	enemy.charge_target = attacker
	seed(125)
	var incoming := maxi(1, enemy._calculate_damage() - attacker.stats.defense)
	seed(125)
	enemy._execute_attack()
	_check(100 - attacker.stats.current_hp == int(floor(incoming * 1.5)), "Enemy weapon criticals should multiply damage after defense")
	attacker.queue_free()
	enemy.queue_free()
