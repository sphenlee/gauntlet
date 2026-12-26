extends Node3D

const StatusIconRow = preload("res://scripts/ui/status_icon_row.gd")

var entity: Node
var row: HBoxContainer
var viewport: SubViewport
var sprite: Sprite3D

func setup(p_entity: Node) -> void:
	entity = p_entity
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	position.y = 0.23
	viewport = SubViewport.new()
	viewport.size = Vector2i(128, 32)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)

	var background := PanelContainer.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.1)
	style.set_corner_radius_all(4)
	background.add_theme_stylebox_override("panel", style)
	viewport.add_child(background)
	row = StatusIconRow.new()
	background.add_child(row)

	sprite = Sprite3D.new()
	sprite.texture = viewport.get_texture()
	sprite.pixel_size = 1.2 / 128.0
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.no_depth_test = false
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.visible = false
	add_child(sprite)

func _process(_delta: float) -> void:
	if row.update_effects(entity):
		sprite.visible = not row.active_effects.is_empty()
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
