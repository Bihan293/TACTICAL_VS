class_name PlayerCamera
extends Node3D

## First-person camera rig. PlayerController owns this node's vertical eye height
## (stand/crouch/prone). All transient offsets — lean, bob, landing dip, recoil,
## sway, flinch, shake and strafe roll — live exclusively on the child _pivot so
## eye height is never overwritten.

const BASE_FOV: float = 74.0
const MAX_PITCH_RAD: float = 1.44
const LEAN_OFFSET_X: float = 0.44
const LEAN_ROLL_RAD: float = 0.17
const STRAFE_ROLL_RAD: float = 0.022

var camera: Camera3D

var base_fov: float = 74.0
var _pivot: Node3D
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
var _strafe_roll: float = 0.0
var _bob_offset: Vector3 = Vector3.ZERO
var _flinch_pitch: float = 0.0
var _land_dip: float = 0.0
var _land_vel: float = 0.0
var _fov_punch: float = 0.0
var _death_blend: float = 0.0


func _ready() -> void:
	_pivot = Node3D.new()
	_pivot.name = "CameraPivot"
	add_child(_pivot)

	camera = Camera3D.new()
	camera.name = "FirstPersonCamera"
	camera.fov = BASE_FOV
	camera.near = 0.03
	camera.far = 320.0
	camera.cull_mask = (
		Game.RENDER_WORLD
		| Game.RENDER_CHARACTERS
		| Game.RENDER_VIEWMODEL
		| Game.RENDER_EFFECTS
		| Game.RENDER_DECALS
	)
	_pivot.add_child(camera)
	EventBus.camera_shake_requested.connect(add_shake)


func set_base_fov(fov: float) -> void:
	base_fov = clampf(fov, 64.0, 90.0)


func apply_look(yaw_body: Node3D, look_delta: Vector2, ads_factor: float) -> void:
	var ads_scale: float = lerpf(1.0, 0.54, ads_factor)
	yaw_body.rotate_y(-look_delta.x * ads_scale)
	_pitch = clampf(_pitch - look_delta.y * ads_scale, -MAX_PITCH_RAD, MAX_PITCH_RAD)


func add_recoil(pitch_rad: float, yaw_rad: float) -> void:
	_recoil_vel_p += pitch_rad * 18.0
	_recoil_vel_y += yaw_rad * 18.0


func add_shot_fov_punch(deg_amount: float) -> void:
	_fov_punch = clampf(_fov_punch + deg_amount, -3.5, 1.5)


func add_reload_nod(pitch_rad: float) -> void:
	_recoil_vel_p += pitch_rad * 10.0


func update_death_fall(delta: float) -> void:
	_death_blend = minf(1.0, _death_blend + delta * 1.4)
	var ease_t: float = 1.0 - pow(1.0 - _death_blend, 2.5)
	_pivot.position = Vector3(0.0, lerpf(0.0, -1.25, ease_t), 0.0)
	_pivot.rotation = Vector3(
		lerpf(_pitch, deg_to_rad(24.0), ease_t), 0.0, lerpf(0.0, deg_to_rad(52.0), ease_t)
	)


func add_flinch(amount: float) -> void:
	_flinch_pitch += clampf(amount, 0.0, 0.12)


func add_landing_impulse(impact_speed: float) -> void:
	_land_vel -= clampf(impact_speed * 0.16, 0.2, 1.35)


func add_shake(strength: float, duration: float) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_duration = maxf(0.05, duration)
	_shake_time = _shake_duration


func update_rig(
	delta: float,
	target_fov: float,
	lean_target: float,
	strafe_ratio: float,
	bob_offset: Vector3,
	suppression: float,
	sway_scale: float
) -> void:
	var clamped_lean: float = _clamp_lean_against_walls(lean_target)
	_breath_time += delta * (1.35 + suppression * 1.9)
	_lean_current = lerpf(_lean_current, clamped_lean, clampf(delta * 10.5, 0.0, 1.0))
	var roll_target: float = -strafe_ratio * STRAFE_ROLL_RAD
	_strafe_roll = lerpf(_strafe_roll, roll_target, clampf(delta * 8.0, 0.0, 1.0))
	_bob_offset = _bob_offset.lerp(bob_offset, clampf(delta * 12.0, 0.0, 1.0))
	_flinch_pitch = lerpf(_flinch_pitch, 0.0, clampf(delta * 9.0, 0.0, 1.0))

	# Spring-damper landing dip
	_land_vel += (-_land_dip * 58.0 - _land_vel * 9.5) * delta
	_land_dip = clampf(_land_dip + _land_vel * delta, -0.22, 0.05)

	# Spring-damper recoil recovery feels weighted and crisp
	var stiffness: float = 92.0
	var damping: float = 13.5
	_recoil_vel_p += (-_recoil_pitch * stiffness - _recoil_vel_p * damping) * delta
	_recoil_vel_y += (-_recoil_yaw * stiffness - _recoil_vel_y * damping) * delta
	_recoil_pitch += _recoil_vel_p * delta
	_recoil_yaw += _recoil_vel_y * delta

	var sway_amp: float = (0.0020 + suppression * 0.0068) * sway_scale
	var sway_x: float = sin(_breath_time * 0.9) * sway_amp
	var sway_y: float = cos(_breath_time * 1.8) * sway_amp * 1.3

	var shake_x: float = 0.0
	var shake_y: float = 0.0
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		var k: float = (_shake_time / _shake_duration) * _shake_strength
		shake_x = randf_range(-k, k) * 0.036
		shake_y = randf_range(-k, k) * 0.036
		if _shake_time <= 0.0:
			_shake_strength = 0.0

	_fov_punch = lerpf(_fov_punch, 0.0, clampf(delta * 15.0, 0.0, 1.0))
	camera.fov = lerpf(camera.fov, target_fov + _fov_punch, clampf(delta * 12.0, 0.0, 1.0))
	_pivot.position = Vector3(
		_lean_current * LEAN_OFFSET_X + _bob_offset.x, _bob_offset.y + _land_dip, _bob_offset.z
	)
	_pivot.rotation = Vector3(
		_pitch + _recoil_pitch + _flinch_pitch + sway_y + shake_y,
		_recoil_yaw + sway_x + shake_x,
		-_lean_current * LEAN_ROLL_RAD + _strafe_roll
	)


func reset_angles() -> void:
	_pitch = 0.0
	_recoil_pitch = 0.0
	_recoil_yaw = 0.0
	_recoil_vel_p = 0.0
	_recoil_vel_y = 0.0
	_shake_time = 0.0
	_shake_strength = 0.0
	_lean_current = 0.0
	_strafe_roll = 0.0
	_flinch_pitch = 0.0
	_land_dip = 0.0
	_land_vel = 0.0
	_fov_punch = 0.0
	_death_blend = 0.0
	if _pivot != null:
		_pivot.position = Vector3.ZERO
		_pivot.rotation = Vector3.ZERO


func _clamp_lean_against_walls(lean_target: float) -> float:
	if absf(lean_target) < 0.02:
		return 0.0
	var world: World3D = get_world_3d()
	if world == null:
		return lean_target
	var from_pos: Vector3 = global_position
	var side_dir: Vector3 = global_transform.basis.x * signf(lean_target)
	var probe_dist: float = LEAN_OFFSET_X + 0.24
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from_pos, from_pos + side_dir * probe_dist, Game.MASK_WORLD_BLOCKERS
	)
	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return lean_target
	var safe_dist: float = maxf(0.0, from_pos.distance_to(hit["position"] as Vector3) - 0.24)
	return clampf(safe_dist / LEAN_OFFSET_X, 0.0, 1.0) * lean_target
