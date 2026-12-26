extends HBoxContainer

const StatusIcons = preload("res://scripts/ui/status_icons.gd")

var active_effects: Array[StringName] = []
var icons: Dictionary = {}

func _init(icon_size: int = 24) -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 2)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	for effect in StatusIcons.EFFECTS:
		var icon := GoUi.icons().node(effect["icon"], icon_size)
		icon.name = String(effect["id"])
		icon.tooltip_text = effect["tooltip"]
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
		icon.visible = false
		add_child(icon)
		icons[effect["id"]] = icon

func update_effects(entity: Node) -> bool:
	var effects := StatusIcons.active(entity)
	if effects == active_effects:
		return false
	active_effects = effects
	visible = not effects.is_empty()
	for id in icons:
		icons[id].visible = id in active_effects
	return true
