class_name PlayerCharacter
extends CharacterBody3D

signal hp_changed(character: PlayerCharacter)
signal charge_changed(character: PlayerCharacter)
signal died(character: PlayerCharacter)
signal charge_started(character: PlayerCharacter, target: Node3D)
signal damage_taken(character: PlayerCharacter, amount: int, critical: bool)
signal healed(character: PlayerCharacter, amount: int)
signal levelled_up(character: PlayerCharacter)
signal spell_cast(character: PlayerCharacter, spell_id: String, target: Node3D)

enum State { IDLE, CHARGING, ACTING, DEAD }

const MP_PER_DAMAGING_ATTACK := 2
const STATUS_DURATION := 30.0
const ATTACK_CHARGE_DURATION := 0.6
const ITEM_CHARGE_DURATION := ATTACK_CHARGE_DURATION * 0.75
const TACTIC_DELAY := 1.0

@export var stats: CharacterStats
@export var move_speed: float = 6.0
@export var is_leader: bool = false

var state: State = State.IDLE
var charge_time: float = 0.0
var charge_duration: float = 1.0
var charge_action: String = ""
var charge_target: Node3D = null
var last_enemy_target: Enemy = null
var acting_timer: float = 0.0
var acting_duration: float = 0.5
var death_position: Vector3 = Vector3.ZERO
var manual_movement_active: bool = false
var shell_remaining: float = 0.0

# Tactics
var tactics: Array[Tactic] = []
var tactic_cooldown: float = 0.0

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var portrait_color: Color = Color.WHITE
var animation_player: AnimationPlayer
var collision: CollisionShape3D
var hp_bar: MeshInstance3D

func ensure_tactic_slots() -> void:
	while tactics.size() < stats.tactic_slot_count():
		tactics.append(Tactic.new())

func _ready() -> void:
	# Find child nodes created programmatically
	for child in get_children():
		if child is CollisionShape3D:
			collision = child
		elif child.name == "HPBar":
			hp_bar = child
		elif child.name == "Model":
			animation_player = child.get_node("AnimationPlayer") as AnimationPlayer
	reset_visual_state()

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return

	shell_remaining = maxf(0.0, shell_remaining - delta)

	# Gravity
	if not is_on_floor():
		velocity.y -= gravity * delta

	match state:
		State.IDLE:
			_handle_idle(delta)
		State.CHARGING:
			_handle_charging(delta)
		State.ACTING:
			_handle_acting(delta)

	move_and_slide()
	_update_visual_animation()
	_update_hp_bar()

func _update_visual_animation() -> void:
	if not animation_player or state == State.ACTING or state == State.DEAD:
		return
	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	var moving := horizontal_velocity.length_squared() > 0.01
	if state == State.CHARGING and is_instance_valid(charge_target):
		var target_direction := charge_target.global_position - global_position
		if Vector2(target_direction.x, target_direction.z).length_squared() > 0.01:
			var target_angle := atan2(target_direction.x, target_direction.z)
			rotation.y = lerp_angle(rotation.y, target_angle, 0.15)
	elif moving:
		var target_angle := atan2(horizontal_velocity.x, horizontal_velocity.z)
		rotation.y = lerp_angle(rotation.y, target_angle, 0.15)
	if state == State.CHARGING and charge_action.begins_with("magic:"):
		var clip := &"Spellcasting"
		animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		if animation_player.current_animation != clip or not animation_player.is_playing():
			animation_player.speed_scale = 1.0
			animation_player.play(clip)
		return
	var clip := &"Walking_A" if moving else &"Idle"
	if animation_player.current_animation != clip or not animation_player.is_playing():
		animation_player.speed_scale = 1.0
		animation_player.play(clip)

func reset_visual_state() -> void:
	if not animation_player:
		return
	animation_player.speed_scale = 1.0
	if state == State.DEAD:
		animation_player.play(&"Death_A")
		animation_player.seek(animation_player.get_animation(&"Death_A").length, true)
		animation_player.pause()
	else:
		animation_player.play(&"Idle")

func _play_action_animation(action: String) -> void:
	if not animation_player:
		return
	var clip := &"1H_Melee_Attack_Chop"
	if action.begins_with("magic:"):
		clip = &"Spellcast_Shoot"
		animation_player.get_animation(clip).loop_mode = Animation.LOOP_NONE
	elif action.begins_with("item:"):
		clip = &"Use_Item"
	animation_player.speed_scale = animation_player.get_animation(clip).length / acting_duration
	animation_player.play(clip)

func _update_hp_bar() -> void:
	if hp_bar and stats:
		var ratio = clampf(float(stats.current_hp) / float(stats.max_hp), 0.0, 1.0)
		var mat = hp_bar.get_surface_override_material(0) as ShaderMaterial
		if mat:
			mat.set_shader_parameter("fill_ratio", ratio)

func _handle_idle(_delta: float) -> void:
	if is_leader:
		# Leader movement handled by input in main.gd
		pass
	else:
		# Non-leader: slow to stop when idle
		pass
		#velocity.x = move_toward(velocity.x, 0, move_speed)
		#velocity.z = move_toward(velocity.z, 0, move_speed)

func _handle_charging(delta: float) -> void:
	var is_magic := charge_action.begins_with("magic:")
	var is_technique := charge_action.begins_with("technique:")
	var spell := SpellBook.definition(StringName(charge_action.trim_prefix("magic:"))) if is_magic else {}
	if is_technique and not _technique_valid(TechniqueBook.definition(StringName(charge_action.trim_prefix("technique:")))):
		cancel_charge()
		return
	if is_magic and (spell.is_empty() or not SpellBook.is_learned(stats, spell["id"]) or stats.current_mp < spell["mp_cost"] or not SpellBook.valid_target(spell, charge_target)):
		cancel_charge()
		return
	if not is_instance_valid(charge_target):
		cancel_charge()
		return
	if charge_target is Enemy and charge_target.state == Enemy.State.DEAD:
		cancel_charge()
		return
	charge_time += delta
	charge_changed.emit(self)

	var distance := global_position.distance_to(charge_target.global_position)
	var action_range: float = spell["range"] if is_magic else stats.weapon_range
	if not (is_leader and manual_movement_active):
		if distance > action_range:
			var dir = (charge_target.global_position - global_position).normalized()
			dir.y = 0
			velocity.x = dir.x * move_speed * 0.5
			velocity.z = dir.z * move_speed * 0.5
		else:
			velocity.x = move_toward(velocity.x, 0, move_speed)
			velocity.z = move_toward(velocity.z, 0, move_speed)

	if charge_time >= charge_duration and distance <= action_range:
		_execute_action()

func _handle_acting(delta: float) -> void:
	acting_timer += delta
	velocity.x = move_toward(velocity.x, 0, move_speed)
	velocity.z = move_toward(velocity.z, 0, move_speed)
	if acting_timer >= acting_duration:
		state = State.IDLE
		tactic_cooldown = TACTIC_DELAY
		charge_changed.emit(self)

func start_charge(action: String, target: Node3D, duration: float) -> void:
	if state == State.DEAD:
		return
	# Cancel any existing charge (no credit for partial)
	manual_movement_active = false
	state = State.CHARGING
	charge_action = action
	charge_target = target
	if is_instance_valid(target) and target is Enemy and target.state != Enemy.State.DEAD:
		set_last_enemy_target(target)
	charge_duration = duration
	charge_time = 0.0
	charge_changed.emit(self)
	charge_started.emit(self, target)

func set_last_enemy_target(target: Enemy) -> void:
	if target == last_enemy_target and is_instance_valid(target):
		return
	if is_instance_valid(last_enemy_target):
		last_enemy_target.died.disconnect(_on_last_enemy_died)
		last_enemy_target.tree_exiting.disconnect(_on_last_enemy_exiting)
	last_enemy_target = target
	if is_instance_valid(last_enemy_target):
		last_enemy_target.died.connect(_on_last_enemy_died)
		last_enemy_target.tree_exiting.connect(_on_last_enemy_exiting)

func _on_last_enemy_died(_enemy: Enemy) -> void:
	set_last_enemy_target(null)

func _on_last_enemy_exiting() -> void:
	set_last_enemy_target(null)

func cancel_charge() -> void:
	if state == State.CHARGING:
		manual_movement_active = false
		if charge_action.begins_with("magic:") or charge_action.begins_with("technique:"):
			velocity.x = 0.0
			velocity.z = 0.0
		state = State.IDLE
		charge_action = ""
		charge_target = null
		charge_time = 0.0
		charge_changed.emit(self)

func _execute_action() -> void:
	if charge_action.begins_with("magic:"):
		var spell := SpellBook.definition(StringName(charge_action.trim_prefix("magic:")))
		if spell.is_empty() or not SpellBook.is_learned(stats, spell["id"]) or stats.current_mp < spell["mp_cost"] or not SpellBook.valid_target(spell, charge_target) or global_position.distance_to(charge_target.global_position) > spell["range"]:
			cancel_charge()
			return
	if charge_action.begins_with("technique:"):
		var technique := TechniqueBook.definition(StringName(charge_action.trim_prefix("technique:")))
		if not _technique_valid(technique) or global_position.distance_to(charge_target.global_position) > stats.weapon_range:
			cancel_charge()
			return
	state = State.ACTING
	acting_timer = 0.0
	if is_instance_valid(charge_target):
		var direction := charge_target.global_position - global_position
		if Vector2(direction.x, direction.z).length_squared() > 0.01:
			rotation.y = atan2(direction.x, direction.z)
	_play_action_animation(charge_action)

	if charge_action == "attack" and charge_target and is_instance_valid(charge_target):
		var damage = _calculate_damage()
		if charge_target.has_method("take_hit"):
			if charge_target is Enemy:
				var enemy := charge_target as Enemy
				var dealt: int = enemy.take_hit(damage, stats.weapon_elements(), stats.roll_critical_hit())
				if dealt > 0:
					stats.current_mp = mini(stats.max_mp, stats.current_mp + MP_PER_DAMAGING_ATTACK)
					if enemy.state == Enemy.State.DEAD:
						gain_exp(10 * enemy.stats.level)
			else:
				charge_target.take_hit(damage)
	elif charge_action.begins_with("magic:") and charge_target and is_instance_valid(charge_target):
		_execute_spell(SpellBook.definition(StringName(charge_action.trim_prefix("magic:"))))
	elif charge_action.begins_with("technique:") and charge_target and is_instance_valid(charge_target):
		_execute_technique(TechniqueBook.definition(StringName(charge_action.trim_prefix("technique:"))))
	elif charge_action.begins_with("item:") and charge_target and is_instance_valid(charge_target):
		var item_id = charge_action.trim_prefix("item:")
		match item_id:
			"potion":
				if charge_target is PlayerCharacter and charge_target.state != State.DEAD:
					var heal_amount = int(charge_target.stats.max_hp * 0.25)
					charge_target.stats.heal(heal_amount)
					charge_target.hp_changed.emit(charge_target)
					charge_target.healed.emit(charge_target, heal_amount)
			"hi_potion":
				if charge_target is PlayerCharacter and charge_target.state != State.DEAD:
					var heal_amount = int(charge_target.stats.max_hp * 0.50)
					charge_target.stats.heal(heal_amount)
					charge_target.hp_changed.emit(charge_target)
					charge_target.healed.emit(charge_target, heal_amount)
			"revive":
				if charge_target is PlayerCharacter and charge_target.state == State.DEAD:
					charge_target.revive(0.25)

	charge_action = ""
	charge_target = null
	charge_time = 0.0
	charge_changed.emit(self)

func _calculate_damage() -> int:
	var base_damage = stats.get_attack_power()
	# Simple variance
	var variance = randf_range(0.85, 1.15)
	return maxi(1, int(base_damage * variance))

func _technique_valid(technique: Dictionary) -> bool:
	return not technique.is_empty() and TechniqueBook.is_learned(stats, technique["id"]) and stats.current_mp >= technique["mp_cost"] and TechniqueBook.valid_target(charge_target)

func _execute_technique(technique: Dictionary) -> void:
	stats.current_mp -= technique["mp_cost"]
	var targets: Array[Enemy] = []
	if technique["id"] == &"sweeping_strike":
		for candidate in get_tree().get_nodes_in_group("enemies"):
			if candidate is Enemy and TechniqueBook.valid_target(candidate) and candidate.global_position.distance_to(charge_target.global_position) <= TechniqueBook.AREA_RADIUS:
				targets.append(candidate)
	else:
		targets.append(charge_target as Enemy)
	for enemy in targets:
		var damage := maxi(1, int(_calculate_damage() * float(technique["power"])))
		var defense_factor := 0.5 if technique["id"] == &"piercing_shot" else 1.0
		var dealt := enemy.take_hit(damage, stats.weapon_elements(), stats.roll_critical_hit(), defense_factor)
		if dealt <= 0:
			continue
		if enemy.state == Enemy.State.DEAD:
			gain_exp(10 * enemy.stats.level)
			continue
		match technique["id"]:
			&"disrupting_strike":
				if enemy.state == Enemy.State.CHARGING:
					enemy.charge_time = 0.0
			&"weakening_strike": enemy.weakened_remaining = TechniqueBook.STATUS_DURATION
			&"pinning_shot": enemy.pinned_remaining = TechniqueBook.STATUS_DURATION

func _execute_spell(spell: Dictionary) -> void:
	if spell["effect"] not in [&"damage", &"heal", &"revive", &"shell", &"darkness", &"sleep"]:
		push_error("Unsupported spell effect: %s" % spell["effect"])
		return
	stats.current_mp -= spell["mp_cost"]
	spell_cast.emit(self, String(spell["id"]), charge_target)
	if spell["effect"] == &"damage":
		var targets: Array[Enemy] = []
		if spell["target"] == &"all_enemies":
			for candidate in get_tree().get_nodes_in_group("enemies"):
				if candidate is Enemy and SpellBook.valid_target(spell, candidate) and candidate.global_position.distance_to(charge_target.global_position) <= SpellBook.AREA_RADIUS:
					targets.append(candidate)
		else:
			targets.append(charge_target as Enemy)
		var effective_magic := stats.get_magic_power(spell["school"])
		var power: float = (2.0 * effective_magic + 1.5 * stats.level) * spell["power"] * stats.infusion_spell_power_multiplier(spell)
		var elements: Array[StringName] = []
		if spell["element"] != &"":
			elements.append(spell["element"])
		for enemy in targets:
			if enemy != charge_target:
				spell_cast.emit(self, String(spell["id"]), enemy)
			var varied_power := power * randf_range(0.9, 1.1)
			FireProjectile.launch_damage(self, enemy, FireProjectile.element_color(spell["element"]), &"spell", varied_power, elements, stats.roll_critical_hit())
	elif spell["effect"] == &"heal":
		var target := charge_target as PlayerCharacter
		var before := target.stats.current_hp
		target.stats.heal(maxi(1, int(target.stats.max_hp * spell["heal_fraction"])))
		var healed := target.stats.current_hp - before
		if healed > 0:
			target.hp_changed.emit(target)
			target.healed.emit(target, healed)
	elif spell["effect"] == &"revive":
		var target := charge_target as PlayerCharacter
		target.revive(spell["heal_fraction"])
	elif spell["effect"] == &"shell":
		var target := charge_target as PlayerCharacter
		target.shell_remaining = STATUS_DURATION
	elif spell["effect"] == &"darkness":
		var target := charge_target as Enemy
		target.darkness_remaining = STATUS_DURATION
	elif spell["effect"] == &"sleep":
		var target := charge_target as Enemy
		target.sleep_remaining = STATUS_DURATION

func take_hit(damage: int, critical: bool = false) -> void:
	if state == State.DEAD:
		return
	var defense := float(stats.defense) * (1.5 if shell_remaining > 0.0 else 1.0)
	var reduced := maxi(1, floori(damage - defense))
	reduced = CombatDamage.apply_critical(reduced, critical)
	stats.take_damage(reduced)
	hp_changed.emit(self)
	damage_taken.emit(self, reduced, critical)
	if not stats.is_alive():
		_die()

func _die() -> void:
	state = State.DEAD
	shell_remaining = 0.0
	death_position = global_position
	velocity = Vector3.ZERO
	if animation_player:
		animation_player.speed_scale = 1.0
		animation_player.play(&"Death_A")
	died.emit(self)

func gain_exp(amount: int) -> void:
	if state == State.DEAD:
		return
	if stats.gain_exp(amount):
		levelled_up.emit(self)

func revive(heal_pct: float) -> void:
	if state != State.DEAD:
		return
	stats.current_hp = maxi(1, int(stats.max_hp * heal_pct))
	state = State.IDLE
	# Restore at death position
	global_position = death_position
	reset_visual_state()
	hp_changed.emit(self)
	healed.emit(self, stats.current_hp)

func get_charge_progress() -> float:
	if state == State.CHARGING and charge_duration > 0:
		return charge_time / charge_duration
	elif state == State.ACTING:
		return 1.0
	return 0.0

func get_charge_text() -> String:
	var display = charge_action
	if display.begins_with("item:"):
		display = display.trim_prefix("item:").replace("_", " ").capitalize()
	elif display.begins_with("magic:"):
		display = display.trim_prefix("magic:").replace("_", " ").capitalize()
	elif display.begins_with("technique:"):
		display = display.trim_prefix("technique:").replace("_", " ").capitalize()
	if state == State.CHARGING:
		return display.capitalize() + "..."
	elif state == State.ACTING:
		return display.capitalize() + "!"
	return ""

func apply_leader_input(input_dir: Vector2, cam_basis: Basis) -> void:
	if state == State.DEAD:
		return
	manual_movement_active = state == State.CHARGING and is_instance_valid(charge_target) and input_dir.length() > 0.1
	if input_dir.length() > 0.1:
		# Manual input overrides automatic (charge) movement
		var dir = (cam_basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
		dir.y = 0
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		# Face movement direction
		if dir.length() > 0.1:
			var target_angle = atan2(dir.x, dir.z)
			rotation.y = lerp_angle(rotation.y, target_angle, 0.15)
	elif state == State.IDLE:
		# Only slow to stop when idle; charging handles its own movement
		velocity.x = move_toward(velocity.x, 0, move_speed)
		velocity.z = move_toward(velocity.z, 0, move_speed)

func follow_target(target_pos: Vector3, _delta: float) -> void:
	if state != State.IDLE or is_leader:
		return
	var direction := target_pos - global_position
	direction.y = 0
	if direction.length() > 1.0:
		var dir := direction.normalized()
		velocity.x = dir.x * move_speed * 0.8
		velocity.z = dir.z * move_speed * 0.8
	else:
		velocity.x = move_toward(velocity.x, 0, move_speed)
		velocity.z = move_toward(velocity.z, 0, move_speed)
