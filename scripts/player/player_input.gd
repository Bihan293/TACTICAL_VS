class_name PlayerInput
extends Node

## Unified input layer combining mobile touch controls and desktop
## keyboard/mouse controls into a single clean polling snapshot.

var move_vector: Vector2 = Vector2.ZERO
var look_delta: Vector2 = Vector2.ZERO
var firing: bool = false
var ads_held: bool = false
var sprinting: bool = false
var crouch_pressed: bool = false
var prone_pressed: bool = false
var jump_pressed: bool = false
var reload_pressed: bool = false
var fire_mode_pressed: bool = false
var lean_axis: float = 0.0
var switch_weapon_slot: int = -1
var cycle_weapon_pressed: bool = false
var throw_frag_pressed: bool = false
var throw_smoke_pressed: bool = false
var heal_pressed: bool = false
var artillery_pressed: bool = false
var pause_pressed: bool = false

var sensitivity: float = 0.0042
var invert_y: bool = false

var _touch_move: Vector2 = Vector2.ZERO
var _touch_look: Vector2 = Vector2.ZERO
var _touch_fire: bool = false
var _touch_ads: bool = false
var _touch_sprint: bool = false
var _touch_lean: float = 0.0
var _mouse_look: Vector2 = Vector2.ZERO


func _process(_delta: float) -> void:
	_poll_keyboard_mouse()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_mouse_look += motion.relative * sensitivity
	elif event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			_handle_key_pressed(key_ev.keycode)


func set_touch_move(value: Vector2) -> void:
	_touch_move = value


func add_touch_look(delta_px: Vector2) -> void:
	_touch_look += delta_px * sensitivity * 1.35


func set_touch_fire(held: bool) -> void:
	_touch_fire = held


func toggle_touch_ads() -> void:
	_touch_ads = not _touch_ads


func set_touch_ads(held: bool) -> void:
	_touch_ads = held


func set_touch_sprint(held: bool) -> void:
	_touch_sprint = held


func set_touch_lean(value: float) -> void:
	_touch_lean = clampf(value, -1.0, 1.0)


func trigger_crouch() -> void:
	crouch_pressed = true


func trigger_prone() -> void:
	prone_pressed = true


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


func consume_one_shots() -> void:
	look_delta = Vector2.ZERO
	_mouse_look = Vector2.ZERO
	_touch_look = Vector2.ZERO
	crouch_pressed = false
	prone_pressed = false
	jump_pressed = false
	reload_pressed = false
	fire_mode_pressed = false
	switch_weapon_slot = -1
	cycle_weapon_pressed = false
	throw_frag_pressed = false
	throw_smoke_pressed = false
	heal_pressed = false
	artillery_pressed = false
	pause_pressed = false


func _poll_keyboard_mouse() -> void:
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

	move_vector = _touch_move if _touch_move.length_squared() > 0.01 else kb_move
	var combined_look: Vector2 = _mouse_look + _touch_look
	if invert_y:
		combined_look.y = -combined_look.y
	look_delta = combined_look
	firing = (
		_touch_fire
		or (
			Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
			and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		)
	)
	ads_held = _touch_ads or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	sprinting = _touch_sprint or Input.is_physical_key_pressed(KEY_SHIFT)

	var kb_lean: float = 0.0
	if Input.is_physical_key_pressed(KEY_Q):
		kb_lean -= 1.0
	if Input.is_physical_key_pressed(KEY_E):
		kb_lean += 1.0
	lean_axis = kb_lean if absf(kb_lean) > 0.05 else _touch_lean


func _handle_key_pressed(keycode: Key) -> void:
	match keycode:
		KEY_C:
			crouch_pressed = true
		KEY_Z:
			prone_pressed = true
		KEY_SPACE:
			jump_pressed = true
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
		KEY_ESCAPE:
			pause_pressed = true
