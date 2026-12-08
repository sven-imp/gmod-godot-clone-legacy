class_name SpawnMenu
extends CanvasLayer

## Garry's Mod Q Spawnmenu: Prop/Ragdoll spawner, Utilities, and Toolgun side panel.

signal open_state_changed(is_open: bool)

var is_open: bool = false
var _player: GModPlayer = null
var _root: Control
var _active_category: String = "All"
var _search_query: String = ""

var _grid: GridContainer
var _scroll_grid: ScrollContainer
var _utilities_box: VBoxContainer
var _tab_buttons: Dictionary = {}
var _tool_buttons: Dictionary = {}
var _tool_desc_label: Label
var _thruster_val_lbl: Label
var _balloon_val_lbl: Label
var _noclip_chk: CheckBox
var _god_chk: CheckBox


func _ready() -> void:
	layer = 10
	_build_ui()
	_root.visible = false
	SandboxManager.tool_changed.connect(func(_m): _refresh_tool_buttons())


func bind_player(player: GModPlayer) -> void:
	_player = player
	_player.noclip_changed.connect(func(enabled: bool):
		if _noclip_chk:
			_noclip_chk.button_pressed = enabled
	)


func set_open(state: bool) -> void:
	if is_open == state:
		return
	is_open = state
	_root.visible = state
	if _player:
		_player.set_ui_open(state)
	open_state_changed.emit(state)
	SoundManager.play_ui("ui_click", 1.1 if state else 0.9, -6.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.physical_keycode == KEY_Q and not ke.echo:
			if SandboxManager.spawnmenu_hold_mode:
				set_open(ke.pressed)
			elif ke.pressed:
				set_open(not is_open)
			get_viewport().set_input_as_handled()


func _panel_style(bg: Color, border: Color = Color(0.25, 0.30, 0.38, 0.8), radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	# Subtle dim backdrop
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.35)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 46)
	_root.add_child(margin)

	var main_split := HBoxContainer.new()
	main_split.add_theme_constant_override("separation", 16)
	margin.add_child(main_split)

	# --- LEFT PANEL (Props / Entities / Utilities) ---
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 2.0
	left_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.11, 0.13, 0.16, 0.94)))
	main_split.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 10)
	left_panel.add_child(left_vbox)

	# Top header + Search
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 12)
	left_vbox.add_child(header_row)

	var title := Label.new()
	title.text = "GMOD SPAWNMENU"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.32, 0.78, 1.0))
	header_row.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(spacer)

	var search := LineEdit.new()
	search.placeholder_text = "Search props..."
	search.custom_minimum_size = Vector2(240, 32)
	search.text_changed.connect(func(txt: String):
		_search_query = txt.strip_edges().to_lower()
		_populate_prop_grid()
	)
	header_row.add_child(search)

	# Category tabs
	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 6)
	left_vbox.add_child(tab_bar)

	var categories := ["All", "Construction", "Containers", "Furniture", "Fun & Physics", "Ragdolls", "Utilities"]
	for cat in categories:
		var btn := Button.new()
		btn.text = cat
		btn.custom_minimum_size = Vector2(0, 34)
		btn.pressed.connect(func(): _select_category(cat))
		tab_bar.add_child(btn)
		_tab_buttons[cat] = btn

	# Scrollable Prop Grid
	_scroll_grid = ScrollContainer.new()
	_scroll_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vbox.add_child(_scroll_grid)

	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_grid.add_child(_grid)

	# Utilities panel (hidden unless Utilities tab selected)
	_utilities_box = VBoxContainer.new()
	_utilities_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_utilities_box.add_theme_constant_override("separation", 14)
	_utilities_box.visible = false
	left_vbox.add_child(_utilities_box)
	_build_utilities_tab()

	# --- RIGHT PANEL (Toolgun Modes & Settings) ---
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 0.95
	right_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.11, 0.13, 0.16, 0.94)))
	main_split.add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 10)
	right_panel.add_child(right_vbox)

	var t_title := Label.new()
	t_title.text = "TOOL GUN"
	t_title.add_theme_font_size_override("font_size", 18)
	t_title.add_theme_color_override("font_color", Color(0.32, 0.78, 1.0))
	right_vbox.add_child(t_title)

	var tool_scroll := ScrollContainer.new()
	tool_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_child(tool_scroll)

	var tool_list := VBoxContainer.new()
	tool_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tool_list.add_theme_constant_override("separation", 5)
	tool_scroll.add_child(tool_list)

	for mode in SandboxManager.ToolMode.size():
		var info: Dictionary = SandboxManager.TOOL_INFO[mode]
		var btn := Button.new()
		btn.text = "  " + str(info["name"])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 34)
		btn.pressed.connect(func():
			SandboxManager.set_tool_mode(mode)
			SandboxManager.set_weapon(SandboxManager.Weapon.TOOLGUN)
			SoundManager.play_ui("ui_click", 1.1)
		)
		tool_list.add_child(btn)
		_tool_buttons[mode] = btn

	# Contextual settings box
	var settings_panel := PanelContainer.new()
	settings_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.09, 0.12, 0.95), Color(0.22, 0.26, 0.34), 6))
	right_vbox.add_child(settings_panel)

	var svbox := VBoxContainer.new()
	svbox.add_theme_constant_override("separation", 8)
	settings_panel.add_child(svbox)

	_tool_desc_label = Label.new()
	_tool_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tool_desc_label.add_theme_font_size_override("font_size", 12)
	_tool_desc_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
	svbox.add_child(_tool_desc_label)

	# Thruster Force slider
	_thruster_val_lbl = Label.new()
	_thruster_val_lbl.text = "Thruster Force: %.0f" % SandboxManager.thruster_force
	_thruster_val_lbl.add_theme_font_size_override("font_size", 12)
	svbox.add_child(_thruster_val_lbl)

	var th_slider := HSlider.new()
	th_slider.min_value = 12.0
	th_slider.max_value = 110.0
	th_slider.step = 2.0
	th_slider.value = SandboxManager.thruster_force
	th_slider.value_changed.connect(func(v: float):
		SandboxManager.thruster_force = v
		_thruster_val_lbl.text = "Thruster Force: %.0f" % v
	)
	svbox.add_child(th_slider)

	# Balloon Lift slider
	_balloon_val_lbl = Label.new()
	_balloon_val_lbl.text = "Balloon Lift: %.0f" % SandboxManager.balloon_lift
	_balloon_val_lbl.add_theme_font_size_override("font_size", 12)
	svbox.add_child(_balloon_val_lbl)

	var bl_slider := HSlider.new()
	bl_slider.min_value = 6.0
	bl_slider.max_value = 48.0
	bl_slider.step = 1.0
	bl_slider.value = SandboxManager.balloon_lift
	bl_slider.value_changed.connect(func(v: float):
		SandboxManager.balloon_lift = v
		_balloon_val_lbl.text = "Balloon Lift: %.0f" % v
	)
	svbox.add_child(bl_slider)

	# Color Swatches
	var col_lbl := Label.new()
	col_lbl.text = "Paint / Balloon Color:"
	col_lbl.add_theme_font_size_override("font_size", 12)
	svbox.add_child(col_lbl)

	var swatches := HBoxContainer.new()
	swatches.add_theme_constant_override("separation", 6)
	svbox.add_child(swatches)
	var palette := [
		Color(0.92, 0.22, 0.20),
		Color(0.95, 0.54, 0.12),
		Color(0.96, 0.84, 0.20),
		Color(0.24, 0.82, 0.36),
		Color(0.20, 0.80, 0.96),
		Color(0.24, 0.44, 0.95),
		Color(0.68, 0.32, 0.92),
		Color(0.96, 0.42, 0.72),
		Color(0.96, 0.96, 0.98),
		Color(0.18, 0.18, 0.20),
	]
	for c in palette:
		var sw := Button.new()
		sw.custom_minimum_size = Vector2(24, 24)
		var sw_sb := StyleBoxFlat.new()
		sw_sb.bg_color = c
		sw_sb.set_corner_radius_all(4)
		sw.add_theme_stylebox_override("normal", sw_sb)
		sw.add_theme_stylebox_override("hover", sw_sb)
		sw.pressed.connect(func():
			SandboxManager.tool_color = c
			SoundManager.play_ui("ui_click", 1.25)
			SandboxManager.notify("Selected color", "info")
		)
		swatches.add_child(sw)

	_select_category("All")
	_refresh_tool_buttons()


func _build_utilities_tab() -> void:
	var sec1 := Label.new()
	sec1.text = "Sandbox Cleanup"
	sec1.add_theme_font_size_override("font_size", 16)
	sec1.add_theme_color_override("font_color", Color(0.9, 0.94, 1.0))
	_utilities_box.add_child(sec1)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	_utilities_box.add_child(row1)

	var btn_clean := Button.new()
	btn_clean.text = "Cleanup Everything"
	btn_clean.custom_minimum_size = Vector2(170, 38)
	btn_clean.pressed.connect(SandboxManager.cleanup_all)
	row1.add_child(btn_clean)

	var btn_unfreeze := Button.new()
	btn_unfreeze.text = "Unfreeze All Props"
	btn_unfreeze.custom_minimum_size = Vector2(160, 38)
	btn_unfreeze.pressed.connect(SandboxManager.unfreeze_all)
	row1.add_child(btn_unfreeze)

	var btn_cons := Button.new()
	btn_cons.text = "Remove All Constraints"
	btn_cons.custom_minimum_size = Vector2(180, 38)
	btn_cons.pressed.connect(SandboxManager.remove_all_constraints)
	row1.add_child(btn_cons)

	var btn_undo := Button.new()
	btn_undo.text = "Undo Last (Z)"
	btn_undo.custom_minimum_size = Vector2(140, 38)
	btn_undo.pressed.connect(SandboxManager.undo_last)
	row1.add_child(btn_undo)

	var sec2 := Label.new()
	sec2.text = "World Gravity Presets"
	sec2.add_theme_font_size_override("font_size", 16)
	sec2.add_theme_color_override("font_color", Color(0.9, 0.94, 1.0))
	_utilities_box.add_child(sec2)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	_utilities_box.add_child(row2)

	for preset in [
		["Zero-G (0.0x)", 0.0],
		["Moon (0.16x)", 0.16],
		["Low (0.5x)", 0.5],
		["Normal (1.0x)", 1.0],
		["Heavy (2.0x)", 2.0],
	]:
		var b := Button.new()
		b.text = preset[0]
		b.custom_minimum_size = Vector2(125, 36)
		var gval: float = preset[1]
		b.pressed.connect(func():
			SandboxManager.set_gravity_scale(gval)
			SoundManager.play_ui("ui_click")
		)
		row2.add_child(b)

	var sec3 := Label.new()
	sec3.text = "Player & Menu Options"
	sec3.add_theme_font_size_override("font_size", 16)
	sec3.add_theme_color_override("font_color", Color(0.9, 0.94, 1.0))
	_utilities_box.add_child(sec3)

	_noclip_chk = CheckBox.new()
	_noclip_chk.text = "Noclip (V)"
	_noclip_chk.toggled.connect(func(on: bool):
		if _player and _player.is_noclip != on:
			_player.toggle_noclip()
	)
	_utilities_box.add_child(_noclip_chk)

	_god_chk = CheckBox.new()
	_god_chk.text = "Godmode (No Explosion Damage)"
	_god_chk.button_pressed = SandboxManager.godmode
	_god_chk.toggled.connect(func(on: bool):
		SandboxManager.godmode = on
	)
	_utilities_box.add_child(_god_chk)

	var hold_chk := CheckBox.new()
	hold_chk.text = "Hold Q to Keep Spawnmenu Open (Unchecked = Toggle)"
	hold_chk.button_pressed = SandboxManager.spawnmenu_hold_mode
	hold_chk.toggled.connect(func(on: bool):
		SandboxManager.spawnmenu_hold_mode = on
	)
	_utilities_box.add_child(hold_chk)


func _select_category(cat: String) -> void:
	_active_category = cat
	for k in _tab_buttons:
		var btn: Button = _tab_buttons[k]
		btn.modulate = Color(0.55, 0.85, 1.0) if k == cat else Color.WHITE

	var is_util := (cat == "Utilities")
	_scroll_grid.visible = not is_util
	_utilities_box.visible = is_util
	if not is_util:
		_populate_prop_grid()


func _populate_prop_grid() -> void:
	for ch in _grid.get_children():
		ch.queue_free()

	for item in SandboxManager.PROP_CATALOG:
		var cat: String = item["category"]
		var pname: String = item["name"]
		if _active_category != "All" and cat != _active_category:
			continue
		if not _search_query.is_empty() and not pname.to_lower().contains(_search_query):
			continue

		var card := Button.new()
		card.custom_minimum_size = Vector2(142, 106)
		card.tooltip_text = item["desc"]
		var card_sb := _panel_style(Color(0.16, 0.19, 0.24, 0.96), Color(0.28, 0.34, 0.42), 6)
		card.add_theme_stylebox_override("normal", card_sb)
		var hover_sb := _panel_style(Color(0.22, 0.30, 0.42, 0.98), Color(0.35, 0.75, 1.0), 6)
		card.add_theme_stylebox_override("hover", hover_sb)

		var vbox := VBoxContainer.new()
		vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		vbox.offset_left = 8
		vbox.offset_right = -8
		vbox.offset_top = 8
		vbox.offset_bottom = -8
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_theme_constant_override("separation", 4)
		card.add_child(vbox)

		var preview := ColorRect.new()
		preview.custom_minimum_size = Vector2(0, 46)
		preview.color = item["color"]
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(preview)

		var cat_lbl := Label.new()
		cat_lbl.text = cat.to_upper()
		cat_lbl.add_theme_font_size_override("font_size", 9)
		cat_lbl.add_theme_color_override("font_color", Color(0.65, 0.72, 0.80))
		cat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cat_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(cat_lbl)

		var name_lbl := Label.new()
		name_lbl.text = pname
		name_lbl.add_theme_font_size_override("font_size", 12)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(name_lbl)

		var pid: String = item["id"]
		card.pressed.connect(func():
			SandboxManager.spawn_requested.emit(pid)
		)
		_grid.add_child(card)


func _refresh_tool_buttons() -> void:
	for mode in _tool_buttons:
		var btn: Button = _tool_buttons[mode]
		if mode == SandboxManager.current_tool:
			btn.modulate = Color(0.45, 0.85, 1.0)
		else:
			btn.modulate = Color.WHITE
	var info: Dictionary = SandboxManager.TOOL_INFO.get(SandboxManager.current_tool, {})
	if _tool_desc_label:
		_tool_desc_label.text = str(info.get("desc", ""))
