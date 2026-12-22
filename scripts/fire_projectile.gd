class_name FireProjectile
extends MeshInstance3D

var speed: float = 12.0
var target_pos: Vector3
var lifetime: float = 3.0
var elapsed: float = 0.0
var spell_color := Color(1.0, 0.4, 0.0)
var target_ref: WeakRef
var source_ref: WeakRef
var damage_kind: StringName = &""
var damage_power: float = 0.0
var damage_elements: Array[StringName] = []
var critical: bool = false
var missed: bool = false

static func launch_damage(source: Node3D, target: Node3D, color: Color, kind: StringName, power: float, elements: Array[StringName], is_critical: bool, is_missed: bool = false) -> FireProjectile:
	var projectile := FireProjectile.new()
	projectile.process_mode = Node.PROCESS_MODE_PAUSABLE
	source.get_parent().add_child(projectile)
	projectile.setup(source.global_position, target.global_position, color)
	projectile.target_ref = weakref(target)
	projectile.source_ref = weakref(source)
	projectile.damage_kind = kind
	projectile.damage_power = power
	projectile.damage_elements = elements.duplicate()
	projectile.critical = is_critical
	projectile.missed = is_missed
	return projectile

static func element_color(element: StringName) -> Color:
	match element:
		&"earth": return Color(0.65, 0.4, 0.15)
		&"water": return Color(0.15, 0.5, 1.0)
		&"air": return Color(0.45, 1.0, 0.65)
		&"ice": return Color(0.65, 0.9, 1.0)
		&"lightning": return Color(1.0, 0.9, 0.2)
		&"fire": return Color(1.0, 0.4, 0.0)
	return Color(0.85, 0.6, 1.0)

func setup(from: Vector3, to: Vector3, color: Color = Color(1.0, 0.4, 0.0)) -> void:
	global_position = from + Vector3(0, 1.0, 0)
	target_pos = to + Vector3(0, 0.5, 0)
	spell_color = color

	# Fire ball mesh
	var sphere = SphereMesh.new()
	sphere.radius = 0.2
	sphere.height = 0.4
	mesh = sphere

	var mat = StandardMaterial3D.new()
	mat.albedo_color = spell_color
	mat.emission_enabled = true
	mat.emission = spell_color
	mat.emission_energy_multiplier = 3.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	set_surface_override_material(0, mat)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if target_ref:
		var target := target_ref.get_ref() as Node3D
		if not is_instance_valid(target) or target.is_queued_for_deletion() or not target.is_inside_tree():
			queue_free()
			return
		target_pos = target.global_position + Vector3(0, 0.5, 0)
	var travel_time := minf(delta, maxf(0.0, lifetime - elapsed))
	elapsed += travel_time
	global_position = global_position.move_toward(target_pos, speed * travel_time)
	if global_position.distance_to(target_pos) < 0.5:
		_apply_impact()
		_explode()
	elif elapsed >= lifetime:
		queue_free()

func _apply_impact() -> void:
	if not target_ref:
		return
	var target := target_ref.get_ref() as Node3D
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return
	var source: Object = source_ref.get_ref() if source_ref else null
	if damage_kind == &"spell" and target is Enemy:
		var damage: int = target.take_spell_hit(damage_power, damage_elements, critical)
		if damage > 0 and target.state == Enemy.State.DEAD and is_instance_valid(source) and source is PlayerCharacter:
			source.gain_exp(10 * target.stats.level)
	elif damage_kind == &"weapon":
		if missed:
			if is_instance_valid(source) and source is Enemy:
				source.attack_missed.emit(source, target)
		elif target is PlayerCharacter:
			target.take_hit(int(damage_power), critical)
		elif target.has_method("take_hit"):
			target.take_hit(int(damage_power))

func _explode() -> void:
	# Spawn a quick flash
	var flash = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 0.8
	sphere.height = 1.6
	flash.mesh = sphere

	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(spell_color.r, spell_color.g, spell_color.b, 0.6)
	mat.emission_enabled = true
	mat.emission = spell_color
	mat.emission_energy_multiplier = 2.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash.set_surface_override_material(0, mat)
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	get_parent().add_child(flash)
	flash.global_position = target_pos

	# Fade and remove the flash
	var tween = flash.create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	tween.tween_property(mat, "emission_energy_multiplier", 0.0, 0.3)
	tween.tween_callback(flash.queue_free)

	queue_free()
