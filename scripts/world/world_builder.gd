class_name WorldBuilder
extends Node3D

## Constructs the 100 x 100 m ruined urban checkpoint vertical slice using
## PropBuilder and SurfaceMaterials. Five readable tactical zones: Spawn,
## Courtyard, Checkpoint (KPP), Flank Alley and Artillery Objective.

const SPAWN_POS: Vector3 = Vector3(0.0, 0.08, 36.0)
const ARTILLERY_TARGET: Vector3 = Vector3(-4.0, 0.0, -32.0)

var destructibles: Array[DestructibleCover] = []

var _mats: SurfaceMaterials
var _props: PropBuilder
var _cover_registry: CoverRegistry


func build(cover_registry: CoverRegistry) -> void:
	_cover_registry = cover_registry
	_mats = SurfaceMaterials.new()
	_props = PropBuilder.new()
	_props.setup(self, _mats)
	destructibles.clear()
	_build_ground_and_road()
	_build_perimeter_and_skyline()
	_build_spawn_zone()
	_build_courtyard_zone()
	_build_checkpoint_zone()
	_build_flank_alley()
	_build_artillery_objective()


func reset_destructibles() -> void:
	for cover in destructibles:
		if is_instance_valid(cover):
			cover.reset_cover()


func _build_ground_and_road() -> void:
	_props.add_solid_box(
		"Ground",
		Vector3(0.0, -0.5, 0.0),
		Vector3(104.0, 1.0, 104.0),
		_mats.asphalt,
		Game.SURFACE_ASPHALT,
		false
	)
	# Elevated dirt shoulders and concrete curbs lining the central street
	_props.add_solid_box(
		"CurbWest",
		Vector3(-9.2, 0.12, 8.0),
		Vector3(0.45, 0.24, 72.0),
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		false
	)
	_props.add_solid_box(
		"CurbEast",
		Vector3(9.2, 0.12, 8.0),
		Vector3(0.45, 0.24, 72.0),
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		false
	)
	_props.add_visual_box(
		"SidewalkWest", Vector3(-16.5, 0.06, 6.0), Vector3(14.0, 0.12, 76.0), _mats.dirt
	)
	_props.add_visual_box(
		"SidewalkEast", Vector3(16.5, 0.06, 6.0), Vector3(14.0, 0.12, 76.0), _mats.dirt
	)
	# Faded dashed road centerline and checkpoint crosswalk
	for i in range(9):
		_props.add_visual_box(
			"RoadDash_%d" % i,
			Vector3(0.0, 0.015, 34.0 - float(i) * 8.5),
			Vector3(0.28, 0.02, 3.8),
			_mats.road_paint
		)
	for s in range(6):
		_props.add_visual_box(
			"Crosswalk_%d" % s,
			Vector3(-6.2 + float(s) * 2.48, 0.018, 2.5),
			Vector3(1.15, 0.02, 3.0),
			_mats.road_paint
		)


func _build_perimeter_and_skyline() -> void:
	_props.add_solid_box(
		"WallNorth",
		Vector3(0.0, 2.8, -50.0),
		Vector3(102.0, 5.6, 2.0),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE
	)
	_props.add_solid_box(
		"WallSouth",
		Vector3(0.0, 2.8, 50.0),
		Vector3(102.0, 5.6, 2.0),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE
	)
	_props.add_solid_box(
		"WallEast",
		Vector3(50.0, 2.8, 0.0),
		Vector3(2.0, 5.6, 102.0),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE
	)
	_props.add_solid_box(
		"WallWest",
		Vector3(-50.0, 2.8, 0.0),
		Vector3(2.0, 5.6, 102.0),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE
	)
	_props.add_distant_skyline()


func _build_spawn_zone() -> void:
	_props.add_sandbag_bunker("SpawnBagL", Vector3(-4.2, 0.0, 30.5), 4.2, 1.15, 6.0)
	_props.add_sandbag_bunker("SpawnBagR", Vector3(4.2, 0.0, 30.5), 4.2, 1.15, -6.0)
	_props.add_ruined_building(
		"SpawnBldgW", Vector3(-22.0, 0.0, 32.0), Vector3(12.0, 10.5, 16.0), 0.0, true
	)
	_props.add_shipping_container(
		"SpawnContainerE", Vector3(16.0, 0.0, 32.0), Vector3(3.0, 2.8, 7.2), -10.0, true
	)
	_props.add_barrel("SpawnBarrelA", Vector3(-7.4, 0.0, 31.8), true)
	_props.add_barrel("SpawnBarrelB", Vector3(-6.6, 0.0, 32.4), false)
	_add_destructible("SpawnCrateA", Vector3(-6.8, 0.65, 29.0), Vector3(1.3, 1.3, 1.3))
	_add_destructible("SpawnCrateB", Vector3(7.4, 0.65, 29.2), Vector3(1.3, 1.3, 1.3))
	_props.add_street_lamp("LampSpawnL", Vector3(-9.8, 0.0, 26.0), 1.0)
	_props.add_street_lamp("LampSpawnR", Vector3(9.8, 0.0, 20.0), -1.0)


func _build_courtyard_zone() -> void:
	_props.add_apc_wreck(Vector3(-2.6, 0.0, 16.2), -24.0)
	_props.add_jersey_barrier("BarCY_L", Vector3(-6.8, 0.0, 21.5), 3.6, 12.0)
	_props.add_jersey_barrier("BarCY_R", Vector3(6.2, 0.0, 18.8), 3.8, -14.0)
	_props.add_jersey_barrier("BarCY_M", Vector3(4.2, 0.0, 9.6), 3.4, 4.0)
	_props.add_sandbag_bunker("CourtyardNestW", Vector3(-11.8, 0.0, 11.2), 4.8, 1.25, 18.0)
	_props.add_ruined_building(
		"CYBldgW", Vector3(-24.0, 0.0, 14.0), Vector3(12.0, 13.5, 15.0), 0.0, false
	)
	_props.add_ruined_building(
		"CYBldgE", Vector3(24.0, 0.0, 16.0), Vector3(10.0, 9.8, 12.0), 0.0, true
	)
	_props.add_barrel("CYBarrelA", Vector3(7.6, 0.0, 17.5), false)
	_props.add_barrel("CYBarrelB", Vector3(8.2, 0.0, 16.9), true)
	_add_destructible("CrateCY1", Vector3(8.8, 0.65, 13.5), Vector3(1.4, 1.3, 1.4))
	_add_destructible("CrateCY2", Vector3(-5.8, 0.65, 24.4), Vector3(1.3, 1.3, 1.3))
	if _cover_registry != null:
		_cover_registry.register_cover(Vector3(-5.6, 0.2, 15.6), Vector3(0.8, 0.0, 0.6), false)
		_cover_registry.register_cover(Vector3(1.2, 0.2, 14.2), Vector3(-0.3, 0.0, 0.9), false)
		_cover_registry.register_cover(Vector3(6.2, 0.2, 17.2), Vector3(-0.2, 0.0, 1.0), true)
		_cover_registry.register_cover(Vector3(4.2, 0.2, 8.0), Vector3(0.0, 0.0, 1.0), true)
		_cover_registry.register_cover(Vector3(-11.4, 0.2, 9.6), Vector3(0.3, 0.0, 0.95), true)


func _build_checkpoint_zone() -> void:
	# Main concrete KPP arch with clear central passage and flanking firing bunkers
	_props.add_solid_box(
		"KppWallL",
		Vector3(-9.8, 2.3, -4.0),
		Vector3(8.8, 4.6, 1.8),
		_mats.concrete,
		Game.SURFACE_CONCRETE
	)
	_props.add_solid_box(
		"KppWallR",
		Vector3(9.8, 2.3, -4.0),
		Vector3(8.8, 4.6, 1.8),
		_mats.concrete,
		Game.SURFACE_CONCRETE
	)
	_props.add_solid_box(
		"KppLintel",
		Vector3(0.0, 4.1, -4.0),
		Vector3(12.2, 1.2, 2.0),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE
	)
	_props.add_solid_box(
		"KppHazardBeam",
		Vector3(0.0, 3.38, -2.95),
		Vector3(11.6, 0.34, 0.22),
		_mats.hazard,
		Game.SURFACE_METAL,
		false
	)
	_props.add_solid_box(
		"KppSideW",
		Vector3(-13.8, 2.3, -10.0),
		Vector3(1.5, 4.6, 12.0),
		_mats.concrete,
		Game.SURFACE_CONCRETE
	)
	_props.add_solid_box(
		"KppSideE",
		Vector3(13.8, 2.3, -10.0),
		Vector3(1.5, 4.6, 12.0),
		_mats.concrete,
		Game.SURFACE_CONCRETE
	)
	_props.add_sandbag_bunker("KppNestL", Vector3(-6.4, 0.0, -0.8), 4.0, 1.25, 0.0)
	_props.add_sandbag_bunker("KppNestR", Vector3(6.4, 0.0, -0.8), 4.0, 1.25, 0.0)
	_props.add_jersey_barrier("KppCenterBar", Vector3(0.0, 0.0, -9.2), 3.4, 0.0)
	_props.add_shipping_container(
		"GuardBooth", Vector3(-19.5, 0.0, -2.5), Vector3(3.2, 2.8, 3.2), 0.0, false
	)
	_props.add_street_lamp("LampKppL", Vector3(-9.8, 0.0, 4.5), 1.0)
	_props.add_street_lamp("LampKppR", Vector3(9.8, 0.0, -14.0), -1.0)
	_add_destructible("KppCrateA", Vector3(-3.0, 0.65, -13.0), Vector3(1.4, 1.3, 1.4))
	_add_destructible("KppCrateB", Vector3(3.8, 0.65, -12.0), Vector3(1.4, 1.3, 1.4))
	if _cover_registry != null:
		_cover_registry.register_cover(Vector3(-8.4, 0.2, -5.8), Vector3(0.0, 0.0, 1.0), false)
		_cover_registry.register_cover(Vector3(8.4, 0.2, -5.8), Vector3(0.0, 0.0, 1.0), false)
		_cover_registry.register_cover(Vector3(-6.4, 0.2, -2.3), Vector3(0.0, 0.0, 1.0), true)
		_cover_registry.register_cover(Vector3(6.4, 0.2, -2.3), Vector3(0.0, 0.0, 1.0), true)
		_cover_registry.register_cover(Vector3(0.0, 0.2, -10.8), Vector3(0.0, 0.0, 1.0), true)


func _build_flank_alley() -> void:
	_props.add_ruined_building(
		"AlleyOuterBldg", Vector3(38.0, 0.0, -2.0), Vector3(10.0, 11.2, 46.0), 0.0, true
	)
	_props.add_solid_box(
		"AlleyInnerWall",
		Vector3(20.5, 2.1, 4.0),
		Vector3(1.6, 4.2, 16.0),
		_mats.brick,
		Game.SURFACE_CONCRETE
	)
	_props.add_shipping_container(
		"AlleyContainer", Vector3(27.5, 0.0, -7.0), Vector3(2.8, 2.8, 7.6), 0.0, true
	)
	_props.add_jersey_barrier("AlleyBarA", Vector3(26.0, 0.0, 11.0), 3.4, 86.0)
	_props.add_sandbag_bunker("AlleyBagB", Vector3(29.8, 0.0, -18.5), 4.0, 1.25, 0.0)
	_props.add_barrel("AlleyBarrel", Vector3(24.0, 0.0, 1.5), true)
	_add_destructible("AlleyCrate", Vector3(24.5, 0.65, 4.2), Vector3(1.4, 1.3, 1.4))
	if _cover_registry != null:
		_cover_registry.register_cover(Vector3(24.4, 0.2, 10.6), Vector3(-0.3, 0.0, 1.0), true)
		_cover_registry.register_cover(Vector3(27.5, 0.2, -12.0), Vector3(-0.4, 0.0, 0.9), false)
		_cover_registry.register_cover(Vector3(29.8, 0.2, -20.2), Vector3(-0.2, 0.0, 1.0), true)


func _build_artillery_objective() -> void:
	_props.add_sandbag_bunker("ObjRingN", Vector3(-4.0, 0.0, -38.0), 9.6, 1.35, 0.0)
	_props.add_sandbag_bunker("ObjRingW", Vector3(-10.5, 0.0, -32.0), 8.2, 1.35, 90.0)
	_props.add_sandbag_bunker("ObjRingE", Vector3(5.6, 0.0, -29.0), 7.6, 1.35, 90.0)
	_props.add_ruined_building(
		"ObjBlockW", Vector3(-24.0, 0.0, -28.0), Vector3(12.0, 14.0, 12.0), 0.0, false
	)
	_props.add_ruined_building(
		"ObjBlockE", Vector3(20.0, 0.0, -33.0), Vector3(12.0, 11.5, 10.0), 0.0, true
	)
	# Tall radio mast landmark with crossbars
	_props.add_solid_box(
		"RadioMast",
		Vector3(-4.0, 8.0, -39.5),
		Vector3(0.42, 16.0, 0.42),
		_mats.metal,
		Game.SURFACE_METAL
	)
	_props.add_visual_box(
		"MastCrossA", Vector3(-4.0, 13.8, -39.5), Vector3(3.6, 0.16, 0.16), _mats.metal
	)
	_props.add_visual_box(
		"MastCrossB", Vector3(-4.0, 15.2, -39.5), Vector3(2.2, 0.16, 0.16), _mats.hazard
	)
	_props.add_visual_box(
		"ObjectiveBeacon", Vector3(-4.0, 0.04, -32.0), Vector3(4.2, 0.08, 4.2), _mats.hazard
	)
	_props.add_barrel("ObjFuelA", Vector3(-8.2, 0.0, -35.0), true)
	_props.add_barrel("ObjFuelB", Vector3(3.4, 0.0, -34.2), false)
	_add_destructible("ObjAmmoA", Vector3(-7.0, 0.65, -31.0), Vector3(1.5, 1.3, 1.4))
	_add_destructible("ObjAmmoB", Vector3(2.0, 0.65, -33.0), Vector3(1.5, 1.3, 1.4))
	if _cover_registry != null:
		_cover_registry.register_cover(Vector3(-4.0, 0.2, -39.8), Vector3(0.0, 0.0, 1.0), true)
		_cover_registry.register_cover(Vector3(-9.0, 0.2, -32.0), Vector3(0.5, 0.0, 0.8), true)
		_cover_registry.register_cover(Vector3(12.2, 0.2, -30.0), Vector3(-0.3, 0.0, 0.9), false)


func _add_destructible(node_name: String, pos: Vector3, size: Vector3) -> void:
	var cover: DestructibleCover = DestructibleCover.new()
	cover.name = node_name
	cover.position = pos
	cover.setup(size, _mats.wood, Game.SURFACE_WOOD)
	add_child(cover)
	destructibles.append(cover)
