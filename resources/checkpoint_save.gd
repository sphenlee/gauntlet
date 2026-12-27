class_name CheckpointSave
extends RefCounted

const VERSION := 5
const SLOT_COUNT := 10
const CHARACTER_IDS := ["hero", "warrior", "mage"]
const STAT_FIELDS := ["max_hp", "max_mp", "strength", "magic", "defense", "agility", "luck"]
const GROWTH_FIELDS := ["growth_hp", "growth_mp", "growth_str", "growth_mag", "growth_def", "growth_agl", "growth_lck"]
const CONDITIONS := {
	"none": Tactic.Condition.NONE,
	"enemy_any": Tactic.Condition.ENEMY_ANY,
	"enemy_closest": Tactic.Condition.ENEMY_CLOSEST,
	"enemy_leader_target": Tactic.Condition.ENEMY_LEADER_TARGET,
	"enemy_hp_lt_50": Tactic.Condition.ENEMY_HP_LT_50,
	"enemy_clustered": Tactic.Condition.ENEMY_CLUSTERED,
	"enemy_weak_to_earth": Tactic.Condition.ENEMY_WEAK_TO_EARTH,
	"enemy_weak_to_water": Tactic.Condition.ENEMY_WEAK_TO_WATER,
	"enemy_weak_to_lightning": Tactic.Condition.ENEMY_WEAK_TO_LIGHTNING,
	"enemy_weak_to_fire": Tactic.Condition.ENEMY_WEAK_TO_FIRE,
	"enemy_weak_to_air": Tactic.Condition.ENEMY_WEAK_TO_AIR,
	"enemy_weak_to_ice": Tactic.Condition.ENEMY_WEAK_TO_ICE,
	"enemy_vulnerable_to_earth": Tactic.Condition.ENEMY_VULNERABLE_TO_EARTH,
	"enemy_vulnerable_to_water": Tactic.Condition.ENEMY_VULNERABLE_TO_WATER,
	"enemy_vulnerable_to_lightning": Tactic.Condition.ENEMY_VULNERABLE_TO_LIGHTNING,
	"enemy_vulnerable_to_fire": Tactic.Condition.ENEMY_VULNERABLE_TO_FIRE,
	"enemy_vulnerable_to_air": Tactic.Condition.ENEMY_VULNERABLE_TO_AIR,
	"enemy_vulnerable_to_ice": Tactic.Condition.ENEMY_VULNERABLE_TO_ICE,
	"enemy_highest_hp": Tactic.Condition.ENEMY_HIGHEST_HP,
	"enemy_lowest_hp": Tactic.Condition.ENEMY_LOWEST_HP,
	"enemy_highest_def": Tactic.Condition.ENEMY_HIGHEST_DEF,
	"enemy_sleeping": Tactic.Condition.ENEMY_SLEEPING,
	"enemy_blinded": Tactic.Condition.ENEMY_BLINDED,
	"enemy_not_sleeping": Tactic.Condition.ENEMY_NOT_SLEEPING,
	"ally_ko": Tactic.Condition.ALLY_KO,
	"ally_hp_lt_75": Tactic.Condition.ALLY_HP_LT_75,
	"ally_hp_lt_50": Tactic.Condition.ALLY_HP_LT_50,
	"ally_any": Tactic.Condition.ALLY_ANY,
}
const ACTIONS := {
	"none": Tactic.Action.NONE,
	"attack": Tactic.Action.ATTACK,
	"item_potion": Tactic.Action.ITEM_POTION,
	"item_hi_potion": Tactic.Action.ITEM_HI_POTION,
	"item_revive": Tactic.Action.ITEM_REVIVE,
}
const SPELL_PREFIX := "spell_"
const TECHNIQUE_PREFIX := "technique_"
const LEGACY_ACTIONS := {"spell_fire": "spell_pyre"}
const ITEM_BASE := {"potion": 3, "hi_potion": 1, "revive": 1}
const MAX_NUMBER := 1000000
const LEGACY_MAGIC_NODES := {&"green_mage": 8, &"blue_mage": 11, &"red_mage": 9}

var directory: String

func _init(p_directory: String = "user://saves") -> void:
	directory = p_directory

func slot_path(slot: int) -> String:
	return directory.path_join("slot_%02d.json" % slot)

func read_slot(slot: int) -> Dictionary:
	if slot < 1 or slot > SLOT_COUNT:
		return _error("Invalid slot number")
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return {"ok": false, "empty": true, "error": ""}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _error("Cannot read %s: %s" % [path, error_string(FileAccess.get_open_error())])
	var parser := JSON.new()
	var parse_error := parser.parse(file.get_as_text())
	if parse_error != OK:
		return _error("JSON line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
	return validate(parser.data)

func write_slot(slot: int, data: Dictionary) -> Dictionary:
	if slot < 1 or slot > SLOT_COUNT:
		return _error("Invalid slot number")
	var validated := validate(data)
	if not validated["ok"]:
		return validated
	var dir_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	if dir_error != OK:
		return _error("Cannot create save directory: %s" % error_string(dir_error))
	var path := slot_path(slot)
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return _error("Cannot write %s: %s" % [temporary, error_string(FileAccess.get_open_error())])
	file.store_string(JSON.stringify(data, "\t") + "\n")
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		return _error("Cannot finish writing %s: %s" % [temporary, error_string(write_error)])
	var rename_error := DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path))
	if rename_error != OK:
		return _error("Cannot replace %s: %s" % [path, error_string(rename_error)])
	return {"ok": true}

func capture(arena_stage: int, leader_index: int, party: Array[PlayerCharacter], items: Dictionary, infusion_inventory: InfusionInventory = null) -> Dictionary:
	var characters: Array[Dictionary] = []
	for index in range(party.size()):
		var member := party[index]
		var stats := member.stats
		var base := {}
		for field in STAT_FIELDS:
			base[field] = stats.get(field)
		for id in stats.learned_skill_ids:
			var node := stats._skill_node(id)
			if node.is_empty():
				continue
			var stat_field := _stat_field(node["effect"])
			if not stat_field.is_empty():
				base[stat_field] -= node["amount"]
		var growth := {}
		for field in GROWTH_FIELDS:
			growth[field] = stats.get(field)
		var tactics: Array[Dictionary] = []
		for tactic in member.tactics:
			tactics.append({
				"enabled": tactic.enabled,
				"condition": CONDITIONS.find_key(tactic.condition),
				"action": _action_key(tactic),
			})
		var learned: Array[String] = []
		for id in stats.learned_skill_ids:
			learned.append(String(id))
		var equipped: Array[String] = []
		for id in stats.equipped_infusions:
			equipped.append(String(id))
		characters.append({
			"id": CHARACTER_IDS[index], "level": stats.level, "experience": stats.experience,
			"skill_points": stats.skill_points, "base_stats": base, "growth": growth,
			"current_hp": stats.current_hp, "current_mp": stats.current_mp,
			"primary_job": String(stats.primary_job), "secondary_job": String(stats.secondary_job),
			"learned_nodes": learned, "tactics": tactics,
			"equipped_infusions": equipped,
		})
	var stock := {}
	for item_id in ITEM_BASE:
		stock[item_id] = items[item_id]["count"]
	var inventory := {}
	if infusion_inventory != null:
		for id in InfusionInventory.all_ids():
			inventory[String(id)] = infusion_inventory.get_count(id)
	return {"version": VERSION, "arena": arena_stage, "leader": CHARACTER_IDS[leader_index], "characters": characters, "items": stock, "infusions": inventory}

func validate(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return _error("Save root must be an object")
	if not _integer_in(data.get("version"), 1, VERSION):
		return _error("version must be between 1 and %d" % VERSION)
	if not _integer_in(data.get("arena"), 1, MAX_NUMBER):
		return _error("arena must be a positive integer")
	if not data.get("leader") is String or data["leader"] not in CHARACTER_IDS:
		return _error("leader must be a known character ID")
	var entries: Variant = data.get("characters")
	if not entries is Array or entries.size() != CHARACTER_IDS.size():
		return _error("characters must contain exactly three characters in party order")
	var restored: Array[Dictionary] = []
	var totals := ITEM_BASE.duplicate()
	for index in range(CHARACTER_IDS.size()):
		var result := _validate_character(entries[index], index, int(data["version"]))
		if not result["ok"]:
			return result
		restored.append(result)
		var stats: CharacterStats = result["stats"]
		for item_id in ITEM_BASE:
			totals[item_id] += stats.item_capacity_bonus(StringName(item_id))
	var leader_index: int = CHARACTER_IDS.find(data["leader"])
	if restored[leader_index]["stats"].current_hp <= 0:
		return _error("leader must have positive current_hp")
	if not data.get("items") is Dictionary:
		return _error("items must be an object")
	var stock := {}
	for item_id in ITEM_BASE:
		var value: Variant = data["items"].get(item_id)
		if not _integer_in(value, 0, totals[item_id]):
			return _error("items.%s must be between 0 and %d" % [item_id, totals[item_id]])
		stock[item_id] = int(value)
	var infusion_stock: Dictionary = {}
	var infusions: Variant = data.get("infusions", {})
	if not infusions is Dictionary:
		return _error("infusions must be an object")
	for id in InfusionInventory.all_ids():
		var value: Variant = infusions.get(String(id), 0)
		if not _integer_in(value, 0, MAX_NUMBER):
			return _error("infusions.%s must be an integer between 0 and %d" % [String(id), MAX_NUMBER])
		infusion_stock[String(id)] = int(value)
	return {"ok": true, "arena": int(data["arena"]), "leader_index": leader_index, "characters": restored, "items": stock, "infusions": infusion_stock}

func _validate_character(entry: Variant, index: int, version: int) -> Dictionary:
	var path := "characters[%d]" % index
	if not entry is Dictionary or entry.get("id") != CHARACTER_IDS[index]:
		return _error("%s.id must be %s" % [path, CHARACTER_IDS[index]])
	for field in ["level", "experience", "skill_points", "current_hp", "current_mp"]:
		var minimum := 1 if field == "level" else 0
		if not _integer_in(entry.get(field), minimum, MAX_NUMBER):
			return _error("%s.%s must be an integer between %d and %d" % [path, field, minimum, MAX_NUMBER])
	if not entry.get("base_stats") is Dictionary or not entry.get("growth") is Dictionary:
		return _error("%s requires base_stats and growth objects" % path)
	var stats := CharacterStats.new()
	stats.character_name = CHARACTER_IDS[index].capitalize()
	stats.level = int(entry["level"])
	stats.experience = int(entry["experience"])
	stats.skill_points = int(entry["skill_points"])
	if stats.experience >= stats.exp_to_next_level():
		return _error("%s.experience must be below the next level threshold" % path)
	for field in STAT_FIELDS:
		var minimum := 1 if field == "max_hp" else 0
		var value: Variant = entry["base_stats"].get(field)
		if version == 1 and field == "magic" and not entry["base_stats"].has(field):
			var defaults: Dictionary = CharacterStats.MAGIC_DEFAULTS[stats.character_name]
			value = mini(MAX_NUMBER, defaults["base"] + (stats.level - 1) * defaults["growth"])
		if not _integer_in(value, minimum, MAX_NUMBER):
			return _error("%s.base_stats.%s must be an integer between %d and %d" % [path, field, minimum, MAX_NUMBER])
		stats.set(field, int(value))
	for field in GROWTH_FIELDS:
		var value: Variant = entry["growth"].get(field)
		if version == 1 and field == "growth_mag" and not entry["growth"].has(field):
			value = CharacterStats.MAGIC_DEFAULTS[stats.character_name]["growth"]
		if not _integer_in(value, 0, MAX_NUMBER):
			return _error("%s.growth.%s must be a nonnegative integer" % [path, field])
		stats.set(field, int(value))
	for slot in [1, 2]:
		var key := "primary_job" if slot == 1 else "secondary_job"
		var job: Variant = entry.get(key)
		if not job is String:
			return _error("%s.%s must be a job ID or an empty string" % [path, key])
		if not job.is_empty() and stats.select_job(slot, StringName(job)) != CharacterStats.JobResult.OK:
			return _error("%s.%s is invalid for this level or other job" % [path, key])
	var learned: Variant = entry.get("learned_nodes")
	if not learned is Array:
		return _error("%s.learned_nodes must be an array" % path)
	var seen: Array[String] = []
	var retired_tactics := 0
	for id in learned:
		if not id is String or id.is_empty():
			return _error("%s.learned_nodes must contain nonempty IDs" % path)
		if id in seen:
			return _error("%s.learned_nodes contains an unknown or duplicate node: %s" % [path, id])
		seen.append(id)
		if version < 3:
			var refund := _legacy_retired_node_cost(stats, id)
			if refund > 0:
				if stats.skill_points + refund > MAX_NUMBER:
					return _error("%s.skill_points exceeds the maximum after migration" % path)
				stats.skill_points += refund
				if id in ["tactic_4", "tactic_5"]:
					retired_tactics += 1
				continue
		var node := stats._skill_node(StringName(id))
		if node.is_empty() or node["effect"] == SkillGrid.Effect.TECHNIQUE_PLACEHOLDER:
			return _error("%s.learned_nodes contains an unknown or duplicate node: %s" % [path, id])
		if version < 3 and (node["effect"] == SkillGrid.Effect.MAGIC or (node.has("job_id") and node["effect"] == SkillGrid.Effect.TACTIC_SLOT)):
			return _error("%s.learned_nodes contains an unknown or duplicate node: %s" % [path, id])
		stats.learned_skill_ids.append(StringName(id))
		var field := _stat_field(node["effect"])
		if not field.is_empty():
			stats.set(field, stats.get(field) + node["amount"])
	var slot_nodes := 0
	for slot in [1, 2]:
		for node in stats._selected_job_nodes(slot):
			if node["effect"] == SkillGrid.Effect.INFUSION_SLOT and node["id"] in stats.learned_skill_ids:
				slot_nodes += 1
	if slot_nodes > 3:
		return _error("%s.learned_nodes exceeds the five-slot weapon limit" % path)
	var equipped: Variant = entry.get("equipped_infusions", []) if version >= 4 else []
	if not equipped is Array:
		return _error("%s.equipped_infusions must be an array" % path)
	if equipped.size() > stats.infusion_slot_count():
		return _error("%s.equipped_infusions exceeds the weapon slot limit" % path)
	stats.equipped_infusions.clear()
	for value in equipped:
		if not value is String:
			return _error("%s.equipped_infusions contains an unknown infusion" % path)
		if value != "" and InfusionInventory.tier_of(StringName(value)) == 0:
			return _error("%s.equipped_infusions contains an unknown infusion" % path)
		stats.equipped_infusions.append(StringName(value))
	while stats.equipped_infusions.size() < stats.infusion_slot_count():
		stats.equipped_infusions.append(&"")
	stats.current_hp = int(entry["current_hp"])
	stats.current_mp = int(entry["current_mp"])
	if stats.current_hp > stats.max_hp or stats.current_mp > stats.max_mp:
		return _error("%s current HP/MP exceeds the derived maximum" % path)
	var regen_progress: Variant = entry.get("mp_regen_progress", 0.0)
	if not (regen_progress is int or regen_progress is float) or not is_finite(float(regen_progress)) or regen_progress < 0.0 or regen_progress >= 1.0:
		return _error("%s.mp_regen_progress must be a number from 0 inclusive to 1 exclusive" % path)
	var rows: Variant = entry.get("tactics")
	var required_rows := stats.tactic_slot_count() + retired_tactics
	if not rows is Array or rows.size() < required_rows or rows.size() > 10:
		return _error("%s.tactics must contain %d to 10 rows" % [path, required_rows])
	var tactics: Array[Tactic] = []
	for row_index in range(rows.size()):
		var row: Variant = rows[row_index]
		if not row is Dictionary or not row.get("enabled") is bool:
			return _error("%s.tactics[%d] must have an enabled boolean" % [path, row_index])
		var condition: Variant = row.get("condition")
		var action: Variant = row.get("action")
		if action is String:
			action = LEGACY_ACTIONS.get(action, action)
		var spell_id := StringName(String(action).trim_prefix(SPELL_PREFIX)) if action is String and action.begins_with(SPELL_PREFIX) else &""
		var technique_id := StringName(String(action).trim_prefix(TECHNIQUE_PREFIX)) if action is String and action.begins_with(TECHNIQUE_PREFIX) else &""
		var known_action: bool = action is String and (ACTIONS.has(action) or (spell_id != &"" and not SpellBook.definition(spell_id).is_empty()) or (technique_id != &"" and not TechniqueBook.definition(technique_id).is_empty()))
		if not condition is String or not CONDITIONS.has(condition) or not known_action:
			return _error("%s.tactics[%d] has an unknown condition or action" % [path, row_index])
		var tactic := Tactic.new()
		tactic.enabled = row["enabled"]
		tactic.condition = CONDITIONS[condition]
		if spell_id != &"":
			tactic.action = Tactic.Action.SPELL
			tactic.spell_id = spell_id
		elif technique_id != &"":
			tactic.action = Tactic.Action.TECHNIQUE
			tactic.spell_id = technique_id
		else:
			tactic.action = ACTIONS[action]
		tactics.append(tactic)
	if version < 3:
		tactics.resize(stats.tactic_slot_count())
	return {"ok": true, "stats": stats, "tactics": tactics}

static func _legacy_retired_node_cost(stats: CharacterStats, id: String) -> int:
	if id in ["tactic_4", "tactic_5"]:
		return 3
	for slot in [1, 2]:
		var job := stats._selected_job(slot)
		if job == &"":
			continue
		if LEGACY_MAGIC_NODES.has(job):
			var remaining := int(LEGACY_MAGIC_NODES[job]) - 5
			for index in range(remaining + 1, int(LEGACY_MAGIC_NODES[job]) + 1):
				if id == "%d_%s_magic_%d" % [slot, job, index]:
					return 2
		else:
			for index in range(5, 14):
				if id == "%d_%s_weapon_%d" % [slot, job, index]:
					return 2
	return 0

static func _integer_in(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value)) and value >= minimum and value <= maximum

static func _stat_field(effect: int) -> String:
	match effect:
		SkillGrid.Effect.MAX_HP: return "max_hp"
		SkillGrid.Effect.MAX_MP: return "max_mp"
		SkillGrid.Effect.STRENGTH: return "strength"
		SkillGrid.Effect.MAGIC: return "magic"
		SkillGrid.Effect.DEFENSE: return "defense"
		SkillGrid.Effect.AGILITY: return "agility"
		SkillGrid.Effect.LUCK: return "luck"
	return ""

static func _error(message: String) -> Dictionary:
	return {"ok": false, "empty": false, "error": message}

static func _action_key(tactic: Tactic) -> String:
	if tactic.is_spell():
		return SPELL_PREFIX + String(tactic.spell_id)
	if tactic.action == Tactic.Action.TECHNIQUE:
		return TECHNIQUE_PREFIX + String(tactic.spell_id)
	return ACTIONS.find_key(tactic.action)
