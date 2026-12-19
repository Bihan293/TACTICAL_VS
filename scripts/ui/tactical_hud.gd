class_name TacticalHUD
extends CanvasLayer

## Single-CanvasLayer tactical mobile HUD: safe-area panels, rotating compass,
## team tickets badge, sector status, HP/stamina/stance card, weapon/ammo card,
## directional red damage arc, crosshair, hitmarker flash, suppression vignette,
## TAB ScoreboardPanel, KIA/End overlay and custom-drawn multi-touch controls.

var touch_controls: TouchControls
var scoreboard: ScoreboardPanel

var _player: PlayerController
var _weapons: WeaponSystem
var _audio: AudioDirector
var _on_restart: Callable
var _on_open_deploy: Callable
var _on_open_loadout: Callable
var _on_open_menu: Callable
var _scoreboard_provider: Callable
var _root: Control
var _crosshair: Control
var _compass: Control
var _vignette: ColorRect
var _damage_flash: ColorRect
var _tickets_label: Label
var _obj_label: Label
var _sector_label: Label
var _radio_label: Label
var _msg_label: Label
var _ammo_label: Label
var _hp_label: Label
var _hp_bar: ColorRect
var _stamina_bar: ColorRect
var _stance_label: Label
var _grenade_label: Label
var _end_panel: PanelContainer
var _end_title: Label
var _end_stats: Label
var _end_primary_btn: Button
var _mute_btn: Button

var _suppression: float = 0.0
var _damage_alpha: float = 0.0
var _damage_angle: float = 0.0
var _hitmarker_timer: float = 0.0
var _hitmarker_kill: bool = false
var _msg_timer: float = 0.0
var _radio_timer: float = 0.0
var _spread_px: float = 12.0
var _last_stance: int = -1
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
	_build_end_panel()
	scoreboard = ScoreboardPanel.new()
	scoreboard.name = "ScoreboardPanel"
	_root.add_child(scoreboard)
	_connect_events()


func _process(delta: float) -> void:
	if _damage_alpha > 0.0:
		_damage_alpha = maxf(0.0, _damage_alpha - delta * 2.1)
		_damage_flash.color = Color(0.66, 0.08, 0.08, _damage_alpha * 0.45)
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
	if _weapons != null and _player != null:
		var ads_fade: float = clampf(1.0 - _player.ads_factor * 1.25, 0.0, 1.0)
		_crosshair.modulate.a = ads_fade
		_spread_px = lerpf(8.0, 38.0, clampf(_weapons.get_crosshair_spread() * 14.0, 0.0, 1.0))
		_stamina_bar.size.x = 160.0 * clampf(_player.stamina, 0.0, 1.0)
		var st_i: int = int(_player.stance)
		if st_i != _last_stance:
			_last_stance = st_i
			_stance_label.text = "PRONE" if st_i == 2 else ("CROUCH" if st_i == 1 else "STAND")
	_vignette.color = Color(0.02, 0.02, 0.03, _suppression * 0.56)
	_crosshair.queue_redraw()
	_compass.queue_redraw()


func setup(
	player: PlayerController,
	weapons: WeaponSystem,
	audio: AudioDirector,
	on_restart: Callable,
	on_open_deploy: Callable,
	on_open_loadout: Callable,
	on_open_menu: Callable,
	scoreboard_provider: Callable
) -> void:
	_player = player
	_weapons = weapons
	_audio = audio
	_on_restart = on_restart
	_on_open_deploy = on_open_deploy
	_on_open_loadout = on_open_loadout
	_on_open_menu = on_open_menu
	_scoreboard_provider = scoreboard_provider
	touch_controls = TouchControls.new()
	_root.add_child(touch_controls)
	touch_controls.setup(player.input_hub)
	scoreboard.setup(_scoreboard_provider, Callable())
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
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func hide_scoreboard() -> void:
	if scoreboard != null:
		scoreboard.visible = false


func show_kia_panel(stats_text: String) -> void:
	if touch_controls != null:
		touch_controls.visible = false
	_end_title.text = "KIA — CHOOSE DEPLOY"
	_end_stats.text = stats_text
	_end_primary_btn.text = "DEPLOY MAP"
	_end_panel.visible = true


func hide_end_panel() -> void:
	if _end_panel != null:
		_end_panel.visible = false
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


func _draw_crosshair() -> void:
	var c: Vector2 = _crosshair.size * 0.5
	var g: float = _spread_px
	var l: float = 9.0
	var col: Color = Color(0.95, 0.96, 0.92, 0.88)
	_crosshair.draw_line(c + Vector2(-g - l, 0), c + Vector2(-g, 0), col, 2.0)
	_crosshair.draw_line(c + Vector2(g, 0), c + Vector2(g + l, 0), col, 2.0)
	_crosshair.draw_line(c + Vector2(0, -g - l), c + Vector2(0, -g), col, 2.0)
	_crosshair.draw_line(c + Vector2(0, g), c + Vector2(0, g + l), col, 2.0)
	if _hitmarker_timer > 0.0:
		var hc: Color = Color(1.0, 0.22, 0.16, 0.95) if _hitmarker_kill else Color(1, 1, 1, 0.94)
		_crosshair.draw_line(c + Vector2(-15, -15), c + Vector2(-6, -6), hc, 2.6)
		_crosshair.draw_line(c + Vector2(6, -6), c + Vector2(15, -15), hc, 2.6)
		_crosshair.draw_line(c + Vector2(-15, 15), c + Vector2(-6, 6), hc, 2.6)
		_crosshair.draw_line(c + Vector2(6, 6), c + Vector2(15, 15), hc, 2.6)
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
	var cardinals: Dictionary = {
		0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"
	}
	for deg_key in cardinals.keys():
		var diff: float = wrapf(float(deg_key) - yaw_deg, -180.0, 180.0)
		if absf(diff) > 75.0:
			continue
		var px: float = w * 0.5 + (diff / 75.0) * (w * 0.48)
		var tick_col: Color = Color(0.9, 0.9, 0.85, 0.65)
		_compass.draw_line(Vector2(px, h - 5), Vector2(px, h - 1), tick_col, 1.5)
		if _font != null:
			var label: String = str(cardinals[deg_key])
			var tsz: Vector2 = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			_compass.draw_string(
				_font,
				Vector2(px - tsz.x * 0.5, 15),
				label,
				HORIZONTAL_ALIGNMENT_CENTER,
				-1,
				12,
				Color(0.98, 0.94, 0.82, 0.92)
			)
	_compass.draw_line(Vector2(w * 0.5, 0), Vector2(w * 0.5, 5), Color(1.0, 0.78, 0.28, 0.95), 2.5)


func _build_hud_cards() -> void:
	_tickets_label = _make_label(Vector2(0.5, 0.0), Vector2(-190, 34), Vector2(380, 20), 14)
	_tickets_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tickets_label.text = "BLUE 300  |  RED 300"
	_tickets_label.modulate = Color(0.95, 0.95, 0.92)

	_sector_label = _make_label(Vector2(0.5, 0.0), Vector2(-190, 54), Vector2(380, 18), 13)
	_sector_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sector_label.modulate = Color(0.95, 0.80, 0.34)

	_obj_label = _make_label(Vector2(0.5, 0.0), Vector2(-190, 72), Vector2(380, 18), 12)
	_obj_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_radio_label = _make_label(Vector2(0.0, 0.0), Vector2(18, 94), Vector2(360, 22), 12)
	_radio_label.modulate = Color(0.62, 0.90, 0.68, 0.92)

	_msg_label = _make_label(Vector2(0.5, 0.16), Vector2(-220, 0), Vector2(440, 32), 20)
	_msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg_label.modulate = Color(1.0, 0.88, 0.42)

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

	var rst_btn: Button = _make_top_btn("RST", -94, -14)
	rst_btn.pressed.connect(func() -> void: _restart_clicked())
	_mute_btn = _make_top_btn("SFX", -182, -102)
	_mute_btn.pressed.connect(func() -> void: _toggle_mute())


func _make_top_btn(label: String, left_off: float, right_off: float) -> Button:
	var btn: Button = Button.new()
	btn.text = label
	btn.focus_mode = Control.FOCUS_NONE
	btn.anchor_left = 1.0
	btn.anchor_right = 1.0
	btn.offset_left = left_off
	btn.offset_right = right_off
	btn.offset_top = 56
	btn.offset_bottom = 88
	btn.modulate = Color(1.0, 1.0, 1.0, 0.80)
	_root.add_child(btn)
	return btn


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
	_end_primary_btn.text = "DEPLOY MAP"
	_end_primary_btn.custom_minimum_size = Vector2(220, 44)
	_end_primary_btn.pressed.connect(func() -> void: _deploy_clicked())
	vbox.add_child(_end_primary_btn)

	var kit_btn: Button = Button.new()
	kit_btn.text = "LOADOUT 3D"
	kit_btn.custom_minimum_size = Vector2(220, 42)
	kit_btn.pressed.connect(func() -> void: _loadout_clicked())
	vbox.add_child(kit_btn)

	var rst_all: Button = Button.new()
	rst_all.text = "RESTART MATCH"
	rst_all.custom_minimum_size = Vector2(220, 40)
	rst_all.pressed.connect(func() -> void: _restart_clicked())
	vbox.add_child(rst_all)

	var menu_btn: Button = Button.new()
	menu_btn.text = "MAIN MENU"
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


func _on_weapon_state(
	w_name: String, ammo: int, reserve: int, fire_mode: String, is_reloading: bool
) -> void:
	var suffix: String = " [RLD]" if is_reloading else " [%s]" % fire_mode
	_ammo_label.text = "%s  %d/%d%s" % [w_name, ammo, reserve, suffix]


func _on_health_changed(
	hp: float, max_hp: float, bandages: int, is_bleeding: bool, is_healing: bool
) -> void:
	var ratio: float = clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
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


func _on_hit_confirmed(is_kill: bool, _is_headshot: bool) -> void:
	_hitmarker_kill = is_kill
	_hitmarker_timer = 0.22 if is_kill else 0.14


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
	_end_title.text = "VICTORY" if victory else "DEFEAT"
	_end_stats.text = (
		"Kills: %d  |  Headshots: %d  |  Time: %.1fs" % [kills, headshots, elapsed_sec]
	)
	_end_primary_btn.text = "DEPLOY MAP"
	_end_panel.visible = true


func _on_sector_status(summary_text: String, _captured: int, _total: int) -> void:
	_sector_label.text = summary_text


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
