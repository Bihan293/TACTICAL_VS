class_name PlayerCamera
extends Node3D

## First-person camera rig handling pitch clamp, dynamic ADS FOV, recoil kick
## and spring recovery, breathing sway, lean roll/offset, hit flinch and shake.

const BASE_FOV: float = 74.0
const MAX_PITCH_RAD: float = 1.44
const LEAN_OFFSET_X: float = 0.46
const LEAN_ROLL_RAD: float = 0.19

var camera: Camera3D

var _pitch: float = 0.0
var _recoil_pitch: float = 0.0
var _recoil_yaw: float = 0.0
var _recoil_vel_p: float = 0.0
var _recoil_vel_y: float = 0.0
var _shake_strength: float = 0.0
var _shake_time: float = 0.0
var _shake_duration: float = 0.1
var _breath_time: float = 0.0
var _lean_current: float = 0.0
var _bob_offset: Vector3 = Vector3.ZERO
var _flinch_pitch: float = 0.0


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "FirstPersonCamera"
	camera.fov = BASE_FOV
	camera.near = 0.04
	camera.far = 260.0
	camera.cull_mask = (
		Game.RENDER_WORLD
		| Game.RENDER_CHARACTERS
		| Game.RENDER_VIEWMODEL
		| Game.RENDER_EFFECTS
		| Game.RENDER_DECALS
	)
	add_child(camera)
	EventBus.camera_shake_requested.connect(add_shake)


func apply_look(yaw_body: Node3D, look_delta: Vector2, ads_factor: float) -> void:
	var ads_scale: float = lerpf(1.0, 0.56, ads_factor)
	yaw_body.rotate_y(-look_delta.x * ads_scale)
	_pitch = clampf(_pitch - look_delta.y * ads_scale, -MAX_PITCH_RAD, MAX_PITCH_RAD)


func add_recoil(pitch_rad: float, yaw_rad: float) -> void:
	_recoil_vel_p += pitch_rad * 14.0
	_recoil_vel_y += yaw_rad * 14.0


func add_flinch(amount: float) -> void:
	_flinch_pitch += clampf(amount, 0.0, 0.12)


func add_shake(strength: float, duration: float) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_duration = maxf(0.05, duration)
	_shake_time = _shake_duration


func update_rig(
	delta: float,
	target_fov: float,
	lean_target: float,
	bob_offset: Vector3,
	suppression: float,
	sway_scale: float
) -> void:
	_breath_time += delta * (1.4 + suppression * 1.8)
	_lean_current = lerpf(_lean_current, lean_target, clampf(delta * 10.0, 0.0, 1.0))
	_bob_offset = _bob_offset.lerp(bob_offset, clampf(delta * 12.0, 0.0, 1.0))
	_flinch_pitch = lerpf(_flinch_pitch, 0.0, clampf(delta * 9.0, 0.0, 1.0))

	# Spring-damper recoil recovery feels crisp and punchy without snapping
	var stiffness: float = 95.0
	var damping: float = 14.0
	_recoil_vel_p += (-_recoil_pitch * stiffness - _recoil_vel_p * damping) * delta
	_recoil_vel_y += (-_recoil_yaw * stiffness - _recoil_vel_y * damping) * delta
	_recoil_pitch += _recoil_vel_p * delta
	_recoil_yaw += _recoil_vel_y * delta

	var sway_amp: float = (0.0022 + suppression * 0.0065) * sway_scale
	var sway_x: float = sin(_breath_time * 0.9) * sway_amp
	var sway_y: float = cos(_breath_time * 1.8) * sway_amp * 1.35

	var shake_x: float = 0.0
	var shake_y: float = 0.0
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		var k: float = (_shake_time / _shake_duration) * _shake_strength
		shake_x = randf_range(-k, k) * 0.035
		shake_y = randf_range(-k, k) * 0.035
		if _shake_time <= 0.0:
			_shake_strength = 0.0

	camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 11.0, 0.0, 1.0))
	position.x = _lean_current * LEAN_OFFSET_X + _bob_offset.x
	position.y = _bob_offset.y
	position.z = _bob_offset.z
	rotation.x = _pitch + _recoil_pitch + _flinch_pitch + sway_y + shake_y
	rotation.y = _recoil_yaw + sway_x + shake_x
	rotation.z = -_lean_current * LEAN_ROLL_RAD


func reset_angles() -> void:
	_pitch = 0.0
	_recoil_pitch = 0.0
	_recoil_yaw = 0.0
	_recoil_vel_p = 0.0
	_recoil_vel_y = 0.0
	_shake_time = 0.0
	_shake_strength = 0.0
	_lean_current = 0.0
	_flinch_pitch = 0.0
