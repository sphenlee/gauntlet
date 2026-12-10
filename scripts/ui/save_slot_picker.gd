class_name SaveSlotPicker
extends PanelContainer

signal slot_chosen(slot: int)

var saves: CheckpointSave
var selected := 1
var listing: Label
var message: Label

func setup(p_saves: CheckpointSave) -> void:
	saves = p_saves
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.text = "Choose a save slot"
	title.add_theme_font_size_override("font_size", 32)
	layout.add_child(title)
	listing = Label.new()
	listing.add_theme_font_size_override("font_size", 21)
	listing.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(listing)
	message = Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", 17)
	layout.add_child(message)
	refresh()

func refresh() -> void:
	var lines: Array[String] = []
	for slot in range(1, CheckpointSave.SLOT_COUNT + 1):
		var result := saves.read_slot(slot)
		var description := "Empty - new game"
		if result["ok"]:
			var levels: Array[String] = []
			for character in result["characters"]:
				levels.append(str(character["stats"].level))
			description = "Arena %d  |  Levels %s" % [result["arena"], "/".join(levels)]
		elif not result.get("empty", false):
			description = "Invalid or unreadable - select for details"
		lines.append("%s %02d. %s" % [">" if slot == selected else " ", slot, description])
	listing.text = "\n".join(lines)
	message.text = "Up/down: select   Enter/A: load or start   Esc: quit\nSaves: %s" % ProjectSettings.globalize_path(saves.directory)

func show_error(text: String) -> void:
	message.text = text + "\nCorrect the file and press Enter/A to retry."

func handle_input(event: InputEvent) -> bool:
	if event.is_action_pressed("move_up") or event.is_action_pressed("leader_switch_prev"):
		selected = (selected - 2 + CheckpointSave.SLOT_COUNT) % CheckpointSave.SLOT_COUNT + 1
		refresh()
	elif event.is_action_pressed("move_down") or event.is_action_pressed("leader_switch_next"):
		selected = selected % CheckpointSave.SLOT_COUNT + 1
		refresh()
	elif event.is_action_pressed("action_confirm"):
		slot_chosen.emit(selected)
	else:
		return false
	return true
