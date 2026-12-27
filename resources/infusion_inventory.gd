class_name InfusionInventory
extends RefCounted

const IDS: Array[StringName] = [
	&"strength", &"red", &"green", &"blue",
	&"fire", &"ice", &"water", &"lightning", &"air", &"earth",
	&"light", &"dark",
]
const ELEMENTS: Array[StringName] = [&"fire", &"ice", &"water", &"lightning", &"air", &"earth"]
const ENEMY_DROP_CHANCE := 0.20
const DROP_WEIGHTS := {
	&"strength": 12, &"red": 12, &"green": 12, &"blue": 12,
	&"fire": 8, &"ice": 8, &"water": 8, &"lightning": 8, &"air": 8, &"earth": 8,
	&"light": 2, &"dark": 2,
}

const DEFINITIONS: Dictionary = {
	&"strength": {"name": "Strength Infusion", "kind": &"power", "description": "+10% weapon POW per copy"},
	&"red": {"name": "Red Magic Infusion", "kind": &"magic_red", "description": "+10% effective MAG for Red Mage damage spells"},
	&"green": {"name": "Green Magic Infusion", "kind": &"magic_green", "description": "+10% effective MAG for Green Mage damage spells"},
	&"blue": {"name": "Blue Magic Infusion", "kind": &"magic_blue", "description": "+10% effective MAG for Blue Mage damage spells"},
	&"fire": {"name": "Fire Infusion", "kind": &"element", "element": &"fire", "description": "Weapon attacks gain the Fire element"},
	&"ice": {"name": "Ice Infusion", "kind": &"element", "element": &"ice", "description": "Weapon attacks gain the Ice element"},
	&"water": {"name": "Water Infusion", "kind": &"element", "element": &"water", "description": "Weapon attacks gain the Water element"},
	&"lightning": {"name": "Lightning Infusion", "kind": &"element", "element": &"lightning", "description": "Weapon attacks gain the Lightning element"},
	&"air": {"name": "Air Infusion", "kind": &"element", "element": &"air", "description": "Weapon attacks gain the Air element"},
	&"earth": {"name": "Earth Infusion", "kind": &"element", "element": &"earth", "description": "Weapon attacks gain the Earth element"},
	&"light": {"name": "Light Infusion", "kind": &"spell", "spell": &"lux", "description": "Grants Lux while equipped"},
	&"dark": {"name": "Dark Infusion", "kind": &"spell", "spell": &"umbra", "description": "Grants Umbra while equipped"},
}

var counts: Dictionary = {}

static func all_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for tier in range(1, 4):
		for id in IDS:
			result.append(tier_id(id, tier))
	return result

static func tier_id(base: StringName, tier: int) -> StringName:
	if base not in IDS or tier < 1 or tier > 3:
		return &""
	return base if tier == 1 else StringName("%s_t%d" % [base, tier])

static func base_id(id: StringName) -> StringName:
	if id in IDS:
		return id
	var text := String(id)
	if text.ends_with("_t2") or text.ends_with("_t3"):
		var base := StringName(text.substr(0, text.length() - 3))
		if base in IDS:
			return base
	return &""

static func tier_of(id: StringName) -> int:
	if base_id(id) == &"":
		return 0
	if String(id).ends_with("_t2"):
		return 2
	if String(id).ends_with("_t3"):
		return 3
	return 1

func _init() -> void:
	clear()

func clear() -> void:
	counts.clear()
	for id in all_ids():
		counts[id] = 0

func definition(id: StringName) -> Dictionary:
	var base := base_id(id)
	var tier := tier_of(id)
	var result: Dictionary = DEFINITIONS.get(base, {}).duplicate(true)
	if result.is_empty() or tier == 1:
		return result
	result["name"] = "%s T%d" % [result["name"], tier]
	match result["kind"]:
		&"power": result["description"] = "+%d%% weapon POW" % (tier * 10)
		&"magic_red", &"magic_green", &"magic_blue":
			result["description"] = "+%d%% effective MAG for %s damage spells" % [tier * 10, String(base).capitalize()]
		&"element":
			result["description"] = "Weapon attacks gain %s; +%d%% weapon POW" % [String(base).capitalize(), (tier - 1) * 5]
		&"spell":
			result["description"] = "Grants %s; +%d%% spell power" % [String(result["spell"]).capitalize(), (tier - 1) * 10]
	return result

func name_for(id: StringName) -> String:
	return String(definition(id).get("name", "Unknown Infusion"))

func get_count(id: StringName) -> int:
	return int(counts.get(id, 0))

func count_of(id: StringName) -> int:
	return get_count(id)

func owned_count(id: StringName) -> int:
	return get_count(id)

func add(id: StringName, amount: int = 1) -> bool:
	if tier_of(id) == 0 or amount < 1:
		return false
	counts[id] = get_count(id) + amount
	return true

func remove(id: StringName, amount: int = 1) -> bool:
	if tier_of(id) == 0 or get_count(id) < amount or amount < 1:
		return false
	counts[id] -= amount
	return true

func fuse(id: StringName) -> bool:
	var tier := tier_of(id)
	if tier < 1 or tier >= 3 or get_count(id) < 3:
		return false
	var output := tier_id(base_id(id), tier + 1)
	counts[id] -= 3
	counts[output] = get_count(output) + 1
	return true

func roll_drop(rng: RandomNumberGenerator = null) -> StringName:
	var random := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		random.randomize()
	var roll := random.randi_range(1, 100)
	for id in IDS:
		roll -= DROP_WEIGHTS[id]
		if roll <= 0:
			return id
	push_error("Infusion drop weights must add up to 100.")
	return &""

func enemy_drop(chance: float = ENEMY_DROP_CHANCE, rng: RandomNumberGenerator = null) -> StringName:
	var random := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		random.randomize()
	if random.randf() >= chance:
		return &""
	var id := roll_drop(random)
	add(id)
	return id

func boss_reward(rng: RandomNumberGenerator = null) -> StringName:
	var id := roll_drop(rng)
	add(id)
	return id

func equipped_count(id: StringName, equipped: Array[StringName]) -> int:
	var total := 0
	for equipped_id in equipped:
		if equipped_id == id:
			total += 1
	return total
