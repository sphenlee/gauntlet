class_name CombatDamage
extends RefCounted

enum Affinity { NEUTRAL, RESISTANT, WEAK, IMMUNE, ABSORB }

const ELEMENTS: Array[StringName] = [&"earth", &"water", &"lightning", &"fire", &"air", &"ice"]

static func apply_critical(amount: int, critical: bool) -> int:
	if critical and amount > 0:
		return int(floor(amount * 1.5))
	return amount

static func resolve(power: float, defense: float, defense_factor: float, elements: Array[StringName], affinities: Dictionary[StringName, int]) -> int:
	var magnitude := maxf(1.0, power - defense * defense_factor)
	var multiplier := 1.0
	var seen: Dictionary[StringName, bool] = {}
	for element in elements:
		if seen.has(element):
			continue
		seen[element] = true
		match affinities.get(element, Affinity.NEUTRAL):
			Affinity.RESISTANT: multiplier *= 0.5
			Affinity.WEAK: multiplier *= 1.5
			Affinity.IMMUNE: return 0
			Affinity.ABSORB: multiplier *= -1.0
	var result := magnitude * multiplier
	if result == 0.0:
		return 0
	var rounded := maxi(1, int(floor(absf(result))))
	return -rounded if result < 0.0 else rounded
