class_name PropBuilder
extends RefCounted

## Places validated GLB models from AssetLibrary with accurate static physics
## colliders, surface metadata, shadow policy, distance scaling for Potato Mode,
## and MultiMeshInstance3D batching for repeated visual clutter.

var _parent: Node3D
var _mats: SurfaceMaterials
var _shadows_on: bool = true
var _dist_scale: float = 1.0
var _glb_parts_cache: Dictionary = {}
var _prop_batches: Dictionary = {}


func setup(
	parent: Node3D, mats: SurfaceMaterials, shadows_on: bool = true, dist_scale: float = 1.0
) -> void:
	_parent = parent
	_mats = mats
	_shadows_on = shadows_on
	_dist_scale = clampf(dist_scale, 0.4, 1.0)
	_glb_parts_cache.clear()
	_prop_batches.clear()


func commit() -> void:
	if _parent == null:
		return
	var batch_idx: int = 0
	for key in _prop_batches.keys():
		var batch: Dictionary = _prop_batches[key] as Dictionary
		var xforms: Array = batch["transforms"] as Array
		if xforms.is_empty():
			continue
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = batch["mesh"] as Mesh
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i] as Transform3D)
		var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
		inst.name = "PropBatch_%d" % batch_idx
		batch_idx += 1
		inst.multimesh = mm
		inst.layers = Game.RENDER_WORLD
		inst.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if bool(batch["shadow"])
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		var over: Variant = batch["material_override"]
		if over != null:
			inst.material_override = over as Material
		var vis: float = float(batch["vis_end"])
		if vis > 0.0:
			inst.visibility_range_end = vis
			inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		_parent.add_child(inst)
	_prop_batches.clear()
	_glb_parts_cache.clear()


func add_solid_box(
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: StandardMaterial3D,
	surface: StringName,
	cast_shadow: bool = true,
	rot_rad: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation = rot_rad
	body.collision_layer = Game.LAYER_WORLD_STATIC
	body.collision_mask = 0
	body.set_meta(&"surface", surface)
	body.set_meta(&"penetrable", false)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	mesh.layers = Game.RENDER_WORLD
	mesh.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadow and _shadows_on
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	body.add_child(mesh)
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	_parent.add_child(body)
	return body


func add_visual_box(
	node_name: String, pos: Vector3, size: Vector3, mat: StandardMaterial3D
) -> void:
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = node_name
	mesh.position = pos
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	mesh.layers = Game.RENDER_WORLD
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parent.add_child(mesh)


func add_multimesh_boxes(
	node_name: String,
	box_size: Vector3,
	mat: StandardMaterial3D,
	transforms: Array[Transform3D],
	vis_end: float = 0.0
) -> void:
	if transforms.is_empty():
		return
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.material_override = mat
	inst.layers = Game.RENDER_WORLD
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 0.0:
		inst.visibility_range_end = vis_end * _dist_scale
	_parent.add_child(inst)


func add_glb_prop(
	node_name: String,
	glb_path: String,
	pos: Vector3,
	rot_y_deg: float,
	col_size: Vector3,
	col_y_offset: float,
	surface: StringName,
	cast_shadow: bool = true,
	vis_end: float = 0.0
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	body.collision_layer = Game.LAYER_WORLD_STATIC
	body.collision_mask = 0
	body.set_meta(&"surface", surface)
	body.set_meta(&"penetrable", false)

	var scaled_vis: float = vis_end * _dist_scale if vis_end > 0.0 else 0.0
	var shadow_eff: bool = cast_shadow and _shadows_on
	var parts: Array[Dictionary] = _get_glb_parts(glb_path)
	if not parts.is_empty():
		var body_xf: Transform3D = Transform3D(
			Basis.from_euler(Vector3(0.0, deg_to_rad(rot_y_deg), 0.0)), pos
		)
		for part_idx in range(parts.size()):
			var part: Dictionary = parts[part_idx] as Dictionary
			var key: String = (
				"%s|%d|%d|%.1f" % [glb_path, part_idx, 1 if shadow_eff else 0, scaled_vis]
			)
			var batch: Dictionary
			if _prop_batches.has(key):
				batch = _prop_batches[key] as Dictionary
			else:
				batch = {
					"mesh": part["mesh"],
					"material_override": part["material_override"],
					"shadow": shadow_eff,
					"vis_end": scaled_vis,
					"transforms": [],
				}
				_prop_batches[key] = batch
			var xforms: Array = batch["transforms"] as Array
			xforms.append(body_xf * (part["xform"] as Transform3D))
	else:
		var model: Node3D = AssetLibrary.instantiate_model(
			glb_path, Game.RENDER_WORLD, shadow_eff, 180.0, scaled_vis
		)
		body.add_child(model)

	if col_size.x > 0.01 and col_size.y > 0.01 and col_size.z > 0.01:
		var col: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = col_size
		col.shape = box
		col.position = Vector3(0.0, col_y_offset, 0.0)
		body.add_child(col)

	_parent.add_child(body)
	return body


func _get_glb_parts(glb_path: String) -> Array[Dictionary]:
	if _glb_parts_cache.has(glb_path):
		var cached: Array[Dictionary] = _glb_parts_cache[glb_path]
		return cached
	var parts: Array[Dictionary] = []
	var packed: PackedScene = AssetLibrary.get_scene(glb_path)
	if packed != null:
		var template: Node3D = packed.instantiate() as Node3D
		if template != null:
			template.rotation_degrees = Vector3(0.0, 180.0, 0.0)
			_collect_mesh_parts(template, Transform3D.IDENTITY, parts)
			template.free()
	_glb_parts_cache[glb_path] = parts
	return parts


func _collect_mesh_parts(node: Node, parent_xf: Transform3D, parts: Array[Dictionary]) -> void:
	var local_xf: Transform3D = Transform3D.IDENTITY
	if node is Node3D:
		local_xf = (node as Node3D).transform
	var xf: Transform3D = parent_xf * local_xf
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			parts.append({"mesh": mi.mesh, "xform": xf, "material_override": mi.material_override})
	for child in node.get_children():
		_collect_mesh_parts(child, xf, parts)


func add_house(node_name: String, kind: String, pos: Vector3, rot_y_deg: float) -> void:
	match kind:
		"plaster":
			add_glb_prop(
				node_name,
				"buildings/house_plaster_1f.glb",
				pos,
				rot_y_deg,
				Vector3(8.5, 5.2, 6.6),
				2.6,
				Game.SURFACE_CONCRETE,
				true,
				220.0
			)
		"ruined":
			add_glb_prop(
				node_name,
				"buildings/house_ruined.glb",
				pos,
				rot_y_deg,
				Vector3(9.2, 6.5, 8.2),
				3.25,
				Game.SURFACE_CONCRETE,
				true,
				220.0
			)
		_:
			add_glb_prop(
				node_name,
				"buildings/house_brick_2f.glb",
				pos,
				rot_y_deg,
				Vector3(9.2, 8.4, 8.2),
				4.2,
				Game.SURFACE_CONCRETE,
				true,
				220.0
			)


func add_vehicle(node_name: String, kind: String, pos: Vector3, rot_y_deg: float) -> void:
	match kind:
		"hummer":
			add_glb_prop(
				node_name,
				"vehicles/hummer.glb",
				pos,
				rot_y_deg,
				Vector3(2.35, 2.0, 4.9),
				1.0,
				Game.SURFACE_METAL,
				true,
				175.0
			)
		"sedan":
			add_glb_prop(
				node_name,
				"vehicles/car_sedan.glb",
				pos,
				rot_y_deg,
				Vector3(2.0, 1.6, 4.6),
				0.8,
				Game.SURFACE_METAL,
				true,
				160.0
			)
		"hatchback":
			add_glb_prop(
				node_name,
				"vehicles/car_hatchback.glb",
				pos,
				rot_y_deg,
				Vector3(1.95, 1.6, 4.2),
				0.8,
				Game.SURFACE_METAL,
				true,
				160.0
			)
		"van":
			add_glb_prop(
				node_name,
				"vehicles/van.glb",
				pos,
				rot_y_deg,
				Vector3(2.1, 2.0, 5.0),
				1.0,
				Game.SURFACE_METAL,
				true,
				165.0
			)
		"burned_van":
			add_glb_prop(
				node_name,
				"vehicles/car_burned_van.glb",
				pos + Vector3(0.0, -0.06, 0.0),
				rot_y_deg,
				Vector3(2.1, 1.9, 5.0),
				0.95,
				Game.SURFACE_METAL,
				true,
				165.0
			)
		_:
			add_glb_prop(
				node_name,
				"vehicles/car_burned.glb",
				pos + Vector3(0.0, -0.06, 0.0),
				rot_y_deg,
				Vector3(2.0, 1.55, 4.6),
				0.78,
				Game.SURFACE_METAL,
				true,
				160.0
			)


func add_sandbag_wall(node_name: String, pos: Vector3, rot_y_deg: float) -> void:
	add_glb_prop(
		node_name,
		"props/sandbag_wall.glb",
		pos,
		rot_y_deg,
		Vector3(3.0, 1.15, 0.95),
		0.58,
		Game.SURFACE_SAND,
		true,
		150.0
	)


func add_jersey_barrier(node_name: String, pos: Vector3, rot_y_deg: float) -> void:
	add_glb_prop(
		node_name,
		"props/barrier_jersey.glb",
		pos,
		rot_y_deg,
		Vector3(3.1, 1.05, 0.85),
		0.52,
		Game.SURFACE_CONCRETE,
		true,
		150.0
	)


func add_road_block(node_name: String, pos: Vector3, rot_y_deg: float) -> void:
	add_glb_prop(
		node_name,
		"props/road_block.glb",
		pos,
		rot_y_deg,
		Vector3(2.5, 0.85, 0.75),
		0.42,
		Game.SURFACE_CONCRETE,
		false,
		135.0
	)


func add_tank_trap(node_name: String, pos: Vector3, rot_y_deg: float) -> void:
	add_glb_prop(
		node_name,
		"props/tank_trap.glb",
		pos,
		rot_y_deg,
		Vector3(1.3, 1.3, 1.3),
		0.65,
		Game.SURFACE_METAL,
		false,
		105.0
	)


func add_barrel(node_name: String, variant: String, pos: Vector3) -> void:
	var path: String = "props/barrel.glb"
	if variant != "red":
		path = "props/barrel_%s.glb" % variant
	add_glb_prop(
		node_name,
		path,
		pos,
		randf() * 360.0,
		Vector3(0.62, 0.90, 0.62),
		0.45,
		Game.SURFACE_METAL,
		false,
		90.0
	)


func add_lamp(node_name: String, pos: Vector3, rot_y_deg: float) -> void:
	add_glb_prop(
		node_name,
		"props/street_lamp.glb",
		pos,
		rot_y_deg,
		Vector3(0.35, 6.8, 0.35),
		3.4,
		Game.SURFACE_METAL,
		false,
		120.0
	)


func add_tree(node_name: String, dead: bool, pos: Vector3, rot_y_deg: float) -> void:
	var path: String = "props/tree_dead.glb" if dead else "props/tree_pine.glb"
	add_glb_prop(
		node_name,
		path,
		pos,
		rot_y_deg,
		Vector3(0.65, 4.5, 0.65),
		2.25,
		Game.SURFACE_WOOD,
		false,
		140.0
	)


func add_rubble(node_name: String, pos: Vector3, rot_y_deg: float) -> void:
	add_glb_prop(
		node_name,
		"props/rubble_pile.glb",
		pos,
		rot_y_deg,
		Vector3(3.2, 0.9, 3.2),
		0.45,
		Game.SURFACE_CONCRETE,
		false,
		105.0
	)


func add_ammo_box(node_name: String, pos: Vector3, rot_y_deg: float) -> void:
	add_glb_prop(
		node_name,
		"props/ammo_box.glb",
		pos,
		rot_y_deg,
		Vector3.ZERO,
		0.0,
		Game.SURFACE_METAL,
		false,
		55.0
	)


func add_distant_skyline() -> void:
	var skyline: Array[Transform3D] = []
	var specs: Array[Dictionary] = [
		{"pos": Vector3(-86.0, 18.0, -124.0), "scale": Vector3(34.0, 36.0, 22.0)},
		{"pos": Vector3(-34.0, 24.0, -130.0), "scale": Vector3(30.0, 48.0, 24.0)},
		{"pos": Vector3(20.0, 16.0, -124.0), "scale": Vector3(34.0, 32.0, 22.0)},
		{"pos": Vector3(78.0, 26.0, -128.0), "scale": Vector3(32.0, 52.0, 24.0)},
		{"pos": Vector3(-128.0, 19.0, -48.0), "scale": Vector3(22.0, 38.0, 36.0)},
		{"pos": Vector3(-130.0, 15.0, 26.0), "scale": Vector3(24.0, 30.0, 38.0)},
		{"pos": Vector3(128.0, 21.0, -42.0), "scale": Vector3(22.0, 42.0, 38.0)},
		{"pos": Vector3(130.0, 17.0, 32.0), "scale": Vector3(24.0, 34.0, 36.0)},
		{"pos": Vector3(-40.0, 18.0, 128.0), "scale": Vector3(36.0, 36.0, 22.0)},
		{"pos": Vector3(44.0, 20.0, 128.0), "scale": Vector3(36.0, 40.0, 22.0)},
	]
	for s in specs:
		var basis: Basis = Basis.IDENTITY.scaled(s["scale"] as Vector3)
		skyline.append(Transform3D(basis, s["pos"] as Vector3))
	add_multimesh_boxes("SkylineRidge", Vector3.ONE, _mats.concrete_dark, skyline)
