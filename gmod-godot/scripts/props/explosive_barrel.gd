class_name ExplosiveBarrel
extends PropBase

## Iconic HL2/GMod red explosive barrel with radial blast impulse, fireball, and chain reactions.

var _exploded: bool = false


func _ready() -> void:
	max_health = 35.0
	flammable = true
	super._ready()
	body_entered.connect(_on_barrel_impact)


func _on_barrel_impact(_body: Node) -> void:
	if _last_speed > 10.5 and not _exploded:
		take_damage((_last_speed - 9.0) * 8.0)


func take_damage(amount: float, _hit_pos: Vector3 = Vector3.ZERO) -> void:
	if _exploded:
		return
	health -= amount
	if health > 0.0 and health < max_health * 0.65 and not is_burning:
		ignite(3.5)
	if health <= 0.0:
		explode()


func explode() -> void:
	if _exploded:
		return
	_exploded = true
	var center := global_position
	var radius := 9.5
	var max_force := 950.0

	SoundManager.play_3d("explosion", center, randf_range(0.92, 1.08), 3.0, 90.0)
	_spawn_explosion_vfx(center)
	if absf(center.x - GmConstruct.WATER_CENTER.x) < GmConstruct.WATER_HALF_SIZE.x and absf(center.z - GmConstruct.WATER_CENTER.y) < GmConstruct.WATER_HALF_SIZE.y and center.y < 2.2:
		WaterSplashFX.spawn_splash(get_tree().current_scene, Vector3(center.x, GmConstruct.WATER_LEVEL, center.z), 2.8)
		SoundManager.play_3d("step_water", center, 0.72, 2.0)

	# Radial impulse on props & chain reaction on barrels
	for n in get_tree().get_nodes_in_group("physics_props"):
		if n == self or not is_instance_valid(n):
			continue
		if n is RigidBody3D:
			var rb := n as RigidBody3D
			var diff := rb.global_position - center
			var dist := diff.length()
			if dist < radius:
				var falloff := 1.0 - (dist / radius)
				var dir := (diff + Vector3(0, 0.85, 0)).normalized()
				if rb is PropBase and not (rb as PropBase).is_frozen:
					rb.sleeping = false
					rb.apply_central_impulse(dir * max_force * falloff)
				elif not rb.freeze:
					rb.sleeping = false
					rb.apply_central_impulse(dir * max_force * falloff)
				if rb.has_method("take_damage"):
					rb.take_damage(95.0 * falloff, center)

	# Push player if nearby
	for p in get_tree().get_nodes_in_group("player"):
		if p is CharacterBody3D:
			var diff: Vector3 = p.global_position + Vector3.UP - center
			var dist := diff.length()
			if dist < radius:
				var falloff := 1.0 - (dist / radius)
				p.velocity += (diff.normalized() + Vector3.UP * 0.45).normalized() * 18.0 * falloff
				if p.has_method("take_damage"):
					p.take_damage(int(40.0 * falloff))

	queue_free()


func _spawn_explosion_vfx(pos: Vector3) -> void:
	var root := get_tree().current_scene
	if not root:
		return
	var vfx := Node3D.new()
	root.add_child(vfx)
	vfx.global_position = pos

	var sphere := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sphere.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.12, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.08)
	mat.emission_energy_multiplier = 4.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere.material_override = mat
	vfx.add_child(sphere)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.2)
	light.light_energy = 12.0
	light.omni_range = 16.0
	vfx.add_child(light)

	var tw := vfx.create_tween()
	tw.set_parallel(true)
	tw.tween_property(sphere, "scale", Vector3.ONE * 5.2, 0.38).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.42)
	tw.tween_property(mat, "emission_energy_multiplier", 0.0, 0.42)
	tw.tween_property(light, "light_energy", 0.0, 0.4)
	tw.chain().tween_callback(vfx.queue_free)
