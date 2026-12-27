extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _expected_drop(roll: int) -> StringName:
	if roll <= 48:
		return InfusionInventory.IDS[floori((roll - 1) / 12.0)]
	if roll <= 96:
		return InfusionInventory.IDS[4 + floori((roll - 49) / 8.0)]
	return InfusionInventory.IDS[10 + floori((roll - 97) / 2.0)]

func _test_drop_rates() -> void:
	var inventory := InfusionInventory.new()
	var rng := RandomNumberGenerator.new()
	var expected_rng := RandomNumberGenerator.new()
	rng.seed = 73471
	expected_rng.seed = 73471
	var seen_rolls := {}
	var weighted_matches := true
	for index in range(10000):
		var roll := expected_rng.randi_range(1, 100)
		seen_rolls[roll] = true
		if inventory.roll_drop(rng) != _expected_drop(roll):
			weighted_matches = false
	_check(seen_rolls.size() == 100 and weighted_matches, "Every weighted roll must map to the specified infusion, including boundaries")

	rng.seed = 119
	expected_rng.seed = 119
	var normal_matches := true
	var drop_count := 0
	for index in range(5000):
		var should_drop := expected_rng.randf() < 0.20
		var expected_id := &""
		if should_drop:
			var roll := expected_rng.randi_range(1, 100)
			expected_id = _expected_drop(roll)
			drop_count += 1
		if inventory.enemy_drop(InfusionInventory.ENEMY_DROP_CHANCE, rng) != expected_id:
			normal_matches = false
	_check(normal_matches and drop_count > 0 and drop_count < 5000, "Normal enemies must roll at 20% and use the weighted table")
	var total := 0
	for id in InfusionInventory.IDS:
		total += inventory.get_count(id)
	_check(total == drop_count, "Only successful normal drops should add an infusion")

	rng.seed = 49
	expected_rng.seed = 49
	var boss_matches := true
	for index in range(100):
		var expected := inventory.roll_drop(expected_rng)
		if inventory.boss_reward(rng) != expected:
			boss_matches = false
	_check(boss_matches, "Boss rewards must be guaranteed and use the same weighted table")

func _test_fusion() -> void:
	var inventory := InfusionInventory.new()
	inventory.add(&"strength", 2)
	_check(not inventory.fuse(&"strength") and inventory.get_count(&"strength") == 2, "Insufficient fusion ingredients must remain untouched")
	_check(not inventory.fuse(&"unknown") and not inventory.fuse(&"strength_t3"), "Invalid and maximum-tier recipes must fail")
	inventory.add(&"strength", 7)
	for index in range(3):
		_check(inventory.fuse(&"strength"), "Three tier-one copies should fuse")
	_check(inventory.get_count(&"strength") == 0 and inventory.get_count(&"strength_t2") == 3, "Fusion should consume exactly three copies")
	_check(inventory.fuse(&"strength_t2") and inventory.get_count(&"strength_t3") == 1, "Three tier-two copies should create tier three")
	_check(not inventory.fuse(&"strength_t3") and inventory.get_count(&"strength_t3") == 1, "Tier three must remain unchanged")
	_check(not inventory.add(&"fire_t4") and not inventory.add(&"bad_t2"), "Unknown tiered identities must be rejected")

func _test_tier_effects() -> void:
	var stats := CharacterStats.new()
	stats.weapon_pow = 100
	stats.magic = 100
	stats.equipped_infusions = [&"strength", &"strength_t2", &"strength_t3"]
	_check(stats.get_weapon_power() == 160, "Strength tiers should stack additively")
	stats.equipped_infusions = [&"red", &"red_t2", &"red_t3"]
	_check(is_equal_approx(stats.get_magic_power(&"red"), 160.0) and is_equal_approx(stats.get_magic_power(&"blue"), 100.0), "Magic tiers should affect only their school")
	stats.equipped_infusions = [&"fire", &"fire_t2", &"fire_t3", &"ice_t2", &"ice_t2"]
	_check(stats.get_weapon_power() == 115 and stats.weapon_elements() == [&"fire", &"ice"], "Only the highest tier per element should apply, with different elements adding")
	stats.equipped_infusions = [&"light", &"light_t2", &"light_t3", &"dark_t2"]
	_check(SpellBook.is_learned(stats, &"lux") and SpellBook.is_learned(stats, &"umbra"), "Upgraded Light and Dark should grant their spells")
	_check(is_equal_approx(stats.infusion_spell_power_multiplier(SpellBook.definition(&"lux")), 1.2), "Lux should use only the highest Light tier")
	_check(is_equal_approx(stats.infusion_spell_power_multiplier(SpellBook.definition(&"umbra")), 1.1), "Umbra should use only the highest Dark tier")
	_check(is_equal_approx(stats.infusion_spell_power_multiplier(SpellBook.definition(&"pyre")), 1.0), "Arcane bonuses must not affect other spells")
	stats.equipped_infusions = [&"dark_t3"]
	_check(not SpellBook.is_learned(stats, &"lux") and SpellBook.is_learned(stats, &"umbra"), "An upgraded infusion should grant only its own spell")

func _test_spell_execution() -> void:
	var game := GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	var caster := game.party[0]
	caster.charge_target = game.enemies[0]
	caster.stats.equipped_infusions = [&"light"]
	seed(921)
	caster._execute_spell(SpellBook.definition(&"lux"))
	var base_power := 0.0
	for child in game.get_children():
		if child is FireProjectile:
			base_power = child.damage_power
			child.queue_free()
	caster.stats.equipped_infusions = [&"light_t3"]
	seed(921)
	caster._execute_spell(SpellBook.definition(&"lux"))
	var upgraded_power := 0.0
	for child in game.get_children():
		if child is FireProjectile and not child.is_queued_for_deletion():
			upgraded_power = child.damage_power
	_check(base_power > 0.0 and is_equal_approx(upgraded_power, base_power * 1.2), "Casting Lux must apply the tier-three bonus to the launched spell power")
	game.queue_free()

func _run() -> void:
	_test_drop_rates()
	_test_fusion()
	_test_tier_effects()
	_test_spell_execution()
	var inventory := InfusionInventory.new()
	_check(inventory.get_count(&"strength") == 0, "Starting infusion inventory must be empty")
	_check(inventory.add(&"strength", 2), "Strength copies should be added")
	_check(inventory.get_count(&"strength") == 2, "Strength count should increase")

	var stats := CharacterStats.new()
	stats.magic = 10
	stats.character_name = "Hero"
	stats.equipped_infusions = [&"strength", &"strength", &"fire", &"light"]
	stats.equipped_infusions.resize(4)
	_check(stats.get_weapon_power() == 6, "Two Strength copies should add 20% weapon POW")
	_check(stats.weapon_elements() == [&"fire"], "Distinct elemental infusions should be listed once")
	_check(stats.has_infusion(&"light") and SpellBook.is_learned(stats, &"lux"), "Light should grant Lux")
	_check(not SpellBook.is_learned(stats, &"umbra"), "Umbra should require Dark")

	stats.equipped_infusions = [&"red", &"red"]
	var red_magic := stats.get_magic_power(&"red")
	var base_magic := stats.get_magic_power(&"")
	_check(red_magic == base_magic * 1.2, "Duplicate Red copies should add 20% effective MAG")
	stats.primary_job = &"green_mage"
	stats.learned_skill_ids = [&"1_green_mage_spell_cure"]
	stats.equipped_infusions = [&"green"]
	_check(SpellBook.is_learned(stats, &"cure"), "Green Cure should remain learned")

	_check(SpellBook.definition(&"lux")["power"] == 3.0, "Lux should use ultimate power")
	_check(SpellBook.definition(&"umbra")["power"] == 2.25, "Umbra should use its defined power")

	print("Infusion tests: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
