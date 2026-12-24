class_name SkillGrid
extends RefCounted

enum Effect { MAX_HP, MAX_MP, STRENGTH, DEFENSE, AGILITY, LUCK, TACTIC_SLOT, ITEM_CAPACITY, INFUSION_SLOT, WEAPON_POWER, MAGIC_STRENGTH, SPELL, TECHNIQUE }

const PORTRAIT_POSITION := Vector2i.ZERO
const NEIGHBOR_OFFSETS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]

const JOBS: Array[Dictionary] = [
	{"id": &"knight", "name": "Knight", "weapon": "One-handed sword", "pow": 12, "range": 2.5, "magic": 0},
	{"id": &"two_handed_sword", "name": "Two-handed sword", "weapon": "Two-handed sword", "pow": 16, "range": 3.0, "magic": 0},
	{"id": &"archer", "name": "Archer", "weapon": "Bow", "pow": 9, "range": 12.0, "magic": 0},
	{"id": &"green_mage", "name": "Green Mage", "weapon": "Rod", "pow": 4, "range": 2.5, "magic": 5},
	{"id": &"blue_mage", "name": "Blue Mage", "weapon": "Orb", "pow": 3, "range": 2.5, "magic": 5},
	{"id": &"red_mage", "name": "Red Mage", "weapon": "Staff", "pow": 7, "range": 2.5, "magic": 5},
]

const SPELLS: Dictionary = {
	&"green_mage": [
		[&"terra", 2], [&"terris", 4], [&"terara", 4], [&"terrom", 8],
		[&"aqua", 2], [&"aquis", 4], [&"aquara", 4], [&"aquom", 8],
		[&"cure", 2], [&"curara", 4], [&"curom", 8], [&"shell", 3], [&"arise", 4],
	],
	&"blue_mage": [
		[&"gale", 2], [&"galis", 4], [&"galara", 4], [&"galom", 8],
		[&"frost", 2], [&"frostis", 4], [&"frostara", 4], [&"frostom", 8],
		[&"darkness", 3], [&"sleep", 4],
	],
	&"red_mage": [
		[&"bolt", 2], [&"boltis", 4], [&"boltara", 4], [&"boltom", 8],
		[&"pyre", 2], [&"pyris", 4], [&"pyrara", 4], [&"pyrom", 8],
		[&"astra", 2], [&"astris", 4], [&"astrara", 4], [&"astrom", 8],
	],
}

const OUTER_EDGE_SPELLS: Dictionary = {
	&"green_mage": [&"terara", &"terrom", &"aquara", &"aquom", &"curom"],
	&"blue_mage": [&"galara", &"galom", &"frostara", &"frostom"],
	&"red_mage": [&"boltara", &"boltom", &"pyrara", &"pyrom", &"astrara", &"astrom"],
}

const CORE_NODES: Array[Dictionary] = [
	{"id": &"hp_1", "position": Vector2i(1, 0), "effect": Effect.MAX_HP, "amount": 10, "cost": 2},
	{"id": &"mp_1", "position": Vector2i(1, -1), "effect": Effect.MAX_MP, "amount": 5, "cost": 2},
	{"id": &"str_1", "position": Vector2i(0, -1), "effect": Effect.STRENGTH, "amount": 2, "cost": 2},
	{"id": &"def_1", "position": Vector2i(-1, 0), "effect": Effect.DEFENSE, "amount": 2, "cost": 2},
	{"id": &"agl_1", "position": Vector2i(-1, 1), "effect": Effect.AGILITY, "amount": 2, "cost": 2},
	{"id": &"lck_1", "position": Vector2i(0, 1), "effect": Effect.LUCK, "amount": 2, "cost": 2},
	{"id": &"hp_2", "position": Vector2i(2, 0), "effect": Effect.MAX_HP, "amount": 10, "cost": 2},
	{"id": &"mp_2", "position": Vector2i(2, -1), "effect": Effect.MAX_MP, "amount": 5, "cost": 2},
	{"id": &"str_2", "position": Vector2i(2, -2), "effect": Effect.STRENGTH, "amount": 2, "cost": 2},
	{"id": &"def_2", "position": Vector2i(1, -2), "effect": Effect.DEFENSE, "amount": 2, "cost": 2},
	{"id": &"tactic_1", "position": Vector2i(0, -2), "effect": Effect.TACTIC_SLOT, "amount": 1, "cost": 3},
	{"id": &"tactic_2", "position": Vector2i(-1, -1), "effect": Effect.TACTIC_SLOT, "amount": 1, "cost": 3},
	{"id": &"tactic_3", "position": Vector2i(-2, 0), "effect": Effect.TACTIC_SLOT, "amount": 1, "cost": 3},
	{"id": &"tactic_4", "position": Vector2i(-2, 1), "effect": Effect.TACTIC_SLOT, "amount": 1, "cost": 3},
	{"id": &"tactic_5", "position": Vector2i(-2, 2), "effect": Effect.TACTIC_SLOT, "amount": 1, "cost": 3},
	{"id": &"potion_capacity", "position": Vector2i(-1, 2), "effect": Effect.ITEM_CAPACITY, "item_id": &"potion", "amount": 1, "cost": 3},
	{"id": &"hi_potion_capacity", "position": Vector2i(0, 2), "effect": Effect.ITEM_CAPACITY, "item_id": &"hi_potion", "amount": 1, "cost": 3},
	{"id": &"revive_capacity", "position": Vector2i(1, 1), "effect": Effect.ITEM_CAPACITY, "item_id": &"revive", "amount": 1, "cost": 3},
]

static var _job_node_cache: Dictionary = {}

static func core_nodes() -> Array[Dictionary]:
	return CORE_NODES.duplicate(true)

static func core_node(id: StringName) -> Dictionary:
	for node in CORE_NODES:
		if node["id"] == id:
			return node.duplicate(true)
	return {}

static func is_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return b - a in NEIGHBOR_OFFSETS

static func is_job(id: StringName) -> bool:
	for job in JOBS:
		if job["id"] == id:
			return true
	return false

static func job_definition(id: StringName) -> Dictionary:
	for job in JOBS:
		if job["id"] == id:
			return job.duplicate(true)
	return {}

static func job_nodes(job_id: StringName, slot: int) -> Array[Dictionary]:
	if not is_job(job_id) or slot not in [1, 2]:
		push_error("Invalid job grid: %s, slot %d" % [job_id, slot])
		return []
	var cache_key := "%s:%d" % [job_id, slot]
	if _job_node_cache.has(cache_key):
		return _job_node_cache[cache_key].duplicate(true)

	var positions: Array[Vector2i] = []
	for ring in range(3, 6):
		for q in range(-ring, ring + 1):
			for r in range(-ring, ring + 1):
				if maxi(maxi(absi(q), absi(r)), absi(q + r)) != ring:
					continue
				var horizontal := 2 * q + r
				var left := horizontal < 0 or (horizontal == 0 and r < 0)
				if left == (slot == 1):
					positions.append(Vector2i(q, r))

	var content: Array[Dictionary] = []
	if SPELLS.has(job_id):
		for spell in SPELLS[job_id]:
			content.append({"key": "spell_%s" % spell[0], "effect": Effect.SPELL, "spell_id": spell[0], "amount": 1, "cost": spell[1]})
		_append_nodes(content, "mp", Effect.MAX_MP, 5, 4)
		_append_nodes(content, "agl", Effect.AGILITY, 2, 3)
		_append_nodes(content, "lck", Effect.LUCK, 2, 3)
		_append_nodes(content, "hp", Effect.MAX_HP, 10, 1)
		_append_nodes(content, "def", Effect.DEFENSE, 2, 1)
		_append_nodes(content, "magic", Effect.MAGIC_STRENGTH, 2, 33 - content.size())
	else:
		_append_nodes(content, "hp", Effect.MAX_HP, 10, 6)
		_append_nodes(content, "str", Effect.STRENGTH, 2, 4)
		_append_nodes(content, "def", Effect.DEFENSE, 2, 4)
		_append_nodes(content, "agl", Effect.AGILITY, 2, 2)
		_append_nodes(content, "mp", Effect.MAX_MP, 5, 1)
		_append_nodes(content, "lck", Effect.LUCK, 2, 1)
		_append_nodes(content, "weapon", Effect.WEAPON_POWER, 2, 13)
		for technique in TechniqueBook.TECHNIQUES:
			if technique["job"] == job_id:
				content.append({"key": "technique_%s" % technique["id"], "effect": Effect.TECHNIQUE, "technique_id": technique["id"], "amount": 1, "cost": 3})
	if OUTER_EDGE_SPELLS.has(job_id):
		_move_outer_edge_spells(content, job_id, positions)
	_append_nodes(content, "slot", Effect.INFUSION_SLOT, 1, 3, 3)

	var nodes: Array[Dictionary] = []
	for index in range(content.size()):
		var node := content[index]
		node["id"] = StringName("%d_%s_%s" % [slot, job_id, node["key"]])
		node["position"] = positions[index]
		node["job_id"] = job_id
		node.erase("key")
		nodes.append(node)
	_job_node_cache[cache_key] = nodes
	return nodes.duplicate(true)

static func _move_outer_edge_spells(content: Array[Dictionary], job_id: StringName, positions: Array[Vector2i]) -> void:
	var outer_magic_indices: Array[int] = []
	for index in range(content.size()):
		var position := positions[index]
		var ring := maxi(maxi(absi(position.x), absi(position.y)), absi(position.x + position.y))
		if ring == 5 and content[index]["effect"] == Effect.MAGIC_STRENGTH:
			outer_magic_indices.append(index)

	var outer_index := 0
	for spell_id in OUTER_EDGE_SPELLS[job_id]:
		var spell_index := -1
		for index in range(content.size()):
			if content[index].get("spell_id") == spell_id:
				spell_index = index
				break
		if spell_index == -1 or outer_index >= outer_magic_indices.size():
			push_error("Could not place outer-edge spell %s for %s" % [spell_id, job_id])
			return
		var magic_index := outer_magic_indices[outer_index]
		var spell_node := content[spell_index]
		content[spell_index] = content[magic_index]
		content[magic_index] = spell_node
		outer_index += 1

static func _append_nodes(nodes: Array[Dictionary], key: String, effect: Effect, amount: int, count: int, cost: int = 2) -> void:
	for index in range(count):
		nodes.append({"key": "%s_%d" % [key, index + 1], "effect": effect, "amount": amount, "cost": cost})
