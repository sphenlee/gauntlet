extends RefCounted

const EFFECTS := [
	{"id": &"shell", "icon": GoIconSet.SHIELD_CHECK, "tooltip": "Shell: increased defense"},
	{"id": &"darkness", "icon": GoIconSet.EYE_OFF, "tooltip": "Darkness: weapon attacks miss"},
	{"id": &"sleep", "icon": GoIconLibrary.ZZZ, "tooltip": "Sleep: movement and charging paused"},
	{"id": &"weakened", "icon": GoIconLibrary.SWORD_OFF, "tooltip": "Weakened: reduced attack power"},
	{"id": &"pinned", "icon": GoIconLibrary.CLOCK_PAUSE, "tooltip": "Pinned: reduced charge speed"},
]

static func active(entity: Node) -> Array[StringName]:
	var result: Array[StringName] = []
	if entity is PlayerCharacter:
		if entity.shell_remaining > 0.0:
			result.append(&"shell")
	elif entity is Enemy:
		if entity.darkness_remaining > 0.0:
			result.append(&"darkness")
		if entity.sleep_remaining > 0.0:
			result.append(&"sleep")
		if entity.weakened_remaining > 0.0:
			result.append(&"weakened")
		if entity.pinned_remaining > 0.0:
			result.append(&"pinned")
	return result
