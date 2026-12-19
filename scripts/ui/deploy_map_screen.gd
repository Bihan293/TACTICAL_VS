class_name DeployMapScreen
extends CanvasLayer

## Live top-down tactical Deploy & Loadout Map rendered over an orthographic
## Camera3D above the actual GLB map. Players tap green deploy pins straight on
## the map, choose Role / Primary / Sidearm, inspect sectors & allies, and hit
## DEPLOY to insert directly into first-person combat.

var _config: MatchConfig
var _map_def: Dictionary = {}
var _map_camera: Camera3D
var _bot_director: BotDirector
var _on_deploy: Callable
var _on_menu: Callable
var _root: Control
var _overlay: Control
var _role_btn: Button
var _primary_btn: Button
var _sidearm_btn: Button
var _gear_lbl: Label
var _spawn_lbl: Label
var _deploy_btn: Button
var _font: Font
var _is_mid_match: bool = false


func _ready() -> void:
	layer = 5
	_font = ThemeDB.fallback_font
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_PASS
	_overlay.draw.connect(_draw_tactical_overlay)
	_overlay.gui_input.connect(_on_overlay_input)
	_root.add_child(_overlay)

	_build_side_panel()


func _process(_delta: float) -> void:
	if visible and _overlay != null:
		_overlay.queue_redraw()


func setup(
	config: MatchConfig,
	map_camera: Camera3D,
	bot_director: BotDirector,
	on_deploy: Callable,
	on_menu: Callable
) -> void:
	_config = config
	_map_camera = map_camera
	_bot_director = bot_director
	_on_deploy = on_deploy
	_on_menu = on_menu


func open_screen(map_def: Dictionary, mid_match: bool) -> void:
	_map_def = map_def
	_is_mid_match = mid_match
	_deploy_btn.text = "RESUME" if mid_match else "DEPLOY"
	_refresh_loadout()
	visible = true


func _build_side_panel() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -300.0
	panel.offset_right = -14.0
	panel.offset_top = 14.0
	panel.offset_bottom = -14.0
	panel.add_theme_stylebox_override("panel", _style(Color(0.04, 0.05, 0.07, 0.90)))
	_root.add_child(panel)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var hdr: Label = Label.new()
	hdr.text = "TACTICAL LOADOUT"
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.modulate = Color(0.92, 0.76, 0.32)
	box.add_child(hdr)

	_role_btn = _make_btn("", Color(0.14, 0.17, 0.21))
	_role_btn.pressed.connect(func() -> void: _cycle_role())
	box.add_child(_role_btn)

	_primary_btn = _make_btn("", Color(0.14, 0.17, 0.21))
	_primary_btn.pressed.connect(func() -> void: _cycle_primary())
	box.add_child(_primary_btn)

	_sidearm_btn = _make_btn("", Color(0.14, 0.17, 0.21))
	_sidearm_btn.pressed.connect(func() -> void: _cycle_sidearm())
	box.add_child(_sidearm_btn)

	_gear_lbl = Label.new()
	_gear_lbl.add_theme_font_size_override("font_size", 13)
	_gear_lbl.modulate = Color(0.78, 0.82, 0.78)
	box.add_child(_gear_lbl)

	var hint: Label = Label.new()
	hint.text = "TAP GREEN PIN ON MAP TO SELECT DEPLOY ZONE"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(0.58, 0.84, 0.62)
	box.add_child(hint)

	_spawn_lbl = Label.new()
	_spawn_lbl.add_theme_font_size_override("font_size", 15)
	_spawn_lbl.modulate = Color(0.96, 0.96, 0.92)
	box.add_child(_spawn_lbl)

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)

	_deploy_btn = _make_btn("DEPLOY", Color(0.24, 0.54, 0.26))
	_deploy_btn.custom_minimum_size = Vector2(0, 56)
	_deploy_btn.pressed.connect(func() -> void: _call_cb(_on_deploy))
	box.add_child(_deploy_btn)

	var menu_btn: Button = _make_btn("MAIN MENU", Color(0.20, 0.18, 0.18))
	menu_btn.pressed.connect(func() -> void: _call_cb(_on_menu))
	box.add_child(menu_btn)


func _draw_tactical_overlay() -> void:
	if _map_camera == null or _config == null:
		return
	var map_w: float = _overlay.size.x - 310.0
	if _font != null:
		_overlay.draw_string(
			_font,
			Vector2(22, 32),
			"%s  |  %s" % [_config.map_name(), _config.mode_name()],
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			18,
			Color(0.96, 0.92, 0.78, 0.95)
		)

	# Draw tactical sectors A / B / C
	var sectors: Array = _map_def.get("sectors", []) as Array
	for item in sectors:
		var s: Dictionary = item as Dictionary
		var sp: Vector2 = _map_camera.unproject_position(s["pos"] as Vector3)
		if sp.x > map_w:
			continue
		_overlay.draw_arc(sp, 28.0, 0.0, TAU, 24, Color(0.96, 0.72, 0.24, 0.85), 2.5)
		_draw_tag(sp + Vector2(0, -34), str(s["id"]), Color(1.0, 0.84, 0.34))

	# Draw live friendly/enemy intel
	if _bot_director != null:
		var intel: Dictionary = _bot_director.get_all_positions()
		for apos in intel["allies"] as Array:
			var p2: Vector2 = _map_camera.unproject_position(apos as Vector3)
			if p2.x <= map_w:
				_overlay.draw_circle(p2, 6.0, Color(0.22, 0.68, 1.0, 0.95))
		for epos in intel["enemies"] as Array:
			var e2: Vector2 = _map_camera.unproject_position(epos as Vector3)
			if e2.x <= map_w:
				_overlay.draw_circle(e2, 5.5, Color(0.96, 0.26, 0.22, 0.80))

	# Draw clickable green deploy pins
	var deploys: Array = _map_def.get("deploy_points", []) as Array
	for i in range(deploys.size()):
		var d: Dictionary = deploys[i] as Dictionary
		var dp: Vector2 = _map_camera.unproject_position(d["pos"] as Vector3)
		var selected: bool = i == _config.deploy_index
		var col: Color = Color(0.32, 0.95, 0.44) if selected else Color(0.26, 0.68, 0.34)
		var pin_r: float = 14.0 if selected else 11.0
		_overlay.draw_circle(dp, pin_r, Color(col.r, col.g, col.b, 0.38))
		_overlay.draw_arc(dp, pin_r, 0.0, TAU, 20, col, 3.0 if selected else 2.0)
		_draw_tag(dp + Vector2(0, 26), str(d["label"]), col)


func _on_overlay_input(event: InputEvent) -> void:
	var pressed: bool = false
	var pos: Vector2 = Vector2.ZERO
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		pressed = true
		pos = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			pressed = true
			pos = mb.position
	if not pressed or _map_camera == null:
		return
	var deploys: Array = _map_def.get("deploy_points", []) as Array
	for i in range(deploys.size()):
		var d: Dictionary = deploys[i] as Dictionary
		var dp: Vector2 = _map_camera.unproject_position(d["pos"] as Vector3)
		if pos.distance_to(dp) <= 44.0:
			_config.deploy_index = i
			_refresh_loadout()
			_overlay.queue_redraw()
			return


func _draw_tag(center: Vector2, text: String, col: Color) -> void:
	if _font == null:
		return
	var sz: Vector2 = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
	_overlay.draw_string(
		_font, center + Vector2(-sz.x * 0.5, 4), text, HORIZONTAL_ALIGNMENT_CENTER, -1, 12, col
	)


func _cycle_role() -> void:
	var next_role: MatchConfig.RoleId = ((int(_config.role_id) + 1) % 4) as MatchConfig.RoleId
	_config.apply_role_defaults(next_role)
	_refresh_loadout()


func _cycle_primary() -> void:
	_config.primary_weapon_id = &"ak74m" if _config.primary_weapon_id == &"m4a1" else &"m4a1"
	_refresh_loadout()


func _cycle_sidearm() -> void:
	_config.sidearm_weapon_id = &"deagle" if _config.sidearm_weapon_id == &"glock17" else &"glock17"
	_refresh_loadout()


func _refresh_loadout() -> void:
	if _config == null:
		return
	var stats: Dictionary = _config.role_stats()
	_role_btn.text = "ROLE: %s" % str(stats["name"])
	var p_name: String = WeaponCatalog.get_by_id(_config.primary_weapon_id).display_name
	var s_name: String = WeaponCatalog.get_by_id(_config.sidearm_weapon_id).display_name
	_primary_btn.text = "PRIMARY: %s" % p_name
	_sidearm_btn.text = "SIDEARM: %s" % s_name
	_gear_lbl.text = (
		"FRAGS: %d  |  SMOKE: %d  |  MED: %d"
		% [int(stats["frags"]), int(stats["smokes"]), int(stats["bandages"])]
	)
	var deploys: Array = _map_def.get("deploy_points", []) as Array
	if not deploys.is_empty():
		var idx: int = clampi(_config.deploy_index, 0, deploys.size() - 1)
		_spawn_lbl.text = "DEPLOY: %s" % str((deploys[idx] as Dictionary)["label"])


func _make_btn(label: String, bg: Color) -> Button:
	var btn: Button = Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(0, 44)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", _style(bg))
	btn.add_theme_stylebox_override("hover", _style(bg.lightened(0.14)))
	btn.add_theme_stylebox_override("pressed", _style(bg.lightened(0.24)))
	return btn


func _style(col: Color) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = col
	s.border_width_left = 1
	s.border_width_right = 1
	s.border_width_top = 1
	s.border_width_bottom = 1
	s.border_color = Color(0.75, 0.72, 0.62, 0.35)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.corner_radius_top_left = 4
	s.corner_radius_top_right = 4
	s.corner_radius_bottom_left = 4
	s.corner_radius_bottom_right = 4
	return s


func _call_cb(cb: Callable) -> void:
	if cb.is_valid():
		cb.call()
