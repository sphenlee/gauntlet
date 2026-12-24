class_name Tactic
extends Resource

enum Condition {
	NONE,
	ENEMY_ANY,
	ENEMY_CLOSEST,
	ENEMY_LEADER_TARGET,
	ALLY_KO,
	ALLY_HP_LT_75,
	ALLY_HP_LT_50,
	ALLY_ANY,
	ENEMY_WEAK_TO_EARTH,
	ENEMY_WEAK_TO_WATER,
	ENEMY_WEAK_TO_LIGHTNING,
	ENEMY_WEAK_TO_FIRE,
	ENEMY_WEAK_TO_AIR,
	ENEMY_WEAK_TO_ICE,
	ENEMY_HP_LT_50,
	ENEMY_CLUSTERED,
	ENEMY_VULNERABLE_TO_EARTH,
	ENEMY_VULNERABLE_TO_WATER,
	ENEMY_VULNERABLE_TO_LIGHTNING,
	ENEMY_VULNERABLE_TO_FIRE,
	ENEMY_VULNERABLE_TO_AIR,
	ENEMY_VULNERABLE_TO_ICE,
	ENEMY_HIGHEST_HP,
	ENEMY_LOWEST_HP,
	ENEMY_SLEEPING,
	ENEMY_BLINDED,
	ENEMY_NOT_SLEEPING,
	ENEMY_HIGHEST_DEF,
}

enum Action {
	NONE,
	ATTACK,
	ITEM_POTION,
	ITEM_HI_POTION,
	ITEM_REVIVE,
	SPELL_FIRE, # Retired: assigning it migrates to SPELL with spell_id "pyre".
	SPELL,
	TECHNIQUE,
}

const LEGACY_FIRE_SPELL_ID := &"pyre"
const WEAKNESS_ELEMENTS := {
	Condition.ENEMY_WEAK_TO_EARTH: &"earth",
	Condition.ENEMY_WEAK_TO_WATER: &"water",
	Condition.ENEMY_WEAK_TO_LIGHTNING: &"lightning",
	Condition.ENEMY_WEAK_TO_FIRE: &"fire",
	Condition.ENEMY_WEAK_TO_AIR: &"air",
	Condition.ENEMY_WEAK_TO_ICE: &"ice",
}
const VULNERABLE_ELEMENTS := {
	Condition.ENEMY_VULNERABLE_TO_EARTH: &"earth",
	Condition.ENEMY_VULNERABLE_TO_WATER: &"water",
	Condition.ENEMY_VULNERABLE_TO_LIGHTNING: &"lightning",
	Condition.ENEMY_VULNERABLE_TO_FIRE: &"fire",
	Condition.ENEMY_VULNERABLE_TO_AIR: &"air",
	Condition.ENEMY_VULNERABLE_TO_ICE: &"ice",
}

@export var enabled: bool = false
@export var condition: Condition = Condition.NONE
@export var action: Action = Action.NONE:
	set(value):
		if value == Action.SPELL_FIRE:
			action = Action.SPELL
			spell_id = LEGACY_FIRE_SPELL_ID
		else:
			action = value
@export var spell_id: StringName = &""

func is_spell() -> bool:
	return action == Action.SPELL and spell_id != &""

# True when the action can ever run for this character: non-spells always,
# spells only if the catalog defines them and the character has learned them.
func is_available(stats: CharacterStats) -> bool:
	if action == Action.TECHNIQUE:
		return not TechniqueBook.definition(spell_id).is_empty() and TechniqueBook.is_learned(stats, spell_id)
	if action != Action.SPELL:
		return true
	return not SpellBook.definition(spell_id).is_empty() and SpellBook.is_learned(stats, spell_id)

func display_name() -> String:
	return Tactic.choice_name(action, spell_id)

static func choice_name(act: Action, spell: StringName = &"") -> String:
	if act == Action.TECHNIQUE:
		var technique := TechniqueBook.definition(spell)
		return "Technique: %s" % (technique["name"] if not technique.is_empty() else String(spell).capitalize())
	if act != Action.SPELL:
		return action_name(act)
	var def := SpellBook.definition(spell)
	if def.is_empty():
		return "Magic: %s" % String(spell).capitalize()
	return "Magic: %s" % def["name"]

# Selectable actions as {action, spell_id}, including learned spells.
static func action_choices(stats: CharacterStats) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	for act in all_actions():
		choices.append({"action": act, "spell_id": &""})
	for spell in SpellBook.SPELLS:
		if SpellBook.is_learned(stats, spell["id"]):
			choices.append({"action": Action.SPELL, "spell_id": spell["id"]})
	for technique in TechniqueBook.TECHNIQUES:
		if TechniqueBook.is_learned(stats, technique["id"]):
			choices.append({"action": Action.TECHNIQUE, "spell_id": technique["id"]})
	return choices

static func condition_name(cond: Condition) -> String:
	if WEAKNESS_ELEMENTS.has(cond):
		return "Enemy - Weak to %s" % String(WEAKNESS_ELEMENTS[cond]).capitalize()
	if VULNERABLE_ELEMENTS.has(cond):
		return "Enemy - Vulnerable to %s" % String(VULNERABLE_ELEMENTS[cond]).capitalize()
	match cond:
		Condition.NONE: return "-"
		Condition.ENEMY_ANY: return "Enemy - Any"
		Condition.ENEMY_CLOSEST: return "Enemy - Closest"
		Condition.ENEMY_LEADER_TARGET: return "Enemy - Leader Target"
		Condition.ENEMY_HP_LT_50: return "Enemy - HP < 50%"
		Condition.ENEMY_CLUSTERED: return "Enemy - Group of 2+"
		Condition.ENEMY_HIGHEST_HP: return "Enemy - Highest HP"
		Condition.ENEMY_LOWEST_HP: return "Enemy - Lowest HP"
		Condition.ENEMY_HIGHEST_DEF: return "Enemy - Highest DEF"
		Condition.ENEMY_SLEEPING: return "Enemy - Sleeping"
		Condition.ENEMY_BLINDED: return "Enemy - Blinded"
		Condition.ENEMY_NOT_SLEEPING: return "Enemy - Not Sleeping"
		Condition.ALLY_KO: return "Ally - KO"
		Condition.ALLY_HP_LT_75: return "Ally - HP < 75%"
		Condition.ALLY_HP_LT_50: return "Ally - HP < 50%"
		Condition.ALLY_ANY: return "Ally - Any"
	return "?"

static func action_name(act: Action) -> String:
	match act:
		Action.NONE: return "-"
		Action.ATTACK: return "Attack"
		Action.ITEM_POTION: return "Item: Potion"
		Action.ITEM_HI_POTION: return "Item: Hi-Potion"
		Action.ITEM_REVIVE: return "Item: Revive"
		Action.SPELL_FIRE: return "Magic: Pyre"
		Action.SPELL: return "Magic"
		Action.TECHNIQUE: return "Technique"
	return "?"

static func condition_is_enemy(cond: Condition) -> bool:
	return cond in [Condition.ENEMY_ANY, Condition.ENEMY_CLOSEST, Condition.ENEMY_LEADER_TARGET, Condition.ENEMY_HP_LT_50, Condition.ENEMY_CLUSTERED, Condition.ENEMY_HIGHEST_HP, Condition.ENEMY_LOWEST_HP, Condition.ENEMY_HIGHEST_DEF, Condition.ENEMY_SLEEPING, Condition.ENEMY_BLINDED, Condition.ENEMY_NOT_SLEEPING] or WEAKNESS_ELEMENTS.has(cond) or VULNERABLE_ELEMENTS.has(cond)

static func condition_is_ally(cond: Condition) -> bool:
	return cond in [Condition.ALLY_KO, Condition.ALLY_HP_LT_75, Condition.ALLY_HP_LT_50, Condition.ALLY_ANY]

static func action_is_item(act: Action) -> bool:
	return act in [Action.ITEM_POTION, Action.ITEM_HI_POTION, Action.ITEM_REVIVE]

static func action_to_item_id(act: Action) -> String:
	match act:
		Action.ITEM_POTION: return "potion"
		Action.ITEM_HI_POTION: return "hi_potion"
		Action.ITEM_REVIVE: return "revive"
	return ""

static func all_conditions() -> Array[Condition]:
	return [
		Condition.NONE,
		Condition.ENEMY_ANY,
		Condition.ENEMY_CLOSEST,
		Condition.ENEMY_LEADER_TARGET,
		Condition.ENEMY_HP_LT_50,
		Condition.ENEMY_CLUSTERED,
		Condition.ENEMY_HIGHEST_HP,
		Condition.ENEMY_LOWEST_HP,
		Condition.ENEMY_HIGHEST_DEF,
		Condition.ENEMY_SLEEPING,
		Condition.ENEMY_BLINDED,
		Condition.ENEMY_NOT_SLEEPING,
		Condition.ENEMY_WEAK_TO_EARTH,
		Condition.ENEMY_WEAK_TO_WATER,
		Condition.ENEMY_WEAK_TO_LIGHTNING,
		Condition.ENEMY_WEAK_TO_FIRE,
		Condition.ENEMY_WEAK_TO_AIR,
		Condition.ENEMY_WEAK_TO_ICE,
		Condition.ENEMY_VULNERABLE_TO_EARTH,
		Condition.ENEMY_VULNERABLE_TO_WATER,
		Condition.ENEMY_VULNERABLE_TO_LIGHTNING,
		Condition.ENEMY_VULNERABLE_TO_FIRE,
		Condition.ENEMY_VULNERABLE_TO_AIR,
		Condition.ENEMY_VULNERABLE_TO_ICE,
		Condition.ALLY_KO,
		Condition.ALLY_HP_LT_75,
		Condition.ALLY_HP_LT_50,
		Condition.ALLY_ANY,
	]

static func all_actions() -> Array[Action]:
	return [
		Action.NONE,
		Action.ATTACK,
		Action.ITEM_POTION,
		Action.ITEM_HI_POTION,
		Action.ITEM_REVIVE,
	]
