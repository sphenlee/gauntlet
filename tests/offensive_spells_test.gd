extends SceneTree

const FAMILIES := [
	{"school": &"green_mage", "element": &"earth", "ids": [&"terra", &"terris", &"terara", &"terrom"]},
	{"school": &"green_mage", "element": &"water", "ids": [&"aqua", &"aquis", &"aquara", &"aquom"]},
	{"school": &"blue_mage", "element": &"air", "ids": [&"gale", &"galis", &"galara", &"galom"]},
	{"school": &"blue_mage", "element": &"ice", "ids": [&"frost", &"frostis", &"frostara", &"frostom"]},
	{"school": &"red_mage", "element": &"lightning", "ids": [&"bolt", &"boltis", &"boltara", &"boltom"]},
	{"school": &"red_mage", "element": &"fire", "ids": [&"pyre", &"pyris", &"pyrara", &"pyrom"]},
	{"school": &"red_mage", "element": &"", "ids": [&"astra", &"astris", &"astrara", &"astrom"]},
]

var failures := 0
var game: GameManager
var selected: Enemy
var nearby: Enemy
var far: Enemy
var visual_targets: Array[Node3D] = []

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
	for member in game.party:
		member.set_physics_process(false)
		member.stats.level = 20
		member.stats.max_mp = 100
		member.position = Vector3.ZERO
	selected = game.enemies[0]
	nearby = game._create_enemy(0)
	far = game._create_enemy(0)
	for enemy in [selected, nearby, far]:
		if enemy != selected:
			game.add_child(enemy)
			enemy.add_to_group("enemies")
			game.enemies.append(enemy)
		enemy.set_physics_process(false)
		enemy.stats.max_hp = 10000
		enemy.stats.defense = 0
	selected.position = Vector3(3, 0, 0)
	nearby.position = Vector3(8, 0, 0)
	far.position = Vector3(8.1, 0, 0)
	game.party[0].stats.select_job(1, &"green_mage")
	game.party[1].stats.select_job(1, &"blue_mage")
	game.party[2].stats.select_job(1, &"red_mage")
	for member in game.party:
		member.spell_cast.connect(func(_caster, _id, target): visual_targets.append(target))
	_test_families()
	await _test_large_menus()
	paused = false
	game.queue_free()
	if failures == 0:
		print("Offensive spell tests passed")
		quit(0)
	else:
		push_error("%d offensive spell test(s) failed" % failures)
		quit(1)

func _test_families() -> void:
	var casters := {&"green_mage": game.party[0], &"blue_mage": game.party[1], &"red_mage": game.party[2]}
	var costs := [6, 12, 24, 44]
	var charges := [1.25, 2.0, 3.0, 4.0]
	for family in FAMILIES:
		var caster: PlayerCharacter = casters[family["school"]]
		for index in range(4):
			var id: StringName = family["ids"][index]
			var spell := SpellBook.definition(id)
			_check(not spell.is_empty(), "Missing spell %s" % id)
			if spell.is_empty():
				continue
			_check(spell["school"] == family["school"] and spell["element"] == family["element"], "%s has incorrect school or element" % id)
			_check(spell["level"] == index + 1 and spell["mp_cost"] == costs[index] and spell["charge_time"] == charges[index], "%s has incorrect level, MP or charge" % id)
			_check(spell["target"] == (&"enemy" if index % 2 == 0 else &"all_enemies") and spell["power"] == (1.0 if index < 2 else 1.75), "%s has incorrect target or power" % id)
			caster.stats.learned_skill_ids.clear()
			var node_id := StringName("1_%s_spell_%s" % [family["school"], id])
			var node := caster.stats._skill_node(node_id)
			_check(not node.is_empty() and node["spell_id"] == id and node["cost"] == [2, 4, 4, 8][index], "%s must match its skill-grid node" % id)
			caster.stats.learned_skill_ids.append(node_id)
			_check(SpellBook.is_learned(caster.stats, id), "%s should unlock independently from its grid node" % id)
			for target in [selected, nearby, far]:
				target.stats.current_hp = target.stats.max_hp
			caster.stats.current_mp = 100
			caster.start_charge("magic:" + String(id), selected, spell["charge_time"])
			visual_targets.clear()
			seed(125)
			var variance := randf_range(0.9, 1.1)
			var expected := int(floor((2.0 * caster.stats.get_magic_power() + 1.5 * caster.stats.level) * spell["power"] * variance))
			seed(125)
			caster._execute_action()
			_check(selected.stats.current_hp == 10000 and nearby.stats.current_hp == 10000, "%s must not damage targets before impact" % id)
			_resolve_projectiles()
			_check(selected.stats.current_hp == 10000 - expected, "%s damage must use its tier power" % id)
			var is_area: bool = index % 2 == 1
			_check((nearby.stats.current_hp < 10000) == is_area and far.stats.current_hp == 10000, "%s must use the five-unit area boundary" % id)
			_check(caster.stats.current_mp == 100 - costs[index], "%s must charge MP once" % id)
			_check(visual_targets.size() == (2 if is_area else 1) and selected in visual_targets, "%s should render an effect for every target" % id)
	_check(SpellBook.SPELLS.filter(func(spell): return spell["effect"] == &"damage").size() == 30, "All 28 standard offensive spells plus Lux and Umbra should be present")
	_test_affinities(casters)

func _test_affinities(casters: Dictionary) -> void:
	for family in FAMILIES:
		var caster: PlayerCharacter = casters[family["school"]]
		var id: StringName = family["ids"][0]
		caster.stats.learned_skill_ids.append(StringName("1_%s_spell_%s" % [family["school"], id]))
		var affinities: Dictionary[StringName, int] = {}
		for element in [&"earth", &"water", &"air", &"ice", &"lightning", &"fire"]:
			affinities[element] = CombatDamage.Affinity.IMMUNE
		selected.affinities = affinities
		selected.stats.current_hp = 10000
		caster.stats.current_mp = 100
		var spell := SpellBook.definition(id)
		caster.start_charge("magic:" + String(id), selected, spell["charge_time"])
		caster._execute_action()
		_resolve_projectiles()
		if family["element"] == &"":
			_check(selected.stats.current_hp < 10000 and caster.stats.current_mp == 94, "Astra must bypass elemental immunities")
		else:
			_check(selected.stats.current_hp == 10000 and caster.stats.current_mp == 94, "%s must respect its element's immunity" % id)
	var neutral: Dictionary[StringName, int] = {}
	selected.affinities = neutral

func _resolve_projectiles() -> void:
	for child in game.get_children():
		if child is FireProjectile and not child.is_queued_for_deletion():
			child._process(2.9)

func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	game._input(event)

func _test_large_menus() -> void:
	var caster := game.party[2]
	for node in SkillGrid.job_nodes(&"red_mage", 1):
		if node["effect"] == SkillGrid.Effect.SPELL and node["id"] not in caster.stats.learned_skill_ids:
			caster.stats.learned_skill_ids.append(node["id"])
	game._switch_leader(2)
	_press(&"action_confirm")
	_press(&"menu_down")
	_press(&"action_confirm")
	_press(&"action_confirm")
	_check(game.command_menu.submenu_items.size() == 12, "Red Mage command menu should contain all 12 spells")
	_press(&"menu_up")
	await process_frame
	await process_frame
	var last := game.command_menu.list.get_child(11) as Label
	_check(last.visible and last.get_global_rect().position.y >= 0.0 and last.get_global_rect().end.y <= 720.0, "The selected command spell should remain on screen after wrapping")
	_check(not game.command_menu.list.get_child(0).visible, "Long command spell lists should scroll")
	_press(&"action_confirm")
	_check(game.game_state == GameManager.GameState.TARGET_SELECT and game.pending_item_id == "magic:astrom", "Manual selection should select the displayed final spell")
	_press(&"action_confirm")
	_check(caster.charge_action == "magic:astrom", "The selected area spell should start charging")
	caster.cancel_charge()
	var editor := game.tactics_editor
	for index in range(1, 4):
		caster.stats.learned_skill_ids.append(StringName("tactic_%d" % index))
	editor.character_index = 2
	editor.open_editor()
	editor.cursor_col = TacticsEditor.Column.ACTION
	var event := InputEventAction.new()
	event.action = &"action_confirm"
	event.pressed = true
	editor.handle_input(event)
	event.action = &"menu_right"
	editor.handle_input(event)
	event.action = &"menu_up"
	editor.handle_input(event)
	await process_frame
	await process_frame
	last = editor.picker_list.get_child(editor.picker_index) as Label
	_check(last.visible and last.get_global_rect().position.y >= 0.0 and last.get_global_rect().end.y <= 720.0, "The selected tactic should remain on screen in long lists")
	event.action = &"action_confirm"
	editor.handle_input(event)
	_check(caster.tactics[0].spell_id == &"astrom", "Tactics should configure the displayed final spell")
	editor.visible = false
	caster.tactics[0].enabled = true
	caster.tactics[0].condition = Tactic.Condition.ENEMY_CLOSEST
	var result := TacticsEngine.evaluate(caster, caster.tactics, game.party, game.enemies, caster, game.items)
	_check(result.get("action") == "magic:astrom" and result.get("charge_time") == 4.0, "Tactics should use the selected area's shared charge time")
	_check(caster.stats.select_job(2, &"green_mage") == CharacterStats.JobResult.OK, "A second magic school should be selectable")
	caster.stats.learned_skill_ids.append(&"2_green_mage_spell_terrom")
	_check(SpellBook.is_learned(caster.stats, &"terrom"), "High-tier secondary-job spells should not require earlier levels")
	var saved := game.saves.capture(1, 2, game.party, game.items)
	var loaded := game.saves.validate(saved)
	_check(loaded["ok"], "New spell tactics and secondary-job nodes should be saveable")
	if loaded["ok"]:
		var restored: Dictionary = loaded["characters"][2]
		_check(restored["tactics"][0].spell_id == &"astrom" and SpellBook.is_learned(restored["stats"], &"terrom"), "New spell tactics and secondary unlocks should survive save/load")
