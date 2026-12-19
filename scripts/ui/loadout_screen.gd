class_name LoadoutScreen
extends Control

## Fullscreen mobile-friendly Loadout screen with a dedicated 3D SubViewport
## weapon preview (studio 3-point lighting, gentle auto-rotate, touch/mouse
## drag inspection), weapon stat bars, Role/Primary/Sidearm/Gear selection.

signal loadout_confirmed
signal deploy_requested

var _config: MatchConfig
var _viewport_container: SubViewportContainer
var _viewport: SubViewport
var _pivot: Node3D
var _preview_root: Node3D
var _preview_cam: Camera3D
var _role_desc: Label
var _weapon_title: Label
var _stat_bars: Dictionary = {}
var _buttons: Dictionary = {}
var _preview_weapon_id: StringName = &"m4a1"
var _dragging: bool = false
var _auto_rot_pause: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func _process(delta: float) -> void:
	if not visible or _pivot == null:
		return
	if _auto_rot_pause > 0.0:
		_auto_rot_pause = maxf(0.0, _auto_rot_pause - delta)
	elif not _dragging:
		_pivot.rotate_y(delta * 0.42)


func open(config: MatchConfig) -> void:
	_config = config
	visible = true
	_preview_weapon_id = _config.primary_weapon_id
	_refresh_ui()
	_load_preview_model(_preview_weapon_id)


func close() -> void:
	visible = false
	_dragging = false


func get_preview_weapon_id() -> StringName:
	return _preview_weapon_id


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.06, 0.08, 0.96)
	add_child(bg)

	var root_m: MarginContainer = MarginContainer.new()
	root_m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_m.add_theme_constant_override("margin_left", 20)
	root_m.add_theme_constant_override("margin_right", 20)
	root_m.add_theme_constant_override("margin_top", 14)
	root_m.add_theme_constant_override("margin_bottom", 14)
	add_child(root_m)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	root_m.add_child(vbox)

	# Header
	var header: HBoxContainer = HBoxContainer.new()
	var title: Label = Label.new()
	title.text = "LOADOUT  //  ARMORY 3D"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.95, 0.96, 0.90))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var hint: Label = Label.new()
	hint.text = "DRAG 3D MODEL TO ROTATE"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.76, 0.72, 0.56))
	header.add_child(hint)
	vbox.add_child(header)

	# Middle split: left options | center 3D preview + stats | right gear
	var mid: HBoxContainer = HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 14)
	vbox.add_child(mid)

	mid.add_child(_build_left_column())
	mid.add_child(_build_center_preview())
	mid.add_child(_build_right_column())

	# Bottom bar
	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	var back_btn: Button = _make_btn("BACK TO MAP", 200, 50, false)
	back_btn.pressed.connect(_on_back_pressed)
	foot.add_child(back_btn)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)
	var deploy_btn: Button = _make_btn("DEPLOY NOW", 230, 50, true)
	deploy_btn.pressed.connect(_on_deploy_pressed)
	foot.add_child(deploy_btn)
	vbox.add_child(foot)


func _build_left_column() -> VBoxContainer:
	var col: VBoxContainer = VBoxContainer.new()
	col.custom_minimum_size = Vector2(220, 0)
	col.add_theme_constant_override("separation", 8)
	col.add_child(_make_section("ROLE / CLASS"))

	var roles: Array[Dictionary] = [
		{"id": MatchConfig.RoleId.ASSAULT, "label": "ASSAULT"},
		{"id": MatchConfig.RoleId.SNIPER, "label": "SNIPER"},
		{"id": MatchConfig.RoleId.SUPPORT, "label": "SUPPORT"},
		{"id": MatchConfig.RoleId.MEDIC, "label": "MEDIC"},
	]
	for r in roles:
		var rid: MatchConfig.RoleId = r["id"] as MatchConfig.RoleId
		var btn: Button = _make_btn(str(r["label"]), 210, 44, false)
		btn.pressed.connect(_on_role_selected.bind(rid))
		col.add_child(btn)
		_buttons["role_%d" % int(rid)] = btn

	_role_desc = Label.new()
	_role_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_role_desc.custom_minimum_size = Vector2(210, 60)
	_role_desc.add_theme_font_size_override("font_size", 13)
	_role_desc.add_theme_color_override("font_color", Color(0.84, 0.86, 0.80))
	col.add_child(_role_desc)
	return col


func _build_center_preview() -> VBoxContainer:
	var col: VBoxContainer = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)

	var frame: PanelContainer = PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.11, 0.14, 1.0)
	sb.border_color = Color(0.32, 0.36, 0.30, 0.85)
	sb.set_border_width_all(2)
	frame.add_theme_stylebox_override("panel", sb)
	col.add_child(frame)

	_viewport_container = SubViewportContainer.new()
	_viewport_container.stretch = true
	_viewport_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_viewport_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_viewport_container.gui_input.connect(_on_preview_input)
	frame.add_child(_viewport_container)

	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.size = Vector2i(520, 320)
	_viewport_container.add_child(_viewport)

	_build_studio_scene()

	_weapon_title = Label.new()
	_weapon_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weapon_title.add_theme_font_size_override("font_size", 19)
	_weapon_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42))
	col.add_child(_weapon_title)

	var stats_box: VBoxContainer = VBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 4)
	for key in ["DAMAGE", "FIRE RATE", "PENETRATION", "CONTROL"]:
		var row: HBoxContainer = HBoxContainer.new()
		var lbl: Label = Label.new()
		lbl.text = key
		lbl.custom_minimum_size = Vector2(108, 0)
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(0.80, 0.82, 0.78))
		row.add_child(lbl)
		var bar: ProgressBar = ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(0, 12)
		bar.max_value = 100.0
		bar.show_percentage = false
		row.add_child(bar)
		stats_box.add_child(row)
		_stat_bars[key] = bar
	col.add_child(stats_box)
	return col


func _build_right_column() -> VBoxContainer:
	var col: VBoxContainer = VBoxContainer.new()
	col.custom_minimum_size = Vector2(230, 0)
	col.add_theme_constant_override("separation", 6)

	col.add_child(_make_section("PRIMARY"))
	var primaries: Array[Dictionary] = [
		{"id": &"m4a1", "label": "M4A1  (HOLO)"},
		{"id": &"ak74m", "label": "AK-74M  (7.62)"},
	]
	for p in primaries:
		var wid: StringName = p["id"] as StringName
		var btn: Button = _make_btn(str(p["label"]), 220, 42, false)
		btn.pressed.connect(_on_primary_selected.bind(wid))
		col.add_child(btn)
		_buttons["prim_%s" % str(wid)] = btn

	col.add_child(_make_section("SIDEARM"))
	var sidearms: Array[Dictionary] = [
		{"id": &"glock17", "label": "GLOCK 17"},
		{"id": &"deagle", "label": "DEAGLE .45"},
	]
	for s in sidearms:
		var sid: StringName = s["id"] as StringName
		var btn_s: Button = _make_btn(str(s["label"]), 220, 42, false)
		btn_s.pressed.connect(_on_sidearm_selected.bind(sid))
		col.add_child(btn_s)
		_buttons["side_%s" % str(sid)] = btn_s

	col.add_child(_make_section("GEAR PACK"))
	var packs: Array[Dictionary] = [
		{"id": MatchConfig.GearPack.BALANCED, "label": "BALANCED"},
		{"id": MatchConfig.GearPack.FRAG_HEAVY, "label": "FRAG HEAVY"},
		{"id": MatchConfig.GearPack.SMOKE_COVER, "label": "SMOKE COVER"},
	]
	for g in packs:
		var gid: MatchConfig.GearPack = g["id"] as MatchConfig.GearPack
		var btn_g: Button = _make_btn(str(g["label"]), 220, 40, false)
		btn_g.pressed.connect(_on_gear_selected.bind(gid))
		col.add_child(btn_g)
		_buttons["gear_%d" % int(gid)] = btn_g
	return col


func _build_studio_scene() -> void:
	var root_3d: Node3D = Node3D.new()
	_viewport.add_child(root_3d)

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.12, 0.15)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.80, 0.86)
	env.ambient_light_energy = 0.72
	var w_env: WorldEnvironment = WorldEnvironment.new()
	w_env.environment = env
	root_3d.add_child(w_env)

	var key_light: DirectionalLight3D = DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-32.0, 38.0, 0.0)
	key_light.light_energy = 1.65
	key_light.light_color = Color(1.0, 0.96, 0.88)
	root_3d.add_child(key_light)

	var rim_light: DirectionalLight3D = DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(12.0, -142.0, 0.0)
	rim_light.light_energy = 0.95
	rim_light.light_color = Color(0.70, 0.84, 1.0)
	root_3d.add_child(rim_light)

	_pivot = Node3D.new()
	_pivot.rotation_degrees = Vector3(0.0, 62.0, 0.0)
	root_3d.add_child(_pivot)

	_preview_root = Node3D.new()
	_pivot.add_child(_preview_root)

	_preview_cam = Camera3D.new()
	_preview_cam.fov = 38.0
	_preview_cam.position = Vector3(0.0, 0.08, 0.92)
	_preview_cam.look_at(Vector3(0.0, 0.02, 0.0), Vector3.UP)
	_preview_cam.cull_mask = Game.RENDER_VIEWMODEL
	root_3d.add_child(_preview_cam)


func _load_preview_model(weapon_id: StringName) -> void:
	_preview_weapon_id = weapon_id
	for child in _preview_root.get_children():
		child.queue_free()
	var data: WeaponData = WeaponCatalog.get_by_id(weapon_id)
	var model: Node3D = AssetLibrary.instantiate_model(
		data.glb_path, Game.RENDER_VIEWMODEL, false, 180.0
	)
	var center_z: float = 0.04 if data.is_pistol else 0.16
	model.position = Vector3(0.0, -data.optic_height * 0.35, center_z)
	_preview_root.add_child(model)
	var cam_z: float = 0.44 if data.is_pistol else 0.98
	_preview_cam.position = Vector3(0.0, 0.07, cam_z)
	_preview_cam.look_at(Vector3(0.0, 0.02, 0.0), Vector3.UP)

	_weapon_title.text = (
		"%s  |  MAG %d  |  RLD %.1fs" % [data.display_name, data.mag_size, data.reload_time]
	)
	(_stat_bars["DAMAGE"] as ProgressBar).value = clampf(data.damage * 1.6, 5.0, 100.0)
	(_stat_bars["FIRE RATE"] as ProgressBar).value = clampf(
		(0.26 - data.fire_interval) * 480.0, 10.0, 100.0
	)
	(_stat_bars["PENETRATION"] as ProgressBar).value = clampf(data.penetration * 60.0, 10.0, 100.0)
	(_stat_bars["CONTROL"] as ProgressBar).value = clampf(
		(0.042 - data.recoil_pitch) * 2800.0, 10.0, 100.0
	)


func _refresh_ui() -> void:
	if _config == null:
		return
	var rstats: Dictionary = _config.role_stats()
	_role_desc.text = (
		"%s\nFrags: %d  Smoke: %d  Bandages: %d"
		% [
			str(rstats["desc"]),
			int(rstats["frags"]),
			int(rstats["smokes"]),
			int(rstats["bandages"]),
		]
	)
	for key in _buttons.keys():
		var k: String = str(key)
		var btn: Button = _buttons[key] as Button
		var selected: bool = (
			k == "role_%d" % int(_config.role_id)
			or k == "prim_%s" % str(_config.primary_weapon_id)
			or k == "side_%s" % str(_config.sidearm_weapon_id)
			or k == "gear_%d" % int(_config.gear_pack)
		)
		btn.modulate = Color(1.0, 0.90, 0.50) if selected else Color(0.84, 0.86, 0.82)


func _on_preview_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event as InputEventScreenTouch
		_dragging = t.pressed
		_auto_rot_pause = 2.0
	elif event is InputEventScreenDrag and _dragging:
		var d: InputEventScreenDrag = event as InputEventScreenDrag
		_pivot.rotate_y(d.relative.x * 0.015)
		_pivot.rotation.x = clampf(_pivot.rotation.x + d.relative.y * 0.008, -0.45, 0.55)
		_auto_rot_pause = 2.2
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_auto_rot_pause = 2.0
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_pivot.rotate_y(mm.relative.x * 0.015)
		_pivot.rotation.x = clampf(_pivot.rotation.x + mm.relative.y * 0.008, -0.45, 0.55)
		_auto_rot_pause = 2.2


func _on_role_selected(rid: MatchConfig.RoleId) -> void:
	_config.apply_role_defaults(rid)
	_refresh_ui()
	_load_preview_model(_config.primary_weapon_id)


func _on_primary_selected(wid: StringName) -> void:
	_config.primary_weapon_id = wid
	_refresh_ui()
	_load_preview_model(wid)


func _on_sidearm_selected(wid: StringName) -> void:
	_config.sidearm_weapon_id = wid
	_refresh_ui()
	_load_preview_model(wid)


func _on_gear_selected(gid: MatchConfig.GearPack) -> void:
	_config.gear_pack = gid
	_refresh_ui()


func _on_back_pressed() -> void:
	loadout_confirmed.emit()


func _on_deploy_pressed() -> void:
	deploy_requested.emit()


func _make_section(text: String) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(0.76, 0.72, 0.56))
	return lbl


func _make_btn(text: String, w: int, h: int, primary: bool) -> Button:
	var btn: Button = Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(w, h)
	btn.add_theme_font_size_override("font_size", 16)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = (Color(0.24, 0.42, 0.22, 0.96) if primary else Color(0.14, 0.17, 0.20, 0.92))
	sb.border_color = (Color(0.68, 0.92, 0.52, 0.95) if primary else Color(0.42, 0.46, 0.40, 0.85))
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	btn.add_theme_stylebox_override("normal", sb)
	return btn
