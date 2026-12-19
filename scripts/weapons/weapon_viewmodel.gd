class_name WeaponViewmodel
extends Node3D

## Procedural 3D first-person tactical weapon and gloved arms rendered on
## Game.RENDER_VIEWMODEL. Supports smooth ADS optic alignment, look sway,
## sprint tuck, bolt kickback, magazine reload animation and holster/draw.

const HIP_POS: Vector3 = Vector3(0.21, -0.22, -0.39)
const ADS_POS_RIFLE: Vector3 = Vector3(0.0, -0.145, -0.26)
const ADS_POS_PISTOL: Vector3 = Vector3(0.0, -0.125, -0.29)
const SPRINT_POS: Vector3 = Vector3(0.16, -0.29, -0.32)

var muzzle_point: Node3D
var ejection_point: Node3D

var _gun_root: Node3D
var _mag_mesh: MeshInstance3D
var _bolt_mesh: MeshInstance3D
var _sway_pos: Vector2 = Vector2.ZERO
var _kick_z: float = 0.0
var _kick_pitch: float = 0.0
var _bolt_offset: float = 0.0
var _walk_time: float = 0.0
var _reload_progress: float = 0.0
var _is_reloading: bool = false
var _draw_timer: float = 0.0
var _is_pistol: bool = false


func _ready() -> void:
	_gun_root = Node3D.new()
	_gun_root.name = "GunRoot"
	_gun_root.position = HIP_POS
	add_child(_gun_root)
	muzzle_point = Node3D.new()
	muzzle_point.name = "MuzzlePoint"
	_gun_root.add_child(muzzle_point)
	ejection_point = Node3D.new()
	ejection_point.name = "EjectionPoint"
	_gun_root.add_child(ejection_point)


func rebuild_for_weapon(data: WeaponData) -> void:
	_is_pistol = data.is_pistol
	_draw_timer = 0.24
	for child in _gun_root.get_children():
		if child != muzzle_point and child != ejection_point:
			child.queue_free()

	var body_mat: StandardMaterial3D = _make_mat(data.body_color, 0.45, 0.72)
	var accent_mat: StandardMaterial3D = _make_mat(data.accent_color, 0.72, 0.15)
	var glove_mat: StandardMaterial3D = _make_mat(Color(0.15, 0.15, 0.13), 0.90, 0.0)
	var sleeve_mat: StandardMaterial3D = _make_mat(Color(0.24, 0.26, 0.20), 0.95, 0.0)
	var dot_mat: StandardMaterial3D = _make_unshaded(Color(1.0, 0.22, 0.18))

	if data.is_pistol:
		_build_pistol(body_mat, accent_mat, glove_mat, sleeve_mat, dot_mat, data.barrel_length)
	else:
		_build_rifle(body_mat, accent_mat, glove_mat, sleeve_mat, dot_mat, data.barrel_length)


func trigger_shot_kick() -> void:
	_kick_z = 0.055 if not _is_pistol else 0.045
	_kick_pitch = 0.085 if not _is_pistol else 0.12
	_bolt_offset = 0.055


func set_reload_state(active: bool, progress: float) -> void:
	_is_reloading = active
	_reload_progress = clampf(progress, 0.0, 1.0)


func update_motion(
	delta: float, ads_factor: float, sprinting: bool, speed_ratio: float, look_delta: Vector2
) -> void:
	_kick_z = lerpf(_kick_z, 0.0, clampf(delta * 16.0, 0.0, 1.0))
	_kick_pitch = lerpf(_kick_pitch, 0.0, clampf(delta * 14.0, 0.0, 1.0))
	_bolt_offset = lerpf(_bolt_offset, 0.0, clampf(delta * 18.0, 0.0, 1.0))
	_draw_timer = maxf(0.0, _draw_timer - delta)

	var target_sway: Vector2 = Vector2(
		clampf(-look_delta.x * 0.45, -0.025, 0.025), clampf(look_delta.y * 0.45, -0.025, 0.025)
	)
	_sway_pos = _sway_pos.lerp(target_sway, clampf(delta * 10.0, 0.0, 1.0))

	_walk_time += delta * (6.5 + speed_ratio * 6.5)
	var bob_amp: float = lerpf(0.014, 0.002, ads_factor) * speed_ratio
	var bob_x: float = cos(_walk_time * 0.5) * bob_amp
	var bob_y: float = absf(sin(_walk_time * 0.5)) * bob_amp * 1.1

	var ads_pos: Vector3 = ADS_POS_PISTOL if _is_pistol else ADS_POS_RIFLE
	var base_pos: Vector3 = HIP_POS.lerp(ads_pos, ads_factor)
	var base_rot: Vector3 = Vector3.ZERO
	if sprinting and not _is_reloading:
		base_pos = base_pos.lerp(SPRINT_POS, 0.85)
		base_rot = Vector3(deg_to_rad(-14.0), deg_to_rad(32.0), deg_to_rad(-12.0))

	var reload_dip: float = 0.0
	var reload_roll: float = 0.0
	if _is_reloading:
		var arch: float = sin(_reload_progress * PI)
		reload_dip = -0.11 * arch
		reload_roll = deg_to_rad(26.0) * arch
		if _mag_mesh != null:
			var mag_drop: float = sin(_reload_progress * PI) * 0.22
			_mag_mesh.position.y = -0.08 - mag_drop
	elif _mag_mesh != null:
		_mag_mesh.position.y = -0.08

	var draw_dip: float = (_draw_timer / 0.24) * -0.18
	var target_pos: Vector3 = (
		base_pos
		+ Vector3(_sway_pos.x + bob_x, _sway_pos.y - bob_y + reload_dip + draw_dip, _kick_z)
	)
	var target_rot: Vector3 = base_rot + Vector3(_kick_pitch, 0.0, reload_roll)
	_gun_root.position = _gun_root.position.lerp(target_pos, clampf(delta * 18.0, 0.0, 1.0))
	_gun_root.rotation = _gun_root.rotation.lerp(target_rot, clampf(delta * 16.0, 0.0, 1.0))
	if _bolt_mesh != null:
		_bolt_mesh.position.z = -0.02 + _bolt_offset


func _build_rifle(
	body_mat: StandardMaterial3D,
	accent_mat: StandardMaterial3D,
	glove_mat: StandardMaterial3D,
	sleeve_mat: StandardMaterial3D,
	dot_mat: StandardMaterial3D,
	barrel_len: float
) -> void:
	_add_part("Receiver", Vector3(0.0, 0.0, -0.05), Vector3(0.056, 0.072, 0.30), body_mat)
	_add_part("Handguard", Vector3(0.0, 0.005, -0.27), Vector3(0.048, 0.056, 0.22), accent_mat)
	_add_part(
		"Barrel",
		Vector3(0.0, 0.014, -0.20 - barrel_len * 0.5),
		Vector3(0.020, 0.020, barrel_len),
		body_mat
	)
	_add_part("Stock", Vector3(0.0, -0.018, 0.16), Vector3(0.046, 0.088, 0.20), accent_mat)
	_add_part("Grip", Vector3(0.0, -0.078, 0.04), Vector3(0.036, 0.095, 0.045), glove_mat)
	_mag_mesh = _add_part(
		"Magazine", Vector3(0.0, -0.08, -0.10), Vector3(0.030, 0.14, 0.052), body_mat
	)
	_bolt_mesh = _add_part(
		"BoltCarrier", Vector3(0.030, 0.018, -0.02), Vector3(0.016, 0.022, 0.075), body_mat
	)
	# Minimal holographic optic frame + glowing red dot aligned with ADS height
	_add_part("OpticBase", Vector3(0.0, 0.048, -0.03), Vector3(0.038, 0.018, 0.08), body_mat)
	_add_part("OpticLeft", Vector3(-0.020, 0.080, -0.03), Vector3(0.008, 0.052, 0.05), body_mat)
	_add_part("OpticRight", Vector3(0.020, 0.080, -0.03), Vector3(0.008, 0.052, 0.05), body_mat)
	_add_part("OpticTop", Vector3(0.0, 0.106, -0.03), Vector3(0.048, 0.008, 0.05), body_mat)
	_add_part("RedDot", Vector3(0.0, 0.082, -0.03), Vector3(0.005, 0.005, 0.005), dot_mat)
	# Gloved hands and sleeves
	_add_part("RightHand", Vector3(0.0, -0.09, 0.05), Vector3(0.068, 0.075, 0.095), glove_mat)
	_add_part(
		"RightArm",
		Vector3(0.09, -0.15, 0.24),
		Vector3(0.076, 0.076, 0.34),
		sleeve_mat,
		Vector3(deg_to_rad(14.0), deg_to_rad(-18.0), 0.0)
	)
	_add_part("LeftHand", Vector3(-0.01, -0.025, -0.25), Vector3(0.072, 0.068, 0.095), glove_mat)
	_add_part(
		"LeftArm",
		Vector3(-0.14, -0.12, -0.02),
		Vector3(0.078, 0.078, 0.36),
		sleeve_mat,
		Vector3(deg_to_rad(12.0), deg_to_rad(28.0), 0.0)
	)
	muzzle_point.position = Vector3(0.0, 0.015, -0.22 - barrel_len)
	ejection_point.position = Vector3(0.05, 0.02, -0.02)


func _build_pistol(
	body_mat: StandardMaterial3D,
	accent_mat: StandardMaterial3D,
	glove_mat: StandardMaterial3D,
	sleeve_mat: StandardMaterial3D,
	dot_mat: StandardMaterial3D,
	barrel_len: float
) -> void:
	_add_part("Frame", Vector3(0.0, -0.01, -0.06), Vector3(0.036, 0.044, 0.20), accent_mat)
	_bolt_mesh = _add_part(
		"Slide", Vector3(0.0, 0.022, -0.06), Vector3(0.038, 0.032, 0.20), body_mat
	)
	_add_part(
		"Barrel",
		Vector3(0.0, 0.022, -0.06 - barrel_len * 0.5),
		Vector3(0.016, 0.016, barrel_len),
		body_mat
	)
	_add_part("Grip", Vector3(0.0, -0.07, 0.02), Vector3(0.034, 0.095, 0.048), body_mat)
	_mag_mesh = _add_part(
		"Magazine", Vector3(0.0, -0.08, 0.02), Vector3(0.026, 0.07, 0.036), body_mat
	)
	_add_part("FrontDot", Vector3(0.0, 0.044, -0.145), Vector3(0.006, 0.006, 0.006), dot_mat)
	_add_part("Hands", Vector3(0.0, -0.075, 0.025), Vector3(0.078, 0.076, 0.09), glove_mat)
	_add_part(
		"RightArm",
		Vector3(0.08, -0.14, 0.20),
		Vector3(0.072, 0.072, 0.30),
		sleeve_mat,
		Vector3(deg_to_rad(14.0), deg_to_rad(-18.0), 0.0)
	)
	muzzle_point.position = Vector3(0.0, 0.022, -0.17 - barrel_len * 0.5)
	ejection_point.position = Vector3(0.035, 0.03, -0.02)


func _add_part(
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: StandardMaterial3D,
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = node_name
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	inst.rotation = rot
	inst.layers = Game.RENDER_VIEWMODEL
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gun_root.add_child(inst)
	return inst


func _make_mat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func _make_unshaded(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat
