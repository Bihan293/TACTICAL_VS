class_name TacticalHUD
extends CanvasLayer

## Single-CanvasLayer tactical HUD staying strictly within the mobile budget:
## zero string allocations in _process, dynamic crosshair, hitmarker flash,
## suppression/blood vignette, objective counter, ammo/HP panel, end screen
## and mobile touch controls.

var _player: PlayerController
var _weapons: WeaponSystem
var _audio: AudioDirector
var _on_restart: Callable
var _root: Control
var _crosshair: Control
var _vignette: ColorRect
var _damage_flash: ColorRect
var _obj_label: Label
var _msg_label: Label
var _ammo_label: Label
var _hp_label: Label
var _grenade_label: Label
var _end_panel: PanelContainer
var _end_title: Label
var _end_stats: Label
var _touch: TouchControls
var _pause_btn: Button
var _mute_btn: Button

var _suppression: float = 0.0
var _damage_alpha: float = 0.0
var _hitmarker_timer: float = 0.0
var _hitmarker_kill: bool = false
var _msg_timer: float = 0.0
var _spread_px: float = 12.0


func _ready() -> void:
	layer = 1
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_overlays()
	_build_labels()
	_build_end_panel()
	_connect_events()


func _process(delta: float) -> void:
	if _damage_alpha > 0.0:
		_damage_alpha = maxf(0.0, _damage_alpha - delta * 2.2)
		_damage_flash.color = Color(0.68, 0.08, 0.08, _damage_alpha)
	if _hitmarker_timer > 0.0:
		_hitmarker_timer = maxf(0.0, _hitmarker_timer - delta)
	if _msg_timer > 0.0:
		_msg_timer -= delta
		if _msg_timer <= 0.0:
			_msg_label.text = ""
	if _weapons != null and _player != null:
		var ads_fade: float = clampf(1.0 - _player.ads_factor * 1.15, 0.0, 1.0)
		_crosshair.modulate.a = ads_fade
		_spread_px = lerpf(8.0, 38.0, clampf(_weapons.get_crosshair_spread() * 14.0, 0.0, 1.0))
	_vignette.color = Color(0.02, 0.02, 0.03, _suppression * 0.52)
	_crosshair.queue_redraw()


func setup(
	player: PlayerController,
	weapons: WeaponSystem,
	audio: AudioDirector,
	on_restart: Callable
) -> void:
	_player = player
	_weapons = weapons
	_audio = audio
	_on_restart = on_restart
	_touch = TouchControls.new()
	_root.add_child(_touch)
	_touch.setup(player.input_hub)
	_root.move_child(_end_panel, _root.get_child_count() - 1)


func hide_end_panel() -> void:
	if _end_panel != null:
		_end_panel.visible = false
	if _touch != null:
		_touch.visible = true


func _connect_events() -> void:
	EventBus.weapon_state_changed.connect(_on_weapon_state)
	EventBus.player_health_changed.connect(_on_health_changed)
	EventBus.grenade_count_changed.connect(_on_grenades_changed)
	EventBus.objective_updated.connect(_on_objective_updated)
	EventBus.hit_confirmed.connect(_on_hit_confirmed)
	EventBus.suppression_changed.connect(_on_suppression_changed)
	EventBus.player_damaged_from.connect(_on_player_damaged)
	EventBus.hud_message_requested.connect(_on_hud_message)
	EventBus.match_ended.connect(_on_match_ended)


func _build_overlays() -> void:
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.color = Color(0.0, 0.0, 0.0, 0.0)
	_root.add_child(_vignette)

	_damage_flash = ColorRect.new()
	_damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_flash.color = Color(0.68, 0.08, 0.08, 0.0)
	_root.add_child(_damage_flash)

	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair)
	_root.add_child(_crosshair)


func _draw_crosshair() -> void:
	var c: Vector2 = _crosshair.size * 0.5
	var g: float = _spread_px
	var l: float = 9.0
	var col: Color = Color(0.95, 0.96, 0.92, 0.85)
	_crosshair.draw_line(c + Vector2(-g - l, 0), c + Vector2(-g, 0), col, 2.0)
	_crosshair.draw_line(c + Vector2(g, 0), c + Vector2(g + l, 0), col, 2.0)
	_crosshair.draw_line(c + Vector2(0, -g - l), c + Vector2(0, -g), col, 2.0)
	_crosshair.draw_line(c + Vector2(0, g), c + Vector2(0, g + l), col, 2.0)
	if _hitmarker_timer > 0.0:
		var hc: Color = Color(1.0, 0.22, 0.18, 0.95) if _hitmarker_kill else Color(1, 1, 1, 0.92)
		var d1: float = 6.0
		var d2: float = 15.0
		_crosshair.draw_line(c + Vector2(-d2, -d2), c + Vector2(-d1, -d1), hc, 2.4)
		_crosshair.draw_line(c + Vector2(d1, -d1), c + Vector2(d2, -d2), hc, 2.4)
		_crosshair.draw_line(c + Vector2(-d2, d2), c + Vector2(-d1, d1), hc, 2.4)
		_crosshair.draw_line(c + Vector2(d1, d1), c + Vector2(d2, d2), hc, 2.4)


func _build_labels() -> void:
	_obj_label = _make_label(Vector2(0.5, 0.0), Vector2(-180, 14), Vector2(360, 28), 18)
	_obj_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_msg_label = _make_label(Vector2(0.5, 0.16), Vector2(-220, 0), Vector2(440, 32), 20)
	_msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg_label.modulate = Color(1.0, 0.88, 0.45)

	_hp_label = _make_label(Vector2(0.0, 0.0), Vector2(18, 16), Vector2(260, 30), 18)
	_grenade_label = _make_label(Vector2(0.0, 0.0), Vector2(18, 46), Vector2(240, 26), 15)
	_ammo_label = _make_label(Vector2(1.0, 0.0), Vector2(-290, 16), Vector2(270, 34), 19)
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_pause_btn = Button.new()
	_pause_btn.text = "RESTART"
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.anchor_left = 1.0
	_pause_btn.anchor_right = 1.0
	_pause_btn.offset_left = -104
	_pause_btn.offset_right = -14
	_pause_btn.offset_top = 54
	_pause_btn.offset_bottom = 86
	_pause_btn.pressed.connect(func() -> void: _restart_clicked())
	_root.add_child(_pause_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "SFX ON"
	_mute_btn.focus_mode = Control.FOCUS_NONE
	_mute_btn.anchor_left = 1.0
	_mute_btn.anchor_right = 1.0
	_mute_btn.offset_left = -194
	_mute_btn.offset_right = -112
	_mute_btn.offset_top = 54
	_mute_btn.offset_bottom = 86
	_mute_btn.pressed.connect(func() -> void: _toggle_mute())
	_root.add_child(_mute_btn)


func _build_end_panel() -> void:
	_end_panel = PanelContainer.new()
	_end_panel.anchor_left = 0.5
	_end_panel.anchor_right = 0.5
	_end_panel.anchor_top = 0.5
	_end_panel.anchor_bottom = 0.5
	_end_panel.offset_left = -190
	_end_panel.offset_right = 190
	_end_panel.offset_top = -120
	_end_panel.offset_bottom = 120
	_end_panel.visible = false
	_root.add_child(_end_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_end_panel.add_child(vbox)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 28)
	vbox.add_child(_end_title)

	_end_stats = Label.new()
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_end_stats)

	var retry: Button = Button.new()
	retry.text = "PLAY AGAIN"
	retry.custom_minimum_size = Vector2(180, 48)
	retry.pressed.connect(func() -> void: _restart_clicked())
	vbox.add_child(retry)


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
	hp: float, _max_hp: float, bandages: int, is_bleeding: bool, is_healing: bool
) -> void:
	var tag: String = " [HEAL]" if is_healing else (" [BLEED]" if is_bleeding else "")
	_hp_label.text = "HP %d  |  B %d%s" % [ceili(hp), bandages, tag]


func _on_grenades_changed(frag_count: int, smoke_count: int) -> void:
	_grenade_label.text = "FRAG %d  |  SMK %d" % [frag_count, smoke_count]


func _on_objective_updated(
	alive_enemies: int, total_enemies: int, phase_text: String, arty_ready: bool
) -> void:
	var arty_str: String = " | ARTY OK" if arty_ready else ""
	var done_count: int = total_enemies - alive_enemies
	_obj_label.text = "%s  (%d/%d)%s" % [phase_text, done_count, total_enemies, arty_str]


func _on_hit_confirmed(is_kill: bool, _is_headshot: bool) -> void:
	_hitmarker_kill = is_kill
	_hitmarker_timer = 0.22 if is_kill else 0.14


func _on_suppression_changed(actor: Node3D, amount: float) -> void:
	if actor == _player:
		_suppression = clampf(amount, 0.0, 1.0)


func _on_player_damaged(_origin: Vector3, amount: float) -> void:
	_damage_alpha = clampf(_damage_alpha + amount * 0.015, 0.18, 0.65)


func _on_hud_message(text: String, duration: float) -> void:
	_msg_label.text = text
	_msg_timer = maxf(0.4, duration)


func _on_match_ended(victory: bool, kills: int, headshots: int, elapsed_sec: float) -> void:
	if _touch != null:
		_touch.visible = false
	_end_title.text = "SECTOR CLEARED" if victory else "KIA"
	_end_stats.text = "Kills: %d  |  Headshots: %d  |  Time: %.1fs" % [
		kills, headshots, elapsed_sec
	]
	_end_panel.visible = true


func _restart_clicked() -> void:
	if _on_restart.is_valid():
		_on_restart.call()


func _toggle_mute() -> void:
	if _audio == null:
		return
	var next_muted: bool = not _audio.muted
	_audio.set_muted(next_muted)
	_mute_btn.text = "SFX OFF" if next_muted else "SFX ON"
