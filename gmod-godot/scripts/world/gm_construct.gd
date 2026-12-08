class_name GmConstruct
extends Node3D

## Builds the iconic gm_construct sandbox map procedurally with Source-inspired textures & landmarks.

const WATER_LEVEL := -0.35
const WATER_CENTER := Vector2(-24.0, 22.0)
const WATER_HALF_SIZE := Vector2(11.7, 10.7)

var props_container: Node3D
var constraints_container: Node3D
var _water_mat: ShaderMaterial


func _ready() -> void:
	_setup_environment()
	_build_terrain_and_plaza()
	_build_tall_building()
	_build_dark_room()
	_build_white_room()
	_build_garage()
	_build_water_pool()

	props_container = Node3D.new()
	props_container.name = "Props"
	add_child(props_container)
	SandboxManager.props_container = props_container

	constraints_container = Node3D.new()
	constraints_container.name = "Constraints"
	add_child(constraints_container)
	SandboxManager.constraints_container = constraints_container

	add_to_group("gm_construct_world")
	_spawn_starter_props()


func is_point_underwater(pos: Vector3) -> bool:
	return (
		pos.y < WATER_LEVEL
		and pos.y > -3.6
		and absf(pos.x - WATER_CENTER.x) < WATER_HALF_SIZE.x
		and absf(pos.z - WATER_CENTER.y) < WATER_HALF_SIZE.y
	)


func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.28, 0.56, 0.88)
	sky_mat.sky_horizon_color = Color(0.72, 0.84, 0.94)
	sky_mat.ground_bottom_color = Color(0.30, 0.36, 0.28)
	sky_mat.ground_horizon_color = Color(0.64, 0.72, 0.68)
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.12
	env.ssao_enabled = true
	env.ssao_intensity = 1.4
	env.ssr_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.84, 0.92)
	env.fog_density = 0.0022

	var we := WorldEnvironment.new()
	we.environment = env
	we.add_to_group("world_environment")
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 36, 0)
	sun.light_color = Color(1.0, 0.97, 0.90)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	sun.add_to_group("directional_lights")
	add_child(sun)


func _make_static_box(
	size: Vector3,
	pos: Vector3,
	mat: Material,
	surface_group: String = "surface_concrete",
	rot_deg: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1 # World
	sb.collision_mask = 0
	sb.position = pos
	sb.rotation_degrees = rot_deg
	sb.add_to_group("world_geometry")
	sb.add_to_group(surface_group)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)

	add_child(sb)
	return sb


func _build_terrain_and_plaza() -> void:
	var grass_mat := TextureFactory.make_material("grass", Vector2(48, 48), 0.95)
	var conc_mat := TextureFactory.make_material("concrete", Vector2(8, 8), 0.88)
	var conc_trim := TextureFactory.make_material("concrete_dark", Vector2(12, 1), 0.9)
	var wall_mat := TextureFactory.make_material("concrete_clean", Vector2(30, 3), 0.9)

	# Grass lawn with sunken pit left around water pool (-24, 22)
	# Build grass in 4 sections around the water pool so pool is recessed cleanly!
	# Total ground area: x in [-85, 85], z in [-85, 85], pool is x in [-36, -12], z in [11, 33]
	_make_static_box(Vector3(170, 2.0, 96), Vector3(0, -1.0, -37), grass_mat, "surface_grass")
	_make_static_box(Vector3(170, 2.0, 52), Vector3(0, -1.0, 59), grass_mat, "surface_grass")
	_make_static_box(Vector3(49, 2.0, 22), Vector3(-60.5, -1.0, 22), grass_mat, "surface_grass")
	_make_static_box(Vector3(97, 2.0, 22), Vector3(36.5, -1.0, 22), grass_mat, "surface_grass")

	# Perimeter skybox/construct boundary walls
	_make_static_box(Vector3(172, 16, 2), Vector3(0, 7, -85), wall_mat)
	_make_static_box(Vector3(172, 16, 2), Vector3(0, 7, 85), wall_mat)
	_make_static_box(Vector3(2, 16, 172), Vector3(-85, 7, 0), wall_mat)
	_make_static_box(Vector3(2, 16, 172), Vector3(85, 7, 0), wall_mat)

	# Central spawn plaza
	_make_static_box(Vector3(26, 0.36, 26), Vector3(0, 0.14, 0), conc_mat, "surface_concrete")
	# Curb ramps on plaza edges
	_make_static_box(Vector3(6, 0.36, 2.2), Vector3(0, 0.02, 13.8), conc_trim, "surface_concrete", Vector3(-9, 0, 0))
	_make_static_box(Vector3(6, 0.36, 2.2), Vector3(0, 0.02, -13.8), conc_trim, "surface_concrete", Vector3(9, 0, 0))
	_make_static_box(Vector3(2.2, 0.36, 6), Vector3(13.8, 0.02, 0), conc_trim, "surface_concrete", Vector3(0, 0, 9))
	_make_static_box(Vector3(2.2, 0.36, 6), Vector3(-13.8, 0.02, 0), conc_trim, "surface_concrete", Vector3(0, 0, -9))

	# Concrete walkway connecting plaza to tall building & white room
	_make_static_box(Vector3(28, 0.18, 4.5), Vector3(0, 0.04, -18), conc_mat, "surface_concrete")

	# Classic gm_construct angled stunt ramp on the back lawn
	_make_static_box(Vector3(6, 0.3, 9), Vector3(-4, 1.3, -48), TextureFactory.make_material("dev_orange", Vector2(3, 4), 0.7), "surface_concrete", Vector3(19, 0, 0))


func _build_tall_building() -> void:
	# Iconic multi-story construct building at (-28, 0, -28)
	var cx := -28.0
	var cz := -28.0
	var w := 18.0
	var d := 16.0
	var floor_h := 5.0

	var brick := TextureFactory.make_material("brick", Vector2(4, 2), 0.88)
	var conc := TextureFactory.make_material("concrete", Vector2(4, 4), 0.86)
	var trim := TextureFactory.make_material("concrete_dark", Vector2(4, 1), 0.9)

	# Ground slab
	_make_static_box(Vector3(w, 0.4, d), Vector3(cx, 0.18, cz), conc)

	# 3 floors + roof (floors at y = 0.2, 5.0, 10.0, roof = 15.0)
	for f in 3:
		var by := f * floor_h
		# Back wall (Z-)
		_make_static_box(Vector3(w, floor_h, 0.6), Vector3(cx, by + floor_h * 0.5, cz - d * 0.5), brick)
		# Left wall (X-)
		_make_static_box(Vector3(0.6, floor_h, d), Vector3(cx - w * 0.5, by + floor_h * 0.5, cz), brick)
		# Right wall (X+) with doorway on ground floor & windows on upper floors
		if f == 0:
			_make_static_box(Vector3(0.6, floor_h, 5.0), Vector3(cx + w * 0.5, by + floor_h * 0.5, cz - 5.5), brick)
			_make_static_box(Vector3(0.6, floor_h, 5.0), Vector3(cx + w * 0.5, by + floor_h * 0.5, cz + 5.5), brick)
			_make_static_box(Vector3(0.6, 1.4, 6.0), Vector3(cx + w * 0.5, by + 4.3, cz), brick)
		else:
			# Windowed right wall
			_make_static_box(Vector3(0.6, floor_h, 4.0), Vector3(cx + w * 0.5, by + floor_h * 0.5, cz - 6.0), brick)
			_make_static_box(Vector3(0.6, floor_h, 4.0), Vector3(cx + w * 0.5, by + floor_h * 0.5, cz + 6.0), brick)
			_make_static_box(Vector3(0.6, 1.2, 8.0), Vector3(cx + w * 0.5, by + 0.6, cz), brick)
			_make_static_box(Vector3(0.6, 1.3, 8.0), Vector3(cx + w * 0.5, by + 4.35, cz), brick)

		# Front wall (Z+) with wide arch/windows
		if f == 0:
			_make_static_box(Vector3(5.5, floor_h, 0.6), Vector3(cx - 6.25, by + floor_h * 0.5, cz + d * 0.5), brick)
			_make_static_box(Vector3(5.5, floor_h, 0.6), Vector3(cx + 6.25, by + floor_h * 0.5, cz + d * 0.5), brick)
			_make_static_box(Vector3(7.0, 1.4, 0.6), Vector3(cx, by + 4.3, cz + d * 0.5), brick)
		else:
			_make_static_box(Vector3(4.5, floor_h, 0.6), Vector3(cx - 6.75, by + floor_h * 0.5, cz + d * 0.5), brick)
			_make_static_box(Vector3(4.5, floor_h, 0.6), Vector3(cx + 6.75, by + floor_h * 0.5, cz + d * 0.5), brick)
			_make_static_box(Vector3(9.0, 1.2, 0.6), Vector3(cx, by + 0.6, cz + d * 0.5), brick)
			_make_static_box(Vector3(9.0, 1.3, 0.6), Vector3(cx, by + 4.35, cz + d * 0.5), brick)

		# Ceiling/next floor slab with stairwell cutout on the left side (x < cx - 3.5, z in [cz - 5, cz + 5])
		var ny := (f + 1) * floor_h
		_make_static_box(Vector3(12.0, 0.4, d), Vector3(cx + 3.0, ny, cz), conc)
		_make_static_box(Vector3(6.0, 0.4, 4.0), Vector3(cx - 6.0, ny, cz - 6.0), conc)
		_make_static_box(Vector3(6.0, 0.4, 4.0), Vector3(cx - 6.0, ny, cz + 6.0), conc)

		# Interior ramp up to next floor along left side
		var ramp_dir := 1.0 if f % 2 == 0 else -1.0
		_make_static_box(Vector3(3.4, 0.35, 11.4), Vector3(cx - 6.2, by + floor_h * 0.5, cz), trim, "surface_concrete", Vector3(26.0 * ramp_dir, 0, 0))

		# Interior room light
		var light := OmniLight3D.new()
		light.position = Vector3(cx + 1.5, by + 4.2, cz)
		light.light_energy = 1.8
		light.omni_range = 14.0
		light.light_color = Color(1.0, 0.94, 0.84)
		add_child(light)

	# Rooftop parapet walls
	var ry := 15.2
	_make_static_box(Vector3(w, 1.1, 0.5), Vector3(cx, ry + 0.55, cz - d * 0.5), trim)
	_make_static_box(Vector3(w, 1.1, 0.5), Vector3(cx, ry + 0.55, cz + d * 0.5), trim)
	_make_static_box(Vector3(0.5, 1.1, d), Vector3(cx - w * 0.5, ry + 0.55, cz), trim)
	_make_static_box(Vector3(0.5, 1.1, d), Vector3(cx + w * 0.5, ry + 0.55, cz), trim)


func _build_dark_room() -> void:
	# Famous gm_construct Dark Room tucked beside the tall building at (-45, 0, -28)
	var cx := -45.0
	var cz := -28.0
	var dark := TextureFactory.make_material("dark_room", Vector2(3, 3), 0.95)
	_make_static_box(Vector3(14, 0.4, 14), Vector3(cx, 0.18, cz), dark)
	_make_static_box(Vector3(14, 0.4, 14), Vector3(cx, 5.0, cz), dark)
	_make_static_box(Vector3(0.6, 5.0, 14), Vector3(cx - 7.0, 2.5, cz), dark)
	_make_static_box(Vector3(14, 5.0, 0.6), Vector3(cx, 2.5, cz - 7.0), dark)
	# Front entrance with narrow doorway
	_make_static_box(Vector3(5.5, 5.0, 0.6), Vector3(cx - 4.25, 2.5, cz + 7.0), dark)
	_make_static_box(Vector3(5.5, 5.0, 0.6), Vector3(cx + 4.25, 2.5, cz + 7.0), dark)
	_make_static_box(Vector3(3.0, 1.6, 0.6), Vector3(cx, 4.2, cz + 7.0), dark)

	# Dim eerie red beacon inside the dark room
	var eerie := OmniLight3D.new()
	eerie.position = Vector3(cx - 2.0, 3.6, cz - 2.0)
	eerie.light_color = Color(0.9, 0.15, 0.1)
	eerie.light_energy = 0.35
	eerie.omni_range = 7.0
	add_child(eerie)


func _build_white_room() -> void:
	# Famous gm_construct White Room (photo/building studio) at (30, 0, -24)
	var cx := 30.0
	var cz := -24.0
	var white := TextureFactory.make_material("white_studio", Vector2(4, 4), 0.75)
	_make_static_box(Vector3(16, 0.4, 16), Vector3(cx, 0.18, cz), white)
	_make_static_box(Vector3(16, 0.4, 16), Vector3(cx, 7.2, cz), white)
	_make_static_box(Vector3(0.5, 7.2, 16), Vector3(cx + 8.0, 3.6, cz), white)
	_make_static_box(Vector3(16, 7.2, 0.5), Vector3(cx, 3.6, cz - 8.0), white)
	_make_static_box(Vector3(16, 7.2, 0.5), Vector3(cx, 3.6, cz + 8.0), white)
	# Wide doorway facing west toward plaza
	_make_static_box(Vector3(0.5, 7.2, 5.0), Vector3(cx - 8.0, 3.6, cz - 5.5), white)
	_make_static_box(Vector3(0.5, 7.2, 5.0), Vector3(cx - 8.0, 3.6, cz + 5.5), white)
	_make_static_box(Vector3(0.5, 2.4, 6.0), Vector3(cx - 8.0, 6.0, cz), white)

	for lx in [-3.5, 3.5]:
		var sl := OmniLight3D.new()
		sl.position = Vector3(cx + lx, 6.4, cz)
		sl.light_color = Color.WHITE
		sl.light_energy = 3.2
		sl.omni_range = 15.0
		add_child(sl)


func _build_garage() -> void:
	# Concrete workshop / garage at (30, 0, 14)
	var cx := 30.0
	var cz := 14.0
	var conc := TextureFactory.make_material("concrete_dark", Vector2(4, 4), 0.85)
	var dev := TextureFactory.make_material("dev_orange", Vector2(4, 2), 0.7)
	_make_static_box(Vector3(16, 0.4, 14), Vector3(cx, 0.18, cz), conc)
	_make_static_box(Vector3(16, 0.4, 14), Vector3(cx, 5.8, cz), conc)
	_make_static_box(Vector3(0.5, 5.8, 14), Vector3(cx + 8.0, 2.9, cz), dev)
	_make_static_box(Vector3(16, 5.8, 0.5), Vector3(cx, 2.9, cz - 7.0), conc)
	_make_static_box(Vector3(16, 5.8, 0.5), Vector3(cx, 2.9, cz + 7.0), conc)
	# Open bay door facing west
	_make_static_box(Vector3(0.5, 5.8, 3.0), Vector3(cx - 8.0, 2.9, cz - 5.5), conc)
	_make_static_box(Vector3(0.5, 5.8, 3.0), Vector3(cx - 8.0, 2.9, cz + 5.5), conc)
	_make_static_box(Vector3(0.5, 1.4, 8.0), Vector3(cx - 8.0, 5.1, cz), dev)


func _build_water_pool() -> void:
	# Recessed water pool at (-24, 0, 22), size 24 x 22
	var cx := -24.0
	var cz := 22.0
	var conc := TextureFactory.make_material("concrete_dark", Vector2(6, 6), 0.88)

	# Pool floor & walls
	_make_static_box(Vector3(24, 0.5, 22), Vector3(cx, -3.5, cz), conc)
	_make_static_box(Vector3(24, 3.6, 0.6), Vector3(cx, -1.7, cz - 11.0), conc)
	_make_static_box(Vector3(24, 3.6, 0.6), Vector3(cx, -1.7, cz + 11.0), conc)
	_make_static_box(Vector3(0.6, 3.6, 22), Vector3(cx - 12.0, -1.7, cz), conc)
	_make_static_box(Vector3(0.6, 3.6, 22), Vector3(cx + 12.0, -1.7, cz), conc)
	# Walk-out ramp on east edge
	_make_static_box(Vector3(8.5, 0.35, 5.0), Vector3(cx + 8.0, -1.6, cz), conc, "surface_concrete", Vector3(0, 0, 22))

	# Subdivided water surface mesh with custom GLSL wave/refraction/depth shader
	var water_mesh := MeshInstance3D.new()
	water_mesh.name = "WaterSurface"
	var pm := PlaneMesh.new()
	pm.size = Vector2(23.4, 21.4)
	pm.subdivide_width = 48
	pm.subdivide_depth = 48
	water_mesh.mesh = pm
	water_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = load("res://shaders/water_surface.gdshader")
	_water_mat.set_shader_parameter("horrible_mode", SandboxManager.horrible_water)
	water_mesh.material_override = _water_mat
	water_mesh.add_to_group("horrible_water")
	water_mesh.position = Vector3(cx, WATER_LEVEL, cz)
	add_child(water_mesh)

	# Water physics Area3D
	var area := Area3D.new()
	area.name = "WaterArea"
	area.collision_layer = 16 # Triggers
	area.collision_mask = 2 | 4 | 8 # Player, Props, Ragdolls
	area.position = Vector3(cx, -1.9, cz)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(23.2, 3.1, 21.2)
	cs.shape = bs
	area.add_child(cs)
	area.body_entered.connect(_on_water_entered)
	area.body_exited.connect(_on_water_exited)
	add_child(area)

	# Raycast-only water surface for bullet/crowbar liquid splashes (Layer 5 = 16)
	var ray_body := StaticBody3D.new()
	ray_body.name = "WaterRaySurface"
	ray_body.collision_layer = 16
	ray_body.collision_mask = 0
	ray_body.add_to_group("water_surface")
	ray_body.position = Vector3(cx, WATER_LEVEL, cz)
	var rcs := CollisionShape3D.new()
	var rbs := BoxShape3D.new()
	rbs.size = Vector3(23.4, 0.04, 21.4)
	rcs.shape = rbs
	ray_body.add_child(rcs)
	add_child(ray_body)


func _on_water_entered(body: Node3D) -> void:
	var splash_pos := Vector3(body.global_position.x, WATER_LEVEL, body.global_position.z)
	if body is PropBase:
		var pb := body as PropBase
		pb.water_volumes += 1
		var spd := pb.linear_velocity.length()
		if spd > 1.2:
			var intensity := clampf(spd * 0.16 + pb.mass * 0.015, 0.55, 2.4)
			WaterSplashFX.spawn_splash(get_tree().current_scene, splash_pos, intensity)
			SoundManager.play_3d("step_water", splash_pos, randf_range(0.78, 1.12), clampf(-8.0 + intensity * 3.5, -10.0, 2.0))
	elif body.has_method("set_in_water"):
		body.set_in_water(true)
		var spd := 4.0
		if body is CharacterBody3D:
			spd = (body as CharacterBody3D).velocity.length()
		var intensity := clampf(spd * 0.14, 0.6, 1.8)
		WaterSplashFX.spawn_splash(get_tree().current_scene, splash_pos, intensity)
		SoundManager.play_3d("step_water", splash_pos, 1.0, -1.0)


func _on_water_exited(body: Node3D) -> void:
	var splash_pos := Vector3(body.global_position.x, WATER_LEVEL, body.global_position.z)
	if body is PropBase:
		var pb := body as PropBase
		pb.water_volumes = maxi(0, pb.water_volumes - 1)
		if pb.water_volumes == 0 and pb.linear_velocity.length() > 3.0:
			WaterSplashFX.spawn_splash(get_tree().current_scene, splash_pos, 0.75)
			SoundManager.play_3d("step_water", splash_pos, 1.15, -5.0)
	elif body.has_method("set_in_water"):
		body.set_in_water(false)
		if body is CharacterBody3D and (body as CharacterBody3D).velocity.y > 2.5:
			WaterSplashFX.spawn_splash(get_tree().current_scene, splash_pos, 0.7)
			SoundManager.play_3d("step_water", splash_pos, 1.15, -4.0)


func _spawn_starter_props() -> void:
	# Starter playground on the plaza & near landmarks (not added to undo stack so map starts clean)
	PropFactory.spawn_prop("wood_crate", Vector3(-6, 0.8, -5), props_container, false)
	PropFactory.spawn_prop("wood_crate", Vector3(-6, 1.75, -5), props_container, false)
	PropFactory.spawn_prop("metal_crate", Vector3(-4.8, 0.85, -5.1), props_container, false)

	PropFactory.spawn_prop("explosive_barrel", Vector3(6.5, 0.9, -6), props_container, false)
	PropFactory.spawn_prop("explosive_barrel", Vector3(7.4, 0.9, -5.5), props_container, false)
	PropFactory.spawn_prop("blue_barrel", Vector3(5.6, 0.9, -6.4), props_container, false)

	PropFactory.spawn_prop("bouncy_ball", Vector3(2.2, 1.2, -3.5), props_container, false)
	PropFactory.spawn_prop("sofa", Vector3(-5.5, 0.8, 5.5), props_container, false)
	PropFactory.spawn_prop("ragdoll_combine", Vector3(-5.5, 0.4, 7.2), props_container, false)

	PropFactory.spawn_prop("bathtub", Vector3(21, 0.7, 13), props_container, false)
	PropFactory.spawn_prop("wheel", Vector3(20, 0.8, 15), props_container, false)
	PropFactory.spawn_prop("sawblade", Vector3(22, 0.7, 15.5), props_container, false)
	PropFactory.spawn_prop("companion_cube", Vector3(30, 0.8, -24), props_container, false)
