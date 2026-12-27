class_name InfusionScreen
extends PanelContainer

signal screen_closed

enum Focus { WEAPON, INVENTORY, EQUIP_PICKER }

const INFUSION_ICONS := {
	&"strength": GoIconSet.SWORD,
	&"red": GoGameIcons.WAND,
	&"green": GoGameIcons.WAND,
	&"blue": GoGameIcons.WAND,
	&"fire": GoGameIcons.FLAME,
	&"ice": GoGameIcons.SNOWFLAKE,
	&"water": GoGameIcons.DROPLET,
	&"lightning": GoIconSet.BOLT,
	&"air": GoGameIcons.WIND,
	&"earth": GoGameIcons.MOUNTAIN,
	&"light": GoIconSet.SUN,
	&"dark": GoIconSet.MOON,
}
const INFUSION_COLORS := {
	&"red": GoTheme.DANGER,
	&"green": GoTheme.SUCCESS,
	&"blue": GoTheme.INFO,
	&"fire": GoTheme.DANGER,
	&"ice": GoTheme.INFO,
	&"water": GoTheme.INFO,
	&"lightning": GoTheme.WARNING,
	&"light": GoTheme.WARNING,
}

var party: Array[PlayerCharacter] = []
var inventory: InfusionInventory
var character_index := 0
var item_index := 0
var slot_index := 0
var focus := Focus.WEAPON
var header: Label
var character_preview: MenuCharacterPreview
var equipment_heading: Label
var weapon_label: Label
var equipment_grid: GoSlotGrid
var equipped_details: Label
var inventory_heading: Label
var inventory_grid: GoSlotGrid
var inventory_scroll: GoScroll
var inventory_details: Label
var status_label: Label
var help_label: Label
var actions_label: Label
var dialogs: GoDialogs

func setup(p_party: Array[PlayerCharacter], p_inventory: InfusionInventory) -> void:
	party = p_party
	inventory = p_inventory
	GoStyle.style_hud_panel(self, Color.TRANSPARENT, -1.0, -1.0, GoTheme.BOX_CARD)
	var frame := GoStyle.row()
	add_child(frame)
	character_preview = MenuCharacterPreview.new()
	frame.add_child(character_preview)
	var column := GoStyle.column()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_child(column)
	header = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_TITLE))
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(header)

	var body := GoStyle.row()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)

	var equipment_card := GoStyle.card()
	equipment_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(equipment_card)
	var equipment := GoStyle.column()
	equipment_card.add_child(equipment)
	equipment_heading = GoStyle.label("", GoTheme.ROLE_SUBTITLE)
	equipment.add_child(equipment_heading)
	weapon_label = GoStyle.label("", GoTheme.ROLE_BODY)
	equipment.add_child(weapon_label)
	equipment_grid = GoSlotGrid.new()
	equipment_grid.name = "EquipmentGrid"
	equipment_grid.keyboard_focus = false
	equipment_grid.alignment = FlowContainer.ALIGNMENT_BEGIN
	equipment_grid.slot_pressed.connect(_select_slot)
	equipment.add_child(equipment_grid)
	equipped_details = GoStyle.label("", GoTheme.ROLE_BODY)
	equipped_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	equipment.add_child(equipped_details)

	var inventory_card := GoStyle.card()
	inventory_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(inventory_card)
	var bag := GoStyle.column()
	inventory_card.add_child(bag)
	inventory_heading = GoStyle.label("", GoTheme.ROLE_SUBTITLE)
	bag.add_child(inventory_heading)
	bag.add_child(GoStyle.label("Owned infusions", GoTheme.ROLE_CAPTION))
	inventory_scroll = GoScroll.new()
	inventory_scroll.name = "InventoryScroll"
	bag.add_child(inventory_scroll)
	inventory_grid = GoSlotGrid.new()
	inventory_grid.name = "InventoryGrid"
	inventory_grid.keyboard_focus = false
	inventory_grid.alignment = FlowContainer.ALIGNMENT_BEGIN
	inventory_grid.slot_pressed.connect(_select_item)
	inventory_scroll.add_child(inventory_grid)
	inventory_details = GoStyle.label("", GoTheme.ROLE_BODY)
	inventory_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bag.add_child(inventory_details)

	status_label = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_CAPTION))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(status_label)
	help_label = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_CAPTION))
	help_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(help_label)
	actions_label = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_CAPTION))
	actions_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(actions_label)
	dialogs = GoDialogs.new()
	dialogs.name = "FusionDialogs"
	add_child(dialogs)
	visible = false

func open_screen(initial_character: int) -> void:
	character_index = initial_character
	item_index = 0
	slot_index = 0
	focus = Focus.WEAPON
	inventory_scroll.scroll_vertical = 0
	status_label.text = ""
	visible = true
	character_preview.show_character(party[character_index], true)
	_refresh()

func handle_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if dialogs.is_open():
		var surface := dialogs.get_node("DialogLayer").get_child(0) as GoSurface
		if event.is_action_pressed("action_cancel"):
			surface.request_close()
			return true
		if event.is_action_pressed("action_confirm") and not event.is_echo():
			var focused := get_viewport().gui_get_focus_owner()
			if focused is BaseButton and surface.is_ancestor_of(focused):
				(focused as BaseButton).pressed.emit()
			else:
				(surface.initial_focus as BaseButton).pressed.emit()
			return true
		return false
	if focus != Focus.WEAPON:
		return _handle_inventory_input(event)
	if event.is_action_pressed("tactics_prev_char"):
		character_index = (character_index - 1 + party.size()) % party.size()
	elif event.is_action_pressed("tactics_next_char"):
		character_index = (character_index + 1) % party.size()
	elif event.is_action_pressed("menu_left"):
		slot_index = maxi(0, slot_index - 1)
	elif event.is_action_pressed("menu_right"):
		if slot_index < party[character_index].stats.infusion_slot_count() - 1:
			slot_index += 1
		else:
			focus = Focus.INVENTORY
	elif event.is_action_pressed("action_confirm"):
		if owned_ids().is_empty():
			status_label.text = "No infusions in the party inventory."
		else:
			status_label.text = ""
			focus = Focus.EQUIP_PICKER
		_refresh()
		return true
	elif event.is_action_pressed("infusion_remove"):
		remove_selected()
		_refresh()
		return true
	elif event.is_action_pressed("action_cancel"):
		visible = false
		screen_closed.emit()
		return true
	else:
		return false
	status_label.text = ""
	_refresh()
	return true

func _handle_inventory_input(event: InputEvent) -> bool:
	var direction := Vector2.ZERO
	if event.is_action_pressed("menu_left"):
		direction = Vector2.LEFT
	elif event.is_action_pressed("menu_right"):
		direction = Vector2.RIGHT
	elif event.is_action_pressed("menu_up"):
		direction = Vector2.UP
	elif event.is_action_pressed("menu_down"):
		direction = Vector2.DOWN
	elif event.is_action_pressed("action_cancel"):
		focus = Focus.WEAPON
		status_label.text = ""
	elif event.is_action_pressed("action_confirm"):
		if focus == Focus.EQUIP_PICKER:
			_equip_selected()
		else:
			status_label.text = "Select a weapon slot first to equip."
		_refresh()
		return true
	elif event.is_action_pressed("infusion_remove"):
		var ids := owned_ids()
		if ids.is_empty():
			status_label.text = "No infusions in the party inventory."
		elif InfusionInventory.tier_of(ids[item_index]) == 3:
			status_label.text = "Tier 3 infusions cannot be fused."
		elif inventory.get_count(ids[item_index]) < 3:
			status_label.text = "Fusion requires three unequipped copies."
		else:
			_confirm_fusion(ids[item_index])
		_refresh()
		return true
	else:
		return false
	if direction != Vector2.ZERO:
		if focus == Focus.INVENTORY and direction == Vector2.LEFT and not _has_inventory_item_left():
			focus = Focus.WEAPON
		else:
			_move_inventory_selection(direction)
		status_label.text = ""
	_refresh()
	return true

func _confirm_fusion(id: StringName) -> void:
	var output := InfusionInventory.tier_id(InfusionInventory.base_id(id), InfusionInventory.tier_of(id) + 1)
	var description: String = inventory.definition(output)["description"]
	var body := "Fuse 3x %s into 1x %s?\n%s\n\nThis cannot be undone." % [inventory.name_for(id), inventory.name_for(output), description]
	if await dialogs.confirm("Fuse infusions", body, "Fuse", "Cancel", "", {}, true):
		if inventory.fuse(id):
			item_index = owned_ids().find(output)
			status_label.text = "Created %s." % inventory.name_for(output)
		else:
			status_label.text = "Cannot fuse: three unequipped copies are required."
	else:
		status_label.text = "Fusion cancelled."
	_refresh()

func _has_inventory_item_left() -> bool:
	var current := inventory_grid.slot(item_index)
	if current == null or owned_ids().is_empty():
		return false
	for index in range(owned_ids().size()):
		var candidate := inventory_grid.slot(index)
		if candidate.position.x < current.position.x and is_equal_approx(candidate.position.y, current.position.y):
			return true
	return false

func _move_inventory_selection(direction: Vector2) -> void:
	var current := inventory_grid.slot(item_index)
	if current == null:
		return
	var origin := current.position + current.size / 2.0
	var best_index := item_index
	var best_score := INF
	for index in range(owned_ids().size()):
		if index == item_index:
			continue
		var candidate := inventory_grid.slot(index)
		var delta := candidate.position + candidate.size / 2.0 - origin
		var forward := delta.dot(direction)
		if forward <= 0.0:
			continue
		var sideways := absf(delta.cross(direction))
		var score := forward + 2.0 * sideways
		if score < best_score:
			best_index = index
			best_score = score
	item_index = best_index

func owned_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for id in InfusionInventory.all_ids():
		if inventory.get_count(id) > 0:
			result.append(id)
	return result

func _select_slot(index: int) -> void:
	slot_index = index
	focus = Focus.WEAPON
	status_label.text = ""
	_refresh()

func _select_item(index: int) -> void:
	if focus == Focus.WEAPON or dialogs.is_open() or index >= owned_ids().size():
		return
	item_index = index
	status_label.text = ""
	_refresh()

func _equip_selected() -> void:
	var ids := owned_ids()
	if ids.is_empty():
		status_label.text = "No infusions in the party inventory."
		return
	item_index = mini(item_index, ids.size() - 1)
	var id := ids[item_index]
	if party[character_index].stats.equip_infusion_from_inventory(slot_index, id, inventory):
		status_label.text = "Equipped %s." % inventory.name_for(id)
		focus = Focus.WEAPON
	else:
		status_label.text = "Cannot equip: the slot or infusion is unavailable."

func remove_selected() -> void:
	if party[character_index].stats.unequip_infusion_to_inventory(slot_index, inventory):
		status_label.text = "Infusion returned to the party inventory."
	else:
		status_label.text = "This weapon slot is empty."

func _cell_data(id: StringName, quantity: int = GoSlot.NONE) -> Dictionary:
	var definition := inventory.definition(id)
	var base := InfusionInventory.base_id(id)
	var data := {"icon": INFUSION_ICONS[base], "tooltip": "%s: %s" % [definition["name"], definition["description"]]}
	if quantity != GoSlot.NONE:
		data["quantity"] = quantity
	if INFUSION_COLORS.has(base):
		data["ink"] = GoUi.color(INFUSION_COLORS[base])
	return data

func _refresh() -> void:
	var character := party[character_index]
	var stats := character.stats
	character_preview.show_character(character)
	header.text = "%s - Weapon Infusions" % stats.character_name
	equipment_heading.text = "TARGET SLOT" if focus == Focus.EQUIP_PICKER else "WEAPON SLOTS"
	inventory_heading.text = "SELECT INFUSION" if focus == Focus.EQUIP_PICKER else "PARTY INVENTORY"
	if focus == Focus.WEAPON:
		help_label.text = "Slot / inventory: D-pad / arrows    Character: L1/R1 / Q/E"
		actions_label.text = "Select: X / Enter    Remove: Square / R    Back: Circle / Backspace"
	elif focus == Focus.INVENTORY:
		help_label.text = "Browse: D-pad / arrows    Return to slots: left / Circle"
		actions_label.text = "Fuse: Square / R    Back: Circle / Backspace"
	else:
		help_label.text = "Choose infusion: D-pad / arrows"
		actions_label.text = "Equip: X / Enter    Fuse: Square / R    Cancel: Circle / Backspace"
	slot_index = mini(slot_index, stats.infusion_slot_count() - 1)
	weapon_label.text = "%s  |  POW %d  |  %d slots" % [stats.weapon_name, stats.get_weapon_power(), stats.infusion_slot_count()]
	equipment_grid.slot_count = stats.infusion_slot_count()
	var equipped_cells: Array[Dictionary] = []
	for index in range(stats.infusion_slot_count()):
		var id: StringName = stats.equipped_infusions[index] if index < stats.equipped_infusions.size() else &""
		equipped_cells.append(_cell_data(id) if id != &"" else {})
	equipment_grid.set_cells(equipped_cells)
	for index in range(stats.infusion_slot_count()):
		var id: StringName = stats.equipped_infusions[index] if index < stats.equipped_infusions.size() else &""
		var tier := InfusionInventory.tier_of(id)
		equipment_grid.slot(index).shortcut_label = "T%d" % tier if tier > 1 else ""
	equipment_grid.selected = -1 if focus == Focus.INVENTORY else slot_index
	var selected_id: StringName = stats.equipped_infusions[slot_index] if slot_index < stats.equipped_infusions.size() else &""
	if selected_id == &"":
		equipped_details.text = "Slot %d: Empty" % (slot_index + 1)
	else:
		var definition := inventory.definition(selected_id)
		equipped_details.text = "Slot %d: %s\n%s" % [slot_index + 1, definition["name"], definition["description"]]

	var ids := owned_ids()
	item_index = mini(item_index, maxi(0, ids.size() - 1))
	inventory_grid.slot_count = maxi(1, ids.size())
	var inventory_cells: Array[Dictionary] = []
	for id in ids:
		inventory_cells.append(_cell_data(id, inventory.get_count(id)))
	inventory_grid.set_cells(inventory_cells)
	for index in range(inventory_grid.slot_count):
		var tier := InfusionInventory.tier_of(ids[index]) if index < ids.size() else 0
		inventory_grid.slot(index).shortcut_label = "T%d" % tier if tier > 1 else ""
	inventory_grid.selected = item_index if focus != Focus.WEAPON and not ids.is_empty() else -1
	if ids.is_empty():
		inventory_details.text = "No infusions owned. Defeat enemies to find more."
	else:
		var definition := inventory.definition(ids[item_index])
		inventory_details.text = "%s  x%d\n%s" % [definition["name"], inventory.get_count(ids[item_index]), definition["description"]]
		if focus != Focus.WEAPON:
			_ensure_inventory_selection_visible.call_deferred()
			_ensure_inventory_selection_visible()

func _ensure_inventory_selection_visible() -> void:
	if visible and focus != Focus.WEAPON and not owned_ids().is_empty():
		inventory_scroll.ensure_control_visible(inventory_grid.slot(item_index))
