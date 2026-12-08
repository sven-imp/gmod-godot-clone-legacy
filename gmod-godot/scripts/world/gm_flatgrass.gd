class_name GmFlatgrass
extends Node3D

## A lightweight open-field test map for prop sandboxing.

var props_container: Node3D
var constraints_container: Node3D


func _ready() -> void:
	_setup_environment()

	var grass := TextureFactory.make_material("grass", Vector2(48, 48), 0.95)
	var concrete := TextureFactory.make_material("concrete", Vector2(8, 8), 0.88)
	_make_static_box(Vector3(180, 2, 180), Vector3(0, -1, 0), grass)
	_make_static_box(Vector3(180, 12, 2), Vector3(0, 5, -90), grass)
	_make_static_box(Vector3(180, 12, 2), Vector3(0, 5, 90), grass)
	_make_static_box(Vector3(2, 12, 180), Vector3(-90, 5, 0), grass)
	_make_static_box(Vector3(2, 12, 180), Vector3(90, 5, 0), grass)
	_make_static_box(Vector3(18, 0.5, 18), Vector3(0, 0.25, 0), concrete)
	_make_static_box(Vector3(8, 3, 2), Vector3(-24, 1.5, -12), concrete)
	_make_static_box(Vector3(2, 3, 8), Vector3(24, 1.5, 12), concrete)

	props_container = Node3D.new()
	props_container.name = "Props"
	add_child(props_container)
	SandboxManager.props_container = props_container

	constraints_container = Node3D.new()
	constraints_container.name = "Constraints"
	add_child(constraints_container)
	SandboxManager.constraints_container = constraints_container

	add_to_group("flatgrass_world")


func is_point_underwater(_pos: Vector3) -> bool:
	return false


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.35, 0.65, 0.95)
	sky_mat.sky_horizon_color = Color(0.78, 0.86, 0.92)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_density = 0.0015
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	world_env.add_to_group("world_environment")
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	sun.add_to_group("directional_lights")
	add_child(sun)


func _make_static_box(size: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = pos
	body.add_to_group("world_geometry")
	body.add_to_group("surface_grass")

	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	body.add_child(mesh)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	return body
