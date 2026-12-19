class_name TouchControls
extends Control

## Ergonomic mobile touch overlay: left floating virtual joystick, right
## swipe-look area, and translucent tactical action buttons wired to PlayerInput.

var _input_hub: PlayerInput
var _joy_finger: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _joy_knob: Vector2 = Vector2.ZERO
var _joy_radius: float = 68.0
var _look_finger: int = -1
var _look_last: Vector2 = Vector2.ZERO
var _ads_btn: Button
var _sprint_btn: Button
var _fire_btn: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_buttons()


func _draw() -> void:
	if _joy_finger >= 0:
		draw_arc(_joy_origin, _joy_radius, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, 0.36), 3.0)
		draw_circle(_joy_origin + _joy_knob, 26.0, Color(1.0, 1.0, 1.0, 0.42))
	else:
		var rest: Vector2 = Vector2(128.0, size.y - 135.0)
		draw_arc(rest, _joy_radius, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, 0.22), 2.0)
		draw_circle(rest, 22.0, Color(1.0, 1.0, 1.0, 0.16))


func _input(event: InputEvent) -> void:
	if _input_hub == null or not visible:
		return
	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_drag(event as InputEventScreenDrag)


func setup(input_hub: PlayerInput) -> void:
	_input_hub = input_hub


func _handle_touch(ev: InputEventScreenTouch) -> void:
	var half_x: float = size.x * 0.44
	if ev.pressed:
		if ev.position.x < half_x and _joy_finger == -1:
			_joy_finger = ev.index
			_joy_origin = ev.position
			_joy_knob = Vector2.ZERO
			queue_redraw()
		elif ev.position.x >= half_x and _look_finger == -1:
			if not _hits_button(ev.position):
				_look_finger = ev.index
				_look_last = ev.position
		return

	if ev.index == _joy_finger:
		_joy_finger = -1
		_joy_knob = Vector2.ZERO
		_input_hub.set_touch_move(Vector2.ZERO)
		queue_redraw()
	elif ev.index == _look_finger:
		_look_finger = -1


func _handle_drag(ev: InputEventScreenDrag) -> void:
	if ev.index == _joy_finger:
		var offset: Vector2 = ev.position - _joy_origin
		if offset.length() > _joy_radius:
			offset = offset.normalized() * _joy_radius
		_joy_knob = offset
		_input_hub.set_touch_move(Vector2(offset.x / _joy_radius, -offset.y / _joy_radius))
		queue_redraw()
	elif ev.index == _look_finger:
		var delta: Vector2 = ev.position - _look_last
		_look_last = ev.position
		_input_hub.add_touch_look(delta)


func _hits_button(pos: Vector2) -> bool:
	for child in get_children():
		if child is Button and (child as Button).get_global_rect().has_point(pos):
			return true
	return false


func _build_buttons() -> void:
	_fire_btn = _make_btn("FIRE", Vector2(1.0, 1.0), Vector2(-132, -138), Vector2(96, 96))
	_fire_btn.button_down.connect(func() -> void: _set_fire(true))
	_fire_btn.button_up.connect(func() -> void: _set_fire(false))

	_ads_btn = _make_btn("ADS", Vector2(1.0, 1.0), Vector2(-232, -118), Vector2(78, 70))
	_ads_btn.pressed.connect(func() -> void: _toggle_ads())

	var reload_btn: Button = _make_btn(
		"R", Vector2(1.0, 1.0), Vector2(-114, -242), Vector2(68, 60)
	)
	reload_btn.pressed.connect(func() -> void: _trigger("trigger_reload"))

	var crouch_btn: Button = _make_btn(
		"CR", Vector2(1.0, 1.0), Vector2(-226, -206), Vector2(66, 56)
	)
	crouch_btn.pressed.connect(func() -> void: _trigger("trigger_crouch"))

	var prone_btn: Button = _make_btn(
		"PR", Vector2(1.0, 1.0), Vector2(-304, -206), Vector2(66, 56)
	)
	prone_btn.pressed.connect(func() -> void: _trigger("trigger_prone"))

	var wpn_btn: Button = _make_btn("WPN", Vector2(1.0, 1.0), Vector2(-114, -314), Vector2(68, 54))
	wpn_btn.pressed.connect(func() -> void: _trigger("trigger_cycle_weapon"))

	var grn_btn: Button = _make_btn("GRN", Vector2(1.0, 1.0), Vector2(-226, -278), Vector2(66, 54))
	grn_btn.pressed.connect(func() -> void: _trigger("trigger_frag"))

	var heal_btn: Button = _make_btn(
		"HEAL", Vector2(1.0, 1.0), Vector2(-304, -278), Vector2(66, 54)
	)
	heal_btn.pressed.connect(func() -> void: _trigger("trigger_heal"))

	var arty_btn: Button = _make_btn(
		"ARTY", Vector2(1.0, 1.0), Vector2(-114, -384), Vector2(68, 50)
	)
	arty_btn.pressed.connect(func() -> void: _trigger("trigger_artillery"))

	_sprint_btn = _make_btn("SPR", Vector2(0.0, 1.0), Vector2(24, -264), Vector2(68, 52))
	_sprint_btn.button_down.connect(func() -> void: _set_sprint(true))
	_sprint_btn.button_up.connect(func() -> void: _set_sprint(false))

	var lean_l: Button = _make_btn("◀", Vector2(0.0, 1.0), Vector2(24, -330), Vector2(56, 50))
	lean_l.button_down.connect(func() -> void: _set_lean(-1.0))
	lean_l.button_up.connect(func() -> void: _set_lean(0.0))

	var lean_r: Button = _make_btn("▶", Vector2(0.0, 1.0), Vector2(90, -330), Vector2(56, 50))
	lean_r.button_down.connect(func() -> void: _set_lean(1.0))
	lean_r.button_up.connect(func() -> void: _set_lean(0.0))


func _make_btn(
	label: String, anchor: Vector2, offset: Vector2, btn_size: Vector2
) -> Button:
	var btn: Button = Button.new()
	btn.text = label
	btn.focus_mode = Control.FOCUS_NONE
	btn.anchor_left = anchor.x
	btn.anchor_right = anchor.x
	btn.anchor_top = anchor.y
	btn.anchor_bottom = anchor.y
	btn.offset_left = offset.x
	btn.offset_top = offset.y
	btn.offset_right = offset.x + btn_size.x
	btn.offset_bottom = offset.y + btn_size.y
	btn.modulate = Color(1.0, 1.0, 1.0, 0.72)
	add_child(btn)
	return btn


func _set_fire(held: bool) -> void:
	if _input_hub != null:
		_input_hub.set_touch_fire(held)


func _toggle_ads() -> void:
	if _input_hub != null:
		_input_hub.toggle_touch_ads()


func _set_sprint(held: bool) -> void:
	if _input_hub != null:
		_input_hub.set_touch_sprint(held)


func _set_lean(val: float) -> void:
	if _input_hub != null:
		_input_hub.set_touch_lean(val)


func _trigger(method_name: String) -> void:
	if _input_hub != null and _input_hub.has_method(method_name):
		_input_hub.call(method_name)
