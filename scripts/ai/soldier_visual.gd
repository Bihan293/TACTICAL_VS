class_name SoldierVisual
extends Node3D

## Dual-LOD articulated tactical soldier visual designed for smooth 32v32 mobile
## battles:
## - Distant / over-budget bots render as an ultra-light ~80-tri articulated
##   proxy rig (shared materials, zero textures) with full walk/knee/crouch/prone
##   and rifle aim silhouette. When a SoldierProxyBatch is bound, all proxy
##   pieces are written into batched MultiMeshes instead of per-bot nodes.
## - Nearest bots up to MatchConfig.hero_bot_budget() seamlessly swap in the
##   full 17-node GLB soldier rig (soldier_blue/red[_leader].glb).

static var _shared_mats: Dictionary = {}

var muzzle_point: Node3D
var is_hero_lod: bool = false

var _is_enemy: bool = false
var _is_leader: bool = false
var _cast_shadow: bool = true
var _hero_rig: Node3D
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

# Batched proxy binding (used when a SoldierProxyBatch is attached)
var _proxy_batch: SoldierProxyBatch
var _batch_slot: int = -1
var _piece_mm: Array[MultiMesh] = []
var _piece_idx: PackedInt32Array = PackedInt32Array()
var _last_local: Array[Transform3D] = []
var _hidden_xform: Transform3D = Transform3D.IDENTITY

# Legacy per-node articulated proxy fallback (~80 tris total)
var _proxy_rig: Node3D
var _p_body: Node3D
var _p_head: Node3D
var _p_arms: Node3D
var _p_thigh_l: Node3D
var _p_thigh_r: Node3D
var _p_shin_l: Node3D
var _p_shin_r: Node3D

var _flash: MeshInstance3D
var _walk_phase: float = 0.0
var _crouch_blend: float = 0.0
var _prone_blend: float = 0.0
var _flash_timer: float = 0.0
var _death_blend: float = 0.0
var _death_roll_rad: float = 0.0
var _stagger: float = 0.0
var _recoil_kick: float = 0.0
var _is_dead: bool = false


func set_proxy_batch(batch: SoldierProxyBatch) -> void:
	_proxy_batch = batch


func build(is_enemy: bool, is_leader: bool, cast_shadow: bool = true) -> void:
	_release_batch_slot()
	for child in get_children():
		child.queue_free()
	_hero_rig = null
	_pelvis = null
	_spine = null
	_thigh_l = null
	_thigh_r = null
	_shin_l = null
	_shin_r = null
	_head = null
	_proxy_rig = null
	_p_body = null
	_p_head = null
	_p_arms = null
	_p_thigh_l = null
	_p_thigh_r = null
	_p_shin_l = null
	_p_shin_r = null
	_piece_mm.clear()
	_piece_idx.clear()
	_last_local.clear()
	_batch_slot = -1
	_hidden_xform = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	is_hero_lod = false
	_is_enemy = is_enemy
	_is_leader = is_leader
	_cast_shadow = cast_shadow
	_walk_phase = 0.0
	_crouch_blend = 0.0
	_prone_blend = 0.0
	_flash_timer = 0.0
	_death_blend = 0.0
	_death_roll_rad = 0.0
	_stagger = 0.0
	_recoil_kick = 0.0
	_is_dead = false

	if _proxy_batch != null:
		var team_prefix: String = "red" if is_enemy else "blue"
		_batch_slot = _proxy_batch.acquire_slot(
			is_enemy,
			cast_shadow,
			get_shared_material(team_prefix + "_suit"),
			get_shared_material(team_prefix + "_gear"),
			get_shared_material("gun"),
			get_shared_material("helmet_ldr")
		)
		if _batch_slot >= 0:
			_bind_batch_pieces(is_enemy, is_leader)
	if _batch_slot < 0:
		_build_proxy_rig(is_enemy, is_leader, cast_shadow)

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
	_flash.material_override = get_shared_material("flash")
	_flash.layers = Game.RENDER_EFFECTS
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	muzzle_point.add_child(_flash)

	if _batch_slot >= 0:
		_apply_batched_proxy_pose(0.0, 0.0, 0.0, 0.0, 0.0, 0.0)


func set_hero_lod(enabled: bool) -> void:
	if enabled == is_hero_lod:
		return
	if enabled:
		if _hero_rig == null:
			_mount_hero_glb()
		if _hero_rig != null:
			_hero_rig.visible = true
			if _proxy_rig != null:
				_proxy_rig.visible = false
			_hide_batch_slot()
			is_hero_lod = true
	else:
		if _hero_rig != null:
			_hero_rig.visible = false
		if _proxy_rig != null:
			_proxy_rig.visible = true
		if _batch_slot >= 0:
			_write_cached_batch_pose()
		is_hero_lod = false


func trigger_flash() -> void:
	_recoil_kick = 1.0
	if _flash != null:
		_flash.visible = true
		_flash.scale = Vector3.ONE * randf_range(0.75, 1.35)
		_flash_timer = 0.05


func trigger_stagger() -> void:
	_stagger = 1.0


func set_dead(dead: bool) -> void:
	_is_dead = dead
	if dead:
		_death_roll_rad = deg_to_rad(randf_range(-24.0, 24.0))
	else:
		_death_blend = 0.0
		_prone_blend = 0.0
		_crouch_blend = 0.0
		_stagger = 0.0
		_recoil_kick = 0.0
		_walk_phase = 0.0
		_flash_timer = 0.0
		if _flash != null:
			_flash.visible = false
		rotation = Vector3.ZERO
		position = Vector3.ZERO
		if _batch_slot >= 0 and not is_hero_lod:
			_write_cached_batch_pose()


func needs_pose_tick() -> bool:
	if _flash_timer > 0.0:
		return true
	return not _is_dead or _death_blend < 1.0


func update_pose(
	delta: float,
	h_speed: float,
	want_crouch: bool,
	want_prone: bool = false,
	aim_pitch: float = 0.0
) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0 and _flash != null:
			_flash.visible = false

	if _is_dead:
		if _death_blend >= 1.0:
			return
		_death_blend = minf(1.0, _death_blend + delta * 3.8)
		rotation.x = lerpf(0.0, deg_to_rad(-88.0), _death_blend)
		rotation.z = lerpf(0.0, _death_roll_rad, _death_blend)
		position.y = lerpf(0.0, 0.16, _death_blend)
		if _batch_slot >= 0 and not is_hero_lod:
			_write_cached_batch_pose()
		return

	_stagger = maxf(0.0, _stagger - delta * 5.2)
	_recoil_kick = maxf(0.0, _recoil_kick - delta * 9.5)
	var p_target: float = 1.0 if want_prone else 0.0
	var c_target: float = 1.0 if (want_crouch and not want_prone) else 0.0
	_prone_blend = lerpf(_prone_blend, p_target, clampf(delta * 6.0, 0.0, 1.0))
	_crouch_blend = lerpf(_crouch_blend, c_target, clampf(delta * 8.5, 0.0, 1.0))

	# Foot-grounded stride phase proportional to actual distance traveled (no skating!)
	var move_w: float = clampf(h_speed / 2.9, 0.0, 1.25) * (1.0 - _prone_blend)
	var stride_swing: float = 0.0
	var knee_l: float = 0.0
	var knee_r: float = 0.0
	var bob_y: float = 0.0
	if h_speed > 0.18 and _prone_blend < 0.35:
		var cycle_rad: float = (h_speed * delta) * (TAU / 1.48)
		_walk_phase = wrapf(_walk_phase + cycle_rad, 0.0, TAU)
		var amp: float = lerpf(0.52, 0.28, _crouch_blend) * minf(1.0, move_w)
		var s: float = sin(_walk_phase)
		stride_swing = s * amp
		knee_l = maxf(0.0, -cos(_walk_phase)) * 0.56 * minf(1.0, move_w)
		knee_r = maxf(0.0, cos(_walk_phase)) * 0.56 * minf(1.0, move_w)
		bob_y = absf(s) * 0.038 * minf(1.0, move_w)
	else:
		_walk_phase = lerpf(_walk_phase, 0.0, clampf(delta * 6.0, 0.0, 1.0))

	var fwd_lean: float = clampf(h_speed * 0.038, 0.0, 0.16) * (1.0 - _prone_blend)
	var clamped_pitch: float = clampf(aim_pitch, -0.45, 0.45)
	rotation.x = lerpf(0.0, deg_to_rad(-84.0), _prone_blend)
	rotation.z = 0.0
	position.y = lerpf(0.0, 0.22, _prone_blend)

	if is_hero_lod and _hero_rig != null and _hero_rig.visible:
		_apply_hero_pose(stride_swing, knee_l, knee_r, bob_y, fwd_lean, clamped_pitch)
	elif _batch_slot >= 0:
		_apply_batched_proxy_pose(stride_swing, knee_l, knee_r, bob_y, fwd_lean, clamped_pitch)
	elif _proxy_rig != null:
		_apply_proxy_pose(stride_swing, knee_l, knee_r, bob_y, fwd_lean, clamped_pitch)

	if muzzle_point != null:
		var m_y: float = lerpf(1.32, 0.92, _crouch_blend)
		muzzle_point.position.y = lerpf(m_y, 0.34, _prone_blend)


func _apply_hero_pose(
	stride: float, knee_l: float, knee_r: float, bob_y: float, lean: float, pitch: float
) -> void:
	var c_thigh: float = -0.70 * _crouch_blend
	var c_shin: float = 1.18 * _crouch_blend
	if _thigh_l != null:
		_thigh_l.rotation.x = _thigh_l_rest_rx + stride + c_thigh
	if _thigh_r != null:
		_thigh_r.rotation.x = _thigh_r_rest_rx - stride + c_thigh
	if _shin_l != null:
		_shin_l.rotation.x = _shin_l_rest_rx + c_shin + knee_l
	if _shin_r != null:
		_shin_r.rotation.x = _shin_r_rest_rx + c_shin + knee_r
	if _pelvis != null:
		_pelvis.position.y = lerpf(_pelvis_rest_y, _pelvis_rest_y - 0.34, _crouch_blend) + bob_y
	if _head != null:
		_head.rotation.x = _head_rest_rx + lerpf(pitch * 0.5, 1.15, _prone_blend)
	if _spine != null:
		_spine.rotation.x = (
			_spine_rest_rx
			+ lean
			+ lerpf(0.0, 0.24, _crouch_blend)
			+ pitch * 0.4
			- _stagger * 0.24
			- _recoil_kick * 0.08
		)


func _apply_proxy_pose(
	stride: float, knee_l: float, knee_r: float, bob_y: float, lean: float, pitch: float
) -> void:
	var c_thigh: float = -0.68 * _crouch_blend
	var c_shin: float = 1.12 * _crouch_blend
	_p_body.position.y = lerpf(0.92, 0.62, _crouch_blend) + bob_y
	_p_body.rotation.x = (
		lean + lerpf(0.0, 0.22, _crouch_blend) - _stagger * 0.22 - _recoil_kick * 0.07
	)
	_p_head.rotation.x = lerpf(pitch * 0.45, 1.15, _prone_blend)
	_p_arms.rotation.x = pitch * 0.7 - _recoil_kick * 0.14
	_p_thigh_l.rotation.x = stride + c_thigh
	_p_thigh_r.rotation.x = -stride + c_thigh
	_p_shin_l.rotation.x = c_shin + knee_l
	_p_shin_r.rotation.x = c_shin + knee_r


func _apply_batched_proxy_pose(
	stride: float, knee_l: float, knee_r: float, bob_y: float, lean: float, pitch: float
) -> void:
	if _proxy_batch == null:
		return
	var c_thigh: float = -0.68 * _crouch_blend
	var c_shin: float = 1.12 * _crouch_blend
	var body_y: float = lerpf(0.92, 0.62, _crouch_blend) + bob_y
	var body_rot: float = (
		lean + lerpf(0.0, 0.22, _crouch_blend) - _stagger * 0.22 - _recoil_kick * 0.07
	)
	var head_rot: float = lerpf(pitch * 0.45, 1.15, _prone_blend)
	var arms_rot: float = pitch * 0.7 - _recoil_kick * 0.14
	var x_axis: Vector3 = Vector3.RIGHT
	var body_xf: Transform3D = Transform3D(Basis(x_axis, body_rot), Vector3(0.0, body_y, 0.0))
	var base_xf: Transform3D = _proxy_batch.global_transform.affine_inverse() * global_transform

	_write_batch_piece(
		SoldierProxyBatch.PIECE_TORSO,
		body_xf * Transform3D(Basis.from_scale(Vector3(0.42, 0.52, 0.24)), Vector3(0.0, 0.28, 0.0)),
		base_xf
	)

	var head_pivot: Transform3D = (
		body_xf * Transform3D(Basis(x_axis, head_rot), Vector3(0.0, 0.62, 0.0))
	)
	_write_batch_piece(
		SoldierProxyBatch.PIECE_HEAD,
		(
			head_pivot
			* Transform3D(Basis.from_scale(Vector3(0.24, 0.24, 0.26)), Vector3(0.0, 0.08, 0.0))
		),
		base_xf
	)
	_write_batch_piece(
		SoldierProxyBatch.PIECE_HELMET,
		(
			head_pivot
			* Transform3D(Basis.from_scale(Vector3(0.28, 0.14, 0.30)), Vector3(0.0, 0.16, 0.0))
		),
		base_xf
	)

	var arms_pivot: Transform3D = (
		body_xf * Transform3D(Basis(x_axis, arms_rot), Vector3(0.08, 0.38, -0.10))
	)
	_write_batch_piece(
		SoldierProxyBatch.PIECE_RIFLE,
		(
			arms_pivot
			* Transform3D(Basis.from_scale(Vector3(0.06, 0.10, 0.78)), Vector3(0.0, 0.0, -0.34))
		),
		base_xf
	)
	_write_batch_piece(
		SoldierProxyBatch.PIECE_ARM_L,
		(
			arms_pivot
			* Transform3D(Basis.from_scale(Vector3(0.11, 0.12, 0.38)), Vector3(-0.22, -0.02, -0.12))
		),
		base_xf
	)
	_write_batch_piece(
		SoldierProxyBatch.PIECE_ARM_R,
		(
			arms_pivot
			* Transform3D(Basis.from_scale(Vector3(0.11, 0.12, 0.34)), Vector3(0.16, -0.02, -0.10))
		),
		base_xf
	)

	var thigh_l_pivot: Transform3D = (
		body_xf * Transform3D(Basis(x_axis, stride + c_thigh), Vector3(-0.12, -0.04, 0.0))
	)
	_write_batch_piece(
		SoldierProxyBatch.PIECE_THIGH_L,
		(
			thigh_l_pivot
			* Transform3D(Basis.from_scale(Vector3(0.15, 0.44, 0.16)), Vector3(0.0, -0.22, 0.0))
		),
		base_xf
	)
	var shin_l_pivot: Transform3D = (
		thigh_l_pivot * Transform3D(Basis(x_axis, c_shin + knee_l), Vector3(0.0, -0.44, 0.0))
	)
	_write_batch_piece(
		SoldierProxyBatch.PIECE_SHIN_L,
		(
			shin_l_pivot
			* Transform3D(Basis.from_scale(Vector3(0.13, 0.42, 0.14)), Vector3(0.0, -0.22, 0.0))
		),
		base_xf
	)

	var thigh_r_pivot: Transform3D = (
		body_xf * Transform3D(Basis(x_axis, -stride + c_thigh), Vector3(0.12, -0.04, 0.0))
	)
	_write_batch_piece(
		SoldierProxyBatch.PIECE_THIGH_R,
		(
			thigh_r_pivot
			* Transform3D(Basis.from_scale(Vector3(0.15, 0.44, 0.16)), Vector3(0.0, -0.22, 0.0))
		),
		base_xf
	)
	var shin_r_pivot: Transform3D = (
		thigh_r_pivot * Transform3D(Basis(x_axis, c_shin + knee_r), Vector3(0.0, -0.44, 0.0))
	)
	_write_batch_piece(
		SoldierProxyBatch.PIECE_SHIN_R,
		(
			shin_r_pivot
			* Transform3D(Basis.from_scale(Vector3(0.13, 0.42, 0.14)), Vector3(0.0, -0.22, 0.0))
		),
		base_xf
	)


func _write_batch_piece(piece: int, local_xf: Transform3D, base_xf: Transform3D) -> void:
	_last_local[piece] = local_xf
	_piece_mm[piece].set_instance_transform(_piece_idx[piece], base_xf * local_xf)


func _write_cached_batch_pose() -> void:
	if (
		_proxy_batch == null
		or _batch_slot < 0
		or _last_local.size() < SoldierProxyBatch.PIECE_COUNT
	):
		return
	var base_xf: Transform3D = _proxy_batch.global_transform.affine_inverse() * global_transform
	for piece in range(SoldierProxyBatch.PIECE_COUNT):
		_piece_mm[piece].set_instance_transform(_piece_idx[piece], base_xf * _last_local[piece])


func _hide_batch_slot() -> void:
	if _batch_slot < 0:
		return
	for piece in range(SoldierProxyBatch.PIECE_COUNT):
		_piece_mm[piece].set_instance_transform(_piece_idx[piece], _hidden_xform)


func _release_batch_slot() -> void:
	if _proxy_batch == null or _batch_slot < 0 or _piece_mm.is_empty():
		return
	for piece in range(_piece_mm.size()):
		_piece_mm[piece].set_instance_transform(_piece_idx[piece], _hidden_xform)


func _bind_batch_pieces(is_enemy: bool, is_leader: bool) -> void:
	for piece in range(SoldierProxyBatch.PIECE_COUNT):
		var binding: Dictionary = _proxy_batch.get_piece_binding(
			_batch_slot, is_enemy, is_leader, piece
		)
		_piece_mm.append(binding["mesh"] as MultiMesh)
		_piece_idx.append(int(binding["index"]))
		_last_local.append(Transform3D.IDENTITY)


func _mount_hero_glb() -> void:
	var path: String = _pick_model_path(_is_enemy, _is_leader)
	_hero_rig = AssetLibrary.instantiate_model(
		path, Game.RENDER_CHARACTERS, _cast_shadow, 180.0, 95.0
	)
	_hero_rig.name = "SoldierGLB"
	add_child(_hero_rig)
	_pelvis = _hero_rig.find_child("Pelvis", true, false) as Node3D
	_spine = _hero_rig.find_child("Spine", true, false) as Node3D
	_thigh_l = _hero_rig.find_child("Thigh_L", true, false) as Node3D
	_thigh_r = _hero_rig.find_child("Thigh_R", true, false) as Node3D
	_shin_l = _hero_rig.find_child("Shin_L", true, false) as Node3D
	_shin_r = _hero_rig.find_child("Shin_R", true, false) as Node3D
	_head = _hero_rig.find_child("Head", true, false) as Node3D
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


func _build_proxy_rig(is_enemy: bool, is_leader: bool, cast_shadow: bool) -> void:
	_proxy_rig = Node3D.new()
	_proxy_rig.name = "SoldierProxy"
	add_child(_proxy_rig)
	var suit_key: String = "red_suit" if is_enemy else "blue_suit"
	var gear_key: String = "red_gear" if is_enemy else "blue_gear"
	var suit_mat: StandardMaterial3D = get_shared_material(suit_key)
	var gear_mat: StandardMaterial3D = get_shared_material(gear_key)
	var gun_mat: StandardMaterial3D = get_shared_material("gun")

	_p_body = Node3D.new()
	_p_body.position = Vector3(0.0, 0.92, 0.0)
	_proxy_rig.add_child(_p_body)

	# Armored torso
	_proxy_box(_p_body, Vector3(0.0, 0.28, 0.0), Vector3(0.42, 0.52, 0.24), gear_mat, cast_shadow)
	# Head + helmet
	_p_head = Node3D.new()
	_p_head.position = Vector3(0.0, 0.62, 0.0)
	_p_body.add_child(_p_head)
	_proxy_box(_p_head, Vector3(0.0, 0.08, 0.0), Vector3(0.24, 0.24, 0.26), suit_mat, cast_shadow)
	var h_mat: StandardMaterial3D = get_shared_material("helmet_ldr") if is_leader else gear_mat
	_proxy_box(_p_head, Vector3(0.0, 0.16, 0.0), Vector3(0.28, 0.14, 0.30), h_mat, cast_shadow)

	# Arms + rifle silhouette
	_p_arms = Node3D.new()
	_p_arms.position = Vector3(0.08, 0.38, -0.10)
	_p_body.add_child(_p_arms)
	_proxy_box(_p_arms, Vector3(0.0, 0.0, -0.34), Vector3(0.06, 0.10, 0.78), gun_mat, false)
	_proxy_box(_p_arms, Vector3(-0.22, -0.02, -0.12), Vector3(0.11, 0.12, 0.38), suit_mat, false)
	_proxy_box(_p_arms, Vector3(0.16, -0.02, -0.10), Vector3(0.11, 0.12, 0.34), suit_mat, false)

	# Hinged left & right legs
	_p_thigh_l = _make_proxy_leg(-0.12, suit_mat, gear_mat, cast_shadow)
	_p_shin_l = _p_thigh_l.get_child(1) as Node3D
	_p_thigh_r = _make_proxy_leg(0.12, suit_mat, gear_mat, cast_shadow)
	_p_shin_r = _p_thigh_r.get_child(1) as Node3D


func _make_proxy_leg(
	x_off: float, suit_mat: StandardMaterial3D, boot_mat: StandardMaterial3D, cast_shadow: bool
) -> Node3D:
	var thigh: Node3D = Node3D.new()
	thigh.position = Vector3(x_off, -0.04, 0.0)
	_p_body.add_child(thigh)
	_proxy_box(thigh, Vector3(0.0, -0.22, 0.0), Vector3(0.15, 0.44, 0.16), suit_mat, cast_shadow)
	var shin: Node3D = Node3D.new()
	shin.position = Vector3(0.0, -0.44, 0.0)
	thigh.add_child(shin)
	_proxy_box(shin, Vector3(0.0, -0.22, 0.0), Vector3(0.13, 0.42, 0.14), boot_mat, cast_shadow)
	return thigh


func _proxy_box(
	parent: Node3D, pos: Vector3, size: Vector3, mat: StandardMaterial3D, cast_shadow: bool
) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.layers = Game.RENDER_CHARACTERS
	mi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	mi.visibility_range_end = 195.0
	parent.add_child(mi)


static func get_shared_material(key: String) -> StandardMaterial3D:
	if _shared_mats.has(key):
		return _shared_mats[key] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.roughness = 0.90
	match key:
		"blue_suit":
			mat.albedo_color = Color(0.24, 0.34, 0.25)
		"blue_gear":
			mat.albedo_color = Color(0.18, 0.32, 0.46)
		"red_suit":
			mat.albedo_color = Color(0.42, 0.34, 0.24)
		"red_gear":
			mat.albedo_color = Color(0.46, 0.20, 0.17)
		"helmet_ldr":
			mat.albedo_color = Color(0.58, 0.48, 0.24)
		"gun":
			mat.albedo_color = Color(0.12, 0.12, 0.13)
			mat.roughness = 0.55
		_:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color(1.0, 0.80, 0.30, 0.94)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shared_mats[key] = mat
	return mat


func _pick_model_path(is_enemy: bool, is_leader: bool) -> String:
	if is_enemy:
		return "soldiers/soldier_red_leader.glb" if is_leader else "soldiers/soldier_red.glb"
	return "soldiers/soldier_blue_leader.glb" if is_leader else "soldiers/soldier_blue.glb"
