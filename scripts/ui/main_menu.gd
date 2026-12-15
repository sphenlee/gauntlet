class_name MainMenu
extends PanelContainer

signal menu_closed
signal tactics_opened
signal skills_opened

var entries: Array[String] = ["Tactics", "Skills"]
var selected_index: int = 0
var is_open: bool = false
var list: VBoxContainer
var party: Array[PlayerCharacter] = []
var party_summaries: VBoxContainer
var party_rows: Array[Dictionary] = []

func setup(p_party: Array[PlayerCharacter]) -> void:
	party = p_party
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	add_child(vbox)

	var title = Label.new()
	title.text = "Menu"
	title.add_theme_font_size_override("font_size", 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var sep = HSeparator.new()
	vbox.add_child(sep)

	var content = HBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 64)
	vbox.add_child(content)

	var menu_column = VBoxContainer.new()
	menu_column.custom_minimum_size.x = 280
	menu_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_column.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(menu_column)

	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	menu_column.add_child(list)

	var party_column = VBoxContainer.new()
	party_column.custom_minimum_size.x = 430
	party_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	party_column.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(party_column)

	var party_title = Label.new()
	party_title.text = "Party"
	party_title.add_theme_font_size_override("font_size", 26)
	party_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	party_column.add_child(party_title)

	party_summaries = VBoxContainer.new()
	party_summaries.name = "PartySummaries"
	party_summaries.add_theme_constant_override("separation", 10)
	party_column.add_child(party_summaries)

	visible = false
	_build_menu()
	_build_party_summaries()

func _build_menu() -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.free()
	for i in range(entries.size()):
		var label = Label.new()
		label.text = entries[i]
		label.add_theme_font_size_override("font_size", 28)
		label.name = "Entry" + str(i)
		list.add_child(label)
	_update_selection()

func _build_party_summaries() -> void:
	for child in party_summaries.get_children():
		party_summaries.remove_child(child)
		child.free()
	party_rows.clear()

	for i in range(party.size()):
		var card := PanelContainer.new()
		card.name = "CharacterSummary" + str(i)
		card.custom_minimum_size = Vector2(430, 92)
		party_summaries.add_child(card)

		var card_content := VBoxContainer.new()
		card_content.add_theme_constant_override("separation", 3)
		card.add_child(card_content)

		var header := HBoxContainer.new()
		card_content.add_child(header)

		var name_label := Label.new()
		name_label.name = "CharacterName"
		name_label.add_theme_font_size_override("font_size", 19)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(name_label)

		var level_sp_label := Label.new()
		level_sp_label.name = "LevelSPLabel"
		level_sp_label.add_theme_font_size_override("font_size", 16)
		header.add_child(level_sp_label)

		var hp_row := _make_progress_row("HPLabel", "HPBar")
		card_content.add_child(hp_row["row"])
		var mp_row := _make_progress_row("MPLabel", "MPBar")
		card_content.add_child(mp_row["row"])
		var exp_row := _make_progress_row("EXPLabel", "EXPBar")
		card_content.add_child(exp_row["row"])

		party_rows.append({
			"name": name_label,
			"level_sp": level_sp_label,
			"hp_label": hp_row["label"],
			"hp_bar": hp_row["bar"],
			"mp_label": mp_row["label"],
			"mp_bar": mp_row["bar"],
			"exp_label": exp_row["label"],
			"exp_bar": exp_row["bar"],
		})

	_update_party_summaries()

func _make_progress_row(label_name: String, bar_name: String) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var label := Label.new()
	label.name = label_name
	label.custom_minimum_size.x = 90
	label.add_theme_font_size_override("font_size", 14)
	row.add_child(label)

	var bar := ProgressBar.new()
	bar.name = bar_name
	bar.show_percentage = false
	bar.custom_minimum_size.y = 14
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bar)

	return {"row": row, "label": label, "bar": bar}

func _update_party_summaries() -> void:
	for i in range(mini(party.size(), party_rows.size())):
		var character := party[i]
		if not is_instance_valid(character):
			continue

		var stats := character.stats
		var summary: Dictionary = party_rows[i]
		var name_label := summary["name"] as Label
		var level_sp_label := summary["level_sp"] as Label
		var hp_label := summary["hp_label"] as Label
		var hp_bar := summary["hp_bar"] as ProgressBar
		var mp_label := summary["mp_label"] as Label
		var mp_bar := summary["mp_bar"] as ProgressBar
		var exp_label := summary["exp_label"] as Label
		var exp_bar := summary["exp_bar"] as ProgressBar

		name_label.text = stats.character_name
		name_label.add_theme_color_override("font_color", Color.CYAN if character.is_leader else Color.WHITE)
		level_sp_label.text = "Lv %d  |  SP %d" % [stats.level, stats.skill_points]
		hp_label.text = "HP %d/%d" % [stats.current_hp, stats.max_hp]
		hp_bar.max_value = maxf(1.0, stats.max_hp)
		hp_bar.value = stats.current_hp
		mp_label.text = "MP %d/%d" % [stats.current_mp, stats.max_mp]
		mp_bar.max_value = maxf(1.0, stats.max_mp)
		mp_bar.value = stats.current_mp
		var exp_threshold := stats.exp_to_next_level()
		exp_label.text = "EXP %d/%d" % [stats.experience, exp_threshold]
		exp_bar.max_value = maxf(1.0, exp_threshold)
		exp_bar.value = stats.experience

func open_menu(reset_selection: bool = true) -> void:
	is_open = true
	if reset_selection:
		selected_index = 0
	visible = true
	_update_party_summaries()
	_update_selection()

func close_menu() -> void:
	is_open = false
	visible = false
	menu_closed.emit()

func _process(_delta: float) -> void:
	if is_open:
		_update_party_summaries()

func _update_selection() -> void:
	for i in range(list.get_child_count()):
		var label = list.get_child(i) as Label
		if i == selected_index:
			label.add_theme_color_override("font_color", Color.YELLOW)
			label.text = "> " + entries[i]
		else:
			label.add_theme_color_override("font_color", Color.WHITE)
			label.text = "  " + entries[i]

func handle_input(event: InputEvent) -> bool:
	if not is_open:
		return false

	if event.is_action_pressed("menu_up"):
		selected_index = (selected_index - 1 + entries.size()) % entries.size()
		_update_selection()
		return true
	elif event.is_action_pressed("menu_down"):
		selected_index = (selected_index + 1) % entries.size()
		_update_selection()
		return true
	elif event.is_action_pressed("action_confirm"):
		match entries[selected_index]:
			"Tactics":
				tactics_opened.emit()
			"Skills":
				skills_opened.emit()
		return true
	elif event.is_action_pressed("action_cancel"):
		close_menu()
		return true

	return false
