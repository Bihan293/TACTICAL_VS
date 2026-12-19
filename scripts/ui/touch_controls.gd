class_name TouchControls
extends Control

## Custom-drawn multi-touch tactical FPS controls modeled on proven Android
## layout geometry: safe-area clamped, full simultaneous multi-touch tracking
## (joystick + look + fire + lean/crouch), glowing state feedback and crisp
## translucent glass styling with zero default gray Godot Button widgets.

const JOY_RADIUS: float = 76.0
const FIRE_RADIUS: float = 64.0
const SMALL_RADIUS: float = 34.0
const PAD: float = 16.0

const LABELS: Dictionary = {
	"fire": "FIRE",
	"ads": "ADS",
	"reload": "R",
	"crouch": "CR",
	"prone": "PR",
	"weapon": "WPN",
	"frag": "GRN",
	"smoke": "SMK",
	"heal": "HEAL",
	"arty": "ARTY",
	"sprint": "SPR",
	"lean_l": "<",
	"lean_r": ">",
	"mode": "MODE",
}

var _input_hub: PlayerInput
var _joy_touch: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _joy_value: Vector2 = Vector2.ZERO
var _look_touch: int = -1
var _look_last: Vector2 = Vector2.ZERO
var _button_touches: Dictionary = {}
var _active: Dictionary = {}
var _ads_on: bool = false
var _layout: Dictionary = {}
var _font: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process_input(true)
	_font = ThemeDB.fallback_font
	resized.connect(_rebuild_layout)
	_rebuild_layout()


func _draw() -> void:
	if _layout.is_empty():
		_rebuild_layout()
	var joy_rest: Vector2 = _layout.get("joy", Vector2(120.0, 580.0)) as Vector2
	var joy_center: Vector2 = _joy_origin if _joy_touch >= 0 else joy_rest
	var joy_knob: Vector2 = joy_center + Vector2(_joy_value.x, -_joy_value.y) * JOY_RADIUS * 0.72
	draw_circle(joy_center, JOY_RADIUS, Color(0.06, 0.08, 0.10, 0.34))
	draw_arc(joy_center, JOY_RADIUS, 0.0, TAU, 36, Color(0.92, 0.94, 0.90, 0.42), 2.5)
	draw_circle(joy_knob, 28.0, Color(0.95, 0.96, 0.92, 0.46 if _joy_touch >= 0 else 0.28))
	draw_arc(joy_knob, 28.0, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.65), 1.8)

	for id_key in LABELS.keys():
		var id: String = str(id_key)
		if not _layout.has(id):
			continue
		var center: Vector2 = _layout[id] as Vector2
		var radius: float = button_radius(id)
		var is_on: bool = bool(_active.get(id, false)) or (id == "ads" and _ads_on)
		_draw_button(center, radius, str(LABELS[id]), id == "fire", is_on)


func _input(event: InputEvent) -> void:
	if _input_hub == null or not visible:
		return
	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_drag(event as InputEventScreenDrag)


func setup(input_hub: PlayerInput) -> void:
	_input_hub = input_hub
	_rebuild_layout()


func button_radius(id: String) -> float:
	if id == "fire":
		return FIRE_RADIUS
	if id == "ads":
		return 44.0
	return SMALL_RADIUS


func get_layout_snapshot(view_size: Vector2) -> Dictionary:
	return compute_layout(view_size, Rect2(Vector2.ZERO, view_size))


func compute_layout(view_size: Vector2, safe: Rect2) -> Dictionary:
	var left: float = safe.position.x + PAD
	var right: float = safe.position.x + safe.size.x - PAD
	var bottom: float = safe.position.y + safe.size.y - PAD
	if safe.size.x < 100.0 or safe.size.y < 100.0:
		left = PAD
		right = view_size.x - PAD
		bottom = view_size.y - PAD

	return {
		"joy": Vector2(left + JOY_RADIUS + 20.0, bottom - JOY_RADIUS - 16.0),
		"sprint": Vector2(left + 44.0, bottom - 228.0),
		"lean_l": Vector2(left + 44.0, bottom - 310.0),
		"lean_r": Vector2(left + 126.0, bottom - 310.0),
		"fire": Vector2(right - FIRE_RADIUS - 14.0, bottom - FIRE_RADIUS - 18.0),
		"ads": Vector2(right - 196.0, bottom - 68.0),
		"reload": Vector2(right - 66.0, bottom - 208.0),
		"crouch": Vector2(right - 186.0, bottom - 166.0),
		"prone": Vector2(right - 270.0, bottom - 166.0),
		"weapon": Vector2(right - 66.0, bottom - 290.0),
		"mode": Vector2(right - 150.0, bottom - 290.0),
		"frag": Vector2(right - 234.0, bottom - 252.0),
		"smoke": Vector2(right - 316.0, bottom - 252.0),
		"heal": Vector2(right - 234.0, bottom - 332.0),
		"arty": Vector2(right - 66.0, bottom - 372.0),
	}


func _rebuild_layout() -> void:
	var view: Vector2 = size
	if view.x < 100.0 or view.y < 100.0:
		view = get_viewport_rect().size
	var safe: Rect2 = _safe_rect(view)
	_layout = compute_layout(view, safe)
	queue_redraw()


func _safe_rect(view_size: Vector2) -> Rect2:
	var screen: Vector2 = Vector2(DisplayServer.screen_get_size())
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if screen.x <= 1.0 or screen.y <= 1.0 or safe.size.x <= 0 or safe.size.y <= 0:
		return Rect2(Vector2.ZERO, view_size)
	var scale_v: Vector2 = Vector2(view_size.x / screen.x, view_size.y / screen.y)
	return Rect2(Vector2(safe.position) * scale_v, Vector2(safe.size) * scale_v)


func _draw_button(
	center: Vector2, radius: float, label: String, is_fire: bool, is_on: bool
) -> void:
	var fill: Color = Color(0.06, 0.08, 0.10, 0.42)
	var rim: Color = Color(0.92, 0.94, 0.90, 0.48)
	if is_fire:
		fill = Color(0.58, 0.14, 0.12, 0.62 if is_on else 0.44)
		rim = Color(1.0, 0.45, 0.36, 0.88 if is_on else 0.64)
	elif is_on:
		fill = Color(0.92, 0.66, 0.22, 0.56)
		rim = Color(1.0, 0.88, 0.48, 0.95)
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 28, rim, 2.6 if is_on else 1.8)
	if _font != null:
		var fsize: int = 18 if is_fire else 14
		var tsize: Vector2 = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		draw_string(
			_font,
			center + Vector2(-tsize.x * 0.5, fsize * 0.36),
			label,
			HORIZONTAL_ALIGNMENT_CENTER,
			-1,
			fsize,
			Color(0.98, 0.98, 0.96, 0.96)
		)


func _hit_button(pos: Vector2) -> String:
	for id_key in LABELS.keys():
		var id: String = str(id_key)
		if not _layout.has(id):
			continue
		var center: Vector2 = _layout[id] as Vector2
		if pos.distance_to(center) <= button_radius(id) + 10.0:
			return id
	return ""


func _handle_touch(ev: InputEventScreenTouch) -> void:
	if _layout.is_empty():
		_rebuild_layout()
	if ev.pressed:
		var btn_id: String = _hit_button(ev.position)
		if btn_id != "":
			_button_touches[ev.index] = btn_id
			_active[btn_id] = true
			_on_button_down(btn_id)
			queue_redraw()
			return
		var half_x: float = size.x * 0.42
		if ev.position.x < half_x and _joy_touch == -1:
			_joy_touch = ev.index
			_joy_origin = ev.position
			_joy_value = Vector2.ZERO
			queue_redraw()
		elif ev.position.x >= half_x and _look_touch == -1:
			_look_touch = ev.index
			_look_last = ev.position
		return

	if _button_touches.has(ev.index):
		var released_id: String = str(_button_touches[ev.index])
		_button_touches.erase(ev.index)
		_active.erase(released_id)
		_on_button_up(released_id)
		queue_redraw()
	elif ev.index == _joy_touch:
		_joy_touch = -1
		_joy_value = Vector2.ZERO
		_input_hub.set_touch_move(Vector2.ZERO)
		queue_redraw()
	elif ev.index == _look_touch:
		_look_touch = -1


func _handle_drag(ev: InputEventScreenDrag) -> void:
	if ev.index == _joy_touch:
		var offset: Vector2 = ev.position - _joy_origin
		var max_r: float = JOY_RADIUS * 0.85
		if offset.length() > max_r:
			offset = offset.normalized() * max_r
		_joy_value = Vector2(offset.x / max_r, -offset.y / max_r)
		_input_hub.set_touch_move(_joy_value)
		queue_redraw()
	elif ev.index == _look_touch:
		var delta: Vector2 = ev.position - _look_last
		_look_last = ev.position
		_input_hub.add_touch_look(delta)


func _on_button_down(id: String) -> void:
	match id:
		"fire":
			_input_hub.set_touch_fire(true)
		"ads":
			_ads_on = not _ads_on
			_input_hub.set_touch_ads(_ads_on)
		"sprint":
			_input_hub.set_touch_sprint(true)
		"lean_l":
			_input_hub.set_touch_lean(-1.0)
		"lean_r":
			_input_hub.set_touch_lean(1.0)
		"reload":
			_input_hub.trigger_reload()
		"crouch":
			_input_hub.trigger_crouch()
		"prone":
			_input_hub.trigger_prone()
		"weapon":
			_input_hub.trigger_cycle_weapon()
		"mode":
			_input_hub.fire_mode_pressed = true
		"frag":
			_input_hub.trigger_frag()
		"smoke":
			_input_hub.throw_smoke_pressed = true
		"heal":
			_input_hub.trigger_heal()
		"arty":
			_input_hub.trigger_artillery()


func _on_button_up(id: String) -> void:
	match id:
		"fire":
			_input_hub.set_touch_fire(false)
		"sprint":
			_input_hub.set_touch_sprint(false)
		"lean_l", "lean_r":
			_input_hub.set_touch_lean(0.0)
