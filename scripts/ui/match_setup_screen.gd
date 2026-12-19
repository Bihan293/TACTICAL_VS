class_name MatchSetupScreen
extends CanvasLayer

## Pre-match tactical briefing screen for SECTOR VALLEY (180x180m): choose
## Mode (CONQUEST / SKIRMISH / DEFENSE), Hostile/Ally bot counts, Time of Day
## and Difficulty before loading into the live Deploy Map.

var _config: MatchConfig
var _on_back: Callable
var _on_start: Callable
var _root: Control
var _map_lbl: Label
var _map_desc: Label
var _mode_btn: Button
var _enemy_btn: Button
var _ally_btn: Button
var _time_btn: Button
var _diff_btn: Button


func _ready() -> void:
	layer = 4
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_build_ui()


func setup(config: MatchConfig, on_back: Callable, on_start: Callable) -> void:
	_config = config
	_on_back = on_back
	_on_start = on_start
	_refresh()


func _build_ui() -> void:
	var shade: ColorRect = ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.04, 0.05, 0.68)
	_root.add_child(shade)

	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -310.0
	panel.offset_right = 310.0
	panel.offset_top = -230.0
	panel.offset_bottom = 230.0
	panel.add_theme_stylebox_override("panel", _style(Color(0.05, 0.06, 0.08, 0.92)))
	_root.add_child(panel)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var title: Label = Label.new()
	title.text = "OPERATION SETUP"
	title.add_theme_font_size_override("font_size", 26)
	title.modulate = Color(0.92, 0.76, 0.32)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_map_lbl = Label.new()
	_map_lbl.text = "CHERNOVODSK VALLEY  (480x480m)"
	_map_lbl.add_theme_font_size_override("font_size", 18)
	_map_lbl.modulate = Color(0.96, 0.96, 0.92)
	_map_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_map_lbl)

	_map_desc = Label.new()
	_map_desc.add_theme_font_size_override("font_size", 13)
	_map_desc.modulate = Color(0.76, 0.78, 0.80)
	_map_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_map_desc)

	_mode_btn = _add_row_btn(box, func() -> void: _cycle_mode())
	_enemy_btn = _add_row_btn(box, func() -> void: _cycle_enemies())
	_ally_btn = _add_row_btn(box, func() -> void: _cycle_allies())
	_time_btn = _add_row_btn(box, func() -> void: _cycle_time())
	_diff_btn = _add_row_btn(box, func() -> void: _cycle_diff())

	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	box.add_child(footer)

	var back_btn: Button = _styled_btn("BACK", Color(0.18, 0.19, 0.22))
	back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_btn.pressed.connect(func() -> void: _call_cb(_on_back))
	footer.add_child(back_btn)

	var start_btn: Button = _styled_btn("START OPERATION", Color(0.68, 0.48, 0.14))
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_btn.pressed.connect(func() -> void: _call_cb(_on_start))
	footer.add_child(start_btn)


func _add_row_btn(parent: VBoxContainer, on_click: Callable) -> Button:
	var btn: Button = _styled_btn("", Color(0.13, 0.16, 0.19))
	btn.pressed.connect(on_click)
	parent.add_child(btn)
	return btn


func _styled_btn(label: String, bg: Color) -> Button:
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
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.corner_radius_top_left = 4
	s.corner_radius_top_right = 4
	s.corner_radius_bottom_left = 4
	s.corner_radius_bottom_right = 4
	return s


func _cycle_mode() -> void:
	_config.game_mode = ((int(_config.game_mode) + 1) % 3) as MatchConfig.GameMode
	_refresh()


func _cycle_enemies() -> void:
	var counts: Array[int] = [8, 12, 16, 24, 32]
	var idx: int = counts.find(_config.enemy_count)
	_config.enemy_count = counts[(idx + 1) % counts.size()]
	_refresh()


func _cycle_allies() -> void:
	var counts: Array[int] = [7, 11, 15, 23, 31]
	var idx: int = counts.find(_config.ally_count)
	_config.ally_count = counts[(idx + 1) % counts.size()]
	_refresh()


func _cycle_time() -> void:
	_config.time_of_day = ((int(_config.time_of_day) + 1) % 3) as MatchConfig.TimeOfDay
	_refresh()


func _cycle_diff() -> void:
	_config.difficulty = ((int(_config.difficulty) + 1) % 3) as MatchConfig.Difficulty
	_refresh()


func _refresh() -> void:
	if _config == null:
		return
	var map_def: Dictionary = MapConfigs.get_map()
	_map_desc.text = str(map_def.get("desc", ""))
	_mode_btn.text = "MODE:  %s" % _config.mode_name()
	_enemy_btn.text = "RED TEAM (HOSTILES):  %d" % _config.enemy_count
	_ally_btn.text = "BLUE ALLIES (+YOU = %d):  %d" % [_config.ally_count + 1, _config.ally_count]
	_time_btn.text = "TIME OF DAY:  %s" % _config.time_name()
	_diff_btn.text = "DIFFICULTY:  %s" % _config.difficulty_name()


func _call_cb(cb: Callable) -> void:
	if cb.is_valid():
		cb.call()
