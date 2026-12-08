class_name GModPlayer
extends CharacterBody3D

## First-person Source-style player controller with sandbox tools and firearms.

signal health_changed(hp: int, armor: int)
signal noclip_changed(enabled: bool)
signal target_info_changed(info_text: String)
signal underwater_changed(is_under: bool)

const STAND_HEIGHT := 1.82
const CROUCH_HEIGHT := 1.02
const STAND_EYE := 1.56
const CROUCH_EYE := 0.82

const WALK_SPEED := 7.2
const SPRINT_SPEED := 11.8
const CROUCH_SPEED := 4.2
const NOCLIP_SPEED := 15.0
const NOCLIP_FAST := 30.0
const JUMP_VEL := 7.8

var health: int = 100
var armor: int = 50
var is_noclip: bool = false
var is_crouching: bool = false
var in_water: bool = false
var ui_open: bool = false

var _head: Node3D
var _camera: Camera3D
var _flashlight: SpotLight3D
var _flashlight_enabled: bool = false
var _viewmodel: WeaponViewmodel
var _physgun_beam: PhysgunBeam
var _col_shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _pitch: float = 0.0
var _step_dist: float = 0.0

# Physgun state
var _phys_body: RigidBody3D = null
var _phys_local_pt: Vector3 = Vector3.ZERO
var _phys_dist: float = 4.0
var _phys_target_basis: Basis = Basis.IDENTITY

# Gravgun state
var _grav_body: RigidBody3D = null

# +use hand pickup state
var _use_body: RigidBody3D = null

# Toolgun state
var _weld_first_body: PhysicsBody3D = null
var _weld_first_pos: Vector3 = Vector3.ZERO
var _rope_first_body: Node3D = null
var _rope_first_pt: Vector3 = Vector3.ZERO
var _dup_prop_id: String = ""
var _dup_color: Color = Color.WHITE

# SMG cooldown
var _smg_cd: float = 0.0
var _shotgun_cd: float = 0.0
var _crowbar_cd: float = 0.0
var _ar2_cd: float = 0.0
var _crossbow_cd: float = 0.0
var _crossbow_bolts: Array[Dictionary] = []
var _bullet_mark_texture: Texture2D
var _last_thruster_sfx: bool = false
var _is_underwater: bool = false


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2 # Player
	collision_mask = 1 | 4 | 8 # World, Props, Ragdolls
	floor_snap_length = 0.28

	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.36
	_capsule.height = STAND_HEIGHT
	_col_shape = CollisionShape3D.new()
	_col_shape.shape = _capsule
	_col_shape.position = Vector3(0, STAND_HEIGHT * 0.5, 0)
	add_child(_col_shape)

	_head = Node3D.new()
	_head.position = Vector3(0, STAND_EYE, 0)
	add_child(_head)

	_camera = Camera3D.new()
	_camera.fov = SandboxManager.camera_fov
	_camera.far = 400.0
	_camera.near = 0.06
	_head.add_child(_camera)

	_flashlight = SpotLight3D.new()
	_flashlight.name = "Flashlight"
	_flashlight.light_color = Color(0.98, 0.96, 0.90)
	_flashlight.light_energy = 0.0
	_flashlight.spot_range = 36.0
	_flashlight.spot_angle = 36.0
	_flashlight.shadow_enabled = true
	_flashlight.visible = false
	_flashlight.position = Vector3.ZERO
	_flashlight.rotation = Vector3.ZERO
	_camera.add_child(_flashlight)

	_viewmodel = WeaponViewmodel.new()
	_camera.add_child(_viewmodel)
	_bullet_mark_texture = _make_bullet_mark_texture()

	_physgun_beam = PhysgunBeam.new()
	add_child(_physgun_beam)

	SandboxManager.weapon_changed.connect(_on_weapon_changed)
	SandboxManager.spawn_requested.connect(spawn_prop_in_front)

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	health_changed.emit(health, armor)


func set_ui_open(open_state: bool) -> void:
	ui_open = open_state
	if DisplayServer.get_name() == "headless":
		return
	if open_state:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_in_water(water: bool) -> void:
	in_water = water


func heal(amount: int) -> void:
	health = mini(100, health + amount)
	health_changed.emit(health, armor)


func take_damage(amount: int) -> void:
	if SandboxManager.godmode:
		return
	var absorbed := mini(armor, int(amount * 0.4))
	armor -= absorbed
	health = maxi(1, health - (amount - absorbed))
	health_changed.emit(health, armor)


func toggle_noclip() -> void:
	is_noclip = not is_noclip
	_col_shape.disabled = is_noclip
	velocity = Vector3.ZERO
	noclip_changed.emit(is_noclip)
	SoundManager.play_ui("ui_click", 1.2 if is_noclip else 0.85)
	SandboxManager.notify("Noclip " + ("ON" if is_noclip else "OFF"), "info")


func toggle_flashlight() -> void:
	_flashlight_enabled = not _flashlight_enabled
	_flashlight.visible = _flashlight_enabled
	_flashlight.light_energy = 3.6 if _flashlight_enabled else 0.0
	SoundManager.play_ui("flashlight")


func is_flashlight_enabled() -> bool:
	return _flashlight_enabled


func _on_weapon_changed(weapon_idx: int) -> void:
	_release_physgun()
	_release_gravgun()
	_viewmodel.set_weapon(weapon_idx)
	SoundManager.play_ui("ui_click", 1.05)


func _unhandled_input(event: InputEvent) -> void:
	if ui_open:
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _phys_body != null and Input.is_action_pressed("use"):
			# Rotate held prop with E + mouse
			var sens := 0.008
			var yaw_axis := Vector3.UP
			var pitch_axis := _camera.global_basis.x.normalized()
			_phys_target_basis = Basis(yaw_axis, mm.relative.x * sens) * _phys_target_basis
			_phys_target_basis = Basis(pitch_axis, mm.relative.y * sens) * _phys_target_basis
			_phys_target_basis = _phys_target_basis.orthonormalized()
		else:
			rotate_y(-mm.relative.x * SandboxManager.mouse_sensitivity)
			_pitch = clampf(_pitch - mm.relative.y * SandboxManager.mouse_sensitivity, -1.52, 1.52)
			_head.rotation.x = _pitch
			_viewmodel.add_look_sway(mm.relative)

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				if _phys_body != null:
					_phys_dist = clampf(_phys_dist + 1.1, 1.5, 34.0)
				else:
					var nxt := (SandboxManager.current_weapon - 1 + SandboxManager.Weapon.size()) % SandboxManager.Weapon.size()
					SandboxManager.set_weapon(nxt)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				if _phys_body != null:
					_phys_dist = clampf(_phys_dist - 1.1, 1.5, 34.0)
				else:
					var nxt := (SandboxManager.current_weapon + 1) % SandboxManager.Weapon.size()
					SandboxManager.set_weapon(nxt)
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				_handle_primary_press()
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				_handle_secondary_press()
		else:
			if mb.button_index == MOUSE_BUTTON_LEFT and SandboxManager.current_weapon == SandboxManager.Weapon.PHYSGUN:
				_release_physgun()

	elif event is InputEventKey and event.pressed and not event.echo:
		if Input.is_action_just_pressed("noclip"):
			toggle_noclip()
		elif Input.is_action_just_pressed("flashlight"):
			toggle_flashlight()
		elif Input.is_action_just_pressed("undo"):
			SandboxManager.undo_last()
		elif Input.is_action_just_pressed("use"):
			if _phys_body == null:
				_handle_use()
		elif Input.is_action_just_pressed("reload"):
			_handle_reload()
		elif Input.is_action_just_pressed("weapon_1"):
			SandboxManager.set_weapon(SandboxManager.Weapon.PHYSGUN)
		elif Input.is_action_just_pressed("weapon_2"):
			SandboxManager.set_weapon(SandboxManager.Weapon.GRAVGUN)
		elif Input.is_action_just_pressed("weapon_3"):
			SandboxManager.set_weapon(SandboxManager.Weapon.TOOLGUN)
		elif Input.is_action_just_pressed("weapon_4"):
			SandboxManager.set_weapon(SandboxManager.Weapon.CROWBAR)
		elif Input.is_action_just_pressed("weapon_5"):
			SandboxManager.set_weapon(SandboxManager.Weapon.SMG)
		elif Input.is_action_just_pressed("weapon_6"):
			SandboxManager.set_weapon(SandboxManager.Weapon.SHOTGUN)
		elif Input.is_action_just_pressed("weapon_7"):
			SandboxManager.set_weapon(SandboxManager.Weapon.AR2)
		elif Input.is_action_just_pressed("weapon_8"):
			SandboxManager.set_weapon(SandboxManager.Weapon.CROSSBOW)


func _process(delta: float) -> void:
	_camera.fov = lerpf(_camera.fov, SandboxManager.camera_fov, delta * 10.0)
	if _smg_cd > 0.0:
		_smg_cd -= delta
	if _shotgun_cd > 0.0:
		_shotgun_cd -= delta
	if _crowbar_cd > 0.0:
		_crowbar_cd -= delta
	if _ar2_cd > 0.0:
		_ar2_cd -= delta
	if _crossbow_cd > 0.0:
		_crossbow_cd -= delta

	if not ui_open and SandboxManager.current_weapon == SandboxManager.Weapon.SMG and Input.is_action_pressed("primary_fire"):
		if _smg_cd <= 0.0:
			_fire_smg()
	if not ui_open and SandboxManager.current_weapon == SandboxManager.Weapon.AR2 and Input.is_action_pressed("primary_fire"):
		if _ar2_cd <= 0.0:
			_fire_ar2()

	var thruster_on := (SandboxManager.thrusters_firing or Input.is_action_pressed("thruster_fire")) and not SandboxManager.active_thrusters.is_empty()
	if thruster_on != _last_thruster_sfx:
		_last_thruster_sfx = thruster_on
		SoundManager.set_thruster_loop(thruster_on)

	_update_physgun_beam()
	_update_target_hud()
	_viewmodel.set_physgun_active(is_instance_valid(_phys_body))
	_viewmodel.set_gravgun_active(is_instance_valid(_grav_body))
	_viewmodel.update_motion(delta, Vector2(velocity.x, velocity.z).length(), is_on_floor() and not is_noclip)

	var under_now := false
	for w in get_tree().get_nodes_in_group("gm_construct_world"):
		if w.has_method("is_point_underwater") and w.is_point_underwater(_camera.global_position):
			under_now = true
			break
	if under_now != _is_underwater:
		_is_underwater = under_now
		underwater_changed.emit(_is_underwater)


func _physics_process(delta: float) -> void:
	_update_crossbow_bolts(delta)
	if is_noclip:
		_process_noclip(delta)
	else:
		_process_walk(delta)

	_process_held_bodies(delta)


func _process_noclip(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var basis := _camera.global_basis
	var wish := (-basis.z * -input_dir.y + basis.x * input_dir.x)
	if Input.is_action_pressed("jump"):
		wish += Vector3.UP
	if Input.is_action_pressed("crouch"):
		wish += Vector3.DOWN
	if wish.length_squared() > 0.001:
		wish = wish.normalized()
	var spd := NOCLIP_FAST if Input.is_action_pressed("sprint") else NOCLIP_SPEED
	velocity = velocity.lerp(wish * spd, clampf(delta * 12.0, 0.0, 1.0))
	global_position += velocity * delta


func _process_walk(delta: float) -> void:
	# Smooth crouch height
	var want_crouch := Input.is_action_pressed("crouch") and not ui_open
	if want_crouch != is_crouching:
		is_crouching = want_crouch
	var target_h := CROUCH_HEIGHT if is_crouching else STAND_HEIGHT
	var target_eye := CROUCH_EYE if is_crouching else STAND_EYE
	_capsule.height = lerpf(_capsule.height, target_h, delta * 14.0)
	_col_shape.position.y = _capsule.height * 0.5
	_head.position.y = lerpf(_head.position.y, target_eye, delta * 14.0)

	var g := SandboxManager.BASE_GRAVITY * SandboxManager.gravity_scale
	if in_water:
		velocity.y -= g * 0.25 * delta
		if not ui_open and Input.is_action_pressed("jump"):
			velocity.y = lerpf(velocity.y, 5.5, delta * 6.0)
		velocity *= maxf(0.0, 1.0 - delta * 2.5)
	elif not is_on_floor():
		velocity.y -= g * delta

	var input_vec := Vector2.ZERO if ui_open else Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var wish_dir := (global_basis * Vector3(input_vec.x, 0, input_vec.y)).normalized()
	var max_spd := CROUCH_SPEED if is_crouching else (SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED)

	if is_on_floor() or in_water:
		# Ground friction & acceleration
		var horiz := Vector3(velocity.x, 0, velocity.z)
		var spd := horiz.length()
		if spd > 0.01:
			var drop := spd * 9.5 * delta
			horiz *= maxf(spd - drop, 0.0) / spd
		var add_spd := wish_dir * max_spd
		horiz = horiz.lerp(add_spd, clampf(delta * 13.0, 0.0, 1.0))
		velocity.x = horiz.x
		velocity.z = horiz.z

		if not ui_open and is_on_floor() and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VEL * sqrt(maxf(0.25, SandboxManager.gravity_scale))

		# Footsteps
		if is_on_floor() and horiz.length() > 1.2:
			_step_dist += horiz.length() * delta
			if _step_dist >= 2.25:
				_step_dist = 0.0
				_play_footstep()
	else:
		# Source-style air strafe acceleration
		var horiz := Vector3(velocity.x, 0, velocity.z)
		var current_proj := horiz.dot(wish_dir)
		var add_limit := clampf(max_spd - current_proj, 0.0, 22.0 * delta)
		horiz += wish_dir * add_limit
		velocity.x = horiz.x
		velocity.z = horiz.z

	move_and_slide()

	# Push rigid bodies gently when walking into them
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is RigidBody3D and not (collider as RigidBody3D).freeze:
			var rb := collider as RigidBody3D
			var push_dir := -col.get_normal()
			push_dir.y = 0.0
			rb.apply_central_impulse(push_dir * clampf(velocity.length() * 1.4, 2.0, 18.0))


func _play_footstep() -> void:
	if in_water:
		SoundManager.play_3d("step_water", global_position, randf_range(0.9, 1.1), -6.0)
		return
	var floor_col := get_last_slide_collision()
	var sfx := "step_concrete"
	if floor_col and floor_col.get_collider() is Node:
		var n := floor_col.get_collider() as Node
		if n.is_in_group("surface_grass"):
			sfx = "step_grass"
	SoundManager.play_3d(sfx, global_position, randf_range(0.92, 1.08), -7.0)


func _process_held_bodies(_delta: float) -> void:
	var cam_pos := _camera.global_position
	var fwd := -_camera.global_basis.z.normalized()

	if is_instance_valid(_phys_body):
		if _phys_body.freeze:
			_phys_body.set_frozen(false) if _phys_body.has_method("set_frozen") else (_phys_body.set("freeze", false))
		_phys_body.sleeping = false
		var target_pos := cam_pos + fwd * _phys_dist
		var grab_world := _phys_body.to_global(_phys_local_pt)
		var offset_from_center := grab_world - _phys_body.global_position
		var desired_pos := target_pos - offset_from_center
		var vel := (desired_pos - _phys_body.global_position) * 14.0
		if vel.length() > 38.0:
			vel = vel.normalized() * 38.0
		_phys_body.linear_velocity = vel

		# Smooth angular alignment toward _phys_target_basis
		var diff_basis := _phys_target_basis * _phys_body.global_basis.inverse()
		var q := diff_basis.get_rotation_quaternion()
		if q.w < 0.0:
			q = -q
		var axis := q.get_axis()
		var angle := q.get_angle()
		if angle > 0.005 and axis.length_squared() > 0.001:
			_phys_body.angular_velocity = axis.normalized() * clampf(angle * 10.0, 0.0, 14.0)
		else:
			_phys_body.angular_velocity *= 0.65
	elif _phys_body != null:
		_release_physgun()

	if is_instance_valid(_grav_body):
		if _grav_body.freeze:
			_release_gravgun()
		else:
			_grav_body.sleeping = false
			var hold_pt := cam_pos + fwd * 2.1
			var vel := (hold_pt - _grav_body.global_position) * 16.0
			_grav_body.linear_velocity = vel.limit_length(32.0)
			_grav_body.angular_velocity *= 0.8

	if is_instance_valid(_use_body):
		if _use_body.freeze:
			_use_body = null
		else:
			_use_body.sleeping = false
			var hold_pt := cam_pos + fwd * 1.85
			_use_body.linear_velocity = ((hold_pt - _use_body.global_position) * 12.0).limit_length(22.0)
			_use_body.angular_velocity *= 0.75


func _update_physgun_beam() -> void:
	if is_instance_valid(_phys_body):
		var muzzle := _viewmodel.get_muzzle_world_pos(SandboxManager.Weapon.PHYSGUN)
		var target := _phys_body.to_global(_phys_local_pt)
		var fwd := -_camera.global_basis.z.normalized()
		_physgun_beam.update_beam(true, muzzle, fwd, target, _camera.global_position)
		SoundManager.set_physgun_hum(true)
	else:
		_physgun_beam.update_beam(false, Vector3.ZERO, Vector3.FORWARD, Vector3.ZERO, Vector3.ZERO)
		SoundManager.set_physgun_hum(false)


func _raycast(max_dist: float, mask: int = 1 | 4 | 8) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var origin := _camera.global_position
	var end := origin + (-_camera.global_basis.z.normalized()) * max_dist
	var query := PhysicsRayQueryParameters3D.create(origin, end, mask)
	query.exclude = [get_rid()]
	return space.intersect_ray(query)


func _update_target_hud() -> void:
	var hit := _raycast(36.0, 4 | 8)
	if hit.is_empty():
		target_info_changed.emit("")
		return
	var col = hit.get("collider")
	if col is PropBase:
		var pb := col as PropBase
		var status := " [FROZEN]" if pb.is_frozen else ""
		target_info_changed.emit("%s  |  %.0f kg%s" % [pb.prop_name, pb.mass, status])
	elif col is RigidBody3D:
		target_info_changed.emit("Physics Body  |  %.0f kg" % (col as RigidBody3D).mass)
	else:
		target_info_changed.emit("")


func _handle_primary_press() -> void:
	match SandboxManager.current_weapon:
		SandboxManager.Weapon.PHYSGUN:
			_physgun_grab()
		SandboxManager.Weapon.GRAVGUN:
			_gravgun_punt()
		SandboxManager.Weapon.TOOLGUN:
			_toolgun_fire(true)
		SandboxManager.Weapon.CROWBAR:
			_swing_crowbar()
		SandboxManager.Weapon.SMG:
			if _smg_cd <= 0.0:
				_fire_smg()
		SandboxManager.Weapon.SHOTGUN:
			if _shotgun_cd <= 0.0:
				_fire_shotgun()
		SandboxManager.Weapon.AR2:
			if _ar2_cd <= 0.0:
				_fire_ar2()
		SandboxManager.Weapon.CROSSBOW:
			if _crossbow_cd <= 0.0:
				_fire_crossbow()


func _handle_secondary_press() -> void:
	match SandboxManager.current_weapon:
		SandboxManager.Weapon.PHYSGUN:
			_physgun_freeze_action()
		SandboxManager.Weapon.GRAVGUN:
			_gravgun_pull_toggle()
		SandboxManager.Weapon.TOOLGUN:
			_toolgun_fire(false)


func _handle_reload() -> void:
	if SandboxManager.current_weapon == SandboxManager.Weapon.PHYSGUN:
		var hit := _raycast(36.0, 4 | 8)
		if not hit.is_empty() and hit.collider is PropBase:
			var pb := hit.collider as PropBase
			if pb.is_frozen:
				pb.set_frozen(false)
				SoundManager.play_ui("physgun_drop")
				SandboxManager.notify("Unfroze " + pb.prop_name, "info")


func _handle_use() -> void:
	if is_instance_valid(_use_body):
		_use_body = null
		SoundManager.play_ui("physgun_drop", 1.1)
		return
	var hit := _raycast(3.2, 4 | 8)
	if hit.is_empty():
		return
	var col = hit.collider
	if col.has_method("use_interact"):
		if col.use_interact(self):
			return
	if col is RigidBody3D and not (col as RigidBody3D).freeze and (col as RigidBody3D).mass <= 65.0:
		_use_body = col as RigidBody3D
		SoundManager.play_ui("ui_click", 1.2)


# --- PHYSGUN ---

func _physgun_grab() -> void:
	var hit := _raycast(36.0, 1 | 4 | 8)
	if hit.is_empty():
		return
	var col = hit.collider
	if col is RigidBody3D:
		_phys_body = col as RigidBody3D
		if _phys_body is PropBase and (_phys_body as PropBase).is_frozen:
			(_phys_body as PropBase).set_frozen(false)
		else:
			_phys_body.freeze = false
		var hit_pt: Vector3 = hit.position
		_phys_local_pt = _phys_body.to_local(hit_pt)
		_phys_dist = clampf(_camera.global_position.distance_to(hit_pt), 1.6, 34.0)
		_phys_target_basis = _phys_body.global_basis
		SoundManager.play_ui("physgun_grab", 1.0, -5.0)
		_viewmodel.trigger_fire_anim(SandboxManager.Weapon.PHYSGUN)


func _release_physgun() -> void:
	if _phys_body != null:
		_phys_body = null
		SoundManager.play_ui("physgun_drop", 1.0, -7.0)


func _physgun_freeze_action() -> void:
	if is_instance_valid(_phys_body):
		var b := _phys_body
		_phys_body = null
		if b is PropBase:
			(b as PropBase).set_frozen(true)
		else:
			b.freeze = true
		SoundManager.play_3d("physgun_freeze", b.global_position, 1.0, -3.0)
		return

	var hit := _raycast(36.0, 4 | 8)
	if not hit.is_empty() and hit.collider is PropBase:
		var pb := hit.collider as PropBase
		pb.set_frozen(not pb.is_frozen)
		SoundManager.play_3d("physgun_freeze", pb.global_position, 1.0 if pb.is_frozen else 0.75, -3.0)


# --- GRAVGUN ---

func _gravgun_pull_toggle() -> void:
	if is_instance_valid(_grav_body):
		_release_gravgun()
		return
	var hit := _raycast(16.0, 1 | 4 | 8)
	if not hit.is_empty() and hit.collider is RigidBody3D:
		var rb := hit.collider as RigidBody3D
		if rb is PropBase and (rb as PropBase).is_frozen:
			return
		_grav_body = rb
		SoundManager.play_ui("gravgun_pull", 1.0, -4.0)


func _release_gravgun() -> void:
	_grav_body = null


func _gravgun_punt() -> void:
	var fwd := -_camera.global_basis.z.normalized()
	_viewmodel.trigger_fire_anim(SandboxManager.Weapon.GRAVGUN)
	if is_instance_valid(_grav_body):
		var rb := _grav_body
		_grav_body = null
		rb.sleeping = false
		rb.linear_velocity = fwd * 30.0 + Vector3.UP * 3.0
		SoundManager.play_3d("gravgun_punt", _camera.global_position, 1.0, -2.0)
		return

	var hit := _raycast(12.0, 1 | 4 | 8)
	if not hit.is_empty() and hit.collider is RigidBody3D:
		var rb := hit.collider as RigidBody3D
		if rb is PropBase and (rb as PropBase).is_frozen:
			return
		rb.sleeping = false
		rb.apply_central_impulse(fwd * clampf(rb.mass * 22.0, 260.0, 950.0) + Vector3.UP * 80.0)
		SoundManager.play_3d("gravgun_punt", hit.position, 1.05, -2.0)
		if rb.has_method("take_damage"):
			rb.take_damage(12.0, hit.position)


# --- TOOLGUN ---

func _toolgun_fire(is_primary: bool) -> void:
	var hit := _raycast(50.0, 1 | 4 | 8)
	if hit.is_empty():
		return

	_viewmodel.trigger_fire_anim(SandboxManager.Weapon.TOOLGUN)
	var muzzle := _viewmodel.get_muzzle_world_pos(SandboxManager.Weapon.TOOLGUN)
	_spawn_tracer(muzzle, hit.position, Color(0.25, 0.72, 1.0))
	SoundManager.play_3d("toolgun_fire", hit.position, randf_range(0.94, 1.06), -3.0)

	var col = hit.collider
	var hit_pos: Vector3 = hit.position
	var hit_normal: Vector3 = hit.normal
	var mode := SandboxManager.current_tool

	match mode:
		SandboxManager.ToolMode.WELD:
			if not is_primary:
				_weld_first_body = null
				SandboxManager.notify("Weld selection cleared", "info")
				return
			if _weld_first_body == null:
				if col is RigidBody3D:
					_weld_first_body = col as PhysicsBody3D
					_weld_first_pos = hit_pos
					SandboxManager.notify("Weld: Select second prop or world", "info")
				else:
					SandboxManager.notify("Weld: First target must be a physics prop!", "warn")
			else:
				if not is_instance_valid(_weld_first_body) or col == _weld_first_body:
					_weld_first_body = null
					return
				if col is PhysicsBody3D:
					_create_weld(_weld_first_body, col as PhysicsBody3D, hit_pos)
					_weld_first_body = null
					SandboxManager.notify("Welded!", "info")

		SandboxManager.ToolMode.ROPE:
			if not is_primary:
				_rope_first_body = null
				SandboxManager.notify("Rope selection cleared", "info")
				return
			if _rope_first_body == null and _rope_first_pt == Vector3.ZERO:
				_rope_first_body = col if col is RigidBody3D else null
				_rope_first_pt = _rope_first_body.to_local(hit_pos) if _rope_first_body else hit_pos
				SandboxManager.notify("Rope: Click second point", "info")
			else:
				var body_b: Node3D = col if col is RigidBody3D else null
				var pt_b: Vector3 = body_b.to_local(hit_pos) if body_b else hit_pos
				var world_a := _rope_first_body.to_global(_rope_first_pt) if is_instance_valid(_rope_first_body) else _rope_first_pt
				var rope := RopeVisual.new()
				rope.body_a = _rope_first_body
				rope.local_a = _rope_first_pt
				rope.body_b = body_b
				rope.local_b = pt_b
				rope.rope_length = maxf(0.5, world_a.distance_to(hit_pos) * 1.02)
				SandboxManager.constraints_container.add_child(rope)
				SandboxManager.register_constraint(rope, "Rope")
				_rope_first_body = null
				_rope_first_pt = Vector3.ZERO
				SandboxManager.notify("Rope attached!", "info")

		SandboxManager.ToolMode.THRUSTER:
			if is_primary and col is RigidBody3D:
				_attach_thruster(col as RigidBody3D, hit_pos, hit_normal)
				SandboxManager.notify("Thruster attached (Hold T to fire!)", "info")

		SandboxManager.ToolMode.BALLOON:
			if is_primary:
				_attach_balloon(col as Node3D, hit_pos)
				SandboxManager.notify("Balloon attached!", "info")

		SandboxManager.ToolMode.AXIS:
			if is_primary and col is RigidBody3D:
				_attach_axis(col as RigidBody3D, hit_pos, hit_normal)
				SandboxManager.notify("Spinning Axis attached!", "info")

		SandboxManager.ToolMode.COLOR:
			if col is PropBase:
				var pb := col as PropBase
				var new_col := SandboxManager.tool_color if is_primary else Color.WHITE
				SandboxManager.push_undo({"type": "color", "node": pb, "prev_color": pb.current_tint})
				pb.apply_tint(new_col)
				SandboxManager.notify("Painted " + pb.prop_name, "info")

		SandboxManager.ToolMode.DUPLICATOR:
			if not is_primary:
				if col is PropBase:
					_dup_prop_id = (col as PropBase).prop_id
					_dup_color = (col as PropBase).current_tint
					SandboxManager.notify("Copied: " + (col as PropBase).prop_name, "info")
			else:
				if _dup_prop_id.is_empty():
					SandboxManager.notify("Right-click a prop first to copy!", "warn")
				else:
					var spawned := PropFactory.spawn_prop(_dup_prop_id, hit_pos + hit_normal * 0.65, SandboxManager.props_container, true)
					if spawned is PropBase:
						(spawned as PropBase).apply_tint(_dup_color)
					SandboxManager.notify("Duplicated!", "info")

		SandboxManager.ToolMode.IGNITER:
			if col is PropBase:
				if is_primary:
					(col as PropBase).ignite(10.0)
					SandboxManager.notify("Ignited!", "info")
				else:
					(col as PropBase).extinguish()
					SandboxManager.notify("Extinguished", "info")

		SandboxManager.ToolMode.REMOVER:
			if is_primary:
				if col is BalloonAttachment:
					(col as BalloonAttachment).pop()
					SandboxManager.notify("Removed Balloon", "info")
				elif col is PropBase:
					var parent := (col as Node).get_parent()
					if parent and parent.name.begins_with("Ragdoll_"):
						parent.queue_free()
						SandboxManager.notify("Removed Ragdoll", "info")
					else:
						(col as Node).queue_free()
						SandboxManager.notify("Removed " + (col as PropBase).prop_name, "info")


func _create_weld(body_a: PhysicsBody3D, body_b: PhysicsBody3D, world_pt: Vector3) -> void:
	var j := Generic6DOFJoint3D.new()
	j.position = world_pt
	j.exclude_nodes_from_collision = true
	for axis_flag in [
		Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT,
		Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT
	]:
		j.set_flag_x(axis_flag, true)
		j.set_flag_y(axis_flag, true)
		j.set_flag_z(axis_flag, true)
	for p in [
		Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT,
		Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT,
		Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT,
		Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT
	]:
		j.set_param_x(p, 0.0)
		j.set_param_y(p, 0.0)
		j.set_param_z(p, 0.0)
	SandboxManager.constraints_container.add_child(j)
	j.node_a = j.get_path_to(body_a)
	j.node_b = j.get_path_to(body_b)
	SandboxManager.register_constraint(j, "Weld")


func _attach_thruster(rb: RigidBody3D, hit_pos: Vector3, hit_normal: Vector3) -> void:
	var th := ThrusterAttachment.new()
	th.parent_body = rb
	th.thrust_force = SandboxManager.thruster_force
	rb.add_child(th)
	th.global_position = hit_pos + hit_normal * 0.14
	var up := hit_normal.normalized()
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := up.cross(ref).normalized()
	var z := x.cross(up).normalized()
	th.global_basis = Basis(x, up, z)
	SandboxManager.register_constraint(th, "Thruster")


func _attach_balloon(target_node: Node3D, hit_pos: Vector3) -> void:
	var b := BalloonAttachment.new()
	b.lift_force = SandboxManager.balloon_lift
	b.position = hit_pos + Vector3(0, 1.8, 0)

	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.64
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = SandboxManager.tool_color
	mat.roughness = 0.22
	mi.material_override = mat
	b.add_child(mi)

	var cs := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 0.28
	cs.shape = ss
	b.add_child(cs)

	SandboxManager.props_container.add_child(b)

	var rope := RopeVisual.new()
	rope.body_a = b
	rope.local_a = Vector3(0, -0.3, 0)
	if target_node is RigidBody3D:
		rope.body_b = target_node
		rope.local_b = target_node.to_local(hit_pos)
	else:
		rope.body_b = null
		rope.local_b = hit_pos
	rope.rope_length = 1.55
	rope.stiffness = 120.0
	rope.rope_color = Color(0.92, 0.92, 0.94)
	rope.rope_radius = 0.01
	SandboxManager.constraints_container.add_child(rope)
	b.rope_node = rope

	SandboxManager.register_constraint(b, "Balloon", [rope])


func _attach_axis(rb: RigidBody3D, hit_pos: Vector3, hit_normal: Vector3) -> void:
	var anchor := StaticBody3D.new()
	anchor.collision_layer = 0
	anchor.collision_mask = 0
	anchor.position = hit_pos
	SandboxManager.constraints_container.add_child(anchor)

	var hinge := HingeJoint3D.new()
	hinge.position = hit_pos
	# HingeJoint3D rotates around local Z; align local Z with hit_normal
	var z_axis := hit_normal.normalized()
	var ref := Vector3.UP if absf(z_axis.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var x_axis := ref.cross(z_axis).normalized()
	var y_axis := z_axis.cross(x_axis).normalized()
	hinge.basis = Basis(x_axis, y_axis, z_axis)
	hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT, false)
	SandboxManager.constraints_container.add_child(hinge)
	hinge.node_a = hinge.get_path_to(rb)
	hinge.node_b = hinge.get_path_to(anchor)
	SandboxManager.register_constraint(hinge, "Axis", [anchor])


# --- CROWBAR & SMG ---

func _swing_crowbar() -> void:
	if _crowbar_cd > 0.0:
		return
	_crowbar_cd = 0.32
	_viewmodel.trigger_fire_anim(SandboxManager.Weapon.CROWBAR)
	SoundManager.play_ui("crowbar_swing", randf_range(0.92, 1.08), -3.0)

	var hit := _raycast(2.9, 1 | 4 | 8 | 16)
	if hit.is_empty():
		return
	var hit_liquid := _spawn_liquid_hit(hit, 0.9)
	if hit_liquid:
		return
	SoundManager.play_3d("crowbar_hit", hit.position, randf_range(0.9, 1.12), -2.0)
	_spawn_impact_spark(hit.position, Color(1.0, 0.85, 0.45))
	var col = hit.collider
	if col is RigidBody3D:
		var rb := col as RigidBody3D
		if rb is PropBase and not (rb as PropBase).is_frozen:
			rb.sleeping = false
			rb.apply_impulse((- _camera.global_basis.z.normalized()) * 210.0, hit.position - rb.global_position)
		if rb.has_method("take_damage"):
			rb.take_damage(26.0, hit.position)


func _fire_smg() -> void:
	_smg_cd = 0.095
	_viewmodel.trigger_fire_anim(SandboxManager.Weapon.SMG)
	SoundManager.play_3d("smg_fire", _camera.global_position, randf_range(0.95, 1.08), -4.0)
	_pitch = clampf(_pitch + 0.012, -1.52, 1.52)
	_head.rotation.x = _pitch

	var hit := _raycast(95.0, 1 | 4 | 8 | 16)
	if hit.is_empty():
		return
	if _spawn_liquid_hit(hit, 0.55):
		return
	var muzzle := _viewmodel.get_muzzle_world_pos(SandboxManager.Weapon.SMG)
	_spawn_tracer(muzzle, hit.position, Color(1.0, 0.85, 0.45))
	_spawn_impact_spark(hit.position, Color(1.0, 0.78, 0.35))
	_spawn_bullet_decal(hit.position, hit.normal, 0.13, hit.collider)

	var col = hit.collider
	if col is RigidBody3D:
		var rb := col as RigidBody3D
		if rb is PropBase and not (rb as PropBase).is_frozen:
			rb.sleeping = false
			rb.apply_impulse((-_camera.global_basis.z.normalized()) * 135.0, hit.position - rb.global_position)
		if rb.has_method("take_damage"):
			rb.take_damage(18.0, hit.position)


func _fire_shotgun() -> void:
	_shotgun_cd = 0.75
	_viewmodel.trigger_fire_anim(SandboxManager.Weapon.SHOTGUN)
	SoundManager.play_3d("smg_fire", _camera.global_position, 0.72, 1.0)
	_pitch = clampf(_pitch + 0.028, -1.52, 1.52)
	_head.rotation.x = _pitch

	var forward := -_camera.global_basis.z.normalized()
	var right := _camera.global_basis.x.normalized()
	var up := _camera.global_basis.y.normalized()
	var muzzle := _camera.global_position

	for pellet in range(8):
		var spread := Vector2(randf_range(-0.045, 0.045), randf_range(-0.045, 0.045))
		var direction := (forward + right * spread.x + up * spread.y).normalized()
		var origin := _camera.global_position
		var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 55.0, 1 | 4 | 8 | 16)
		query.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			continue
		if _spawn_liquid_hit(hit, 0.85):
			continue
		_spawn_tracer(muzzle, hit.position, Color(1.0, 0.72, 0.28))
		_spawn_bullet_decal(hit.position, hit.normal, 0.16, hit.collider)
		var col = hit.collider
		if col is RigidBody3D:
			var rb := col as RigidBody3D
			rb.apply_impulse(direction * 65.0, hit.position - rb.global_position)
			if rb.has_method("take_damage"):
				rb.take_damage(10.0, hit.position)


func _fire_ar2() -> void:
	_ar2_cd = 0.14
	_viewmodel.trigger_fire_anim(SandboxManager.Weapon.AR2)
	SoundManager.play_3d("ar2_fire", _camera.global_position, randf_range(0.95, 1.05), -2.0)
	_pitch = clampf(_pitch + 0.009, -1.52, 1.52)
	_head.rotation.x = _pitch

	var hit := _raycast(130.0, 1 | 4 | 8 | 16)
	if hit.is_empty() or _spawn_liquid_hit(hit, 0.5):
		return
	var muzzle := _viewmodel.get_muzzle_world_pos(SandboxManager.Weapon.AR2)
	_spawn_tracer(muzzle, hit.position, Color(0.46, 0.86, 1.0))
	_spawn_impact_spark(hit.position, Color(0.42, 0.82, 1.0))
	_spawn_bullet_decal(hit.position, hit.normal, 0.14, hit.collider)

	var col = hit.collider
	if col is RigidBody3D:
		var rb := col as RigidBody3D
		if rb is PropBase and not (rb as PropBase).is_frozen:
			rb.sleeping = false
			rb.apply_impulse((-_camera.global_basis.z.normalized()) * 175.0, hit.position - rb.global_position)
		if rb.has_method("take_damage"):
			rb.take_damage(28.0, hit.position)


func _fire_crossbow() -> void:
	_crossbow_cd = 0.85
	_viewmodel.trigger_fire_anim(SandboxManager.Weapon.CROSSBOW)
	SoundManager.play_3d("crossbow_fire", _camera.global_position, randf_range(0.94, 1.06), -1.0)

	var root := get_tree().current_scene
	if not root:
		return
	var bolt := Node3D.new()
	var shaft := MeshInstance3D.new()
	var shaft_mesh := CylinderMesh.new()
	shaft_mesh.top_radius = 0.012
	shaft_mesh.bottom_radius = 0.018
	shaft_mesh.height = 0.78
	shaft.mesh = shaft_mesh
	shaft.rotation.x = -PI * 0.5
	var shaft_mat := StandardMaterial3D.new()
	shaft_mat.albedo_color = Color(0.62, 0.66, 0.7)
	shaft_mat.metallic = 0.82
	shaft_mat.roughness = 0.28
	shaft.material_override = shaft_mat
	bolt.add_child(shaft)
	var tip := MeshInstance3D.new()
	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.0
	tip_mesh.bottom_radius = 0.034
	tip_mesh.height = 0.13
	tip.mesh = tip_mesh
	tip.rotation.x = -PI * 0.5
	tip.position.z = -0.43
	tip.material_override = shaft_mat
	bolt.add_child(tip)
	root.add_child(bolt)

	var direction := -_camera.global_basis.z.normalized()
	bolt.global_position = _viewmodel.get_muzzle_world_pos(SandboxManager.Weapon.CROSSBOW)
	var up := Vector3.RIGHT if absf(direction.dot(Vector3.UP)) > 0.98 else Vector3.UP
	bolt.look_at(bolt.global_position + direction, up)
	_crossbow_bolts.append({
		"node": bolt,
		"velocity": direction * 72.0,
		"lifetime": 8.0,
	})


func _update_crossbow_bolts(delta: float) -> void:
	var active_bolts: Array[Dictionary] = []
	for bolt_state in _crossbow_bolts:
		var bolt = bolt_state.get("node") as Node3D
		if not is_instance_valid(bolt):
			continue
		var lifetime: float = bolt_state.get("lifetime", 0.0) - delta
		if lifetime <= 0.0:
			bolt.queue_free()
			continue

		var velocity: Vector3 = bolt_state.get("velocity", Vector3.ZERO)
		velocity.y -= 2.4 * delta
		var next_position: Vector3 = bolt.global_position + velocity * delta
		var query := PhysicsRayQueryParameters3D.create(bolt.global_position, next_position, 1 | 4 | 8 | 16)
		query.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit.position
			if not _spawn_liquid_hit(hit, 0.75):
				_spawn_bullet_decal(hit_pos, hit.normal, 0.2, hit.collider)
				_spawn_impact_spark(hit_pos, Color(0.72, 0.78, 0.84))
				var collider = hit.collider
				if collider is RigidBody3D:
					var rb := collider as RigidBody3D
					if not rb.freeze:
						rb.sleeping = false
						rb.apply_impulse(velocity.normalized() * 260.0, hit_pos - rb.global_position)
					if rb.has_method("take_damage"):
						rb.take_damage(80.0, hit_pos)
				if collider is Node3D:
					bolt.reparent(collider, true)
					bolt.global_position = hit_pos
					get_tree().create_timer(12.0).timeout.connect(bolt.queue_free)
				else:
					bolt.queue_free()
			else:
				bolt.queue_free()
			continue

		bolt.global_position = next_position
		var up := Vector3.RIGHT if absf(velocity.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP
		bolt.look_at(next_position + velocity.normalized(), up)
		bolt_state["velocity"] = velocity
		bolt_state["lifetime"] = lifetime
		active_bolts.append(bolt_state)
	_crossbow_bolts = active_bolts


# --- SPAWNING & VFX ---

func spawn_prop_in_front(prop_id: String) -> Node3D:
	if not SandboxManager.props_container:
		return null
	var hit := _raycast(12.0, 1 | 4 | 8)
	var pos: Vector3
	if not hit.is_empty():
		pos = hit.position + hit.normal * 0.85
	else:
		pos = _camera.global_position + (-_camera.global_basis.z.normalized()) * 4.5
	pos.y = maxf(pos.y, 0.45)

	var node := PropFactory.spawn_prop(prop_id, pos, SandboxManager.props_container, true)
	SoundManager.play_ui("ui_spawn", randf_range(0.95, 1.08))
	SandboxManager.notify("Spawned " + _get_prop_label(prop_id), "spawn")
	return node


func _get_prop_label(prop_id: String) -> String:
	for item in SandboxManager.PROP_CATALOG:
		if item["id"] == prop_id:
			return item["name"]
	return prop_id


func _spawn_tracer(from_pt: Vector3, to_pt: Vector3, col: Color) -> void:
	var root := get_tree().current_scene
	if not root:
		return
	var diff := to_pt - from_pt
	var dist := diff.length()
	if dist < 0.1:
		return
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.014
	cyl.bottom_radius = 0.014
	cyl.height = dist
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 4.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	root.add_child(mi)
	mi.global_position = (from_pt + to_pt) * 0.5
	var up := diff / dist
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := up.cross(ref).normalized()
	var z := x.cross(up).normalized()
	mi.global_basis = Basis(x, up, z)

	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.09)
	tw.tween_callback(mi.queue_free)


func _spawn_liquid_hit(hit: Dictionary, intensity: float) -> bool:
	if hit.is_empty():
		return false
	var collider = hit.get("collider")
	if not collider is Node:
		return false
	var node := collider as Node
	if not node.is_in_group("water_surface"):
		return false
	var pos: Vector3 = hit.position
	pos.y = GmConstruct.WATER_LEVEL
	WaterSplashFX.spawn_splash(get_tree().current_scene, pos, intensity)
	SoundManager.play_3d("step_water", pos, randf_range(0.86, 1.12), clampf(-5.0 + intensity * 4.0, -8.0, 2.0))
	return true


func _spawn_impact_spark(pos: Vector3, col: Color) -> void:
	var root := get_tree().current_scene
	if not root:
		return
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 4.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	root.add_child(mi)
	mi.global_position = pos

	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 2.2, 0.12)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.12)
	tw.chain().tween_callback(mi.queue_free)


func _make_bullet_mark_texture() -> Texture2D:
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var radius := Vector2(x - 15.5, y - 15.5).length() / 15.5
			var alpha := clampf((1.0 - radius) * 7.0, 0.0, 0.9)
			if radius < 0.28:
				alpha *= 0.58
			elif radius > 0.72:
				alpha *= 0.72
			image.set_pixel(x, y, Color(0.018, 0.014, 0.012, alpha))
	return ImageTexture.create_from_image(image)


func _spawn_bullet_decal(pos: Vector3, normal: Vector3, diameter: float, collider: Object = null) -> void:
	var root := get_tree().current_scene
	if not root or not _bullet_mark_texture:
		return
	var decal := Decal.new()
	decal.texture_albedo = _bullet_mark_texture
	decal.size = Vector3(diameter, diameter, 0.24)
	decal.modulate = Color(1.0, 1.0, 1.0, 0.92)
	var parent := root
	if collider is Node3D:
		parent = collider as Node3D
	parent.add_child(decal)
	decal.global_position = pos + normal * 0.012
	var up := Vector3.RIGHT if absf(normal.dot(Vector3.UP)) > 0.98 else Vector3.UP
	decal.look_at(decal.global_position - normal, up)
	var tween := decal.create_tween()
	tween.tween_property(decal, "modulate:a", 0.0, 18.0)
	tween.tween_callback(decal.queue_free)
