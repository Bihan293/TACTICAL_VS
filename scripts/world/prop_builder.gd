class_name PropBuilder
extends RefCounted

## Places validated GLB models from AssetLibrary with accurate static physics
## colliders, surface metadata (concrete/metal/sand/wood), shadow policy and
## mobile visibility ranges.

var _parent: Node3D
var _mats: SurfaceMaterials
var _shadows_on: bool = true


func setup(parent: Node3D, mats: SurfaceMaterials, shadows_on: bool = true) -> void:
	_parent = parent
	_mats = mats
	_shadows_on = shadows_on


func add_solid_box(
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: StandardMaterial3D,
	surface: StringName,
	cast_shadow: bool = true
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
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

	var model: Node3D = AssetLibrary.instantiate_model(
		glb_path, Game.RENDER_WORLD, cast_shadow and _shadows_on, 180.0, vis_end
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
				Game.SURFACE_CONCRETE
			)
		"ruined":
			add_glb_prop(
				node_name,
				"buildings/house_ruined.glb",
				pos,
				rot_y_deg,
				Vector3(9.2, 6.5, 8.2),
				3.25,
				Game.SURFACE_CONCRETE
			)
		_:
			add_glb_prop(
				node_name,
				"buildings/house_brick_2f.glb",
				pos,
				rot_y_deg,
				Vector3(9.2, 8.4, 8.2),
				4.2,
				Game.SURFACE_CONCRETE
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
				Game.SURFACE_METAL
			)
		"sedan":
			add_glb_prop(
				node_name,
				"vehicles/car_sedan.glb",
				pos,
				rot_y_deg,
				Vector3(2.0, 1.6, 4.6),
				0.8,
				Game.SURFACE_METAL
			)
		"hatchback":
			add_glb_prop(
				node_name,
				"vehicles/car_hatchback.glb",
				pos,
				rot_y_deg,
				Vector3(1.95, 1.6, 4.2),
				0.8,
				Game.SURFACE_METAL
			)
		"van":
			add_glb_prop(
				node_name,
				"vehicles/van.glb",
				pos,
				rot_y_deg,
				Vector3(2.1, 2.0, 5.0),
				1.0,
				Game.SURFACE_METAL
			)
		"burned_van":
			add_glb_prop(
				node_name,
				"vehicles/car_burned_van.glb",
				pos + Vector3(0, -0.06, 0),
				rot_y_deg,
				Vector3(2.1, 1.9, 5.0),
				0.95,
				Game.SURFACE_METAL
			)
		_:
			add_glb_prop(
				node_name,
				"vehicles/car_burned.glb",
				pos + Vector3(0, -0.06, 0),
				rot_y_deg,
				Vector3(2.0, 1.55, 4.6),
				0.78,
				Game.SURFACE_METAL
			)


func add_sandbag_wall(node_name: String, pos: Vector3, rot_y_deg: float) -> void:
	add_glb_prop(
		node_name,
		"props/sandbag_wall.glb",
		pos,
		rot_y_deg,
		Vector3(3.0, 1.15, 0.95),
		0.58,
		Game.SURFACE_SAND
	)


func add_jersey_barrier(node_name: String, pos: Vector3, rot_y_deg: float) -> void:
	add_glb_prop(
		node_name,
		"props/barrier_jersey.glb",
		pos,
		rot_y_deg,
		Vector3(3.1, 1.05, 0.85),
		0.52,
		Game.SURFACE_CONCRETE
	)


func add_road_block(node_name: String, pos: Vector3, rot_y_deg: float) -> void:
	add_glb_prop(
		node_name,
		"props/road_block.glb",
		pos,
		rot_y_deg,
		Vector3(2.5, 0.85, 0.75),
		0.42,
		Game.SURFACE_CONCRETE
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
		95.0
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
		80.0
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
		110.0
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
		120.0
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
		90.0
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
		50.0
	)


func add_distant_skyline() -> void:
	var skyline: Array[Dictionary] = [
		{"pos": Vector3(-58.0, 14.0, -78.0), "size": Vector3(22.0, 28.0, 16.0)},
		{"pos": Vector3(-24.0, 19.0, -82.0), "size": Vector3(20.0, 38.0, 18.0)},
		{"pos": Vector3(8.0, 13.0, -78.0), "size": Vector3(24.0, 26.0, 16.0)},
		{"pos": Vector3(44.0, 21.0, -80.0), "size": Vector3(22.0, 42.0, 18.0)},
		{"pos": Vector3(-76.0, 15.0, -28.0), "size": Vector3(16.0, 30.0, 26.0)},
		{"pos": Vector3(-78.0, 12.0, 16.0), "size": Vector3(18.0, 24.0, 28.0)},
		{"pos": Vector3(76.0, 16.0, -24.0), "size": Vector3(16.0, 32.0, 28.0)},
		{"pos": Vector3(78.0, 14.0, 20.0), "size": Vector3(18.0, 28.0, 26.0)},
		{"pos": Vector3(0.0, 15.0, 82.0), "size": Vector3(38.0, 30.0, 16.0)},
	]
	for i in range(skyline.size()):
		var cfg: Dictionary = skyline[i]
		add_visual_box(
			"Skyline_%d" % i,
			cfg["pos"] as Vector3,
			cfg["size"] as Vector3,
			_mats.concrete_dark if (i % 2) == 0 else _mats.brick
		)
