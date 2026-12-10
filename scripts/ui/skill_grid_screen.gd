class_name SkillGridScreen
extends PanelContainer

signal editor_closed
signal skill_learned(character: PlayerCharacter)

class GridCanvas extends Control:
	const CELL_RADIUS := 32.0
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
			SkillGrid.Effect.DEFENSE: return "DEF +%d" % node["amount"]
			SkillGrid.Effect.AGILITY: return "AGL +%d" % node["amount"]
			SkillGrid.Effect.LUCK: return "LCK +%d" % node["amount"]
			SkillGrid.Effect.TACTIC_SLOT: return "TACTIC +1"
			SkillGrid.Effect.INFUSION_SLOT: return "SLOT +1"
			SkillGrid.Effect.WEAPON_POWER: return "POW +%d%%" % node["amount"]
			SkillGrid.Effect.MAGIC_STRENGTH: return "MAGIC +%d%%" % node["amount"]
			SkillGrid.Effect.SPELL: return String(node["spell_id"]).to_upper()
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
var details: Label
var canvas: GridCanvas
var job_picker_slot := 0
var job_choice_index := 0
var job_choices: Array[Dictionary] = []

func setup(p_party: Array[PlayerCharacter]) -> void:
	party = p_party
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	add_child(layout)

	header = Label.new()
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 28)
	layout.add_child(header)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(body)

	canvas = GridCanvas.new()
	canvas.custom_minimum_size = Vector2(720, 550)
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(canvas)

	details = Label.new()
	details.custom_minimum_size.x = 260
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_theme_font_size_override("font_size", 17)
	body.add_child(details)

	var help := Label.new()
	help.text = "Move: D-pad / WASD / arrows    Learn: A / Enter    Character: L1/R1 / Q/E    Back: B / Backspace"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 16)
	layout.add_child(help)
	visible = false

func open_editor(initial_character: int) -> void:
	character_index = initial_character
	cursor_position = Vector2i.ZERO
	job_picker_slot = 0
	visible = true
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
	elif event.is_action_pressed("move_left") or event.is_action_pressed("enemy_select_prev"):
		_move_cursor(Vector2.LEFT)
	elif event.is_action_pressed("move_right") or event.is_action_pressed("enemy_select_next"):
		_move_cursor(Vector2.RIGHT)
	elif event.is_action_pressed("move_up") or event.is_action_pressed("leader_switch_prev"):
		_move_cursor(Vector2.UP)
	elif event.is_action_pressed("move_down") or event.is_action_pressed("leader_switch_next"):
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
	elif event.is_action_pressed("move_left") or event.is_action_pressed("enemy_select_prev"):
		job_choice_index = (job_choice_index - 1 + job_choices.size()) % job_choices.size()
	elif event.is_action_pressed("move_right") or event.is_action_pressed("enemy_select_next"):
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
	header.text = "Skills: %s  |  Lv %d  |  SP %d  |  Jobs: %s / %s" % [stats.character_name, stats.level, stats.skill_points, primary_name, secondary_name]
	canvas.stats = stats
	canvas.selected = cursor_position
	if character.mesh:
		var material := character.mesh.get_surface_override_material(0) as StandardMaterial3D
		if material:
			canvas.portrait_color = material.albedo_color
	canvas.queue_redraw()

	var node := _node_at(cursor_position)
	if job_picker_slot != 0:
		var selected_job: Dictionary = job_choices[job_choice_index]
		details.text = "Choose %s job\n\n%s\nWeapon: %s\nPOW %d  Range %.1f\n\nLeft/right: choose\nConfirm: permanently select\nCancel: back" % [
			"primary" if job_picker_slot == 1 else "secondary",
			selected_job["name"], selected_job["weapon"], selected_job["pow"], selected_job["range"],
		]
		return
	if node.is_empty():
		var job_prompt := ""
		if stats.primary_job == &"":
			job_prompt = "\n\nConfirm here to choose your primary job at level 5."
		elif stats.secondary_job == &"":
			job_prompt = "\n\nConfirm here to choose a different secondary job at level 20."
		details.text = "%s\n\nHP %d/%d   MP %d/%d\nSTR %d   DEF %d\nAGL %d   LCK %d\nWeapon: %s\nPOW %d  Range %.1f\nInfusion slots: %d\n\nThe portrait starts active. Learn adjacent skills to expand the grid.%s" % [
			stats.character_name, stats.current_hp, stats.max_hp, stats.current_mp, stats.max_mp,
			stats.strength, stats.defense, stats.agility, stats.luck, stats.weapon_name,
			stats.get_weapon_power(), stats.weapon_range, stats.infusion_slot_count(), job_prompt,
		]
		return
	var status := stats.skill_status(node["id"])
	var status_text := ""
	match status:
		CharacterStats.SkillResult.OK: status_text = "Available"
		CharacterStats.SkillResult.ALREADY_LEARNED: status_text = "Learned"
		CharacterStats.SkillResult.NOT_ADJACENT: status_text = "Locked: learn an adjacent skill first"
		CharacterStats.SkillResult.INSUFFICIENT_SP: status_text = "Not enough SP"
		CharacterStats.SkillResult.INFUSION_SLOTS_FULL: status_text = "Unavailable: weapon already has 5 slots"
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
			effect_text = "Increases %s magic damage by %d%%." % [SkillGrid.job_definition(node["job_id"])["name"], node["amount"]]
		SkillGrid.Effect.SPELL:
			effect_text = "Learns %s. This ability is recorded for the magic phase." % String(node["spell_id"]).capitalize()
		_:
			effect_text = "Increases this character's stat."
	details.text = "%s\n\n%s\n\nCost: %d SP\n%s" % [name, effect_text, node.get("cost", 0), status_text]
