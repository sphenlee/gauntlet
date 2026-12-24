class_name TacticsEngine

# Evaluates a character's tactic list and returns an action to perform.
# Returns a Dictionary: { "action": String, "target": Node3D, "charge_time": float }
# Returns empty Dictionary if no tactic matched.

static func evaluate(character: PlayerCharacter, tactics: Array[Tactic], party: Array[PlayerCharacter], enemies: Array[Enemy], leader: PlayerCharacter, items: Dictionary) -> Dictionary:
	for tactic in tactics:
		if not tactic.enabled:
			continue
		if tactic.condition == Tactic.Condition.NONE or tactic.action == Tactic.Action.NONE:
			continue

		var candidates = _resolve_condition(character, tactic, party, enemies, leader)

		# Check implicit conditions on each candidate, pick first valid
		for target in candidates:
			if is_target_reserved(target, character, party):
				continue
			if _check_action_implicit(tactic.action, target, items, character, tactic.spell_id, enemies):
				return _build_action(tactic.action, target, tactic.spell_id)

	return {}

static func is_target_reserved(target: Node3D, character: PlayerCharacter, party: Array[PlayerCharacter]) -> bool:
	for member in party:
		if not is_instance_valid(member) or member == character or member.state != PlayerCharacter.State.CHARGING:
			continue
		if member.charge_target == target and _is_healing_action(member.charge_action):
			return true
	return false

static func _is_healing_action(action: String) -> bool:
	if action in ["item:potion", "item:hi_potion", "item:revive"]:
		return true
	if action.begins_with("magic:"):
		var spell := SpellBook.definition(StringName(action.trim_prefix("magic:")))
		return spell.get("effect") in [&"heal", &"revive"]
	return false

static func _resolve_condition(character: PlayerCharacter, tactic: Tactic, party: Array[PlayerCharacter], enemies: Array[Enemy], leader: PlayerCharacter) -> Array[Node3D]:
	var candidates: Array[Node3D] = []

	if Tactic.WEAKNESS_ELEMENTS.has(tactic.condition):
		var element: StringName = Tactic.WEAKNESS_ELEMENTS[tactic.condition]
		for enemy in _alive_enemies(enemies):
			if enemy.affinities.get(element, CombatDamage.Affinity.NEUTRAL) == CombatDamage.Affinity.WEAK:
				candidates.append(enemy)
		return candidates

	if Tactic.VULNERABLE_ELEMENTS.has(tactic.condition):
		var element: StringName = Tactic.VULNERABLE_ELEMENTS[tactic.condition]
		for enemy in _alive_enemies(enemies):
			var affinity: int = enemy.affinities.get(element, CombatDamage.Affinity.NEUTRAL)
			if affinity in [CombatDamage.Affinity.NEUTRAL, CombatDamage.Affinity.WEAK, CombatDamage.Affinity.RESISTANT]:
				candidates.append(enemy)
		return candidates

	match tactic.condition:
		Tactic.Condition.ENEMY_ANY:
			# All alive enemies, shuffled
			for enemy in _alive_enemies(enemies):
				candidates.append(enemy)
			candidates.shuffle()

		Tactic.Condition.ENEMY_CLOSEST:
			# All alive enemies, sorted by distance
			for enemy in _alive_enemies(enemies):
				candidates.append(enemy)
			candidates.sort_custom(func(a, b): return character.global_position.distance_to(a.global_position) < character.global_position.distance_to(b.global_position))

		Tactic.Condition.ENEMY_LEADER_TARGET:
			if leader and is_instance_valid(leader):
				var leader_target := leader.last_enemy_target
				if is_instance_valid(leader_target):
					if leader_target.state != Enemy.State.DEAD:
						candidates.append(leader_target)

		Tactic.Condition.ENEMY_HP_LT_50:
			for enemy in _alive_enemies(enemies):
				if enemy.stats.current_hp * 2 < enemy.stats.max_hp:
					candidates.append(enemy)
			candidates.sort_custom(func(a, b): return float(a.stats.current_hp) / a.stats.max_hp < float(b.stats.current_hp) / b.stats.max_hp)

		Tactic.Condition.ENEMY_HIGHEST_HP, Tactic.Condition.ENEMY_LOWEST_HP:
			var selected: Enemy = null
			for enemy in _alive_enemies(enemies):
				if (selected == null
						or (tactic.condition == Tactic.Condition.ENEMY_HIGHEST_HP and enemy.stats.current_hp > selected.stats.current_hp)
						or (tactic.condition == Tactic.Condition.ENEMY_LOWEST_HP and enemy.stats.current_hp < selected.stats.current_hp)):
					selected = enemy
			if selected != null:
				candidates.append(selected)

		Tactic.Condition.ENEMY_HIGHEST_DEF:
			var selected: Enemy = null
			for enemy in _alive_enemies(enemies):
				if selected == null or enemy.stats.defense > selected.stats.defense:
					selected = enemy
			if selected != null:
				candidates.append(selected)

		Tactic.Condition.ENEMY_SLEEPING, Tactic.Condition.ENEMY_BLINDED, Tactic.Condition.ENEMY_NOT_SLEEPING:
			for enemy in _alive_enemies(enemies):
				if ((tactic.condition == Tactic.Condition.ENEMY_SLEEPING and enemy.sleep_remaining > 0.0)
						or (tactic.condition == Tactic.Condition.ENEMY_BLINDED and enemy.darkness_remaining > 0.0)
						or (tactic.condition == Tactic.Condition.ENEMY_NOT_SLEEPING and enemy.sleep_remaining <= 0.0)):
					candidates.append(enemy)

		Tactic.Condition.ENEMY_CLUSTERED:
			var alive := _alive_enemies(enemies)
			for enemy in alive:
				for other in alive:
					if other != enemy and enemy.global_position.distance_to(other.global_position) <= SpellBook.AREA_RADIUS:
						candidates.append(enemy)
						break

		Tactic.Condition.ALLY_KO:
			for member in party:
				if is_instance_valid(member) and member.state == PlayerCharacter.State.DEAD:
					candidates.append(member)

		Tactic.Condition.ALLY_HP_LT_75:
			candidates = _allies_below_hp_pct(party, 0.75)

		Tactic.Condition.ALLY_HP_LT_50:
			candidates = _allies_below_hp_pct(party, 0.50)

		Tactic.Condition.ALLY_ANY:
			for member in party:
				if is_instance_valid(member) and member.state != PlayerCharacter.State.DEAD:
					candidates.append(member)

	return candidates

static func _check_action_implicit(action: Tactic.Action, target: Node3D, items: Dictionary, character: PlayerCharacter, spell_id: StringName = &"", enemies: Array[Enemy] = []) -> bool:
	match action:
		Tactic.Action.ATTACK:
			# Can only attack enemies
			return target is Enemy and target.state != Enemy.State.DEAD

		Tactic.Action.ITEM_POTION, Tactic.Action.ITEM_HI_POTION:
			# Must have items left
			var item_id = Tactic.action_to_item_id(action)
			if items.has(item_id) and items[item_id]["count"] <= 0:
				return false
			# Can only use on alive party members
			if not target is PlayerCharacter:
				return false
			if target.state == PlayerCharacter.State.DEAD:
				return false
			# Don't heal if already at full HP
			if target.stats.current_hp >= target.stats.max_hp:
				return false
			return true

		Tactic.Action.ITEM_REVIVE:
			# Must have items left
			if items.has("revive") and items["revive"]["count"] <= 0:
				return false
			# Can only use on KOed party members
			if not target is PlayerCharacter:
				return false
			if target.state != PlayerCharacter.State.DEAD:
				return false
			return true

		Tactic.Action.SPELL:
			return _check_spell(spell_id, target, character)

		Tactic.Action.TECHNIQUE:
			return _check_technique(spell_id, target, character, enemies)

	return false

static func _build_action(action: Tactic.Action, target: Node3D, spell_id: StringName = &"") -> Dictionary:
	match action:
		Tactic.Action.ATTACK:
			return {"action": "attack", "target": target, "charge_time": PlayerCharacter.ATTACK_CHARGE_DURATION}
		Tactic.Action.ITEM_POTION:
			return {"action": "item:potion", "target": target, "charge_time": PlayerCharacter.ITEM_CHARGE_DURATION}
		Tactic.Action.ITEM_HI_POTION:
			return {"action": "item:hi_potion", "target": target, "charge_time": PlayerCharacter.ITEM_CHARGE_DURATION}
		Tactic.Action.ITEM_REVIVE:
			return {"action": "item:revive", "target": target, "charge_time": PlayerCharacter.ITEM_CHARGE_DURATION}
		Tactic.Action.SPELL:
			var spell := SpellBook.definition(spell_id)
			return {"action": "magic:" + String(spell_id), "target": target, "charge_time": float(spell["charge_time"])}
		Tactic.Action.TECHNIQUE:
			var technique := TechniqueBook.definition(spell_id)
			return {"action": "technique:" + String(spell_id), "target": target, "charge_time": float(technique["charge_time"])}
	return {}

# Range is deliberately not checked: out-of-range casts charge or approach.
static func _check_spell(spell_id: StringName, target: Node3D, character: PlayerCharacter) -> bool:
	var spell := SpellBook.definition(spell_id)
	if spell.is_empty() or not SpellBook.is_learned(character.stats, spell_id):
		return false
	if character.stats.current_mp < int(spell["mp_cost"]):
		return false
	return SpellBook.valid_target(spell, target, true)

static func _check_technique(id: StringName, target: Node3D, character: PlayerCharacter, enemies: Array[Enemy]) -> bool:
	var technique := TechniqueBook.definition(id)
	if technique.is_empty() or not TechniqueBook.is_learned(character.stats, id) or character.stats.current_mp < int(technique["mp_cost"]) or not TechniqueBook.valid_target(target):
		return false
	var enemy := target as Enemy
	match id:
		&"disrupting_strike": return enemy.state == Enemy.State.CHARGING
		&"weakening_strike": return enemy.weakened_remaining <= 0.0
		&"pinning_shot": return enemy.pinned_remaining <= 0.0
		&"sweeping_strike":
			for other in enemies:
				if other != enemy and TechniqueBook.valid_target(other) and enemy.global_position.distance_to(other.global_position) <= TechniqueBook.AREA_RADIUS:
					return true
			return false
	return true

static func _alive_enemies(enemies: Array[Enemy]) -> Array[Enemy]:
	var alive: Array[Enemy] = []
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.state != Enemy.State.DEAD and enemy.stats != null and enemy.stats.is_alive():
			alive.append(enemy)
	return alive


static func _allies_below_hp_pct(party: Array[PlayerCharacter], pct: float) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for member in party:
		if is_instance_valid(member) and member.state != PlayerCharacter.State.DEAD:
			if float(member.stats.current_hp) / float(member.stats.max_hp) < pct:
				result.append(member)
	return result
