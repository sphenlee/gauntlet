class_name TacticsEditor
extends PanelContainer

signal editor_closed

enum Column { TOGGLE, CONDITION, ACTION }
enum EditorState { GRID, CONDITION_PICKER, ACTION_PICKER }

const COLUMN_WIDTHS := [60, 300, 240]

var party: Array[PlayerCharacter] = []
var character_index: int = 0
var cursor_row: int = 0
var cursor_col: Column = Column.TOGGLE
var editor_state: EditorState = EditorState.GRID
var picker_index: int = 0
var action_picker_choices: Array[Dictionary] = []
var picker_categories: Array[Dictionary] = []
var picker_options: Array = []
var active_picker_tab: int = -1

var grid_container: VBoxContainer
var column_header: HBoxContainer
var header_label: Label
var character_preview: MenuCharacterPreview
var swap_hint_label: Label
var picker_panel: PanelContainer
var picker_tab_host: VBoxContainer
var picker_tabs: GoTabView
var picker_scroll: ScrollContainer
var picker_list: VBoxContainer
var picker_title: Label
var picker_scrolls: Array[ScrollContainer] = []
var picker_lists: Array[VBoxContainer] = []

func setup(p_party: Array[PlayerCharacter]) -> void:
	GoStyle.style_hud_panel(self, Color.TRANSPARENT, -1.0, -1.0, GoTheme.BOX_CARD)
	party = p_party

	var frame := HBoxContainer.new()
	add_child(frame)
	character_preview = MenuCharacterPreview.new()
	frame.add_child(character_preview)
	var main_vbox := GoStyle.column(8)
	main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_child(main_vbox)

	# Header showing which character
	header_label = GoStyle.label("", GoTheme.ROLE_TITLE)
	header_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_vbox.add_child(header_label)

	var content := GoStyle.row(10)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(content)

	var grid_vbox := GoStyle.column(0)
	grid_vbox.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	content.add_child(grid_vbox)

	picker_panel = GoStyle.card()
	picker_panel.visible = false
	picker_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var picker_vbox := GoStyle.column()
	picker_panel.add_child(picker_vbox)
	picker_title = GoStyle.label("", GoTheme.ROLE_SUBTITLE)
	picker_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	picker_vbox.add_child(picker_title)
	picker_tab_host = VBoxContainer.new()
	picker_tab_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_tab_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker_vbox.add_child(picker_tab_host)
	content.add_child(picker_panel)

	# Column headers
	var header_panel := GoStyle.card(Color.TRANSPARENT, -1.0, -1.0, 0.0)
	column_header = GoStyle.row(10)
	for col_i in range(COLUMN_WIDTHS.size()):
		var label := _column_label(["On", "Condition", "Action"][col_i], col_i)
		if col_i == Column.TOGGLE:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			SelectionChevron.attach(label)
		column_header.add_child(label)
	header_panel.add_child(column_header)
	grid_vbox.add_child(header_panel)

	# Grid
	grid_container = GoStyle.column(2)
	grid_vbox.add_child(grid_container)

	swap_hint_label = GoStyle.label("Navigate: D-pad / arrows    Select: X / Enter    Move row down: □ / S    Character: L1/R1 / Q/E    Back: Circle / Backspace", GoTheme.ROLE_CAPTION)
	swap_hint_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	swap_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_vbox.add_child(swap_hint_label)

	visible = false

func open_editor() -> void:
	visible = true
	editor_state = EditorState.GRID
	cursor_row = 0
	cursor_col = Column.TOGGLE
	character_preview.show_character(party[character_index], true)
	_refresh_display()

func close_editor() -> void:
	visible = false
	editor_closed.emit()

func _refresh_display() -> void:
	party[character_index].ensure_tactic_slots()
	cursor_row = mini(cursor_row, party[character_index].stats.tactic_slot_count() - 1)
	header_label.text = "Tactics: " + party[character_index].stats.character_name
	character_preview.show_character(party[character_index])
	_build_grid()

func _column_label(text: String, column: int) -> Label:
	var label := GoStyle.one_line(GoStyle.label(text))
	label.clip_text = true
	label.custom_minimum_size.x = COLUMN_WIDTHS[column]
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label.tooltip_text = text
	return label

func _build_grid() -> void:
	for child in grid_container.get_children():
		grid_container.remove_child(child)
		child.free()

	var tactics = party[character_index].tactics
	for row_i in range(party[character_index].stats.tactic_slot_count()):
		var row := GoStyle.row(10)
		row.name = "Row" + str(row_i)

		var tactic: Tactic = tactics[row_i] if row_i < tactics.size() else null

		# Row background color
		var bg := GoStyle.card(Color.TRANSPARENT, -1.0, -1.0, 0.0)
		var style := GoStyle.box(GoTheme.BOX_CARD)
		style.set_content_margin_all(0)

		if tactic and tactic.enabled and tactic.condition != Tactic.Condition.NONE:
			if Tactic.condition_is_enemy(tactic.condition):
				style.bg_color = Color(0.5, 0.2, 0.2, 0.4)  # Pale red
			elif Tactic.condition_is_ally(tactic.condition):
				style.bg_color = Color(0.2, 0.3, 0.5, 0.4)  # Pale blue
			else:
				style.bg_color = Color(0.3, 0.3, 0.3, 0.3)  # Gray
		else:
			style.bg_color = Color(0.3, 0.3, 0.3, 0.3)  # Gray

		bg.add_theme_stylebox_override("panel", style)

		var inner := GoStyle.row(10)

		# Toggle
		var toggle_label := _column_label("", Column.TOGGLE)
		toggle_label.name = "Toggle"
		var icon_size := GoUi.metric(GoTheme.ICON_SIZE)
		toggle_label.custom_minimum_size.y = icon_size
		var enabled := tactic != null and tactic.enabled
		toggle_label.tooltip_text = "Enabled" if enabled else "Disabled"
		SelectionChevron.attach(toggle_label)
		var toggle_icon := GoUi.icons().node(GoIconSet.CHECK if enabled else GoIconSet.CLOSE, icon_size, GoUi.color(GoTheme.TEXT if enabled else GoTheme.MUTED))
		toggle_icon.name = "ToggleIcon"
		toggle_icon.set_anchors_preset(Control.PRESET_CENTER)
		toggle_icon.offset_left = -icon_size / 2.0
		toggle_icon.offset_right = icon_size / 2.0
		toggle_icon.offset_top = -icon_size / 2.0
		toggle_icon.offset_bottom = icon_size / 2.0
		toggle_label.add_child(toggle_icon)
		inner.add_child(toggle_label)

		# Condition
		var cond_label := _column_label(Tactic.condition_name(tactic.condition) if tactic else "-", Column.CONDITION)
		cond_label.name = "Condition"
		SelectionChevron.attach(cond_label)
		inner.add_child(cond_label)

		# Action
		var act_label := _column_label(_action_text(tactic, party[character_index].stats) if tactic else "-", Column.ACTION)
		act_label.name = "Action"
		SelectionChevron.attach(act_label)
		inner.add_child(act_label)

		bg.add_child(inner)
		row.add_child(bg)
		grid_container.add_child(row)

	_update_cursor()

func _update_cursor() -> void:
	for row_i in range(grid_container.get_child_count()):
		var row = grid_container.get_child(row_i)
		var bg = row.get_child(0) as PanelContainer
		var inner = bg.get_child(0) as HBoxContainer

		for col_i in range(inner.get_child_count()):
			var label = inner.get_child(col_i) as Label
			SelectionChevron.set_selected(label, row_i == cursor_row and col_i == cursor_col and editor_state == EditorState.GRID)

func _open_picker(title: String, categories: Array[Dictionary], selected_option: Variant) -> void:
	picker_panel.visible = true
	picker_title.text = title
	picker_categories = categories
	active_picker_tab = -1
	var names: Array[String] = []
	var pages: Array[Control] = []
	picker_scrolls.clear()
	picker_lists.clear()
	for category in picker_categories:
		names.append(category["title"])
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.resized.connect(_on_picker_resized)
		var list := GoStyle.column(2)
		scroll.add_child(list)
		picker_scrolls.append(scroll)
		picker_lists.append(list)
		pages.append(scroll)
	var selected_tab := 0
	for tab_index in range(picker_categories.size()):
		if selected_option in picker_categories[tab_index]["options"]:
			selected_tab = tab_index
			break
	for child in picker_tab_host.get_children():
		picker_tab_host.remove_child(child)
		child.free()
	picker_tabs = GoTabView.make(names, pages, selected_tab)
	picker_tabs.tab_changed.connect(_on_picker_tab_changed)
	picker_tab_host.add_child(picker_tabs)
	_on_picker_tab_changed(selected_tab)

func _on_picker_tab_changed(tab_index: int) -> void:
	if tab_index < 0 or tab_index >= picker_categories.size() or tab_index == active_picker_tab:
		return
	active_picker_tab = tab_index
	picker_index = 0
	picker_options = picker_categories[tab_index]["options"]
	picker_scroll = picker_scrolls[tab_index]
	picker_list = picker_lists[tab_index]
	for child in picker_list.get_children():
		picker_list.remove_child(child)
		child.free()
	for i in range(picker_options.size()):
		var label := GoStyle.label("")
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		if editor_state == EditorState.CONDITION_PICKER:
			label.text = Tactic.condition_name(picker_options[i])
		else:
			var choice: Dictionary = picker_options[i]
			label.text = _choice_text(choice["action"], choice["spell_id"], party[character_index].stats)
		label.name = "Option" + str(i)
		SelectionChevron.attach(label)
		picker_list.add_child(label)
	_update_picker_cursor()

func _update_picker_cursor() -> void:
	for i in range(picker_list.get_child_count()):
		var label = picker_list.get_child(i) as Label
		SelectionChevron.set_selected(label, i == picker_index)
	_ensure_picker_selection_visible.call_deferred()

func _ensure_picker_selection_visible() -> void:
	if picker_panel.visible and picker_index < picker_list.get_child_count():
		var option := picker_list.get_child(picker_index) as Control
		var top := option.position.y
		var bottom := top + option.size.y
		if top < picker_scroll.scroll_vertical:
			picker_scroll.scroll_vertical = floori(top)
		elif bottom > picker_scroll.scroll_vertical + picker_scroll.size.y:
			picker_scroll.scroll_vertical = ceili(bottom - picker_scroll.size.y)

func _on_picker_resized() -> void:
	await get_tree().process_frame
	_ensure_picker_selection_visible.call_deferred()

func _close_picker() -> void:
	picker_panel.visible = false
	editor_state = EditorState.GRID
	_refresh_display()

func handle_input(event: InputEvent) -> bool:
	match editor_state:
		EditorState.GRID:
			return _handle_grid_input(event)
		EditorState.CONDITION_PICKER:
			return _handle_condition_picker_input(event)
		EditorState.ACTION_PICKER:
			return _handle_action_picker_input(event)
	return false

func _handle_grid_input(event: InputEvent) -> bool:
	var row_count := party[character_index].stats.tactic_slot_count()
	if event.is_action_pressed("menu_up"):
		cursor_row = (cursor_row - 1 + row_count) % row_count
		_update_cursor()
		return true
	elif event.is_action_pressed("menu_down"):
		cursor_row = (cursor_row + 1) % row_count
		_update_cursor()
		return true
	elif event.is_action_pressed("tactics_prev_char"):
		character_index = (character_index - 1 + party.size()) % party.size()
		_refresh_display()
		return true
	elif event.is_action_pressed("tactics_next_char"):
		character_index = (character_index + 1) % party.size()
		_refresh_display()
		return true
	elif event.is_action_pressed("menu_left"):
		cursor_col = (cursor_col - 1 + 3) % 3 as Column
		_update_cursor()
		return true
	elif event.is_action_pressed("menu_right"):
		cursor_col = (cursor_col + 1) % 3 as Column
		_update_cursor()
		return true
	elif event.is_action_pressed("tactics_swap_down"):
		_swap_row_down(cursor_row)
		return true
	elif event.is_action_pressed("action_confirm"):
		var tactics = party[character_index].tactics
		if cursor_row < tactics.size():
			match cursor_col:
				Column.TOGGLE:
					tactics[cursor_row].enabled = not tactics[cursor_row].enabled
					_refresh_display()
				Column.CONDITION:
					editor_state = EditorState.CONDITION_PICKER
					_open_picker("Select Condition", _condition_picker_categories(), party[character_index].tactics[cursor_row].condition)
				Column.ACTION:
					editor_state = EditorState.ACTION_PICKER
					action_picker_choices = Tactic.action_choices(party[character_index].stats)
					var tactic: Tactic = party[character_index].tactics[cursor_row]
					_open_picker("Select Action", _action_picker_categories(), {"action": tactic.action, "spell_id": tactic.spell_id})
		return true
	elif event.is_action_pressed("action_cancel"):
		close_editor()
		return true
	return false

func _swap_row_down(row_index: int) -> void:
	var tactics := party[character_index].tactics
	if row_index < 0 or row_index + 1 >= party[character_index].stats.tactic_slot_count() or row_index + 1 >= tactics.size():
		return
	var tactic := tactics[row_index]
	tactics[row_index] = tactics[row_index + 1]
	tactics[row_index + 1] = tactic
	_refresh_display()

func _handle_condition_picker_input(event: InputEvent) -> bool:
	if event.is_action_pressed("menu_up"):
		picker_index = (picker_index - 1 + picker_options.size()) % picker_options.size()
		_update_picker_cursor()
		return true
	elif event.is_action_pressed("menu_down"):
		picker_index = (picker_index + 1) % picker_options.size()
		_update_picker_cursor()
		return true
	elif event.is_action_pressed("action_confirm"):
		var tactics = party[character_index].tactics
		if cursor_row < tactics.size():
			tactics[cursor_row].condition = picker_options[picker_index]
			# Auto-enable when setting a condition
			if picker_options[picker_index] != Tactic.Condition.NONE:
				tactics[cursor_row].enabled = true
		_close_picker()
		return true
	elif event.is_action_pressed("action_cancel"):
		_close_picker()
		return true
	elif event.is_action_pressed("menu_left"):
		_switch_picker_tab(-1)
		return true
	elif event.is_action_pressed("menu_right"):
		_switch_picker_tab(1)
		return true
	return false

func _handle_action_picker_input(event: InputEvent) -> bool:
	if event.is_action_pressed("menu_up"):
		picker_index = (picker_index - 1 + picker_options.size()) % picker_options.size()
		_update_picker_cursor()
		return true
	elif event.is_action_pressed("menu_down"):
		picker_index = (picker_index + 1) % picker_options.size()
		_update_picker_cursor()
		return true
	elif event.is_action_pressed("action_confirm"):
		var tactics = party[character_index].tactics
		if cursor_row < tactics.size():
			tactics[cursor_row].action = picker_options[picker_index]["action"]
			tactics[cursor_row].spell_id = picker_options[picker_index]["spell_id"]
		_close_picker()
		return true
	elif event.is_action_pressed("action_cancel"):
		_close_picker()
		return true
	elif event.is_action_pressed("menu_left"):
		_switch_picker_tab(-1)
		return true
	elif event.is_action_pressed("menu_right"):
		_switch_picker_tab(1)
		return true
	return false

func _switch_picker_tab(direction: int) -> void:
	if picker_categories.size() < 2:
		return
	var tab_count := picker_categories.size()
	var next_tab := (picker_tabs.current() + direction + tab_count) % tab_count
	picker_tabs.set_tab(next_tab)

func _condition_picker_categories() -> Array[Dictionary]:
	var none_and_ally: Array = []
	var enemy: Array = []
	var elements: Array = []
	for condition in Tactic.all_conditions():
		if condition == Tactic.Condition.NONE or Tactic.condition_is_ally(condition):
			none_and_ally.append(condition)
		elif Tactic.WEAKNESS_ELEMENTS.has(condition) or Tactic.VULNERABLE_ELEMENTS.has(condition):
			elements.append(condition)
		else:
			enemy.append(condition)
	var categories: Array[Dictionary] = []
	if not none_and_ally.is_empty():
		categories.append({"title": "None / Ally", "options": none_and_ally})
	if not enemy.is_empty():
		categories.append({"title": "Enemy", "options": enemy})
	if not elements.is_empty():
		categories.append({"title": "Elements", "options": elements})
	return categories

func _action_picker_categories() -> Array[Dictionary]:
	var basic: Array[Dictionary] = []
	var spells_by_school: Dictionary = {
		&"red_mage": [],
		&"blue_mage": [],
		&"green_mage": [],
		&"arcane": [],
	}
	var techniques: Array[Dictionary] = []
	for choice in action_picker_choices:
		match choice["action"]:
			Tactic.Action.SPELL:
				var school: StringName = SpellBook.definition(choice["spell_id"])["school"]
				if spells_by_school.has(school):
					spells_by_school[school].append(choice)
			Tactic.Action.TECHNIQUE:
				techniques.append(choice)
			_:
				basic.append(choice)

	var categories: Array[Dictionary] = [{"title": "Basic", "options": basic}]
	for school in [&"red_mage", &"blue_mage", &"green_mage", &"arcane"]:
		var spells: Array = spells_by_school[school]
		if not spells.is_empty():
			var title := "Arcane Magic" if school == &"arcane" else "%s Magic" % String(school).replace("_mage", "").capitalize()
			categories.append({"title": title, "options": spells})
	if not techniques.is_empty():
		categories.append({"title": "Techniques", "options": techniques})
	return categories

func _action_text(tactic: Tactic, stats: CharacterStats) -> String:
	return _choice_text(tactic.action, tactic.spell_id, stats)

func _choice_text(act: Tactic.Action, spell: StringName, stats: CharacterStats) -> String:
	var text := Tactic.choice_name(act, spell)
	if act == Tactic.Action.SPELL and not (not SpellBook.definition(spell).is_empty() and SpellBook.is_learned(stats, spell)):
		text += " (unavailable)"
	elif act == Tactic.Action.TECHNIQUE and not (not TechniqueBook.definition(spell).is_empty() and TechniqueBook.is_learned(stats, spell)):
		text += " (unavailable)"
	return text
