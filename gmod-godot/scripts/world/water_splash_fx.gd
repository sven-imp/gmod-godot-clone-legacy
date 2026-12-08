class_name WaterSplashFX
extends Node3D

## Spawns 3D liquid splash plumes, ballistic water droplets, and concentric surface ripples.

static var _droplet_mesh: SphereMesh
static var _droplet_mat: StandardMaterial3D
static var _ring_mesh: TorusMesh
static var _crown_mesh: CylinderMesh


static func _ensure_resources() -> void:
	if _droplet_mesh:
		return
	_droplet_mesh = SphereMesh.new()
	_droplet_mesh.radius = 0.055
	_droplet_mesh.height = 0.11
	_droplet_mesh.radial_segments = 6
	_droplet_mesh.rings = 4

	_droplet_mat = StandardMaterial3D.new()
	_droplet_mat.albedo_color = Color(0.72, 0.92, 0.98, 0.82)
	_droplet_mat.roughness = 0.06
	_droplet_mat.metallic = 0.05
	_droplet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_droplet_mat.emission_enabled = true
	_droplet_mat.emission = Color(0.18, 0.45, 0.55)
	_droplet_mat.emission_energy_multiplier = 0.35

	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.28
	_ring_mesh.outer_radius = 0.36
	_ring_mesh.rings = 20
	_ring_mesh.ring_segments = 6

	_crown_mesh = CylinderMesh.new()
	_crown_mesh.top_radius = 0.42
	_crown_mesh.bottom_radius = 0.16
	_crown_mesh.height = 0.55
	_crown_mesh.radial_segments = 14


static func spawn_splash(parent: Node, pos: Vector3, intensity: float = 1.0, ripples_only: bool = false) -> Node3D:
	if not is_instance_valid(parent):
		return null
	_ensure_resources()

	var clamped := clampf(intensity, 0.25, 3.0)
	var fx := Node3D.new()
	fx.name = "WaterSplash"
	parent.add_child(fx)
	fx.global_position = pos

	# Expanding concentric surface ripples
	var ring_count := 1 if ripples_only else 2
	for i in ring_count:
		var ring := MeshInstance3D.new()
		ring.mesh = _ring_mesh
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.82, 0.95, 1.0, 0.72)
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.roughness = 0.1
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = rmat
		ring.position = Vector3(0, 0.025, 0)
		ring.scale = Vector3(0.45, 0.06, 0.45) * (0.8 + clamped * 0.4)
		fx.add_child(ring)

		var dur := (0.65 + i * 0.24) * clampf(0.85 + clamped * 0.25, 0.7, 1.4)
		var end_s := (2.6 + i * 1.4) * clampf(0.75 + clamped * 0.55, 0.6, 2.5)
		var tw := ring.create_tween()
		tw.set_parallel(true)
		if i > 0:
			tw.tween_interval(0.08 * i)
		tw.tween_property(ring, "scale", Vector3(end_s, 0.04, end_s), dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(rmat, "albedo_color:a", 0.0, dur)

	if not ripples_only:
		# Splash crown plume
		var crown := MeshInstance3D.new()
		crown.mesh = _crown_mesh
		crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.78, 0.94, 0.98, 0.68)
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat.roughness = 0.08
		cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		crown.material_override = cmat
		crown.position = Vector3(0, 0.15 * clamped, 0)
		crown.scale = Vector3(0.4, 0.2, 0.4) * clamped
		fx.add_child(crown)

		var ctw := crown.create_tween()
		ctw.set_parallel(true)
		ctw.tween_property(crown, "scale", Vector3(1.15, 1.35, 1.15) * clamped, 0.26).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
		ctw.tween_property(crown, "position:y", 0.36 * clamped, 0.26).set_ease(Tween.EASE_OUT)
		ctw.tween_property(cmat, "albedo_color:a", 0.0, 0.30)

		# Ballistic water droplets
		var drops := CPUParticles3D.new()
		drops.mesh = _droplet_mesh
		drops.material_override = _droplet_mat
		drops.amount = int(clampf(12.0 * clamped, 6.0, 34.0))
		drops.lifetime = 0.85
		drops.one_shot = true
		drops.explosiveness = 0.92
		drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		drops.emission_sphere_radius = 0.22 * clamped
		drops.direction = Vector3(0, 1, 0)
		drops.spread = 38.0
		drops.gravity = Vector3(0, -19.6, 0)
		drops.initial_velocity_min = 3.2 * clamped
		drops.initial_velocity_max = 6.8 * clamped
		drops.scale_amount_min = 0.65
		drops.scale_amount_max = 1.45
		drops.emitting = true
		fx.add_child(drops)

	var cleanup := fx.create_tween()
	cleanup.tween_interval(1.25)
	cleanup.tween_callback(fx.queue_free)
	return fx
