extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	var parent := Node3D.new()
	parent.position = Vector3(10, 2, -4)
	parent.rotation.y = 0.7
	root.add_child(parent)

	var projectile := FireProjectile.new()
	parent.add_child(projectile)
	projectile.set_process(false)
	var target := Vector3(3, 0, 5)
	var color := Color(0.2, 0.5, 1.0)
	projectile.setup(target + Vector3(0, -0.5, 0), target, color)
	projectile._process(0.01)

	_check(projectile.is_queued_for_deletion(), "The projectile should be removed after reaching its target")
	_check(parent.get_child_count() == 2, "The projectile should spawn a flash")
	if parent.get_child_count() == 2:
		var flash := parent.get_child(1) as MeshInstance3D
		_check(flash.global_position.is_equal_approx(target + Vector3(0, 0.5, 0)), "The flash should appear at the world-space target")
		var material := flash.get_surface_override_material(0) as StandardMaterial3D
		_check(material.emission == color, "The flash should retain the spell color")
		await create_timer(0.8).timeout
		_check(not is_instance_valid(flash), "The flash should disappear after fading")

	parent.queue_free()
	_test_combat_impact()
	if failures == 0:
		print("Fire projectile tests passed")
		quit(0)
	else:
		push_error("%d fire projectile test(s) failed" % failures)
		quit(1)

func _test_combat_impact() -> void:
	var game := GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	var caster := game.party[0]
	var target := game.enemies[0]
	caster.set_physics_process(false)
	target.set_physics_process(false)
	caster.position = Vector3.ZERO
	target.position = Vector3(6, 0, 0)
	target.stats.max_hp = 1000
	target.stats.current_hp = 1000
	target.stats.defense = 0
	caster.stats.level = 5
	caster.stats.select_job(1, &"red_mage")
	caster.stats.learned_skill_ids.append(&"1_red_mage_spell_pyre")
	caster.stats.current_mp = 50
	var damage_events: Array[int] = []
	target.damage_taken.connect(func(_target, amount, _critical): damage_events.append(amount))
	caster.start_charge("magic:pyre", target, 1.0)
	caster._execute_action()
	var projectile := _last_projectile(game)
	_check(projectile != null, "A damaging spell should launch a projectile")
	_check(target.stats.current_hp == 1000 and damage_events.is_empty() and _floating_count(game) == 0, "Spell damage and floating numbers must wait for impact")
	if projectile:
		projectile.set_process(false)
		projectile._process(0.1)
		_check(target.stats.current_hp == 1000 and damage_events.is_empty(), "A projectile in flight must not deal damage")
		target.position = Vector3(8, 0, 0)
		projectile._process(1.0)
		_check(target.stats.current_hp < 1000 and damage_events.size() == 1 and _floating_count(game) == 1, "Spell impact on a moving target should deal damage and show one floating number")
		projectile._process(1.0)
		_check(damage_events.size() == 1, "A projectile must not deal damage twice")

	target.stats.current_hp = 1
	caster.stats.experience = 0
	caster.charge_target = target
	caster._execute_spell(SpellBook.definition(&"pyre"))
	var killing_shot := _last_projectile(game)
	_check(target.stats.current_hp == 1 and caster.stats.experience == 0, "A killing spell should award no experience before impact")
	if killing_shot:
		killing_shot.set_process(false)
		killing_shot._process(1.0)
		_check(target.state == Enemy.State.DEAD and caster.stats.experience == 10 * target.stats.level, "A killing projectile should award experience at impact")

	var attacker := game._create_enemy(2)
	game.add_child(attacker)
	attacker.set_physics_process(false)
	attacker.position = Vector3(6, 0, 0)
	caster.stats.current_hp = caster.stats.max_hp
	caster.stats.agility = 0
	var caster_hp := caster.stats.current_hp
	var before_numbers := _floating_count(game)
	attacker.charge_target = caster
	attacker._execute_attack()
	var incoming := _last_projectile(game)
	_check(incoming != null and caster.stats.current_hp == caster_hp and _floating_count(game) == before_numbers, "Enemy ranged damage and numbers must wait for impact")
	if incoming:
		incoming.set_process(false)
		attacker.free()
		incoming._process(1.0)
		_check(caster.stats.current_hp < caster_hp and _floating_count(game) == before_numbers + 1, "An in-flight projectile should still hit and show damage if its attacker is removed")

	var removed_target := game._create_enemy(1)
	game.add_child(removed_target)
	removed_target.set_physics_process(false)
	removed_target.position = Vector3(6, 0, 0)
	caster.charge_target = removed_target
	caster._execute_spell(SpellBook.definition(&"pyre"))
	var orphan := _last_projectile(game)
	removed_target.free()
	if orphan:
		orphan.set_process(false)
		orphan._process(1.0)
		_check(orphan.is_queued_for_deletion(), "A projectile should be removed safely if its target disappears")

	var miss_attacker := game._create_enemy(2)
	game.add_child(miss_attacker)
	miss_attacker.set_physics_process(false)
	miss_attacker.position = Vector3(6, 0, 0)
	miss_attacker.darkness_remaining = 5.0
	miss_attacker.attack_missed.connect(game._on_enemy_attack_missed)
	miss_attacker.charge_target = caster
	var hp_before_miss := caster.stats.current_hp
	var numbers_before_miss := _floating_count(game)
	miss_attacker._execute_attack()
	var missed_shot := _last_projectile(game)
	_check(_floating_count(game) == numbers_before_miss, "A missed projectile should not show MISS at launch")
	if missed_shot:
		missed_shot.set_process(false)
		missed_shot._process(1.0)
		_check(caster.stats.current_hp == hp_before_miss and _floating_count(game) == numbers_before_miss + 1, "A missed projectile should show MISS without dealing damage at impact")
	game.free()

func _last_projectile(parent: Node) -> FireProjectile:
	for index in range(parent.get_child_count() - 1, -1, -1):
		var child := parent.get_child(index)
		if child is FireProjectile and not child.is_queued_for_deletion():
			return child
	return null

func _floating_count(parent: Node) -> int:
	var count := 0
	for child in parent.get_children():
		if child is FloatingNumber and not child.is_queued_for_deletion():
			count += 1
	return count
