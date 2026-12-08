class_name PhysgunBeam
extends Node3D

## Glowing cyan Bezier energy beam connecting Physgun muzzle to held prop.

var active: bool = false
var start_pos: Vector3 = Vector3.ZERO
var control_dir: Vector3 = Vector3.FORWARD
var end_pos: Vector3 = Vector3.ZERO
var beam_color: Color = Color(0.22, 0.78, 1.0)

var _mesh_inst: MeshInstance3D
var _imm: ImmediateMesh
var _halo: MeshInstance3D
var _halo_light: OmniLight3D


func _ready() -> void:
	_imm = ImmediateMesh.new()
	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.mesh = _imm
	_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = beam_color
	mat.emission_enabled = true
	mat.emission = beam_color
	mat.emission_energy_multiplier = 4.2
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mesh_inst.material_override = mat
	add_child(_mesh_inst)

	_halo = MeshInstance3D.new()
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := SphereMesh.new()
	sm.radius = 0.085
	sm.height = 0.17
	_halo.mesh = sm
	_halo.material_override = mat
	add_child(_halo)

	_halo_light = OmniLight3D.new()
	_halo_light.light_color = beam_color
	_halo_light.omni_range = 4.5
	_halo_light.light_energy = 1.8
	add_child(_halo_light)

	visible = false


func update_beam(is_active: bool, muzzle: Vector3, forward_dir: Vector3, target: Vector3, cam_pos: Vector3) -> void:
	active = is_active
	visible = is_active
	if not is_active:
		return
	start_pos = muzzle
	control_dir = forward_dir
	end_pos = target

	_halo.global_position = target
	_halo_light.global_position = target
	var pulse := 0.85 + sin(Time.get_ticks_msec() * 0.02) * 0.2
	_halo.scale = Vector3.ONE * pulse

	var dist := muzzle.distance_to(target)
	var p1 := muzzle + forward_dir * clampf(dist * 0.45, 0.6, 5.0)
	var t_sec := Time.get_ticks_msec() * 0.008

	_imm.clear_surfaces()
	_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps := 18
	for i in steps + 1:
		var t := float(i) / float(steps)
		var u := 1.0 - t
		var pt := u * u * muzzle + 2.0 * u * t * p1 + t * t * target
		# Subtle plasma wiggle in middle
		var mid := sin(t * PI)
		pt += Vector3(sin(t_sec + t * 8.0), cos(t_sec * 1.3 + t * 7.0), 0.0) * 0.035 * mid

		var tangent: Vector3 = (2.0 * u * (p1 - muzzle) + 2.0 * t * (target - p1)).normalized()
		if tangent.length_squared() < 0.001:
			tangent = forward_dir
		var to_cam := (cam_pos - pt).normalized()
		var side := tangent.cross(to_cam).normalized() * (0.022 + 0.012 * mid)
		_imm.surface_add_vertex(to_local(pt - side))
		_imm.surface_add_vertex(to_local(pt + side))
	_imm.surface_end()
