class_name WeaponViewmodel
extends Node3D

## Hosts the active real GLB weapon model (rifle_m4, rifle_ak, pistol_9mm or
## pistol_heavy) paired with anatomically aligned gloved arms from ArmBuilder.
## Guarantees exact zero-offset ADS alignment on every weapon.

const HIP_POS_RIFLE: Vector3 = Vector3(0.20, -0.205, -0.32)
const HIP_POS_PISTOL: Vector3 = Vector3(0.18, -0.155, -0.33)
const SPRINT_POS: Vector3 = Vector3(0.16, -0.28, -0.26)

var muzzle_point: Node3D
var ejection_point: Node3D
var optic_y: float = 0.156
var ads_pos: Vector3 = Vector3(0.0, -0.156, -0.25)

var _gun_root: Node3D
var _model_root: Node3D
var _left_arm: Node3D
var _mats: Dictionary = {}
var _sway_pos: Vector2 = Vector2.ZERO
var _sway_vel: Vector2 = Vector2.ZERO
var _kick_z: float = 0.0
var _kick_pitch: float = 0.0
var _kick_roll: float = 0.0
var _land_y: float = 0.0
var _land_vy: float = 0.0
var _walk_time: float = 0.0
var _breath_time: float = 0.0
var _lean_cant: float = 0.0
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

	var weapon_mesh: Node3D = AssetLibrary.instantiate_model(
		data.glb_path, Game.RENDER_VIEWMODEL, false, 180.0
	)
	weapon_mesh.name = "WeaponGLB"
	_model_root.add_child(weapon_mesh)

	if data.has_holo_dot:
		var dot_mat: StandardMaterial3D = _mats["red_dot"] as StandardMaterial3D
		dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dot_mat.albedo_color = Color(1.0, 0.10, 0.08, 0.98)
		dot_mat.no_depth_test = false
		ViewmodelParts.add_box(
			_model_root,
			"HoloReticleDot",
			data.holo_dot_pos,
			Vector3(0.0018, 0.0018, 0.0012),
			dot_mat
		)

	var arms: Dictionary
	if data.is_pistol:
		arms = ArmBuilder.build_pistol_arms(_model_root, _mats, data.right_wrist)
	else:
		arms = ArmBuilder.build_rifle_arms(_model_root, _mats, data.right_wrist, data.left_wrist)
	_left_arm = arms["left_arm"] as Node3D

	muzzle_point.position = data.muzzle_offset
	ejection_point.position = data.eject_offset
	optic_y = data.optic_height
	# Exact mathematical zero-offset ADS: reticle/notch lands dead-center on Y = 0.0
	ads_pos = Vector3(0.0, -optic_y, -data.ads_z)


func trigger_shot_kick() -> void:
	_kick_z = 0.068 if not _is_pistol else 0.052
	_kick_pitch = 0.095 if not _is_pistol else 0.125
	_kick_roll = randf_range(-0.045, 0.045)


func add_landing_kick(impact_speed: float) -> void:
	_land_vy -= clampf(impact_speed * 0.18, 0.15, 0.95)


func set_reload_state(active: bool, progress: float) -> void:
	_is_reloading = active
	_reload_progress = clampf(progress, 0.0, 1.0)


func update_motion(
	delta: float,
	ads_factor: float,
	sprinting: bool,
	speed_ratio: float,
	look_delta: Vector2,
	wall_pullback: float = 0.0,
	lean_axis: float = 0.0,
	stance_idx: int = 0
) -> void:
	_kick_z = lerpf(_kick_z, 0.0, clampf(delta * 15.0, 0.0, 1.0))
	_kick_pitch = lerpf(_kick_pitch, 0.0, clampf(delta * 13.0, 0.0, 1.0))
	_kick_roll = lerpf(_kick_roll, 0.0, clampf(delta * 14.0, 0.0, 1.0))
	_draw_timer = maxf(0.0, _draw_timer - delta)
	_breath_time += delta * (1.25 if stance_idx == 2 else 1.45)
	_lean_cant = lerpf(_lean_cant, lean_axis, clampf(delta * 11.0, 0.0, 1.0))

	# Bodycam spring-damper inertia & lag behind camera rotation
	var target_sway: Vector2 = Vector2(
		clampf(-look_delta.x * 0.62, -0.042, 0.042), clampf(look_delta.y * 0.62, -0.036, 0.036)
	)
	_sway_vel += ((target_sway - _sway_pos) * 140.0 - _sway_vel * 16.0) * delta
	_sway_pos += _sway_vel * delta
	_land_vy += (-_land_y * 78.0 - _land_vy * 11.0) * delta
	_land_y = clampf(_land_y + _land_vy * delta, -0.10, 0.04)

	var stride_rate: float = 1.0
	if sprinting:
		stride_rate = 1.28
	elif stance_idx == 1:
		stride_rate = 0.72
	elif stance_idx == 2:
		stride_rate = 0.48
	_walk_time += delta * (6.2 + speed_ratio * 6.5) * stride_rate
	var bob_amp: float = lerpf(0.017 if sprinting else 0.012, 0.0016, ads_factor) * speed_ratio
	var bob_x: float = cos(_walk_time * 0.5) * bob_amp
	var bob_y: float = absf(sin(_walk_time * 0.5)) * bob_amp * 1.25
	var breath_scale: float = 0.45 if stance_idx == 2 else 1.0
	var breath_x: float = sin(_breath_time) * lerpf(0.0024, 0.0006, ads_factor) * breath_scale
	var breath_y: float = cos(_breath_time * 2.0) * lerpf(0.0020, 0.0005, ads_factor) * breath_scale

	var hip_pos: Vector3 = HIP_POS_PISTOL if _is_pistol else HIP_POS_RIFLE
	if stance_idx == 2:
		hip_pos += Vector3(-0.02, 0.025, 0.02)
	var base_pos: Vector3 = hip_pos.lerp(ads_pos, ads_factor)
	base_pos.x += _lean_cant * lerpf(0.028, 0.008, ads_factor)
	var base_rot: Vector3 = Vector3(
		0.0, 0.0, -_lean_cant * deg_to_rad(12.0) - _sway_pos.x * 2.2
	)
	if sprinting and not _is_reloading:
		base_pos = base_pos.lerp(SPRINT_POS, 0.90)
		base_rot = Vector3(deg_to_rad(-19.0), deg_to_rad(34.0), deg_to_rad(-14.0))

	if wall_pullback > 0.02:
		base_pos += Vector3(0.0, -0.10 * wall_pullback, 0.16 * wall_pullback)
		base_rot += Vector3(deg_to_rad(28.0 * wall_pullback), 0.0, 0.0)

	var reload_dip: float = 0.0
	var reload_roll: float = 0.0
	var reload_pitch: float = 0.0
	var reload_z: float = 0.0
	if _is_reloading:
		var rp: Dictionary = _compute_reload_pose(_reload_progress)
		reload_dip = float(rp["dip"])
		reload_roll = float(rp["roll"])
		reload_pitch = float(rp["pitch"])
		reload_z = float(rp["z"])
		_animate_left_arm()
	elif _left_arm != null:
		_left_arm.position = Vector3.ZERO

	var draw_dip: float = (_draw_timer / 0.24) * -0.16
	var target_pos: Vector3 = (
		base_pos
		+ Vector3(
			_sway_pos.x + bob_x + breath_x,
			_sway_pos.y - bob_y + breath_y + _land_y + reload_dip + draw_dip,
			_kick_z + reload_z
		)
	)
	var target_rot: Vector3 = (
		base_rot + Vector3(_kick_pitch + reload_pitch, _sway_pos.x * 0.9, reload_roll + _kick_roll)
	)
	_gun_root.position = _gun_root.position.lerp(target_pos, clampf(delta * 20.0, 0.0, 1.0))
	_gun_root.rotation = _gun_root.rotation.lerp(target_rot, clampf(delta * 17.0, 0.0, 1.0))


func _compute_reload_pose(p: float) -> Dictionary:
	# Stage 1 (0..0.38): cant left & drop slightly, release mag
	# Stage 2 (0.38..0.72): seat fresh mag upward snap
	# Stage 3 (0.72..1.0): bolt rack pullback & settle back to ready
	if p < 0.38:
		var t1: float = sin((p / 0.38) * PI * 0.5)
		return {
			"dip": -0.09 * t1,
			"roll": deg_to_rad(32.0) * t1,
			"pitch": deg_to_rad(-14.0) * t1,
			"z": 0.03 * t1,
		}
	if p < 0.72:
		var t2: float = (p - 0.38) / 0.34
		var snap: float = sin(t2 * PI)
		return {
			"dip": -0.09 + 0.045 * snap,
			"roll": deg_to_rad(30.0) * (1.0 - t2 * 0.35),
			"pitch": deg_to_rad(-12.0 + 18.0 * snap),
			"z": 0.03 - 0.02 * snap,
		}
	var t3: float = (p - 0.72) / 0.28
	var rack: float = sin(t3 * PI)
	return {
		"dip": -0.06 * (1.0 - t3),
		"roll": deg_to_rad(18.0) * (1.0 - t3),
		"pitch": deg_to_rad(6.0) * rack,
		"z": 0.055 * rack,
	}


func _animate_left_arm() -> void:
	if _left_arm == null:
		return
	var p: float = _reload_progress
	if p < 0.65:
		var drop: float = sin((p / 0.65) * PI)
		_left_arm.position = Vector3(-0.02 * drop, -0.14 * drop, 0.14 * drop)
	else:
		var rack: float = sin(((p - 0.65) / 0.35) * PI)
		_left_arm.position = Vector3(0.04 * rack, 0.05 * rack, 0.19 * rack)
