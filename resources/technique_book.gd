class_name TechniqueBook
extends RefCounted

const AREA_RADIUS := 3.0
const STATUS_DURATION := 12.0
const TECHNIQUES: Array[Dictionary] = [
	{"id": &"disrupting_strike", "name": "Disrupting Strike", "job": &"knight", "power": 1.0, "mp_cost": 12, "charge_time": 0.8, "description": "Interrupts an active enemy charge."},
	{"id": &"weakening_strike", "name": "Weakening Strike", "job": &"knight", "power": 1.0, "mp_cost": 16, "charge_time": 0.9, "description": "Reduces enemy attack power by 25% for 12 seconds."},
	{"id": &"heavy_blow", "name": "Heavy Blow", "job": &"two_handed_sword", "power": 1.5, "mp_cost": 20, "charge_time": 1.2, "description": "Deals 1.5x weapon damage."},
	{"id": &"sweeping_strike", "name": "Sweeping Strike", "job": &"two_handed_sword", "power": 0.8, "mp_cost": 24, "charge_time": 1.2, "description": "Deals 0.8x weapon damage to enemies within 3 units of the target."},
	{"id": &"pinning_shot", "name": "Pinning Shot", "job": &"archer", "power": 1.0, "mp_cost": 16, "charge_time": 0.9, "description": "Halves enemy charge speed for 12 seconds."},
	{"id": &"piercing_shot", "name": "Piercing Shot", "job": &"archer", "power": 1.0, "mp_cost": 16, "charge_time": 0.9, "description": "Ignores 50% of enemy defense."},
]

static func definition(id: StringName) -> Dictionary:
	for technique in TECHNIQUES:
		if technique["id"] == id:
			return technique.duplicate()
	return {}

static func is_learned(stats: CharacterStats, id: StringName) -> bool:
	var technique := definition(id)
	if technique.is_empty():
		return false
	for slot in [1, 2]:
		if stats._selected_job(slot) == technique["job"]:
			var node_id := StringName("%d_%s_technique_%s" % [slot, technique["job"], id])
			if node_id in stats.learned_skill_ids:
				return true
	return false

static func valid_target(target: Node3D) -> bool:
	return is_instance_valid(target) and target is Enemy and target.state != Enemy.State.DEAD and target.stats != null and target.stats.is_alive()
