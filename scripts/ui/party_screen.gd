class_name PartyScreen
extends PanelContainer

signal screen_closed

var party: Array[PlayerCharacter] = []
var character_index := 0
var header: Label
var character_preview: MenuCharacterPreview
var level_sp: Label
var jobs: Label
var weapon: Label
var weapon_affinities: HBoxContainer
var stats_readout: Label
var scale_label: Label
var radar: GoRadar
var bars: Dictionary = {}

func setup(p_party: Array[PlayerCharacter]) -> void:
	party = p_party
	GoStyle.style_hud_panel(self, Color.TRANSPARENT, -1.0, -1.0, GoTheme.BOX_CARD)
	var frame := HBoxContainer.new()
	add_child(frame)
	character_preview = MenuCharacterPreview.new()
	frame.add_child(character_preview)
	var layout := GoStyle.column()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_child(layout)

	header = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_TITLE))
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(header)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", GoUi.metric(GoTheme.GAP))
	layout.add_child(body)

	var left := GoStyle.column()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.0
	body.add_child(left)

	var vitals_card := GoStyle.card()
	left.add_child(vitals_card)
	var vitals := GoStyle.column()
	vitals_card.add_child(vitals)
	vitals.add_child(GoStyle.label("VITALS", GoTheme.ROLE_SUBTITLE))
	level_sp = GoStyle.label("", GoTheme.ROLE_BODY)
	vitals.add_child(level_sp)
	for bar_name in ["HP", "MP", "EXP"]:
		var label := GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_CAPTION))
		vitals.add_child(label)
		var bar := GoBar.new()
		bar.readout = GoBar.Readout.NONE
		bar.thickness = 14
		bar.custom_minimum_size.y = 14
		match bar_name:
			"HP": bar.ink = GoUi.color(GoTheme.DANGER_FILL)
			"MP": bar.ink = GoUi.color(GoTheme.INFO_FILL)
			"EXP": bar.ink = GoUi.color(GoTheme.SUCCESS_FILL)
		vitals.add_child(bar)
		bars[bar_name] = {"label": label, "bar": bar}

	var equipment_card := GoStyle.card()
	left.add_child(equipment_card)
	var equipment := GoStyle.column()
	equipment_card.add_child(equipment)
	equipment.add_child(GoStyle.label("JOBS & WEAPON", GoTheme.ROLE_SUBTITLE))
	jobs = GoStyle.label("", GoTheme.ROLE_BODY)
	equipment.add_child(jobs)
	weapon = GoStyle.label("", GoTheme.ROLE_BODY)
	equipment.add_child(weapon)
	weapon_affinities = GoStyle.row()
	equipment.add_child(weapon_affinities)

	var stats_card := GoStyle.card()
	stats_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_card.size_flags_stretch_ratio = 1.0
	body.add_child(stats_card)
	var stat_column := GoStyle.column()
	stats_card.add_child(stat_column)
	var stat_title := GoStyle.label("ATTRIBUTES", GoTheme.ROLE_SUBTITLE)
	stat_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stat_column.add_child(stat_title)
	radar = GoRadar.new()
	radar.custom_minimum_size = Vector2(280, 280)
	radar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	radar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_column.add_child(radar)
	scale_label = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_CAPTION))
	scale_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stat_column.add_child(scale_label)
	stats_readout = GoStyle.label("", GoTheme.ROLE_BODY)
	stats_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stat_column.add_child(stats_readout)

	var help := GoStyle.one_line(GoStyle.label("Character: L1/R1 / Q/E    Back: Circle / Backspace", GoTheme.ROLE_CAPTION))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(help)
	visible = false

func open_screen(initial_character: int) -> void:
	character_index = initial_character
	visible = true
	character_preview.show_character(party[character_index], true)
	_refresh()

func handle_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if event.is_action_pressed("tactics_prev_char"):
		character_index = (character_index - 1 + party.size()) % party.size()
	elif event.is_action_pressed("tactics_next_char"):
		character_index = (character_index + 1) % party.size()
	elif event.is_action_pressed("action_cancel"):
		visible = false
		screen_closed.emit()
		return true
	else:
		return false
	_refresh()
	return true

func _attributes(stats: CharacterStats) -> Dictionary:
	return {"STR": float(stats.strength), "MAG": stats.get_magic_power(), "DEF": float(stats.defense), "AGL": float(stats.agility), "LCK": float(stats.luck)}

func _refresh() -> void:
	var character := party[character_index]
	var stats := character.stats
	header.text = "Party: %s" % stats.character_name
	character_preview.show_character(character)
	level_sp.text = "Level %d    |    %d SP" % [stats.level, stats.skill_points]
	_set_bar("HP", stats.current_hp, stats.max_hp)
	_set_bar("MP", stats.current_mp, stats.max_mp)
	_set_bar("EXP", stats.experience, stats.exp_to_next_level())
	var primary := SkillGrid.job_name(stats.primary_job)
	var secondary := SkillGrid.job_name(stats.secondary_job)
	jobs.text = "Primary: %s\nSecondary: %s" % [primary, secondary]
	weapon.text = "%s\nPOW %d    Range %.1f    Slots %d" % [stats.weapon_name, stats.get_weapon_power(), stats.weapon_range, stats.infusion_slot_count()]
	_refresh_weapon_affinities(stats.weapon_elements())

	var maximum := 1.0
	for member in party:
		for value in _attributes(member.stats).values():
			maximum = maxf(maximum, value)
	var scale := maxf(10.0, ceilf(maximum / 10.0) * 10.0)
	var attributes := _attributes(stats)
	var normalized := {}
	for key in attributes:
		normalized[key] = attributes[key] / scale
	radar.set_values(normalized)
	scale_label.text = "Common scale: %d" % int(scale)
	stats_readout.text = "STR %d     MAG %.2f     DEF %d\nAGL %d     LCK %d" % [stats.strength, stats.get_magic_power(), stats.defense, stats.agility, stats.luck]

func _refresh_weapon_affinities(elements: Array[StringName]) -> void:
	for child in weapon_affinities.get_children():
		child.free()
	weapon_affinities.visible = not elements.is_empty()
	if elements.is_empty():
		return
	var caption := GoStyle.one_line(GoStyle.label("Affinity", GoTheme.ROLE_CAPTION))
	caption.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	weapon_affinities.add_child(caption)
	for element in elements:
		if not InfusionScreen.INFUSION_ICONS.has(element):
			push_error("Missing icon for weapon element: %s" % element)
			continue
		var ink := Color.TRANSPARENT
		if InfusionScreen.INFUSION_COLORS.has(element):
			ink = GoUi.color(InfusionScreen.INFUSION_COLORS[element])
		var icon := GoUi.icons().node(InfusionScreen.INFUSION_ICONS[element], GoUi.metric(GoTheme.ICON_SIZE), ink)
		icon.name = String(element).capitalize()
		icon.tooltip_text = "%s weapon affinity" % String(element).capitalize()
		icon.accessibility_name = icon.tooltip_text
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
		weapon_affinities.add_child(icon)

func _set_bar(bar_name: String, current: int, maximum: int) -> void:
	var row: Dictionary = bars[bar_name]
	var label := row["label"] as Label
	var bar := row["bar"] as GoBar
	label.text = "%s  %d / %d" % [bar_name, current, maximum]
	bar.set_values(current, maxf(1.0, maximum), false)
