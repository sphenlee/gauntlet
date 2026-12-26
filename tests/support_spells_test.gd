extends SceneTree

var failures := 0
var game: GameManager
var caster: PlayerCharacter
var ally: PlayerCharacter
var enemy: Enemy

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _cast(id: StringName, target: Node3D) -> void:
	caster.stats.current_mp = 100
	var spell := SpellBook.definition(id)
	caster.start_charge("magic:" + String(id), target, spell["charge_time"])
	caster._execute_action()

func _run() -> void:
	game = GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	caster = game.party[0]
	ally = game.party[1]
	enemy = game.enemies[0]
	for member in game.party:
		member.set_physics_process(false)
		member.position = Vector3.ZERO
	enemy.set_physics_process(false)
	enemy.position = Vector3(2, 0, 0)
	caster.stats.level = 20
	caster.stats.max_mp = 100
	caster.stats.select_job(1, &"green_mage")
	caster.stats.select_job(2, &"blue_mage")
	for id in [&"cure", &"curara", &"curom", &"shell", &"arise"]:
		caster.stats.learned_skill_ids.append(StringName("1_green_mage_spell_%s" % id))
	for id in [&"darkness", &"sleep"]:
		caster.stats.learned_skill_ids.append(StringName("2_blue_mage_spell_%s" % id))
	_test_manual_targeting()
	_test_healing()
	_test_shell()
	_test_enemy_statuses()
	_test_tactics_and_ui()
	_test_save()
	await _test_pause()
	_test_arena_reset()
	paused = false
	game.queue_free()
	if failures == 0:
		print("Support spell tests passed")
		quit(0)
	else:
		push_error("%d support spell test(s) failed" % failures)
		quit(1)

func _test_manual_targeting() -> void:
	caster.stats.current_mp = 100
	for entry in [[&"cure", 1, &"green_mage", 2], [&"curara", 1, &"green_mage", 4], [&"curom", 1, &"green_mage", 8], [&"shell", 1, &"green_mage", 3], [&"arise", 1, &"green_mage", 4], [&"darkness", 2, &"blue_mage", 3], [&"sleep", 2, &"blue_mage", 4]]:
		var node := caster.stats._skill_node(StringName("%d_%s_spell_%s" % [entry[1], entry[2], entry[0]]))
		_check(not node.is_empty() and node["cost"] == entry[3] and SpellBook.is_learned(caster.stats, entry[0]), "%s must match its job grid node" % entry[0])
	game._on_magic_school_selected("green_mage")
	_check(game.command_menu.submenu_items.any(func(item): return item["id"] == "cure" and not item["disabled"]), "Learned Cure must be offered in the manual menu")
	_check(Tactic.action_choices(caster.stats).any(func(choice): return choice["spell_id"] == &"sleep"), "Learned Sleep must be offered in tactics")
	game._on_magic_selected("cure")
	_check(game.game_state == GameManager.GameState.PARTY_TARGET_SELECT, "Cure must enter ally targeting")
	ally.stats.current_hp = 0
	ally.state = PlayerCharacter.State.DEAD
	_check(not game._manual_spell_target_valid(caster, SpellBook.definition(&"cure"), ally), "Manual Cure must reject KO allies")
	_check(game._manual_spell_target_valid(caster, SpellBook.definition(&"arise"), ally), "Manual Arise must accept KO allies")
	ally.stats.current_hp = ally.stats.max_hp
	ally.state = PlayerCharacter.State.IDLE
	game._on_magic_selected("darkness")
	_check(game.game_state == GameManager.GameState.TARGET_SELECT, "Darkness must enter enemy targeting")
	var event := InputEventAction.new()
	event.action = &"action_confirm"
	event.pressed = true
	game._input(event)
	_check(caster.charge_action == "magic:darkness" and caster.charge_target == enemy, "Manual Darkness must charge against the selected enemy")
	caster.cancel_charge()
	caster.start_charge("magic:cure", ally, 2.0)
	ally.stats.current_hp = 0
	ally.state = PlayerCharacter.State.DEAD
	caster._handle_charging(2.0)
	_check(caster.state == PlayerCharacter.State.IDLE and caster.stats.current_mp == 100, "A support spell must cancel without spending MP when its target becomes invalid")
	ally.state = PlayerCharacter.State.IDLE
	ally.stats.current_hp = ally.stats.max_hp

func _test_healing() -> void:
	ally.stats.max_hp = 101
	for entry in [[&"cure", 25, 6], [&"curara", 50, 12], [&"curom", 101, 24]]:
		var id: StringName = entry[0]
		var spell := SpellBook.definition(id)
		_check(SpellBook.is_learned(caster.stats, id) and spell["mp_cost"] == entry[2], "%s must be learned with the documented cost" % id)
		ally.stats.current_hp = 1
		_cast(id, ally)
		_check(ally.stats.current_hp == mini(101, 1 + entry[1]), "%s must heal the correct percentage, capped at max HP" % id)
		_check(caster.stats.current_mp == 100 - entry[2], "%s should spend its MP cost" % id)
	ally.stats.current_hp = ally.stats.max_hp
	_cast(&"cure", ally)
	_check(caster.stats.current_mp == 94, "Overhealing must not refund MP")
	ally.stats.current_hp = 0
	ally._die()
	_check(not SpellBook.valid_target(SpellBook.definition(&"cure"), ally), "Cure must not target a KO ally")
	_cast(&"arise", ally)
	_check(ally.state == PlayerCharacter.State.IDLE and ally.stats.current_hp == 25 and caster.stats.current_mp == 82, "Arise must revive at 25% and spend its MP cost")
	_check(not SpellBook.valid_target(SpellBook.definition(&"arise"), ally), "Arise must not target a living ally")

func _test_shell() -> void:
	ally.stats.defense = 10
	ally.stats.current_hp = 101
	_cast(&"shell", ally)
	_check(ally.shell_remaining == 30.0 and caster.stats.current_mp == 90, "Shell must last 30 seconds without an MP refund")
	ally.take_hit(30)
	_check(ally.stats.current_hp == 86, "Shell must multiply defense by 1.5")
	ally.shell_remaining = 4.0
	_cast(&"shell", ally)
	_check(ally.shell_remaining == 30.0, "Shell must refresh rather than stack")
	ally._physics_process(30.0)
	_check(ally.shell_remaining == 0.0, "Shell must expire")
	ally.take_hit(30)
	_check(ally.stats.current_hp == 66, "Expired Shell must no longer affect defense")
	_cast(&"shell", ally)
	ally.take_hit(1000)
	_check(ally.state == PlayerCharacter.State.DEAD and ally.shell_remaining == 0.0, "KO must remove Shell")
	_cast(&"arise", ally)
	_check(ally.shell_remaining == 0.0, "Revival must not restore Shell")

func _test_enemy_statuses() -> void:
	enemy.stats.max_hp = 200
	enemy.stats.current_hp = 200
	enemy.stats.defense = 0
	enemy.charge_target = ally
	enemy.state = Enemy.State.CHARGING
	enemy.charge_time = 0.75
	_cast(&"sleep", enemy)
	_cast(&"darkness", enemy)
	_check(enemy.sleep_remaining == 30.0 and enemy.darkness_remaining == 30.0 and caster.stats.current_mp == 90, "Sleep and Darkness must apply without refunds")
	enemy.velocity = Vector3(2, 0, 0)
	enemy._physics_process(5.0)
	_check(enemy.charge_time == 0.75 and enemy.velocity.x == 0.0 and enemy.sleep_remaining == 25.0, "Sleep must stop movement and pause the current charge")
	_cast(&"sleep", enemy)
	_check(enemy.sleep_remaining == 30.0, "Sleep must refresh")
	enemy.take_spell_hit(10.0)
	_check(enemy.sleep_remaining == 30.0, "Spell damage must not wake sleep")
	var immune: Dictionary[StringName, int] = {&"fire": CombatDamage.Affinity.IMMUNE}
	enemy.affinities = immune
	var elements: Array[StringName] = [&"fire"]
	enemy.take_hit(10, elements)
	_check(enemy.sleep_remaining == 0.0, "Even an immune weapon hit must wake sleep")
	var absorb: Dictionary[StringName, int] = {&"fire": CombatDamage.Affinity.ABSORB}
	enemy.affinities = absorb
	enemy.sleep_remaining = 5.0
	enemy.take_hit(10, elements)
	_check(enemy.sleep_remaining == 0.0, "An absorbed weapon hit must wake sleep")
	enemy._physics_process(0.5)
	_check(is_equal_approx(enemy.charge_time, 1.25), "The paused charge must resume on waking")
	ally.stats.current_hp = 100
	ally.stats.agility = 0
	enemy.position = ally.position
	enemy.charge_target = ally
	enemy._execute_attack()
	_check(ally.stats.current_hp == 100, "Darkness must always cause a weapon miss")
	_cast(&"darkness", enemy)
	_check(enemy.darkness_remaining == 30.0, "Darkness must refresh")
	enemy._physics_process(30.0)
	_check(enemy.darkness_remaining == 0.0, "Darkness must expire")
	enemy.charge_target = ally
	enemy._execute_attack()
	_check(ally.stats.current_hp < 100, "An enemy without Darkness must hit a zero-agility target")
	enemy.sleep_remaining = 0.1
	enemy._physics_process(0.1)
	_check(enemy.sleep_remaining == 0.0, "Sleep must expire without a weapon hit")

func _test_tactics_and_ui() -> void:
	var tactic := Tactic.new()
	tactic.enabled = true
	tactic.action = Tactic.Action.SPELL
	tactic.condition = Tactic.Condition.ALLY_ANY
	tactic.spell_id = &"shell"
	var tactics: Array[Tactic] = [tactic]
	caster.stats.current_mp = 100
	for member in game.party:
		member.shell_remaining = 30.0
	_check(TacticsEngine.evaluate(caster, tactics, game.party, game.enemies, caster, game.items).is_empty(), "Tactics should not repeatedly refresh active Shell")
	ally.shell_remaining = 0.0
	_check(TacticsEngine.evaluate(caster, tactics, game.party, game.enemies, caster, game.items).get("target") == ally, "Shell tactics should select an unprotected ally")
	tactic.condition = Tactic.Condition.ENEMY_ANY
	tactic.spell_id = &"sleep"
	enemy.sleep_remaining = 10.0
	_check(TacticsEngine.evaluate(caster, tactics, game.party, game.enemies, caster, game.items).is_empty(), "Tactics should not repeatedly refresh Sleep")
	enemy.sleep_remaining = 0.0
	_check(TacticsEngine.evaluate(caster, tactics, game.party, game.enemies, caster, game.items).get("target") == enemy, "Sleep tactics should select an awake enemy")
	ally.shell_remaining = 10.0
	game.character_info._process(0.0)
	var badge := game.character_info._find_child_recursive(game.character_info.rows[1], "shell") as TextureRect
	_check(badge != null and badge.visible and badge.texture == GoUi.icons().texture(GoIconSet.SHIELD_CHECK), "Shell must use the shield icon in the party status display")
	enemy.sleep_remaining = 10.0
	enemy.darkness_remaining = 10.0
	game.enemy_info.show_enemy(enemy)
	var darkness := game.enemy_info.status_icons.get_node("darkness") as TextureRect
	var sleep := game.enemy_info.status_icons.get_node("sleep") as TextureRect
	_check(darkness.visible and sleep.visible and darkness.texture == GoUi.icons().texture(GoIconSet.EYE_OFF) and sleep.texture == GoUi.icons().texture(GoIconLibrary.ZZZ), "Enemy info must show Darkness and Sleep icons")

func _test_save() -> void:
	caster.tactics[0].action = Tactic.Action.SPELL
	caster.tactics[0].spell_id = &"arise"
	var data := game.saves.capture(game.current_stage, 0, game.party, game.items)
	var result := game.saves.validate(data)
	_check(result["ok"], "Checkpoint must accept learned support spells and their tactics")
	if result["ok"]:
		_check(result["characters"][0]["tactics"][0].spell_id == &"arise", "Support spell tactics must survive checkpoint reconstruction")
		game._restore_checkpoint(result)
		_check(ally.shell_remaining == 0.0 and game.enemies.is_empty() and game.arena.portal_active, "Checkpoint restoration must clear temporary statuses and restore an empty arena")
		var ally_icons = ally.get_node("HPBar/FloatingStatusIcons")
		ally_icons._process(0.0)
		game.character_info._process(0.0)
		_check(not ally_icons.sprite.visible and not game.character_info._find_child_recursive(game.character_info.rows[1], "shell").visible, "Checkpoint restoration must clear Shell icons")
		game._spawn_enemies()
		enemy = game.enemies[0]
		enemy.set_physics_process(false)

func _test_pause() -> void:
	ally.shell_remaining = 20.0
	enemy.sleep_remaining = 20.0
	enemy.darkness_remaining = 20.0
	ally.set_physics_process(true)
	enemy.set_physics_process(true)
	paused = true
	await create_timer(0.2, true).timeout
	_check(ally.shell_remaining == 20.0 and enemy.sleep_remaining == 20.0 and enemy.darkness_remaining == 20.0, "Status timers must pause with the game")
	paused = false
	ally.set_physics_process(false)
	enemy.set_physics_process(false)

func _test_arena_reset() -> void:
	game._advance_stage()
	_check(ally.shell_remaining == 0.0 and game.enemies[0] != enemy and game.enemies[0].sleep_remaining == 0.0, "Arena transition must clear party and enemy statuses")
