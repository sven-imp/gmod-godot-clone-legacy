extends Node

## Central sandbox state: InputMap setup, Undo stack, Toolgun settings, Prop catalog, Cleanup & Gravity.

signal notification_pushed(text: String, kind: String)
signal prop_count_changed(count: int)
signal tool_changed(mode: int)
signal weapon_changed(weapon_idx: int)
signal spawn_requested(prop_id: String)

const BASE_GRAVITY := 19.6

enum Weapon {
	PHYSGUN = 0,
	GRAVGUN = 1,
	TOOLGUN = 2,
	CROWBAR = 3,
	SMG = 4,
	SHOTGUN = 5,
	AR2 = 6,
	CROSSBOW = 7,
}

enum ToolMode {
	WELD = 0,
	ROPE = 1,
	THRUSTER = 2,
	BALLOON = 3,
	AXIS = 4,
	COLOR = 5,
	DUPLICATOR = 6,
	IGNITER = 7,
	REMOVER = 8,
}

const WEAPON_NAMES := {
	Weapon.PHYSGUN: "Physics Gun",
	Weapon.GRAVGUN: "Gravity Gun",
	Weapon.TOOLGUN: "Tool Gun",
	Weapon.CROWBAR: "Crowbar",
	Weapon.SMG: "9mm SMG",
	Weapon.SHOTGUN: "Pump Shotgun",
	Weapon.AR2: "Pulse Rifle (AR2)",
	Weapon.CROSSBOW: "Crossbow",
}

const TOOL_INFO := {
	ToolMode.WELD: {"name": "Weld", "desc": "LMB: Select 1st prop, then 2nd prop/world to weld rigidly"},
	ToolMode.ROPE: {"name": "Rope", "desc": "LMB: Attach a dynamic rope between two points"},
	ToolMode.THRUSTER: {"name": "Thruster", "desc": "LMB: Attach rocket thruster (Hold T to fire!)"},
	ToolMode.BALLOON: {"name": "Balloon", "desc": "LMB: Attach helium balloon that lifts props"},
	ToolMode.AXIS: {"name": "Axis / Wheel", "desc": "LMB: Attach spinning axis joint on prop"},
	ToolMode.COLOR: {"name": "Color", "desc": "LMB: Paint prop with selected color | RMB: Reset"},
	ToolMode.DUPLICATOR: {"name": "Duplicator", "desc": "RMB: Copy prop | LMB: Paste duplicate"},
	ToolMode.IGNITER: {"name": "Igniter", "desc": "LMB: Set prop on fire or ignite barrels"},
	ToolMode.REMOVER: {"name": "Remover", "desc": "LMB: Vaporize prop or attachment"},
}

const PROP_CATALOG := [
	# Construction
	{"id": "wood_crate", "name": "Wooden Crate", "category": "Construction", "color": Color(0.72, 0.52, 0.30), "desc": "Classic HL2 supply crate"},
	{"id": "metal_crate", "name": "Metal Crate", "category": "Construction", "color": Color(0.50, 0.55, 0.60), "desc": "Heavy steel cargo box"},
	{"id": "wood_plank", "name": "Wooden Plank", "category": "Construction", "color": Color(0.76, 0.58, 0.34), "desc": "Long building plank"},
	{"id": "metal_plate", "name": "Metal Plate", "category": "Construction", "color": Color(0.56, 0.60, 0.65), "desc": "Flat steel blast plate"},
	{"id": "concrete_block", "name": "Concrete Block", "category": "Construction", "color": Color(0.65, 0.65, 0.63), "desc": "Heavy Jersey-style barrier"},
	{"id": "ramp_wedge", "name": "Stunt Ramp", "category": "Construction", "color": Color(0.86, 0.48, 0.16), "desc": "Dev-textured launch ramp"},
	# Containers
	{"id": "explosive_barrel", "name": "Explosive Barrel", "category": "Containers", "color": Color(0.85, 0.18, 0.14), "desc": "Flammable! Shoots & explodes"},
	{"id": "blue_barrel", "name": "Blue Barrel", "category": "Containers", "color": Color(0.18, 0.45, 0.82), "desc": "Light plastic drum"},
	{"id": "oil_drum", "name": "Oil Drum", "category": "Containers", "color": Color(0.32, 0.36, 0.38), "desc": "Heavy industrial steel drum"},
	{"id": "traffic_cone", "name": "Traffic Cone", "category": "Containers", "color": Color(0.95, 0.42, 0.08), "desc": "Orange safety cone"},
	# Furniture
	{"id": "sofa", "name": "Classic Couch", "category": "Furniture", "color": Color(0.62, 0.24, 0.22), "desc": "Comfy living room sofa"},
	{"id": "table", "name": "Wooden Table", "category": "Furniture", "color": Color(0.58, 0.40, 0.24), "desc": "4-legged workshop table"},
	{"id": "chair", "name": "Office Chair", "category": "Furniture", "color": Color(0.24, 0.28, 0.34), "desc": "Simple prop chair"},
	{"id": "bathtub", "name": "Bathtub", "category": "Furniture", "color": Color(0.92, 0.94, 0.96), "desc": "Classic GMod thruster-mobile tub"},
	# Fun & Physics
	{"id": "bouncy_ball", "name": "Bouncy Ball", "category": "Fun & Physics", "color": Color(0.22, 0.88, 0.35), "desc": "Super bouncy! Press E to eat (+5 HP)"},
	{"id": "wheel", "name": "Tire / Wheel", "category": "Fun & Physics", "color": Color(0.18, 0.18, 0.20), "desc": "Heavy rubber wheel"},
	{"id": "sawblade", "name": "Sawblade", "category": "Fun & Physics", "color": Color(0.75, 0.78, 0.82), "desc": "Ravenholm circular blade"},
	{"id": "companion_cube", "name": "Weighted Cube", "category": "Fun & Physics", "color": Color(0.78, 0.56, 0.74), "desc": "Aperture storage cube"},
	{"id": "buggy_chassis", "name": "Prop Buggy Frame", "category": "Fun & Physics", "color": Color(0.84, 0.64, 0.16), "desc": "Attach thrusters & wheels!"},
	# Ragdolls
	{"id": "ragdoll_combine", "name": "Metrocop Ragdoll", "category": "Ragdolls", "color": Color(0.28, 0.42, 0.62), "desc": "Articulated physics ragdoll"},
	{"id": "ragdoll_kleiner", "name": "Scientist Ragdoll", "category": "Ragdolls", "color": Color(0.85, 0.85, 0.88), "desc": "Lab coat articulated ragdoll"},
	{"id": "ragdoll_melon", "name": "Rebel Ragdoll", "category": "Ragdolls", "color": Color(0.32, 0.54, 0.30), "desc": "Articulated City 17 ragdoll"},
]

var current_weapon: int = Weapon.PHYSGUN
var current_map: String = "gm_construct"
const MAP_NAMES := {
	"gm_construct": "gm_construct",
	"gm_flatgrass": "gm_flatgrass",
}
var current_tool: int = ToolMode.WELD
var thruster_force: float = 38.0
var balloon_lift: float = 18.0
var tool_color: Color = Color(0.2, 0.65, 1.0)
var mouse_sensitivity: float = 0.0022
var camera_fov: float = 82.0
var potato_graphics: bool = false
var terrible_textures: bool = false
var horrible_water: bool = false
var gravity_scale: float = 1.0
var spawnmenu_hold_mode: bool = false
var godmode: bool = false

var props_container: Node3D = null
var constraints_container: Node3D = null
var spawned_nodes: Array[Node] = []
var constraint_nodes: Array[Node] = []
var undo_stack: Array[Dictionary] = []

var active_thrusters: Array[Node] = []
var thrusters_firing: bool = false


func _ready() -> void:
	_setup_input_map()


func _setup_input_map() -> void:
	_bind_key("move_forward", KEY_W)
	_bind_key("move_backward", KEY_S)
	_bind_key("move_left", KEY_A)
	_bind_key("move_right", KEY_D)
	_bind_key("jump", KEY_SPACE)
	_bind_key("crouch", KEY_CTRL)
	_bind_key("sprint", KEY_SHIFT)
	_bind_key("noclip", KEY_V)
	_bind_key("flashlight", KEY_F)
	_bind_key("use", KEY_E)
	_bind_key("undo", KEY_Z)
	_bind_key("spawn_menu", KEY_Q)
	_bind_key("reload", KEY_R)
	_bind_key("thruster_fire", KEY_T)
	_bind_key("pause", KEY_ESCAPE)
	_bind_key("toggle_hints", KEY_H)
	_bind_key("weapon_1", KEY_1)
	_bind_key("weapon_2", KEY_2)
	_bind_key("weapon_3", KEY_3)
	_bind_key("weapon_4", KEY_4)
	_bind_key("weapon_5", KEY_5)
	_bind_key("weapon_6", KEY_6)
	_bind_key("weapon_7", KEY_7)
	_bind_key("weapon_8", KEY_8)
	_bind_mouse("primary_fire", MOUSE_BUTTON_LEFT)
	_bind_mouse("secondary_fire", MOUSE_BUTTON_RIGHT)


func _bind_key(action: StringName, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and ev.physical_keycode == keycode:
			return
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)


func _bind_mouse(action: StringName, btn: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for ev in InputMap.action_get_events(action):
		if ev is InputEventMouseButton and ev.button_index == btn:
			return
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	InputMap.action_add_event(action, ev)


func notify(text: String, kind: String = "info") -> void:
	notification_pushed.emit(text, kind)


func set_weapon(idx: int) -> void:
	current_weapon = clampi(idx, 0, Weapon.size() - 1)
	weapon_changed.emit(current_weapon)


func set_tool_mode(mode: int) -> void:
	current_tool = clampi(mode, 0, ToolMode.size() - 1)
	tool_changed.emit(current_tool)


func register_prop(node: Node, label: String, add_undo: bool = true) -> void:
	if not is_instance_valid(node):
		return
	spawned_nodes.append(node)
	node.tree_exited.connect(func():
		spawned_nodes.erase(node)
		prop_count_changed.emit(get_prop_count())
	, CONNECT_ONE_SHOT)
	if add_undo:
		push_undo({"type": "spawn", "node": node, "label": label})
	prop_count_changed.emit(get_prop_count())


func register_constraint(node: Node, label: String, extra_nodes: Array[Node] = []) -> void:
	if not is_instance_valid(node):
		return
	constraint_nodes.append(node)
	for ex in extra_nodes:
		if is_instance_valid(ex):
			constraint_nodes.append(ex)
	var nodes_to_remove: Array[Node] = [node]
	nodes_to_remove.append_array(extra_nodes)
	push_undo({"type": "constraint", "nodes": nodes_to_remove, "label": label})


func push_undo(entry: Dictionary) -> void:
	undo_stack.append(entry)
	if undo_stack.size() > 80:
		undo_stack.pop_front()


func undo_last() -> bool:
	while not undo_stack.is_empty():
		var entry: Dictionary = undo_stack.pop_back()
		var kind: String = entry.get("type", "")
		if kind == "spawn":
			var n: Node = entry.get("node")
			if is_instance_valid(n):
				n.queue_free()
				SoundManager.play_ui("ui_undo")
				notify("Undone " + str(entry.get("label", "Prop")), "undo")
				return true
		elif kind == "constraint":
			var any_valid := false
			for n in entry.get("nodes", []):
				if is_instance_valid(n):
					n.queue_free()
					any_valid = true
			if any_valid:
				SoundManager.play_ui("ui_undo")
				notify("Undone " + str(entry.get("label", "Constraint")), "undo")
				return true
		elif kind == "color":
			var n: Node = entry.get("node")
			if is_instance_valid(n) and n.has_method("apply_tint"):
				n.apply_tint(entry.get("prev_color", Color.WHITE))
				SoundManager.play_ui("ui_undo")
				notify("Undone Color", "undo")
				return true
	notify("Nothing to undo", "warn")
	return false


func get_prop_count() -> int:
	var c := 0
	for n in spawned_nodes:
		if is_instance_valid(n):
			c += 1
	return c


func cleanup_all() -> void:
	for n in constraint_nodes.duplicate():
		if is_instance_valid(n):
			n.queue_free()
	constraint_nodes.clear()
	for n in spawned_nodes.duplicate():
		if is_instance_valid(n):
			n.queue_free()
	spawned_nodes.clear()
	undo_stack.clear()
	prop_count_changed.emit(0)
	SoundManager.play_ui("ui_undo")
	notify("Cleaned up everything!", "warn")


func remove_all_constraints() -> void:
	var removed := 0
	for n in constraint_nodes.duplicate():
		if is_instance_valid(n):
			n.queue_free()
			removed += 1
	constraint_nodes.clear()
	SoundManager.play_ui("ui_undo")
	notify("Removed %d constraints" % removed, "info")


func unfreeze_all() -> void:
	var count := 0
	for n in get_tree().get_nodes_in_group("physics_props"):
		if is_instance_valid(n) and n.has_method("set_frozen") and n.get("is_frozen"):
			n.set_frozen(false)
			count += 1
	SoundManager.play_ui("physgun_drop")
	notify("Unfroze %d props" % count, "info")


func set_gravity_scale(scale: float) -> void:
	gravity_scale = clampf(scale, 0.0, 4.0)
	var vp := get_viewport()
	if vp and vp.world_3d:
		PhysicsServer3D.area_set_param(
			vp.world_3d.space,
			PhysicsServer3D.AREA_PARAM_GRAVITY,
			BASE_GRAVITY * gravity_scale
		)
	notify("Gravity set to %.2fx" % gravity_scale, "info")


func set_potato_graphics(enabled: bool) -> void:
	potato_graphics = enabled
	var viewport := get_viewport()
	if viewport:
		viewport.scaling_3d_scale = 0.5 if enabled else 1.0
		viewport.msaa_3d = 0 if enabled else 2
		viewport.screen_space_aa = 0 if enabled else 1

	for world_env in get_tree().get_nodes_in_group("world_environment"):
		if world_env is WorldEnvironment:
			var env: Environment = world_env.environment
			if env:
				env.glow_enabled = not enabled
				env.ssao_enabled = not enabled
				env.ssr_enabled = not enabled

	for node in get_tree().get_nodes_in_group("directional_lights"):
		if node is DirectionalLight3D:
			node.shadow_enabled = not enabled


func set_terrible_textures(enabled: bool) -> void:
	terrible_textures = enabled
	TextureFactory.set_terrible_textures(enabled)


func set_horrible_water(enabled: bool) -> void:
	horrible_water = enabled
	for node in get_tree().get_nodes_in_group("horrible_water"):
		if node is MeshInstance3D:
			var water_mesh := node as MeshInstance3D
			var mat: Material = water_mesh.material_override
			if mat is ShaderMaterial:
				(mat as ShaderMaterial).set_shader_parameter("horrible_mode", enabled)


func reset_session_state() -> void:
	spawned_nodes.clear()
	constraint_nodes.clear()
	undo_stack.clear()
	active_thrusters.clear()
	thrusters_firing = false
	gravity_scale = 1.0
