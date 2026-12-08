class_name PropFactory
extends RefCounted

## Procedural multi-part physics prop builder for every item in the Spawnmenu.

static func spawn_prop(prop_id: String, world_pos: Vector3, parent: Node3D, add_undo: bool = true) -> Node3D:
	if prop_id.begins_with("ragdoll_"):
		var rag := RagdollBuilder.create_ragdoll(prop_id, world_pos)
		parent.add_child(rag)
		SandboxManager.register_prop(rag, _lookup_name(prop_id), add_undo)
		return rag

	var prop := _create_prop_node(prop_id)
	prop.position = world_pos
	parent.add_child(prop)
	SandboxManager.register_prop(prop, prop.prop_name, add_undo)
	return prop


static func _lookup_name(prop_id: String) -> String:
	for item in SandboxManager.PROP_CATALOG:
		if item["id"] == prop_id:
			return item["name"]
	return prop_id


static func _create_prop_node(prop_id: String) -> PropBase:
	var rb: PropBase
	match prop_id:
		"explosive_barrel":
			rb = ExplosiveBarrel.new()
		"bouncy_ball":
			rb = BouncyBall.new()
		_:
			rb = PropBase.new()

	rb.prop_id = prop_id
	rb.prop_name = _lookup_name(prop_id)

	match prop_id:
		"wood_crate":
			rb.mass = 18.0
			rb.max_health = 72.0
			rb.breakable_wood = true
			rb.flammable = true
			_add_box(rb, Vector3(0.9, 0.9, 0.9), TextureFactory.make_material("wood_crate", Vector2.ONE, 0.85))
		"metal_crate":
			rb.mass = 45.0
			_add_box(rb, Vector3(1.0, 1.0, 1.0), TextureFactory.make_material("metal_plate", Vector2.ONE, 0.45, 0.6))
		"wood_plank":
			rb.mass = 12.0
			rb.max_health = 48.0
			rb.breakable_wood = true
			rb.flammable = true
			_add_box(rb, Vector3(2.8, 0.12, 0.45), TextureFactory.make_material("wood_plank", Vector2(2, 1), 0.85))
		"metal_plate":
			rb.mass = 36.0
			_add_box(rb, Vector3(2.2, 0.1, 1.4), TextureFactory.make_material("metal_plate", Vector2(2, 1.5), 0.4, 0.7))
		"concrete_block":
			rb.mass = 95.0
			_add_box(rb, Vector3(2.2, 0.9, 0.7), TextureFactory.make_material("concrete", Vector2(2, 1), 0.92))
		"ramp_wedge":
			rb.mass = 60.0
			_build_ramp(rb)
		"explosive_barrel":
			rb.mass = 24.0
			_build_barrel(rb, Color(0.84, 0.16, 0.14), true)
		"blue_barrel":
			rb.mass = 14.0
			_build_barrel(rb, Color(0.16, 0.44, 0.84), false)
		"oil_drum":
			rb.mass = 35.0
			_build_barrel(rb, Color(0.32, 0.36, 0.38), false)
		"traffic_cone":
			rb.mass = 4.0
			_build_cone(rb)
		"sofa":
			rb.mass = 52.0
			rb.flammable = true
			_build_sofa(rb)
		"table":
			rb.mass = 28.0
			rb.max_health = 90.0
			rb.breakable_wood = true
			rb.flammable = true
			_build_table(rb)
		"chair":
			rb.mass = 10.0
			_build_chair(rb)
		"bathtub":
			rb.mass = 58.0
			_build_bathtub(rb)
		"bouncy_ball":
			rb.mass = 3.5
			_build_bouncy_ball(rb)
		"wheel":
			rb.mass = 22.0
			_build_wheel(rb)
		"sawblade":
			rb.mass = 15.0
			_build_sawblade(rb)
		"companion_cube":
			rb.mass = 25.0
			_build_companion_cube(rb)
		"buggy_chassis":
			rb.mass = 65.0
			_build_buggy_chassis(rb)
		_:
			rb.mass = 15.0
			_add_box(rb, Vector3(0.8, 0.8, 0.8), TextureFactory.make_material("dev_grey", Vector2.ONE, 0.8))

	return rb


static func _add_box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3 = Vector3.ZERO, add_col: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if add_col:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position = pos
		parent.add_child(cs)
	return mi


static func _build_barrel(rb: PropBase, col: Color, is_explosive: bool) -> void:
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.36
	cyl.bottom_radius = 0.36
	cyl.height = 1.15
	body.mesh = cyl
	var mat := TextureFactory.make_pbr_surface(col, "brushed_metal", 0.38 if is_explosive else 0.44, 0.65, Vector2(2, 2), 0.7, 0.25)
	body.material_override = mat
	rb.add_child(body)

	# Rib rings
	for y in [-0.32, 0.32, 0.56, -0.56]:
		var ring := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.38
		rm.bottom_radius = 0.38
		rm.height = 0.045
		ring.mesh = rm
		ring.material_override = mat
		ring.position = Vector3(0, y, 0)
		rb.add_child(ring)

	if is_explosive:
		var band := MeshInstance3D.new()
		band.add_to_group("ignore_tint")
		var bm := CylinderMesh.new()
		bm.top_radius = 0.368
		bm.bottom_radius = 0.368
		bm.height = 0.22
		band.mesh = bm
		var hmat := TextureFactory.make_material("hazard", Vector2(4, 1), 0.5)
		band.material_override = hmat
		rb.add_child(band)

	var cs := CollisionShape3D.new()
	var csh := CylinderShape3D.new()
	csh.radius = 0.37
	csh.height = 1.16
	cs.shape = csh
	rb.add_child(cs)


static func _build_ramp(rb: PropBase) -> void:
	# Sloped prism built via PrismMesh rotated so slope rises toward -Z
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.left_to_right = 1.0 # right triangle slope
	pm.size = Vector3(2.8, 1.1, 2.2)
	mi.mesh = pm
	mi.material_override = TextureFactory.make_material("dev_orange", Vector2(2, 2), 0.75)
	mi.rotation.y = PI * 0.5
	rb.add_child(mi)

	var cs := CollisionShape3D.new()
	cs.shape = pm.create_convex_shape()
	cs.rotation.y = PI * 0.5
	rb.add_child(cs)


static func _build_cone(rb: PropBase) -> void:
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.05, 0.42)
	base.mesh = bm
	var orange := StandardMaterial3D.new()
	orange.albedo_color = Color(0.96, 0.40, 0.06)
	orange.roughness = 0.55
	base.material_override = orange
	base.position = Vector3(0, -0.32, 0)
	rb.add_child(base)

	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.16
	cm.height = 0.65
	cone.mesh = cm
	cone.material_override = orange
	cone.position = Vector3(0, 0.02, 0)
	rb.add_child(cone)

	var stripe := MeshInstance3D.new()
	stripe.add_to_group("ignore_tint")
	var sm := CylinderMesh.new()
	sm.top_radius = 0.095
	sm.bottom_radius = 0.125
	sm.height = 0.14
	stripe.mesh = sm
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.95, 0.95, 0.95)
	stripe.material_override = wmat
	stripe.position = Vector3(0, 0.06, 0)
	rb.add_child(stripe)

	var cs := CollisionShape3D.new()
	var csh := CylinderShape3D.new()
	csh.radius = 0.18
	csh.height = 0.7
	cs.shape = csh
	rb.add_child(cs)


static func _build_sofa(rb: PropBase) -> void:
	var mat := TextureFactory.make_pbr_surface(Color(0.62, 0.24, 0.22), "fabric", 0.92, 0.0, Vector2(4, 3), 0.75)
	_add_box(rb, Vector3(2.1, 0.36, 0.9), mat, Vector3(0, -0.18, 0))
	_add_box(rb, Vector3(2.1, 0.55, 0.22), mat, Vector3(0, 0.24, -0.34))
	_add_box(rb, Vector3(0.24, 0.48, 0.9), mat, Vector3(-0.93, 0.1, 0))
	_add_box(rb, Vector3(0.24, 0.48, 0.9), mat, Vector3(0.93, 0.1, 0))


static func _build_table(rb: PropBase) -> void:
	var wmat := TextureFactory.make_material("wood_plank", Vector2(2, 1), 0.8)
	_add_box(rb, Vector3(1.8, 0.09, 1.0), wmat, Vector3(0, 0.36, 0))
	for x in [-0.78, 0.78]:
		for z in [-0.4, 0.4]:
			_add_box(rb, Vector3(0.09, 0.72, 0.09), wmat, Vector3(x, -0.04, z))


static func _build_chair(rb: PropBase) -> void:
	var seat_mat := TextureFactory.make_pbr_surface(Color(0.24, 0.28, 0.36), "fabric", 0.86, 0.0, Vector2(2, 2), 0.65)
	var leg_mat := TextureFactory.make_material("metal_dark", Vector2.ONE, 0.4, 0.75)
	_add_box(rb, Vector3(0.52, 0.08, 0.52), seat_mat, Vector3(0, 0.05, 0))
	_add_box(rb, Vector3(0.52, 0.52, 0.08), seat_mat, Vector3(0, 0.34, -0.22))
	for x in [-0.21, 0.21]:
		for z in [-0.21, 0.21]:
			_add_box(rb, Vector3(0.05, 0.45, 0.05), leg_mat, Vector3(x, -0.21, z))


static func _build_bathtub(rb: PropBase) -> void:
	var mat := TextureFactory.make_pbr_surface(Color(0.94, 0.96, 0.98), "concrete_clean", 0.18, 0.05, Vector2(2, 2), 0.2, 0.92)
	_add_box(rb, Vector3(1.8, 0.1, 0.86), mat, Vector3(0, -0.25, 0))
	_add_box(rb, Vector3(1.8, 0.52, 0.1), mat, Vector3(0, 0.04, -0.38))
	_add_box(rb, Vector3(1.8, 0.52, 0.1), mat, Vector3(0, 0.04, 0.38))
	_add_box(rb, Vector3(0.1, 0.52, 0.66), mat, Vector3(-0.85, 0.04, 0))
	_add_box(rb, Vector3(0.1, 0.52, 0.66), mat, Vector3(0.85, 0.04, 0))


static func _build_bouncy_ball(rb: PropBase) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	mi.mesh = sm
	var palette := [Color(0.2, 0.9, 0.35), Color(0.95, 0.25, 0.45), Color(0.2, 0.72, 1.0), Color(0.98, 0.8, 0.18)]
	var col: Color = palette[randi() % palette.size()]
	var mat := TextureFactory.make_pbr_surface(col, "knurled", 0.16, 0.05, Vector2(3, 2), 0.25, 0.88, 0.25)
	mi.material_override = mat
	rb.add_child(mi)

	var cs := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 0.28
	cs.shape = ss
	rb.add_child(cs)


static func _build_wheel(rb: PropBase) -> void:
	var tire := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.45
	cm.bottom_radius = 0.45
	cm.height = 0.26
	tire.mesh = cm
	tire.rotation.z = PI * 0.5
	var tmat := TextureFactory.make_pbr_surface(Color(0.15, 0.15, 0.17), "rubber_tread", 0.86, 0.02, Vector2(4, 1), 1.1)
	tire.material_override = tmat
	rb.add_child(tire)

	var rim := MeshInstance3D.new()
	rim.add_to_group("ignore_tint")
	var rm := CylinderMesh.new()
	rm.top_radius = 0.24
	rm.bottom_radius = 0.24
	rm.height = 0.28
	rim.mesh = rm
	rim.rotation.z = PI * 0.5
	var rmat := TextureFactory.make_material("metal_plate", Vector2.ONE, 0.3, 0.8)
	rim.material_override = rmat
	rb.add_child(rim)

	var cs := CollisionShape3D.new()
	var csh := CylinderShape3D.new()
	csh.radius = 0.45
	csh.height = 0.26
	cs.shape = csh
	cs.rotation.z = PI * 0.5
	rb.add_child(cs)


static func _build_sawblade(rb: PropBase) -> void:
	var blade := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.52
	cm.bottom_radius = 0.52
	cm.height = 0.04
	blade.mesh = cm
	var mat := TextureFactory.make_material("metal_plate", Vector2.ONE, 0.25, 0.85)
	blade.material_override = mat
	rb.add_child(blade)

	var hub := MeshInstance3D.new()
	hub.add_to_group("ignore_tint")
	var hm := CylinderMesh.new()
	hm.top_radius = 0.12
	hm.bottom_radius = 0.12
	hm.height = 0.07
	hub.mesh = hm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.62, 0.18, 0.14)
	hub.material_override = hmat
	rb.add_child(hub)

	var cs := CollisionShape3D.new()
	var csh := CylinderShape3D.new()
	csh.radius = 0.52
	csh.height = 0.05
	cs.shape = csh
	rb.add_child(cs)


static func _build_companion_cube(rb: PropBase) -> void:
	var base_mat := TextureFactory.make_pbr_surface(Color(0.32, 0.34, 0.38), "brushed_metal", 0.42, 0.65, Vector2.ONE, 0.7)
	_add_box(rb, Vector3(0.82, 0.82, 0.82), base_mat)

	var pink_mat := TextureFactory.make_pbr_surface(Color(0.95, 0.45, 0.72), "brushed_metal", 0.28, 0.25, Vector2.ONE, 0.4, 0.6, 0.65)
	_add_box(rb, Vector3(0.86, 0.28, 0.28), pink_mat, Vector3.ZERO, false)
	_add_box(rb, Vector3(0.28, 0.86, 0.28), pink_mat, Vector3.ZERO, false)
	_add_box(rb, Vector3(0.28, 0.28, 0.86), pink_mat, Vector3.ZERO, false)


static func _build_buggy_chassis(rb: PropBase) -> void:
	var frame_mat := TextureFactory.make_pbr_surface(Color(0.84, 0.62, 0.16), "brushed_metal", 0.35, 0.72, Vector2(2, 2), 0.6, 0.35)
	_add_box(rb, Vector3(1.3, 0.14, 2.6), frame_mat, Vector3(0, -0.1, 0))
	_add_box(rb, Vector3(1.1, 0.1, 0.9), frame_mat, Vector3(0, 0.55, 0.1))
	for x in [-0.52, 0.52]:
		_add_box(rb, Vector3(0.08, 0.68, 0.08), frame_mat, Vector3(x, 0.24, -0.35))
		_add_box(rb, Vector3(0.08, 0.68, 0.08), frame_mat, Vector3(x, 0.24, 0.55))
	var seat_mat := TextureFactory.make_pbr_surface(Color(0.18, 0.18, 0.2), "fabric", 0.88, 0.0, Vector2(2, 2), 0.7)
	_add_box(rb, Vector3(0.75, 0.36, 0.48), seat_mat, Vector3(0, 0.12, 0.2), false)
