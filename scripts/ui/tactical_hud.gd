class_name TacticalHUD
extends CanvasLayer

## Single-CanvasLayer tactical mobile HUD: safe-area panels, rotating compass,
## team tickets badge, live sector capture bar, 3D-projected sector/ally markers,
## fading killfeed, 3-tier hitmarker + reload arc, low-HP pulse, in-match
## Settings drawer (with Potato Mode), TAB ScoreboardPanel and TouchControls.

const COMPASS_ANGLES: Array[float] = [0.0, 45.0, 90.0, 135.0, 180.0, 225.0, 270.0, 315.0]
const COMPASS_LABELS: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

var touch_controls: TouchControls
var scoreboard: ScoreboardPanel

var _player: PlayerController
var _weapons: WeaponSystem
var _audio: AudioDirector
var _config: MatchConfig
var _on_restart: Callable
var _on_open_deploy: Callable
var _on_open_loadout: Callable
var _on_open_menu: Callable
var _on_settings_changed: Callable
var _scoreboard_provider: Callable
var _markers_provider: Callable

var _root: Control
var _markers_layer: Control
var _crosshair: Control
var _compass: Control
var _vignette: ColorRect
var _damage_flash: ColorRect
var _tickets_label: Label
var _obj_label: Label
var _sector_label: Label
var _capture_bg: ColorRect
var _capture_fill: ColorRect
var _capture_lbl: Label
var _radio_label: Label
var _msg_label: Label
var _ammo_label: Label
var _hp_label: Label
var _hp_bar: ColorRect
var _stamina_bar: ColorRect
var _stance_label: Label
var _grenade_label: Label
var _sprint_badge: Label
var _killfeed_box: VBoxContainer
var _end_panel: PanelContainer
var _end_title: Label
var _end_stats: Label
var _end_primary_btn: Button
var _death_overlay: Control
var _death_fade: ColorRect
var _death_killer_lbl: Label
var _death_timer: float = 0.0
var _death_max_time: float = 1.75
var _settings_panel: PanelContainer
var _set_qual_btn: Button
var _set_sens_lbl: Label
var _set_fov_lbl: Label
var _set_hud_lbl: Label
var _mute_btn: Button

var _suppression: float = 0.0
var _damage_alpha: float = 0.0
var _damage_angle: float = 0.0
var _hitmarker_timer: float = 0.0
var _hitmarker_kill: bool = false
var _hitmarker_head: bool = false
var _msg_timer: float = 0.0
var _radio_timer: float = 0.0
var _spread_px: float = 12.0
var _last_stance: int = -1
var _last_hp_ratio: float = 1.0
var _pulse_clock: float = 0.0
var _marker_redraw_timer: float = 0.0
var _killfeed_entries: Array[Dictionary] = []
var _font: Font


func _ready() -> void:
	layer = 1
	_font = ThemeDB.fallback_font
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_overlays()
	_build_hud_cards()
	_build_capture_bar()
	_build_settings_drawer()
	_build_death_overlay()
	_build_end_panel()
	scoreboard = ScoreboardPanel.new()
	scoreboard.name = "ScoreboardPanel"
	_root.add_child(scoreboard)
	_connect_events()


func _process(delta: float) -> void:
	_pulse_clock += delta
	if _death_timer > 0.0:
		_death_timer = maxf(0.0, _death_timer - delta)
		var prog: float = 1.0 - (_death_timer / maxf(_death_max_time, 0.1))
		_death_fade.color = Color(0.06, 0.01, 0.01, clampf(prog * 0.88, 0.25, 0.88))
	if _damage_alpha > 0.0:
		_damage_alpha = maxf(0.0, _damage_alpha - delta * 2.1)
	var low_hp_pulse: float = 0.0
	if _last_hp_ratio < 0.35 and _player != null and not _player.health.is_dead:
		var strength: float = 1.0 - _last_hp_ratio / 0.35
		low_hp_pulse = (sin(_pulse_clock * 5.2) * 0.5 + 0.5) * 0.24 * strength
	_damage_flash.color = Color(0.68, 0.08, 0.08, maxf(_damage_alpha * 0.45, low_hp_pulse))
	if _hitmarker_timer > 0.0:
		_hitmarker_timer = maxf(0.0, _hitmarker_timer - delta)
	if _msg_timer > 0.0:
		_msg_timer -= delta
		if _msg_timer <= 0.0:
			_msg_label.text = ""
	if _radio_timer > 0.0:
		_radio_timer -= delta
		if _radio_timer <= 0.0:
			_radio_label.text = ""
	_tick_killfeed(delta)
	if _weapons != null and _player != null:
		var ads_fade: float = clampf(1.0 - _player.ads_factor * 1.25, 0.0, 1.0)
		_crosshair.modulate.a = ads_fade
		_spread_px = lerpf(8.0, 38.0, clampf(_weapons.get_crosshair_spread() * 14.0, 0.0, 1.0))
		_stamina_bar.size.x = 160.0 * clampf(_player.stamina, 0.0, 1.0)
		var st_i: int = int(_player.stance)
		if st_i != _last_stance:
			_last_stance = st_i
			_stance_label.text = "PRONE" if st_i == 2 else ("CROUCH" if st_i == 1 else "STAND")
		_sprint_badge.visible = _player.is_sprinting_now
	_vignette.color = Color(0.02, 0.02, 0.03, _suppression * 0.56)
	if visible:
		_marker_redraw_timer -= delta
		if _marker_redraw_timer <= 0.0:
			_marker_redraw_timer = 0.10
			_markers_layer.queue_redraw()
		_crosshair.queue_redraw()
		_compass.queue_redraw()


func setup(
	player: PlayerController,
	weapons: WeaponSystem,
	audio: AudioDirector,
	config: MatchConfig,
	callbacks: Dictionary
) -> void:
	_player = player
	_weapons = weapons
	_audio = audio
	_config = config
	_on_restart = callbacks.get("on_restart", Callable()) as Callable
	_on_open_deploy = callbacks.get("on_deploy", Callable()) as Callable
	_on_open_loadout = callbacks.get("on_loadout", Callable()) as Callable
	_on_open_menu = callbacks.get("on_menu", Callable()) as Callable
	_on_settings_changed = callbacks.get("on_settings", Callable()) as Callable
	_scoreboard_provider = callbacks.get("scoreboard", Callable()) as Callable
	_markers_provider = callbacks.get("markers", Callable()) as Callable
	touch_controls = TouchControls.new()
	_root.add_child(touch_controls)
	touch_controls.setup(player.input_hub)
	scoreboard.setup(_scoreboard_provider, Callable())
	_sync_settings_labels()
	_root.move_child(_settings_panel, _root.get_child_count() - 1)
	_root.move_child(_death_overlay, _root.get_child_count() - 1)
	_root.move_child(_end_panel, _root.get_child_count() - 1)
	_root.move_child(scoreboard, _root.get_child_count() - 1)


func set_hud_scale(scale_val: float) -> void:
	if touch_controls != null:
		touch_controls.set_hud_scale(scale_val)


func toggle_scoreboard() -> void:
	if scoreboard == null:
		return
	scoreboard.toggle()
	if scoreboard.visible:
		_settings_panel.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func hide_scoreboard() -> void:
	if scoreboard != null:
		scoreboard.visible = false
	if _settings_panel != null:
		_settings_panel.visible = false


func show_death_overlay(killer_text: String, duration: float = 1.75) -> void:
	if touch_controls != null:
		touch_controls.visible = false
	_settings_panel.visible = false
	_end_panel.visible = false
	hide_scoreboard()
	_death_max_time = maxf(0.5, duration)
	_death_timer = _death_max_time
	_death_killer_lbl.text = killer_text
	_death_fade.color = Color(0.06, 0.01, 0.01, 0.28)
	_death_overlay.visible = true


func hide_death_overlay() -> void:
	_death_timer = 0.0
	if _death_overlay != null:
		_death_overlay.visible = false


func hide_end_panel() -> void:
	if _end_panel != null:
		_end_panel.visible = false
	hide_death_overlay()
	hide_scoreboard()
	if touch_controls != null:
		touch_controls.visible = true


func _connect_events() -> void:
	EventBus.weapon_state_changed.connect(_on_weapon_state)
	EventBus.player_health_changed.connect(_on_health_changed)
	EventBus.grenade_count_changed.connect(_on_grenades_changed)
	EventBus.objective_updated.connect(_on_objective_updated)
	EventBus.tickets_updated.connect(_on_tickets_updated)
	EventBus.hit_confirmed.connect(_on_hit_confirmed)
	EventBus.suppression_changed.connect(_on_suppression_changed)
	EventBus.player_damaged_from.connect(_on_player_damaged)
	EventBus.hud_message_requested.connect(_on_hud_message)
	EventBus.match_ended.connect(_on_match_ended)
	EventBus.sector_status_updated.connect(_on_sector_status)
	EventBus.player_sector_updated.connect(_on_player_sector)
	EventBus.kill_feed_emitted.connect(_on_kill_feed)
	EventBus.radio_callout_emitted.connect(_on_radio_callout)


func _build_overlays() -> void:
	_vignette = ColorRect.new()
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.color = Color(0.0, 0.0, 0.0, 0.0)
	_root.add_child(_vignette)

	_damage_flash = ColorRect.new()
	_damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_flash.color = Color(0.66, 0.08, 0.08, 0.0)
	_root.add_child(_damage_flash)

	_markers_layer = Control.new()
	_markers_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_markers_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_markers_layer.draw.connect(_draw_world_markers)
	_root.add_child(_markers_layer)

	_crosshair = Control.new()
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair)
	_root.add_child(_crosshair)

	_compass = Control.new()
	_compass.anchor_left = 0.5
	_compass.anchor_right = 0.5
	_compass.offset_left = -190.0
	_compass.offset_right = 190.0
	_compass.offset_top = 8.0
	_compass.offset_bottom = 32.0
	_compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compass.draw.connect(_draw_compass)
	_root.add_child(_compass)


func _draw_world_markers() -> void:
	if _player == null or _markers_provider.is_valid() == false or _font == null:
		return
	var cam: Camera3D = _player.camera_rig.camera
	if cam == null:
		return
	var data: Dictionary = _markers_provider.call() as Dictionary
	var view_sz: Vector2 = _markers_layer.size
	for item in data.get("sectors", []) as Array:
		var s: Dictionary = item as Dictionary
		var wpos: Vector3 = (s["pos"] as Vector3) + Vector3(0.0, 5.5, 0.0)
		if cam.is_position_behind(wpos):
			continue
		var sp: Vector2 = cam.unproject_position(wpos)
		if sp.x < 24.0 or sp.x > view_sz.x - 24.0 or sp.y < 80.0 or sp.y > view_sz.y - 40.0:
			continue
		var owner: int = int(s["owner"])
		var contested: bool = bool(s["contested"])
		var col: Color = Color(0.84, 0.86, 0.88, 0.78)
		if contested:
			var blink: float = 0.55 + (sin(_pulse_clock * 8.0) * 0.5 + 0.5) * 0.45
			col = Color(1.0, 0.74, 0.18, blink)
		elif owner == Game.SectorOwner.BLUE:
			col = Color(0.28, 0.68, 1.0, 0.85)
		elif owner == Game.SectorOwner.RED:
			col = Color(0.96, 0.30, 0.24, 0.85)
		var dist_m: int = int(round(_player.global_position.distance_to(s["pos"] as Vector3)))
		var pts: PackedVector2Array = PackedVector2Array(
			[
				sp + Vector2(0, -11),
				sp + Vector2(11, 0),
				sp + Vector2(0, 11),
				sp + Vector2(-11, 0),
			]
		)
		_markers_layer.draw_colored_polygon(pts, Color(0.04, 0.05, 0.07, 0.65))
		_markers_layer.draw_polyline(pts + PackedVector2Array([pts[0]]), col, 2.0)
		_draw_centered_str(_markers_layer, sp + Vector2(0, 4), str(s["id"]), 11, col)
		_draw_centered_str(_markers_layer, sp + Vector2(0, 22), "%dm" % dist_m, 10, col)

	for apos in data.get("allies", []) as Array:
		var ap: Vector3 = (apos as Vector3) + Vector3(0.0, 2.08, 0.0)
		if cam.is_position_behind(ap):
			continue
		if _player.global_position.distance_squared_to(ap) > 65.0 * 65.0:
			continue
		var p2: Vector2 = cam.unproject_position(ap)
		if p2.x < 16.0 or p2.x > view_sz.x - 16.0 or p2.y < 16.0 or p2.y > view_sz.y - 16.0:
			continue
		var tri: PackedVector2Array = PackedVector2Array(
			[p2 + Vector2(0, 5), p2 + Vector2(-5, -4), p2 + Vector2(5, -4)]
		)
		_markers_layer.draw_colored_polygon(tri, Color(0.24, 0.72, 1.0, 0.88))


func _draw_centered_str(
	target: Control, center: Vector2, text: String, fsize: int, col: Color
) -> void:
	var tsz: Vector2 = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
	target.draw_string(
		_font, center + Vector2(-tsz.x * 0.5, 0), text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, col
	)


func _draw_crosshair() -> void:
	var c: Vector2 = _crosshair.size * 0.5
	var g: float = _spread_px
	var l: float = 9.0
	var col: Color = Color(0.95, 0.96, 0.92, 0.88)
	_crosshair.draw_line(c + Vector2(-g - l, 0), c + Vector2(-g, 0), col, 2.0)
	_crosshair.draw_line(c + Vector2(g, 0), c + Vector2(g + l, 0), col, 2.0)
	_crosshair.draw_line(c + Vector2(0, -g - l), c + Vector2(0, -g), col, 2.0)
	_crosshair.draw_line(c + Vector2(0, g), c + Vector2(0, g + l), col, 2.0)
	if _weapons != null and _weapons.is_reloading():
		var prog: float = _weapons.get_reload_progress()
		_crosshair.draw_arc(
			c, 22.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 24, Color(1.0, 0.82, 0.28, 0.92), 2.8
		)
	if _hitmarker_timer > 0.0:
		var hc: Color = Color(1.0, 1.0, 1.0, 0.94)
		var out_r: float = 15.0
		var thick: float = 2.6
		if _hitmarker_kill:
			hc = Color(1.0, 0.20, 0.14, 0.98)
			out_r = 19.0
			thick = 3.2
		elif _hitmarker_head:
			hc = Color(1.0, 0.80, 0.20, 0.98)
			out_r = 17.5
			thick = 2.9
		_crosshair.draw_line(c + Vector2(-out_r, -out_r), c + Vector2(-6, -6), hc, thick)
		_crosshair.draw_line(c + Vector2(6, -6), c + Vector2(out_r, -out_r), hc, thick)
		_crosshair.draw_line(c + Vector2(-out_r, out_r), c + Vector2(-6, 6), hc, thick)
		_crosshair.draw_line(c + Vector2(6, 6), c + Vector2(out_r, out_r), hc, thick)
	if _damage_alpha > 0.05:
		var arc_col: Color = Color(1.0, 0.18, 0.14, clampf(_damage_alpha, 0.0, 0.85))
		_crosshair.draw_arc(c, 84.0, _damage_angle - 0.35, _damage_angle + 0.35, 16, arc_col, 5.0)


func _draw_compass() -> void:
	var w: float = _compass.size.x
	var h: float = _compass.size.y
	_compass.draw_rect(Rect2(0, 0, w, h), Color(0.05, 0.06, 0.08, 0.50))
	var yaw_deg: float = 0.0
	if _player != null:
		yaw_deg = fposmod(rad_to_deg(-_player.rotation.y), 360.0)
	for i in range(COMPASS_ANGLES.size()):
		var diff: float = wrapf(COMPASS_ANGLES[i] - yaw_deg, -180.0, 180.0)
		if absf(diff) > 75.0:
			continue
		var px: float = w * 0.5 + (diff / 75.0) * (w * 0.48)
		var tick_col: Color = Color(0.9, 0.9, 0.85, 0.65)
		_compass.draw_line(Vector2(px, h - 5), Vector2(px, h - 1), tick_col, 1.5)
		if _font != null:
			var c_col: Color = Color(0.98, 0.94, 0.82, 0.92)
			_draw_centered_str(_compass, Vector2(px, 15), COMPASS_LABELS[i], 12, c_col)
	_compass.draw_line(Vector2(w * 0.5, 0), Vector2(w * 0.5, 5), Color(1.0, 0.78, 0.28, 0.95), 2.5)


func _build_hud_cards() -> void:
	_tickets_label = _make_label(Vector2(0.5, 0.0), Vector2(-190, 34), Vector2(380, 20), 14)
	_tickets_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tickets_label.text = "BLUE 300  |  RED 300"

	_sector_label = _make_label(Vector2(0.5, 0.0), Vector2(-240, 54), Vector2(480, 18), 13)
	_sector_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sector_label.modulate = Color(0.95, 0.80, 0.34)

	_obj_label = _make_label(Vector2(0.5, 0.0), Vector2(-190, 72), Vector2(380, 18), 12)
	_obj_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_radio_label = _make_label(Vector2(0.0, 0.0), Vector2(18, 94), Vector2(360, 22), 12)
	_radio_label.modulate = Color(0.62, 0.90, 0.68, 0.92)

	_msg_label = _make_label(Vector2(0.5, 0.16), Vector2(-220, 0), Vector2(440, 32), 20)
	_msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg_label.modulate = Color(1.0, 0.88, 0.42)

	_sprint_badge = _make_label(Vector2(0.5, 1.0), Vector2(-60, -42), Vector2(120, 20), 13)
	_sprint_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sprint_badge.text = ">> SPRINT <<"
	_sprint_badge.modulate = Color(1.0, 0.84, 0.30, 0.90)
	_sprint_badge.visible = false

	var left_bg: ColorRect = ColorRect.new()
	left_bg.position = Vector2(14, 10)
	left_bg.size = Vector2(190, 76)
	left_bg.color = Color(0.05, 0.06, 0.08, 0.54)
	left_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(left_bg)

	_hp_label = _make_label(Vector2(0.0, 0.0), Vector2(24, 14), Vector2(170, 22), 14)
	_hp_bar = ColorRect.new()
	_hp_bar.position = Vector2(24, 38)
	_hp_bar.size = Vector2(160, 8)
	_hp_bar.color = Color(0.28, 0.82, 0.36, 0.92)
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hp_bar)

	_stamina_bar = ColorRect.new()
	_stamina_bar.position = Vector2(24, 50)
	_stamina_bar.size = Vector2(160, 4)
	_stamina_bar.color = Color(0.88, 0.78, 0.38, 0.85)
	_stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stamina_bar)

	_stance_label = _make_label(Vector2(0.0, 0.0), Vector2(24, 58), Vector2(82, 20), 12)
	_grenade_label = _make_label(Vector2(0.0, 0.0), Vector2(96, 58), Vector2(104, 20), 12)

	var right_bg: ColorRect = ColorRect.new()
	right_bg.anchor_left = 1.0
	right_bg.anchor_right = 1.0
	right_bg.offset_left = -268
	right_bg.offset_right = -14
	right_bg.offset_top = 10
	right_bg.offset_bottom = 50
	right_bg.color = Color(0.05, 0.06, 0.08, 0.54)
	right_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(right_bg)

	_ammo_label = _make_label(Vector2(1.0, 0.0), Vector2(-262, 16), Vector2(238, 28), 16)
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_mute_btn = _make_top_btn("SFX", -78, -14)
	_mute_btn.pressed.connect(func() -> void: _toggle_mute())
	var set_btn: Button = _make_top_btn("SET", -148, -84)
	set_btn.pressed.connect(func() -> void: _toggle_settings())

	_killfeed_box = VBoxContainer.new()
	_killfeed_box.anchor_left = 1.0
	_killfeed_box.anchor_right = 1.0
	_killfeed_box.offset_left = -310.0
	_killfeed_box.offset_right = -14.0
	_killfeed_box.offset_top = 96.0
	_killfeed_box.offset_bottom = 200.0
	_killfeed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_killfeed_box.add_theme_constant_override("separation", 2)
	_root.add_child(_killfeed_box)


func _build_capture_bar() -> void:
	_capture_bg = ColorRect.new()
	_capture_bg.anchor_left = 0.5
	_capture_bg.anchor_right = 0.5
	_capture_bg.offset_left = -120.0
	_capture_bg.offset_right = 120.0
	_capture_bg.offset_top = 96.0
	_capture_bg.offset_bottom = 114.0
	_capture_bg.color = Color(0.05, 0.06, 0.08, 0.72)
	_capture_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capture_bg.visible = false
	_root.add_child(_capture_bg)

	_capture_fill = ColorRect.new()
	_capture_fill.position = Vector2(2, 2)
	_capture_fill.size = Vector2(0, 14)
	_capture_fill.color = Color(0.24, 0.68, 1.0, 0.90)
	_capture_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capture_bg.add_child(_capture_fill)

	_capture_lbl = Label.new()
	_capture_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_capture_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_capture_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_capture_lbl.add_theme_font_size_override("font_size", 11)
	_capture_bg.add_child(_capture_lbl)


func _build_settings_drawer() -> void:
	_settings_panel = PanelContainer.new()
	_settings_panel.anchor_left = 0.5
	_settings_panel.anchor_right = 0.5
	_settings_panel.anchor_top = 0.5
	_settings_panel.anchor_bottom = 0.5
	_settings_panel.offset_left = -190.0
	_settings_panel.offset_right = 190.0
	_settings_panel.offset_top = -155.0
	_settings_panel.offset_bottom = 155.0
	_settings_panel.visible = false
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.07, 0.95)
	sb.border_color = Color(0.68, 0.62, 0.42, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	_settings_panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(_settings_panel)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_settings_panel.add_child(v)

	var hdr: Label = Label.new()
	hdr.text = "QUICK SETTINGS"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.modulate = Color(0.96, 0.84, 0.42)
	v.add_child(hdr)

	_set_sens_lbl = _add_stepper(v, "SENS", _step_sens)
	_set_fov_lbl = _add_stepper(v, "FOV", _step_fov)
	_set_hud_lbl = _add_stepper(v, "HUD", _step_hud)

	_set_qual_btn = Button.new()
	_set_qual_btn.custom_minimum_size = Vector2(0, 40)
	_set_qual_btn.pressed.connect(func() -> void: _cycle_quality())
	v.add_child(_set_qual_btn)

	var close_btn: Button = Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(0, 40)
	close_btn.pressed.connect(func() -> void: _settings_panel.visible = false)
	v.add_child(close_btn)


func _add_stepper(parent: VBoxContainer, title: String, handler: Callable) -> Label:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var lbl: Label = Label.new()
	lbl.text = title
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var minus: Button = Button.new()
	minus.text = " - "
	minus.custom_minimum_size = Vector2(44, 34)
	minus.pressed.connect(func() -> void: handler.call(-1))
	row.add_child(minus)
	var val: Label = Label.new()
	val.custom_minimum_size = Vector2(58, 28)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(val)
	var plus: Button = Button.new()
	plus.text = " + "
	plus.custom_minimum_size = Vector2(44, 34)
	plus.pressed.connect(func() -> void: handler.call(1))
	row.add_child(plus)
	return val


func _make_top_btn(label: String, left_off: float, right_off: float) -> Button:
	var btn: Button = Button.new()
	btn.text = label
	btn.focus_mode = Control.FOCUS_NONE
	btn.anchor_left = 1.0
	btn.anchor_right = 1.0
	btn.offset_left = left_off
	btn.offset_right = right_off
	btn.offset_top = 56
	btn.offset_bottom = 86
	btn.modulate = Color(1.0, 1.0, 1.0, 0.84)
	_root.add_child(btn)
	return btn


func _build_death_overlay() -> void:
	_death_overlay = Control.new()
	_death_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death_overlay.visible = false
	_root.add_child(_death_overlay)

	_death_fade = ColorRect.new()
	_death_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death_fade.color = Color(0.06, 0.01, 0.01, 0.35)
	_death_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death_overlay.add_child(_death_fade)

	var v: VBoxContainer = VBoxContainer.new()
	v.anchor_left = 0.5
	v.anchor_right = 0.5
	v.anchor_top = 0.5
	v.anchor_bottom = 0.5
	v.offset_left = -260.0
	v.offset_right = 260.0
	v.offset_top = -55.0
	v.offset_bottom = 55.0
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	_death_overlay.add_child(v)

	var title: Label = Label.new()
	title.text = "ВЫ УБИТЫ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.modulate = Color(0.95, 0.22, 0.18, 0.98)
	v.add_child(title)

	_death_killer_lbl = Label.new()
	_death_killer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_killer_lbl.add_theme_font_size_override("font_size", 18)
	_death_killer_lbl.modulate = Color(0.96, 0.92, 0.86, 0.94)
	v.add_child(_death_killer_lbl)


func _build_end_panel() -> void:
	_end_panel = PanelContainer.new()
	_end_panel.anchor_left = 0.5
	_end_panel.anchor_right = 0.5
	_end_panel.anchor_top = 0.5
	_end_panel.anchor_bottom = 0.5
	_end_panel.offset_left = -220
	_end_panel.offset_right = 220
	_end_panel.offset_top = -145
	_end_panel.offset_bottom = 145
	_end_panel.visible = false
	_root.add_child(_end_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 8)
	_end_panel.add_child(vbox)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 24)
	vbox.add_child(_end_title)

	_end_stats = Label.new()
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_end_stats)

	_end_primary_btn = Button.new()
	_end_primary_btn.text = "НОВАЯ ИГРА"
	_end_primary_btn.custom_minimum_size = Vector2(220, 44)
	_end_primary_btn.pressed.connect(func() -> void: _restart_clicked())
	vbox.add_child(_end_primary_btn)

	var menu_btn: Button = Button.new()
	menu_btn.text = "ГЛАВНОЕ МЕНЮ"
	menu_btn.custom_minimum_size = Vector2(220, 40)
	menu_btn.pressed.connect(func() -> void: _menu_clicked())
	vbox.add_child(menu_btn)


func _make_label(anchor: Vector2, offset: Vector2, sz: Vector2, font_size: int) -> Label:
	var lbl: Label = Label.new()
	lbl.anchor_left = anchor.x
	lbl.anchor_right = anchor.x
	lbl.anchor_top = anchor.y
	lbl.anchor_bottom = anchor.y
	lbl.offset_left = offset.x
	lbl.offset_top = offset.y
	lbl.offset_right = offset.x + sz.x
	lbl.offset_bottom = offset.y + sz.y
	lbl.add_theme_font_size_override("font_size", font_size)
	_root.add_child(lbl)
	return lbl


func _tick_killfeed(delta: float) -> void:
	var changed: bool = false
	var i: int = _killfeed_entries.size() - 1
	while i >= 0:
		var e: Dictionary = _killfeed_entries[i]
		var life: float = float(e["life"]) - delta
		if life <= 0.0:
			_killfeed_entries.remove_at(i)
			changed = true
		else:
			e["life"] = life
		i -= 1
	if changed:
		_rebuild_killfeed_ui()


func _rebuild_killfeed_ui() -> void:
	for child in _killfeed_box.get_children():
		child.queue_free()
	for e in _killfeed_entries:
		var lbl: Label = Label.new()
		lbl.text = str(e["text"])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.modulate = e["color"] as Color
		_killfeed_box.add_child(lbl)


func _toggle_settings() -> void:
	if _config == null:
		return
	_settings_panel.visible = not _settings_panel.visible
	if _settings_panel.visible:
		scoreboard.visible = false
		_sync_settings_labels()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _step_sens(dir: int) -> void:
	if _config == null:
		return
	_config.sensitivity = clampf(_config.sensitivity + float(dir) * 0.0008, 0.0018, 0.012)
	_save_quick_settings()


func _step_fov(dir: int) -> void:
	if _config == null:
		return
	_config.base_fov = clampf(_config.base_fov + float(dir) * 2.0, 64.0, 90.0)
	_save_quick_settings()


func _step_hud(dir: int) -> void:
	if _config == null:
		return
	_config.hud_scale = clampf(_config.hud_scale + float(dir) * 0.05, 0.80, 1.25)
	_save_quick_settings()


func _cycle_quality() -> void:
	if _config == null:
		return
	_config.quality = ((int(_config.quality) + 1) % 4) as MatchConfig.Quality
	_save_quick_settings()


func _save_quick_settings() -> void:
	_config.save_settings()
	_sync_settings_labels()
	if _on_settings_changed.is_valid():
		_on_settings_changed.call()


func _sync_settings_labels() -> void:
	if _config == null:
		return
	_set_sens_lbl.text = "%.1f" % (_config.sensitivity * 1000.0)
	_set_fov_lbl.text = "%d" % int(_config.base_fov)
	_set_hud_lbl.text = "%d%%" % int(round(_config.hud_scale * 100.0))
	_set_qual_btn.text = "GFX: %s" % _config.quality_name()


func _on_weapon_state(
	w_name: String, ammo: int, reserve: int, fire_mode: String, is_reloading: bool
) -> void:
	var suffix: String = " [RLD]" if is_reloading else " [%s]" % fire_mode
	_ammo_label.text = "%s  %d/%d%s" % [w_name, ammo, reserve, suffix]
	if is_reloading or ammo == 0:
		_ammo_label.modulate = Color(1.0, 0.34, 0.26)
	elif ammo <= 8:
		_ammo_label.modulate = Color(1.0, 0.78, 0.26)
	else:
		_ammo_label.modulate = Color(0.96, 0.96, 0.92)


func _on_health_changed(
	hp: float, max_hp: float, bandages: int, is_bleeding: bool, is_healing: bool
) -> void:
	var ratio: float = clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	_last_hp_ratio = ratio
	_hp_bar.size.x = 160.0 * ratio
	_hp_bar.color = (
		Color(0.86, 0.22, 0.18)
		if ratio < 0.35
		else (Color(0.92, 0.72, 0.22) if ratio < 0.65 else Color(0.28, 0.82, 0.36))
	)
	var tag: String = " HEAL" if is_healing else (" BLEED" if is_bleeding else "")
	_hp_label.text = "HP %d | B %d%s" % [ceili(hp), bandages, tag]


func _on_grenades_changed(frag_count: int, smoke_count: int) -> void:
	_grenade_label.text = "F:%d S:%d" % [frag_count, smoke_count]


func _on_tickets_updated(blue_t: int, red_t: int) -> void:
	_tickets_label.text = "BLUE %d  |  RED %d" % [blue_t, red_t]


func _on_objective_updated(
	alive_enemies: int, total_enemies: int, phase_text: String, arty_ready: bool
) -> void:
	var arty_str: String = " | ARTY OK" if arty_ready else ""
	_obj_label.text = "%s  |  RED %d/%d%s" % [phase_text, alive_enemies, total_enemies, arty_str]


func _on_hit_confirmed(is_kill: bool, is_headshot: bool) -> void:
	_hitmarker_kill = is_kill
	_hitmarker_head = is_headshot
	_hitmarker_timer = 0.24 if is_kill else (0.18 if is_headshot else 0.13)


func _on_suppression_changed(actor: Node3D, amount: float) -> void:
	if actor == _player:
		_suppression = clampf(amount, 0.0, 1.0)


func _on_player_damaged(origin: Vector3, amount: float) -> void:
	_damage_alpha = clampf(_damage_alpha + amount * 0.022, 0.28, 0.85)
	if _player != null:
		var local_dir: Vector3 = (
			_player.global_transform.basis.inverse() * (origin - _player.global_position)
		)
		_damage_angle = atan2(local_dir.z, local_dir.x)


func _on_hud_message(text: String, duration: float) -> void:
	_msg_label.text = text
	_msg_timer = maxf(0.4, duration)


func _on_match_ended(victory: bool, kills: int, headshots: int, elapsed_sec: float) -> void:
	if touch_controls != null:
		touch_controls.visible = false
	_settings_panel.visible = false
	hide_death_overlay()
	_end_title.text = "ПОБЕДА" if victory else "ПОРАЖЕНИЕ"
	_end_stats.text = (
		"Убийств: %d  |  В голову: %d  |  Время: %.1fс" % [kills, headshots, elapsed_sec]
	)
	_end_primary_btn.text = "НОВАЯ ИГРА"
	_end_panel.visible = true


func _on_sector_status(summary_text: String, _captured: int, _total: int) -> void:
	_sector_label.text = summary_text


func _on_player_sector(
	in_sector: bool, sector_id: String, label: String, progress: float, owner: int, contested: bool
) -> void:
	_capture_bg.visible = in_sector
	if not in_sector:
		return
	var pct: float = clampf(absf(progress), 0.0, 1.0)
	_capture_fill.size.x = 236.0 * pct
	if contested:
		_capture_fill.color = Color(0.98, 0.72, 0.18, 0.92)
		_capture_lbl.text = "%s %s — CONTESTED" % [sector_id, label]
	elif owner == Game.SectorOwner.BLUE and progress >= 0.99:
		_capture_fill.color = Color(0.24, 0.70, 1.0, 0.92)
		_capture_lbl.text = "%s %s — SECURED" % [sector_id, label]
	elif progress < 0.0:
		_capture_fill.color = Color(0.94, 0.28, 0.24, 0.90)
		_capture_lbl.text = "%s %s (%d%%)" % [sector_id, label, int(round(pct * 100.0))]
	else:
		_capture_fill.color = Color(0.28, 0.88, 0.44, 0.90)
		_capture_lbl.text = "%s %s (%d%%)" % [sector_id, label, int(round(pct * 100.0))]


func _on_kill_feed(
	killer_name: String, victim_name: String, weapon_tag: String, is_headshot: bool, k_blue: bool
) -> void:
	var hs_tag: String = " [HS]" if is_headshot else ""
	var line: String = "%s  [%s%s]  %s" % [killer_name, weapon_tag, hs_tag, victim_name]
	var col: Color = (
		Color(1.0, 0.88, 0.36)
		if killer_name == "YOU"
		else (Color(0.56, 0.84, 1.0) if k_blue else Color(1.0, 0.56, 0.50))
	)
	_killfeed_entries.push_front({"text": line, "color": col, "life": 6.0})
	if _killfeed_entries.size() > 4:
		_killfeed_entries.resize(4)
	_rebuild_killfeed_ui()


func _on_radio_callout(text: String) -> void:
	_radio_label.text = text
	_radio_timer = 4.5


func _restart_clicked() -> void:
	if _on_restart.is_valid():
		_on_restart.call()


func _deploy_clicked() -> void:
	if _on_open_deploy.is_valid():
		_on_open_deploy.call()


func _loadout_clicked() -> void:
	if _on_open_loadout.is_valid():
		_on_open_loadout.call()


func _menu_clicked() -> void:
	if _on_open_menu.is_valid():
		_on_open_menu.call()


func _toggle_mute() -> void:
	if _audio == null:
		return
	var next_muted: bool = not _audio.muted
	_audio.set_muted(next_muted)
	_mute_btn.text = "OFF" if next_muted else "SFX"
