class_name CharacterInfoPanel
extends PanelContainer

const HP_BAR_SIZE := Vector2(120, 18)

var party: Array[PlayerCharacter] = []
var rows: Array[PanelContainer] = []
var container: VBoxContainer
var selected_index: int = -1  # -1 = no selection

func setup(p_party: Array[PlayerCharacter]) -> void:
	GoStyle.style_hud_panel(self)
	container = VBoxContainer.new()
	container.add_theme_constant_override("separation", 4)
	add_child(container)
	party = p_party
	_build_rows()

func _build_rows() -> void:
	for child in container.get_children():
		child.queue_free()
	rows.clear()

	for character in party:
		var bg = PanelContainer.new()
		bg.name = "RowBG"
		var bg_style = StyleBoxFlat.new()
		bg_style.bg_color = Color(0, 0, 0, 0)  # Transparent by default
		bg_style.corner_radius_top_left = 4
		bg_style.corner_radius_top_right = 4
		bg_style.corner_radius_bottom_left = 4
		bg_style.corner_radius_bottom_right = 4
		bg.add_theme_stylebox_override("panel", bg_style)

		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.alignment = BoxContainer.ALIGNMENT_CENTER

		# Charge bar with overlaid text
		var charge_container = _make_bar_with_label(
			"ChargeBar", "ChargeLabel",
			1.0, 0.0,
			Vector2(100, 18),
			""
		)
		row.add_child(charge_container)

		var icon_size := int(HP_BAR_SIZE.y)
		var leader_slot := Control.new()
		leader_slot.custom_minimum_size = Vector2(icon_size, icon_size)
		leader_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(leader_slot)
		var leader_icon := GoUi.icons().node(GoIconSet.PLAY, icon_size)
		leader_icon.name = "LeaderIcon"
		leader_icon.visible = character.is_leader
		leader_slot.add_child(leader_icon)

		# Name
		var name_label = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_CAPTION))
		name_label.name = "NameLabel"
		name_label.text = character.stats.character_name
		name_label.custom_minimum_size = Vector2(80, 0)
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		SelectionChevron.attach(name_label)
		row.add_child(name_label)

		var status_slot := Control.new()
		status_slot.custom_minimum_size = Vector2(HP_BAR_SIZE.y, HP_BAR_SIZE.y)
		status_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		status_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(status_slot)

		var status_icons := preload("res://scripts/ui/status_icon_row.gd").new(int(HP_BAR_SIZE.y))
		status_icons.name = "StatusIcons"
		status_slot.add_child(status_icons)
		status_icons.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		# HP bar with overlaid text
		var hp_container = _make_bar_with_label(
			"HPBar", "HPLabel",
			character.stats.max_hp, character.stats.current_hp,
			HP_BAR_SIZE,
			"%d/%d" % [character.stats.current_hp, character.stats.max_hp]
		)
		row.add_child(hp_container)

		# MP bar with overlaid text
		var mp_container = _make_bar_with_label(
			"MPBar", "MPLabel",
			character.stats.max_mp, character.stats.current_mp,
			Vector2(100, 18),
			"%d/%d" % [character.stats.current_mp, character.stats.max_mp]
		)
		row.add_child(mp_container)

		bg.add_child(row)
		container.add_child(bg)
		rows.append(bg)

		# Connect signals
		character.hp_changed.connect(_on_character_hp_changed)
		character.charge_changed.connect(_on_character_charge_changed)

func _make_bar_with_label(bar_name: String, label_name: String, max_val: float, val: float, min_size: Vector2, text: String) -> Control:
	# Wrapper Control that stacks a bar and a Label on top
	var wrapper = Control.new()
	wrapper.custom_minimum_size = min_size

	var bar = GoBar.new()
	bar.name = bar_name
	bar.readout = GoBar.Readout.NONE
	bar.thickness = int(min_size.y)
	bar.label_gap = 0
	match bar_name:
		"HPBar": bar.ink = GoUi.color(GoTheme.DANGER_FILL)
		"MPBar": bar.ink = GoUi.color(GoTheme.INFO_FILL)
		"ChargeBar": bar.ink = GoUi.color(GoTheme.WARNING_FILL)
	bar.set_values(val, max_val, false)
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wrapper.add_child(bar)

	var label = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_COMPACT))
	label.name = label_name
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.anchor_right = 1.0
	label.anchor_top = 0.5
	label.anchor_bottom = 0.5
	label.grow_vertical = Control.GROW_DIRECTION_BOTH
	# Ensure text is readable over the bar
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	wrapper.add_child(label)

	return wrapper

func _process(_delta: float) -> void:
	for i in range(party.size()):
		if i >= rows.size():
			break
		var character = party[i]
		var row = rows[i]
		if not is_instance_valid(character) or not is_instance_valid(row):
			continue

		# Find bars and labels inside wrapper Controls
		var charge_bar = _find_child_recursive(row, "ChargeBar") as GoBar
		var charge_label = _find_child_recursive(row, "ChargeLabel") as Label
		var hp_bar = _find_child_recursive(row, "HPBar") as GoBar
		var hp_label = _find_child_recursive(row, "HPLabel") as Label
		var mp_bar = _find_child_recursive(row, "MPBar") as GoBar
		var mp_label = _find_child_recursive(row, "MPLabel") as Label
		var name_label = _find_child_recursive(row, "NameLabel") as Label
		var leader_icon = _find_child_recursive(row, "LeaderIcon") as Control
		var status_icons = _find_child_recursive(row, "StatusIcons")
		if status_icons:
			status_icons.update_effects(character)

		# Update charge bar
		if charge_bar:
			charge_bar.set_values(character.get_charge_progress(), 1.0, false)
			if character.state == PlayerCharacter.State.ACTING:
				charge_bar.modulate = Color.GREEN
			elif character.state == PlayerCharacter.State.CHARGING:
				charge_bar.modulate = Color.YELLOW
			else:
				charge_bar.modulate = Color.WHITE
		if charge_label:
			charge_label.text = character.get_charge_text()

		# Update HP
		if hp_bar:
			hp_bar.set_values(character.stats.current_hp, character.stats.max_hp, false)
		if hp_label:
			hp_label.text = "%d/%d" % [character.stats.current_hp, character.stats.max_hp]

		# Update MP
		if mp_bar:
			mp_bar.set_values(character.stats.current_mp, character.stats.max_mp, false)
		if mp_label:
			mp_label.text = "%d/%d" % [character.stats.current_mp, character.stats.max_mp]

		# The leader and current target are indicated independently.
		if name_label:
			SelectionChevron.set_selected(name_label, i == selected_index)
			name_label.text = character.stats.character_name
		if leader_icon:
			leader_icon.visible = character.is_leader

func _find_child_recursive(node: Node, child_name: String) -> Node:
	if node.name == child_name:
		return node
	for child in node.get_children():
		var found = _find_child_recursive(child, child_name)
		if found:
			return found
	return null

func _on_character_hp_changed(_character: PlayerCharacter) -> void:
	pass  # Updated in _process

func _on_character_charge_changed(_character: PlayerCharacter) -> void:
	pass  # Updated in _process
