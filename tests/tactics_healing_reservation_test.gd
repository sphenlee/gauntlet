extends SceneTree

var failures := 0
var game: GameManager

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _evaluate(caster: PlayerCharacter, action: Tactic.Action, condition: Tactic.Condition, spell_id: StringName = &"") -> Dictionary:
	var tactic := Tactic.new()
	tactic.enabled = true
	tactic.action = action
	tactic.condition = condition
	tactic.spell_id = spell_id
	var tactics: Array[Tactic] = [tactic]
	return TacticsEngine.evaluate(caster, tactics, game.party, game.enemies, game.party[0], game.items)

func _run() -> void:
	game = GameManager.new()
	game.show_startup_picker = false
	root.add_child(game)
	game.set_process(false)
	for member in game.party:
		member.set_physics_process(false)
		member.stats.current_hp = member.stats.max_hp

	var heal_spell := {
		"id": &"test_heal", "name": "Test Heal", "school": &"red_mage", "target": &"ally",
		"effect": &"heal", "element": &"", "range": 12.0, "mp_cost": 5, "charge_time": 1.0, "heal_fraction": 0.25,
	}
	SpellBook.SPELLS.append(heal_spell)
	var revive_spell := {
		"id": &"test_revive", "name": "Test Revive", "school": &"red_mage", "target": &"ko_ally",
		"effect": &"revive", "element": &"", "range": 12.0, "mp_cost": 5, "charge_time": 1.0, "heal_fraction": 0.25,
	}
	SpellBook.SPELLS.append(revive_spell)

	var caster := game.party[0]
	var reserved_target := game.party[1]
	var other_target := game.party[2]
	caster.stats.primary_job = &"red_mage"
	caster.stats.learned_skill_ids.append(&"1_red_mage_spell_test_heal")
	caster.stats.learned_skill_ids.append(&"1_red_mage_spell_test_revive")
	reserved_target.stats.current_hp = 20
	other_target.stats.current_hp = 30
	other_target.start_charge("item:hi_potion", reserved_target, 1.0)
	var result := _evaluate(caster, Tactic.Action.ITEM_POTION, Tactic.Condition.ALLY_HP_LT_50)
	_check(result.get("target") == other_target, "Healing tactics should skip an ally another character is healing and select an available ally")

	other_target.stats.current_hp = other_target.stats.max_hp
	_check(_evaluate(caster, Tactic.Action.ITEM_POTION, Tactic.Condition.ALLY_HP_LT_50).is_empty(), "Healing tactics should not select the only ally already being healed")
	_check(_evaluate(caster, Tactic.Action.SPELL, Tactic.Condition.ALLY_ANY, &"test_heal").is_empty(), "A healing spell should not select a target reserved by an item charge")
	var potion_count: int = game.items["potion"]["count"]
	game.pending_item_id = "potion"
	game._use_item_on_party_member(1)
	_check(game.items["potion"]["count"] == potion_count, "Manual item selection should not consume an item reserved by another character")

	other_target.start_charge("magic:test_heal", reserved_target, 1.0)
	_check(_evaluate(caster, Tactic.Action.ITEM_POTION, Tactic.Condition.ALLY_HP_LT_50).is_empty(), "A healing item should not select a target reserved by a healing spell")
	_check(not game._manual_spell_target_valid(caster, heal_spell, reserved_target), "Manual healing spell selection should reject a target reserved by another character")
	other_target.cancel_charge()
	result = _evaluate(caster, Tactic.Action.ITEM_POTION, Tactic.Condition.ALLY_HP_LT_50)
	_check(result.get("target") == reserved_target, "Cancelling a healing charge should release its target")

	other_target.start_charge("attack", reserved_target, 1.0)
	_check(_evaluate(caster, Tactic.Action.ITEM_POTION, Tactic.Condition.ALLY_HP_LT_50).get("target") == reserved_target, "Non-healing charges should not reserve ally targets")

	reserved_target.state = PlayerCharacter.State.DEAD
	reserved_target.stats.current_hp = 0
	other_target.start_charge("magic:test_revive", reserved_target, 1.0)
	_check(_evaluate(caster, Tactic.Action.ITEM_REVIVE, Tactic.Condition.ALLY_KO).is_empty(), "A revive item should not select a target reserved by a revival spell")

	other_target.cancel_charge()
	SpellBook.SPELLS.pop_back()
	SpellBook.SPELLS.pop_back()
	game.queue_free()
	if failures == 0:
		print("Tactics healing reservation tests passed")
		quit(0)
	else:
		push_error("%d tactics healing reservation test(s) failed" % failures)
		quit(1)
