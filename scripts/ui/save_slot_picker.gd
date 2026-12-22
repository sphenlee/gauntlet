class_name SaveSlotPicker
extends PanelContainer

signal slot_chosen(slot: int)

var saves: CheckpointSave
var selected := 1
var listing: VBoxContainer
var message: Label

func setup(p_saves: CheckpointSave) -> void:
	GoStyle.style_hud_panel(self, Color.TRANSPARENT, -1.0, -1.0, GoTheme.BOX_CARD)
	saves = p_saves
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_TITLE))
	title.text = "Choose a save slot"
	layout.add_child(title)
	listing = VBoxContainer.new()
	listing.add_theme_constant_override("separation", 0)
	listing.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(listing)
	for slot in range(1, CheckpointSave.SLOT_COUNT + 1):
		var label := GoStyle.one_line(GoStyle.label(""))
		label.name = "Slot%d" % slot
		SelectionChevron.attach(label)
		listing.add_child(label)
	message = GoStyle.label("")
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(message)
	refresh()

func refresh() -> void:
	for slot in range(1, CheckpointSave.SLOT_COUNT + 1):
		var result := saves.read_slot(slot)
		var description := "Empty - new game"
		if result["ok"]:
			var character_levels: Array[String] = []
			for character in result["characters"]:
				character_levels.append(str(character["stats"].level))
			description = "Arena %d  |  Character levels %s" % [result["arena"], "/".join(character_levels)]
		elif not result.get("empty", false):
			description = "Invalid or unreadable - select for details"
		var label := listing.get_child(slot - 1) as Label
		label.text = "%02d. %s" % [slot, description]
		SelectionChevron.set_selected(label, slot == selected)
	message.text = "D-pad / arrows: select   Enter/X: load or start   Esc: quit\nSaves: %s" % ProjectSettings.globalize_path(saves.directory)

func show_error(text: String) -> void:
	message.text = text + "\nCorrect the file and press Enter/X to retry."

func handle_input(event: InputEvent) -> bool:
	if event.is_action_pressed("menu_up"):
		selected = (selected - 2 + CheckpointSave.SLOT_COUNT) % CheckpointSave.SLOT_COUNT + 1
		refresh()
	elif event.is_action_pressed("menu_down"):
		selected = selected % CheckpointSave.SLOT_COUNT + 1
		refresh()
	elif event.is_action_pressed("action_confirm"):
		slot_chosen.emit(selected)
	else:
		return false
	return true
