extends SceneTree

var failures := 0
var game: GameManager

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _eval(caster: PlayerCharacter, condition: Tactic.Condition) -> Dictionary:
	var tactic := Tactic.new()
	tactic.enabled = true
	tactic.condition = condition
	tactic.action = Tactic.Action.SPELL
	tactic.spell_id = &"pyre"
	var fallback := Tactic.new()
	fallback.enabled = true
	fallback.condition = Tactic.Condition.ENEMY_CLOSEST
	fallback.action = Tactic.Action.ATTACK
	var tactics: Array[Tactic] = [tactic, fallback]
	return TacticsEngine.evaluate(caster, tactics, game.party, game.enemies, game.party[0], game.items)

func _input(editor: TacticsEditor, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	editor.handle_input(event)

func _test_action_picker(caster: PlayerCharacter) -> void:
	var editor := game.tactics_editor
	editor.character_index = 2
	editor.open_editor()
	editor.cursor_col = TacticsEditor.Column.ACTION
	_input(editor, &"action_confirm")
	_check(editor.picker_list.get_child_count() == Tactic.all_actions().size(), "Unlearned spells must not appear in the action picker")
	_input(editor, &"menu_up")
	_input(editor, &"action_confirm")
	_check(caster.tactics[0].action == Tactic.Action.ITEM_REVIVE, "Picker navigation must select the displayed non-spell action")

	caster.stats.level = 5
	_check(caster.stats.select_job(1, &"red_mage") == CharacterStats.JobResult.OK, "Caster should select Red Mage")
	_input(editor, &"action_confirm")
	_check(editor.picker_list.get_child_count() == Tactic.all_actions().size(), "Selecting a job alone must not show unlearned spells")
	_input(editor, &"action_cancel")
	caster.stats.learned_skill_ids.append(&"1_red_mage_spell_pyre")
	caster.stats.current_mp = 0
	_input(editor, &"action_confirm")
	var last := editor.picker_list.get_child_count() - 1
	_check(last == Tactic.all_actions().size() and editor.picker_list.get_child(last).text.contains("Pyre"), "Learned spells should appear even with insufficient MP")
	_input(editor, &"menu_up")
	_input(editor, &"action_confirm")
	_check(caster.tactics[0].action == Tactic.Action.SPELL and caster.tactics[0].spell_id == &"pyre", "Selecting the displayed learned spell should configure that spell")
	_input(editor, &"tactics_prev_char")
	_input(editor, &"action_confirm")
	_check(editor.picker_list.get_child_count() == Tactic.all_actions().size(), "The picker should use the current character's learned spells")
	_input(editor, &"action_cancel")
	editor.visible = false

func _run() -> void:
	game = GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	var caster := game.party[2]
	var legacy := Tactic.new()
	legacy.enabled = true
	legacy.action = Tactic.Action.SPELL_FIRE
	_check(legacy.action == Tactic.Action.SPELL and legacy.spell_id == &"pyre" and legacy.enabled, "Legacy SPELL_FIRE should migrate to Pyre")

	caster.stats.current_mp = 50
	_check(not legacy.is_available(caster.stats), "Unlearned Pyre should be unavailable")
	_check(_eval(caster, Tactic.Condition.ENEMY_CLOSEST).get("action") == "attack", "Unlearned Pyre should fall through")
	_test_action_picker(caster)
	caster.stats.current_mp = 50
	_check(legacy.is_available(caster.stats), "Learned Pyre should be available")
	var result := _eval(caster, Tactic.Condition.ENEMY_CLOSEST)
	_check(result.get("action") == "magic:pyre" and result["target"] is Enemy and is_equal_approx(result["charge_time"], 2.0), "Learned Pyre should target an enemy using catalog timing")
	caster.stats.current_mp = 5
	_check(_eval(caster, Tactic.Condition.ENEMY_CLOSEST).get("action") == "attack", "Unaffordable Pyre should fall through")
	caster.stats.current_mp = 50
	_check(_eval(caster, Tactic.Condition.ALLY_ANY).get("action") == "attack", "Pyre must not target allies")
	_check(_eval(caster, Tactic.Condition.ALLY_KO).get("action") == "attack", "Pyre must not target KO allies")
	for enemy in game.enemies:
		enemy.state = Enemy.State.DEAD
	_check(_eval(caster, Tactic.Condition.ENEMY_ANY).is_empty(), "No living enemy should mean no action")

	game.queue_free()
	if failures == 0:
		print("Tactics spell tests passed")
		quit(0)
	else:
		push_error("%d tactics spell test(s) failed" % failures)
		quit(1)
