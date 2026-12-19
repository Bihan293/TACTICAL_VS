class_name MainMenu
extends CanvasLayer

## Clean dark military main menu over the live orbiting 3D map camera.
## Includes PLAY, QUICK DEPLOY and persisted SETTINGS drawer.

var _config: MatchConfig
var _on_play: Callable
var _on_quick_deploy: Callable
var _on_settings_changed: Callable
var _root: Control
var _settings_panel: PanelContainer
var _sens_val: Label
var _fov_val: Label
var _hud_val: Label
var _qual_btn: Button
var _mute_btn: Button
var _inv_btn: Button


func _ready() -> void:
	layer = 4
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_build_hero()
	_build_settings_panel()


func setup(
	config: MatchConfig, on_play: Callable, on_quick_deploy: Callable, on_settings_changed: Callable
) -> void:
	_config = config
	_on_play = on_play
	_on_quick_deploy = on_quick_deploy
	_on_settings_changed = on_settings_changed
	_sync_settings_ui()


func _build_hero() -> void:
	var shade: ColorRect = ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.04, 0.05, 0.48)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)

	var left_bar: PanelContainer = PanelContainer.new()
	left_bar.anchor_top = 0.5
	left_bar.anchor_bottom = 0.5
	left_bar.offset_left = 48.0
	left_bar.offset_right = 410.0
	left_bar.offset_top = -175.0
	left_bar.offset_bottom = 175.0
	left_bar.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.06, 0.08, 0.84)))
	_root.add_child(left_bar)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	left_bar.add_child(box)

	var title: Label = Label.new()
	title.text = "TACTICAL VS"
	title.add_theme_font_size_override("font_size", 40)
	title.modulate = Color(0.96, 0.94, 0.88)
	box.add_child(title)

	var sub: Label = Label.new()
	sub.text = "MOBILE SQUAD SIMULATOR"
	sub.add_theme_font_size_override("font_size", 14)
	sub.modulate = Color(0.86, 0.68, 0.28)
	box.add_child(sub)

	var play_btn: Button = _make_btn("PLAY", Color(0.68, 0.48, 0.14))
	play_btn.pressed.connect(func() -> void: _call_cb(_on_play))
	box.add_child(play_btn)

	var quick_btn: Button = _make_btn("QUICK DEPLOY", Color(0.18, 0.26, 0.20))
	quick_btn.pressed.connect(func() -> void: _call_cb(_on_quick_deploy))
	box.add_child(quick_btn)

	var set_btn: Button = _make_btn("SETTINGS", Color(0.14, 0.16, 0.20))
	set_btn.pressed.connect(func() -> void: _toggle_settings())
	box.add_child(set_btn)

	var ver: Label = Label.new()
	ver.text = "v0.4 CHERNOVODSK 480m"
	ver.add_theme_font_size_override("font_size", 12)
	ver.modulate = Color(0.7, 0.72, 0.75, 0.7)
	box.add_child(ver)


func _build_settings_panel() -> void:
	_settings_panel = PanelContainer.new()
	_settings_panel.anchor_left = 1.0
	_settings_panel.anchor_right = 1.0
	_settings_panel.anchor_top = 0.5
	_settings_panel.anchor_bottom = 0.5
	_settings_panel.offset_left = -430.0
	_settings_panel.offset_right = -44.0
	_settings_panel.offset_top = -195.0
	_settings_panel.offset_bottom = 195.0
	_settings_panel.visible = false
	var set_style: StyleBoxFlat = _panel_style(Color(0.05, 0.06, 0.08, 0.92))
	_settings_panel.add_theme_stylebox_override("panel", set_style)
	_root.add_child(_settings_panel)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_settings_panel.add_child(box)

	var hdr: Label = Label.new()
	hdr.text = "SETTINGS"
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.modulate = Color(0.92, 0.78, 0.36)
	box.add_child(hdr)

	_sens_val = _add_stepper(box, "SENSITIVITY", -1, 1, _step_sens)
	_fov_val = _add_stepper(box, "CAMERA FOV", -1, 1, _step_fov)
	_hud_val = _add_stepper(box, "HUD SCALE", -1, 1, _step_hud)

	_qual_btn = _make_btn("GRAPHICS: BALANCED", Color(0.16, 0.19, 0.22))
	_qual_btn.pressed.connect(func() -> void: _cycle_quality())
	box.add_child(_qual_btn)

	_inv_btn = _make_btn("INVERT Y: OFF", Color(0.16, 0.19, 0.22))
	_inv_btn.pressed.connect(func() -> void: _toggle_invert())
	box.add_child(_inv_btn)

	_mute_btn = _make_btn("AUDIO: ON", Color(0.16, 0.19, 0.22))
	_mute_btn.pressed.connect(func() -> void: _toggle_mute())
	box.add_child(_mute_btn)

	var close_btn: Button = _make_btn("CLOSE", Color(0.28, 0.18, 0.16))
	close_btn.pressed.connect(func() -> void: _settings_panel.visible = false)
	box.add_child(close_btn)


func _add_stepper(
	parent: VBoxContainer, title: String, _d_minus: int, _d_plus: int, handler: Callable
) -> Label:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var lbl: Label = Label.new()
	lbl.text = title
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var minus: Button = Button.new()
	minus.text = " - "
	minus.custom_minimum_size = Vector2(46, 40)
	minus.pressed.connect(func() -> void: handler.call(-1))
	row.add_child(minus)
	var val: Label = Label.new()
	val.custom_minimum_size = Vector2(62, 32)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(val)
	var plus: Button = Button.new()
	plus.text = " + "
	plus.custom_minimum_size = Vector2(46, 40)
	plus.pressed.connect(func() -> void: handler.call(1))
	row.add_child(plus)
	return val


func _step_sens(dir: int) -> void:
	_config.sensitivity = clampf(_config.sensitivity + float(dir) * 0.0008, 0.0018, 0.012)
	_save_and_sync()


func _step_fov(dir: int) -> void:
	_config.base_fov = clampf(_config.base_fov + float(dir) * 2.0, 64.0, 90.0)
	_save_and_sync()


func _step_hud(dir: int) -> void:
	_config.hud_scale = clampf(_config.hud_scale + float(dir) * 0.05, 0.80, 1.25)
	_save_and_sync()


func _cycle_quality() -> void:
	_config.quality = ((int(_config.quality) + 1) % 4) as MatchConfig.Quality
	_save_and_sync()


func _toggle_invert() -> void:
	_config.invert_y = not _config.invert_y
	_save_and_sync()


func _toggle_mute() -> void:
	_config.muted = not _config.muted
	_save_and_sync()


func _save_and_sync() -> void:
	_config.save_settings()
	_sync_settings_ui()
	_call_cb(_on_settings_changed)


func _sync_settings_ui() -> void:
	if _config == null:
		return
	_sens_val.text = "%.1f" % (_config.sensitivity * 1000.0)
	_fov_val.text = "%d" % int(_config.base_fov)
	_hud_val.text = "%d%%" % int(round(_config.hud_scale * 100.0))
	var qname: String = _config.quality_name()
	if _config.quality == MatchConfig.Quality.POTATO:
		_qual_btn.text = "GRAPHICS: POTATO (A32 60FPS)"
	else:
		_qual_btn.text = "GRAPHICS: %s" % qname
	_inv_btn.text = "INVERT Y: %s" % ("ON" if _config.invert_y else "OFF")
	_mute_btn.text = "AUDIO: %s" % ("OFF" if _config.muted else "ON")


func _toggle_settings() -> void:
	_settings_panel.visible = not _settings_panel.visible


func _make_btn(label: String, bg: Color) -> Button:
	var btn: Button = Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(0, 48)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", _panel_style(bg))
	btn.add_theme_stylebox_override("hover", _panel_style(bg.lightened(0.14)))
	btn.add_theme_stylebox_override("pressed", _panel_style(bg.lightened(0.24)))
	return btn


func _panel_style(col: Color) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = col
	s.border_width_left = 1
	s.border_width_right = 1
	s.border_width_top = 1
	s.border_width_bottom = 1
	s.border_color = Color(0.75, 0.72, 0.62, 0.35)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	s.corner_radius_top_left = 4
	s.corner_radius_top_right = 4
	s.corner_radius_bottom_left = 4
	s.corner_radius_bottom_right = 4
	return s


func _call_cb(cb: Callable) -> void:
	if cb.is_valid():
		cb.call()
