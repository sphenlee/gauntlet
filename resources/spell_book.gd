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
const MP_COSTS := [6, 12, 24, 44]
const CHARGE_TIMES := [1.25, 2.0, 3.0, 4.0]
const AREA_RADIUS := 5.0
const SUPPORT_SPELLS: Array[Dictionary] = [
	{"id": &"cure", "name": "Cure", "school": &"green_mage", "level": 1, "target": &"ally", "effect": &"heal", "heal_fraction": 0.25, "mp_cost": 6, "charge_time": 2.0},
	{"id": &"curara", "name": "Curara", "school": &"green_mage", "level": 2, "target": &"ally", "effect": &"heal", "heal_fraction": 0.5, "mp_cost": 12, "charge_time": 2.0},
	{"id": &"curom", "name": "Curom", "school": &"green_mage", "level": 3, "target": &"ally", "effect": &"heal", "heal_fraction": 1.0, "mp_cost": 24, "charge_time": 2.0},
	{"id": &"shell", "name": "Shell", "school": &"green_mage", "target": &"ally", "effect": &"shell", "mp_cost": 10, "charge_time": 2.0},
	{"id": &"arise", "name": "Arise", "school": &"green_mage", "target": &"ko_ally", "effect": &"revive", "heal_fraction": 0.25, "mp_cost": 18, "charge_time": 3.0},
	{"id": &"darkness", "name": "Darkness", "school": &"blue_mage", "target": &"enemy", "effect": &"darkness", "mp_cost": 10, "charge_time": 2.0},
	{"id": &"sleep", "name": "Sleep", "school": &"blue_mage", "target": &"enemy", "effect": &"sleep", "mp_cost": 12, "charge_time": 2.5},
]
const ARCANE_SPELLS: Array[Dictionary] = [
	{"id": &"umbra", "name": "Umbra", "school": &"arcane", "level": 1, "target": &"enemy", "effect": &"damage", "range": 12.0, "mp_cost": 24, "charge_time": 3.0, "element": &"", "power": 2.25, "infusion": &"dark"},
	{"id": &"lux", "name": "Lux", "school": &"arcane", "level": 4, "target": &"enemy", "effect": &"damage", "range": 12.0, "mp_cost": 48, "charge_time": 3.0, "element": &"", "power": 3.0, "infusion": &"light"},
]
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
	for definition in SUPPORT_SPELLS:
		var spell := definition.duplicate()
		spell["range"] = 12.0
		spell["element"] = &""
		spells.append(spell)
	for spell in ARCANE_SPELLS:
		spells.append(spell.duplicate(true))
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
	if spell.get("school") == &"arcane":
		return stats.has_infusion(spell["infusion"])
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
	if stats.has_infusion(&"dark") or stats.has_infusion(&"light"):
		schools.append(&"arcane")
	return schools

static func valid_target(spell: Dictionary, target: Node3D, require_effect: bool = false) -> bool:
	if not is_instance_valid(target):
		return false
	match spell.get("target", &""):
		&"enemy", &"all_enemies":
			if not target is Enemy or target.state == Enemy.State.DEAD or not target.stats.is_alive():
				return false
			if require_effect and spell.get("effect") == &"darkness":
				return target.darkness_remaining <= 0.0
			if require_effect and spell.get("effect") == &"sleep":
				return target.sleep_remaining <= 0.0
			return true
		&"ally":
			if not target is PlayerCharacter or target.state == PlayerCharacter.State.DEAD or not target.stats.is_alive():
				return false
			if require_effect and spell.get("effect") == &"heal":
				return target.stats.current_hp < target.stats.max_hp
			if require_effect and spell.get("effect") == &"shell":
				return target.shell_remaining <= 0.0
			return true
		&"ko_ally":
			return target is PlayerCharacter and target.state == PlayerCharacter.State.DEAD
	return false
