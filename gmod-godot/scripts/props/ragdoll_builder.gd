class_name RagdollBuilder
extends RefCounted

## Builds an articulated multi-limb physics ragdoll poseable with the Physgun.

static func create_ragdoll(variant: String, spawn_pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "Ragdoll_" + variant
	root.position = spawn_pos

	var torso_col := Color(0.24, 0.34, 0.48)
	var limb_col := Color(0.20, 0.24, 0.30)
	var head_col := Color(0.86, 0.72, 0.60)
	var display_name := "Metrocop Ragdoll"
	var has_visor := false
	var has_glasses := false

	match variant:
		"ragdoll_combine":
			torso_col = Color(0.22, 0.32, 0.46)
			limb_col = Color(0.16, 0.20, 0.26)
			head_col = Color(0.22, 0.24, 0.28)
			display_name = "Metrocop"
			has_visor = true
		"ragdoll_kleiner":
			torso_col = Color(0.92, 0.92, 0.94)
			limb_col = Color(0.32, 0.34, 0.40)
			head_col = Color(0.88, 0.74, 0.62)
			display_name = "Dr. Kleiner"
			has_glasses = true
		"ragdoll_melon":
			torso_col = Color(0.28, 0.48, 0.28)
			limb_col = Color(0.26, 0.30, 0.34)
			head_col = Color(0.84, 0.68, 0.56)
			display_name = "Rebel"

	var pelvis := _make_limb(variant, display_name + " (Pelvis)", Vector3(0.32, 0.18, 0.22), 10.0, limb_col, Vector3(0, 0.95, 0))
	var torso := _make_limb(variant, display_name + " (Torso)", Vector3(0.36, 0.42, 0.22), 14.0, torso_col, Vector3(0, 1.28, 0))
	var head := _make_head(variant, display_name + " (Head)", head_col, has_visor, has_glasses, Vector3(0, 1.65, 0))

	var uarm_l := _make_capsule_limb(variant, display_name + " (L Arm)", 0.065, 0.28, 3.0, torso_col.darkened(0.1), Vector3(-0.27, 1.36, 0))
	var uarm_r := _make_capsule_limb(variant, display_name + " (R Arm)", 0.065, 0.28, 3.0, torso_col.darkened(0.1), Vector3(0.27, 1.36, 0))
	var farm_l := _make_capsule_limb(variant, display_name + " (L Forearm)", 0.055, 0.26, 2.2, limb_col, Vector3(-0.29, 1.07, 0))
	var farm_r := _make_capsule_limb(variant, display_name + " (R Forearm)", 0.055, 0.26, 2.2, limb_col, Vector3(0.29, 1.07, 0))

	var thigh_l := _make_capsule_limb(variant, display_name + " (L Thigh)", 0.085, 0.38, 5.5, limb_col, Vector3(-0.11, 0.68, 0))
	var thigh_r := _make_capsule_limb(variant, display_name + " (R Thigh)", 0.085, 0.38, 5.5, limb_col, Vector3(0.11, 0.68, 0))
	var shin_l := _make_capsule_limb(variant, display_name + " (L Shin)", 0.070, 0.38, 4.0, limb_col.darkened(0.15), Vector3(-0.11, 0.28, 0))
	var shin_r := _make_capsule_limb(variant, display_name + " (R Shin)", 0.070, 0.38, 4.0, limb_col.darkened(0.15), Vector3(0.11, 0.28, 0))

	for part in [pelvis, torso, head, uarm_l, uarm_r, farm_l, farm_r, thigh_l, thigh_r, shin_l, shin_r]:
		root.add_child(part)

	# Connect with Generic6DOFJoint3D once in tree? Setting node_a/node_b works cleanly with relative paths inside root!
	_link(root, pelvis, torso, Vector3(0, 1.06, 0), Vector2(-0.4, 0.5), Vector2(-0.3, 0.3), Vector2(-0.3, 0.3))
	_link(root, torso, head, Vector3(0, 1.51, 0), Vector2(-0.55, 0.55), Vector2(-0.7, 0.7), Vector2(-0.35, 0.35))

	_link(root, torso, uarm_l, Vector3(-0.24, 1.44, 0), Vector2(-1.8, 1.8), Vector2(-0.8, 0.8), Vector2(-1.4, 0.5))
	_link(root, torso, uarm_r, Vector3(0.24, 1.44, 0), Vector2(-1.8, 1.8), Vector2(-0.8, 0.8), Vector2(-0.5, 1.4))
	_link(root, uarm_l, farm_l, Vector3(-0.28, 1.21, 0), Vector2(-2.1, 0.1), Vector2(-0.1, 0.1), Vector2(-0.1, 0.1))
	_link(root, uarm_r, farm_r, Vector3(0.28, 1.21, 0), Vector2(-2.1, 0.1), Vector2(-0.1, 0.1), Vector2(-0.1, 0.1))

	_link(root, pelvis, thigh_l, Vector3(-0.11, 0.87, 0), Vector2(-1.6, 0.7), Vector2(-0.3, 0.3), Vector2(-0.5, 0.25))
	_link(root, pelvis, thigh_r, Vector3(0.11, 0.87, 0), Vector2(-1.6, 0.7), Vector2(-0.3, 0.3), Vector2(-0.25, 0.5))
	_link(root, thigh_l, shin_l, Vector3(-0.11, 0.48, 0), Vector2(-0.05, 2.2), Vector2(-0.1, 0.1), Vector2(-0.1, 0.1))
	_link(root, thigh_r, shin_r, Vector3(0.11, 0.48, 0), Vector2(-0.05, 2.2), Vector2(-0.1, 0.1), Vector2(-0.1, 0.1))

	return root


static func _make_limb(pid: String, pname: String, size: Vector3, m: float, col: Color, pos: Vector3) -> PropBase:
	var rb := PropBase.new()
	rb.prop_id = pid
	rb.prop_name = pname
	rb.mass = m
	rb.linear_damp = 0.5
	rb.angular_damp = 2.0
	rb.position = pos
	rb.collision_layer = 8 # Ragdolls
	rb.collision_mask = 1 | 2 | 4

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.75
	mi.material_override = mat
	rb.add_child(mi)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	rb.add_child(cs)
	return rb


static func _make_capsule_limb(pid: String, pname: String, radius: float, height: float, m: float, col: Color, pos: Vector3) -> PropBase:
	var rb := PropBase.new()
	rb.prop_id = pid
	rb.prop_name = pname
	rb.mass = m
	rb.linear_damp = 0.5
	rb.angular_damp = 2.0
	rb.position = pos
	rb.collision_layer = 8
	rb.collision_mask = 1 | 2 | 4

	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = height
	mi.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.75
	mi.material_override = mat
	rb.add_child(mi)

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = height
	cs.shape = cap
	rb.add_child(cs)
	return rb


static func _make_head(pid: String, pname: String, col: Color, has_visor: bool, has_glasses: bool, pos: Vector3) -> PropBase:
	var rb := PropBase.new()
	rb.prop_id = pid
	rb.prop_name = pname
	rb.mass = 4.0
	rb.linear_damp = 0.5
	rb.angular_damp = 2.0
	rb.position = pos
	rb.collision_layer = 8
	rb.collision_mask = 1 | 2 | 4

	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.135
	sm.height = 0.29
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.65
	mi.material_override = mat
	rb.add_child(mi)

	if has_visor:
		var visor := MeshInstance3D.new()
		visor.add_to_group("ignore_tint")
		var vm := BoxMesh.new()
		vm.size = Vector3(0.18, 0.055, 0.06)
		visor.mesh = vm
		var vmat := StandardMaterial3D.new()
		vmat.albedo_color = Color(0.2, 0.9, 1.0)
		vmat.emission_enabled = true
		vmat.emission = Color(0.2, 0.85, 1.0)
		vmat.emission_energy_multiplier = 2.0
		visor.material_override = vmat
		visor.position = Vector3(0, 0.02, -0.11)
		rb.add_child(visor)
	elif has_glasses:
		var gl := MeshInstance3D.new()
		gl.add_to_group("ignore_tint")
		var gm := BoxMesh.new()
		gm.size = Vector3(0.19, 0.04, 0.05)
		gl.mesh = gm
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(0.12, 0.12, 0.15)
		gl.material_override = gmat
		gl.position = Vector3(0, 0.02, -0.115)
		rb.add_child(gl)

	var cs := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 0.135
	cs.shape = ss
	rb.add_child(cs)
	return rb


static func _link(
	root: Node3D,
	body_a: PropBase,
	body_b: PropBase,
	local_anchor: Vector3,
	lim_x: Vector2,
	lim_y: Vector2,
	lim_z: Vector2
) -> void:
	var j := Generic6DOFJoint3D.new()
	j.position = local_anchor
	j.exclude_nodes_from_collision = true
	j.set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	j.set_flag_y(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	j.set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, lim_x.x)
	j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, lim_x.y)
	j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, lim_y.x)
	j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, lim_y.y)
	j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, lim_z.x)
	j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, lim_z.y)
	root.add_child(j)
	j.node_a = j.get_path_to(body_a)
	j.node_b = j.get_path_to(body_b)
