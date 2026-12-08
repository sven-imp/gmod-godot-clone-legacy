class_name BalloonAttachment
extends PropBase

## Helium balloon prop that floats upward and pops when damaged.

var lift_force: float = 18.0
var rope_node: RopeVisual = null
var _popped: bool = false


func _ready() -> void:
	prop_id = "balloon"
	prop_name = "Balloon"
	max_health = 1.0
	mass = 0.35
	linear_damp = 1.6
	angular_damp = 2.0
	super._ready()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not is_frozen:
		var g := SandboxManager.BASE_GRAVITY * SandboxManager.gravity_scale
		apply_central_force(Vector3.UP * (mass * g + lift_force))


func take_damage(_amount: float, _hit_pos: Vector3 = Vector3.ZERO) -> void:
	pop()


func pop() -> void:
	if _popped:
		return
	_popped = true
	SoundManager.play_3d("balloon_pop", global_position, randf_range(0.9, 1.2), 0.0)
	if is_instance_valid(rope_node):
		rope_node.queue_free()
	queue_free()
