class_name SpellBook
extends RefCounted

const FAMILIES: Array[Dictionary] = [
	{"school": &"red_mage", "element": &"fire", "names": ["Pyre", "Pyris", "Pyrara", "Pyrom"]},
	{"school": &"red_mage", "element": &"lightning", "names": ["Bolt", "Boltis", "Boltara", "Boltom"]},
	{"school": &"red_mage", "element": &"", "names": ["Astra", "Astris", "Astrara", "Astrom"]},
	{"school": &"green_mage", "element": &"earth", "names": ["Terra", "Terris", "Terara", "Terrom"]},
	{"school": &"green_mage", "element": &"water", "names": ["Aqua", "Aquis", "Aquara", "Aquom"]},
	{"school": &"blue_mage", "element": &"air", "names": ["Gale", "Galis", "Galara", "Galom"]},
	{"school": &"blue_mage", "element": &"ice", "names": ["Frost", "Frostis", "Frostara", "Frostom"]},
]
const MP_COSTS := [6, 10, 12, 18]
const CHARGE_TIMES := [2.0, 2.5, 2.5, 3.0]
static var SPELLS: Array[Dictionary] = _build_spells()

static func _build_spells() -> Array[Dictionary]:
	var spells: Array[Dictionary] = []
	for family in FAMILIES:
		for index in range(4):
			var spell_name: String = family["names"][index]
			spells.append({
				"id": StringName(spell_name.to_lower()), "name": spell_name,
				"school": family["school"], "level": index + 1,
				"target": &"enemy" if index % 2 == 0 else &"all_enemies",
				"effect": &"damage", "range": 12.0,
				"mp_cost": MP_COSTS[index], "charge_time": CHARGE_TIMES[index],
				"element": family["element"], "power": 1.0 if index < 2 else 1.75,
			})
	return spells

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
