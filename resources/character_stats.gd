class_name CharacterStats
extends Resource

const MAGIC_DEFAULTS := {
	"Hero": {"base": 10, "growth": 2},
	"Warrior": {"base": 10, "growth": 1},
	"Mage": {"base": 15, "growth": 4},
}

@export var character_name: String = "Character"
@export var max_hp: int = 100
@export var current_hp: int = 100
@export var max_mp: int = 50
@export var current_mp: int = 50
@export var strength: int = 10
@export var magic: int = 10
@export var defense: int = 5
@export var agility: int = 8
@export var luck: int = 5
@export var level: int = 1
@export var experience: int = 0

enum SkillResult { OK, UNKNOWN_NODE, ALREADY_LEARNED, NOT_ADJACENT, INSUFFICIENT_SP, INVALID_EFFECT, INFUSION_SLOTS_FULL, NOT_IMPLEMENTED }
enum JobResult { OK, UNKNOWN_JOB, INVALID_SLOT, LEVEL_TOO_LOW, PRIMARY_REQUIRED, SLOT_FILLED, DUPLICATE_JOB }

@export var skill_points: int = 5
@export var learned_skill_ids: Array[StringName] = []
@export var primary_job: StringName = &""
@export var secondary_job: StringName = &""

# Weapon
@export var weapon_name: String = "Dagger"
@export var weapon_pow: int = 5
@export var weapon_range: float = 2.5
@export var equipped_infusions: Array[StringName] = []

# Stat growth per level (set per character)
@export var growth_hp: int = 10
@export var growth_mp: int = 3
@export var growth_str: int = 2
@export var growth_mag: int = 2
@export var growth_def: int = 2
@export var growth_agl: int = 1
@export var growth_lck: int = 1

func take_damage(amount: int) -> void:
	current_hp = maxi(0, current_hp - amount)

func heal(amount: int) -> void:
	current_hp = mini(max_hp, current_hp + amount)

func is_alive() -> bool:
	return current_hp > 0

func critical_hit_chance() -> float:
	return clampf(0.01 + (luck - 5) * 0.99 / 212.0, 0.0, 1.0)

func roll_critical_hit() -> bool:
	var chance := critical_hit_chance()
	return chance >= 1.0 or (chance > 0.0 and randf() < chance)

func get_attack_power() -> int:
	return strength + get_weapon_power()

func get_weapon_power() -> int:
	var bonus_percent := 0
	for slot in [1, 2]:
		for node in _selected_job_nodes(slot):
			if node["effect"] == SkillGrid.Effect.WEAPON_POWER and node["id"] in learned_skill_ids:
				bonus_percent += node["amount"]
	bonus_percent += infusion_power_bonus(&"strength")
	for element in InfusionInventory.ELEMENTS:
		bonus_percent += maxi(0, highest_infusion_tier(element) - 1) * 5
	return int(floor(float(weapon_pow * (100 + bonus_percent)) / 100.0))

func weapon_elements() -> Array[StringName]:
	var elements: Array[StringName] = []
	for id in equipped_infusions:
		var base := InfusionInventory.base_id(id)
		var element: StringName = InfusionInventory.DEFINITIONS.get(base, {}).get("element", &"")
		if element != &"" and element not in elements:
			elements.append(element)
	return elements

func infusion_count(id: StringName) -> int:
	return equipped_infusions.count(id)

func highest_infusion_tier(base: StringName) -> int:
	var highest := 0
	for id in equipped_infusions:
		if InfusionInventory.base_id(id) == base:
			highest = maxi(highest, InfusionInventory.tier_of(id))
	return highest

func infusion_power_bonus(base: StringName) -> int:
	var bonus := 0
	for id in equipped_infusions:
		if InfusionInventory.base_id(id) == base:
			bonus += InfusionInventory.tier_of(id) * 10
	return bonus

func infusion_spell_power_multiplier(spell: Dictionary) -> float:
	var base: StringName = spell.get("infusion", &"")
	if base not in [&"light", &"dark"]:
		return 1.0
	return 1.0 + maxi(0, highest_infusion_tier(base) - 1) * 0.1

func infusion_slot_count() -> int:
	var count := 2 if primary_job != &"" else 1
	for slot in [1, 2]:
		for node in _selected_job_nodes(slot):
			if node["effect"] == SkillGrid.Effect.INFUSION_SLOT and node["id"] in learned_skill_ids:
				count += node["amount"]
	return mini(count, 5)

func equip_infusion(slot_index: int, id: StringName) -> bool:
	if slot_index < 0 or slot_index >= infusion_slot_count():
		return false
	while equipped_infusions.size() < infusion_slot_count():
		equipped_infusions.append(&"")
	if id != &"" and InfusionInventory.tier_of(id) == 0:
		return false
	equipped_infusions[slot_index] = id
	return true

func unequip_infusion(slot_index: int) -> StringName:
	if slot_index < 0 or slot_index >= equipped_infusions.size():
		return &""
	var id: StringName = equipped_infusions[slot_index]
	equipped_infusions[slot_index] = &""
	return id

func equip_infusion_from_inventory(slot_index: int, id: StringName, inventory: InfusionInventory) -> bool:
	if not inventory.remove(id):
		return false
	while equipped_infusions.size() < infusion_slot_count():
		equipped_infusions.append(&"")
	var old: StringName = equipped_infusions[slot_index] if slot_index >= 0 and slot_index < equipped_infusions.size() else &""
	if not equip_infusion(slot_index, id):
		inventory.add(id)
		return false
	if old != &"":
		inventory.add(old)
	return true

func unequip_infusion_to_inventory(slot_index: int, inventory: InfusionInventory) -> bool:
	var id := unequip_infusion(slot_index)
	if id == &"":
		return false
	inventory.add(id)
	return true

func has_infusion(id: StringName) -> bool:
	return highest_infusion_tier(id) > 0

func clear_empty_infusion_slots() -> void:
	var trimmed: Array[StringName] = []
	for id in equipped_infusions:
		if id != &"":
			trimmed.append(id)
	equipped_infusions = trimmed

func magic_strength_bonus() -> int:
	var bonus_percent := 0
	for slot in [1, 2]:
		for node in _selected_job_nodes(slot):
			if node["effect"] == SkillGrid.Effect.MAGIC_STRENGTH and node["id"] in learned_skill_ids:
				bonus_percent += node["amount"]
	return bonus_percent

func get_magic_power(school: StringName = &"") -> float:
	var base := magic
	for slot in [1, 2]:
		var job := _selected_job(slot)
		if job != &"":
			base += int(SkillGrid.job_definition(job)["magic"])
	var bonus_percent := magic_strength_bonus()
	var infusion_id := &""
	match school:
		&"red_mage": infusion_id = &"red"
		&"green_mage": infusion_id = &"green"
		&"blue_mage": infusion_id = &"blue"
		&"red": infusion_id = &"red"
		&"green": infusion_id = &"green"
		&"blue": infusion_id = &"blue"
	if infusion_id != &"":
		bonus_percent += infusion_power_bonus(infusion_id)
	return base * (1.0 + bonus_percent / 100.0)

func exp_to_next_level() -> int:
	return int(50.0 * pow(level, 1.5))

func gain_exp(amount: int) -> bool:
	# Returns true if levelled up
	experience += amount
	var levelled_up := false
	while experience >= exp_to_next_level():
		experience -= exp_to_next_level()
		level_up()
		levelled_up = true
	return levelled_up

func level_up() -> void:
	level += 1
	skill_points += 2
	max_hp += growth_hp
	max_mp += growth_mp
	strength += growth_str
	magic += growth_mag
	defense += growth_def
	agility += growth_agl
	luck += growth_lck
	# Restore HP on level up; MP is replenished at arena entry.
	current_hp = max_hp

func skill_status(id: StringName) -> SkillResult:
	var node := _skill_node(id)
	if node.is_empty():
		return SkillResult.UNKNOWN_NODE
	if id in learned_skill_ids:
		return SkillResult.ALREADY_LEARNED

	if node["effect"] == SkillGrid.Effect.TECHNIQUE_PLACEHOLDER:
		return SkillResult.NOT_IMPLEMENTED

	if node["effect"] == SkillGrid.Effect.INFUSION_SLOT and infusion_slot_count() >= 5:
		return SkillResult.INFUSION_SLOTS_FULL

	var position: Vector2i = node["position"]
	var adjacent := false
	if node.has("job_id"):
		for core_node in SkillGrid.CORE_NODES:
			if core_node["id"] in learned_skill_ids and SkillGrid.is_adjacent(core_node["position"], position):
				adjacent = true
				break
		if not adjacent:
			for slot in [1, 2]:
				for learned in _selected_job_nodes(slot):
					if learned["id"] in learned_skill_ids and SkillGrid.is_adjacent(learned["position"], position):
						adjacent = true
						break
				if adjacent:
					break
	else:
		adjacent = SkillGrid.is_adjacent(SkillGrid.PORTRAIT_POSITION, position)
		for learned_id in learned_skill_ids:
			var learned := SkillGrid.core_node(learned_id)
			if not learned.is_empty() and SkillGrid.is_adjacent(learned["position"], position):
				adjacent = true
				break
	if not adjacent:
		return SkillResult.NOT_ADJACENT
	if skill_points < node.get("cost", 0):
		return SkillResult.INSUFFICIENT_SP
	return SkillResult.OK

func learn_skill(id: StringName) -> SkillResult:
	var result := skill_status(id)
	if result != SkillResult.OK:
		return result

	var node := _skill_node(id)
	var amount: int = node["amount"]
	match node["effect"]:
		SkillGrid.Effect.MAX_HP: max_hp += amount
		SkillGrid.Effect.MAX_MP: max_mp += amount
		SkillGrid.Effect.STRENGTH: strength += amount
		SkillGrid.Effect.MAGIC: magic += amount
		SkillGrid.Effect.DEFENSE: defense += amount
		SkillGrid.Effect.AGILITY: agility += amount
		SkillGrid.Effect.LUCK: luck += amount
		SkillGrid.Effect.TACTIC_SLOT, SkillGrid.Effect.ITEM_CAPACITY, SkillGrid.Effect.INFUSION_SLOT, SkillGrid.Effect.WEAPON_POWER, SkillGrid.Effect.MAGIC_STRENGTH, SkillGrid.Effect.SPELL, SkillGrid.Effect.TECHNIQUE: pass
		_:
			push_error("Unsupported skill effect for node: %s" % id)
			return SkillResult.INVALID_EFFECT
	skill_points -= node.get("cost", 0)
	learned_skill_ids.append(id)
	return SkillResult.OK

func _skill_node(id: StringName) -> Dictionary:
	var node := SkillGrid.core_node(id)
	if not node.is_empty():
		return node
	for slot in [1, 2]:
		for job_node in _selected_job_nodes(slot):
			if job_node["id"] == id:
				return job_node
	return {}

func _selected_job(slot: int) -> StringName:
	return primary_job if slot == 1 else secondary_job

func _selected_job_nodes(slot: int) -> Array[Dictionary]:
	var job_id := _selected_job(slot)
	if job_id == &"":
		return []
	return SkillGrid.job_nodes(job_id, slot)

func tactic_slot_count() -> int:
	var count := 5
	for node in SkillGrid.CORE_NODES:
		if node["effect"] == SkillGrid.Effect.TACTIC_SLOT and node["id"] in learned_skill_ids:
			count += node["amount"]
	for slot in [1, 2]:
		for node in _selected_job_nodes(slot):
			if node["effect"] == SkillGrid.Effect.TACTIC_SLOT and node["id"] in learned_skill_ids:
				count += node["amount"]
	return count

func item_capacity_bonus(item_id: StringName) -> int:
	var bonus := 0
	for node in SkillGrid.CORE_NODES:
		if node["effect"] == SkillGrid.Effect.ITEM_CAPACITY and node["item_id"] == item_id and node["id"] in learned_skill_ids:
			bonus += node["amount"]
	return bonus

func select_job(slot: int, job_id: StringName) -> JobResult:
	if not SkillGrid.is_job(job_id):
		return JobResult.UNKNOWN_JOB
	if slot != 1 and slot != 2:
		return JobResult.INVALID_SLOT
	if slot == 1:
		if primary_job != &"":
			return JobResult.SLOT_FILLED
		if level < 5:
			return JobResult.LEVEL_TOO_LOW
		var preserved: Array[StringName] = []
		for id in equipped_infusions:
			preserved.append(id)
		primary_job = job_id
		var definition := SkillGrid.job_definition(job_id)
		weapon_name = definition["weapon"]
		weapon_pow = definition["pow"]
		weapon_range = definition["range"]
		equipped_infusions.clear()
		for index in range(infusion_slot_count()):
			equipped_infusions.append(preserved[index] if index < preserved.size() else &"")
	else:
		if secondary_job != &"":
			return JobResult.SLOT_FILLED
		if primary_job == &"":
			return JobResult.PRIMARY_REQUIRED
		if level < 20:
			return JobResult.LEVEL_TOO_LOW
		if job_id == primary_job:
			return JobResult.DUPLICATE_JOB
		secondary_job = job_id
	return JobResult.OK
