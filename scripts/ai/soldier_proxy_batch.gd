class_name SoldierProxyBatch
extends Node3D

## Batched MultiMesh renderer for all articulated soldier proxy rigs (32v32):
## replaces ~640 per-bot MeshInstance3D nodes with 9 shared material/shadow
## lanes built from one unit BoxMesh. Hero GLB LOD stays per-bot.

const PIECE_TORSO: int = 0
const PIECE_HEAD: int = 1
const PIECE_HELMET: int = 2
const PIECE_RIFLE: int = 3
const PIECE_ARM_L: int = 4
const PIECE_ARM_R: int = 5
const PIECE_THIGH_L: int = 6
const PIECE_THIGH_R: int = 7
const PIECE_SHIN_L: int = 8
const PIECE_SHIN_R: int = 9
const PIECE_COUNT: int = 10
const WORLD_AABB: AABB = AABB(Vector3(-260.0, -40.0, -260.0), Vector3(520.0, 180.0, 520.0))

var _capacity: int = 64
var _next_slot: int = 0
var _cast_shadow: bool = true
var _unit_box: BoxMesh
var _hidden_xform: Transform3D = Transform3D.IDENTITY
var _lanes_created: int = 0
var _blue_built: bool = false
var _red_built: bool = false
var _blue_piece_mm: Array[MultiMesh] = []
var _blue_piece_base: Array[int] = []
var _blue_piece_stride: Array[int] = []
var _red_piece_mm: Array[MultiMesh] = []
var _red_piece_base: Array[int] = []
var _red_piece_stride: Array[int] = []
var _leader_helmet_mm: MultiMesh
var _leader_helmet_mat: StandardMaterial3D


func _init(capacity: int = 64) -> void:
	_capacity = maxi(1, capacity)
	_unit_box = BoxMesh.new()
	_unit_box.size = Vector3.ONE
	_hidden_xform = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)


func acquire_slot(
	is_enemy: bool,
	cast_shadow: bool,
	suit_mat: StandardMaterial3D,
	gear_mat: StandardMaterial3D,
	gun_mat: StandardMaterial3D,
	helmet_mat: StandardMaterial3D
) -> int:
	if _next_slot >= _capacity:
		return -1
	_cast_shadow = cast_shadow
	_leader_helmet_mat = helmet_mat
	if is_enemy:
		if not _red_built:
			_build_team_lanes(true, suit_mat, gear_mat, gun_mat)
			_red_built = true
	else:
		if not _blue_built:
			_build_team_lanes(false, suit_mat, gear_mat, gun_mat)
			_blue_built = true
	var slot: int = _next_slot
	_next_slot += 1
	return slot


func get_piece_binding(slot: int, is_enemy: bool, is_leader: bool, piece: int) -> Dictionary:
	if piece == PIECE_HELMET and is_leader and _leader_helmet_mat != null:
		if _leader_helmet_mm == null:
			_leader_helmet_mm = _create_lane(_leader_helmet_mat, true, _capacity)
		return {"mesh": _leader_helmet_mm, "index": slot}
	if is_enemy:
		return {
			"mesh": _red_piece_mm[piece],
			"index": slot * _red_piece_stride[piece] + _red_piece_base[piece],
		}
	return {
		"mesh": _blue_piece_mm[piece],
		"index": slot * _blue_piece_stride[piece] + _blue_piece_base[piece],
	}


func _build_team_lanes(
	is_enemy: bool,
	suit_mat: StandardMaterial3D,
	gear_mat: StandardMaterial3D,
	gun_mat: StandardMaterial3D
) -> void:
	var suit_shadow: MultiMesh = _create_lane(suit_mat, true, _capacity * 3)
	var gear_shadow: MultiMesh = _create_lane(gear_mat, true, _capacity * 4)
	var suit_lite: MultiMesh = _create_lane(suit_mat, false, _capacity * 2)
	var gun_lite: MultiMesh = _create_lane(gun_mat, false, _capacity)
	var mm_arr: Array[MultiMesh] = _red_piece_mm if is_enemy else _blue_piece_mm
	var base_arr: Array[int] = _red_piece_base if is_enemy else _blue_piece_base
	var stride_arr: Array[int] = _red_piece_stride if is_enemy else _blue_piece_stride
	mm_arr.resize(PIECE_COUNT)
	base_arr.resize(PIECE_COUNT)
	stride_arr.resize(PIECE_COUNT)
	_assign_piece(mm_arr, base_arr, stride_arr, PIECE_HEAD, suit_shadow, 0, 3)
	_assign_piece(mm_arr, base_arr, stride_arr, PIECE_THIGH_L, suit_shadow, 1, 3)
	_assign_piece(mm_arr, base_arr, stride_arr, PIECE_THIGH_R, suit_shadow, 2, 3)
	_assign_piece(mm_arr, base_arr, stride_arr, PIECE_TORSO, gear_shadow, 0, 4)
	_assign_piece(mm_arr, base_arr, stride_arr, PIECE_HELMET, gear_shadow, 1, 4)
	_assign_piece(mm_arr, base_arr, stride_arr, PIECE_SHIN_L, gear_shadow, 2, 4)
	_assign_piece(mm_arr, base_arr, stride_arr, PIECE_SHIN_R, gear_shadow, 3, 4)
	_assign_piece(mm_arr, base_arr, stride_arr, PIECE_ARM_L, suit_lite, 0, 2)
	_assign_piece(mm_arr, base_arr, stride_arr, PIECE_ARM_R, suit_lite, 1, 2)
	_assign_piece(mm_arr, base_arr, stride_arr, PIECE_RIFLE, gun_lite, 0, 1)


func _assign_piece(
	mm_arr: Array[MultiMesh],
	base_arr: Array[int],
	stride_arr: Array[int],
	piece: int,
	mm: MultiMesh,
	base: int,
	stride: int
) -> void:
	mm_arr[piece] = mm
	base_arr[piece] = base
	stride_arr[piece] = stride


func _create_lane(mat: StandardMaterial3D, casts_shadow: bool, count: int) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _unit_box
	mm.instance_count = maxi(1, count)
	for i in range(mm.instance_count):
		mm.set_instance_transform(i, _hidden_xform)
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = "ProxyLane_%d" % _lanes_created
	_lanes_created += 1
	inst.multimesh = mm
	inst.material_override = mat
	inst.layers = Game.RENDER_CHARACTERS
	inst.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if casts_shadow and _cast_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	inst.custom_aabb = WORLD_AABB
	add_child(inst)
	return mm
