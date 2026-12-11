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
	enemy.damage_taken.connect(func(_enemy, amount): damage_events.append(amount))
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
	enemy.queue_free()
	attacker.queue_free()
