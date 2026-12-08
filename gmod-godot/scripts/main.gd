extends Node3D

## Main entry script: instantiates gm_construct, player, HUD, SpawnMenu, and PauseMenu.

var world: Node3D
var player: GModPlayer
var hud: GModHUD
var spawn_menu: SpawnMenu
var pause_menu: PauseMenu


func _ready() -> void:
	match SandboxManager.current_map:
		"gm_flatgrass":
			world = GmFlatgrass.new()
			world.name = "GmFlatgrass"
		_:
			world = GmConstruct.new()
			world.name = "GmConstruct"
	add_child(world)

	player = GModPlayer.new()
	player.name = "Player"
	player.position = Vector3(0, 0.5, 6.0)
	add_child(player)

	hud = GModHUD.new()
	hud.name = "HUD"
	add_child(hud)
	hud.bind_player(player)

	spawn_menu = SpawnMenu.new()
	spawn_menu.name = "SpawnMenu"
	add_child(spawn_menu)
	spawn_menu.bind_player(player)

	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	pause_menu.bind(player, spawn_menu)
	SandboxManager.set_potato_graphics(SandboxManager.potato_graphics)
	SandboxManager.set_terrible_textures(SandboxManager.terrible_textures)
	SandboxManager.set_horrible_water(SandboxManager.horrible_water)

	SandboxManager.notify("Welcome to gm_construct! Press Q for Spawnmenu.", "info")
