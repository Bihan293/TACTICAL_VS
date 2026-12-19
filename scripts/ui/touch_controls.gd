class_name TouchControls
extends Control

## Custom-drawn multi-touch tactical FPS controls: safe-area clamped, one-thumb
## auto-sprint joystick (>85% forward push + optional LOCK toggle), two clear
## stance buttons (Up: Prone->Crouch->Stand->Jump, Down: Stand->Crouch->Prone),
## plus compact TAB scoreboard and KIT loadout buttons with zero overlap.

const JOY_RADIUS: float = 76.0
const FIRE_RADIUS: float = 64.0
const SMALL_RADIUS: float = 30.0
const PAD: float = 16.0

const LABELS: Dictionary = {
	"fire": "FIRE",
	"ads": "ADS",
	"reload": "R",
	"stance_up": "UP",
	"stance_down": "DN",
	"weapon": "WPN",
	"frag": "GRN",
	"smoke": "SMK",
	"heal": "HEAL",
	"arty": "ARTY",
	"lock": "LOCK",
	"lean_l": "<",
	"lean_r": ">",
	"mode": "MODE",
	"map": "MAP",
	"tab": "TAB",
	"kit": "KIT",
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
var _hud_scale: float = 1.0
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
	var joy_r: float = JOY_RADIUS * _hud_scale
	var joy_rest: Vector2 = _layout.get("joy", Vector2(120.0, 580.0)) as Vector2
	var joy_center: Vector2 = _joy_origin if _joy_touch >= 0 else joy_rest
	var joy_knob: Vector2 = joy_center + Vector2(_joy_value.x, -_joy_value.y) * joy_r * 0.72
	var sprint_lit: bool = (
		_joy_value.y > PlayerInput.AUTO_SPRINT_THRESHOLD
		or (_input_hub != null and _input_hub.sprint_lock_active)
	)
	draw_circle(joy_center, joy_r, Color(0.06, 0.08, 0.10, 0.34))
	draw_arc(joy_center, joy_r, 0.0, TAU, 36, Color(0.92, 0.94, 0.90, 0.42), 2.5)
	# Auto-sprint forward threshold arc (85%+)
	var spr_col: Color = (
		Color(1.0, 0.78, 0.24, 0.92) if sprint_lit else Color(0.68, 0.86, 0.72, 0.42)
	)
	draw_arc(joy_center, joy_r * 0.85, -PI * 0.72, -PI * 0.28, 16, spr_col, 3.0)
	var knob_a: float = 0.50 if _joy_touch >= 0 else 0.28
	var knob_col: Color = (
		Color(1.0, 0.84, 0.32, knob_a) if sprint_lit else Color(0.95, 0.96, 0.92, knob_a)
	)
	draw_circle(joy_knob, 25.0 * _hud_scale, knob_col)
	draw_arc(joy_knob, 25.0 * _hud_scale, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.65), 1.8)
	if _font != null:
		var s_size: int = int(round(10.0 * _hud_scale))
		draw_string(
			_font,
			joy_center + Vector2(-12.0 * _hud_scale, -joy_r - 5.0 * _hud_scale),
			"RUN",
			HORIZONTAL_ALIGNMENT_CENTER,
			-1,
			s_size,
			spr_col
		)

	for id_key in LABELS.keys():
		var id: String = str(id_key)
		if not _layout.has(id):
			continue
		var center: Vector2 = _layout[id] as Vector2
		var radius: float = button_radius(id)
		var is_on: bool = (
			bool(_active.get(id, false))
			or (id == "ads" and _ads_on)
			or (id == "lock" and _input_hub != null and _input_hub.sprint_lock_active)
		)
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


func set_hud_scale(scale_val: float) -> void:
	_hud_scale = clampf(scale_val, 0.80, 1.25)
	_rebuild_layout()


func reset_touch_state() -> void:
	_joy_touch = -1
	_look_touch = -1
	_button_touches.clear()
	_active.clear()
	_joy_value = Vector2.ZERO
	_ads_on = false
	if _input_hub != null:
		_input_hub.clear_held()
	queue_redraw()


func button_radius(id: String) -> float:
	if id == "fire":
		return FIRE_RADIUS * _hud_scale
	if id == "ads":
		return 44.0 * _hud_scale
	if id == "stance_up" or id == "stance_down":
		return 34.0 * _hud_scale
	if id == "reload" or id == "weapon" or id == "mode" or id == "frag" or id == "smoke":
		return 32.0 * _hud_scale
	if id == "heal" or id == "arty":
		return 32.0 * _hud_scale
	return SMALL_RADIUS * _hud_scale


func get_layout_snapshot(view_size: Vector2) -> Dictionary:
	return compute_layout(view_size, Rect2(Vector2.ZERO, view_size))


func compute_layout(view_size: Vector2, safe: Rect2) -> Dictionary:
	var s: float = _hud_scale
	var left: float = safe.position.x + PAD
	var right: float = safe.position.x + safe.size.x - PAD
	var bottom: float = safe.position.y + safe.size.y - PAD
	if safe.size.x < 100.0 or safe.size.y < 100.0:
		left = PAD
		right = view_size.x - PAD
		bottom = view_size.y - PAD

	return {
		"joy": Vector2(left + JOY_RADIUS * s + 20.0, bottom - JOY_RADIUS * s - 16.0),
		"lock": Vector2(left + 44.0 * s, bottom - 218.0 * s),
		"lean_l": Vector2(left + 44.0 * s, bottom - 292.0 * s),
		"lean_r": Vector2(left + 118.0 * s, bottom - 292.0 * s),
		"map": Vector2(left + 44.0 * s, bottom - 366.0 * s),
		"tab": Vector2(left + 118.0 * s, bottom - 366.0 * s),
		"kit": Vector2(left + 44.0 * s, bottom - 440.0 * s),
		"fire": Vector2(right - FIRE_RADIUS * s - 14.0, bottom - FIRE_RADIUS * s - 18.0),
		"ads": Vector2(right - 208.0 * s, bottom - 68.0 * s),
		"reload": Vector2(right - 66.0 * s, bottom - 202.0 * s),
		"stance_up": Vector2(right - 182.0 * s, bottom - 170.0 * s),
		"stance_down": Vector2(right - 268.0 * s, bottom - 170.0 * s),
		"weapon": Vector2(right - 66.0 * s, bottom - 284.0 * s),
		"mode": Vector2(right - 150.0 * s, bottom - 284.0 * s),
		"frag": Vector2(right - 234.0 * s, bottom - 284.0 * s),
		"smoke": Vector2(right - 318.0 * s, bottom - 284.0 * s),
		"heal": Vector2(right - 150.0 * s, bottom - 366.0 * s),
		"arty": Vector2(right - 66.0 * s, bottom - 366.0 * s),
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
		var fsize: int = int(round((18.0 if is_fire else 12.0) * _hud_scale))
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
		if pos.distance_to(center) <= button_radius(id) + 8.0:
			return id
	return ""


func _handle_touch(ev: InputEventScreenTouch) -> void:
	if _layout.is_empty():
		_rebuild_layout()
	var view: Vector2 = size if size.x > 10.0 else get_viewport_rect().size
	if ev.pressed:
		var btn_id: String = _hit_button(ev.position)
		if btn_id != "":
			_button_touches[ev.index] = btn_id
			_active[btn_id] = true
			_on_button_down(btn_id)
			queue_redraw()
			return
		var in_joy_zone: bool = ev.position.x < view.x * 0.36 and ev.position.y > view.y * 0.36
		if in_joy_zone and _joy_touch == -1:
			_joy_touch = ev.index
			_joy_origin = ev.position
			_joy_value = Vector2.ZERO
			queue_redraw()
		elif _look_touch == -1:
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
		var max_r: float = JOY_RADIUS * _hud_scale * 0.85
		if offset.length() > max_r:
			offset = offset.normalized() * max_r
		_joy_value = Vector2(offset.x / max_r, -offset.y / max_r)
		_input_hub.set_touch_move(_joy_value)
		queue_redraw()
	elif ev.index == _look_touch:
		var delta: Vector2 = ev.relative
		if delta.length_squared() < 0.001:
			delta = ev.position - _look_last
		_look_last = ev.position
		_input_hub.add_touch_look(delta)


func _on_button_down(id: String) -> void:
	match id:
		"fire":
			_input_hub.set_touch_fire(true)
		"ads":
			_ads_on = not _ads_on
			_input_hub.set_touch_ads(_ads_on)
		"lock":
			_input_hub.toggle_sprint_lock()
		"lean_l":
			_input_hub.set_touch_lean(-1.0)
		"lean_r":
			_input_hub.set_touch_lean(1.0)
		"reload":
			_input_hub.trigger_reload()
		"stance_up":
			_input_hub.trigger_stance_up()
		"stance_down":
			_input_hub.trigger_stance_down()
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
		"map":
			_input_hub.trigger_map()
		"tab":
			_input_hub.trigger_tab()
		"kit":
			_input_hub.trigger_loadout()


func _on_button_up(id: String) -> void:
	match id:
		"fire":
			_input_hub.set_touch_fire(false)
		"lean_l", "lean_r":
			_input_hub.set_touch_lean(0.0)
