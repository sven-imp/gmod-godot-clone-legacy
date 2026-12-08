class_name GModHUD
extends CanvasLayer

## Classic Garry's Mod HUD: HL2-style Health/Suit, Weapon Strip, Tool info, Crosshair, & Toast Notifications.

var _hp_label: Label
var _armor_label: Label
var _noclip_badge: Label
var _weapon_label: Label
var _sub_label: Label
var _prop_count_label: Label
var _target_label: Label
var _crosshair_dot: ColorRect
var _weapon_strip: HBoxContainer
var _strip_timer: float = 2.5
var _notif_box: VBoxContainer
var _hints_panel: PanelContainer
var _weapon_cards: Array[PanelContainer] = []
var _underwater_fx: ColorRect


func _ready() -> void:
	layer = 5
	_build_hud()
	SandboxManager.notification_pushed.connect(_on_notification)
	SandboxManager.prop_count_changed.connect(_on_prop_count)
	SandboxManager.weapon_changed.connect(_on_weapon_changed)
	SandboxManager.tool_changed.connect(_on_tool_changed)
	_refresh_weapon_info()


func bind_player(player: GModPlayer) -> void:
	player.health_changed.connect(func(hp: int, ar: int):
		_hp_label.text = str(hp)
		_armor_label.text = str(ar)
	)
	player.noclip_changed.connect(func(enabled: bool):
		_noclip_badge.visible = enabled
	)
	player.target_info_changed.connect(func(txt: String):
		_target_label.text = txt
		_target_label.visible = not txt.is_empty()
		_crosshair_dot.color = Color(0.3, 0.85, 1.0) if not txt.is_empty() else Color(1, 1, 1, 0.85)
	)
	player.underwater_changed.connect(func(is_under: bool):
		if _underwater_fx:
			_underwater_fx.visible = is_under
	)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if Input.is_action_just_pressed("toggle_hints"):
			_hints_panel.visible = not _hints_panel.visible


func _process(delta: float) -> void:
	if _strip_timer > 0.0:
		_strip_timer -= delta
		_weapon_strip.modulate.a = clampf(_strip_timer * 1.5, 0.0, 1.0)
		if _strip_timer <= 0.0:
			_weapon_strip.visible = false


func _make_box_style(bg: Color = Color(0.08, 0.09, 0.11, 0.72), radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _build_hud() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_underwater_fx = ColorRect.new()
	_underwater_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_underwater_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var uw_mat := ShaderMaterial.new()
	uw_mat.shader = load("res://shaders/underwater_overlay.gdshader")
	_underwater_fx.material = uw_mat
	_underwater_fx.visible = false
	root.add_child(_underwater_fx)

	# Crosshair center
	var ch := Control.new()
	ch.set_anchors_preset(Control.PRESET_CENTER)
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ch)

	_crosshair_dot = ColorRect.new()
	_crosshair_dot.size = Vector2(4, 4)
	_crosshair_dot.position = Vector2(-2, -2)
	_crosshair_dot.color = Color(1, 1, 1, 0.85)
	_crosshair_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ch.add_child(_crosshair_dot)

	for offset in [Vector2(-11, -1), Vector2(5, -1)]:
		var tick := ColorRect.new()
		tick.size = Vector2(6, 2)
		tick.position = offset
		tick.color = Color(1, 1, 1, 0.6)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ch.add_child(tick)
	for offset in [Vector2(-1, -11), Vector2(-1, 5)]:
		var tick := ColorRect.new()
		tick.size = Vector2(2, 6)
		tick.position = offset
		tick.color = Color(1, 1, 1, 0.6)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ch.add_child(tick)

	_target_label = Label.new()
	_target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_label.position = Vector2(-220, 22)
	_target_label.custom_minimum_size = Vector2(440, 24)
	_target_label.add_theme_font_size_override("font_size", 14)
	_target_label.add_theme_color_override("font_color", Color(0.85, 0.94, 1.0))
	_target_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_target_label.add_theme_constant_override("shadow_offset_x", 1)
	_target_label.add_theme_constant_override("shadow_offset_y", 1)
	_target_label.visible = false
	ch.add_child(_target_label)

	# Bottom-Left: HL2/GMod Health & Suit
	var bl := PanelContainer.new()
	bl.add_theme_stylebox_override("panel", _make_box_style())
	bl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl.position = Vector2(24, -92)
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bl)

	var bl_row := HBoxContainer.new()
	bl_row.add_theme_constant_override("separation", 24)
	bl.add_child(bl_row)

	var hp_box := HBoxContainer.new()
	hp_box.add_theme_constant_override("separation", 8)
	bl_row.add_child(hp_box)
	var hp_title := Label.new()
	hp_title.text = "HEALTH"
	hp_title.add_theme_font_size_override("font_size", 12)
	hp_title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.22))
	hp_box.add_child(hp_title)
	_hp_label = Label.new()
	_hp_label.text = "100"
	_hp_label.add_theme_font_size_override("font_size", 30)
	_hp_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30))
	hp_box.add_child(_hp_label)

	var ar_box := HBoxContainer.new()
	ar_box.add_theme_constant_override("separation", 8)
	bl_row.add_child(ar_box)
	var ar_title := Label.new()
	ar_title.text = "SUIT"
	ar_title.add_theme_font_size_override("font_size", 12)
	ar_title.add_theme_color_override("font_color", Color(0.5, 0.82, 1.0))
	ar_box.add_child(ar_title)
	_armor_label = Label.new()
	_armor_label.text = "50"
	_armor_label.add_theme_font_size_override("font_size", 30)
	_armor_label.add_theme_color_override("font_color", Color(0.65, 0.90, 1.0))
	ar_box.add_child(_armor_label)

	_noclip_badge = Label.new()
	_noclip_badge.text = "NOCLIP"
	_noclip_badge.add_theme_font_size_override("font_size", 14)
	_noclip_badge.add_theme_color_override("font_color", Color(0.35, 0.95, 0.55))
	_noclip_badge.visible = false
	bl_row.add_child(_noclip_badge)

	# Bottom-Right: Weapon / Toolgun status
	var br := PanelContainer.new()
	br.add_theme_stylebox_override("panel", _make_box_style())
	br.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	br.grow_vertical = Control.GROW_DIRECTION_BEGIN
	br.offset_right = -24
	br.offset_bottom = -24
	br.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(br)

	var br_col := VBoxContainer.new()
	br_col.add_theme_constant_override("separation", 3)
	br.add_child(br_col)

	_weapon_label = Label.new()
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon_label.add_theme_font_size_override("font_size", 20)
	_weapon_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	br_col.add_child(_weapon_label)

	_sub_label = Label.new()
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sub_label.add_theme_font_size_override("font_size", 13)
	_sub_label.add_theme_color_override("font_color", Color(0.68, 0.84, 1.0))
	br_col.add_child(_sub_label)

	_prop_count_label = Label.new()
	_prop_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_prop_count_label.text = "Props: 0"
	_prop_count_label.add_theme_font_size_override("font_size", 12)
	_prop_count_label.add_theme_color_override("font_color", Color(0.7, 0.74, 0.78))
	br_col.add_child(_prop_count_label)

	# Top-Left: Weapon Switcher Strip
	_weapon_strip = HBoxContainer.new()
	_weapon_strip.position = Vector2(24, 20)
	_weapon_strip.add_theme_constant_override("separation", 8)
	_weapon_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_weapon_strip)

	for i in SandboxManager.Weapon.size():
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_box_style(Color(0.08, 0.1, 0.14, 0.78), 5))
		var lbl := Label.new()
		lbl.text = "%d. %s" % [i + 1, SandboxManager.WEAPON_NAMES[i]]
		lbl.add_theme_font_size_override("font_size", 13)
		card.add_child(lbl)
		_weapon_strip.add_child(card)
		_weapon_cards.append(card)

	# Top-Right: Notification Toasts
	_notif_box = VBoxContainer.new()
	_notif_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_notif_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_notif_box.offset_right = -24
	_notif_box.offset_top = 20
	_notif_box.add_theme_constant_override("separation", 6)
	_notif_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_notif_box)

	# Bottom-Center: Controls quick hint strip
	_hints_panel = PanelContainer.new()
	_hints_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.07, 0.09, 0.58), 5))
	_hints_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hints_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hints_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hints_panel.offset_bottom = -18
	_hints_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hints_panel)

	var hint_lbl := Label.new()
	hint_lbl.text = "[Q] Spawnmenu  |  [1-8] Weapons  |  [V] Noclip  |  [F] Flashlight  |  [Z] Undo  |  [T] Thrusters  |  [H] Hide"
	hint_lbl.add_theme_font_size_override("font_size", 12)
	hint_lbl.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
	_hints_panel.add_child(hint_lbl)


func _on_weapon_changed(_idx: int) -> void:
	_refresh_weapon_info()
	_weapon_strip.visible = true
	_weapon_strip.modulate.a = 1.0
	_strip_timer = 2.6


func _on_tool_changed(_mode: int) -> void:
	_refresh_weapon_info()


func _refresh_weapon_info() -> void:
	var w := SandboxManager.current_weapon
	_weapon_label.text = SandboxManager.WEAPON_NAMES.get(w, "Weapon")
	match w:
		SandboxManager.Weapon.PHYSGUN:
			_sub_label.text = "LMB: Grab | RMB: Freeze | E+Mouse: Rotate | Wheel: Dist"
		SandboxManager.Weapon.GRAVGUN:
			_sub_label.text = "RMB: Pull & Hold | LMB: Punt!"
		SandboxManager.Weapon.TOOLGUN:
			var info: Dictionary = SandboxManager.TOOL_INFO.get(SandboxManager.current_tool, {})
			_weapon_label.text = "Tool Gun: " + str(info.get("name", ""))
			_sub_label.text = str(info.get("desc", ""))
		SandboxManager.Weapon.CROWBAR:
			_sub_label.text = "LMB: Swing & Smash"
		SandboxManager.Weapon.SMG:
			_sub_label.text = "LMB: Full-Auto Fire"
		SandboxManager.Weapon.SHOTGUN:
			_sub_label.text = "LMB: Fire 8-pellet spread"
		SandboxManager.Weapon.AR2:
			_sub_label.text = "Hold LMB: Full-Auto Pulse Fire"
		SandboxManager.Weapon.CROSSBOW:
			_sub_label.text = "LMB: Fire a high-damage bolt"

	for i in _weapon_cards.size():
		var sb := _make_box_style(
			Color(0.14, 0.42, 0.72, 0.92) if i == w else Color(0.08, 0.10, 0.14, 0.72),
			5
		)
		_weapon_cards[i].add_theme_stylebox_override("panel", sb)


func _on_prop_count(count: int) -> void:
	_prop_count_label.text = "Props: %d" % count


func _on_notification(text: String, kind: String) -> void:
	var toast := PanelContainer.new()
	var accent := Color(0.24, 0.70, 1.0)
	if kind == "undo":
		accent = Color(0.95, 0.72, 0.22)
	elif kind == "warn":
		accent = Color(0.95, 0.34, 0.28)
	elif kind == "spawn":
		accent = Color(0.32, 0.88, 0.48)

	var sb := _make_box_style(Color(0.09, 0.10, 0.13, 0.86), 5)
	sb.border_width_left = 4
	sb.border_color = accent
	toast.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	toast.add_child(lbl)

	_notif_box.add_child(toast)
	while _notif_box.get_child_count() > 6:
		var oldest := _notif_box.get_child(0)
		_notif_box.remove_child(oldest)
		oldest.queue_free()

	var tw := toast.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(toast, "modulate:a", 0.0, 0.45)
	tw.tween_callback(toast.queue_free)
