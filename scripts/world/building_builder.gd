class_name BuildingBuilder
extends RefCounted

## Constructs genuinely ENTERABLE multi-room tactical buildings for
## CHERNOVODSK VALLEY: hollow walls sliced cleanly around real doorway and
## window openings (exact visual/physics match), accessible 2nd floors via
## smooth sloped stair ramps, drive-through vehicle garages, warehouses,
## fortified command bunkers and guard watchtowers.

const WALL_T: float = 0.28

var _parent: Node3D
var _mats: SurfaceMaterials
var _shadows_on: bool = true
var _dist_scale: float = 1.0
var _batches: Dictionary = {}
var _collider_bodies: Dictionary = {}


func setup(
	parent: Node3D, mats: SurfaceMaterials, shadows_on: bool = true, dist_scale: float = 1.0
) -> void:
	_parent = parent
	_mats = mats
	_shadows_on = shadows_on
	_dist_scale = clampf(dist_scale, 0.5, 1.0)
	_batches.clear()
	_collider_bodies.clear()


func commit() -> void:
	if _parent == null:
		return
	var unit_box: BoxMesh = BoxMesh.new()
	unit_box.size = Vector3.ONE
	var batch_idx: int = 0
	for key in _batches.keys():
		var entry: Dictionary = _batches[key] as Dictionary
		var xforms: Array = entry["transforms"] as Array
		if xforms.is_empty():
			continue
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = unit_box
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i] as Transform3D)
		var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
		inst.name = "BuildingBatch_%d" % batch_idx
		batch_idx += 1
		inst.multimesh = mm
		inst.material_override = entry["mat"] as Material
		inst.layers = Game.RENDER_WORLD
		inst.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if bool(entry["shadow"])
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		if _dist_scale < 0.7:
			inst.visibility_range_end = 280.0 * _dist_scale
		_parent.add_child(inst)
	_batches.clear()
	_collider_bodies.clear()


func add_house_2f(
	node_name: String, pos: Vector3, rot_y_deg: float, use_olive: bool = false
) -> Node3D:
	var root: Node3D = _make_root(node_name, pos, rot_y_deg)
	var wall_mat: StandardMaterial3D = _mats.plaster_olive if use_olive else _mats.plaster_cream
	var trim_mat: StandardMaterial3D = _mats.brick
	var hw: float = 5.5
	var hd: float = 4.5
	var y0: float = 0.06
	var h1: float = 3.10
	var y1: float = y0 + h1 + 0.16
	var h2: float = 2.95

	# Foundation slab & entry floor
	_box(root, Vector3(0.0, -0.06, 0.0), Vector3(11.3, 0.24, 9.3), _mats.concrete_slab, true)
	# Ground floor outer walls with real doors & windows
	_wall_x(
		root,
		hd - WALL_T * 0.5,
		11.0,
		y0,
		h1,
		wall_mat,
		Game.SURFACE_CONCRETE,
		[
			{"c": 0.0, "w": 1.85, "b": 0.0, "h": 2.38},
			{"c": -3.2, "w": 1.55, "b": 0.92, "h": 1.25},
			{"c": 3.2, "w": 1.55, "b": 0.92, "h": 1.25},
		]
	)
	_wall_x(
		root,
		-hd + WALL_T * 0.5,
		11.0,
		y0,
		h1,
		wall_mat,
		Game.SURFACE_CONCRETE,
		[
			{"c": 2.2, "w": 1.80, "b": 0.0, "h": 2.38},
			{"c": -2.6, "w": 1.70, "b": 0.92, "h": 1.25},
		]
	)
	_wall_z(
		root,
		-hw + WALL_T * 0.5,
		9.0 - WALL_T * 2.0,
		y0,
		h1,
		wall_mat,
		Game.SURFACE_CONCRETE,
		[
			{"c": -1.8, "w": 1.50, "b": 0.92, "h": 1.25},
			{"c": 1.8, "w": 1.50, "b": 0.92, "h": 1.25},
		]
	)
	_wall_z(
		root,
		hw - WALL_T * 0.5,
		9.0 - WALL_T * 2.0,
		y0,
		h1,
		wall_mat,
		Game.SURFACE_CONCRETE,
		[
			{"c": 1.9, "w": 1.50, "b": 0.92, "h": 1.25},
		]
	)
	# Interior room partition with wide archway
	_wall_z(
		root,
		-0.9,
		9.0 - WALL_T * 2.0,
		y0,
		h1,
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		[{"c": 1.6, "w": 2.0, "b": 0.0, "h": 2.45}]
	)

	# 2nd floor slabs leaving an open stairwell on +X side (x in 3.35..5.25, z in -1.65..4.22)
	_box(root, Vector3(-1.05, y1 - 0.08, 0.0), Vector3(8.8, 0.16, 8.75), _mats.floor_wood, true)
	_box(root, Vector3(4.30, y1 - 0.08, -2.95), Vector3(1.92, 0.16, 2.60), _mats.floor_wood, true)
	# Stair safety rail along stairwell cutout edge
	_box(root, Vector3(3.32, y1 + 0.48, 1.05), Vector3(0.10, 0.96, 5.20), _mats.wood, false)
	# Smooth staircase climbing from front-east (+Z) to rear-east landing (-Z)
	_add_stair_ramp(root, Vector3(4.30, y0, 3.25), Vector3(4.30, y1, -1.65), 1.65, 12, _mats.wood)

	# 2nd floor outer walls with overlook windows on all sides
	_wall_x(
		root,
		hd - WALL_T * 0.5,
		11.0,
		y1,
		h2,
		trim_mat,
		Game.SURFACE_CONCRETE,
		[
			{"c": -3.0, "w": 1.65, "b": 0.90, "h": 1.28},
			{"c": 0.3, "w": 1.65, "b": 0.90, "h": 1.28},
			{"c": 3.4, "w": 1.45, "b": 0.90, "h": 1.28},
		]
	)
	_wall_x(
		root,
		-hd + WALL_T * 0.5,
		11.0,
		y1,
		h2,
		trim_mat,
		Game.SURFACE_CONCRETE,
		[
			{"c": -2.8, "w": 1.65, "b": 0.90, "h": 1.28},
			{"c": 1.8, "w": 1.65, "b": 0.90, "h": 1.28},
		]
	)
	_wall_z(
		root,
		-hw + WALL_T * 0.5,
		9.0 - WALL_T * 2.0,
		y1,
		h2,
		trim_mat,
		Game.SURFACE_CONCRETE,
		[
			{"c": -1.8, "w": 1.55, "b": 0.90, "h": 1.28},
			{"c": 1.8, "w": 1.55, "b": 0.90, "h": 1.28},
		]
	)
	_wall_z(
		root,
		hw - WALL_T * 0.5,
		9.0 - WALL_T * 2.0,
		y1,
		h2,
		trim_mat,
		Game.SURFACE_CONCRETE,
		[
			{"c": -2.5, "w": 1.45, "b": 0.90, "h": 1.28},
			{"c": 1.8, "w": 1.55, "b": 0.90, "h": 1.28},
		]
	)
	_wall_z(
		root,
		-0.9,
		9.0 - WALL_T * 2.0,
		y1,
		h2,
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		[{"c": 1.2, "w": 1.9, "b": 0.0, "h": 2.4}]
	)

	# Pitched overhanging tile roof
	_add_pitched_roof(root, y1 + h2, 12.1, 10.1, 1.55, _mats.roof_tile)
	return root


func add_cottage_1f(
	node_name: String, pos: Vector3, rot_y_deg: float, use_brick: bool = false
) -> Node3D:
	var root: Node3D = _make_root(node_name, pos, rot_y_deg)
	var wall_mat: StandardMaterial3D = _mats.brick if use_brick else _mats.plaster_cream
	var hw: float = 4.6
	var hd: float = 3.5
	var y0: float = 0.06
	var h: float = 3.05

	_box(root, Vector3(0.0, -0.06, 0.35), Vector3(9.5, 0.24, 8.2), _mats.concrete_slab, true)
	# Front porch awning columns
	_box(root, Vector3(-2.0, y0 + 1.4, hd + 1.1), Vector3(0.18, 2.8, 0.18), _mats.wood, false)
	_box(root, Vector3(2.0, y0 + 1.4, hd + 1.1), Vector3(0.18, 2.8, 0.18), _mats.wood, false)
	_box(root, Vector3(0.0, y0 + 2.86, hd + 0.65), Vector3(4.6, 0.14, 1.4), _mats.roof_metal, false)

	_wall_x(
		root,
		hd - WALL_T * 0.5,
		9.2,
		y0,
		h,
		wall_mat,
		Game.SURFACE_CONCRETE,
		[
			{"c": 0.0, "w": 1.80, "b": 0.0, "h": 2.35},
			{"c": -2.7, "w": 1.45, "b": 0.92, "h": 1.22},
			{"c": 2.7, "w": 1.45, "b": 0.92, "h": 1.22},
		]
	)
	_wall_x(
		root,
		-hd + WALL_T * 0.5,
		9.2,
		y0,
		h,
		wall_mat,
		Game.SURFACE_CONCRETE,
		[
			{"c": -1.8, "w": 1.75, "b": 0.0, "h": 2.35},
			{"c": 2.2, "w": 1.50, "b": 0.92, "h": 1.22},
		]
	)
	_wall_z(
		root,
		-hw + WALL_T * 0.5,
		7.0 - WALL_T * 2.0,
		y0,
		h,
		wall_mat,
		Game.SURFACE_CONCRETE,
		[{"c": 0.0, "w": 1.55, "b": 0.92, "h": 1.22}]
	)
	_wall_z(
		root,
		hw - WALL_T * 0.5,
		7.0 - WALL_T * 2.0,
		y0,
		h,
		wall_mat,
		Game.SURFACE_CONCRETE,
		[{"c": 0.0, "w": 1.55, "b": 0.92, "h": 1.22}]
	)
	_wall_z(
		root,
		0.4,
		7.0 - WALL_T * 2.0,
		y0,
		h,
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		[{"c": -1.0, "w": 1.85, "b": 0.0, "h": 2.38}]
	)
	_add_pitched_roof(root, y0 + h, 10.2, 8.2, 1.35, _mats.roof_tile)
	return root


func add_garage(node_name: String, pos: Vector3, rot_y_deg: float) -> Node3D:
	# Drive-through motor pool bay sized for Humvees/trucks (5.6m wide x 4.0m tall)
	var root: Node3D = _make_root(node_name, pos, rot_y_deg)
	var hw: float = 5.4
	var hd: float = 4.6
	var y0: float = 0.06
	var h: float = 4.75

	_box(root, Vector3(0.0, -0.06, 0.0), Vector3(11.4, 0.24, 9.8), _mats.concrete_slab, true)
	_wall_x(
		root,
		hd - WALL_T * 0.5,
		10.8,
		y0,
		h,
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		[{"c": 0.0, "w": 5.6, "b": 0.0, "h": 4.0}]
	)
	_wall_x(
		root,
		-hd + WALL_T * 0.5,
		10.8,
		y0,
		h,
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		[{"c": 0.0, "w": 5.6, "b": 0.0, "h": 4.0}]
	)
	_wall_z(
		root,
		-hw + WALL_T * 0.5,
		9.2 - WALL_T * 2.0,
		y0,
		h,
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		[
			{"c": 0.0, "w": 1.65, "b": 0.0, "h": 2.38},
			{"c": -2.4, "w": 1.4, "b": 2.5, "h": 0.9},
			{"c": 2.4, "w": 1.4, "b": 2.5, "h": 0.9},
		]
	)
	_wall_z(
		root,
		hw - WALL_T * 0.5,
		9.2 - WALL_T * 2.0,
		y0,
		h,
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		[
			{"c": -2.2, "w": 1.6, "b": 1.1, "h": 1.2},
			{"c": 2.2, "w": 1.6, "b": 1.1, "h": 1.2},
		]
	)
	# Yellow hazard apron stripes inside threshold
	_box(root, Vector3(0.0, 0.075, hd - 0.1), Vector3(5.6, 0.03, 0.35), _mats.hazard, false)
	_box(root, Vector3(0.0, 0.075, -hd + 0.1), Vector3(5.6, 0.03, 0.35), _mats.hazard, false)
	_box(root, Vector3(0.0, y0 + h + 0.12, 0.0), Vector3(11.6, 0.24, 10.2), _mats.roof_metal, true)
	return root


func add_warehouse(node_name: String, pos: Vector3, rot_y_deg: float) -> Node3D:
	# Large industrial enterable hall (18 x 11 m) with cargo bays & overlook mezzanine
	var root: Node3D = _make_root(node_name, pos, rot_y_deg)
	var hw: float = 9.0
	var hd: float = 5.5
	var y0: float = 0.06
	var h: float = 6.0

	_box(root, Vector3(0.0, -0.06, 0.0), Vector3(18.6, 0.24, 11.6), _mats.concrete_slab, true)
	_wall_x(
		root,
		hd - WALL_T * 0.5,
		18.0,
		y0,
		h,
		_mats.brick,
		Game.SURFACE_CONCRETE,
		[
			{"c": 0.0, "w": 5.2, "b": 0.0, "h": 4.2},
			{"c": -5.6, "w": 2.1, "b": 1.4, "h": 1.4},
			{"c": 5.6, "w": 2.1, "b": 1.4, "h": 1.4},
		]
	)
	_wall_x(
		root,
		-hd + WALL_T * 0.5,
		18.0,
		y0,
		h,
		_mats.brick,
		Game.SURFACE_CONCRETE,
		[
			{"c": 0.0, "w": 5.2, "b": 0.0, "h": 4.2},
			{"c": -5.6, "w": 2.1, "b": 1.4, "h": 1.4},
			{"c": 5.6, "w": 2.1, "b": 1.4, "h": 1.4},
		]
	)
	_wall_z(
		root,
		-hw + WALL_T * 0.5,
		11.0 - WALL_T * 2.0,
		y0,
		h,
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		[
			{"c": 0.0, "w": 1.9, "b": 0.0, "h": 2.5},
			{"c": -3.1, "w": 1.8, "b": 3.4, "h": 1.1},
			{"c": 3.1, "w": 1.8, "b": 3.4, "h": 1.1},
		]
	)
	_wall_z(
		root,
		hw - WALL_T * 0.5,
		11.0 - WALL_T * 2.0,
		y0,
		h,
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		[
			{"c": 0.0, "w": 1.9, "b": 0.0, "h": 2.5},
			{"c": -3.1, "w": 1.8, "b": 3.4, "h": 1.1},
			{"c": 3.1, "w": 1.8, "b": 3.4, "h": 1.1},
		]
	)
	# Elevated interior steel/wood mezzanine deck + stair ramp
	_box(root, Vector3(-6.2, y0 + 2.85, -3.1), Vector3(5.0, 0.18, 4.1), _mats.wood, false)
	_box(root, Vector3(-6.2, y0 + 3.42, -1.1), Vector3(5.0, 0.96, 0.12), _mats.metal_rust, false)
	_add_stair_ramp(
		root, Vector3(-3.0, y0, 2.2), Vector3(-4.6, y0 + 2.94, -1.1), 1.4, 10, _mats.metal_rust
	)
	_add_pitched_roof(root, y0 + h, 19.4, 12.2, 1.4, _mats.roof_metal)
	return root


func add_bunker_hq(node_name: String, pos: Vector3, rot_y_deg: float) -> Node3D:
	# Fortified concrete command bunker with accessible parapet roof
	var root: Node3D = _make_root(node_name, pos, rot_y_deg)
	var hw: float = 4.2
	var hd: float = 3.2
	var y0: float = 0.06
	var h: float = 2.95

	_box(root, Vector3(0.0, -0.06, 0.0), Vector3(8.8, 0.24, 6.8), _mats.concrete_slab, true)
	# Front facing slits (+Z)
	_wall_x(
		root,
		hd - WALL_T * 0.5,
		8.4,
		y0,
		h,
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		[
			{"c": -2.0, "w": 2.1, "b": 1.25, "h": 0.65},
			{"c": 2.0, "w": 2.1, "b": 1.25, "h": 0.65},
		]
	)
	# Rear entry doorway (-Z)
	_wall_x(
		root,
		-hd + WALL_T * 0.5,
		8.4,
		y0,
		h,
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		[{"c": 0.0, "w": 1.85, "b": 0.0, "h": 2.35}]
	)
	_wall_z(
		root,
		-hw + WALL_T * 0.5,
		6.4 - WALL_T * 2.0,
		y0,
		h,
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		[{"c": 0.0, "w": 1.8, "b": 1.25, "h": 0.65}]
	)
	_wall_z(
		root,
		hw - WALL_T * 0.5,
		6.4 - WALL_T * 2.0,
		y0,
		h,
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		[{"c": 0.0, "w": 1.8, "b": 1.25, "h": 0.65}]
	)
	# Flat roof + waist-high firing parapets + exterior access ramp
	var ry: float = y0 + h + 0.14
	_box(root, Vector3(0.0, ry - 0.08, 0.0), Vector3(8.8, 0.24, 6.8), _mats.concrete, true)
	_box(root, Vector3(0.0, ry + 0.48, hd), Vector3(8.8, 0.96, 0.24), _mats.concrete_dark, false)
	_box(root, Vector3(-hw, ry + 0.48, 0.0), Vector3(0.24, 0.96, 6.6), _mats.concrete_dark, false)
	_box(root, Vector3(hw, ry + 0.48, 0.0), Vector3(0.24, 0.96, 6.6), _mats.concrete_dark, false)
	_add_stair_ramp(
		root, Vector3(5.2, y0, 2.5), Vector3(5.2, ry + 0.04, -2.5), 1.35, 10, _mats.wood
	)
	_box(root, Vector3(4.8, ry + 0.04, -2.95), Vector3(1.85, 0.14, 1.3), _mats.wood, false)
	return root


func add_watchtower(node_name: String, pos: Vector3, rot_y_deg: float) -> Node3D:
	var root: Node3D = _make_root(node_name, pos, rot_y_deg)
	var deck_y: float = 4.2
	var leg_pos: Array[Vector2] = [
		Vector2(-1.75, -1.75), Vector2(1.75, -1.75), Vector2(-1.75, 1.75), Vector2(1.75, 1.75)
	]
	for lp in leg_pos:
		_box(
			root,
			Vector3(lp.x, deck_y * 0.5 + 1.15, lp.y),
			Vector3(0.28, deck_y + 2.3, 0.28),
			_mats.wood,
			true
		)
	# Platform deck
	_box(root, Vector3(0.0, deck_y, 0.0), Vector3(4.1, 0.20, 4.1), _mats.wood, true)
	# Waist-high cover railings (leave rear opening for stair ramp)
	_box(root, Vector3(0.0, deck_y + 0.60, 1.92), Vector3(4.1, 1.02, 0.18), _mats.sandbag, false)
	_box(root, Vector3(-1.92, deck_y + 0.60, 0.0), Vector3(0.18, 1.02, 3.85), _mats.sandbag, false)
	_box(root, Vector3(1.92, deck_y + 0.60, 0.0), Vector3(0.18, 1.02, 3.85), _mats.sandbag, false)
	_box(
		root, Vector3(-0.95, deck_y + 0.60, -1.92), Vector3(1.85, 1.02, 0.18), _mats.sandbag, false
	)
	# Shelter roof
	_box(root, Vector3(0.0, deck_y + 2.38, 0.0), Vector3(4.5, 0.18, 4.5), _mats.roof_metal, true)
	# Exterior side stair ramp climbing up to rear deck opening
	_add_stair_ramp(
		root, Vector3(1.0, 0.0, -7.8), Vector3(1.0, deck_y + 0.08, -1.9), 1.45, 14, _mats.wood
	)
	return root


func _make_root(node_name: String, pos: Vector3, rot_y_deg: float) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = node_name
	n.position = pos
	n.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	_parent.add_child(n)
	return n


func _wall_x(
	parent: Node3D,
	z_pos: float,
	total_w: float,
	base_y: float,
	height: float,
	mat: StandardMaterial3D,
	surface: StringName,
	openings: Array[Dictionary]
) -> void:
	var sorted: Array[Dictionary] = openings.duplicate()
	sorted.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool: return float(a["c"]) < float(b["c"])
	)
	var cur: float = -total_w * 0.5
	var end_x: float = total_w * 0.5
	for op in sorted:
		var oc: float = float(op["c"])
		var ow: float = float(op["w"])
		var ob: float = float(op["b"])
		var oh: float = float(op["h"])
		var left_e: float = maxf(cur, oc - ow * 0.5)
		var right_e: float = minf(end_x, oc + ow * 0.5)
		if left_e - cur > 0.06:
			_solid_seg(
				parent,
				Vector3((cur + left_e) * 0.5, base_y + height * 0.5, z_pos),
				Vector3(left_e - cur, height, WALL_T),
				mat,
				surface
			)
		if ob > 0.04:
			_solid_seg(
				parent,
				Vector3((left_e + right_e) * 0.5, base_y + ob * 0.5, z_pos),
				Vector3(right_e - left_e, ob, WALL_T),
				mat,
				surface
			)
		var top_h: float = height - (ob + oh)
		if top_h > 0.04:
			_solid_seg(
				parent,
				Vector3((left_e + right_e) * 0.5, base_y + ob + oh + top_h * 0.5, z_pos),
				Vector3(right_e - left_e, top_h, WALL_T),
				mat,
				surface
			)
		cur = right_e
	if end_x - cur > 0.06:
		_solid_seg(
			parent,
			Vector3((cur + end_x) * 0.5, base_y + height * 0.5, z_pos),
			Vector3(end_x - cur, height, WALL_T),
			mat,
			surface
		)


func _wall_z(
	parent: Node3D,
	x_pos: float,
	total_len: float,
	base_y: float,
	height: float,
	mat: StandardMaterial3D,
	surface: StringName,
	openings: Array[Dictionary]
) -> void:
	var sorted: Array[Dictionary] = openings.duplicate()
	sorted.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool: return float(a["c"]) < float(b["c"])
	)
	var cur: float = -total_len * 0.5
	var end_z: float = total_len * 0.5
	for op in sorted:
		var oc: float = float(op["c"])
		var ow: float = float(op["w"])
		var ob: float = float(op["b"])
		var oh: float = float(op["h"])
		var low_e: float = maxf(cur, oc - ow * 0.5)
		var hi_e: float = minf(end_z, oc + ow * 0.5)
		if low_e - cur > 0.06:
			_solid_seg(
				parent,
				Vector3(x_pos, base_y + height * 0.5, (cur + low_e) * 0.5),
				Vector3(WALL_T, height, low_e - cur),
				mat,
				surface
			)
		if ob > 0.04:
			_solid_seg(
				parent,
				Vector3(x_pos, base_y + ob * 0.5, (low_e + hi_e) * 0.5),
				Vector3(WALL_T, ob, hi_e - low_e),
				mat,
				surface
			)
		var top_h: float = height - (ob + oh)
		if top_h > 0.04:
			_solid_seg(
				parent,
				Vector3(x_pos, base_y + ob + oh + top_h * 0.5, (low_e + hi_e) * 0.5),
				Vector3(WALL_T, top_h, hi_e - low_e),
				mat,
				surface
			)
		cur = hi_e
	if end_z - cur > 0.06:
		_solid_seg(
			parent,
			Vector3(x_pos, base_y + height * 0.5, (cur + end_z) * 0.5),
			Vector3(WALL_T, height, end_z - cur),
			mat,
			surface
		)


func _add_stair_ramp(
	parent: Node3D,
	start_pos: Vector3,
	end_pos: Vector3,
	width: float,
	treads: int,
	mat: StandardMaterial3D
) -> void:
	var delta: Vector3 = end_pos - start_pos
	var slope_len: float = delta.length()
	if slope_len < 0.2:
		return
	var fwd: Vector3 = delta / slope_len
	var right: Vector3 = fwd.cross(Vector3.UP)
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	right = right.normalized()
	var up: Vector3 = right.cross(fwd).normalized()
	var thick: float = 0.22
	var center: Vector3 = (start_pos + end_pos) * 0.5 - up * (thick * 0.5)

	# Smooth invisible sloped physics ramp for effortless walking by players & bots
	var ramp_xf: Transform3D = Transform3D(Basis(right, up, -fwd), center)
	_queue_collider_xf(parent, ramp_xf, Vector3(width, thick, slope_len), Game.SURFACE_WOOD)

	# Visible wooden/metal step treads over the smooth ramp
	var depth: float = Vector2(delta.x, delta.z).length() / float(treads) + 0.08
	var rise: float = maxf(0.10, delta.y / float(treads))
	var yaw: float = atan2(delta.x, delta.z)
	for i in range(treads):
		var t: float = (float(i) + 0.5) / float(treads)
		var tp: Vector3 = start_pos.lerp(end_pos, t) - Vector3(0.0, rise * 0.5, 0.0)
		_queue_visual(parent, tp, Vector3(width, rise, depth), Vector3(0.0, yaw, 0.0), mat, false)


func _add_pitched_roof(
	parent: Node3D,
	eave_y: float,
	width_x: float,
	depth_z: float,
	peak_h: float,
	mat: StandardMaterial3D
) -> void:
	var half_z: float = depth_z * 0.5
	var slope_len: float = sqrt(half_z * half_z + peak_h * peak_h) + 0.3
	var theta: float = atan2(peak_h, half_z)
	var cy: float = eave_y + peak_h * 0.5
	_solid_seg_rot(
		parent,
		Vector3(0.0, cy, half_z * 0.5),
		Vector3(width_x, 0.20, slope_len),
		Vector3(theta, 0.0, 0.0),
		mat
	)
	_solid_seg_rot(
		parent,
		Vector3(0.0, cy, -half_z * 0.5),
		Vector3(width_x, 0.20, slope_len),
		Vector3(-theta, 0.0, 0.0),
		mat
	)
	# Ridge beam cap
	_box(
		parent, Vector3(0.0, eave_y + peak_h + 0.06, 0.0), Vector3(width_x, 0.24, 0.34), mat, false
	)


func _solid_seg(
	parent: Node3D, pos: Vector3, size: Vector3, mat: StandardMaterial3D, surface: StringName
) -> void:
	_queue_visual(parent, pos, size, Vector3.ZERO, mat, true)
	_queue_collider(parent, pos, size, Vector3.ZERO, surface)


func _solid_seg_rot(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	rot_rad: Vector3,
	mat: StandardMaterial3D,
	surface: StringName = Game.SURFACE_CONCRETE,
	cast_shadow: bool = true
) -> void:
	_queue_visual(parent, pos, size, rot_rad, mat, cast_shadow)
	_queue_collider(parent, pos, size, rot_rad, surface)


func _box(
	parent: Node3D, pos: Vector3, size: Vector3, mat: StandardMaterial3D, cast_shadow: bool
) -> void:
	_solid_seg_rot(parent, pos, size, Vector3.ZERO, mat, Game.SURFACE_CONCRETE, cast_shadow)


func _queue_visual(
	parent: Node3D,
	pos: Vector3,
	size: Vector3,
	rot_rad: Vector3,
	mat: StandardMaterial3D,
	cast_shadow: bool
) -> void:
	var local_xf: Transform3D = Transform3D(Basis.from_euler(rot_rad), pos)
	var shadow_eff: bool = _shadows_on and cast_shadow
	var key: String = "%d:%d" % [mat.get_instance_id(), 1 if shadow_eff else 0]
	var entry: Dictionary
	if _batches.has(key):
		entry = _batches[key] as Dictionary
	else:
		entry = {"mat": mat, "shadow": shadow_eff, "transforms": []}
		_batches[key] = entry
	var xforms: Array = entry["transforms"] as Array
	var world_in_parent: Transform3D = parent.transform * local_xf
	xforms.append(world_in_parent * Transform3D(Basis.from_scale(size), Vector3.ZERO))


func _queue_collider(
	parent: Node3D, pos: Vector3, size: Vector3, rot_rad: Vector3, surface: StringName
) -> void:
	_queue_collider_xf(parent, Transform3D(Basis.from_euler(rot_rad), pos), size, surface)


func _queue_collider_xf(
	parent: Node3D, local_xf: Transform3D, size: Vector3, surface: StringName
) -> void:
	if parent == null:
		return
	var root_id: int = parent.get_instance_id()
	var per_root: Dictionary
	if _collider_bodies.has(root_id):
		per_root = _collider_bodies[root_id] as Dictionary
	else:
		per_root = {}
		_collider_bodies[root_id] = per_root
	var body: StaticBody3D
	if per_root.has(surface):
		body = per_root[surface] as StaticBody3D
	else:
		body = StaticBody3D.new()
		body.name = "Static_%s" % str(surface)
		body.collision_layer = Game.LAYER_WORLD_STATIC
		body.collision_mask = 0
		body.set_meta(&"surface", surface)
		body.set_meta(&"penetrable", false)
		parent.add_child(body)
		per_root[surface] = body
	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	col.shape = box
	col.transform = local_xf
	body.add_child(col)
