class_name WorldBuilder
extends Node3D

## Builds one of three distinct 100 x 100 m tactical maps (CHECKPOINT,
## OUTSKIRTS, COMPOUND) out of all 33 validated GLB assets with matched static
## colliders, destructible crates, tactical cover points and sector markers.

const DEFAULT_SPAWN: Vector3 = Vector3(0.0, 0.08, 36.0)

var destructibles: Array[DestructibleCover] = []
var current_map_def: Dictionary = {}

var _mats: SurfaceMaterials
var _props: PropBuilder
var _cover_registry: CoverRegistry


func build_map(
	cover_registry: CoverRegistry,
	map_id: MatchConfig.MapId,
	quality: MatchConfig.Quality = MatchConfig.Quality.BALANCED
) -> Dictionary:
	_clear_world()
	_cover_registry = cover_registry
	_mats = SurfaceMaterials.new()
	_props = PropBuilder.new()
	_props.setup(self, _mats, quality != MatchConfig.Quality.LOW)
	current_map_def = MapConfigs.get_map(map_id)

	_build_ground_and_perimeter()
	match map_id:
		MatchConfig.MapId.OUTSKIRTS:
			_build_outskirts_map()
		MatchConfig.MapId.COMPOUND:
			_build_compound_map()
		_:
			_build_checkpoint_map()
	_build_sector_beacons()
	return current_map_def


func reset_destructibles() -> void:
	for cover in destructibles:
		if is_instance_valid(cover):
			cover.reset_cover()


func _clear_world() -> void:
	for child in get_children():
		child.queue_free()
	destructibles.clear()


func _build_ground_and_perimeter() -> void:
	_props.add_solid_box(
		"Ground",
		Vector3(0.0, -0.5, 0.0),
		Vector3(106.0, 1.0, 106.0),
		_mats.asphalt,
		Game.SURFACE_ASPHALT,
		false
	)
	_props.add_visual_box(
		"SidewalkW", Vector3(-16.0, 0.05, 0.0), Vector3(16.0, 0.10, 92.0), _mats.dirt
	)
	_props.add_visual_box(
		"SidewalkE", Vector3(16.0, 0.05, 0.0), Vector3(16.0, 0.10, 92.0), _mats.dirt
	)
	for i in range(9):
		_props.add_visual_box(
			"RoadDash_%d" % i,
			Vector3(0.0, 0.015, 34.0 - float(i) * 8.5),
			Vector3(0.28, 0.02, 3.8),
			_mats.road_paint
		)
	_props.add_solid_box(
		"WallN",
		Vector3(0.0, 2.8, -50.0),
		Vector3(102.0, 5.6, 2.0),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		false
	)
	_props.add_solid_box(
		"WallS",
		Vector3(0.0, 2.8, 50.0),
		Vector3(102.0, 5.6, 2.0),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		false
	)
	_props.add_solid_box(
		"WallE",
		Vector3(50.0, 2.8, 0.0),
		Vector3(2.0, 5.6, 102.0),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		false
	)
	_props.add_solid_box(
		"WallW",
		Vector3(-50.0, 2.8, 0.0),
		Vector3(2.0, 5.6, 102.0),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		false
	)
	_props.add_distant_skyline()


func _build_checkpoint_map() -> void:
	# Buildings framing the urban KPP avenue
	_props.add_house("HouseW1", "ruined", Vector3(-19.0, 0.0, 26.0), 90.0)
	_props.add_house("HouseE1", "brick", Vector3(19.0, 0.0, 25.0), -90.0)
	_props.add_house("HouseW2", "brick", Vector3(-20.0, 0.0, 4.0), 90.0)
	_props.add_house("HouseE2", "ruined", Vector3(21.0, 0.0, 2.0), -90.0)
	_props.add_house("HouseN1", "plaster", Vector3(-18.0, 0.0, -24.0), 0.0)
	_props.add_house("HouseN2", "ruined", Vector3(18.0, 0.0, -26.0), 180.0)

	# Armored Humvee at checkpoint + burned wrecks downrange
	_props.add_vehicle("KppHumvee", "hummer", Vector3(-3.2, 0.0, -1.5), -26.0)
	_props.add_vehicle("CourtyardWreck", "burned", Vector3(3.6, 0.0, 15.8), 160.0)
	_props.add_vehicle("AlleyVan", "burned_van", Vector3(26.5, 0.0, -10.5), 14.0)

	# Fortifications: sandbag walls, jersey barriers, road blocks, tank traps
	_props.add_sandbag_wall("BagSpawnL", Vector3(-4.2, 0.0, 30.8), 8.0)
	_props.add_sandbag_wall("BagSpawnR", Vector3(4.2, 0.0, 30.8), -8.0)
	_props.add_sandbag_wall("BagKppR", Vector3(6.2, 0.0, -1.0), 0.0)
	_props.add_sandbag_wall("BagObjN", Vector3(-2.0, 0.0, -35.0), 0.0)
	_props.add_sandbag_wall("BagObjW", Vector3(-9.5, 0.0, -29.0), 90.0)
	_props.add_jersey_barrier("BarL", Vector3(-6.0, 0.0, 19.5), 14.0)
	_props.add_jersey_barrier("BarR", Vector3(6.2, 0.0, 19.2), -14.0)
	_props.add_jersey_barrier("BarMid", Vector3(3.8, 0.0, 6.5), 6.0)
	_props.add_road_block("RoadBlkA", Vector3(-7.0, 0.0, 7.2), -8.0)
	_props.add_road_block("RoadBlkB", Vector3(7.0, 0.0, -14.0), 10.0)
	_props.add_tank_trap("TrapA", Vector3(-2.2, 0.0, 11.2), 18.0)
	_props.add_tank_trap("TrapB", Vector3(2.8, 0.0, -9.8), 42.0)

	# Street atmosphere: lamps, rubble, dead/pine trees, barrels, crates & ammo
	_props.add_lamp("LampL1", Vector3(-9.6, 0.0, 22.0), 90.0)
	_props.add_lamp("LampR1", Vector3(9.6, 0.0, 8.0), -90.0)
	_props.add_lamp("LampL2", Vector3(-9.6, 0.0, -16.0), 90.0)
	_props.add_rubble("RubbleA", Vector3(-12.5, 0.0, 16.0), 25.0)
	_props.add_rubble("RubbleB", Vector3(13.0, 0.0, -6.0), 110.0)
	_props.add_rubble("RubbleC", Vector3(-11.0, 0.0, -34.0), 60.0)
	_props.add_tree("TreeDeadW", true, Vector3(-28.0, 0.0, 16.0), 0.0)
	_props.add_tree("TreePineE", false, Vector3(32.0, 0.0, 14.0), 40.0)
	_props.add_tree("TreeDeadN", true, Vector3(4.0, 0.0, -40.0), 120.0)

	_props.add_barrel("BarrelRed", "red", Vector3(-7.6, 0.0, 29.2))
	_props.add_barrel("BarrelBlue", "blue", Vector3(8.0, 0.0, 17.0))
	_props.add_barrel("BarrelOlive", "olive", Vector3(-5.0, 0.0, -31.0))
	_props.add_barrel("BarrelYellow", "yellow", Vector3(7.8, 0.0, -4.0))
	_props.add_barrel("BarrelBurned", "burned", Vector3(4.8, 0.0, 12.6))
	_props.add_ammo_box("AmmoA", Vector3(-3.0, 0.0, 31.8), 18.0)
	_props.add_ammo_box("AmmoB", Vector3(5.6, 0.0, -2.5), -14.0)

	_add_destructible(
		"CrateW1", "props/crate_wood.glb", Vector3(-6.4, 0.0, 26.5), Vector3(1.0, 0.6, 0.6)
	)
	_add_destructible(
		"CrateM1", "props/crate_military.glb", Vector3(6.8, 0.0, 24.5), Vector3(0.9, 0.55, 0.55)
	)
	_add_destructible(
		"CrateW2", "props/crate_wood.glb", Vector3(8.5, 0.0, 11.5), Vector3(1.0, 0.6, 0.6)
	)
	_add_destructible(
		"CrateM2", "props/crate_military.glb", Vector3(-3.2, 0.0, -28.0), Vector3(0.9, 0.55, 0.55)
	)
	_register_common_cover()


func _build_outskirts_map() -> void:
	_props.add_house("OutHouseW1", "plaster", Vector3(-16.0, 0.0, 14.0), 90.0)
	_props.add_house("OutHouseE1", "plaster", Vector3(16.0, 0.0, 12.0), -90.0)
	_props.add_house("OutHouseW2", "brick", Vector3(-16.0, 0.0, -12.0), 90.0)
	_props.add_house("OutHouseE2", "ruined", Vector3(17.0, 0.0, -14.0), -90.0)
	_props.add_house("OutHouseN", "brick", Vector3(2.0, 0.0, -34.0), 0.0)

	_props.add_vehicle("SedanA", "sedan", Vector3(-3.6, 0.0, 20.5), 12.0)
	_props.add_vehicle("HatchA", "hatchback", Vector3(4.2, 0.0, 6.0), -18.0)
	_props.add_vehicle("VanA", "van", Vector3(-4.0, 0.0, -14.0), 165.0)

	_props.add_tree("PineA", false, Vector3(-24.0, 0.0, 28.0), 0.0)
	_props.add_tree("PineB", false, Vector3(-28.0, 0.0, 20.0), 45.0)
	_props.add_tree("PineC", false, Vector3(26.0, 0.0, 26.0), 90.0)
	_props.add_tree("PineD", false, Vector3(28.0, 0.0, -2.0), 135.0)
	_props.add_tree("DeadA", true, Vector3(-22.0, 0.0, -28.0), 20.0)

	_props.add_sandbag_wall("OutBagA", Vector3(-4.0, 0.0, 30.0), 0.0)
	_props.add_sandbag_wall("OutBagB", Vector3(4.5, 0.0, -2.0), 0.0)
	_props.add_road_block("OutBlkA", Vector3(0.0, 0.0, 12.5), 4.0)
	_props.add_jersey_barrier("OutBarB", Vector3(-8.0, 0.0, -5.0), 15.0)
	_props.add_lamp("OutLampA", Vector3(-9.2, 0.0, 18.0), 90.0)
	_props.add_lamp("OutLampB", Vector3(9.2, 0.0, -10.0), -90.0)
	_props.add_rubble("OutRubble", Vector3(11.0, 0.0, -22.0), 40.0)
	_props.add_barrel("OutB1", "blue", Vector3(6.2, 0.0, 16.0))
	_props.add_barrel("OutB2", "yellow", Vector3(-7.0, 0.0, -1.0))
	_add_destructible(
		"OutCr1", "props/crate_wood.glb", Vector3(-5.0, 0.0, 24.0), Vector3(1.0, 0.6, 0.6)
	)
	_add_destructible(
		"OutCr2", "props/crate_military.glb", Vector3(6.0, 0.0, -18.0), Vector3(0.9, 0.55, 0.55)
	)
	_add_destructible(
		"OutCr3", "props/crate_wood.glb", Vector3(1.0, 0.0, -25.0), Vector3(1.0, 0.6, 0.6)
	)
	_register_common_cover()


func _build_compound_map() -> void:
	_props.add_vehicle("CmpHumveeA", "hummer", Vector3(-6.0, 0.0, 18.0), -18.0)
	_props.add_vehicle("CmpHumveeB", "hummer", Vector3(7.0, 0.0, -6.0), 160.0)
	_props.add_vehicle("CmpWreck", "burned_van", Vector3(-8.0, 0.0, -16.0), 42.0)

	_props.add_sandbag_wall("CmpBag1", Vector3(-4.0, 0.0, 30.0), 0.0)
	_props.add_sandbag_wall("CmpBag2", Vector3(4.0, 0.0, 30.0), 0.0)
	_props.add_sandbag_wall("CmpBag3", Vector3(-10.0, 0.0, 8.0), 20.0)
	_props.add_sandbag_wall("CmpBag4", Vector3(10.0, 0.0, 8.0), -20.0)
	_props.add_sandbag_wall("CmpBag5", Vector3(0.0, 0.0, -22.0), 0.0)
	_props.add_sandbag_wall("CmpBag6", Vector3(-6.0, 0.0, -28.0), 90.0)
	_props.add_sandbag_wall("CmpBag7", Vector3(6.0, 0.0, -28.0), 90.0)

	_props.add_jersey_barrier("CmpBar1", Vector3(0.0, 0.0, 14.0), 0.0)
	_props.add_jersey_barrier("CmpBar2", Vector3(-14.0, 0.0, -4.0), 75.0)
	_props.add_jersey_barrier("CmpBar3", Vector3(14.0, 0.0, -4.0), -75.0)
	_props.add_tank_trap("CmpTrap1", Vector3(-4.5, 0.0, 22.0), 10.0)
	_props.add_tank_trap("CmpTrap2", Vector3(4.5, 0.0, 22.0), 35.0)
	_props.add_tank_trap("CmpTrap3", Vector3(0.0, 0.0, -12.0), 22.0)

	_props.add_house("CmpHQ", "ruined", Vector3(0.0, 0.0, -37.0), 0.0)
	_props.add_barrel("CmpB1", "olive", Vector3(-3.0, 0.0, -24.0))
	_props.add_barrel("CmpB2", "red", Vector3(3.0, 0.0, -24.0))
	_props.add_barrel("CmpB3", "burned", Vector3(11.0, 0.0, 4.0))
	_props.add_ammo_box("CmpAmmo1", Vector3(-1.5, 0.0, -23.5), 12.0)
	_props.add_rubble("CmpRub1", Vector3(-18.0, 0.0, 16.0), 30.0)
	_props.add_rubble("CmpRub2", Vector3(18.0, 0.0, -22.0), 120.0)
	_props.add_tree("CmpTree1", true, Vector3(-30.0, 0.0, 4.0), 0.0)
	_props.add_tree("CmpTree2", false, Vector3(30.0, 0.0, 10.0), 60.0)
	_props.add_lamp("CmpLamp1", Vector3(-10.0, 0.0, 14.0), 90.0)
	_props.add_lamp("CmpLamp2", Vector3(10.0, 0.0, -16.0), -90.0)

	_add_destructible(
		"CmpCr1", "props/crate_military.glb", Vector3(-5.0, 0.0, 26.0), Vector3(0.9, 0.55, 0.55)
	)
	_add_destructible(
		"CmpCr2", "props/crate_military.glb", Vector3(5.0, 0.0, 12.0), Vector3(0.9, 0.55, 0.55)
	)
	_add_destructible(
		"CmpCr3", "props/crate_wood.glb", Vector3(0.0, 0.0, -5.0), Vector3(1.0, 0.6, 0.6)
	)
	_register_common_cover()


func _build_sector_beacons() -> void:
	var sectors: Array = current_map_def.get("sectors", []) as Array
	for item in sectors:
		var s: Dictionary = item as Dictionary
		var pos: Vector3 = s["pos"] as Vector3
		var pole: MeshInstance3D = MeshInstance3D.new()
		pole.name = "SectorPole_%s" % str(s["id"])
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.05
		cyl.bottom_radius = 0.05
		cyl.height = 5.2
		cyl.radial_segments = 6
		pole.mesh = cyl
		pole.position = pos + Vector3(0.0, 2.6, 0.0)
		pole.material_override = _mats.metal
		pole.layers = Game.RENDER_WORLD
		add_child(pole)

		var flag: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(1.6, 0.9, 0.08)
		flag.mesh = box
		flag.position = pos + Vector3(0.8, 4.7, 0.0)
		flag.material_override = _mats.hazard
		flag.layers = Game.RENDER_WORLD
		add_child(flag)


func _register_common_cover() -> void:
	if _cover_registry == null:
		return
	_cover_registry.clear_all()
	var pts: Array[Dictionary] = [
		{"p": Vector3(-5.8, 0.2, 17.6), "n": Vector3(0.2, 0.0, 0.98), "low": true},
		{"p": Vector3(6.2, 0.2, 17.2), "n": Vector3(-0.2, 0.0, 0.98), "low": true},
		{"p": Vector3(3.8, 0.2, 5.0), "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"p": Vector3(-6.2, 0.2, -3.2), "n": Vector3(0.0, 0.0, 1.0), "low": false},
		{"p": Vector3(6.2, 0.2, -2.5), "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"p": Vector3(-11.0, 0.2, -12.0), "n": Vector3(0.4, 0.0, 0.9), "low": false},
		{"p": Vector3(12.0, 0.2, -12.0), "n": Vector3(-0.4, 0.0, 0.9), "low": false},
		{"p": Vector3(22.0, 0.2, -8.0), "n": Vector3(-0.5, 0.0, 0.86), "low": false},
		{"p": Vector3(-4.0, 0.2, -29.0), "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"p": Vector3(4.5, 0.2, -29.0), "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"p": Vector3(-4.0, 0.2, 29.0), "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"p": Vector3(4.0, 0.2, 29.0), "n": Vector3(0.0, 0.0, -1.0), "low": true},
	]
	for item in pts:
		_cover_registry.register_cover(
			item["p"] as Vector3, item["n"] as Vector3, bool(item["low"])
		)


func _add_destructible(
	node_name: String, glb_path: String, pos: Vector3, col_size: Vector3
) -> void:
	var cover: DestructibleCover = DestructibleCover.new()
	cover.name = node_name
	cover.position = pos
	cover.setup_glb(glb_path, col_size, Game.SURFACE_WOOD, false)
	add_child(cover)
	destructibles.append(cover)
