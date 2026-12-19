class_name DeployMapScreen
extends CanvasLayer

## Top-down tactical map serving two clean roles without wallhack enemy dots:
## 1) Deploy Mode (initial start / after death): shows ONLY blue allies, sectors,
##    and spawnable green zones, plus Loadout, Main Menu and DEPLOY buttons.
## 2) In-Match Tactical Overlay (MAP button): translucent live overview with a
##    prominent CLOSE / X button that returns straight into combat.

var _config: MatchConfig
var _map_def: Dictionary = {}
var _map_camera: Camera3D
var _bot_director: BotDirector
var _battle_director: BattleDirector
var _spawn_system: SpawnSystem
var _player_ref: PlayerController
var _on_deploy: Callable
var _on_resume: Callable
var _on_loadout: Callable
var _on_menu: Callable
var _root: Control
var _overlay: Control
var _spawn_lbl: Label
var _deploy_btn: Button
var _loadout_btn: Button
var _menu_btn: Button
var _close_top_btn: Button
var _bottom_bar: PanelContainer
var _font: Font
var _is_tactical_overlay: bool = false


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

	_build_top_close()
	_build_bottom_bar()


func _process(_delta: float) -> void:
	if visible and _overlay != null:
		_overlay.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _is_tactical_overlay:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and (kev.keycode == KEY_M or kev.keycode == KEY_ESCAPE):
			_call_cb(_on_resume)


func setup(
	config: MatchConfig, map_camera: Camera3D, refs: Dictionary, callbacks: Dictionary
) -> void:
	_config = config
	_map_camera = map_camera
	_bot_director = refs.get("bot_director") as BotDirector
	_battle_director = refs.get("battle_director") as BattleDirector
	_spawn_system = refs.get("spawn_system") as SpawnSystem
	_player_ref = refs.get("player") as PlayerController
	_on_deploy = callbacks.get("on_deploy", Callable()) as Callable
	_on_resume = callbacks.get("on_resume", Callable()) as Callable
	_on_loadout = callbacks.get("on_loadout", Callable()) as Callable
	_on_menu = callbacks.get("on_menu", Callable()) as Callable


func open_screen(map_def: Dictionary, tactical_overlay: bool) -> void:
	_map_def = map_def
	_is_tactical_overlay = tactical_overlay
	_close_top_btn.visible = tactical_overlay
	_deploy_btn.visible = not tactical_overlay
	_loadout_btn.visible = not tactical_overlay
	_menu_btn.visible = not tactical_overlay
	_bottom_bar.visible = not tactical_overlay
	_ensure_valid_selection()
	_refresh_status()
	visible = true


func is_tactical_overlay() -> bool:
	return _is_tactical_overlay


func _build_top_close() -> void:
	_close_top_btn = _make_btn("ЗАКРЫТЬ  X", Color(0.58, 0.18, 0.16), 170)
	_close_top_btn.anchor_left = 1.0
	_close_top_btn.anchor_right = 1.0
	_close_top_btn.offset_left = -192.0
	_close_top_btn.offset_right = -18.0
	_close_top_btn.offset_top = 18.0
	_close_top_btn.offset_bottom = 68.0
	_close_top_btn.visible = false
	_close_top_btn.pressed.connect(func() -> void: _call_cb(_on_resume))
	_root.add_child(_close_top_btn)


func _build_bottom_bar() -> void:
	_bottom_bar = PanelContainer.new()
	_bottom_bar.anchor_left = 0.0
	_bottom_bar.anchor_right = 1.0
	_bottom_bar.anchor_top = 1.0
	_bottom_bar.anchor_bottom = 1.0
	_bottom_bar.offset_left = 14.0
	_bottom_bar.offset_right = -14.0
	_bottom_bar.offset_top = -78.0
	_bottom_bar.offset_bottom = -12.0
	_bottom_bar.add_theme_stylebox_override("panel", _style(Color(0.04, 0.05, 0.07, 0.92)))
	_root.add_child(_bottom_bar)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_bottom_bar.add_child(row)

	_menu_btn = _make_btn("МЕНЮ", Color(0.20, 0.18, 0.18), 116)
	_menu_btn.pressed.connect(func() -> void: _call_cb(_on_menu))
	row.add_child(_menu_btn)

	_loadout_btn = _make_btn("СНАРЯЖЕНИЕ", Color(0.18, 0.26, 0.34), 174)
	_loadout_btn.pressed.connect(func() -> void: _call_cb(_on_loadout))
	row.add_child(_loadout_btn)

	_spawn_lbl = Label.new()
	_spawn_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spawn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spawn_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_spawn_lbl.add_theme_font_size_override("font_size", 16)
	_spawn_lbl.modulate = Color(0.86, 0.96, 0.84)
	row.add_child(_spawn_lbl)

	_deploy_btn = _make_btn("ВЫСАДКА", Color(0.22, 0.54, 0.24), 190)
	_deploy_btn.pressed.connect(func() -> void: _call_cb(_on_deploy))
	row.add_child(_deploy_btn)


func _draw_tactical_overlay() -> void:
	if _map_camera == null or _config == null:
		return
	var states: Dictionary = (
		_battle_director.get_sector_states() if _battle_director != null else {}
	)
	if _font != null:
		var title: String = (
			"ТАКТИЧЕСКАЯ КАРТА  |  CHERNOVODSK VALLEY"
			if _is_tactical_overlay
			else "ДЕПЛОЙ  |  CHERNOVODSK VALLEY (%s)" % _config.mode_name()
		)
		_overlay.draw_string(
			_font,
			Vector2(20, 30),
			title,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			18,
			Color(0.96, 0.92, 0.78)
		)
		var sub: String = (
			"ПОКАЗАНЫ СОЮЗНИКИ И СЕКТОРА (ВРАГИ СКРЫТЫ)"
			if _is_tactical_overlay
			else "ЗЕЛЁНЫЙ = СПАВН ДОСТУПЕН  |  ЖЁЛТЫЙ = ОСПАРИВАЕТСЯ  |  КРАСНЫЙ = ВРАГ"
		)
		_overlay.draw_string(
			_font, Vector2(20, 52), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.76, 0.86, 0.78)
		)

	# Draw ONLY friendly allies and the player — NEVER show unspotted enemies (no wallhack)
	if _bot_director != null:
		var intel: Dictionary = _bot_director.get_all_positions()
		for apos in intel["allies"] as Array:
			var p2: Vector2 = _map_camera.unproject_position(apos as Vector3)
			_overlay.draw_circle(p2, 6.0, Color(0.24, 0.70, 1.0, 0.95))
	if _player_ref != null and is_instance_valid(_player_ref) and not _player_ref.health.is_dead:
		var me: Vector2 = _map_camera.unproject_position(_player_ref.global_position)
		_overlay.draw_circle(me, 7.5, Color(1.0, 0.90, 0.28, 0.98))
		_overlay.draw_arc(me, 11.0, 0.0, TAU, 16, Color(1.0, 0.96, 0.65, 0.90), 2.0)

	# Draw HQs
	for item in _map_def.get("hqs", []) as Array:
		var hq: Dictionary = item as Dictionary
		var hid: String = str(hq["id"])
		var hp: Vector2 = _map_camera.unproject_position(hq["pos"] as Vector3)
		var is_blue: bool = int(hq["owner"]) == Game.SectorOwner.BLUE
		var sel: bool = not _is_tactical_overlay and hid == _config.selected_spawn_id
		var col: Color = Color(0.28, 0.96, 0.44) if is_blue else Color(0.94, 0.24, 0.20)
		var rad: float = 20.0 if sel else 15.0
		_overlay.draw_circle(hp, rad, Color(col.r, col.g, col.b, 0.34))
		_overlay.draw_arc(hp, rad, 0.0, TAU, 24, col, 3.5 if sel else 2.2)
		_draw_tag(hp + Vector2(0, 30), str(hq["label"]), col)

	# Draw vehicle motor-pool pads ([V]) ready for future spawnable vehicles
	for vp_raw in _map_def.get("vehicle_pads", []) as Array:
		var vp: Dictionary = vp_raw as Dictionary
		var vpos: Vector2 = _map_camera.unproject_position(vp["pos"] as Vector3)
		var vowner: int = int(vp["owner"])
		var vcol: Color = Color(0.84, 0.86, 0.90, 0.82)
		if vowner == Game.SectorOwner.BLUE:
			vcol = Color(0.36, 0.78, 1.0, 0.92)
		elif vowner == Game.SectorOwner.RED:
			vcol = Color(0.96, 0.36, 0.32, 0.85)
		_overlay.draw_rect(Rect2(vpos - Vector2(7, 7), Vector2(14, 14)), vcol, false, 1.8)
		_draw_tag(vpos, "V", vcol)

	# Draw sectors A - E with live ownership status
	for item in _map_def.get("sectors", []) as Array:
		var s: Dictionary = item as Dictionary
		var sid: String = str(s["id"])
		var sp: Vector2 = _map_camera.unproject_position(s["pos"] as Vector3)
		var st: Dictionary = states.get(sid, {}) as Dictionary
		var owner: int = int(st.get("owner", Game.SectorOwner.NEUTRAL))
		var contested: bool = bool(st.get("contested", false))
		var spawnable: bool = (
			_spawn_system != null
			and _spawn_system.is_node_spawnable(sid, Game.SectorOwner.BLUE, states)
		)
		var col: Color = Color(0.72, 0.74, 0.76)
		var tag: String = "%s НЕЙТРАЛ" % sid
		if contested:
			col = Color(0.98, 0.72, 0.20)
			tag = "%s БОЙ" % sid
		elif owner == Game.SectorOwner.BLUE:
			col = Color(0.28, 0.96, 0.44)
			tag = "%s СПАВН" % sid if not _is_tactical_overlay else "%s НАШ" % sid
		elif owner == Game.SectorOwner.RED:
			col = Color(0.94, 0.24, 0.20)
			tag = "%s ВРАГ" % sid
		var sel: bool = not _is_tactical_overlay and spawnable and sid == _config.selected_spawn_id
		var rad: float = 24.0 if sel else 19.0
		_overlay.draw_circle(sp, rad, Color(col.r, col.g, col.b, 0.26 if spawnable else 0.14))
		_overlay.draw_arc(sp, rad, 0.0, TAU, 24, col, 3.8 if sel else 2.2)
		_draw_tag(sp + Vector2(0, 32), tag, col)


func _on_overlay_input(event: InputEvent) -> void:
	if _is_tactical_overlay:
		return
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
	if not pressed or _map_camera == null or _spawn_system == null:
		return
	var states: Dictionary = (
		_battle_director.get_sector_states() if _battle_director != null else {}
	)
	for item in _map_def.get("hqs", []) as Array:
		var hq: Dictionary = item as Dictionary
		var hid: String = str(hq["id"])
		if _spawn_system.is_node_spawnable(hid, Game.SectorOwner.BLUE, states):
			var hp: Vector2 = _map_camera.unproject_position(hq["pos"] as Vector3)
			if pos.distance_to(hp) <= 46.0:
				_config.selected_spawn_id = hid
				_refresh_status()
				return
	for item in _map_def.get("sectors", []) as Array:
		var s: Dictionary = item as Dictionary
		var sid: String = str(s["id"])
		var sp: Vector2 = _map_camera.unproject_position(s["pos"] as Vector3)
		if pos.distance_to(sp) <= 46.0:
			if _spawn_system.is_node_spawnable(sid, Game.SectorOwner.BLUE, states):
				_config.selected_spawn_id = sid
				_refresh_status()
			else:
				_spawn_lbl.text = "НЕДОСТУПНО: ТОЧКА %s НЕ ЗАХВАЧЕНА" % sid
			return


func _ensure_valid_selection() -> void:
	var states: Dictionary = (
		_battle_director.get_sector_states() if _battle_director != null else {}
	)
	if (
		_spawn_system == null
		or not _spawn_system.is_node_spawnable(
			_config.selected_spawn_id, Game.SectorOwner.BLUE, states
		)
	):
		_config.selected_spawn_id = "blue_hq"


func _refresh_status() -> void:
	_ensure_valid_selection()
	var sid: String = _config.selected_spawn_id
	var name_str: String = "BLUE HQ" if sid == "blue_hq" else "СЕКТОР %s" % sid
	var p_name: String = WeaponCatalog.get_by_id(_config.primary_weapon_id).display_name
	_spawn_lbl.text = "ТОЧКА: %s   |   %s (%s)" % [name_str, _config.role_stats()["name"], p_name]


func _draw_tag(center: Vector2, text: String, col: Color) -> void:
	if _font == null:
		return
	var sz: Vector2 = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
	_overlay.draw_string(
		_font, center + Vector2(-sz.x * 0.5, 4), text, HORIZONTAL_ALIGNMENT_CENTER, -1, 12, col
	)


func _make_btn(label: String, bg: Color, min_w: int) -> Button:
	var btn: Button = Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(min_w, 48)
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
