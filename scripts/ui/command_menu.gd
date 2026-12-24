class_name CommandMenu
extends PanelContainer

signal action_selected(action: String)
signal item_selected(item_id: String)
signal magic_selected(spell_id: String)
signal technique_selected(technique_id: String)
signal school_selected(school_id: String)
signal menu_cancelled

const MAX_VISIBLE_OPTIONS := 8

var actions: Array[String] = ["Attack", "Item"]
var selected_index: int = 0
var is_open: bool = false
var is_locked: bool = false
var list: VBoxContainer

# Submenu state
var in_submenu: bool = false
var submenu_items: Array[Dictionary] = []
var submenu_index: int = 0
var submenu_stack: Array[Array] = []

func setup() -> void:
	GoStyle.style_hud_panel(self)
	list = VBoxContainer.new()
	add_child(list)
	visible = false
	_build_menu()

func _build_menu() -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.free()

	if in_submenu:
		_build_submenu()
	else:
		_build_main_menu()
	_update_selection()
	list.custom_minimum_size.x = 0
	for label in list.get_children():
		list.custom_minimum_size.x = maxf(list.custom_minimum_size.x, label.get_combined_minimum_size().x)

func _build_main_menu() -> void:
	for i in range(actions.size()):
		var label = GoStyle.one_line(GoStyle.label(""))
		label.text = actions[i]
		label.name = "Action" + str(i)
		SelectionChevron.attach(label, true)
		list.add_child(label)

func _build_submenu() -> void:
	for i in range(submenu_items.size()):
		var label = GoStyle.one_line(GoStyle.label(""))
		label.name = "Item" + str(i)
		SelectionChevron.attach(label, true)
		list.add_child(label)

func open_menu() -> void:
	is_open = true
	is_locked = false
	in_submenu = false
	submenu_stack.clear()
	selected_index = 0
	visible = true
	_build_menu()

func close_menu() -> void:
	is_open = false
	is_locked = false
	in_submenu = false
	submenu_stack.clear()
	visible = false

func lock_selection() -> void:
	is_locked = true
	_update_selection()

func open_submenu(items: Array[Dictionary]) -> void:
	if in_submenu:
		submenu_stack.append(submenu_items)
	in_submenu = true
	submenu_items = items
	submenu_index = 0
	selected_index = 0
	_build_menu()

func _update_selection() -> void:
	var count = list.get_child_count()
	for i in range(count):
		var label = list.get_child(i) as Label
		label.visible = not in_submenu or (i >= maxi(0, selected_index - MAX_VISIBLE_OPTIONS + 1) and i < maxi(MAX_VISIBLE_OPTIONS, selected_index + 1))
		var text: String
		if in_submenu:
			if submenu_items[i].get("kind", "") == "school":
				text = submenu_items[i]["name"]
			elif submenu_items[i].has("mp_cost"):
				text = submenu_items[i]["name"] + "  " + str(submenu_items[i]["mp_cost"])
			else:
				text = submenu_items[i]["name"] + "  x" + str(submenu_items[i]["count"])
		else:
			text = actions[i]

		label.text = text
		SelectionChevron.set_selected(label, i == selected_index, is_locked)
		if in_submenu and (submenu_items[i].get("count", 1) <= 0 or submenu_items[i].get("disabled", false)):
			label.add_theme_color_override("font_color", GoUi.color(GoTheme.MUTED))
		else:
			label.remove_theme_color_override("font_color")

func handle_input(event: InputEvent) -> bool:
	if not is_open or is_locked:
		return false

	var max_index = submenu_items.size() if in_submenu else actions.size()
	if max_index == 0:
		return false

	if event.is_action_pressed("menu_up"):
		selected_index = (selected_index - 1 + max_index) % max_index
		_update_selection()
		return true
	elif event.is_action_pressed("menu_down"):
		selected_index = (selected_index + 1) % max_index
		_update_selection()
		return true
	elif event.is_action_pressed("action_confirm"):
		if in_submenu:
			var item = submenu_items[selected_index]
			if item.get("count", 1) > 0 and not item.get("disabled", false):
				if item.get("kind", "") == "school":
					school_selected.emit(item["id"])
				elif item.get("kind", "") == "technique":
					technique_selected.emit(item["id"])
				elif item.has("mp_cost"):
					magic_selected.emit(item["id"])
				else:
					item_selected.emit(item["id"])
			return true
		else:
			var action = actions[selected_index].to_lower()
			action_selected.emit(action)
			return true
	elif event.is_action_pressed("action_cancel"):
		if in_submenu:
			if submenu_stack.is_empty():
				in_submenu = false
			else:
				submenu_items.assign(submenu_stack.pop_back())
			selected_index = 0
			_build_menu()
			return true
		else:
			close_menu()
			menu_cancelled.emit()
			return true

	return false
