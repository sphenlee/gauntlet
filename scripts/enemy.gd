class_name Enemy
extends CharacterBody3D

signal hp_changed(enemy: Enemy)
signal died(enemy: Enemy)
signal charge_started(enemy: Enemy, target: Node3D)
signal damage_taken(enemy: Enemy, amount: int, critical: bool)
signal healed(enemy: Enemy, amount: int)
signal attack_missed(enemy: Enemy, target: Node3D)
signal ranged_attack(enemy: Enemy, target: Node3D)

enum State { IDLE, CHARGING, ACTING, DEAD }

const DamageResolver = preload("res://resources/combat_damage.gd")
const DEATH_ANIMATION := &"Death_C_Skeletons"
const DEATH_FADE_DURATION := 1.5

@export var stats: CharacterStats
@export var move_speed: float = 2.5
@export var attack_range: float = 2.0
@export var charge_duration_min: float = 1.5
@export var charge_duration_max: float = 3.0
@export var keep_distance: bool = false
var attack_animation: StringName = &"1H_Melee_Attack_Slice_Horizontal"
var is_boss: bool = false
@export var affinities: Dictionary[StringName, int]:
	get:
		return _affinities.duplicate()
	set(value):
		if not set_affinities(value):
			push_warning("Invalid enemy affinities: use valid nonempty elements and at most one absorption.")

var _affinities: Dictionary[StringName, int] = {}

var state: State = State.IDLE
var charge_time: float = 0.0
var charge_duration: float = 2.0
var charge_target: Node3D = null
var acting_timer: float = 0.0
var acting_duration: float = 0.5
var think_timer: float = 0.0
var think_delay: float = 1.0
var darkness_remaining: float = 0.0
var sleep_remaining: float = 0.0
var weakened_remaining: float = 0.0
var pinned_remaining: float = 0.0

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var party_members: Array = []
var mesh: MeshInstance3D
var collision: CollisionShape3D
var hp_bar: MeshInstance3D
var animation_player: AnimationPlayer

func _ready() -> void:
	for child in get_children():
		if child is MeshInstance3D and child.name != "HPBar":
			mesh = child
		elif child is CollisionShape3D:
			collision = child
		elif child.name == "HPBar":
			hp_bar = child
		elif child.name == "Model":
			animation_player = child.get_node("AnimationPlayer") as AnimationPlayer
			for descendant in child.find_children("*", "MeshInstance3D", true, false):
				mesh = descendant
				break
	think_timer = randf_range(0.5, think_delay)

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return

	darkness_remaining = maxf(0.0, darkness_remaining - delta)
	var asleep := sleep_remaining > 0.0
	sleep_remaining = maxf(0.0, sleep_remaining - delta)
	weakened_remaining = maxf(0.0, weakened_remaining - delta)
	var slowed_delta := minf(delta, pinned_remaining)
	pinned_remaining = maxf(0.0, pinned_remaining - delta)
	if not is_on_floor():
		velocity.y -= gravity * delta

	if asleep:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	match state:
		State.IDLE:
			_handle_idle(delta)
		State.CHARGING:
			_handle_charging(delta, delta - slowed_delta * 0.5)
		State.ACTING:
			_handle_acting(delta)

	move_and_slide()
	_update_visual_animation()
	_update_hp_bar()

func _update_visual_animation() -> void:
	if not animation_player or state == State.DEAD or state == State.ACTING:
		return
	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	var moving := horizontal_velocity.length_squared() > 0.01
	var clip := &"Walking_A" if moving else &"Idle"
	if animation_player.has_animation(clip) and (animation_player.current_animation != clip or not animation_player.is_playing()):
		animation_player.speed_scale = 1.0
		animation_player.play(clip)

func _update_hp_bar() -> void:
	if hp_bar and stats:
		var ratio = clampf(float(stats.current_hp) / float(stats.max_hp), 0.0, 1.0)
		var mat = hp_bar.get_surface_override_material(0) as ShaderMaterial
		if mat:
			mat.set_shader_parameter("fill_ratio", ratio)

func _handle_idle(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, move_speed)
	velocity.z = move_toward(velocity.z, 0, move_speed)

	think_timer -= delta
	if think_timer <= 0:
		_pick_target_and_attack()
		think_timer = randf_range(think_delay * 0.5, think_delay * 1.5)

func _handle_charging(delta: float, charge_delta: float = -1.0) -> void:
	charge_time += delta if charge_delta < 0.0 else charge_delta

	# Move toward target
	if charge_target and is_instance_valid(charge_target):
		var dist = global_position.distance_to(charge_target.global_position)
		if dist > attack_range:
			var dir = (charge_target.global_position - global_position).normalized()
			dir.y = 0
			velocity.x = dir.x * move_speed
			velocity.z = dir.z * move_speed
			# Face target
			var target_angle = atan2(dir.x, dir.z)
			rotation.y = lerp_angle(rotation.y, target_angle, 0.1)
		elif keep_distance and dist < attack_range * 0.5:
			var dir = (global_position - charge_target.global_position).normalized()
			dir.y = 0
			velocity.x = dir.x * move_speed
			velocity.z = dir.z * move_speed
			var target_angle = atan2(-dir.x, -dir.z)
			rotation.y = lerp_angle(rotation.y, target_angle, 0.1)
		else:
			velocity.x = move_toward(velocity.x, 0, move_speed)
			velocity.z = move_toward(velocity.z, 0, move_speed)
	else:
		# Target died or invalid, pick new one
		state = State.IDLE
		return

	if charge_time >= charge_duration:
		_execute_attack()

func _handle_acting(delta: float) -> void:
	acting_timer += delta
	velocity.x = move_toward(velocity.x, 0, move_speed)
	velocity.z = move_toward(velocity.z, 0, move_speed)
	if acting_timer >= acting_duration:
		state = State.IDLE

func _pick_target_and_attack() -> void:
	var alive = party_members.filter(func(p): return is_instance_valid(p) and p.state != PlayerCharacter.State.DEAD)
	if alive.is_empty():
		return
	charge_target = alive[randi() % alive.size()]
	charge_duration = randf_range(charge_duration_min, charge_duration_max)
	charge_time = 0.0
	state = State.CHARGING
	charge_started.emit(self, charge_target)

func _execute_attack() -> void:
	state = State.ACTING
	acting_timer = 0.0
	if animation_player and animation_player.has_animation(attack_animation):
		animation_player.speed_scale = 1.0
		acting_duration = animation_player.get_animation(attack_animation).length
		animation_player.play(attack_animation)

	if charge_target and is_instance_valid(charge_target):
		var dist = global_position.distance_to(charge_target.global_position)
		if dist <= attack_range * 1.5:  # Small grace range
			if keep_distance:
				ranged_attack.emit(self, charge_target)
			var damage = _calculate_damage()
			if charge_target is PlayerCharacter:
				var chance := 100.0 / (100.0 + maxf(0.0, charge_target.stats.agility))
				var hit := darkness_remaining <= 0.0 and randf() < chance
				var critical := stats.roll_critical_hit() if hit else false
				if keep_distance:
					FireProjectile.launch_damage(self, charge_target, Color(1.0, 0.6, 0.0), &"weapon", damage, [], critical, not hit)
				elif hit:
					charge_target.take_hit(damage, critical)
				else:
					attack_missed.emit(self, charge_target)
			elif keep_distance:
				FireProjectile.launch_damage(self, charge_target, Color(1.0, 0.6, 0.0), &"weapon", damage, [], false)
			elif charge_target.has_method("take_hit"):
				charge_target.take_hit(damage)

	charge_target = null
	charge_time = 0.0

func _calculate_damage() -> int:
	var base := float(stats.get_attack_power())
	if weakened_remaining > 0.0:
		base *= 0.75
	var variance = randf_range(0.85, 1.15)
	return maxi(1, int(base * variance))

func set_affinities(value: Dictionary[StringName, int]) -> bool:
	var absorbed := 0
	for element in value:
		if element == &"" or value[element] < DamageResolver.Affinity.NEUTRAL or value[element] > DamageResolver.Affinity.ABSORB:
			return false
		if value[element] == DamageResolver.Affinity.ABSORB:
			absorbed += 1
	if absorbed > 1:
		return false
	_affinities = value.duplicate()
	return true

func take_hit(damage: int, elements: Array[StringName] = [], critical: bool = false, defense_factor: float = 1.0) -> int:
	if state != State.DEAD and stats.is_alive():
		sleep_remaining = 0.0
	return _apply_combat_damage(float(damage), defense_factor, elements, critical)

func take_spell_hit(power: float, elements: Array[StringName] = [], critical: bool = false) -> int:
	return _apply_combat_damage(power, 0.5, elements, critical)

func _apply_combat_damage(power: float, defense_factor: float, elements: Array[StringName], critical: bool) -> int:
	if state == State.DEAD or not stats.is_alive():
		return 0
	var amount := DamageResolver.resolve(power, float(stats.defense), defense_factor, elements, _affinities)
	amount = DamageResolver.apply_critical(amount, critical)
	var previous_hp := stats.current_hp
	if amount > 0:
		stats.take_damage(amount)
		amount = previous_hp - stats.current_hp
	elif amount < 0:
		stats.heal(-amount)
		amount = previous_hp - stats.current_hp
	if amount == 0:
		return 0
	hp_changed.emit(self)
	if amount > 0:
		damage_taken.emit(self, amount, critical)
		_flash_damage()
		if not stats.is_alive():
			_die()
	else:
		healed.emit(self, -amount)
	return amount

func _flash_damage() -> void:
	if mesh:
		var mat = mesh.get_surface_override_material(0)
		if mat:
			var original_color = mat.albedo_color
			mat.albedo_color = Color.WHITE
			var tween = create_tween()
			tween.tween_property(mat, "albedo_color", original_color, 0.2)

func _die() -> void:
	state = State.DEAD
	darkness_remaining = 0.0
	sleep_remaining = 0.0
	weakened_remaining = 0.0
	pinned_remaining = 0.0
	if hp_bar:
		hp_bar.visible = false
	died.emit(self)
	if animation_player and animation_player.has_animation(DEATH_ANIMATION):
		animation_player.speed_scale = 1.0
		animation_player.animation_finished.connect(_on_death_animation_finished, CONNECT_ONE_SHOT)
		animation_player.play(DEATH_ANIMATION)
		return

	var tween = create_tween()
	tween.tween_property(self, "rotation_degrees:z", -90.0, 0.5)
	tween.tween_property(self, "position:y", position.y - 0.5, 0.3)
	tween.tween_callback(_begin_death_fade)

func _on_death_animation_finished(animation: StringName) -> void:
	if animation == DEATH_ANIMATION:
		_begin_death_fade()

func _begin_death_fade() -> void:
	var fade_materials: Array[StandardMaterial3D] = []
	for mesh_instance in find_children("*", "MeshInstance3D", true, false):
		var mesh := mesh_instance as MeshInstance3D
		for surface_index in mesh.mesh.get_surface_count() if mesh.mesh else 0:
			var source_material := mesh.get_active_material(surface_index)
			if not source_material is StandardMaterial3D:
				continue
			var material := (source_material as StandardMaterial3D).duplicate() as StandardMaterial3D
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mesh.set_surface_override_material(surface_index, material)
			fade_materials.append(material)

	if fade_materials.is_empty():
		queue_free()
		return

	var tween := create_tween()
	for material in fade_materials:
		var color := material.albedo_color
		color.a = 0.0
		tween.parallel().tween_property(material, "albedo_color", color, DEATH_FADE_DURATION)
	tween.tween_callback(queue_free)

func get_charge_progress() -> float:
	if state == State.CHARGING and charge_duration > 0:
		return charge_time / charge_duration
	return 0.0
