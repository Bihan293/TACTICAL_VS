class_name WeaponViewmodel
extends Node3D

## Hosts the active first-person weapon model (M4A1, AK-74M or M9A3) built by
## dedicated model modules. Enforces exact zero-offset ADS optic alignment,
## wall pullback, strafe tilt, sprint carry, bolt recoil and 3-stage reloads.

const HIP_POS_RIFLE: Vector3 = Vector3(0.20, -0.195, -0.34)
const HIP_POS_PISTOL: Vector3 = Vector3(0.18, -0.165, -0.33)
const SPRINT_POS: Vector3 = Vector3(0.15, -0.255, -0.28)

var muzzle_point: Node3D
var ejection_point: Node3D
var optic_y: float = 0.088
var ads_pos: Vector3 = Vector3(0.0, -0.088, -0.24)

var _gun_root: Node3D
var _model_root: Node3D
var _mag_rig: Node3D
var _bolt_node: Node3D
var _left_arm: Node3D
var _mats: Dictionary = {}
var _sway_pos: Vector2 = Vector2.ZERO
var _kick_z: float = 0.0
var _kick_pitch: float = 0.0
var _bolt_offset: float = 0.0
var _bolt_base_z: float = 0.0
var _mag_base_pos: Vector3 = Vector3.ZERO
var _walk_time: float = 0.0
var _reload_progress: float = 0.0
var _is_reloading: bool = false
var _draw_timer: float = 0.0
var _is_pistol: bool = false


func _ready() -> void:
	_mats = ViewmodelParts.make_materials()
	_gun_root = Node3D.new()
	_gun_root.name = "GunRoot"
	_gun_root.position = HIP_POS_RIFLE
	add_child(_gun_root)

	_model_root = Node3D.new()
	_model_root.name = "ModelRoot"
	_gun_root.add_child(_model_root)

	muzzle_point = Node3D.new()
	muzzle_point.name = "MuzzlePoint"
	_gun_root.add_child(muzzle_point)

	ejection_point = Node3D.new()
	ejection_point.name = "EjectionPoint"
	_gun_root.add_child(ejection_point)


func rebuild_for_weapon(data: WeaponData) -> void:
	_is_pistol = data.is_pistol
	_draw_timer = 0.24
	for child in _model_root.get_children():
		child.queue_free()

	var result: Dictionary
	match data.id:
		&"ak74m":
			result = AK74MBuilder.build(_model_root, _mats)
		&"m9a3":
			result = M9A3Builder.build(_model_root, _mats)
		_:
			result = M4A1Builder.build(_model_root, _mats)

	_mag_rig = result["mag"] as Node3D
	_bolt_node = result["bolt"] as Node3D
	_left_arm = result["left_arm"] as Node3D
	muzzle_point.position = result["muzzle"] as Vector3
	ejection_point.position = result["eject"] as Vector3
	optic_y = float(result["optic_y"])
	# Exact mathematical zero-offset ADS: reticle lands dead-center on Y = 0.0
	ads_pos = Vector3(0.0, -optic_y, -data.ads_z)
	_mag_base_pos = _mag_rig.position if _mag_rig != null else Vector3.ZERO
	_bolt_base_z = _bolt_node.position.z if _bolt_node != null else 0.0


func trigger_shot_kick() -> void:
	_kick_z = 0.050 if not _is_pistol else 0.042
	_kick_pitch = 0.072 if not _is_pistol else 0.105
	_bolt_offset = 0.055 if not _is_pistol else 0.042


func set_reload_state(active: bool, progress: float) -> void:
	_is_reloading = active
	_reload_progress = clampf(progress, 0.0, 1.0)


func update_motion(
	delta: float,
	ads_factor: float,
	sprinting: bool,
	speed_ratio: float,
	look_delta: Vector2,
	wall_pullback: float = 0.0
) -> void:
	_kick_z = lerpf(_kick_z, 0.0, clampf(delta * 17.0, 0.0, 1.0))
	_kick_pitch = lerpf(_kick_pitch, 0.0, clampf(delta * 14.0, 0.0, 1.0))
	_bolt_offset = lerpf(_bolt_offset, 0.0, clampf(delta * 20.0, 0.0, 1.0))
	_draw_timer = maxf(0.0, _draw_timer - delta)

	var target_sway: Vector2 = Vector2(
		clampf(-look_delta.x * 0.42, -0.022, 0.022), clampf(look_delta.y * 0.42, -0.022, 0.022)
	)
	_sway_pos = _sway_pos.lerp(target_sway, clampf(delta * 11.0, 0.0, 1.0))

	_walk_time += delta * (6.8 + speed_ratio * 6.2)
	var bob_amp: float = lerpf(0.012, 0.0018, ads_factor) * speed_ratio
	var bob_x: float = cos(_walk_time * 0.5) * bob_amp
	var bob_y: float = absf(sin(_walk_time * 0.5)) * bob_amp * 1.15

	var hip_pos: Vector3 = HIP_POS_PISTOL if _is_pistol else HIP_POS_RIFLE
	var base_pos: Vector3 = hip_pos.lerp(ads_pos, ads_factor)
	var base_rot: Vector3 = Vector3.ZERO
	if sprinting and not _is_reloading:
		base_pos = base_pos.lerp(SPRINT_POS, 0.85)
		base_rot = Vector3(deg_to_rad(-16.0), deg_to_rad(30.0), deg_to_rad(-10.0))

	if wall_pullback > 0.02:
		base_pos += Vector3(0.0, -0.10 * wall_pullback, 0.16 * wall_pullback)
		base_rot += Vector3(deg_to_rad(28.0 * wall_pullback), 0.0, 0.0)

	var reload_dip: float = 0.0
	var reload_roll: float = 0.0
	if _is_reloading:
		var arch: float = sin(_reload_progress * PI)
		reload_dip = -0.08 * arch
		reload_roll = deg_to_rad(24.0) * arch
		_animate_reload_parts()
	else:
		_reset_reload_parts()

	var draw_dip: float = (_draw_timer / 0.24) * -0.16
	var target_pos: Vector3 = (
		base_pos
		+ Vector3(_sway_pos.x + bob_x, _sway_pos.y - bob_y + reload_dip + draw_dip, _kick_z)
	)
	var target_rot: Vector3 = base_rot + Vector3(_kick_pitch, 0.0, reload_roll)
	_gun_root.position = _gun_root.position.lerp(target_pos, clampf(delta * 20.0, 0.0, 1.0))
	_gun_root.rotation = _gun_root.rotation.lerp(target_rot, clampf(delta * 17.0, 0.0, 1.0))
	if _bolt_node != null:
		_bolt_node.position.z = _bolt_base_z + _bolt_offset


func _animate_reload_parts() -> void:
	var p: float = _reload_progress
	if _mag_rig != null:
		if p < 0.35:
			var t: float = p / 0.35
			_mag_rig.position = _mag_base_pos + Vector3(0.0, -0.22 * t, 0.0)
			_mag_rig.rotation = Vector3(deg_to_rad(18.0 * t), 0.0, 0.0)
		elif p < 0.65:
			var t2: float = (p - 0.35) / 0.30
			_mag_rig.position = _mag_base_pos + Vector3(0.0, -0.22 * (1.0 - t2), 0.0)
			_mag_rig.rotation = Vector3(deg_to_rad(18.0 * (1.0 - t2)), 0.0, 0.0)
		else:
			_mag_rig.position = _mag_base_pos
			_mag_rig.rotation = Vector3.ZERO

	if _left_arm != null:
		if p < 0.65:
			var drop: float = sin((p / 0.65) * PI)
			_left_arm.position = Vector3(-0.02 * drop, -0.14 * drop, 0.14 * drop)
		else:
			var rack: float = sin(((p - 0.65) / 0.35) * PI)
			_left_arm.position = Vector3(0.04 * rack, 0.05 * rack, 0.19 * rack)


func _reset_reload_parts() -> void:
	if _mag_rig != null:
		_mag_rig.position = _mag_base_pos
		_mag_rig.rotation = Vector3.ZERO
	if _left_arm != null:
		_left_arm.position = Vector3.ZERO
