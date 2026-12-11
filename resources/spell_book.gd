class_name SpellBook
extends RefCounted

const SPELLS: Array[Dictionary] = [
	{
		"id": &"pyre", "name": "Pyre", "school": &"red_mage",
		"level": 1, "target": &"enemy", "effect": &"damage",
		"range": 12.0, "mp_cost": 6, "charge_time": 2.0,
		"element": &"fire", "power": 1.0,
	},
]

static func definition(spell_id: StringName) -> Dictionary:
	for spell in SPELLS:
		if spell["id"] == spell_id:
			return spell.duplicate()
	return {}

static func is_learned(stats: CharacterStats, spell_id: StringName) -> bool:
	var spell := definition(spell_id)
	if spell.is_empty():
		return false
	for slot in [1, 2]:
		if stats._selected_job(slot) == spell["school"]:
			var node_id := StringName("%d_%s_spell_%s" % [slot, spell["school"], spell_id])
			if node_id in stats.learned_skill_ids:
				return true
	return false

static func available_schools(stats: CharacterStats) -> Array[StringName]:
	var schools: Array[StringName] = []
	for spell in SPELLS:
		if spell["school"] in [stats.primary_job, stats.secondary_job] and spell["school"] not in schools:
			schools.append(spell["school"])
	return schools

static func valid_target(spell: Dictionary, target: Node3D, require_effect: bool = false) -> bool:
	if not is_instance_valid(target):
		return false
	match spell.get("target", &""):
		&"enemy", &"all_enemies":
			return target is Enemy and target.state != Enemy.State.DEAD and target.stats.is_alive()
		&"ally":
			if not target is PlayerCharacter or target.state == PlayerCharacter.State.DEAD or not target.stats.is_alive():
				return false
			return not require_effect or spell.get("effect") != &"heal" or target.stats.current_hp < target.stats.max_hp
		&"ko_ally":
			return target is PlayerCharacter and target.state == PlayerCharacter.State.DEAD
	return false
