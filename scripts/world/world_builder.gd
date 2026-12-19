class_name WorldBuilder
extends Node3D

## Builds SECTOR VALLEY (180 x 180 m): multi-elevation ridge plateau with four
## wide sloped ramps, West Village (Sector A), Central Ridge KPP (Sector B),
## East Fuel Depot (Sector C), South/North fortified HQs, outer flank lanes,
## MultiMesh clutter/markings, destructible crates and dynamic sector flags.

var destructibles: Array[DestructibleCover] = []
var current_map_def: Dictionary = {}

var _mats: SurfaceMaterials
var _props: PropBuilder
var _cover_registry: CoverRegistry
var _sector_flags: Dictionary = {}
var _sector_rings: Dictionary = {}


func build_map(
	cover_registry: CoverRegistry, quality: MatchConfig.Quality = MatchConfig.Quality.BALANCED
) -> Dictionary:
	_clear_world()
	_cover_registry = cover_registry
	var potato: bool = quality == MatchConfig.Quality.POTATO
	var shadows_on: bool = (
		quality == MatchConfig.Quality.BALANCED or quality == MatchConfig.Quality.HIGH
	)
	var dist_scale: float = (
		0.52 if potato else (0.74 if quality == MatchConfig.Quality.LOW else 1.0)
	)
	_mats = SurfaceMaterials.new(potato)
	_props = PropBuilder.new()
	_props.setup(self, _mats, shadows_on, dist_scale)
	current_map_def = MapConfigs.get_map()

	_build_terrain_and_perimeter(potato)
	_build_central_ridge_sector_b()
	_build_west_village_sector_a()
	_build_east_depot_sector_c()
	_build_blue_hq()
	_build_red_hq()
	_build_flank_lanes_and_clutter(potato)
	_build_sector_beacons()
	_register_cover_points()
	return current_map_def


func reset_destructibles() -> void:
	for cover in destructibles:
		if is_instance_valid(cover):
			cover.reset_cover()


func set_sector_flag_owner(sector_id: String, owner: int, contested: bool) -> void:
	var target_mat: StandardMaterial3D = (
		_mats.hazard if contested else _mats.sector_material_for(owner)
	)
	if _sector_flags.has(sector_id):
		var flag: MeshInstance3D = _sector_flags[sector_id] as MeshInstance3D
		if is_instance_valid(flag):
			flag.material_override = target_mat
	if _sector_rings.has(sector_id):
		var ring: MeshInstance3D = _sector_rings[sector_id] as MeshInstance3D
		if is_instance_valid(ring):
			ring.material_override = target_mat


func _clear_world() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	destructibles.clear()
	_sector_flags.clear()
	_sector_rings.clear()


func _build_terrain_and_perimeter(potato: bool) -> void:
	var half: float = Game.WORLD_HALF_EXTENT_M
	# Base valley ground
	_props.add_solid_box(
		"Ground",
		Vector3(0.0, -0.5, 0.0),
		Vector3(Game.WORLD_SIZE_M + 8.0, 1.0, Game.WORLD_SIZE_M + 8.0),
		_mats.grass_dry,
		Game.SURFACE_SAND,
		false
	)
	# North-South highway & East-West dirt cross-track
	_props.add_visual_box(
		"HighwayNS", Vector3(0.0, 0.015, 0.0), Vector3(17.0, 0.03, Game.WORLD_SIZE_M), _mats.asphalt
	)
	_props.add_visual_box(
		"CrossRoadEW", Vector3(0.0, 0.012, 0.0), Vector3(150.0, 0.024, 13.0), _mats.dirt
	)
	# Batched highway dashed lines (1 draw call)
	var dashes: Array[Transform3D] = []
	for i in range(18):
		var z_pos: float = 82.0 - float(i) * 9.6
		if absf(z_pos) < MapConfigs.PLATEAU_HALF_Z + MapConfigs.RAMP_RUN + 1.0:
			continue
		dashes.append(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.034, z_pos)))
	_props.add_multimesh_boxes("RoadDashes", Vector3(0.32, 0.01, 4.2), _mats.road_paint, dashes)

	# Central raised plateau (exact match to MapConfigs.ground_height_at)
	var ph: float = MapConfigs.PLATEAU_HEIGHT
	_props.add_solid_box(
		"CentralPlateau",
		Vector3(0.0, ph * 0.5, 0.0),
		Vector3(MapConfigs.PLATEAU_HALF_X * 2.0, ph, MapConfigs.PLATEAU_HALF_Z * 2.0),
		_mats.concrete,
		Game.SURFACE_CONCRETE,
		false
	)
	_props.add_visual_box(
		"PlateauCapRoad",
		Vector3(0.0, ph + 0.015, 0.0),
		Vector3(17.0, 0.03, MapConfigs.PLATEAU_HALF_Z * 2.0),
		_mats.asphalt
	)
	_build_plateau_ramps()

	# Perimeter walls (180x180 play space)
	var wall_len: float = Game.WORLD_SIZE_M + 4.0
	_props.add_solid_box(
		"WallN",
		Vector3(0.0, 3.0, -half),
		Vector3(wall_len, 6.0, 2.5),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		false
	)
	_props.add_solid_box(
		"WallS",
		Vector3(0.0, 3.0, half),
		Vector3(wall_len, 6.0, 2.5),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		false
	)
	_props.add_solid_box(
		"WallE",
		Vector3(half, 3.0, 0.0),
		Vector3(2.5, 6.0, wall_len),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		false
	)
	_props.add_solid_box(
		"WallW",
		Vector3(-half, 3.0, 0.0),
		Vector3(2.5, 6.0, wall_len),
		_mats.concrete_dark,
		Game.SURFACE_CONCRETE,
		false
	)
	if not potato:
		_props.add_distant_skyline()


func _build_plateau_ramps() -> void:
	var h: float = MapConfigs.PLATEAU_HEIGHT
	var run: float = MapConfigs.RAMP_RUN
	var slope_len: float = sqrt(run * run + h * h)
	var theta: float = atan2(h, run)
	var thick: float = 0.6
	var cy: float = h * 0.5 - cos(theta) * thick * 0.5
	var shift: float = sin(theta) * thick * 0.5
	var ns_mid_z: float = MapConfigs.PLATEAU_HALF_Z + run * 0.5
	var ew_mid_x: float = MapConfigs.PLATEAU_HALF_X + run * 0.5

	_props.add_solid_box(
		"RampSouth",
		Vector3(0.0, cy, ns_mid_z - shift),
		Vector3(MapConfigs.RAMP_HALF_NS_X * 2.0, thick, slope_len),
		_mats.asphalt,
		Game.SURFACE_ASPHALT,
		false,
		Vector3(theta, 0.0, 0.0)
	)
	_props.add_solid_box(
		"RampNorth",
		Vector3(0.0, cy, -ns_mid_z + shift),
		Vector3(MapConfigs.RAMP_HALF_NS_X * 2.0, thick, slope_len),
		_mats.asphalt,
		Game.SURFACE_ASPHALT,
		false,
		Vector3(-theta, 0.0, 0.0)
	)
	_props.add_solid_box(
		"RampWest",
		Vector3(-ew_mid_x + shift, cy, 0.0),
		Vector3(slope_len, thick, MapConfigs.RAMP_HALF_EW_Z * 2.0),
		_mats.dirt,
		Game.SURFACE_SAND,
		false,
		Vector3(0.0, 0.0, theta)
	)
	_props.add_solid_box(
		"RampEast",
		Vector3(ew_mid_x - shift, cy, 0.0),
		Vector3(slope_len, thick, MapConfigs.RAMP_HALF_EW_Z * 2.0),
		_mats.dirt,
		Game.SURFACE_SAND,
		false,
		Vector3(0.0, 0.0, -theta)
	)


func _build_central_ridge_sector_b() -> void:
	var y: float = MapConfigs.PLATEAU_HEIGHT
	_props.add_vehicle("B_Humvee", "hummer", Vector3(-6.2, y, 2.2), -28.0)
	_props.add_vehicle("B_Burned", "burned", Vector3(7.4, y, -4.5), 152.0)
	_props.add_sandbag_wall("B_BagS1", Vector3(-13.5, y, 12.6), 4.0)
	_props.add_sandbag_wall("B_BagS2", Vector3(13.5, y, 12.6), -4.0)
	_props.add_sandbag_wall("B_BagN1", Vector3(-13.5, y, -12.6), 176.0)
	_props.add_sandbag_wall("B_BagN2", Vector3(13.5, y, -12.6), -176.0)
	_props.add_jersey_barrier("B_BarSW", Vector3(-16.5, y, 6.2), 18.0)
	_props.add_jersey_barrier("B_BarNE", Vector3(16.5, y, -6.2), -18.0)
	_props.add_road_block("B_BlkS", Vector3(3.4, y, 11.4), -12.0)
	_props.add_road_block("B_BlkN", Vector3(-3.4, y, -11.4), 12.0)
	_props.add_tank_trap("B_TrapW", Vector3(-11.8, y, -2.5), 25.0)
	_props.add_tank_trap("B_TrapE", Vector3(12.2, y, 3.0), 48.0)
	_props.add_ammo_box("B_Ammo", Vector3(10.8, y, 11.2), 16.0)
	_props.add_barrel("B_BarrelY", "yellow", Vector3(-9.2, y, 6.8))
	_props.add_barrel("B_BarrelO", "olive", Vector3(9.8, y, -8.5))
	_add_destructible(
		"B_CrateW", "props/crate_wood.glb", Vector3(-14.5, y, 0.5), Vector3(1.0, 0.6, 0.6)
	)
	_add_destructible(
		"B_CrateM", "props/crate_military.glb", Vector3(14.8, y, 0.8), Vector3(0.9, 0.55, 0.55)
	)


func _build_west_village_sector_a() -> void:
	_props.add_house("A_HouseBrick", "brick", Vector3(-62.0, 0.0, 18.0), 90.0)
	_props.add_house("A_HouseRuined", "ruined", Vector3(-42.0, 0.0, 24.0), 180.0)
	_props.add_house("A_HousePlaster", "plaster", Vector3(-62.0, 0.0, -10.0), 90.0)
	_props.add_house("A_HouseNorth", "brick", Vector3(-44.0, 0.0, -24.0), 0.0)
	_props.add_vehicle("A_Sedan", "sedan", Vector3(-46.0, 0.0, 12.2), 16.0)
	_props.add_vehicle("A_Van", "van", Vector3(-52.5, 0.0, -1.5), -82.0)
	_props.add_sandbag_wall("A_Bag1", Vector3(-40.5, 0.0, 12.5), 10.0)
	_props.add_sandbag_wall("A_Bag2", Vector3(-54.5, 0.0, 11.5), -18.0)
	_props.add_sandbag_wall("A_Bag3", Vector3(-42.0, 0.0, -8.0), 165.0)
	_props.add_jersey_barrier("A_Bar1", Vector3(-48.5, 0.0, -12.0), 0.0)
	_props.add_rubble("A_Rub1", Vector3(-57.0, 0.0, 6.0), 32.0)
	_props.add_rubble("A_Rub2", Vector3(-37.0, 0.0, 18.0), 110.0)
	_props.add_lamp("A_Lamp1", Vector3(-39.5, 0.0, 6.0), -90.0)
	_props.add_tree("A_Pine1", false, Vector3(-72.0, 0.0, 26.0), 15.0)
	_props.add_tree("A_Pine2", false, Vector3(-74.0, 0.0, -22.0), 75.0)
	_props.add_barrel("A_BarrelB", "blue", Vector3(-44.0, 0.0, 14.5))
	_add_destructible(
		"A_Crate", "props/crate_wood.glb", Vector3(-49.0, 0.0, 1.5), Vector3(1.0, 0.6, 0.6)
	)


func _build_east_depot_sector_c() -> void:
	_props.add_house("C_Warehouse", "ruined", Vector3(64.0, 0.0, -16.0), -90.0)
	_props.add_house("C_Office", "plaster", Vector3(62.0, 0.0, 16.0), -90.0)
	_props.add_house("C_NorthBlock", "brick", Vector3(44.0, 0.0, -32.0), 0.0)
	_props.add_vehicle("C_BurnedVan", "burned_van", Vector3(48.0, 0.0, -1.0), 22.0)
	_props.add_vehicle("C_Hatch", "hatchback", Vector3(41.5, 0.0, 12.0), -34.0)
	_props.add_sandbag_wall("C_Bag1", Vector3(41.0, 0.0, -10.5), 14.0)
	_props.add_sandbag_wall("C_Bag2", Vector3(55.0, 0.0, -11.5), -14.0)
	_props.add_sandbag_wall("C_Bag3", Vector3(45.5, 0.0, 5.8), 180.0)
	_props.add_jersey_barrier("C_Bar1", Vector3(56.0, 0.0, 1.0), 82.0)
	_props.add_tank_trap("C_Trap1", Vector3(38.0, 0.0, -18.0), 15.0)
	_props.add_tank_trap("C_Trap2", Vector3(52.0, 0.0, -24.0), 42.0)
	_props.add_barrel("C_B1", "red", Vector3(45.0, 0.0, -8.2))
	_props.add_barrel("C_B2", "burned", Vector3(46.2, 0.0, -8.8))
	_props.add_barrel("C_B3", "olive", Vector3(53.0, 0.0, -4.0))
	_props.add_barrel("C_B4", "yellow", Vector3(51.5, 0.0, -13.5))
	_props.add_rubble("C_Rub1", Vector3(59.0, 0.0, 6.0), 55.0)
	_props.add_ammo_box("C_Ammo", Vector3(43.2, 0.0, -9.8), -20.0)
	_props.add_tree("C_Dead1", true, Vector3(74.0, 0.0, 2.0), 40.0)
	_props.add_tree("C_Pine1", false, Vector3(72.0, 0.0, -34.0), 120.0)
	_add_destructible(
		"C_Crate", "props/crate_military.glb", Vector3(52.0, 0.0, 1.5), Vector3(0.9, 0.55, 0.55)
	)


func _build_blue_hq() -> void:
	_props.add_house("BlueHQ_BarracksW", "plaster", Vector3(-22.0, 0.0, 81.0), 0.0)
	_props.add_house("BlueHQ_BarracksE", "brick", Vector3(22.0, 0.0, 81.0), 0.0)
	_props.add_vehicle("BlueHQ_Humvee", "hummer", Vector3(-12.5, 0.0, 65.5), 14.0)
	_props.add_sandbag_wall("BlueHQ_BagL", Vector3(-8.5, 0.0, 61.5), 10.0)
	_props.add_sandbag_wall("BlueHQ_BagR", Vector3(8.5, 0.0, 61.5), -10.0)
	_props.add_sandbag_wall("BlueHQ_BagW", Vector3(-26.0, 0.0, 60.0), 22.0)
	_props.add_sandbag_wall("BlueHQ_BagE", Vector3(26.0, 0.0, 60.0), -22.0)
	_props.add_jersey_barrier("BlueHQ_BarC", Vector3(0.0, 0.0, 56.0), 0.0)
	_props.add_ammo_box("BlueHQ_Ammo", Vector3(-6.5, 0.0, 63.0), 12.0)
	_props.add_barrel("BlueHQ_Barrel", "blue", Vector3(11.0, 0.0, 64.0))
	_props.add_lamp("BlueHQ_LampL", Vector3(-10.0, 0.0, 54.0), 90.0)
	_props.add_lamp("BlueHQ_LampR", Vector3(10.0, 0.0, 54.0), -90.0)
	_props.add_visual_box(
		"BlueHQ_Pad", Vector3(0.0, 0.04, 72.0), Vector3(14.0, 0.04, 8.0), _mats.sector_blue
	)


func _build_red_hq() -> void:
	_props.add_house("RedHQ_CmdW", "ruined", Vector3(-22.0, 0.0, -81.0), 180.0)
	_props.add_house("RedHQ_CmdE", "brick", Vector3(22.0, 0.0, -81.0), 180.0)
	_props.add_vehicle("RedHQ_Van", "burned_van", Vector3(12.5, 0.0, -65.5), 165.0)
	_props.add_sandbag_wall("RedHQ_BagL", Vector3(-8.5, 0.0, -61.5), 170.0)
	_props.add_sandbag_wall("RedHQ_BagR", Vector3(8.5, 0.0, -61.5), -170.0)
	_props.add_sandbag_wall("RedHQ_BagW", Vector3(-26.0, 0.0, -60.0), 158.0)
	_props.add_sandbag_wall("RedHQ_BagE", Vector3(26.0, 0.0, -60.0), -158.0)
	_props.add_jersey_barrier("RedHQ_BarC", Vector3(0.0, 0.0, -56.0), 0.0)
	_props.add_ammo_box("RedHQ_Ammo", Vector3(6.5, 0.0, -63.0), -12.0)
	_props.add_barrel("RedHQ_Barrel", "red", Vector3(-11.0, 0.0, -64.0))
	_props.add_lamp("RedHQ_LampL", Vector3(-10.0, 0.0, -54.0), 90.0)
	_props.add_lamp("RedHQ_LampR", Vector3(10.0, 0.0, -54.0), -90.0)
	_props.add_visual_box(
		"RedHQ_Pad", Vector3(0.0, 0.04, -72.0), Vector3(14.0, 0.04, 8.0), _mats.sector_red
	)


func _build_flank_lanes_and_clutter(potato: bool) -> void:
	# Mid-valley approach cover between HQs and central ridge
	_props.add_jersey_barrier("MidS_L", Vector3(-12.0, 0.0, 40.0), 16.0)
	_props.add_jersey_barrier("MidS_R", Vector3(12.0, 0.0, 40.0), -16.0)
	_props.add_jersey_barrier("MidN_L", Vector3(-12.0, 0.0, -40.0), -16.0)
	_props.add_jersey_barrier("MidN_R", Vector3(12.0, 0.0, -40.0), 16.0)
	_props.add_road_block("MidS_C", Vector3(0.0, 0.0, 38.0), 0.0)
	_props.add_road_block("MidN_C", Vector3(0.0, 0.0, -38.0), 0.0)

	# Outer flank trees & boulder cover
	_props.add_tree("FlankPineW1", false, Vector3(-34.0, 0.0, 48.0), 0.0)
	_props.add_tree("FlankPineW2", true, Vector3(-48.0, 0.0, -46.0), 40.0)
	_props.add_tree("FlankPineE1", false, Vector3(34.0, 0.0, -48.0), 90.0)
	_props.add_tree("FlankPineE2", false, Vector3(44.0, 0.0, 44.0), 130.0)
	_props.add_rubble("FlankRubSW", Vector3(-28.0, 0.0, 42.0), 18.0)
	_props.add_rubble("FlankRubNE", Vector3(28.0, 0.0, -42.0), 108.0)

	# Batched highway bollards (1 draw call)
	var bollards: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		var x_pos: float = float(side) * 9.8
		for i in range(10):
			var z_s: float = 34.0 + float(i) * 4.5
			bollards.append(Transform3D(Basis.IDENTITY, Vector3(x_pos, 0.45, z_s)))
			bollards.append(Transform3D(Basis.IDENTITY, Vector3(x_pos, 0.45, -z_s)))
	_props.add_multimesh_boxes(
		"RoadBollards", Vector3(0.32, 0.9, 0.32), _mats.concrete, bollards, 130.0
	)

	# Batched valley stone/tuft scatter (skipped on Potato Mode)
	if not potato:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 202612
		var tufts: Array[Transform3D] = []
		for _i in range(72):
			var sx: float = rng.randf_range(-78.0, 78.0)
			var sz: float = rng.randf_range(-78.0, 78.0)
			if absf(sx) < 12.0 or (absf(sx) < 30.0 and absf(sz) < 20.0):
				continue
			var sy: float = MapConfigs.ground_height_at(sx, sz) + 0.14
			var sc: float = rng.randf_range(0.55, 1.35)
			var b: Basis = Basis.IDENTITY.rotated(Vector3.UP, rng.randf() * TAU).scaled(
				Vector3(sc, sc * 0.55, sc)
			)
			tufts.append(Transform3D(b, Vector3(sx, sy, sz)))
		_props.add_multimesh_boxes(
			"ValleyRocks", Vector3(0.75, 0.45, 0.75), _mats.dirt, tufts, 95.0
		)


func _build_sector_beacons() -> void:
	var sectors: Array = current_map_def.get("sectors", []) as Array
	for item in sectors:
		var s: Dictionary = item as Dictionary
		var sid: String = str(s["id"])
		var pos: Vector3 = s["pos"] as Vector3
		var pole: MeshInstance3D = MeshInstance3D.new()
		pole.name = "SectorPole_%s" % sid
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.06
		cyl.bottom_radius = 0.08
		cyl.height = 7.4
		cyl.radial_segments = 6
		pole.mesh = cyl
		pole.position = pos + Vector3(0.0, 3.7, 0.0)
		pole.material_override = _mats.metal
		pole.layers = Game.RENDER_WORLD
		add_child(pole)

		var flag: MeshInstance3D = MeshInstance3D.new()
		flag.name = "SectorFlag_%s" % sid
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(2.4, 1.25, 0.10)
		flag.mesh = box
		flag.position = pos + Vector3(1.2, 6.7, 0.0)
		flag.material_override = _mats.sector_neutral
		flag.layers = Game.RENDER_WORLD
		add_child(flag)
		_sector_flags[sid] = flag

		var radius: float = float(s.get("radius", 12.0))
		var ring: MeshInstance3D = MeshInstance3D.new()
		ring.name = "SectorRing_%s" % sid
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = maxf(1.0, radius - 0.24)
		torus.outer_radius = radius
		torus.rings = 32
		torus.ring_segments = 6
		ring.mesh = torus
		ring.position = pos + Vector3(0.0, 0.08, 0.0)
		ring.material_override = _mats.sector_neutral
		ring.layers = Game.RENDER_WORLD
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_sector_rings[sid] = ring


func _register_cover_points() -> void:
	if _cover_registry == null:
		return
	_cover_registry.clear_all()
	var y: float = MapConfigs.PLATEAU_HEIGHT
	var pts: Array[Dictionary] = [
		{"p": Vector3(-13.5, y + 0.2, 11.4), "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"p": Vector3(13.5, y + 0.2, 11.4), "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"p": Vector3(-13.5, y + 0.2, -11.4), "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"p": Vector3(13.5, y + 0.2, -11.4), "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"p": Vector3(-6.2, y + 0.2, 0.5), "n": Vector3(0.4, 0.0, 0.9), "low": false},
		{"p": Vector3(7.4, y + 0.2, -3.0), "n": Vector3(-0.4, 0.0, 0.9), "low": true},
		{"p": Vector3(-40.5, 0.2, 11.2), "n": Vector3(0.2, 0.0, 0.98), "low": true},
		{"p": Vector3(-54.5, 0.2, 10.2), "n": Vector3(-0.2, 0.0, 0.98), "low": true},
		{"p": Vector3(-42.0, 0.2, -6.8), "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"p": Vector3(41.0, 0.2, -9.2), "n": Vector3(0.2, 0.0, -0.98), "low": true},
		{"p": Vector3(55.0, 0.2, -10.2), "n": Vector3(-0.2, 0.0, -0.98), "low": true},
		{"p": Vector3(45.5, 0.2, 4.4), "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"p": Vector3(-12.0, 0.2, 38.5), "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"p": Vector3(12.0, 0.2, 38.5), "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"p": Vector3(-12.0, 0.2, -38.5), "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"p": Vector3(12.0, 0.2, -38.5), "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"p": Vector3(-8.5, 0.2, 60.2), "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"p": Vector3(8.5, 0.2, 60.2), "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"p": Vector3(-8.5, 0.2, -60.2), "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"p": Vector3(8.5, 0.2, -60.2), "n": Vector3(0.0, 0.0, 1.0), "low": true},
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
