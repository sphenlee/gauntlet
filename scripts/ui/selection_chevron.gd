class_name SelectionChevron
extends RefCounted

const ICON_SIZE := 16
const ICON_GAP := 4

static func attach(label: Label, show_lock: bool = false) -> void:
	var padding := StyleBoxEmpty.new()
	padding.content_margin_left = (ICON_SIZE + ICON_GAP) * (2 if show_lock else 1)
	label.add_theme_stylebox_override("normal", padding)

	var icon := GoUi.icons().node(GoIconSet.CHEVRON_RIGHT, ICON_SIZE, GoUi.color(GoTheme.TEXT))
	icon.name = "SelectionChevron"
	_place_icon(icon, 0)
	label.add_child(icon)
	if show_lock:
		var lock := GoUi.icons().node(GoIconSet.LOCK, ICON_SIZE, GoUi.color(GoTheme.TEXT))
		lock.name = "SelectionLock"
		_place_icon(lock, ICON_SIZE + ICON_GAP)
		label.add_child(lock)

static func _place_icon(icon: Control, left: int) -> void:
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.anchor_top = 0.5
	icon.anchor_bottom = 0.5
	icon.offset_left = left
	icon.offset_right = left + ICON_SIZE
	icon.offset_top = -ICON_SIZE / 2.0
	icon.offset_bottom = ICON_SIZE / 2.0
	icon.visible = false

static func set_selected(label: Label, selected: bool, locked: bool = false) -> void:
	label.get_node("SelectionChevron").visible = selected
	var lock := label.get_node_or_null("SelectionLock") as Control
	if lock:
		lock.visible = selected and locked
