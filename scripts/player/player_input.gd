class_name PlayerInput
extends Node

## Unified input layer combining multi-touch mobile input (with auto-sprint >85%
## joystick push, sprint lock toggle, stance Up/Down and TAB/KIT triggers) and
## desktop keyboard/mouse. Look deltas are consumed atomically inside
## _physics_process so touch-drag camera rotation is never dropped.

const AUTO_SPRINT_THRESHOLD: float = 0.93
const AUTO_SPRINT_CONE_RAD: float = 0.349066  # +-20 deg
const AUTO_SPRINT_HOLD_SEC: float = 0.15

var move_vector: Vector2 = Vector2.ZERO
var look_delta: Vector2 = Vector2.ZERO
var firing: bool = false
var ads_held: bool = false
var sprinting: bool = false
var auto_sprinting: bool = false
var sprint_lock_active: bool = false
var stance_up_pressed: bool = false
var stance_down_pressed: bool = false
var reload_pressed: bool = false
var fire_mode_pressed: bool = false
var lean_axis: float = 0.0
var switch_weapon_slot: int = -1
var cycle_weapon_pressed: bool = false
var throw_frag_pressed: bool = false
var throw_smoke_pressed: bool = false
var heal_pressed: bool = false
var artillery_pressed: bool = false
var map_pressed: bool = false
var tab_pressed: bool = false
var loadout_pressed: bool = false
var pause_pressed: bool = false

var sensitivity: float = 0.0046
var invert_y: bool = false

var _touch_move: Vector2 = Vector2.ZERO
var _touch_look_accum: Vector2 = Vector2.ZERO
var _mouse_look_accum: Vector2 = Vector2.ZERO
var _touch_fire: bool = false
var _touch_ads: bool = false
var _touch_lean: float = 0.0
var _sprint_hold_timer: float = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_mouse_look_accum += motion.relative * sensitivity
	elif event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			_handle_key_pressed(key_ev.keycode)


func poll_frame_state(delta: float = 0.0167) -> Vector2:
	var kb_move: Vector2 = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		kb_move.y += 1.0
	if Input.is_physical_key_pressed(KEY_S):
		kb_move.y -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		kb_move.x += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		kb_move.x -= 1.0
	if kb_move.length_squared() > 1.0:
		kb_move = kb_move.normalized()

	var using_touch: bool = _touch_move.length_squared() > 0.005
	move_vector = _touch_move if using_touch else kb_move
	firing = (
		_touch_fire
		or (
			Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
			and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		)
	)
	ads_held = _touch_ads or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var in_forward_cone: bool = (
		using_touch
		and _touch_move.y >= AUTO_SPRINT_THRESHOLD
		and absf(atan2(_touch_move.x, _touch_move.y)) <= AUTO_SPRINT_CONE_RAD
	)
	if in_forward_cone:
		_sprint_hold_timer = minf(AUTO_SPRINT_HOLD_SEC + 0.5, _sprint_hold_timer + maxf(delta, 0.0))
	else:
		_sprint_hold_timer = 0.0
	auto_sprinting = in_forward_cone and _sprint_hold_timer >= AUTO_SPRINT_HOLD_SEC
	sprinting = (
		auto_sprinting
		or (sprint_lock_active and move_vector.y > 0.25)
		or Input.is_physical_key_pressed(KEY_SHIFT)
	)

	var kb_lean: float = 0.0
	if Input.is_physical_key_pressed(KEY_Q):
		kb_lean -= 1.0
	if Input.is_physical_key_pressed(KEY_E):
		kb_lean += 1.0
	lean_axis = kb_lean if absf(kb_lean) > 0.05 else _touch_lean

	# Atomic read + clear prevents lost touch-drag deltas between _process and _physics_process
	var combined: Vector2 = _mouse_look_accum + _touch_look_accum
	_mouse_look_accum = Vector2.ZERO
	_touch_look_accum = Vector2.ZERO
	if invert_y:
		combined.y = -combined.y
	look_delta = combined
	return combined


func set_touch_move(value: Vector2) -> void:
	_touch_move = value


func add_touch_look(delta_px: Vector2) -> void:
	var clamped: Vector2 = Vector2(
		clampf(delta_px.x, -140.0, 140.0), clampf(delta_px.y, -140.0, 140.0)
	)
	_touch_look_accum += clamped * sensitivity * 1.45


func set_touch_fire(held: bool) -> void:
	_touch_fire = held


func set_touch_ads(held: bool) -> void:
	_touch_ads = held


func toggle_sprint_lock() -> void:
	sprint_lock_active = not sprint_lock_active


func set_touch_lean(value: float) -> void:
	_touch_lean = clampf(value, -1.0, 1.0)


func trigger_stance_up() -> void:
	stance_up_pressed = true


func trigger_stance_down() -> void:
	stance_down_pressed = true


func trigger_reload() -> void:
	reload_pressed = true


func trigger_cycle_weapon() -> void:
	cycle_weapon_pressed = true


func trigger_frag() -> void:
	throw_frag_pressed = true


func trigger_heal() -> void:
	heal_pressed = true


func trigger_artillery() -> void:
	artillery_pressed = true


func trigger_map() -> void:
	map_pressed = true


func trigger_tab() -> void:
	tab_pressed = true


func trigger_loadout() -> void:
	loadout_pressed = true


func consume_one_shots() -> void:
	stance_up_pressed = false
	stance_down_pressed = false
	reload_pressed = false
	fire_mode_pressed = false
	switch_weapon_slot = -1
	cycle_weapon_pressed = false
	throw_frag_pressed = false
	throw_smoke_pressed = false
	heal_pressed = false
	artillery_pressed = false
	map_pressed = false
	tab_pressed = false
	loadout_pressed = false
	pause_pressed = false


func clear_held() -> void:
	_touch_move = Vector2.ZERO
	_touch_look_accum = Vector2.ZERO
	_mouse_look_accum = Vector2.ZERO
	_touch_fire = false
	_touch_ads = false
	_touch_lean = 0.0
	sprint_lock_active = false
	auto_sprinting = false
	_sprint_hold_timer = 0.0
	move_vector = Vector2.ZERO
	look_delta = Vector2.ZERO
	firing = false
	ads_held = false
	sprinting = false
	lean_axis = 0.0
	consume_one_shots()


func _handle_key_pressed(keycode: Key) -> void:
	match keycode:
		KEY_C, KEY_Z:
			stance_down_pressed = true
		KEY_SPACE:
			stance_up_pressed = true
		KEY_R:
			reload_pressed = true
		KEY_V:
			fire_mode_pressed = true
		KEY_1:
			switch_weapon_slot = 0
		KEY_2:
			switch_weapon_slot = 1
		KEY_3:
			switch_weapon_slot = 2
		KEY_G:
			throw_frag_pressed = true
		KEY_X:
			throw_smoke_pressed = true
		KEY_F:
			heal_pressed = true
		KEY_B:
			artillery_pressed = true
		KEY_M:
			map_pressed = true
		KEY_TAB:
			tab_pressed = true
		KEY_ESCAPE:
			pause_pressed = true
