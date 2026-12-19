class_name WorldBuilder
extends Node3D

## Constructs the 100 x 100 m ruined urban checkpoint vertical slice with
## five readable zones: Spawn, Courtyard, Checkpoint, Flank Alley and
## Artillery Objective. Every solid prop carries collision and surface meta.

const SPAWN_POS: Vector3 = Vector3(0.0, 0.25, 38.0)
const ARTILLERY_TARGET: Vector3 = Vector3(-4.0, 0.0, -32.0)

var destructibles: Array[DestructibleCover] = []

var _mats: SurfaceMaterials
var _cover_registry: CoverRegistry


func build(cover_registry: CoverRegistry) -> void:
	_cover_registry = cover_registry
	_mats = SurfaceMaterials.new()
	destructibles.clear()
	_build_ground_and_perimeter()
	_build_spawn_zone()
	_build_courtyard_zone()
	_build_checkpoint_zone()
	_build_flank_alley()
	_build_artillery_objective()


func reset_destructibles() -> void:
	for cover in destructibles:
		if is_instance_valid(cover):
			cover.reset_cover()


func _build_ground_and_perimeter() -> void:
	_add_box(
		"Ground",
		Vector3(0.0, -0.5, 0.0),
		Vector3(100.0, 1.0, 100.0),
		_mats.asphalt,
		Game.SURFACE_ASPHALT,
		false
	)
	_add_box(
		"RoadStripeA",
		Vector3(0.0, 0.02, 16.0),
		Vector3(11.0, 0.04, 62.0),
		_mats.concrete_dark,
		Game.SURFACE_ASPHALT,
		false,
		true
	)
	_add_box(
		"SideWalkEast",
		Vector3(24.0, 0.08, -4.0),
		Vector3(16.0, 0.16, 62.0),
		_mats.dirt,
		Game.SURFACE_CONCRETE,
		false,
		true
	)
	_add_box(
		"SideWalkWest",
		Vector3(-24.0, 0.08, -4.0),
		Vector3(16.0, 0.16, 62.0),
		_mats.dirt,
		Game.SURFACE_CONCRETE,
		false,
		true
	)
	# Perimeter walls enclosing the 100x100 m combat zone
	_add_box(
		"WallNorth",
		Vector3(0.0, 3.0, -50.0),
		Vector3(102.0, 6.0, 2.0),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		true
	)
	_add_box(
		"WallSouth",
		Vector3(0.0, 3.0, 50.0),
		Vector3(102.0, 6.0, 2.0),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		true
	)
	_add_box(
		"WallEast",
		Vector3(50.0, 3.0, 0.0),
		Vector3(2.0, 6.0, 102.0),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		true
	)
	_add_box(
		"WallWest",
		Vector3(-50.0, 3.0, 0.0),
		Vector3(2.0, 6.0, 102.0),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		true
	)


func _build_spawn_zone() -> void:
	_add_cover_sandbag("SpawnSandbagL", Vector3(-4.2, 0.65, 32.0), Vector3(4.5, 1.3, 1.1), 0.0)
	_add_cover_sandbag("SpawnSandbagR", Vector3(4.2, 0.65, 32.0), Vector3(4.5, 1.3, 1.1), 0.0)
	_add_box(
		"SpawnWallW",
		Vector3(-12.5, 2.2, 36.0),
		Vector3(2.0, 4.4, 14.0),
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		true
	)
	_add_box(
		"SpawnContainer",
		Vector3(14.0, 1.5, 35.0),
		Vector3(6.8, 3.0, 2.8),
		_mats.metal_rust,
		Game.SURFACE_METAL,
		true
	)
	_add_destructible("SpawnCrateA", Vector3(-7.0, 0.75, 34.0), Vector3(1.5, 1.5, 1.5))
	_add_destructible("SpawnCrateB", Vector3(8.5, 0.75, 31.0), Vector3(1.4, 1.4, 1.4))


func _build_courtyard_zone() -> void:
	# Rusted armored personnel carrier hull crossing the center avenue
	_add_apc(Vector3(-2.5, 0.0, 16.5), -18.0)
	_add_cover_barrier("BarrierCY_L", Vector3(-9.5, 0.65, 21.0), Vector3(4.0, 1.3, 0.75), 14.0)
	_add_cover_barrier("BarrierCY_R", Vector3(7.5, 0.65, 19.5), Vector3(4.2, 1.3, 0.75), -12.0)
	_add_cover_barrier("BarrierCY_M", Vector3(4.5, 0.65, 10.5), Vector3(3.8, 1.3, 0.75), 0.0)
	_add_cover_sandbag("CourtyardNest", Vector3(-11.0, 0.65, 12.0), Vector3(5.0, 1.3, 1.2), 20.0)
	_add_box(
		"RuinedWallW1",
		Vector3(-20.0, 2.4, 18.0),
		Vector3(1.6, 4.8, 16.0),
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		true
	)
	_add_box(
		"RuinedWallW2",
		Vector3(-15.5, 1.8, 26.0),
		Vector3(8.0, 3.6, 1.4),
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		true
	)
	_add_box(
		"ContainerCY",
		Vector3(-28.0, 1.5, 8.0),
		Vector3(3.0, 3.0, 9.0),
		_mats.metal_rust,
		Game.SURFACE_METAL,
		true
	)
	_add_destructible("CrateCY1", Vector3(9.8, 0.75, 15.0), Vector3(1.6, 1.5, 1.6))
	_add_destructible("CrateCY2", Vector3(-6.2, 0.65, 25.0), Vector3(1.4, 1.3, 1.4))


func _build_checkpoint_zone() -> void:
	# Concrete KPP bunker walls with central passage and side firing lanes
	_add_box(
		"KppWallL",
		Vector3(-10.0, 2.3, -4.0),
		Vector3(9.0, 4.6, 1.6),
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		true
	)
	_add_box(
		"KppWallR",
		Vector3(10.0, 2.3, -4.0),
		Vector3(9.0, 4.6, 1.6),
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		true
	)
	_add_box(
		"KppLintle",
		Vector3(0.0, 4.0, -4.0),
		Vector3(12.0, 1.2, 1.8),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		true
	)
	_add_box(
		"KppSideW",
		Vector3(-14.0, 2.3, -10.0),
		Vector3(1.5, 4.6, 12.0),
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		true
	)
	_add_box(
		"KppSideE",
		Vector3(14.0, 2.3, -10.0),
		Vector3(1.5, 4.6, 12.0),
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		true
	)
	_add_box(
		"KppHazardBeam",
		Vector3(0.0, 3.35, -3.05),
		Vector3(11.6, 0.25, 0.25),
		_mats.hazard,
		Game.SURFACE_METAL,
		false
	)
	_add_cover_sandbag("KppNestL", Vector3(-6.8, 0.65, -0.8), Vector3(4.2, 1.3, 1.1), 0.0)
	_add_cover_sandbag("KppNestR", Vector3(6.8, 0.65, -0.8), Vector3(4.2, 1.3, 1.1), 0.0)
	_add_cover_barrier("KppCenterBar", Vector3(0.0, 0.62, -9.0), Vector3(3.4, 1.25, 0.75), 0.0)
	_add_box(
		"GuardBooth",
		Vector3(-19.5, 1.6, -2.5),
		Vector3(3.2, 3.2, 3.2),
		_mats.metal,
		Game.SURFACE_METAL,
		true
	)
	_add_destructible("KppCrateA", Vector3(-3.0, 0.75, -13.0), Vector3(1.5, 1.5, 1.5))
	_add_destructible("KppCrateB", Vector3(3.8, 0.75, -12.0), Vector3(1.5, 1.5, 1.5))
	if _cover_registry != null:
		_cover_registry.register_cover(Vector3(-8.5, 0.2, -5.8), Vector3(0.0, 0.0, 1.0), false)
		_cover_registry.register_cover(Vector3(8.5, 0.2, -5.8), Vector3(0.0, 0.0, 1.0), false)
		_cover_registry.register_cover(Vector3(-6.8, 0.2, -2.4), Vector3(0.0, 0.0, 1.0), true)
		_cover_registry.register_cover(Vector3(6.8, 0.2, -2.4), Vector3(0.0, 0.0, 1.0), true)
		_cover_registry.register_cover(Vector3(0.0, 0.2, -10.8), Vector3(0.0, 0.0, 1.0), true)


func _build_flank_alley() -> void:
	_add_box(
		"AlleyOuter",
		Vector3(35.0, 2.5, -2.0),
		Vector3(1.8, 5.0, 52.0),
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		true
	)
	_add_box(
		"AlleyInner",
		Vector3(21.0, 2.2, 8.0),
		Vector3(1.6, 4.4, 24.0),
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		true
	)
	_add_box(
		"AlleyContainer",
		Vector3(28.0, 1.5, -6.0),
		Vector3(2.8, 3.0, 7.6),
		_mats.metal_rust,
		Game.SURFACE_METAL,
		true
	)
	_add_cover_barrier("AlleyBarA", Vector3(26.0, 0.65, 14.0), Vector3(3.6, 1.3, 0.75), 90.0)
	_add_cover_sandbag("AlleyBagB", Vector3(31.0, 0.65, -18.0), Vector3(4.0, 1.3, 1.1), 0.0)
	_add_destructible("AlleyCrate", Vector3(24.5, 0.75, 4.0), Vector3(1.5, 1.5, 1.5))
	if _cover_registry != null:
		_cover_registry.register_cover(Vector3(24.5, 0.2, 12.2), Vector3(-0.3, 0.0, 1.0), true)
		_cover_registry.register_cover(Vector3(28.0, 0.2, -11.5), Vector3(-0.4, 0.0, 0.9), false)
		_cover_registry.register_cover(Vector3(31.0, 0.2, -19.8), Vector3(-0.2, 0.0, 1.0), true)


func _build_artillery_objective() -> void:
	_add_cover_sandbag("ObjRingN", Vector3(-4.0, 0.7, -38.0), Vector3(10.0, 1.4, 1.2), 0.0)
	_add_cover_sandbag("ObjRingW", Vector3(-11.0, 0.7, -32.0), Vector3(1.2, 1.4, 9.0), 0.0)
	_add_cover_sandbag("ObjRingE", Vector3(6.0, 0.7, -28.0), Vector3(1.2, 1.4, 8.0), 0.0)
	_add_box(
		"ObjBlockW",
		Vector3(-22.0, 2.5, -30.0),
		Vector3(10.0, 5.0, 10.0),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		true
	)
	_add_box(
		"ObjBlockE",
		Vector3(19.0, 2.5, -34.0),
		Vector3(10.0, 5.0, 8.0),
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		true
	)
	_add_box(
		"RadioMast",
		Vector3(-4.0, 7.5, -39.5),
		Vector3(0.45, 15.0, 0.45),
		_mats.metal,
		Game.SURFACE_METAL,
		true
	)
	_add_box(
		"ObjectiveBeacon",
		Vector3(-4.0, 0.06, -32.0),
		Vector3(4.2, 0.12, 4.2),
		_mats.hazard,
		Game.SURFACE_CONCRETE,
		false,
		true
	)
	_add_destructible("ObjAmmoA", Vector3(-7.0, 0.7, -31.0), Vector3(1.6, 1.4, 1.4))
	_add_destructible("ObjAmmoB", Vector3(2.0, 0.7, -33.0), Vector3(1.6, 1.4, 1.4))
	if _cover_registry != null:
		_cover_registry.register_cover(Vector3(-4.0, 0.2, -39.8), Vector3(0.0, 0.0, 1.0), true)
		_cover_registry.register_cover(Vector3(-9.0, 0.2, -32.0), Vector3(0.5, 0.0, 0.8), true)
		_cover_registry.register_cover(Vector3(12.5, 0.2, -30.0), Vector3(-0.3, 0.0, 0.9), false)
		_cover_registry.register_cover(Vector3(-15.5, 0.2, -24.5), Vector3(0.4, 0.0, 0.9), false)


func _add_apc(pos: Vector3, rot_y_deg: float) -> void:
	var root: Node3D = Node3D.new()
	root.name = "RustedAPC"
	root.position = pos
	root.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	add_child(root)
	_add_child_box(
		root, "Hull", Vector3(0.0, 1.15, 0.0), Vector3(2.9, 1.85, 6.2), _mats.metal_rust, true
	)
	_add_child_box(
		root, "Turret", Vector3(0.0, 2.35, -0.5), Vector3(1.6, 0.75, 1.8), _mats.metal, true
	)
	_add_child_box(
		root, "Barrel", Vector3(0.0, 2.45, -2.5), Vector3(0.18, 0.18, 2.6), _mats.metal, false
	)
	if _cover_registry != null:
		_cover_registry.register_cover(Vector3(-5.2, 0.2, 16.0), Vector3(0.8, 0.0, 0.6), false)
		_cover_registry.register_cover(Vector3(0.5, 0.2, 14.0), Vector3(-0.4, 0.0, 0.9), false)


func _add_child_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: StandardMaterial3D,
	cast_shadow: bool
) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = Game.LAYER_WORLD_STATIC
	body.collision_mask = 0
	body.set_meta(&"surface", Game.SURFACE_METAL)
	body.set_meta(&"penetrable", false)
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = mat
	mesh_inst.layers = Game.RENDER_WORLD
	mesh_inst.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	body.add_child(mesh_inst)
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


func _add_cover_sandbag(node_name: String, pos: Vector3, size: Vector3, rot_y: float) -> void:
	var body: StaticBody3D = _add_box(
		node_name, pos, size, _mats.sandbag, Game.SURFACE_SAND, true
	)
	body.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	if _cover_registry != null and pos.z < 20.0:
		var back_dir: Vector3 = Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, deg_to_rad(rot_y))
		_cover_registry.register_cover(pos + back_dir * 1.4, -back_dir, true)


func _add_cover_barrier(node_name: String, pos: Vector3, size: Vector3, rot_y: float) -> void:
	var body: StaticBody3D = _add_box(
		node_name, pos, size, _mats.concrete, Game.SURFACE_CONCRETE, true
	)
	body.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	if _cover_registry != null and pos.z < 26.0:
		var back_dir: Vector3 = Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, deg_to_rad(rot_y))
		_cover_registry.register_cover(pos + back_dir * 1.25, -back_dir, true)


func _add_destructible(node_name: String, pos: Vector3, size: Vector3) -> void:
	var cover: DestructibleCover = DestructibleCover.new()
	cover.name = node_name
	cover.position = pos
	cover.setup(size, _mats.wood, Game.SURFACE_WOOD)
	add_child(cover)
	destructibles.append(cover)


func _add_box(
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: StandardMaterial3D,
	surface: StringName,
	cast_shadow: bool,
	visual_only: bool = false
) -> StaticBody3D:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = mat
	mesh_inst.layers = Game.RENDER_WORLD
	mesh_inst.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	if visual_only:
		mesh_inst.name = node_name
		mesh_inst.position = pos
		add_child(mesh_inst)
		return null
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = Game.LAYER_WORLD_STATIC
	body.collision_mask = 0
	body.set_meta(&"surface", surface)
	body.set_meta(&"penetrable", false)
	body.add_child(mesh_inst)
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	add_child(body)
	return body
