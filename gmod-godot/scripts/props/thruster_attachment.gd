class_name ThrusterAttachment
extends Node3D

## Rocket thruster attached to a RigidBody3D; hold T to fire!

var parent_body: RigidBody3D = null
var thrust_force: float = 38.0
var local_thrust_dir: Vector3 = Vector3.DOWN # Points away from nozzle into parent

var _flame: MeshInstance3D
var _light: OmniLight3D


func _ready() -> void:
	add_to_group("thrusters")
	SandboxManager.active_thrusters.append(self)
	_build_mesh()


func _exit_tree() -> void:
	SandboxManager.active_thrusters.erase(self)


func _build_mesh() -> void:
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.13
	cyl.height = 0.28
	body.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.26, 0.30)
	mat.metallic = 0.75
	mat.roughness = 0.35
	body.material_override = mat
	add_child(body)

	var ring := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 0.105
	rcyl.bottom_radius = 0.105
	rcyl.height = 0.05
	ring.mesh = rcyl
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.95, 0.35, 0.12)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.35, 0.08)
	rmat.emission_energy_multiplier = 1.2
	ring.material_override = rmat
	ring.position = Vector3(0, 0.04, 0)
	add_child(ring)

	_flame = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.12
	cone.height = 0.55
	_flame.mesh = cone
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.72, 0.2, 0.9)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.52, 0.1)
	fmat.emission_energy_multiplier = 4.0
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flame.material_override = fmat
	_flame.position = Vector3(0, 0.4, 0)
	_flame.rotation.x = PI
	_flame.visible = false
	add_child(_flame)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.58, 0.18)
	_light.omni_range = 5.0
	_light.light_energy = 0.0
	_light.position = Vector3(0, 0.35, 0)
	add_child(_light)


func _physics_process(_delta: float) -> void:
	var firing := SandboxManager.thrusters_firing or Input.is_action_pressed("thruster_fire")
	_flame.visible = firing
	if firing:
		var flicker := 0.85 + sin(Time.get_ticks_msec() * 0.04 + get_instance_id()) * 0.2
		_flame.scale = Vector3(1.0, flicker, 1.0)
		_light.light_energy = 3.2 * flicker
		if is_instance_valid(parent_body) and not parent_body.freeze:
			parent_body.sleeping = false
			var world_dir := (global_transform.basis * local_thrust_dir).normalized()
			var offset := global_position - parent_body.global_position
			parent_body.apply_force(world_dir * thrust_force * parent_body.mass * 0.45 + world_dir * thrust_force, offset)
	else:
		_light.light_energy = 0.0
