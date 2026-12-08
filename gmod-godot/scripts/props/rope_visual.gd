class_name RopeVisual
extends Node3D

## Dynamic distance-constrained rope between two points (RigidBody3D or world).

var body_a: Node3D = null
var local_a: Vector3 = Vector3.ZERO
var body_b: Node3D = null
var local_b: Vector3 = Vector3.ZERO
var rope_length: float = 3.0
var stiffness: float = 180.0
var damping: float = 14.0
var rope_color: Color = Color(0.74, 0.62, 0.42)
var rope_radius: float = 0.022
var auto_free_on_missing: bool = true

var _mesh_inst: MeshInstance3D


func _ready() -> void:
	_mesh_inst = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = rope_radius
	cyl.bottom_radius = rope_radius
	cyl.height = 1.0
	cyl.radial_segments = 6
	_mesh_inst.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = rope_color
	mat.roughness = 0.9
	_mesh_inst.material_override = mat
	add_child(_mesh_inst)


func get_point_a() -> Vector3:
	if is_instance_valid(body_a):
		return body_a.to_global(local_a)
	return local_a


func get_point_b() -> Vector3:
	if is_instance_valid(body_b):
		return body_b.to_global(local_b)
	return local_b


func _physics_process(_delta: float) -> void:
	if auto_free_on_missing:
		if body_a != null and not is_instance_valid(body_a):
			queue_free()
			return
		if body_b != null and not is_instance_valid(body_b):
			queue_free()
			return

	var pa := get_point_a()
	var pb := get_point_b()
	var diff := pb - pa
	var dist := diff.length()

	# Update cylinder visual
	if dist > 0.005:
		_mesh_inst.visible = true
		_mesh_inst.global_position = (pa + pb) * 0.5
		var up_dir := diff / dist
		var ref := Vector3.FORWARD if absf(up_dir.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
		var x_axis := up_dir.cross(ref).normalized()
		var z_axis := x_axis.cross(up_dir).normalized()
		_mesh_inst.global_basis = Basis(x_axis, up_dir, z_axis)
		_mesh_inst.scale = Vector3(1.0, dist, 1.0)
	else:
		_mesh_inst.visible = false

	# Apply tension force if stretched beyond rope_length
	if dist > rope_length and dist > 0.01:
		var dir := diff / dist
		var stretch := dist - rope_length
		var vel_a := _get_point_velocity(body_a, pa)
		var vel_b := _get_point_velocity(body_b, pb)
		var rel_vel := (vel_b - vel_a).dot(dir)
		var force_mag := maxf(0.0, stretch * stiffness + rel_vel * damping)
		var force := dir * force_mag

		if body_a is RigidBody3D and not (body_a as RigidBody3D).freeze:
			var rba := body_a as RigidBody3D
			rba.sleeping = false
			rba.apply_force(force, pa - rba.global_position)
		if body_b is RigidBody3D and not (body_b as RigidBody3D).freeze:
			var rbb := body_b as RigidBody3D
			rbb.sleeping = false
			rbb.apply_force(-force, pb - rbb.global_position)


func _get_point_velocity(body: Node3D, world_pt: Vector3) -> Vector3:
	if body is RigidBody3D:
		var rb := body as RigidBody3D
		return rb.linear_velocity + rb.angular_velocity.cross(world_pt - rb.global_position)
	return Vector3.ZERO
