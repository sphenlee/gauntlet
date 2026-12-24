extends SceneTree

const GameScript = preload("res://scripts/main.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = GameScript.new()
	for entry in [[1, 15], [2, 23], [10, 51], [100, 99], [1000, 149]]:
		_check(game._arena_clear_exp(entry[0]) == entry[1], "Arena clear EXP must follow the logarithmic curve at stage %d" % entry[0])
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
	_check(later_stage_enemy.stats.character_name == "Skeleton Minion (Stage 5)", "Enemy name should identify its arena stage")
	later_stage_enemy.free()
	game.free()
	_test_enemy_speeds()
	_test_encounters()
	await _test_enemy_death_animation()
	await _test_boss_encounters()
	_test_game_over_restart()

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

func _test_enemy_speeds() -> void:
	var game := GameManager.new()
	var initial_speeds: Array[float] = []
	var previous_speeds := [3.96, 2.31, 3.3, 3.3]
	for index in range(4):
		var enemy := game._create_enemy(index)
		initial_speeds.append(enemy.move_speed)
		_check(enemy.move_speed >= previous_speeds[index] * 0.7 and enemy.move_speed <= previous_speeds[index] * 0.8, "Each species should move about 25% slower than before")
		enemy.free()
	_check(initial_speeds[0] > initial_speeds[2] and initial_speeds[2] > initial_speeds[3] and initial_speeds[3] > initial_speeds[1], "All species should have distinct speeds: Skeleton Minion, Rogue, Mage, Warrior")
	for stage in [5, 100]:
		game.current_stage = stage
		for index in range(4):
			var enemy := game._create_enemy(index)
			_check(is_equal_approx(enemy.move_speed, initial_speeds[index]), "Species movement speeds should stay fixed at every stage")
			enemy.free()
	game.free()

func _test_encounters() -> void:
	var game := GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	var warrior := game._create_enemy(1)
	var rogue := game._create_enemy(2)
	var minion := game._create_enemy(0)
	_check(warrior.stats.max_hp > minion.stats.max_hp and warrior.move_speed < rogue.move_speed, "Skeleton warriors should be durable and slow")
	_check(rogue.keep_distance and rogue.attack_range > 2.0, "Skeleton rogues should fight at range")
	for enemy in [warrior, rogue, minion]:
		game.add_child(enemy)
		enemy.set_physics_process(false)
	_check_enemy_weapon_and_attack(warrior, "Skeleton_Axe", &"1H_Melee_Attack_Chop")
	_check_enemy_weapon_and_attack(rogue, "Skeleton_Crossbow", &"1H_Ranged_Shoot")
	_check_enemy_weapon_and_attack(minion, "Skeleton_Blade", &"1H_Melee_Attack_Slice_Horizontal")
	rogue.position = Vector3(2, 0, 0)
	game.party[0].position = Vector3.ZERO
	rogue.charge_target = game.party[0]
	rogue.charge_duration = 100.0
	rogue._handle_charging(0.1)
	_check(is_equal_approx(rogue.velocity.x, rogue.move_speed), "A skeleton rogue should retreat at its species speed while charging")
	var fired: Array[Node3D] = []
	rogue.ranged_attack.connect(func(_enemy, target): fired.append(target))
	rogue._execute_attack()
	_check(fired.size() == 1 and fired[0] == game.party[0], "A ranged attack should signal its visual target")
	warrior.free()
	rogue.free()
	minion.free()
	var mage := game._create_enemy(3)
	game.add_child(mage)
	mage.set_physics_process(false)
	_check(mage.keep_distance and mage.attack_range > 2.0, "Skeleton mages should cast from range")
	_check_enemy_weapon_and_attack(mage, "Skeleton_Staff", &"Spellcast_Shoot")
	mage.free()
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

func _check_enemy_weapon_and_attack(enemy: Enemy, weapon_name: String, animation: StringName) -> void:
	var weapon := enemy.get_node_or_null("Model/Rig/Skeleton3D/WeaponAttachment/Weapon")
	_check(weapon != null and weapon.find_child(weapon_name, true, false) != null, "%s should display its %s" % [enemy.stats.character_name, weapon_name])
	enemy._execute_attack()
	_check(enemy.animation_player != null and enemy.animation_player.current_animation == animation, "%s should play its attack animation" % enemy.stats.character_name)
	if enemy.animation_player and enemy.animation_player.has_animation(animation):
		_check(is_equal_approx(enemy.acting_duration, enemy.animation_player.get_animation(animation).length), "The attack pose should last for the animation duration")

func _test_enemy_death_animation() -> void:
	var game := GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	var enemy := game._create_enemy(0)
	game.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.take_hit(100000)
	_check(enemy.state == Enemy.State.DEAD, "A defeated enemy should enter the dead state")
	_check(not enemy.hp_bar.visible, "A defeated enemy should hide its HP bar immediately")
	_check(enemy.animation_player != null, "A skeleton enemy should have an animation player")
	if enemy.animation_player:
		_check(enemy.animation_player.current_animation == &"Death_C_Skeletons", "A defeated skeleton should select its skeleton death animation")
		_check(enemy.animation_player.is_playing(), "A defeated skeleton death animation should be playing")
		await enemy.animation_player.animation_finished
		if is_instance_valid(enemy):
			var model_mesh := enemy.get_node("Model/Rig/Skeleton3D/Skeleton_Minion_Body") as MeshInstance3D
			var fade_material := model_mesh.get_active_material(0) as StandardMaterial3D
			_check(fade_material != null, "Death fade should give model meshes unique fade materials")
			await create_timer(0.2).timeout
			if is_instance_valid(enemy) and fade_material:
				_check(fade_material.albedo_color.a < 1.0 and fade_material.albedo_color.a > 0.0, "The model should fade gradually after the death animation")
			await create_timer(Enemy.DEATH_FADE_DURATION + 0.1).timeout
			_check(not is_instance_valid(enemy), "A defeated enemy should be removed after the fade completes")
	game.free()

func _test_boss_encounters() -> void:
	var game := GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	game.current_stage = 10
	for index in range(4):
		var regular := game._create_enemy(index)
		var boss := game._create_enemy(index, true)
		_check(boss.is_boss and boss.stats.character_name == "Boss " + regular.stats.character_name, "Boss should be identified as the underlying species")
		_check(boss.stats.max_hp == regular.stats.max_hp * 2 and boss.stats.current_hp == boss.stats.max_hp, "Boss HP should be doubled and full")
		_check(boss.stats.get_attack_power() == ceili(regular.stats.get_attack_power() * 1.5) and boss.stats.defense == ceili(regular.stats.defense * 1.5), "Boss attack and defense should be 50% higher")
		_check(boss.move_speed == regular.move_speed and boss.attack_range == regular.attack_range and boss.keep_distance == regular.keep_distance, "Boss should retain its species behavior")
		regular.free()
		boss.free()

	var counts := {}
	var species := {}
	var seed_with_companion := -1
	for iteration in range(40):
		seed(iteration)
		game._spawn_enemies()
		if game.enemies.size() > 1:
			seed_with_companion = iteration
		var bosses := 0
		for enemy in game.enemies:
			if enemy.is_boss:
				bosses += 1
				species[enemy.stats.character_name] = true
		_check(bosses == 1 and game.enemies.size() >= 1 and game.enemies.size() <= 3, "Boss stage must spawn exactly one boss and up to two regular enemies")
		counts[game.enemies.size() - 1] = true
	_check(counts.size() == 3 and species.size() == 4, "Boss encounters should allow all regular enemy counts and species")

	if seed_with_companion >= 0:
		seed(seed_with_companion)
		game._spawn_enemies()
		game.arena.reset_portal()
		game.enemies[0].take_hit(100000)
		_check(not game.arena.portal_active, "Defeating the boss alone must not open the portal while other enemies live")
		for enemy in game.enemies.slice(1):
			enemy.take_hit(100000)
		await process_frame
		_check(game.arena.portal_active, "Defeating every boss-stage enemy should open the portal")
	game.current_stage = 20
	game._spawn_enemies()
	_check(game.enemies[0].is_boss and game.enemies.size() <= 3, "Every tenth stage should spawn a boss encounter")
	game.current_stage = 11
	game._spawn_enemies()
	for enemy in game.enemies:
		_check(not enemy.is_boss, "Ordinary stages must not spawn bosses")
	game.queue_free()

func _test_game_over_restart() -> void:
	var game := GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	for pair in [[1, 1], [9, 1], [10, 1], [11, 11], [15, 11], [20, 11], [21, 21], [35, 31]]:
		game.current_stage = pair[0]
		game.party[0].stats.skill_points = 123
		game.party[0].stats.current_hp = 0
		game.party[0].stats.current_mp = 0
		game.party[0].state = PlayerCharacter.State.DEAD
		game.items["potion"]["count"] = 0
		game._finish_game_over()
		_check(game.current_stage == pair[1] and game.stage_label.text == "Stage %d" % pair[1], "Game over should return to the stage after the last passed boss")
		_check(game.party[0].stats.current_hp == game.party[0].stats.max_hp and game.party[0].stats.current_mp == game.party[0].stats.max_mp and game.party[0].state == PlayerCharacter.State.IDLE, "Game over should restore the party")
		_check(game.party[0].stats.skill_points == 123 and game.items["potion"]["count"] == game.items["potion"]["max"], "Game over should retain progression and replenish items")
		_check(not game.arena.portal_active and game.enemies.size() > 0, "Restart should begin a fresh encounter")
	game.current_stage = 15
	for member in game.party:
		member.take_hit(100000)
	_check(game.is_game_over and game.game_over_label.visible, "Defeating the entire party should start game over")
	game._process(game.game_over_delay)
	_check(not game.is_game_over and game.current_stage == 11 and not game.game_over_label.visible, "Game-over countdown should restart at the post-boss stage")
	game.queue_free()
