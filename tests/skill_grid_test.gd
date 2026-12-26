extends SceneTree

var failures := 0

func _initialize() -> void:
	_test_core_layout()
	_test_job_definitions()
	_test_learning()
	_test_effects_and_party_bonuses()
	_test_level_progression()
	_test_job_selection()
	_test_job_skill_effects()
	if failures == 0:
		print("Skill grid tests passed")
		quit(0)
	else:
		push_error("%d skill grid test(s) failed" % failures)
		quit(1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _test_core_layout() -> void:
	var nodes := SkillGrid.core_nodes()
	var positions: Array[Vector2i] = []
	var ids: Array[StringName] = []
	var first_ring := 0
	var second_ring := 0
	var stat_nodes := 0
	var tactic_nodes := 0
	var item_nodes := 0
	var magic_nodes := 0
	for node in nodes:
		var position: Vector2i = node["position"]
		var id: StringName = node["id"]
		var ring := maxi(maxi(absi(position.x), absi(position.y)), absi(position.x + position.y))
		_check(id not in ids, "Duplicate skill ID: %s" % id)
		_check(position not in positions, "Duplicate skill position: %s" % position)
		ids.append(id)
		positions.append(position)
		if ring == 1:
			first_ring += 1
			_check(SkillGrid.is_adjacent(SkillGrid.PORTRAIT_POSITION, position), "First ring must be adjacent to portrait")
		elif ring == 2:
			second_ring += 1
			var has_inner_neighbor := false
			for inner in nodes:
				if SkillGrid.is_adjacent(SkillGrid.PORTRAIT_POSITION, inner["position"]) and SkillGrid.is_adjacent(inner["position"], position):
					has_inner_neighbor = true
			_check(has_inner_neighbor, "Second-ring node needs an inner neighbor: %s" % id)
		match node["effect"]:
			SkillGrid.Effect.TACTIC_SLOT: tactic_nodes += 1
			SkillGrid.Effect.ITEM_CAPACITY: item_nodes += 1
			SkillGrid.Effect.MAGIC:
				stat_nodes += 1
				magic_nodes += 1
				_check(node["amount"] == 2 and node["cost"] == 2, "Core MAG upgrades should match STR")
			_: stat_nodes += 1
	_check(nodes.size() == 18 and first_ring == 6 and second_ring == 12, "Core must contain two complete hex rings")
	_check(stat_nodes == 12 and tactic_nodes == 3 and item_nodes == 3, "Incorrect core node composition")
	_check(magic_nodes == 2, "Core must contain two MAG upgrades")
	_check(SkillGrid.is_adjacent(Vector2i.ZERO, SkillGrid.core_node(&"potion_capacity")["position"]), "Potion capacity must be immediately available")
	for id in [&"hi_potion_capacity", &"revive_capacity"]:
		_check(not SkillGrid.is_adjacent(Vector2i.ZERO, SkillGrid.core_node(id)["position"]), "Other item capacities must be in the second ring")
	nodes[0]["cost"] = 99
	_check(SkillGrid.core_node(&"hp_1")["cost"] == 2, "Definitions must not be changed by callers")

func _test_job_definitions() -> void:
	var spell_counts := {&"green_mage": 13, &"blue_mage": 10, &"red_mage": 12}
	for job in SkillGrid.JOBS:
		var job_id: StringName = job["id"]
		var both_positions: Array[Vector2i] = []
		for slot in [1, 2]:
			var nodes := SkillGrid.job_nodes(job_id, slot)
			var ids: Array[StringName] = []
			var positions: Array[Vector2i] = []
			var reached: Array[Vector2i] = []
			var slots := 0
			var spells := 0
			var counts := {}
			for node_index in range(nodes.size()):
				var node: Dictionary = nodes[node_index]
				var position: Vector2i = node["position"]
				var id: StringName = node["id"]
				_check(id not in ids, "Job node IDs must be unique")
				_check(position not in positions and position not in both_positions, "Job positions must be unique across halves")
				ids.append(id)
				positions.append(position)
				both_positions.append(position)
				counts[node["effect"]] = counts.get(node["effect"], 0) + 1
				var ring := maxi(maxi(absi(position.x), absi(position.y)), absi(position.x + position.y))
				_check(ring >= 3 and ring <= 5, "Job nodes must be in rings 3 to 5")
				if node["effect"] == SkillGrid.Effect.INFUSION_SLOT:
					slots += 1
					_check(ring == 5, "Infusion slots must be on the outer ring")
				elif node["effect"] != SkillGrid.Effect.TECHNIQUE_PLACEHOLDER:
					for core in SkillGrid.CORE_NODES:
						if SkillGrid.is_adjacent(core["position"], position):
							reached.append(position)
							break
				if node["effect"] == SkillGrid.Effect.SPELL:
					spells += 1
					var spell := SpellBook.definition(node["spell_id"])
					_check(not spell.is_empty(), "Spell node must have a definition: %s" % node["spell_id"])
					if spell.has("level"):
						var level: int = spell["level"]
						var expected_ring := 3 if level == 1 else (5 if level == 4 else 4)
						_check(ring == expected_ring, "Tier %d spell %s must be on ring %d" % [level, node["spell_id"], expected_ring])
			_check(nodes.size() == 36 and slots == 3, "Each job half must have 36 nodes and 3 infusion slots")
			_check(spells == spell_counts.get(job_id, 0), "Job spell counts must match the provisional design")
			_check(counts.get(SkillGrid.Effect.TACTIC_SLOT, 0) == 1, "Each job needs one tactic node")
			if job_id in spell_counts:
				_check(counts.get(SkillGrid.Effect.MAGIC, 0) == 4, "Each mage needs four flat MAG nodes")
				_check(counts.get(SkillGrid.Effect.MAGIC_STRENGTH, 0) == {&"green_mage": 3, &"blue_mage": 6, &"red_mage": 4}[job_id], "Mage percentage bonus count must match the balance")
				_check_spell_groups(job_id, slot, nodes)
			else:
				_check(counts.get(SkillGrid.Effect.STRENGTH, 0) == 4 and counts.get(SkillGrid.Effect.WEAPON_POWER, 0) == 4, "Weapon jobs need four STR and four POW nodes")
				_check(counts.get(SkillGrid.Effect.TECHNIQUE, 0) == 2 and counts.get(SkillGrid.Effect.TECHNIQUE_PLACEHOLDER, 0) == 8, "Weapon jobs need two techniques and eight placeholders")
			for node in nodes:
				if node["effect"] == SkillGrid.Effect.MAGIC:
					_check(node["amount"] == 2 and node["cost"] == 2, "Flat MAG nodes must match STR upgrades")
			var all_nodes := SkillGrid.core_nodes()
			all_nodes.append_array(nodes)
			var bonus_effects := [SkillGrid.Effect.MAX_HP, SkillGrid.Effect.MAX_MP, SkillGrid.Effect.STRENGTH, SkillGrid.Effect.MAGIC, SkillGrid.Effect.DEFENSE, SkillGrid.Effect.AGILITY, SkillGrid.Effect.LUCK, SkillGrid.Effect.WEAPON_POWER, SkillGrid.Effect.MAGIC_STRENGTH]
			for i in range(all_nodes.size()):
				for j in range(i + 1, all_nodes.size()):
					if all_nodes[i]["effect"] in bonus_effects and all_nodes[i]["effect"] == all_nodes[j]["effect"]:
						_check(not SkillGrid.is_adjacent(all_nodes[i]["position"], all_nodes[j]["position"]), "Identical bonuses should not touch in %s slot %d" % [job_id, slot])
			var changed := true
			while changed:
				changed = false
				for node in nodes:
					var position: Vector2i = node["position"]
					if node["effect"] in [SkillGrid.Effect.INFUSION_SLOT, SkillGrid.Effect.TECHNIQUE_PLACEHOLDER] or position in reached:
						continue
					for previous in reached:
						if SkillGrid.is_adjacent(previous, position):
							reached.append(position)
							changed = true
							break
			_check(reached.size() == 33 - counts.get(SkillGrid.Effect.TECHNIQUE_PLACEHOLDER, 0), "All usable non-slot nodes must be reachable without blocked nodes")
			for node in nodes:
				if node["effect"] == SkillGrid.Effect.INFUSION_SLOT:
					var accessible := false
					for position in reached:
						if SkillGrid.is_adjacent(position, node["position"]):
							accessible = true
					_check(accessible, "Infusion slots must be reachable without other blocked nodes")

func _check_spell_groups(job_id: StringName, slot: int, nodes: Array[Dictionary]) -> void:
	var spell_list: Array = SkillGrid.SPELLS[job_id]
	var totals := [0.0, 0.0, 0.0]
	var counts := [0, 0, 0]
	for node in nodes:
		if node["effect"] != SkillGrid.Effect.SPELL:
			continue
		for i in range(spell_list.size()):
			if spell_list[i][0] != node["spell_id"]:
				continue
			var group := mini(i / 4, 2)
			var position: Vector2i = node["position"] if slot == 1 else -node["position"]
			totals[group] += atan2(position.y * 1.5, -(2.0 * position.x + position.y) * sqrt(3.0) / 2.0)
			counts[group] += 1
	for group in range(3):
		totals[group] /= counts[group]
	_check(totals[1] - totals[0] > 0.25 and totals[2] - totals[1] > 0.25, "Spell families must occupy distinct directions")

func _test_learning() -> void:
	var stats := CharacterStats.new()
	var other := CharacterStats.new()
	_check(stats.skill_points == 5, "Characters must start with 5 SP")
	_check(stats.skill_status(&"missing") == CharacterStats.SkillResult.UNKNOWN_NODE, "Unknown nodes must be rejected")
	_check(stats.learn_skill(&"hp_2") == CharacterStats.SkillResult.NOT_ADJACENT, "Second ring must require adjacency")
	_check(stats.learn_skill(&"hp_1") == CharacterStats.SkillResult.OK, "First-ring node should be learnable")
	_check(stats.max_hp == 110 and stats.current_hp == 100 and stats.skill_points == 3, "HP purchase should increase maximum without healing")
	_check(stats.learn_skill(&"hp_1") == CharacterStats.SkillResult.ALREADY_LEARNED, "Cannot purchase a node twice")
	_check(stats.learn_skill(&"revive_capacity") == CharacterStats.SkillResult.OK, "Adjacent node should accept an exact SP balance")
	_check(stats.skill_points == 0 and stats.item_capacity_bonus(&"revive") == 1, "Exact-cost purchase should deduct SP and apply its effect")
	_check(stats.learn_skill(&"mp_1") == CharacterStats.SkillResult.INSUFFICIENT_SP, "Unaffordable node must be rejected")
	_check(stats.learned_skill_ids.size() == 2 and other.learned_skill_ids.is_empty(), "Skills must be per character")
	_check(other.max_hp == 100 and other.skill_points == 5, "One character's purchases must not affect another")

func _test_effects_and_party_bonuses() -> void:
	var party: Array[CharacterStats] = [CharacterStats.new(), CharacterStats.new(), CharacterStats.new()]
	for stats in party:
		stats.skill_points = 100
		for node in SkillGrid.core_nodes():
			_check(stats.learn_skill(node["id"]) == CharacterStats.SkillResult.OK, "Core node should be learnable: %s" % node["id"])
		_check(stats.max_hp == 120 and stats.current_hp == 100, "HP upgrades should apply once each")
		_check(stats.max_mp == 60 and stats.current_mp == 50, "MP upgrades should apply once each")
		_check(stats.strength == 14 and stats.magic == 14 and stats.defense == 9 and stats.agility == 10 and stats.luck == 7, "Stat bonuses should match the core")
		_check(stats.tactic_slot_count() == 8, "Three core upgrades should grant eight tactics slots")
	for item_id in [&"potion", &"hi_potion", &"revive"]:
		var total := 0
		for stats in party:
			total += stats.item_capacity_bonus(item_id)
		_check(total == 3, "Each character should contribute one party capacity bonus for %s" % item_id)
	_check(party[0].learn_skill(&"potion_capacity") == CharacterStats.SkillResult.ALREADY_LEARNED, "Capacity cannot be applied twice")
	_check(party[0].item_capacity_bonus(&"potion") == 1, "Repeated purchase must not increase capacity")

func _test_level_progression() -> void:
	var stats := CharacterStats.new()
	stats.current_hp = 1
	stats.current_mp = 1
	var experience := int(50.0 * pow(1.0, 1.5)) + int(50.0 * pow(2.0, 1.5)) + int(50.0 * pow(3.0, 1.5)) + 17
	_check(stats.gain_exp(experience), "Large EXP award should report a level-up")
	_check(stats.level == 4 and stats.experience == 17 and stats.skill_points == 11, "Every gained level should award 2 SP and preserve remaining EXP")
	_check(stats.max_hp == 130 and stats.current_hp == 130 and stats.max_mp == 59 and stats.current_mp == 1, "Every gained level should apply growth and restore HP without refilling MP")
	_check(stats.strength == 16 and stats.magic == 16 and stats.defense == 11 and stats.agility == 11 and stats.luck == 8, "Each gained level should apply stat growth")
	_check(not stats.gain_exp(1) and stats.skill_points == 11, "EXP below the next threshold must not award SP")

func _test_job_selection() -> void:
	var stats := CharacterStats.new()
	_check(stats.select_job(1, &"unknown") == CharacterStats.JobResult.UNKNOWN_JOB, "Unknown jobs must be rejected")
	_check(stats.select_job(3, &"knight") == CharacterStats.JobResult.INVALID_SLOT, "Invalid job slots must be rejected")
	_check(stats.select_job(1, &"knight") == CharacterStats.JobResult.LEVEL_TOO_LOW, "Primary job requires level 5")
	stats.level = 20
	_check(stats.select_job(2, &"archer") == CharacterStats.JobResult.PRIMARY_REQUIRED, "Secondary job requires a primary job")
	stats.level = 5
	_check(stats.select_job(1, &"knight") == CharacterStats.JobResult.OK, "Primary job should be selectable at level 5")
	_check(stats.skill_points == 5 and stats.learned_skill_ids.is_empty(), "Job selection should be free and not activate grid nodes")
	_check(stats.select_job(1, &"archer") == CharacterStats.JobResult.SLOT_FILLED, "Job selections must be permanent")
	_check(stats.select_job(2, &"archer") == CharacterStats.JobResult.LEVEL_TOO_LOW, "Secondary job requires level 20")
	stats.level = 20
	_check(stats.select_job(2, &"knight") == CharacterStats.JobResult.DUPLICATE_JOB, "The same job cannot be selected twice")
	_check(stats.select_job(2, &"archer") == CharacterStats.JobResult.OK, "Different secondary job should be selectable at level 20")
	_check(stats.primary_job == &"knight" and stats.secondary_job == &"archer", "Selected jobs should be stored independently")
	for job in SkillGrid.JOBS:
		var mapped_stats := CharacterStats.new()
		mapped_stats.level = 5
		_check(mapped_stats.select_job(1, job["id"]) == CharacterStats.JobResult.OK, "Every job should be selectable as a primary job")
		_check(mapped_stats.weapon_name == job["weapon"] and mapped_stats.weapon_pow == job["pow"] and mapped_stats.weapon_range == job["range"], "Primary job should apply its complete weapon mapping")
		_check(mapped_stats.get_magic_power() == 10.0 + job["magic"], "Primary job should apply its MAG bonus")
		_check(job["magic"] == (5 if job["id"] in [&"green_mage", &"blue_mage", &"red_mage"] else 0), "Mage jobs should give more MAG than weapon jobs")

func _test_job_skill_effects() -> void:
	var stats := CharacterStats.new()
	stats.level = 20
	stats.skill_points = 10000
	_check(stats.skill_status(&"1_green_mage_spell_terra") == CharacterStats.SkillResult.UNKNOWN_NODE, "Unselected job nodes should remain hidden")
	_check(stats.select_job(1, &"green_mage") == CharacterStats.JobResult.OK, "Primary job should be selectable")
	_check(stats.weapon_name == "Rod" and stats.weapon_pow == 4 and stats.weapon_range == 2.5, "Primary job should replace the dagger with its mapped weapon")
	_check(stats.infusion_slot_count() == 2, "A job weapon should start with two infusion slots")
	_check(stats.skill_status(&"1_green_mage_spell_terra") == CharacterStats.SkillResult.NOT_ADJACENT, "Job selection must not create an active start in the outer grid")
	_check(stats.select_job(2, &"knight") == CharacterStats.JobResult.OK, "A different secondary job should be selectable")
	_check(stats.weapon_name == "Rod" and stats.weapon_pow == 4, "Secondary job must not replace the primary weapon")

	for node in SkillGrid.core_nodes():
		_check(stats.learn_skill(node["id"]) == CharacterStats.SkillResult.OK, "Core route should be learnable for outer-grid test")
	var expected_primary_nodes := SkillGrid.job_nodes(&"green_mage", 1)
	var expected_secondary_nodes := SkillGrid.job_nodes(&"knight", 2)
	var pending := expected_primary_nodes.duplicate(true)
	pending.append_array(expected_secondary_nodes)
	var made_progress := true
	while made_progress:
		made_progress = false
		for node in pending:
			if node["id"] in stats.learned_skill_ids:
				continue
			if stats.skill_status(node["id"]) == CharacterStats.SkillResult.OK:
				_check(stats.learn_skill(node["id"]) == CharacterStats.SkillResult.OK, "Reachable job node should be learnable")
				made_progress = true
	for node in expected_primary_nodes:
		_check(node["id"] in stats.learned_skill_ids, "All primary job nodes should be reachable")
	for node in expected_secondary_nodes:
		if node["effect"] == SkillGrid.Effect.INFUSION_SLOT:
			_check(not (node["id"] in stats.learned_skill_ids), "Slot nodes must be blocked once the weapon reaches its cap")
		elif node["effect"] == SkillGrid.Effect.TECHNIQUE_PLACEHOLDER:
			_check(stats.skill_status(node["id"]) == CharacterStats.SkillResult.NOT_IMPLEMENTED, "Placeholder techniques must not be learnable")
		else:
			_check(node["id"] in stats.learned_skill_ids, "All secondary non-slot nodes should remain reachable")
	_check(stats.infusion_slot_count() == 5, "Learned slot nodes should cap the primary weapon at five")
	_check(stats.magic == 22 and stats.magic_strength_bonus() == 6, "Flat MAG and magic strength should accumulate from learned nodes")
	_check(is_equal_approx(stats.get_magic_power(), 28.62), "Flat MAG must be included before the percentage multiplier")
	stats.weapon_pow = 100
	_check(stats.get_weapon_power() == 108, "Secondary weapon-power nodes should improve primary weapon POW")
	_check(stats.tactic_slot_count() == 10, "Both jobs should provide the final two tactics slots")
	_check(stats.skill_points < 10000, "Learning job skills should spend their configured SP costs")
	var blocked_slot: Dictionary = {}
	for node in expected_secondary_nodes:
		if node["effect"] == SkillGrid.Effect.INFUSION_SLOT:
			blocked_slot = node
			break
	var remaining_sp := stats.skill_points
	_check(stats.learn_skill(blocked_slot["id"]) == CharacterStats.SkillResult.INFUSION_SLOTS_FULL, "Slot purchase at the cap should be rejected explicitly")
	_check(stats.skill_points == remaining_sp, "Blocked slot purchase must not spend SP")
	var dual_mage := CharacterStats.new()
	dual_mage.level = 20
	dual_mage.select_job(1, &"green_mage")
	dual_mage.select_job(2, &"red_mage")
	dual_mage.learned_skill_ids.assign([&"1_green_mage_magic_1", &"2_red_mage_magic_1"])
	_check(dual_mage.magic_strength_bonus() == 4 and is_equal_approx(dual_mage.get_magic_power(), 20.8), "Both jobs' MAG and magic nodes should stack")
