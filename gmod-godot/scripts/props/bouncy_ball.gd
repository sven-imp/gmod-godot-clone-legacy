class_name BouncyBall
extends PropBase

## Classic GMod bouncy ball: super high bounce, boing sound, and press E to eat for +5 HP!

var _boing_cd: float = 0.0


func _ready() -> void:
	super._ready()
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.94
	pm.friction = 0.25
	physics_material_override = pm
	body_entered.connect(_on_ball_bounce)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _boing_cd > 0.0:
		_boing_cd -= delta


func _on_ball_bounce(_body: Node) -> void:
	if _boing_cd <= 0.0 and _last_speed > 2.4:
		_boing_cd = 0.14
		SoundManager.play_3d("boing", global_position, randf_range(0.85, 1.3), -6.0)


func use_interact(player: Node) -> bool:
	if player.has_method("heal"):
		player.heal(5)
		SoundManager.play_ui("ui_spawn", 1.35)
		SandboxManager.notify("Ate Bouncy Ball (+5 HP)", "info")
		queue_free()
		return true
	return false
