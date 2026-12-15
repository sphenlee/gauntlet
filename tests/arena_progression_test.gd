extends SceneTree

const GameScript = preload("res://scripts/main.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = GameScript.new()
	var first_stage_enemy := game._create_enemy(0)
	_check(first_stage_enemy.stats.max_hp == 40, "Stage 1 enemy HP should keep its existing value")
	_check(first_stage_enemy.stats.strength == 7, "Stage 1 enemy strength should keep its existing value")
	_check(first_stage_enemy.stats.defense == 3, "Stage 1 enemy defense should keep its existing value")
	first_stage_enemy.free()

	game.current_stage = 5
	game.stage_label = Label.new()
	game.add_child(game.stage_label)
	game._update_stage_display()
	_check(game.stage_label.text == "Stage 5", "Arena progression should display as a stage")
	var later_stage_enemy := game._create_enemy(0)
	_check(later_stage_enemy.stats.max_hp == 100, "Enemy HP should increase by 15 per stage")
	_check(later_stage_enemy.stats.strength == 11, "Enemy strength should increase by 1 per stage")
	_check(later_stage_enemy.stats.defense == 5, "Enemy defense should increase once every two stages")
	_check(later_stage_enemy.stats.character_name == "Goblin (Stage 5)", "Enemy name should identify its arena stage")
	later_stage_enemy.free()
	game.free()
	_test_encounters()

	if failures == 0:
		print("Arena progression tests passed")
		quit(0)
	else:
		push_error("%d arena progression test(s) failed" % failures)
		quit(1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _test_encounters() -> void:
	var game := GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	var brute := game._create_enemy(1)
	var archer := game._create_enemy(2)
	var goblin := game._create_enemy(0)
	_check(brute.stats.max_hp > goblin.stats.max_hp and brute.move_speed < archer.move_speed, "Brutes should be durable and slow")
	_check(archer.keep_distance and archer.attack_range > 2.0, "Skeleton archers should fight at range")
	game.add_child(archer)
	archer.set_physics_process(false)
	archer.position = Vector3(2, 0, 0)
	game.party[0].position = Vector3.ZERO
	archer.charge_target = game.party[0]
	archer.charge_duration = 100.0
	archer._handle_charging(0.1)
	_check(archer.velocity.x > 0.0, "An archer should retreat from a nearby target while charging")
	var fired: Array[Node3D] = []
	archer.ranged_attack.connect(func(_enemy, target): fired.append(target))
	archer._execute_attack()
	_check(fired.size() == 1 and fired[0] == game.party[0], "A ranged attack should signal its visual target")
	brute.free()
	archer.free()
	goblin.free()
	var previous := ""
	for stage in range(4, 10):
		game.current_stage = stage
		game._spawn_enemies()
		var roles: Array[String] = []
		for enemy in game.enemies:
			roles.append(enemy.stats.character_name.get_slice(" (", 0))
			_check(absf(enemy.position.x) < 10.0 and absf(enemy.position.z) < 10.0, "Enemy positions must remain inside the arena")
		var template := "%s:%s" % [roles, stage % 2]
		_check(template != previous and game.enemies.size() >= 2 and game.enemies.size() <= 4, "Consecutive arenas should vary within the enemy cap")
		previous = template
		if stage % 2 == 0:
			_check(game.enemies[0].position.distance_to(game.enemies[1].position) <= SpellBook.AREA_RADIUS, "Clustered formations should allow area hits")
	game.queue_free()
