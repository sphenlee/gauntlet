class_name MenuCharacterPreview
extends Control

const RENDER_SCALE := 2.0

var viewport: SubViewport
var picture: TextureRect
var model: Node3D
var animation_player: AnimationPlayer
var character: PlayerCharacter

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(113, 143)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	visibility_changed.connect(_on_visibility_changed)
	resized.connect(_resize_viewport)

	viewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	_resize_viewport()

	picture = TextureRect.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.texture = viewport.get_texture()
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(picture)

	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.8
	viewport.add_child(environment)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -30, 0)
	viewport.add_child(light)

	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.0, 4)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.4
	viewport.add_child(camera)
	camera.look_at(Vector3(0, 0.8, 0))
	camera.current = true

func _resize_viewport() -> void:
	if is_instance_valid(viewport):
		viewport.size = Vector2i(maxi(1, ceili(size.x * RENDER_SCALE)), maxi(1, ceili(size.y * RENDER_SCALE)))

func show_character(member: PlayerCharacter, replay: bool = false) -> void:
	if member == character and not replay:
		return
	character = member
	if is_instance_valid(model):
		model.free()
	model = member.get_node("Model").duplicate() as Node3D
	model.position = Vector3.ZERO
	model.rotation = Vector3.ZERO
	viewport.add_child(model)
	animation_player = model.get_node("AnimationPlayer") as AnimationPlayer
	animation_player.animation_finished.connect(_on_animation_finished)
	animation_player.active = is_visible_in_tree()
	animation_player.play(&"Cheer")

func _on_animation_finished(animation: StringName) -> void:
	if animation == &"Cheer" or animation == &"Idle":
		animation_player.play(&"Idle")

func _on_visibility_changed() -> void:
	if is_instance_valid(animation_player):
		animation_player.active = is_visible_in_tree()
