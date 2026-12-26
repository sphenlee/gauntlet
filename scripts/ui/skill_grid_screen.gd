class_name SkillGridScreen
extends PanelContainer

signal editor_closed
signal skill_learned(character: PlayerCharacter)

class GridCanvas extends Control:
	const CELL_RADIUS := 30.0
	var stats: CharacterStats
	var selected := Vector2i.ZERO
	var portrait_color := Color(0.5, 0.6, 0.8)

	static func grid_offset(position: Vector2i) -> Vector2:
		return Vector2(sqrt(3.0) * (position.x + position.y / 2.0), 1.5 * position.y) * CELL_RADIUS

	func _draw() -> void:
		if not stats:
			return
		for node in _visible_nodes():
			var position: Vector2i = node["position"]
			var status := stats.skill_status(node["id"])
			var color := Color(0.22, 0.24, 0.28)
			match status:
				CharacterStats.SkillResult.OK: color = Color(0.18, 0.38, 0.55)
				CharacterStats.SkillResult.ALREADY_LEARNED: color = Color(0.18, 0.48, 0.30)
				CharacterStats.SkillResult.INSUFFICIENT_SP: color = Color(0.48, 0.36, 0.18)
				CharacterStats.SkillResult.INFUSION_SLOTS_FULL: color = Color(0.30, 0.30, 0.32)
			_draw_cell(position, color, _short_label(node))
		_draw_cell(Vector2i.ZERO, Color(0.25, 0.30, 0.40), "")
		var center := size / 2.0
		draw_circle(center + Vector2(0, -11), 12, portrait_color.lightened(0.4))
		draw_circle(center + Vector2(0, 14), 20, portrait_color)

	func _visible_nodes() -> Array[Dictionary]:
		var nodes := SkillGrid.core_nodes()
		if stats.primary_job != &"":
			nodes.append_array(SkillGrid.job_nodes(stats.primary_job, 1))
		if stats.secondary_job != &"":
			nodes.append_array(SkillGrid.job_nodes(stats.secondary_job, 2))
		return nodes

	func _draw_cell(position: Vector2i, color: Color, text: String) -> void:
		var center := size / 2.0 + grid_offset(position)
		var points := PackedVector2Array()
		for i in range(6):
			var angle := -PI / 2.0 + TAU * i / 6.0
			points.append(center + Vector2(cos(angle), sin(angle)) * (CELL_RADIUS - 2.0))
		draw_colored_polygon(points, color)
		points.append(points[0])
		var border := Color.YELLOW if position == selected else Color(0.65, 0.68, 0.72)
		draw_polyline(points, border, 3.0 if position == selected else 1.0, true)
		if not text.is_empty():
			draw_string(ThemeDB.fallback_font, center + Vector2(-32, 4), text, HORIZONTAL_ALIGNMENT_CENTER, 64, 10, Color.WHITE)

	func _short_label(node: Dictionary) -> String:
		match node["effect"]:
			SkillGrid.Effect.MAX_HP: return "HP +%d" % node["amount"]
			SkillGrid.Effect.MAX_MP: return "MP +%d" % node["amount"]
			SkillGrid.Effect.STRENGTH: return "STR +%d" % node["amount"]
			SkillGrid.Effect.MAGIC: return "MAG +%d" % node["amount"]
			SkillGrid.Effect.DEFENSE: return "DEF +%d" % node["amount"]
			SkillGrid.Effect.AGILITY: return "AGL +%d" % node["amount"]
			SkillGrid.Effect.LUCK: return "LCK +%d" % node["amount"]
			SkillGrid.Effect.TACTIC_SLOT: return "TACTIC +1"
			SkillGrid.Effect.INFUSION_SLOT: return "SLOT +1"
			SkillGrid.Effect.WEAPON_POWER: return "POW +%d%%" % node["amount"]
			SkillGrid.Effect.MAGIC_STRENGTH: return "MAG +%d%%" % node["amount"]
			SkillGrid.Effect.SPELL: return String(node["spell_id"]).to_upper()
			SkillGrid.Effect.TECHNIQUE: return String(node["technique_id"]).get_slice("_", 0).to_upper()
			SkillGrid.Effect.TECHNIQUE_PLACEHOLDER: return "TECHNIQUE"
			SkillGrid.Effect.ITEM_CAPACITY:
				match node["item_id"]:
					&"potion": return "POTION +1"
					&"hi_potion": return "HI-POT +1"
					&"revive": return "REVIVE +1"
		return "?"

var party: Array[PlayerCharacter] = []
var character_index := 0
var cursor_position := Vector2i.ZERO
var header: Label
var subheading: Label
var character_preview: MenuCharacterPreview
var details: Label
var canvas: GridCanvas
var job_picker_slot := 0
var job_choice_index := 0
var job_choices: Array[Dictionary] = []

func setup(p_party: Array[PlayerCharacter]) -> void:
	GoStyle.style_hud_panel(self, Color.TRANSPARENT, -1.0, -1.0, GoTheme.BOX_CARD)
	party = p_party
	var frame := HBoxContainer.new()
	add_child(frame)
	character_preview = MenuCharacterPreview.new()
	frame.add_child(character_preview)
	var layout := VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 6)
	frame.add_child(layout)

	header = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_TITLE))
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(header)
	subheading = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_SUBTITLE))
	subheading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(subheading)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(body)

	canvas = GridCanvas.new()
	canvas.custom_minimum_size = Vector2(640, 520)
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(canvas)

	details = GoStyle.label("")
	details.custom_minimum_size.x = 260
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(details)

	var help := GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_CAPTION))
	help.text = "Navigate: D-pad / arrows    Learn: X / Enter    Character: L1/R1 / Q/E    Back: Circle / Backspace"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(help)
	visible = false

func open_editor(initial_character: int) -> void:
	character_index = initial_character
	cursor_position = Vector2i.ZERO
	job_picker_slot = 0
	visible = true
	character_preview.show_character(party[character_index], true)
	_refresh()

func close_editor() -> void:
	visible = false
	editor_closed.emit()

func handle_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if job_picker_slot != 0:
		return _handle_job_picker_input(event)
	if event.is_action_pressed("tactics_prev_char"):
		character_index = (character_index - 1 + party.size()) % party.size()
		cursor_position = Vector2i.ZERO
	elif event.is_action_pressed("tactics_next_char"):
		character_index = (character_index + 1) % party.size()
		cursor_position = Vector2i.ZERO
	elif event.is_action_pressed("menu_left"):
		_move_cursor(Vector2.LEFT)
	elif event.is_action_pressed("menu_right"):
		_move_cursor(Vector2.RIGHT)
	elif event.is_action_pressed("menu_up"):
		_move_cursor(Vector2.UP)
	elif event.is_action_pressed("menu_down"):
		_move_cursor(Vector2.DOWN)
	elif event.is_action_pressed("action_confirm"):
		_learn_selected()
	elif event.is_action_pressed("action_cancel"):
		close_editor()
		return true
	else:
		return false
	_refresh()
	return true

func _move_cursor(direction: Vector2) -> void:
	var best := cursor_position
	var best_score := 0.0
	for offset in SkillGrid.NEIGHBOR_OFFSETS:
		var candidate := cursor_position + offset
		if candidate != Vector2i.ZERO and _node_at(candidate).is_empty():
			continue
		var score := GridCanvas.grid_offset(offset).normalized().dot(direction)
		if score > best_score + 0.001:
			best = candidate
			best_score = score
	cursor_position = best

func _handle_job_picker_input(event: InputEvent) -> bool:
	if event.is_action_pressed("action_cancel"):
		job_picker_slot = 0
	elif event.is_action_pressed("menu_left"):
		job_choice_index = (job_choice_index - 1 + job_choices.size()) % job_choices.size()
	elif event.is_action_pressed("menu_right"):
		job_choice_index = (job_choice_index + 1) % job_choices.size()
	elif event.is_action_pressed("action_confirm"):
		var character := party[character_index]
		var job_id: StringName = job_choices[job_choice_index]["id"]
		var result := character.stats.select_job(job_picker_slot, job_id)
		if result == CharacterStats.JobResult.OK:
			job_picker_slot = 0
			cursor_position = Vector2i.ZERO
		else:
			push_error("Could not select job %s: %s" % [job_id, result])
	else:
		return false
	_refresh()
	return true

func _node_at(position: Vector2i) -> Dictionary:
	for node in canvas._visible_nodes():
		if node["position"] == position:
			return node
	return {}

func _learn_selected() -> void:
	if cursor_position == Vector2i.ZERO:
		_open_job_picker_if_available()
		return
	var node := _node_at(cursor_position)
	if node.is_empty():
		return
	var character := party[character_index]
	var result := character.stats.learn_skill(node["id"])
	if result == CharacterStats.SkillResult.OK:
		skill_learned.emit(character)
	elif result == CharacterStats.SkillResult.UNKNOWN_NODE or result == CharacterStats.SkillResult.INVALID_EFFECT:
		push_error("Could not learn skill %s: %s" % [node["id"], result])

func _open_job_picker_if_available() -> void:
	var stats := party[character_index].stats
	job_picker_slot = 0
	if stats.primary_job == &"":
		job_picker_slot = 1
	elif stats.secondary_job == &"":
		job_picker_slot = 2
	if job_picker_slot == 0:
		return
	var required_level := 5 if job_picker_slot == 1 else 20
	if stats.level < required_level:
		job_picker_slot = 0
		return
	job_choices.clear()
	for job in SkillGrid.JOBS:
		if job["id"] != stats.primary_job:
			job_choices.append(job)
	job_choice_index = 0
	if job_choices.is_empty():
		job_picker_slot = 0

func _refresh() -> void:
	var character := party[character_index]
	var stats := character.stats
	var primary_name: String = "None" if stats.primary_job == &"" else SkillGrid.job_definition(stats.primary_job)["name"]
	var secondary_name: String = "None" if stats.secondary_job == &"" else SkillGrid.job_definition(stats.secondary_job)["name"]
	header.text = "Skills: %s" % stats.character_name
	subheading.text = "SP %d  |  Jobs: %s / %s" % [stats.skill_points, primary_name, secondary_name]
	character_preview.show_character(character)
	canvas.stats = stats
	canvas.selected = cursor_position
	canvas.portrait_color = character.portrait_color
	canvas.queue_redraw()

	var node := _node_at(cursor_position)
	if job_picker_slot != 0:
		var selected_job: Dictionary = job_choices[job_choice_index]
		details.text = "Choose %s job\n\n%s\nWeapon: %s\nPOW %d  Range %.1f\nMAG +%d\n\nLeft/right: choose\nConfirm: permanently select\nCancel: back" % [
			"primary" if job_picker_slot == 1 else "secondary",
			selected_job["name"], selected_job["weapon"], selected_job["pow"], selected_job["range"], selected_job["magic"],
		]
		return
	if node.is_empty():
		var job_prompt := "Both job slots are selected."
		if stats.primary_job == &"":
			job_prompt = "Choose your primary job at level 5. Confirm here to select it."
		elif stats.secondary_job == &"":
			job_prompt = "Choose a different secondary job at level 20. Confirm here to select it."
		details.text = "Job selection\n\nPrimary: %s\nSecondary: %s\n\n%s\n\nJob choices are permanent." % [primary_name, secondary_name, job_prompt]
		return
	var status := stats.skill_status(node["id"])
	var status_text := ""
	match status:
		CharacterStats.SkillResult.OK: status_text = "Available"
		CharacterStats.SkillResult.ALREADY_LEARNED: status_text = "Learned"
		CharacterStats.SkillResult.NOT_ADJACENT: status_text = "Locked: learn an adjacent skill first"
		CharacterStats.SkillResult.INSUFFICIENT_SP: status_text = "Not enough SP"
		CharacterStats.SkillResult.INFUSION_SLOTS_FULL: status_text = "Unavailable: weapon already has 5 slots"
		CharacterStats.SkillResult.NOT_IMPLEMENTED: status_text = "Unavailable: technique not yet implemented"
		_: status_text = "Unavailable"
	var name := canvas._short_label(node)
	var effect_text := ""
	match node["effect"]:
		SkillGrid.Effect.MAX_HP, SkillGrid.Effect.MAX_MP:
			effect_text = "Increases maximum %s. Current points do not change." % ("HP" if node["effect"] == SkillGrid.Effect.MAX_HP else "MP")
		SkillGrid.Effect.TACTIC_SLOT:
			effect_text = "Adds one tactics row for this character."
		SkillGrid.Effect.ITEM_CAPACITY:
			effect_text = "Increases this item's party-wide maximum. The extra item is supplied on replenishment."
		SkillGrid.Effect.INFUSION_SLOT:
			effect_text = "Adds one slot to the primary weapon, up to 5 total."
		SkillGrid.Effect.WEAPON_POWER:
			effect_text = "Increases primary weapon POW by %d%%." % node["amount"]
		SkillGrid.Effect.MAGIC_STRENGTH:
			effect_text = "Increases MAG by %d%% for all damage spells." % node["amount"]
		SkillGrid.Effect.SPELL:
			effect_text = _spell_description(node["spell_id"])
		SkillGrid.Effect.TECHNIQUE:
			var technique := TechniqueBook.definition(node["technique_id"])
			if technique.is_empty():
				push_error("Missing technique definition: %s" % node["technique_id"])
				effect_text = "Technique definition unavailable."
			else:
				name = technique["name"]
				effect_text = "%s\nMP: %d\nCharge: %.1fs" % [technique["description"], technique["mp_cost"], technique["charge_time"]]
		SkillGrid.Effect.TECHNIQUE_PLACEHOLDER:
			name = "Future technique"
			effect_text = "A technique will be added here later."
		_:
			effect_text = "Increases this character's stat."
	details.text = "%s\n\n%s\n\nCost: %d SP\n%s" % [name, effect_text, node.get("cost", 0), status_text]

func _spell_description(spell_id: StringName) -> String:
	var spell := SpellBook.definition(spell_id)
	if spell.is_empty():
		push_error("Missing spell definition: %s" % spell_id)
		return "Spell definition unavailable."
	var tier := "Tier %d" % spell["level"] if spell.has("level") else "Standalone spell"
	var target := ""
	match spell["target"]:
		&"enemy": target = "Single enemy"
		&"all_enemies": target = "Multiple enemies within %.1f units of target" % SpellBook.AREA_RADIUS
		&"ally": target = "Single living ally"
		&"ko_ally": target = "Single KO ally"
		_:
			push_error("Unknown spell target: %s" % spell["target"])
			target = "Unknown target"
	var effect := ""
	match spell["effect"]:
		&"damage":
			var element := "Non-elemental" if spell["element"] == &"" else String(spell["element"]).capitalize()
			effect = "%s damage (%.2fx power)." % [element, spell["power"]]
		&"heal": effect = "Restores %d%% of maximum HP." % int(spell["heal_fraction"] * 100)
		&"revive": effect = "Revives with %d%% of maximum HP." % int(spell["heal_fraction"] * 100)
		&"shell": effect = "Increases defense by 1.5x for %d seconds." % PlayerCharacter.STATUS_DURATION
		&"darkness": effect = "Prevents enemy weapon attacks from hitting for %d seconds." % PlayerCharacter.STATUS_DURATION
		&"sleep": effect = "Stops enemy actions for up to %d seconds, or until hit by a weapon attack." % PlayerCharacter.STATUS_DURATION
		_:
			push_error("Unknown spell effect: %s" % spell["effect"])
			effect = "Unknown effect."
	return "%s\nTarget: %s\n%s\nMP: %d" % [tier, target, effect, spell["mp_cost"]]
