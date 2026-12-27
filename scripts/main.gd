class_name GameManager
extends Node3D

enum GameState { NORMAL, COMMAND_MENU, TARGET_SELECT, PARTY_TARGET_SELECT, MAIN_MENU, TACTICS_EDITOR, SKILL_GRID, SAVE_PICKER, PARTY_SCREEN, INFUSION_SCREEN }

const PARTY_MODELS := {
	"Hero": preload("res://addons/kaykit_character_pack_adventures/Characters/gltf/Knight.glb"),
	"Warrior": preload("res://addons/kaykit_character_pack_adventures/Characters/gltf/Barbarian.glb"),
	"Mage": preload("res://addons/kaykit_character_pack_adventures/Characters/gltf/Mage.glb"),
}
const PARTY_EQUIPMENT := {
	"Hero": ["1H_Sword", "Badge_Shield"],
	"Warrior": ["1H_Axe", "Barbarian_Round_Shield"],
	"Mage": ["1H_Wand", "Spellbook"],
}
const ENEMY_MODELS := {
	0: preload("res://addons/kaykit_character_pack_skeletons/Characters/gltf/Skeleton_Minion.glb"),
	1: preload("res://addons/kaykit_character_pack_skeletons/Characters/gltf/Skeleton_Warrior.glb"),
	2: preload("res://addons/kaykit_character_pack_skeletons/Characters/gltf/Skeleton_Rogue.glb"),
	3: preload("res://addons/kaykit_character_pack_skeletons/Characters/gltf/Skeleton_Mage.glb"),
}
const ENEMY_WEAPONS := {
	0: preload("res://addons/kaykit_character_pack_skeletons/Assets/gltf/Skeleton_Blade.gltf"),
	1: preload("res://addons/kaykit_character_pack_skeletons/Assets/gltf/Skeleton_Axe.gltf"),
	2: preload("res://addons/kaykit_character_pack_skeletons/Assets/gltf/Skeleton_Crossbow.gltf"),
	3: preload("res://addons/kaykit_character_pack_skeletons/Assets/gltf/Skeleton_Staff.gltf"),
}
const ENEMY_ATTACK_ANIMATIONS := {
	0: &"1H_Melee_Attack_Slice_Horizontal",
	1: &"1H_Melee_Attack_Chop",
	2: &"1H_Ranged_Shoot",
	3: &"Spellcast_Shoot",
}
const ITEM_ICONS := {
	"potion": GoIconSet.POTION,
	"hi_potion": GoGameIcons.FLASK,
	"revive": GoIconSet.HEART,
}

var game_state: GameState = GameState.NORMAL
var current_stage: int = 1
var party_leader_index: int = 0
var command_actor_index: int = 0

# Nodes
var arena: Arena
var camera_controller: CameraController
var party: Array[PlayerCharacter] = []
var enemies: Array[Enemy] = []
var command_menu: CommandMenu
var character_info: CharacterInfoPanel
var item_stock: HBoxContainer
var item_slots: Dictionary = {}
var enemy_info: EnemyInfoPanel
var stage_label: Label
var game_over_label: Label
var game_over_timer: float = 0.0
var game_over_delay: float = 3.0
var is_game_over: bool = false
var main_menu: MainMenu
var tactics_editor: TacticsEditor
var skill_grid: SkillGridScreen
var party_screen: PartyScreen
var infusion_screen: InfusionScreen
var save_picker: SaveSlotPicker
var infusion_inventory := InfusionInventory.new()
var infusion_notice: GoNotice
var infusion_notice_timer: Timer
var infusion_notice_queue: Array[StringName] = []
var save_notice: Label
var save_confirmation: Label
var save_confirmation_tween: Tween
var spell_notice: Label
var saves := CheckpointSave.new()
var active_save_slot := 0
var show_startup_picker := true

# Target selection
var selected_enemy_index: int = 0
var selected_party_index: int = 0
var selection_cursor: MeshInstance3D
var command_cursor: MeshInstance3D
var command_cursor_tween: Tween

const COMMAND_CURSOR_OFFSET := Vector3(0, 2.8, 0)
const COMMAND_CURSOR_TWEEN_DURATION := 0.18
const INFUSION_NOTICE_DURATION := 3.0

# Item inventory
var items: Dictionary = {
	"potion": {"name": "Potion", "count": 3, "base_max": 3, "max": 3, "heal_pct": 0.25},
	"hi_potion": {"name": "Hi-Potion", "count": 1, "base_max": 1, "max": 1, "heal_pct": 0.50},
	"revive": {"name": "Revive", "count": 1, "base_max": 1, "max": 1, "heal_pct": 0.25},
}
var pending_item_id: String = ""

# Party colors
var party_colors = [Color(0.2, 0.5, 1.0), Color(1.0, 0.3, 0.3), Color(0.3, 1.0, 0.3)]
var party_names = ["Hero", "Warrior", "Mage"]

const FORMATION_OFFSETS := [
	Vector3(-1.5, 0, -1.5),
	Vector3(1.5, 0, -1.5),
]

func _ready() -> void:
	# Keep processing input while tree is paused
	process_mode = Node.PROCESS_MODE_ALWAYS
	GoUi.use_preset(GoThemePresets.MEDIEVAL_DARK)
	GoUi.add_icons(GoGameIcons.icon_set())
	GoUi.add_icons(GoIconLibrary.icon_set())
	_build_arena()
	_build_party()
	_build_camera()
	_build_ui()
	_build_selection_cursor()
	_build_command_cursor()
	_spawn_enemies()
	if show_startup_picker:
		save_picker.visible = true
		save_picker.refresh()
		_set_game_state(GameState.SAVE_PICKER)

func _build_arena() -> void:
	arena = Arena.new()
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	arena.portal_entered.connect(_on_portal_entered)
	add_child(arena)

func _build_party() -> void:
	for i in range(3):
		var character = _create_player_character(party_names[i], party_colors[i])
		character.process_mode = Node.PROCESS_MODE_PAUSABLE
		character.position = Vector3(i * 2.0 - 2.0, 0.5, 5.0)
		character.died.connect(_on_character_died)
		character.charge_started.connect(_on_character_charge_started)
		character.damage_taken.connect(_on_character_damage_taken)
		character.healed.connect(_on_character_healed)
		character.levelled_up.connect(_on_character_levelled_up)
		character.spell_cast.connect(_on_spell_cast)
		character.ensure_tactic_slots()
		# Set a default tactic: attack closest enemy
		character.tactics[0].enabled = true
		character.tactics[0].condition = Tactic.Condition.ENEMY_CLOSEST
		character.tactics[0].action = Tactic.Action.ATTACK
		party.append(character)
		add_child(character)

	party[0].is_leader = true
	party_leader_index = 0

func _create_player_character(char_name: String, color: Color) -> PlayerCharacter:
	var character = PlayerCharacter.new()

	# Stats
	var stats = CharacterStats.new()
	stats.character_name = char_name
	stats.max_hp = 100
	stats.current_hp = 100
	stats.max_mp = 50
	stats.current_mp = 50
	stats.strength = 10
	stats.magic = CharacterStats.MAGIC_DEFAULTS[char_name]["base"]
	stats.growth_mag = CharacterStats.MAGIC_DEFAULTS[char_name]["growth"]
	stats.defense = 5
	stats.agility = 8
	stats.luck = 5
	stats.weapon_name = "Dagger"
	stats.weapon_pow = 5
	stats.weapon_range = 2.5

	# Per-character growth rates
	match char_name:
		"Hero":
			stats.growth_hp = 12
			stats.growth_mp = 4
			stats.growth_str = 3
			stats.growth_def = 2
			stats.growth_agl = 2
			stats.growth_lck = 1
		"Warrior":
			stats.growth_hp = 15
			stats.growth_mp = 2
			stats.growth_str = 4
			stats.growth_def = 3
			stats.growth_agl = 1
			stats.growth_lck = 1
		"Mage":
			stats.growth_hp = 8
			stats.growth_mp = 8
			stats.growth_str = 1
			stats.growth_def = 1
			stats.growth_agl = 3
			stats.growth_lck = 2

	character.stats = stats
	character.portrait_color = color

	# Collision
	var col = CollisionShape3D.new()
	var shape = CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.6
	col.shape = shape
	col.position.y = 0.8
	character.add_child(col)

	var model := (PARTY_MODELS[char_name] as PackedScene).instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3.ONE * 0.7
	for slot_name in ["handslot_l", "handslot_r"]:
		var slot := model.find_child(slot_name, true, false)
		for equipment in slot.get_children():
			if equipment is MeshInstance3D:
				equipment.visible = equipment.name in PARTY_EQUIPMENT[char_name]
	character.add_child(model)

	# HP bar
	_add_hp_bar(character, Color(0.2, 0.5, 1.0))

	return character

func _add_hp_bar(entity: CharacterBody3D, color: Color) -> void:
	var bar = MeshInstance3D.new()
	bar.name = "HPBar"
	bar.position.y = 2.2
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var quad = QuadMesh.new()
	quad.size = Vector2(1.2, 0.12)
	bar.mesh = quad

	var shader_mat = ShaderMaterial.new()
	var shader = load("res://shaders/hp_bar.gdshader") as Shader
	shader_mat.shader = shader
	shader_mat.set_shader_parameter("fill_color", color)
	shader_mat.set_shader_parameter("bg_color", Color(0.1, 0.1, 0.1, 0.8))
	shader_mat.set_shader_parameter("fill_ratio", 1.0)
	bar.set_surface_override_material(0, shader_mat)

	entity.add_child(bar)
	var status_icons := preload("res://scripts/ui/floating_status_icons.gd").new()
	status_icons.name = "FloatingStatusIcons"
	status_icons.setup(entity)
	bar.add_child(status_icons)

func _build_camera() -> void:
	camera_controller = CameraController.new()
	camera_controller.process_mode = Node.PROCESS_MODE_PAUSABLE

	var spring_arm = SpringArm3D.new()
	spring_arm.name = "SpringArm3D"
	spring_arm.spring_length = 8.0
	spring_arm.collision_mask = 1
	spring_arm.margin = 0.5
	camera_controller.add_child(spring_arm)

	var camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.current = true
	spring_arm.add_child(camera)

	camera_controller.follow_target = party[party_leader_index]
	add_child(camera_controller)

func _build_ui() -> void:
	var canvas = CanvasLayer.new()
	canvas.name = "UI"
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(canvas)

	var notice_anchor := GoHudAnchor.new()
	notice_anchor.name = "InfusionNoticeAnchor"
	notice_anchor.spot = GoHudAnchor.Spot.TOP_CENTER
	notice_anchor.reserve_space = false
	notice_anchor.avoid_peers = true
	notice_anchor.keyboard_focus = false
	notice_anchor.process_mode = Node.PROCESS_MODE_PAUSABLE
	canvas.add_child(notice_anchor)
	infusion_notice = GoNotice.new()
	infusion_notice.name = "InfusionNotice"
	infusion_notice.alpha = 0.95
	notice_anchor.add_child(infusion_notice)
	infusion_notice_timer = Timer.new()
	infusion_notice_timer.one_shot = true
	infusion_notice_timer.wait_time = INFUSION_NOTICE_DURATION
	infusion_notice_timer.timeout.connect(_show_next_infusion_notice)
	infusion_notice.add_child(infusion_notice_timer)

	# Command menu (bottom left)
	command_menu = CommandMenu.new()
	command_menu.anchor_left = 0.0
	command_menu.anchor_top = 1.0
	command_menu.anchor_right = 0.0
	command_menu.anchor_bottom = 1.0
	command_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	command_menu.offset_left = 20
	command_menu.offset_top = -140
	command_menu.offset_right = 220
	command_menu.offset_bottom = -20
	command_menu.action_selected.connect(_on_action_selected)
	command_menu.item_selected.connect(_on_item_selected)
	command_menu.magic_selected.connect(_on_magic_selected)
	command_menu.technique_selected.connect(_on_technique_selected)
	command_menu.school_selected.connect(_on_magic_school_selected)
	command_menu.menu_cancelled.connect(_on_menu_cancelled)
	canvas.add_child(command_menu)
	command_menu.setup()

	# Item stock and character info (bottom right)
	var party_hud = HBoxContainer.new()
	party_hud.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	party_hud.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	party_hud.grow_vertical = Control.GROW_DIRECTION_BEGIN
	party_hud.offset_left = -20
	party_hud.offset_right = -20
	party_hud.offset_top = -20
	party_hud.offset_bottom = -20
	party_hud.alignment = BoxContainer.ALIGNMENT_END
	party_hud.add_theme_constant_override("separation", 8)
	canvas.add_child(party_hud)

	var item_panel = GoStyle.hud_panel()
	party_hud.add_child(item_panel)
	item_stock = HBoxContainer.new()
	item_stock.name = "ItemStock"
	item_panel.add_child(item_stock)
	for item_id in items:
		var slot := GoSlot.new()
		slot.name = item_id
		slot.icon_name = ITEM_ICONS[item_id]
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item_stock.add_child(slot)
		item_slots[item_id] = slot
	_update_item_stock()

	character_info = CharacterInfoPanel.new()
	party_hud.add_child(character_info)
	character_info.setup(party)

	# Enemy info (top left)
	enemy_info = EnemyInfoPanel.new()
	enemy_info.anchor_left = 0.0
	enemy_info.anchor_top = 0.0
	enemy_info.anchor_right = 0.0
	enemy_info.anchor_bottom = 0.0
	enemy_info.offset_left = 20
	enemy_info.offset_top = 20
	enemy_info.offset_right = 220
	enemy_info.offset_bottom = 100
	canvas.add_child(enemy_info)
	enemy_info.setup()

	# Stage display (top right)
	stage_label = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_SUBTITLE))
	stage_label.anchor_left = 1.0
	stage_label.anchor_top = 0.0
	stage_label.anchor_right = 1.0
	stage_label.anchor_bottom = 0.0
	stage_label.offset_left = -140
	stage_label.offset_top = 20
	stage_label.offset_right = -20
	stage_label.offset_bottom = 50
	stage_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	stage_label.add_theme_constant_override("shadow_offset_x", 1)
	stage_label.add_theme_constant_override("shadow_offset_y", 1)
	canvas.add_child(stage_label)
	_update_stage_display()

	# Game Over label (center)
	game_over_label = GoStyle.one_line(GoStyle.label("", GoTheme.ROLE_TITLE, GoUi.color(GoTheme.DANGER)))
	game_over_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	game_over_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	game_over_label.add_theme_constant_override("shadow_offset_x", 2)
	game_over_label.add_theme_constant_override("shadow_offset_y", 2)
	game_over_label.text = "GAME OVER"
	game_over_label.visible = false
	canvas.add_child(game_over_label)

	# Main menu (nearly full screen)
	main_menu = MainMenu.new()
	main_menu.anchor_left = 0.05
	main_menu.anchor_top = 0.05
	main_menu.anchor_right = 0.95
	main_menu.anchor_bottom = 0.95
	main_menu.offset_left = 0
	main_menu.offset_top = 0
	main_menu.offset_right = 0
	main_menu.offset_bottom = 0
	main_menu.menu_closed.connect(_on_main_menu_closed)
	main_menu.tactics_opened.connect(_on_tactics_opened)
	main_menu.skills_opened.connect(_on_skills_opened)
	main_menu.party_opened.connect(_on_party_opened)
	main_menu.infusions_opened.connect(_on_infusions_opened)
	canvas.add_child(main_menu)
	main_menu.setup(party)

	# Tactics editor (nearly full screen)
	tactics_editor = TacticsEditor.new()
	tactics_editor.anchor_left = 0.05
	tactics_editor.anchor_top = 0.05
	tactics_editor.anchor_right = 0.95
	tactics_editor.anchor_bottom = 0.95
	tactics_editor.offset_left = 0
	tactics_editor.offset_top = 0
	tactics_editor.offset_right = 0
	tactics_editor.offset_bottom = 0
	tactics_editor.editor_closed.connect(_on_tactics_editor_closed)
	canvas.add_child(tactics_editor)
	tactics_editor.setup(party)

	skill_grid = SkillGridScreen.new()
	skill_grid.anchor_left = 0.05
	skill_grid.anchor_top = 0.05
	skill_grid.anchor_right = 0.95
	skill_grid.anchor_bottom = 0.95
	skill_grid.editor_closed.connect(_on_skill_grid_closed)
	skill_grid.skill_learned.connect(_on_skill_learned)
	canvas.add_child(skill_grid)
	skill_grid.setup(party)

	party_screen = PartyScreen.new()
	party_screen.anchor_left = 0.05
	party_screen.anchor_top = 0.05
	party_screen.anchor_right = 0.95
	party_screen.anchor_bottom = 0.95
	party_screen.screen_closed.connect(_on_party_screen_closed)
	canvas.add_child(party_screen)
	party_screen.setup(party)

	infusion_screen = InfusionScreen.new()
	infusion_screen.anchor_left = 0.05
	infusion_screen.anchor_top = 0.05
	infusion_screen.anchor_right = 0.95
	infusion_screen.anchor_bottom = 0.95
	infusion_screen.screen_closed.connect(_on_infusion_screen_closed)
	canvas.add_child(infusion_screen)
	infusion_screen.setup(party, infusion_inventory)

	save_notice = GoStyle.label("", GoTheme.ROLE_BODY, GoUi.color(GoTheme.DANGER))
	save_notice.anchor_left = 0.2
	save_notice.anchor_right = 0.8
	save_notice.anchor_top = 0.02
	save_notice.anchor_bottom = 0.12
	save_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	save_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	canvas.add_child(save_notice)

	save_confirmation = GoStyle.one_line(GoStyle.label(""))
	save_confirmation.offset_left = 20
	save_confirmation.offset_top = 20
	save_confirmation.offset_right = 220
	save_confirmation.offset_bottom = 50
	save_confirmation.text = "Game saved"
	save_confirmation.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	save_confirmation.add_theme_constant_override("shadow_offset_x", 2)
	save_confirmation.add_theme_constant_override("shadow_offset_y", 2)
	save_confirmation.visible = false
	canvas.add_child(save_confirmation)

	spell_notice = GoStyle.label("", GoTheme.ROLE_BODY, GoUi.color(GoTheme.DANGER))
	spell_notice.anchor_left = 0.2
	spell_notice.anchor_right = 0.8
	spell_notice.anchor_top = 0.12
	spell_notice.anchor_bottom = 0.18
	spell_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	canvas.add_child(spell_notice)

	save_picker = SaveSlotPicker.new()
	save_picker.anchor_left = 0.15
	save_picker.anchor_top = 0.05
	save_picker.anchor_right = 0.85
	save_picker.anchor_bottom = 0.95
	save_picker.slot_chosen.connect(_on_save_slot_chosen)
	canvas.add_child(save_picker)
	save_picker.setup(saves)
	save_picker.visible = false

func _build_selection_cursor() -> void:
	selection_cursor = MeshInstance3D.new()
	selection_cursor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var torus = TorusMesh.new()
	torus.inner_radius = 0.6
	torus.outer_radius = 0.8
	selection_cursor.mesh = torus
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 1.0, 0.0, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 1.0, 0.0)
	mat.emission_energy_multiplier = 1.5
	selection_cursor.set_surface_override_material(0, mat)
	#selection_cursor.rotation_degrees.x = 90.0
	selection_cursor.visible = false
	add_child(selection_cursor)

func _build_command_cursor() -> void:
	command_cursor = MeshInstance3D.new()
	command_cursor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.18
	cone.height = 0.35
	command_cursor.mesh = cone
	command_cursor.rotation_degrees.x = 180.0
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.YELLOW
	material.emission_enabled = true
	material.emission = Color.YELLOW
	command_cursor.material_override = material
	command_cursor.visible = false
	add_child(command_cursor)

func _move_command_cursor(animate: bool) -> void:
	if command_cursor_tween and command_cursor_tween.is_valid():
		command_cursor_tween.kill()
	var destination := party[command_actor_index].global_position + COMMAND_CURSOR_OFFSET
	if animate:
		command_cursor_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		command_cursor_tween.tween_property(command_cursor, "global_position", destination, COMMAND_CURSOR_TWEEN_DURATION)
	else:
		command_cursor.global_position = destination
	command_cursor.visible = true

func _spawn_enemies() -> void:
	_clear_enemies()

	var boss_stage := current_stage % 10 == 0
	var enemy_count := mini(current_stage, 4)
	if boss_stage:
		enemy_count = 1 + randi_range(0, 2)
	elif current_stage > 4:
		enemy_count = 2 + (current_stage - 5) % 3
	var role_offset := 0 if current_stage <= 4 else (current_stage - 4) % 4
	var boss_role := randi_range(0, 3) if boss_stage else 0
	var clustered := current_stage > 1 and current_stage % 2 == 0

	for i in range(enemy_count):
		var is_boss := boss_stage and i == 0
		var role := boss_role if is_boss else (i + role_offset) % 4
		var enemy = _create_enemy(role, is_boss)
		enemy.add_to_group("enemies")
		enemy.process_mode = Node.PROCESS_MODE_PAUSABLE
		var angle = (TAU / enemy_count) * i + PI  # Start from north
		var radius = 2.0 if clustered else arena.arena_size * 0.3
		enemy.position = Vector3(cos(angle) * radius, 0.5, sin(angle) * radius - 3.0)
		enemy.party_members = party
		enemy.died.connect(_on_enemy_died)
		enemy.charge_started.connect(_on_enemy_charge_started)
		enemy.damage_taken.connect(_on_enemy_damage_taken)
		enemy.healed.connect(_on_enemy_healed)
		enemy.attack_missed.connect(_on_enemy_attack_missed)
		enemies.append(enemy)
		add_child(enemy)

func _clear_enemies() -> void:
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.remove_from_group("enemies")
			enemy.queue_free()
	enemies.clear()

func _create_enemy(index: int, is_boss: bool = false) -> Enemy:
	var enemy = Enemy.new()
	enemy.is_boss = is_boss

	var stats = CharacterStats.new()
	var enemy_names = ["Skeleton Minion", "Skeleton Warrior", "Skeleton Rogue", "Skeleton Mage"]
	var role := index % enemy_names.size()
	var enemy_speeds = [3.0, 1.75, 2.5, 2.35]
	stats.character_name = enemy_names[role] + " (Stage " + str(current_stage) + ")"
	stats.max_hp = 25 + current_stage * 15
	stats.current_hp = stats.max_hp
	stats.max_mp = 0
	stats.current_mp = 0
	stats.strength = 6 + current_stage
	stats.defense = 3 + floori((current_stage - 1) / 2.0)
	stats.agility = 4 + current_stage
	stats.luck = 3
	stats.weapon_pow = 3 + current_stage
	stats.level = current_stage
	enemy.stats = stats
	var affinities: Dictionary[StringName, int] = {}
	match role:
		2:
			affinities[&"fire"] = CombatDamage.Affinity.WEAK
			affinities[&"ice"] = CombatDamage.Affinity.RESISTANT
		3:
			var element: StringName = CombatDamage.ELEMENTS.pick_random()
			affinities[element] = [CombatDamage.Affinity.ABSORB, CombatDamage.Affinity.IMMUNE, CombatDamage.Affinity.WEAK].pick_random()
	enemy.affinities = affinities

	# Scale difficulty
	enemy.move_speed = enemy_speeds[role]
	enemy.attack_animation = ENEMY_ATTACK_ANIMATIONS[role]
	enemy.attack_range = 2.0
	enemy.charge_duration_min = maxf(0.8, 2.0 - current_stage * 0.15)
	enemy.charge_duration_max = maxf(1.5, 3.5 - current_stage * 0.2)
	match role:
		0:
			enemy.charge_duration_min *= 0.8
			enemy.charge_duration_max *= 0.8
		1:
			stats.max_hp = int(stats.max_hp * 1.4)
			stats.current_hp = stats.max_hp
			stats.defense += 3
			enemy.charge_duration_min *= 1.25
			enemy.charge_duration_max *= 1.25
		2:
			enemy.attack_range = 9.0
			enemy.keep_distance = true
		3:
			enemy.attack_range = 8.0
			enemy.keep_distance = true

	if is_boss:
		stats.character_name = "Boss " + stats.character_name
		stats.max_hp *= 2
		stats.current_hp = stats.max_hp
		stats.strength = ceili(stats.get_attack_power() * 1.5) - stats.get_weapon_power()
		stats.defense = ceili(stats.defense * 1.5)

	# Collision
	var col = CollisionShape3D.new()
	var shape = CapsuleShape3D.new()
	var size_multiplier := 1.4 if is_boss else 1.0
	shape.radius = 0.4 * size_multiplier
	shape.height = 1.4 * size_multiplier
	col.shape = shape
	col.position.y = 0.7 * size_multiplier
	enemy.add_child(col)

	# Skeleton model
	var model := (ENEMY_MODELS[role] as PackedScene).instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3.ONE * 0.7 * size_multiplier
	enemy.add_child(model)
	_attach_enemy_weapon(model, ENEMY_WEAPONS[role])

	# HP bar
	_add_hp_bar(enemy, Color(1.0, 0.6, 0.0))
	if is_boss:
		enemy.get_node("HPBar").position.y = 2.2 * size_multiplier

	return enemy

func _attach_enemy_weapon(model: Node3D, weapon_scene: PackedScene) -> void:
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if not skeleton:
		push_warning("Enemy model %s has no Skeleton3D for its weapon" % model.name)
		return
	var attachment := BoneAttachment3D.new()
	attachment.name = "WeaponAttachment"
	attachment.bone_name = "handslot.r"
	skeleton.add_child(attachment)

	var weapon := weapon_scene.instantiate() as Node3D
	weapon.name = "Weapon"
	weapon.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.0333, 0))
	attachment.add_child(weapon)

func _process(delta: float) -> void:
	_update_item_stock()
	_update_selection_cursor()

	# Game over countdown
	if is_game_over:
		game_over_timer -= delta
		if game_over_timer <= 0:
			_finish_game_over()
		return

	if get_tree().paused:
		return
	_handle_leader_movement()
	_handle_follower_formation(delta)
	_handle_tactics(delta)
	_update_camera_state()

func _update_item_stock() -> void:
	for item_id in items:
		var item: Dictionary = items[item_id]
		var slot := item_slots[item_id] as GoSlot
		var count: int = item["count"]
		var empty := count <= 0
		if slot.quantity != count or slot.disabled != empty or slot.tooltip_text != item["name"]:
			slot.tooltip_text = item["name"]
			slot.disabled = empty
			slot.quantity = count

func _input(event: InputEvent) -> void:
	if is_game_over:
		return

	# Escape quits the game (not a controller button, keyboard only)
	if event.is_action_pressed("quit_game"):
		get_tree().quit()
		return

	match game_state:
		GameState.NORMAL:
			_handle_normal_input(event)
		GameState.COMMAND_MENU:
			if event.is_action_pressed("tactics_prev_char"):
				_cycle_command_actor(-1)
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("tactics_next_char"):
				_cycle_command_actor(1)
				get_viewport().set_input_as_handled()
			elif command_menu.handle_input(event):
				get_viewport().set_input_as_handled()
		GameState.TARGET_SELECT:
			_handle_target_select_input(event)
		GameState.PARTY_TARGET_SELECT:
			_handle_party_target_select_input(event)
		GameState.MAIN_MENU:
			if main_menu.handle_input(event):
				get_viewport().set_input_as_handled()
		GameState.TACTICS_EDITOR:
			if tactics_editor.handle_input(event):
				get_viewport().set_input_as_handled()
		GameState.SKILL_GRID:
			if skill_grid.handle_input(event):
				get_viewport().set_input_as_handled()
		GameState.PARTY_SCREEN:
			if party_screen.handle_input(event):
				return
		GameState.INFUSION_SCREEN:
			if infusion_screen.handle_input(event):
				get_viewport().set_input_as_handled()
		GameState.SAVE_PICKER:
			if save_picker.handle_input(event):
				get_viewport().set_input_as_handled()

func _set_game_state(new_state: GameState) -> void:
	var action_target_view := new_state == GameState.TARGET_SELECT and command_menu.is_open
	if camera_controller.target_view_active and not action_target_view:
		camera_controller.end_target_view()
	elif action_target_view and not camera_controller.target_view_active:
		camera_controller.begin_target_view()
	game_state = new_state
	if new_state != GameState.COMMAND_MENU:
		if command_cursor_tween and command_cursor_tween.is_valid():
			command_cursor_tween.kill()
		command_cursor.visible = false
	# Pause while any menu is open
	get_tree().paused = command_menu.is_open or main_menu.is_open or tactics_editor.visible or skill_grid.visible or party_screen.visible or infusion_screen.visible or save_picker.visible
	camera_controller.process_mode = Node.PROCESS_MODE_ALWAYS if command_menu.is_open else Node.PROCESS_MODE_PAUSABLE

func _on_save_slot_chosen(slot: int) -> void:
	var result := saves.read_slot(slot)
	if result["ok"]:
		_restore_checkpoint(result)
	elif not result.get("empty", false):
		save_picker.show_error(result["error"])
		return
	active_save_slot = slot
	save_picker.visible = false
	_set_game_state(GameState.NORMAL)

func _restore_checkpoint(checkpoint: Dictionary) -> void:
	infusion_notice_queue.clear()
	infusion_notice_timer.stop()
	infusion_notice.hide()
	current_stage = checkpoint["arena"]
	for index in range(party.size()):
		var member := party[index]
		member.stats = checkpoint["characters"][index]["stats"]
		member.tactics = checkpoint["characters"][index]["tactics"]
		_reset_member_for_arena(member, index)
		member.tactic_cooldown = 0.0
	party[party_leader_index].is_leader = false
	party_leader_index = checkpoint["leader_index"]
	party[party_leader_index].is_leader = true
	camera_controller.follow_target = party[party_leader_index]
	_refresh_item_capacities()
	for item_id in items:
		items[item_id]["count"] = checkpoint["items"][item_id]
	infusion_inventory.clear()
	for id in InfusionInventory.all_ids():
		infusion_inventory.counts[id] = int(checkpoint.get("infusions", {}).get(String(id), 0))
	_update_stage_display()
	_update_item_stock()
	_clear_enemies()
	arena.activate_portal()
	camera_controller.snap_to_target()

func _save_checkpoint() -> void:
	if active_save_slot == 0:
		return
	var data := saves.capture(current_stage, party_leader_index, party, items, infusion_inventory)
	var result := saves.write_slot(active_save_slot, data)
	if not result["ok"]:
		_hide_save_confirmation()
		save_notice.text = "Autosave failed: %s" % result["error"]
		push_error(save_notice.text)
	else:
		save_notice.text = ""
		_show_save_confirmation()

func _show_save_confirmation() -> void:
	_hide_save_confirmation()
	save_confirmation.modulate.a = 1.0
	save_confirmation.visible = true
	save_confirmation_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	save_confirmation_tween.tween_interval(1.5)
	save_confirmation_tween.tween_property(save_confirmation, "modulate:a", 0.0, 0.5)
	save_confirmation_tween.tween_callback(save_confirmation.hide)

func _hide_save_confirmation() -> void:
	if save_confirmation_tween and save_confirmation_tween.is_valid():
		save_confirmation_tween.kill()
	save_confirmation.visible = false

func _reset_member_for_arena(member: PlayerCharacter, index: int) -> void:
	member.shell_remaining = 0.0
	member.position = Vector3(index * 2.0 - 2.0, 0.5, 5.0)
	member.velocity = Vector3.ZERO
	member.charge_action = ""
	member.charge_target = null
	member.set_last_enemy_target(null)
	member.charge_time = 0.0
	if member.stats.is_alive():
		member.state = PlayerCharacter.State.IDLE
	else:
		member.state = PlayerCharacter.State.DEAD
		member.death_position = member.global_position
	member.reset_visual_state()

func _handle_normal_input(event: InputEvent) -> void:
	if event.is_action_pressed("action_confirm"):
		var leader = party[party_leader_index]
		if is_instance_valid(leader) and leader.state != PlayerCharacter.State.DEAD:
			command_actor_index = party_leader_index
			_open_actor_menu()
			_set_game_state(GameState.COMMAND_MENU)
			_move_command_cursor(false)
	elif event.is_action_pressed("enemy_select_next") or event.is_action_pressed("enemy_select_prev"):
		# Enter enemy selection mode
		var alive_enemies = _get_alive_enemies()
		if not alive_enemies.is_empty():
			_set_game_state(GameState.TARGET_SELECT)
			selected_enemy_index = 0
			_show_enemy_info(alive_enemies[0])
	elif event.is_action_pressed("leader_switch_next"):
		_cycle_leader(1)
	elif event.is_action_pressed("leader_switch_prev"):
		_cycle_leader(-1)
	elif event.is_action_pressed("open_main_menu"):
		main_menu.open_menu()
		_set_game_state(GameState.MAIN_MENU)

func _handle_target_select_input(event: InputEvent) -> void:
	var alive_enemies = _get_alive_enemies()
	if alive_enemies.is_empty():
		command_menu.close_menu()
		pending_item_id = ""
		spell_notice.text = ""
		_set_game_state(GameState.NORMAL)
		enemy_info.hide_panel()
		return

	if event.is_action_pressed("enemy_select_next"):
		selected_enemy_index = (selected_enemy_index + 1) % alive_enemies.size()
		_show_enemy_info(alive_enemies[selected_enemy_index])
	elif event.is_action_pressed("enemy_select_prev"):
		selected_enemy_index = (selected_enemy_index - 1 + alive_enemies.size()) % alive_enemies.size()
		_show_enemy_info(alive_enemies[selected_enemy_index])
	elif event.is_action_pressed("action_confirm"):
		var actor = party[command_actor_index if command_menu.is_open else party_leader_index]
		selected_enemy_index = mini(selected_enemy_index, alive_enemies.size() - 1)
		var target = alive_enemies[selected_enemy_index]
		if pending_item_id.begins_with("magic:"):
			var spell := SpellBook.definition(StringName(pending_item_id.trim_prefix("magic:")))
			if not _manual_spell_target_valid(actor, spell, target):
				return
			actor.start_charge(pending_item_id, target, spell["charge_time"])
			pending_item_id = ""
		elif pending_item_id.begins_with("technique:"):
			var technique := TechniqueBook.definition(StringName(pending_item_id.trim_prefix("technique:")))
			if technique.is_empty() or not TechniqueBook.is_learned(actor.stats, technique["id"]) or actor.stats.current_mp < technique["mp_cost"] or not TechniqueBook.valid_target(target):
				spell_notice.text = "Technique or target is unavailable."
				return
			if actor.global_position.distance_to(target.global_position) > actor.stats.weapon_range:
				spell_notice.text = "Target is out of weapon range."
				return
			spell_notice.text = ""
			actor.start_charge(pending_item_id, target, technique["charge_time"])
			pending_item_id = ""
		else:
			# Normal attack
			actor.start_charge("attack", target, PlayerCharacter.ATTACK_CHARGE_DURATION)
		command_menu.close_menu()
		_set_game_state(GameState.NORMAL)
		enemy_info.hide_panel()
		selection_cursor.visible = false
	elif event.is_action_pressed("action_cancel"):
		command_menu.close_menu()
		pending_item_id = ""
		spell_notice.text = ""
		_set_game_state(GameState.NORMAL)
		enemy_info.hide_panel()
		selection_cursor.visible = false

func _handle_party_target_select_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu_up"):
		selected_party_index = (selected_party_index - 1 + party.size()) % party.size()
		character_info.selected_index = selected_party_index
	elif event.is_action_pressed("menu_down"):
		selected_party_index = (selected_party_index + 1) % party.size()
		character_info.selected_index = selected_party_index
	elif event.is_action_pressed("action_confirm"):
		if pending_item_id.begins_with("magic:"):
			var actor := party[command_actor_index]
			var spell := SpellBook.definition(StringName(pending_item_id.trim_prefix("magic:")))
			if _manual_spell_target_valid(actor, spell, party[selected_party_index]):
				actor.start_charge(pending_item_id, party[selected_party_index], spell["charge_time"])
				command_menu.close_menu()
				_set_game_state(GameState.NORMAL)
				selection_cursor.visible = false
				character_info.selected_index = -1
				pending_item_id = ""
				spell_notice.text = ""
		else:
			_use_item_on_party_member(selected_party_index)
	elif event.is_action_pressed("action_cancel"):
		command_menu.close_menu()
		_set_game_state(GameState.NORMAL)
		selection_cursor.visible = false
		character_info.selected_index = -1
		pending_item_id = ""
		spell_notice.text = ""

func _manual_spell_target_valid(caster: PlayerCharacter, spell: Dictionary, target: Node3D) -> bool:
	if spell.is_empty() or not SpellBook.is_learned(caster.stats, spell["id"]) or caster.stats.current_mp < spell["mp_cost"] or not SpellBook.valid_target(spell, target):
		spell_notice.text = "Spell or target is unavailable."
		return false
	if target is PlayerCharacter and spell.get("effect") in [&"heal", &"revive"] and TacticsEngine.is_target_reserved(target, caster, party):
		spell_notice.text = "Another character is already targeting this ally."
		return false
	if caster.global_position.distance_to(target.global_position) > spell["range"]:
		spell_notice.text = "Target is out of spell range."
		return false
	spell_notice.text = ""
	return true

func _use_item_on_party_member(index: int) -> void:
	if index < 0 or index >= party.size():
		return
	var target = party[index]
	if not is_instance_valid(target):
		return
	var actor := party[command_actor_index]
	if TacticsEngine.is_target_reserved(target, actor, party):
		return
	# Revive targets dead characters, other items target alive ones
	if pending_item_id == "revive":
		if target.state != PlayerCharacter.State.DEAD:
			return
	else:
		if target.state == PlayerCharacter.State.DEAD:
			return
	if pending_item_id.is_empty():
		return

	var item = items[pending_item_id]
	if item["count"] <= 0:
		return

	# Deduct item
	item["count"] -= 1

	actor.start_charge("item:" + pending_item_id, target, PlayerCharacter.ITEM_CHARGE_DURATION)

	command_menu.close_menu()
	_set_game_state(GameState.NORMAL)
	selection_cursor.visible = false
	character_info.selected_index = -1
	pending_item_id = ""

func _handle_leader_movement() -> void:
	if game_state != GameState.NORMAL:
		return
	var leader = party[party_leader_index]
	if not is_instance_valid(leader) or leader.state == PlayerCharacter.State.DEAD:
		return

	var input_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var cam_basis = camera_controller.get_camera_basis()
	leader.apply_leader_input(input_dir, cam_basis)
	camera_controller.is_player_moving = input_dir.length() > 0.1
	if input_dir.length() > 0.1:
		var move_dir = (cam_basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
		move_dir.y = 0
		camera_controller.player_move_direction = move_dir

func _handle_follower_formation(delta: float) -> void:
	var leader = party[party_leader_index]
	if not is_instance_valid(leader):
		return
	var slot := 0
	for i in range(party.size()):
		if i == party_leader_index:
			continue
		var follower = party[i]
		if is_instance_valid(follower):
			var offset: Vector3 = FORMATION_OFFSETS[slot].rotated(Vector3.UP, leader.global_rotation.y)
			follower.follow_target(leader.global_position + offset, delta)
		slot += 1

func _handle_tactics(delta: float) -> void:
	# Evaluate tactics for all party members (including leader when idle)
	for i in range(party.size()):
		var member = party[i]
		if not is_instance_valid(member) or member.state != PlayerCharacter.State.IDLE:
			continue
		member.tactic_cooldown -= delta
		if member.tactic_cooldown <= 0:
			var result = TacticsEngine.evaluate(member, member.tactics, party, enemies, party[party_leader_index], items)
			if not result.is_empty():
				member.start_charge(result["action"], result["target"], result["charge_time"])
				# Deduct item from inventory if it's an item action
				if result["action"].begins_with("item:"):
					var item_id = result["action"].trim_prefix("item:")
					if items.has(item_id):
						items[item_id]["count"] -= 1
			member.tactic_cooldown = PlayerCharacter.TACTIC_DELAY

func _find_nearest_enemy(pos: Vector3) -> Enemy:
	var nearest: Enemy = null
	var nearest_dist: float = INF
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.state != Enemy.State.DEAD:
			var dist = pos.distance_to(enemy.global_position)
			if dist < nearest_dist:
				nearest_dist = dist
				nearest = enemy
	return nearest

func _get_alive_enemies() -> Array[Enemy]:
	var alive: Array[Enemy] = []
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.state != Enemy.State.DEAD:
			alive.append(enemy)
	return alive

func _update_camera_state() -> void:
	pass

func _update_selection_cursor() -> void:
	match game_state:
		GameState.TARGET_SELECT:
			var alive_enemies = _get_alive_enemies()
			if not alive_enemies.is_empty() and selected_enemy_index < alive_enemies.size():
				var target = alive_enemies[selected_enemy_index]
				if is_instance_valid(target):
					selection_cursor.visible = true
					selection_cursor.global_position = target.global_position + Vector3(0, 0.1, 0)
		GameState.PARTY_TARGET_SELECT:
			if selected_party_index < party.size():
				var target = party[selected_party_index]
				if is_instance_valid(target):
					selection_cursor.visible = true
					selection_cursor.global_position = target.global_position + Vector3(0, 0.1, 0)
		_:
			selection_cursor.visible = false

func _show_enemy_info(enemy: Enemy) -> void:
	enemy_info.show_enemy(enemy)
	if camera_controller.target_view_active:
		camera_controller.focus_target(enemy)

func _cycle_leader(direction: int) -> void:
	# Find next alive party member
	var index = party_leader_index
	for i in range(party.size()):
		index = (index + direction + party.size()) % party.size()
		if is_instance_valid(party[index]) and party[index].state != PlayerCharacter.State.DEAD:
			_switch_leader(index)
			return

func _switch_leader(new_index: int) -> void:
	if new_index == party_leader_index:
		return
	if new_index < 0 or new_index >= party.size():
		return
	var new_leader = party[new_index]
	if not is_instance_valid(new_leader) or new_leader.state == PlayerCharacter.State.DEAD:
		return

	party[party_leader_index].is_leader = false
	party_leader_index = new_index
	party[party_leader_index].is_leader = true
	# Glide camera to new leader (don't snap)
	camera_controller.follow_target = party[party_leader_index]

func _open_actor_menu() -> void:
	var actions: Array[String] = ["Attack", "Item"]
	if not SpellBook.available_schools(party[command_actor_index].stats).is_empty():
		actions.insert(1, "Magic")
	for technique in TechniqueBook.TECHNIQUES:
		if TechniqueBook.is_learned(party[command_actor_index].stats, technique["id"]):
			actions.insert(1, "Techniques")
			break
	command_menu.actions = actions
	command_menu.open_menu()

func _cycle_command_actor(direction: int) -> void:
	var index := command_actor_index
	for i in range(party.size()):
		index = (index + direction + party.size()) % party.size()
		if is_instance_valid(party[index]) and party[index].state != PlayerCharacter.State.DEAD:
			if index != command_actor_index:
				command_actor_index = index
				_open_actor_menu()
				_move_command_cursor(true)
			return

func _on_action_selected(action: String) -> void:
	if action == "attack":
		var alive_enemies = _get_alive_enemies()
		if not alive_enemies.is_empty():
			command_menu.lock_selection()
			_set_game_state(GameState.TARGET_SELECT)
			selected_enemy_index = 0
			_show_enemy_info(alive_enemies[0])
		else:
			command_menu.close_menu()
			_set_game_state(GameState.NORMAL)
	elif action == "item":
		var item_list: Array[Dictionary] = []
		for key in items:
			item_list.append({"id": key, "name": items[key]["name"], "count": items[key]["count"]})
		command_menu.open_submenu(item_list)
	elif action == "magic":
		var actor = party[command_actor_index]
		var schools: Array[Dictionary] = []
		for school in SpellBook.available_schools(actor.stats):
			var name: String = "Arcane" if school == &"arcane" else SkillGrid.job_definition(school)["name"]
			schools.append({"id": String(school), "name": name, "kind": "school"})
		command_menu.open_submenu(schools)
	elif action == "techniques":
		var actor := party[command_actor_index]
		var techniques: Array[Dictionary] = []
		for technique in TechniqueBook.TECHNIQUES:
			if TechniqueBook.is_learned(actor.stats, technique["id"]):
				techniques.append({
					"id": String(technique["id"]), "name": technique["name"], "kind": "technique",
					"mp_cost": technique["mp_cost"], "disabled": actor.stats.current_mp < technique["mp_cost"],
				})
		command_menu.open_submenu(techniques)

func _on_magic_school_selected(school_id: String) -> void:
	var actor := party[command_actor_index]
	var spells: Array[Dictionary] = []
	for spell in SpellBook.SPELLS:
		if spell["school"] != StringName(school_id):
			continue
		var learned: bool = SpellBook.is_learned(actor.stats, spell["id"])
		var affordable: bool = actor.stats.current_mp >= spell["mp_cost"]
		spells.append({
			"id": String(spell["id"]), "name": spell["name"],
			"mp_cost": spell["mp_cost"], "disabled": not learned or not affordable,
		})
	command_menu.open_submenu(spells)

func _on_item_selected(item_id: String) -> void:
	pending_item_id = item_id
	command_menu.lock_selection()
	_set_game_state(GameState.PARTY_TARGET_SELECT)
	selected_party_index = 0
	character_info.selected_index = selected_party_index

func _on_magic_selected(spell_id: String) -> void:
	var actor := party[command_actor_index]
	var spell := SpellBook.definition(StringName(spell_id))
	if spell.is_empty() or not SpellBook.is_learned(actor.stats, StringName(spell_id)) or actor.stats.current_mp < spell["mp_cost"]:
		return
	pending_item_id = "magic:" + spell_id
	if spell["target"] in [&"ally", &"ko_ally"]:
		command_menu.lock_selection()
		_set_game_state(GameState.PARTY_TARGET_SELECT)
		selected_party_index = 0
		character_info.selected_index = selected_party_index
		return
	var alive_enemies = _get_alive_enemies()
	if not alive_enemies.is_empty():
		command_menu.lock_selection()
		_set_game_state(GameState.TARGET_SELECT)
		selected_enemy_index = 0
		_show_enemy_info(alive_enemies[0])
	else:
		pending_item_id = ""
		command_menu.close_menu()
		_set_game_state(GameState.NORMAL)

func _on_technique_selected(technique_id: String) -> void:
	var actor := party[command_actor_index]
	var technique := TechniqueBook.definition(StringName(technique_id))
	if technique.is_empty() or not TechniqueBook.is_learned(actor.stats, technique["id"]) or actor.stats.current_mp < technique["mp_cost"]:
		return
	var alive_enemies := _get_alive_enemies()
	if alive_enemies.is_empty():
		command_menu.close_menu()
		_set_game_state(GameState.NORMAL)
		return
	pending_item_id = "technique:" + technique_id
	command_menu.lock_selection()
	_set_game_state(GameState.TARGET_SELECT)
	selected_enemy_index = 0
	_show_enemy_info(alive_enemies[0])

func _on_menu_cancelled() -> void:
	_set_game_state(GameState.NORMAL)

func _on_main_menu_closed() -> void:
	_set_game_state(GameState.NORMAL)

func _on_tactics_opened() -> void:
	main_menu.is_open = false
	main_menu.visible = false
	tactics_editor.open_editor()
	_set_game_state(GameState.TACTICS_EDITOR)

func _on_tactics_editor_closed() -> void:
	main_menu.open_menu(false)
	_set_game_state(GameState.MAIN_MENU)

func _on_skills_opened() -> void:
	main_menu.is_open = false
	main_menu.visible = false
	skill_grid.open_editor(party_leader_index)
	_set_game_state(GameState.SKILL_GRID)

func _on_skill_grid_closed() -> void:
	main_menu.open_menu(false)
	_set_game_state(GameState.MAIN_MENU)

func _on_party_opened() -> void:
	main_menu.is_open = false
	main_menu.visible = false
	party_screen.open_screen(party_leader_index)
	_set_game_state(GameState.PARTY_SCREEN)

func _on_party_screen_closed() -> void:
	main_menu.open_menu(false)
	_set_game_state(GameState.MAIN_MENU)

func _on_infusions_opened() -> void:
	main_menu.is_open = false
	main_menu.visible = false
	infusion_screen.open_screen(party_leader_index)
	_set_game_state(GameState.INFUSION_SCREEN)

func _on_infusion_screen_closed() -> void:
	main_menu.open_menu(false)
	_set_game_state(GameState.MAIN_MENU)

func _on_skill_learned(character: PlayerCharacter) -> void:
	character.ensure_tactic_slots()
	_refresh_item_capacities()

func _refresh_item_capacities() -> void:
	for key in items:
		var capacity: int = items[key]["base_max"]
		for member in party:
			capacity += member.stats.item_capacity_bonus(StringName(key))
		items[key]["max"] = capacity

func _on_character_damage_taken(character: PlayerCharacter, amount: int, critical: bool) -> void:
	_spawn_floating_number(str(amount), Color(1.0, 0.6, 0.0), character.global_position, critical)

func _on_character_healed(character: PlayerCharacter, amount: int) -> void:
	_spawn_floating_number("+" + str(amount), Color(0.2, 1.0, 0.3), character.global_position)

func _on_character_levelled_up(character: PlayerCharacter) -> void:
	_spawn_floating_number("LEVEL UP! Lv" + str(character.stats.level), Color(1.0, 1.0, 0.3), character.global_position)

func _on_spell_cast(character: PlayerCharacter, spell_id: String, target: Node3D) -> void:
	var spell := SpellBook.definition(StringName(spell_id))
	if not spell.is_empty() and spell["effect"] != &"damage" and is_instance_valid(target):
		var projectile = FireProjectile.new()
		projectile.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(projectile)
		projectile.setup(character.global_position, target.global_position, FireProjectile.element_color(spell["element"]))

func _on_enemy_damage_taken(enemy: Enemy, amount: int, critical: bool) -> void:
	_spawn_floating_number(str(amount), Color(0.3, 0.6, 1.0), enemy.global_position, critical)

func _on_enemy_healed(enemy: Enemy, amount: int) -> void:
	_spawn_floating_number("+" + str(amount), Color(0.2, 1.0, 0.3), enemy.global_position)

func _on_enemy_attack_missed(_enemy: Enemy, target: Node3D) -> void:
	if is_instance_valid(target):
		_spawn_floating_number("MISS", Color(1.0, 0.8, 0.4), target.global_position)

func _spawn_floating_number(text: String, color: Color, pos: Vector3, critical: bool = false) -> void:
	var num = FloatingNumber.new()
	num.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(num)
	num.setup(text, color, pos, critical)

func _on_character_charge_started(character: PlayerCharacter, target: Node3D) -> void:
	if character.charge_action.begins_with("magic:"):
		var spell := SpellBook.definition(StringName(character.charge_action.trim_prefix("magic:")))
		if not spell.is_empty():
			_spawn_arc(character, target, FireProjectile.element_color(spell["element"]))
	elif character.charge_action.begins_with("item:"):
		_spawn_arc(character, target, Color(0.2, 1.0, 0.3))
	else:
		_spawn_arc(character, target, Color(0.3, 0.6, 1.0))

func _on_enemy_charge_started(enemy: Enemy, target: Node3D) -> void:
	_spawn_arc(enemy, target, Color(1.0, 0.6, 0.0))

func _spawn_arc(from_node: Node3D, to_node: Node3D, color: Color) -> void:
	if not is_instance_valid(from_node) or not is_instance_valid(to_node):
		return
	var arc = TargetArc.new()
	arc.process_mode = Node.PROCESS_MODE_PAUSABLE
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arc)
	arc.setup(from_node, to_node, color)

func _on_enemy_died(enemy: Enemy) -> void:
	var infusion_id := infusion_inventory.boss_reward() if enemy.is_boss else infusion_inventory.enemy_drop()
	if infusion_id != &"":
		infusion_notice_queue.append(infusion_id)
		if infusion_notice_timer.is_stopped():
			_show_next_infusion_notice()
	# Check if all enemies are dead
	var alive = _get_alive_enemies()
	if alive.is_empty():
		# The final attack awards EXP and MP after the death signal returns.
		_open_portal_and_save.call_deferred(current_stage)

func _show_next_infusion_notice() -> void:
	if infusion_notice_queue.is_empty():
		infusion_notice.hide()
		return
	var id: StringName = infusion_notice_queue.pop_front()
	var base := InfusionInventory.base_id(id)
	var content := GoStyle.row(GoUi.metric(GoTheme.GAP_SMALL))
	content.name = "InfusionNoticeContent"
	var icon_color := GoUi.color(InfusionScreen.INFUSION_COLORS.get(base, GoTheme.TEXT))
	var icon := GoUi.icons().node(InfusionScreen.INFUSION_ICONS[base], GoUi.metric(GoTheme.ICON_SIZE), icon_color)
	content.add_child(icon)
	var message := GoStyle.one_line(GoStyle.label("%s acquired" % infusion_inventory.name_for(id), GoTheme.ROLE_BODY))
	message.name = "Message"
	content.add_child(message)
	infusion_notice.set_content(content)
	infusion_notice_timer.start()

func _open_portal_and_save(stage: int) -> void:
	if stage != current_stage or arena.portal_active or not _get_alive_enemies().is_empty():
		return
	arena.activate_portal()
	var clear_exp := _arena_clear_exp(stage)
	for member in party:
		if is_instance_valid(member) and member.state != PlayerCharacter.State.DEAD:
			member.gain_exp(clear_exp)
	_save_checkpoint()

static func _arena_clear_exp(stage: int) -> int:
	return floori(15.0 * log(float(stage) + 1.0) / log(2.0))

func _on_character_died(character: PlayerCharacter) -> void:
	# Check if all party members are dead
	var any_alive = false
	for member in party:
		if is_instance_valid(member) and member.state != PlayerCharacter.State.DEAD:
			any_alive = true
			break

	if not any_alive:
		_game_over()
	elif character.is_leader:
		# Auto-switch to next alive member
		for i in range(party.size()):
			if is_instance_valid(party[i]) and party[i].state != PlayerCharacter.State.DEAD:
				_switch_leader(i)
				break

func _on_portal_entered() -> void:
	current_stage += 1
	_update_stage_display()
	_advance_stage()

func _advance_stage() -> void:
	# Fully heal the party between arenas.
	for i in range(party.size()):
		var member := party[i]
		if not is_instance_valid(member):
			continue
		var healed_amount := member.stats.max_hp - member.stats.current_hp
		member.stats.current_hp = member.stats.max_hp
		_reset_member_for_arena(member, i)
		if healed_amount > 0:
			member.hp_changed.emit(member)
			member.healed.emit(member, healed_amount)
		member.stats.current_mp = member.stats.max_mp

	# Replenish items
	_refresh_item_capacities()
	for key in items:
		items[key]["count"] = items[key]["max"]

	# Spawn new enemies
	arena.reset_portal()
	_spawn_enemies()

	# Reset camera
	camera_controller.snap_to_target()

func _update_stage_display() -> void:
	if stage_label:
		stage_label.text = "Stage %d" % current_stage

func _game_over() -> void:
	if is_game_over:
		return
	is_game_over = true
	game_over_label.visible = true
	game_over_timer = game_over_delay

func _finish_game_over() -> void:
	is_game_over = false
	game_over_label.visible = false
	current_stage -= (current_stage - 1) % 10
	_update_stage_display()
	for i in range(party.size()):
		if is_instance_valid(party[i]):
			party[i].stats.current_hp = party[i].stats.max_hp
			party[i].stats.current_mp = party[i].stats.max_mp
			_reset_member_for_arena(party[i], i)
	# Replenish items
	_refresh_item_capacities()
	for key in items:
		items[key]["count"] = items[key]["max"]
	arena.reset_portal()
	_spawn_enemies()
	camera_controller.snap_to_target()
