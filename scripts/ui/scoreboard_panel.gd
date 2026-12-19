class_name ScoreboardPanel
extends PanelContainer

## Compact touch-friendly dual-team scoreboard (opened via TAB key or HUD button).
## Displays BLUE & RED tickets, Nick/Role, Kills, Deaths, Assists, Score,
## Captures and Alive/Dead status with the player's row highlighted.

var _on_close: Callable
var _data_provider: Callable
var _tickets_lbl: Label
var _blue_list: VBoxContainer
var _red_list: VBoxContainer
var _refresh_timer: float = 0.0


func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -460.0
	offset_right = 460.0
	offset_top = -245.0
	offset_bottom = 245.0
	visible = false
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.07, 0.94)
	sb.border_color = Color(0.68, 0.62, 0.42, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	add_theme_stylebox_override("panel", sb)
	_build_ui()


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_timer += delta
	if _refresh_timer >= 0.35:
		_refresh_timer = 0.0
		refresh()


func setup(data_provider: Callable, on_close: Callable) -> void:
	_data_provider = data_provider
	_on_close = on_close


func toggle() -> void:
	visible = not visible
	if visible:
		_refresh_timer = 0.0
		refresh()


func refresh() -> void:
	if not _data_provider.is_valid():
		return
	var data: Dictionary = _data_provider.call() as Dictionary
	var b_tkt: int = int(data.get("blue_tickets", 0))
	var r_tkt: int = int(data.get("red_tickets", 0))
	var blue_rows: Array = data.get("blue", []) as Array
	var red_rows: Array = data.get("red", []) as Array
	_tickets_lbl.text = (
		"BLUE %d (%d)   //   RED %d (%d)"
		% [b_tkt, blue_rows.size(), r_tkt, red_rows.size()]
	)
	_fill_team(_blue_list, blue_rows, Color(0.28, 0.66, 1.0))
	_fill_team(_red_list, red_rows, Color(0.95, 0.32, 0.26))


func _build_ui() -> void:
	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var hdr: HBoxContainer = HBoxContainer.new()
	var title: Label = Label.new()
	title.text = "SCOREBOARD"
	title.add_theme_font_size_override("font_size", 22)
	title.modulate = Color(0.96, 0.84, 0.42)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	_tickets_lbl = Label.new()
	_tickets_lbl.text = "BLUE 300   //   RED 300"
	_tickets_lbl.add_theme_font_size_override("font_size", 18)
	_tickets_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tickets_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_child(_tickets_lbl)

	var close_btn: Button = Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(96, 38)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(func() -> void: _handle_close())
	hdr.add_child(close_btn)
	root.add_child(hdr)

	var cols: HBoxContainer = HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	root.add_child(cols)

	_blue_list = _make_team_col(cols, "BLUE TEAM", Color(0.28, 0.66, 1.0))
	_red_list = _make_team_col(cols, "RED TEAM", Color(0.95, 0.32, 0.26))


func _make_team_col(parent: HBoxContainer, title: String, col: Color) -> VBoxContainer:
	var outer: VBoxContainer = VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 4)
	parent.add_child(outer)

	var t_lbl: Label = Label.new()
	t_lbl.text = title
	t_lbl.add_theme_font_size_override("font_size", 15)
	t_lbl.modulate = col
	outer.add_child(t_lbl)

	var hdr_col: Color = Color(0.7, 0.72, 0.7)
	outer.add_child(_make_row("CALLSIGN", "RL", "K", "D", "A", "PTS", "CAP", "ST", hdr_col))

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)

	var list: VBoxContainer = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 3)
	scroll.add_child(list)
	return list


func _fill_team(list: VBoxContainer, rows: Array, team_col: Color) -> void:
	for child in list.get_children():
		child.queue_free()
	for item in rows:
		var r: Dictionary = item as Dictionary
		var is_player: bool = bool(r.get("is_player", false))
		var alive: bool = bool(r.get("alive", false))
		var base_col: Color = team_col.lightened(0.45) if alive else Color(0.55, 0.55, 0.55)
		var col: Color = Color(1.0, 0.88, 0.40) if is_player else base_col
		var st_txt: String = "OK" if alive else "KIA"
		var row: Control = _make_row(
			str(r.get("name", "BOT")),
			str(r.get("role", "RIF")),
			str(int(r.get("kills", 0))),
			str(int(r.get("deaths", 0))),
			str(int(r.get("assists", 0))),
			str(int(r.get("score", 0))),
			str(int(r.get("captures", 0))),
			st_txt,
			col
		)
		list.add_child(row)


func _make_row(
	n_s: String,
	rl_s: String,
	k_s: String,
	d_s: String,
	a_s: String,
	pts_s: String,
	cap_s: String,
	st_s: String,
	col: Color
) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var widths: Array[int] = [126, 38, 32, 32, 32, 48, 38, 38]
	var vals: Array[String] = [n_s, rl_s, k_s, d_s, a_s, pts_s, cap_s, st_s]
	for i in range(vals.size()):
		var lbl: Label = Label.new()
		lbl.text = vals[i]
		lbl.custom_minimum_size = Vector2(widths[i], 20)
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.modulate = col
		if i >= 2:
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(lbl)
	return row


func _handle_close() -> void:
	visible = false
	if _on_close.is_valid():
		_on_close.call()
