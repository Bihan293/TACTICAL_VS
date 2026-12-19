class_name SoldierVisual
extends Node3D

## Hosts a real 17-node GLB soldier rig (soldier_blue / soldier_blue_leader /
## soldier_red / soldier_red_leader). Caches Pelvis/Spine/Thigh nodes once and
## layers walk stride, crouch tuck, hit stagger, muzzle flash and death fall on
## top of the baked low-ready IK pose.

var muzzle_point: Node3D

var _rig: Node3D
var _pelvis: Node3D
var _spine: Node3D
var _thigh_l: Node3D
var _thigh_r: Node3D
var _shin_l: Node3D
var _shin_r: Node3D
var _head: Node3D
var _pelvis_rest_y: float = 0.945
var _spine_rest_rx: float = 0.0
var _thigh_l_rest_rx: float = 0.0
var _thigh_r_rest_rx: float = 0.0
var _shin_l_rest_rx: float = 0.0
var _shin_r_rest_rx: float = 0.0
var _head_rest_rx: float = 0.0
var _flash: MeshInstance3D
var _walk_phase: float = 0.0
var _crouch_blend: float = 0.0
var _prone_blend: float = 0.0
var _flash_timer: float = 0.0
var _death_blend: float = 0.0
var _stagger: float = 0.0
var _recoil_kick: float = 0.0
var _is_dead: bool = false


func build(is_enemy: bool, is_leader: bool, cast_shadow: bool = true) -> void:
	for child in get_children():
		child.queue_free()

	var path: String = _pick_model_path(is_enemy, is_leader)
	_rig = AssetLibrary.instantiate_model(path, Game.RENDER_CHARACTERS, cast_shadow, 180.0, 95.0)
	_rig.name = "SoldierGLB"
	add_child(_rig)

	_pelvis = _rig.find_child("Pelvis", true, false) as Node3D
	_spine = _rig.find_child("Spine", true, false) as Node3D
	_thigh_l = _rig.find_child("Thigh_L", true, false) as Node3D
	_thigh_r = _rig.find_child("Thigh_R", true, false) as Node3D
	_shin_l = _rig.find_child("Shin_L", true, false) as Node3D
	_shin_r = _rig.find_child("Shin_R", true, false) as Node3D
	_head = _rig.find_child("Head", true, false) as Node3D
	if _pelvis != null:
		_pelvis_rest_y = _pelvis.position.y
	if _spine != null:
		_spine_rest_rx = _spine.rotation.x
	if _thigh_l != null:
		_thigh_l_rest_rx = _thigh_l.rotation.x
	if _thigh_r != null:
		_thigh_r_rest_rx = _thigh_r.rotation.x
	if _shin_l != null:
		_shin_l_rest_rx = _shin_l.rotation.x
	if _shin_r != null:
		_shin_r_rest_rx = _shin_r.rotation.x
	if _head != null:
		_head_rest_rx = _head.rotation.x

	muzzle_point = Node3D.new()
	muzzle_point.name = "MuzzlePoint"
	muzzle_point.position = Vector3(0.08, 1.32, -0.78)
	add_child(muzzle_point)

	_flash = MeshInstance3D.new()
	var sp: SphereMesh = SphereMesh.new()
	sp.radius = 0.12
	sp.height = 0.24
	sp.radial_segments = 6
	sp.rings = 4
	_flash.mesh = sp
	var fm: StandardMaterial3D = StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.80, 0.30, 0.94)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash.material_override = fm
	_flash.layers = Game.RENDER_EFFECTS
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	muzzle_point.add_child(_flash)


func trigger_flash() -> void:
	_recoil_kick = 1.0
	if _flash != null:
		_flash.visible = true
		_flash.scale = Vector3.ONE * randf_range(0.75, 1.35)
		_flash_timer = 0.045


func trigger_stagger() -> void:
	_stagger = 1.0


func set_dead(dead: bool) -> void:
	_is_dead = dead
	if not dead:
		_death_blend = 0.0
		_prone_blend = 0.0
		_crouch_blend = 0.0
		_stagger = 0.0
		rotation = Vector3.ZERO
		position = Vector3.ZERO


func update_pose(
	delta: float, h_speed: float, want_crouch: bool, want_prone: bool = false
) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0 and _flash != null:
			_flash.visible = false

	if _is_dead:
		_death_blend = minf(1.0, _death_blend + delta * 3.8)
		rotation.x = lerpf(0.0, deg_to_rad(-88.0), _death_blend)
		position.y = lerpf(0.0, 0.18, _death_blend)
		return

	_stagger = maxf(0.0, _stagger - delta * 5.0)
	_recoil_kick = maxf(0.0, _recoil_kick - delta * 9.0)
	var p_target: float = 1.0 if want_prone else 0.0
	var c_target: float = 1.0 if (want_crouch and not want_prone) else 0.0
	_prone_blend = lerpf(_prone_blend, p_target, clampf(delta * 6.5, 0.0, 1.0))
	_crouch_blend = lerpf(_crouch_blend, c_target, clampf(delta * 8.0, 0.0, 1.0))

	var stride_swing: float = 0.0
	if h_speed > 0.25 and _prone_blend < 0.5:
		_walk_phase += delta * (4.2 + h_speed * 2.0)
		stride_swing = sin(_walk_phase) * clampf(h_speed / 3.6, 0.2, 1.0) * 0.48
	# Crouch visibly bends knees & lowers torso; Prone flattens soldier to ground
	var crouch_thigh: float = -0.68 * _crouch_blend
	var crouch_shin: float = 1.15 * _crouch_blend
	if _thigh_l != null:
		_thigh_l.rotation.x = _thigh_l_rest_rx + stride_swing + crouch_thigh
	if _thigh_r != null:
		_thigh_r.rotation.x = _thigh_r_rest_rx - stride_swing + crouch_thigh
	if _shin_l != null:
		_shin_l.rotation.x = _shin_l_rest_rx + crouch_shin
	if _shin_r != null:
		_shin_r.rotation.x = _shin_r_rest_rx + crouch_shin
	if _pelvis != null:
		_pelvis.position.y = lerpf(_pelvis_rest_y, _pelvis_rest_y - 0.34, _crouch_blend)
	if _head != null:
		_head.rotation.x = _head_rest_rx + lerpf(0.0, 1.12, _prone_blend)
	if muzzle_point != null:
		var m_y: float = lerpf(1.32, 0.92, _crouch_blend)
		muzzle_point.position.y = lerpf(m_y, 0.34, _prone_blend)
	rotation.x = lerpf(0.0, deg_to_rad(-82.0), _prone_blend)
	position.y = lerpf(0.0, 0.22, _prone_blend)
	if _spine != null:
		_spine.rotation.x = (
			_spine_rest_rx + lerpf(0.0, 0.22, _crouch_blend) - _stagger * 0.25 - _recoil_kick * 0.08
		)


func _pick_model_path(is_enemy: bool, is_leader: bool) -> String:
	if is_enemy:
		return "soldiers/soldier_red_leader.glb" if is_leader else "soldiers/soldier_red.glb"
	return "soldiers/soldier_blue_leader.glb" if is_leader else "soldiers/soldier_blue.glb"
