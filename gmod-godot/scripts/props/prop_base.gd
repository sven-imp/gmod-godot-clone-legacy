class_name PropBase
extends RigidBody3D

## Base physics prop supporting Physgun freeze, tinting, ignition, water buoyancy, and impact audio.

@export var prop_id: String = "prop"
@export var prop_name: String = "Physics Prop"
@export var max_health: float = 100.0
@export var flammable: bool = false
@export var buoyancy: float = 1.15
@export var breakable_wood: bool = false

var is_frozen: bool = false
var current_tint: Color = Color.WHITE
var health: float = 100.0
var is_burning: bool = false
var burn_time_left: float = 0.0
var water_volumes: int = 0

var _mesh_nodes: Array[MeshInstance3D] = []
var _base_colors: Array[Color] = []
var _fire_light: OmniLight3D = null
var _fire_mesh: MeshInstance3D = null
var _impact_cooldown: float = 0.0
var _wake_cooldown: float = 0.0
var _last_speed: float = 0.0


func _ready() -> void:
	add_to_group("physics_props")
	collision_layer = 4 # Layer 3: Props
	collision_mask = 1 | 2 | 4 | 8 # World, Player, Props, Ragdolls
	contact_monitor = true
	max_contacts_reported = 4
	health = max_health
	body_entered.connect(_on_body_entered)
	call_deferred("_cache_meshes")


func _cache_meshes() -> void:
	_mesh_nodes.clear()
	_base_colors.clear()
	_collect_meshes(self)


func _collect_meshes(node: Node) -> void:
	for ch in node.get_children():
		if ch is MeshInstance3D and not ch.is_in_group("ignore_tint"):
			var mi := ch as MeshInstance3D
			if mi.material_override is StandardMaterial3D:
				var dup := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
				mi.material_override = dup
				_mesh_nodes.append(mi)
				_base_colors.append(dup.albedo_color)
			elif mi.get_surface_override_material(0) is StandardMaterial3D:
				var dup2 := (mi.get_surface_override_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
				mi.set_surface_override_material(0, dup2)
				_mesh_nodes.append(mi)
				_base_colors.append(dup2.albedo_color)
		_collect_meshes(ch)


func _physics_process(delta: float) -> void:
	if _impact_cooldown > 0.0:
		_impact_cooldown -= delta
	if _wake_cooldown > 0.0:
		_wake_cooldown -= delta

	if not is_frozen and water_volumes > 0:
		# Water drag + buoyancy
		apply_central_force(Vector3.UP * mass * SandboxManager.BASE_GRAVITY * SandboxManager.gravity_scale * buoyancy)
		linear_velocity *= maxf(0.0, 1.0 - delta * 2.2)
		angular_velocity *= maxf(0.0, 1.0 - delta * 2.5)
		if _wake_cooldown <= 0.0 and linear_velocity.length() > 1.8 and absf(global_position.y - GmConstruct.WATER_LEVEL) < 1.2:
			_wake_cooldown = 0.22
			WaterSplashFX.spawn_splash(get_tree().current_scene, Vector3(global_position.x, GmConstruct.WATER_LEVEL, global_position.z), 0.55, true)

	if is_burning:
		burn_time_left -= delta
		if _fire_light:
			_fire_light.light_energy = 2.4 + sin(Time.get_ticks_msec() * 0.025) * 0.7
		if _fire_mesh:
			_fire_mesh.scale = Vector3.ONE * (0.85 + sin(Time.get_ticks_msec() * 0.03) * 0.15)
		take_damage(12.0 * delta)
		if burn_time_left <= 0.0 or water_volumes > 0:
			extinguish()

	_last_speed = linear_velocity.length()


func set_frozen(frozen_state: bool) -> void:
	is_frozen = frozen_state
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = frozen_state
	if not frozen_state:
		sleeping = false
	_update_visual_tint()


func apply_tint(tint: Color) -> void:
	current_tint = tint
	_update_visual_tint()


func _update_visual_tint() -> void:
	if _mesh_nodes.is_empty():
		_cache_meshes()
	for i in _mesh_nodes.size():
		var mi := _mesh_nodes[i]
		if not is_instance_valid(mi):
			continue
		var mat: StandardMaterial3D = mi.material_override if mi.material_override is StandardMaterial3D else mi.get_surface_override_material(0)
		if mat:
			mat.albedo_color = _base_colors[i] * current_tint
			if is_frozen:
				mat.emission_enabled = true
				mat.emission = Color(0.18, 0.55, 0.95)
				mat.emission_energy_multiplier = 0.28
			else:
				mat.emission_enabled = false


func ignite(duration: float = 8.0) -> void:
	if water_volumes > 0:
		return
	is_burning = true
	burn_time_left = maxf(burn_time_left, duration)
	if not _fire_light:
		_fire_light = OmniLight3D.new()
		_fire_light.light_color = Color(1.0, 0.52, 0.12)
		_fire_light.omni_range = 6.5
		_fire_light.position = Vector3(0, 0.3, 0)
		add_child(_fire_light)
	if not _fire_mesh:
		_fire_mesh = MeshInstance3D.new()
		_fire_mesh.add_to_group("ignore_tint")
		var cone := CylinderMesh.new()
		cone.top_radius = 0.03
		cone.bottom_radius = 0.28
		cone.height = 0.7
		_fire_mesh.mesh = cone
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.55, 0.1, 0.8)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.42, 0.05)
		mat.emission_energy_multiplier = 2.6
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_fire_mesh.material_override = mat
		_fire_mesh.position = Vector3(0, 0.35, 0)
		add_child(_fire_mesh)


func extinguish() -> void:
	is_burning = false
	burn_time_left = 0.0
	if is_instance_valid(_fire_light):
		_fire_light.queue_free()
		_fire_light = null
	if is_instance_valid(_fire_mesh):
		_fire_mesh.queue_free()
		_fire_mesh = null


func take_damage(amount: float, _hit_pos: Vector3 = Vector3.ZERO) -> void:
	if health <= 0.0:
		return
	health -= amount
	if health <= 0.0 and breakable_wood:
		_break_into_debris()


func _break_into_debris() -> void:
	var root := get_tree().current_scene
	if not root:
		queue_free()
		return

	var debris_origin := global_position
	var wood_material := TextureFactory.make_material("wood_plank", Vector2.ONE, 0.85)
	for i in 10:
		var debris := RigidBody3D.new()
		debris.mass = randf_range(0.35, 1.2)
		debris.collision_layer = collision_layer
		debris.collision_mask = collision_mask
		debris.linear_damp = 0.12
		var dimensions := Vector3(
			randf_range(0.12, 0.34),
			randf_range(0.12, 0.34),
			randf_range(0.12, 0.34)
		)
		var mesh := MeshInstance3D.new()
		var box_mesh := BoxMesh.new()
		box_mesh.size = dimensions
		mesh.mesh = box_mesh
		mesh.material_override = wood_material
		debris.add_child(mesh)
		var collision := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = dimensions
		collision.shape = box_shape
		debris.add_child(collision)
		root.add_child(debris)
		debris.global_position = debris_origin + Vector3(
			randf_range(-0.45, 0.45),
			randf_range(-0.35, 0.35),
			randf_range(-0.45, 0.45)
		)
		debris.rotation = Vector3(randf_range(-PI, PI), randf_range(-PI, PI), randf_range(-PI, PI))
		debris.apply_central_impulse(Vector3(
			randf_range(-3.0, 3.0),
			randf_range(1.0, 4.0),
			randf_range(-3.0, 3.0)
		))
		var lifetime := get_tree().create_timer(12.0)
		lifetime.timeout.connect(debris.queue_free)
	queue_free()


func _on_body_entered(_body: Node) -> void:
	if _impact_cooldown <= 0.0 and _last_speed > 3.2:
		_impact_cooldown = 0.16
		var pitch := clampf(1.15 - mass * 0.012, 0.65, 1.35)
		var vol := clampf(-14.0 + _last_speed * 0.9, -18.0, 0.0)
		SoundManager.play_3d("prop_impact", global_position, pitch, vol)
