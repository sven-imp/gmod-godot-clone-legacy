class_name PauseMenu
extends CanvasLayer

## Esc Pause Menu with Sensitivity, FOV, Controls reference, Map Reset, and Quit.

var is_open: bool = false
var _player: GModPlayer = null
var _spawn_menu: SpawnMenu = null
var _root: Control


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_root.visible = false


func bind(player: GModPlayer, spawn_menu: SpawnMenu) -> void:
	_player = player
	_spawn_menu = spawn_menu


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.physical_keycode == KEY_ESCAPE and ke.pressed and not ke.echo:
			if _spawn_menu and _spawn_menu.is_open:
				_spawn_menu.set_open(false)
			else:
				set_open(not is_open)
			get_viewport().set_input_as_handled()


func set_open(state: bool) -> void:
	is_open = state
	_root.visible = state
	get_tree().paused = state
	if _player:
		_player.set_ui_open(state)
	SoundManager.play_ui("ui_click")


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.06, 0.65)
	_root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.13, 0.16, 0.96)
	sb.border_color = Color(0.28, 0.56, 0.85, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "GARRY'S MOD — GODOT EDITION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.32, 0.78, 1.0))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Map: " + SandboxManager.MAP_NAMES.get(SandboxManager.current_map, SandboxManager.current_map)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.7, 0.76, 0.84))
	vbox.add_child(sub)

	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 8)
	vbox.add_child(map_row)
	var map_lbl := Label.new()
	map_lbl.text = "Map:"
	map_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_row.add_child(map_lbl)
	var map_select := OptionButton.new()
	for map_id in SandboxManager.MAP_NAMES:
		map_select.add_item(SandboxManager.MAP_NAMES[map_id], map_select.item_count)
		map_select.set_item_metadata(map_select.item_count - 1, map_id)
	map_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_select.select(0 if SandboxManager.current_map == "gm_construct" else 1)
	map_select.item_selected.connect(func(index: int):
		SandboxManager.current_map = str(map_select.get_item_metadata(index))
		set_open(false)
		SandboxManager.reset_session_state()
		get_tree().reload_current_scene()
	)
	map_row.add_child(map_select)

	var resume_btn := Button.new()
	resume_btn.text = "Resume Game"
	resume_btn.custom_minimum_size = Vector2(0, 40)
	resume_btn.pressed.connect(func(): set_open(false))
	vbox.add_child(resume_btn)

	# Sensitivity
	var sens_lbl := Label.new()
	sens_lbl.text = "Mouse Sensitivity: %.1f" % (SandboxManager.mouse_sensitivity * 1000.0)
	vbox.add_child(sens_lbl)
	var sens_sl := HSlider.new()
	sens_sl.min_value = 0.5
	sens_sl.max_value = 6.0
	sens_sl.step = 0.1
	sens_sl.value = SandboxManager.mouse_sensitivity * 1000.0
	sens_sl.value_changed.connect(func(v: float):
		SandboxManager.mouse_sensitivity = v * 0.001
		sens_lbl.text = "Mouse Sensitivity: %.1f" % v
	)
	vbox.add_child(sens_sl)

	# FOV
	var fov_lbl := Label.new()
	fov_lbl.text = "Field of View: %.0f°" % SandboxManager.camera_fov
	vbox.add_child(fov_lbl)
	var fov_sl := HSlider.new()
	fov_sl.min_value = 65.0
	fov_sl.max_value = 110.0
	fov_sl.step = 1.0
	fov_sl.value = SandboxManager.camera_fov
	fov_sl.value_changed.connect(func(v: float):
		SandboxManager.camera_fov = v
		fov_lbl.text = "Field of View: %.0f°" % v
	)
	vbox.add_child(fov_sl)

	var potato_toggle := CheckButton.new()
	potato_toggle.text = "Potato Mode — Make Graphics Worse"
	potato_toggle.button_pressed = SandboxManager.potato_graphics
	potato_toggle.toggled.connect(func(enabled: bool):
		SandboxManager.set_potato_graphics(enabled)
	)
	vbox.add_child(potato_toggle)

	var terrible_toggle := CheckButton.new()
	terrible_toggle.text = "Terrible Textures — Nearest-Neighbor Filtering"
	terrible_toggle.button_pressed = SandboxManager.terrible_textures
	terrible_toggle.toggled.connect(func(enabled: bool):
		SandboxManager.set_terrible_textures(enabled)
	)
	vbox.add_child(terrible_toggle)

	var water_toggle := CheckButton.new()
	water_toggle.text = "Horrible Water"
	water_toggle.button_pressed = SandboxManager.horrible_water
	water_toggle.toggled.connect(func(enabled: bool):
		SandboxManager.set_horrible_water(enabled)
	)
	vbox.add_child(water_toggle)

	var controls := Label.new()
	controls.text = (
		"Controls:\n"
		+ "WASD: Move | Shift: Sprint | Ctrl: Crouch | Space: Jump\n"
		+ "V: Noclip | F: Flashlight | Q: Spawnmenu | Z: Undo\n"
		+ "1: Physgun (LMB Grab, RMB Freeze, E+Mouse Rotate, Wheel Dist)\n"
		+ "2: Gravity Gun (RMB Pull, LMB Punt) | 3: Tool Gun | T: Thrusters\n"
		+ "4: Crowbar | 5: 9mm SMG | 6: Pump Shotgun | 7: AR2 | 8: Crossbow\n"
		+ "E: Use / Carry / Eat Bouncy Ball"
	)
	controls.add_theme_font_size_override("font_size", 12)
	controls.add_theme_color_override("font_color", Color(0.82, 0.86, 0.92))
	vbox.add_child(controls)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)

	var reset_btn := Button.new()
	reset_btn.text = "Restart " + SandboxManager.MAP_NAMES.get(SandboxManager.current_map, SandboxManager.current_map)
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.custom_minimum_size = Vector2(0, 38)
	reset_btn.pressed.connect(func():
		set_open(false)
		SandboxManager.reset_session_state()
		get_tree().reload_current_scene()
	)
	row.add_child(reset_btn)

	var quit_btn := Button.new()
	quit_btn.text = "Quit"
	quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit_btn.custom_minimum_size = Vector2(0, 38)
	quit_btn.pressed.connect(func(): get_tree().quit())
	row.add_child(quit_btn)
