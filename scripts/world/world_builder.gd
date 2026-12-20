class_name WorldBuilder
extends Node3D

## Builds CHERNOVODSK VALLEY (480 x 480 m playable Arma-style map):
## - Continuous HeightMapShape3D rolling terrain + surrounding mountain ring
## - Wide asphalt/dirt road network conforming to hills + dashed lines
## - Dense MultiMesh pine/broadleaf forests, shrubs, grass tufts & boulders
## - Genuinely ENTERABLE multi-room buildings, 2nd floors, garages, warehouses
## - 5 capture sectors (A-E) + fortified Blue/Red HQs with vehicle spawn pads

var destructibles: Array[DestructibleCover] = []
var current_map_def: Dictionary = {}

var _mats: SurfaceMaterials
var _props: PropBuilder
var _buildings: BuildingBuilder
var _terrain: TerrainBuilder
var _foliage: FoliageBuilder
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
		0.52 if potato else (0.76 if quality == MatchConfig.Quality.LOW else 1.0)
	)
	_mats = SurfaceMaterials.new(potato, quality == MatchConfig.Quality.HIGH)
	_props = PropBuilder.new()
	_props.setup(self, _mats, shadows_on, dist_scale)
	_buildings = BuildingBuilder.new()
	_buildings.setup(self, _mats, shadows_on, dist_scale)
	_terrain = TerrainBuilder.new()
	_terrain.setup(self, _mats, shadows_on)
	_foliage = FoliageBuilder.new()
	_foliage.setup(self, _mats, shadows_on, dist_scale)
	current_map_def = MapConfigs.get_map()

	_terrain.build_all(potato)
	_build_sector_b_novograd()
	_build_sector_a_zelenka()
	_build_sector_c_sawmill()
	_build_sector_d_ridge_kpp()
	_build_sector_e_fuel_depot()
	_build_blue_hq()
	_build_red_hq()
	_build_vehicle_pads()
	_build_checkpoints()
	_buildings.commit()
	_props.commit()
	_foliage.build_forests_and_grass(potato)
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


func _gy(x: float, z: float) -> float:
	return MapConfigs.ground_height_at(x, z)


func _build_sector_b_novograd() -> void:
	var y: float = _gy(0.0, 0.0)
	_buildings.add_house_2f("B_HouseSW", Vector3(-20.0, y, 18.0), 180.0, false)
	_buildings.add_house_2f("B_HouseSE", Vector3(20.0, y, 18.0), 180.0, true)
	_buildings.add_house_2f("B_HouseNW", Vector3(-20.0, y, -18.0), 0.0, true)
	_buildings.add_house_2f("B_HouseNE", Vector3(20.0, y, -18.0), 0.0, false)
	_buildings.add_cottage_1f("B_CottageW", Vector3(-32.0, y, -9.0), 90.0, true)
	_buildings.add_cottage_1f("B_CottageE", Vector3(32.0, y, 9.0), -90.0, false)
	_props.add_vehicle("B_Humvee", "hummer", Vector3(-8.8, y, 6.8), -28.0)
	_props.add_vehicle("B_Burned", "burned", Vector3(9.2, y, -6.5), 148.0)
	_props.add_sandbag_wall("B_BagS1", Vector3(-12.5, y, 11.2), 6.0)
	_props.add_sandbag_wall("B_BagS2", Vector3(12.5, y, 11.2), -6.0)
	_props.add_sandbag_wall("B_BagN1", Vector3(-12.5, y, -11.2), 174.0)
	_props.add_sandbag_wall("B_BagN2", Vector3(12.5, y, -11.2), -174.0)
	_props.add_jersey_barrier("B_BarW", Vector3(-15.5, y, -0.5), 86.0)
	_props.add_jersey_barrier("B_BarE", Vector3(15.5, y, 0.5), -86.0)
	_props.add_road_block("B_BlkS", Vector3(4.5, y, 12.8), -10.0)
	_props.add_road_block("B_BlkN", Vector3(-4.5, y, -12.8), 10.0)
	_props.add_lamp("B_LampSW", Vector3(-8.0, y, 14.0), 90.0)
	_props.add_lamp("B_LampNE", Vector3(8.0, y, -14.0), -90.0)
	_props.add_ammo_box("B_Ammo", Vector3(11.0, y, 10.2), 14.0)
	_add_destructible(
		"B_CrateW", "props/crate_wood.glb", Vector3(-14.5, y, 6.2), Vector3(1.0, 0.6, 0.6)
	)
	_add_destructible(
		"B_CrateE", "props/crate_military.glb", Vector3(14.5, y, -6.2), Vector3(0.9, 0.55, 0.55)
	)


func _build_sector_a_zelenka() -> void:
	var y: float = _gy(-116.0, 46.0)
	_buildings.add_house_2f("A_HouseW1", Vector3(-135.0, y, 36.0), 90.0, false)
	_buildings.add_house_2f("A_HouseW2", Vector3(-135.0, y, 58.0), 90.0, true)
	_buildings.add_house_2f("A_HouseS", Vector3(-100.0, y, 64.0), 180.0, false)
	_buildings.add_cottage_1f("A_CottageE", Vector3(-96.0, y, 30.0), -48.0, false)
	_buildings.add_cottage_1f("A_CottageN", Vector3(-121.0, y, 22.0), 0.0, true)
	_props.add_vehicle("A_Sedan", "sedan", Vector3(-111.0, y, 54.0), 24.0)
	_props.add_vehicle("A_Van", "van", Vector3(-124.0, y, 42.0), -76.0)
	_props.add_sandbag_wall("A_Bag1", Vector3(-106.0, y, 42.0), 16.0)
	_props.add_sandbag_wall("A_Bag2", Vector3(-123.0, y, 52.0), -20.0)
	_props.add_sandbag_wall("A_Bag3", Vector3(-110.0, y, 35.0), 170.0)
	_props.add_jersey_barrier("A_Bar1", Vector3(-102.0, y, 50.0), 84.0)
	_props.add_rubble("A_Rub1", Vector3(-126.0, y, 64.0), 30.0)
	_props.add_lamp("A_Lamp1", Vector3(-106.0, y, 56.0), -90.0)
	_props.add_barrel("A_BarrelB", "blue", Vector3(-113.0, y, 58.0))
	_add_destructible(
		"A_Crate", "props/crate_wood.glb", Vector3(-119.0, y, 46.0), Vector3(1.0, 0.6, 0.6)
	)


func _build_sector_c_sawmill() -> void:
	var y: float = _gy(120.0, -34.0)
	_buildings.add_warehouse("C_Warehouse", Vector3(133.0, y, -46.0), -90.0)
	_buildings.add_house_2f("C_Foreman2F", Vector3(106.0, y, -54.0), 0.0, true)
	_buildings.add_cottage_1f("C_Office1F", Vector3(136.0, y, -19.0), -90.0, true)
	_buildings.add_watchtower("C_TowerW", Vector3(95.0, y, -38.0), 90.0)
	_props.add_vehicle("C_BurnedVan", "burned_van", Vector3(119.0, y, -29.0), 22.0)
	_props.add_vehicle("C_Hatch", "hatchback", Vector3(114.0, y, -40.0), -40.0)
	_props.add_sandbag_wall("C_Bag1", Vector3(110.0, y, -29.0), 14.0)
	_props.add_sandbag_wall("C_Bag2", Vector3(124.0, y, -42.0), -18.0)
	_props.add_tank_trap("C_Trap1", Vector3(104.0, y, -42.0), 20.0)
	_props.add_barrel("C_B1", "olive", Vector3(126.0, y, -22.0))
	_props.add_barrel("C_B2", "yellow", Vector3(127.0, y, -23.0))
	_props.add_rubble("C_Rub1", Vector3(116.0, y, -14.0), 45.0)
	_add_destructible(
		"C_Crate", "props/crate_military.glb", Vector3(123.0, y, -34.0), Vector3(0.9, 0.55, 0.55)
	)


func _build_sector_d_ridge_kpp() -> void:
	var y: float = _gy(-68.0, -98.0)
	_buildings.add_bunker_hq("D_BunkerS", Vector3(-56.0, y, -86.0), 20.0)
	_buildings.add_bunker_hq("D_BunkerW", Vector3(-82.0, y, -104.0), 110.0)
	_buildings.add_watchtower("D_TowerE", Vector3(-52.0, y, -110.0), 180.0)
	_buildings.add_cottage_1f("D_GuardHouse", Vector3(-76.0, y, -82.0), -38.0, false)
	_props.add_sandbag_wall("D_BagS", Vector3(-66.0, y, -84.0), 12.0)
	_props.add_sandbag_wall("D_BagE", Vector3(-52.0, y, -98.0), -82.0)
	_props.add_jersey_barrier("D_BarW", Vector3(-78.0, y, -94.0), 18.0)
	_props.add_tank_trap("D_Trap1", Vector3(-60.0, y, -79.0), 22.0)
	_props.add_tank_trap("D_Trap2", Vector3(-70.0, y, -114.0), 46.0)
	_props.add_road_block("D_Blk", Vector3(-68.0, y, -91.0), 0.0)
	_props.add_ammo_box("D_Ammo", Vector3(-63.0, y, -96.0), 18.0)
	_add_destructible(
		"D_Crate", "props/crate_military.glb", Vector3(-72.0, y, -99.0), Vector3(0.9, 0.55, 0.55)
	)


func _build_sector_e_fuel_depot() -> void:
	var y: float = _gy(86.0, 100.0)
	_buildings.add_warehouse("E_Warehouse", Vector3(99.0, y, 85.0), 0.0)
	_buildings.add_garage("E_Garage", Vector3(66.0, y, 106.0), 90.0)
	_buildings.add_cottage_1f("E_Office", Vector3(72.0, y, 84.0), 0.0, false)
	_buildings.add_watchtower("E_TowerE", Vector3(111.0, y, 100.0), -90.0)
	_props.add_vehicle("E_Hatch", "hatchback", Vector3(84.0, y, 91.0), -30.0)
	_props.add_vehicle("E_Burned", "burned", Vector3(79.0, y, 112.0), 132.0)
	_props.add_sandbag_wall("E_Bag1", Vector3(76.0, y, 96.0), 16.0)
	_props.add_sandbag_wall("E_Bag2", Vector3(92.0, y, 104.0), -20.0)
	_props.add_jersey_barrier("E_Bar1", Vector3(86.0, y, 116.0), 0.0)
	_props.add_tank_trap("E_Trap1", Vector3(74.0, y, 119.0), 15.0)
	_props.add_barrel("E_B1", "red", Vector3(88.0, y, 94.0))
	_props.add_barrel("E_B2", "burned", Vector3(89.2, y, 94.6))
	_props.add_barrel("E_B3", "yellow", Vector3(94.0, y, 97.5))
	_props.add_barrel("E_B4", "olive", Vector3(95.0, y, 96.6))
	_add_destructible(
		"E_Crate", "props/crate_wood.glb", Vector3(82.0, y, 101.0), Vector3(1.0, 0.6, 0.6)
	)


func _build_blue_hq() -> void:
	var y: float = _gy(0.0, 198.0)
	_buildings.add_garage("BlueHQ_GarageW", Vector3(-28.0, y, 196.0), 0.0)
	_buildings.add_garage("BlueHQ_GarageE", Vector3(28.0, y, 196.0), 0.0)
	_buildings.add_bunker_hq("BlueHQ_BunkerW", Vector3(-34.0, y, 214.0), 180.0)
	_buildings.add_bunker_hq("BlueHQ_BunkerE", Vector3(34.0, y, 214.0), 180.0)
	_buildings.add_watchtower("BlueHQ_TowerW", Vector3(-41.0, y, 176.0), 180.0)
	_buildings.add_watchtower("BlueHQ_TowerE", Vector3(41.0, y, 176.0), 180.0)
	_props.add_vehicle("BlueHQ_Humvee", "hummer", Vector3(-13.5, y, 180.0), 12.0)
	_props.add_sandbag_wall("BlueHQ_BagL", Vector3(-10.0, y, 174.0), 6.0)
	_props.add_sandbag_wall("BlueHQ_BagR", Vector3(10.0, y, 174.0), -6.0)
	_props.add_jersey_barrier("BlueHQ_BarW", Vector3(-17.0, y, 174.0), 0.0)
	_props.add_jersey_barrier("BlueHQ_BarE", Vector3(17.0, y, 174.0), 0.0)
	_props.add_ammo_box("BlueHQ_Ammo", Vector3(-8.0, y, 176.5), 10.0)
	_props.add_barrel("BlueHQ_Barrel", "blue", Vector3(13.5, y, 178.0))
	_props.add_lamp("BlueHQ_LampL", Vector3(-9.5, y, 172.0), 90.0)
	_props.add_lamp("BlueHQ_LampR", Vector3(9.5, y, 172.0), -90.0)


func _build_red_hq() -> void:
	var y: float = _gy(0.0, -198.0)
	_buildings.add_garage("RedHQ_GarageW", Vector3(-28.0, y, -196.0), 180.0)
	_buildings.add_garage("RedHQ_GarageE", Vector3(28.0, y, -196.0), 180.0)
	_buildings.add_bunker_hq("RedHQ_BunkerW", Vector3(-34.0, y, -214.0), 0.0)
	_buildings.add_bunker_hq("RedHQ_BunkerE", Vector3(34.0, y, -214.0), 0.0)
	_buildings.add_watchtower("RedHQ_TowerW", Vector3(-41.0, y, -176.0), 0.0)
	_buildings.add_watchtower("RedHQ_TowerE", Vector3(41.0, y, -176.0), 0.0)
	_props.add_vehicle("RedHQ_Van", "burned_van", Vector3(13.5, y, -180.0), 166.0)
	_props.add_sandbag_wall("RedHQ_BagL", Vector3(-10.0, y, -174.0), 174.0)
	_props.add_sandbag_wall("RedHQ_BagR", Vector3(10.0, y, -174.0), -174.0)
	_props.add_jersey_barrier("RedHQ_BarW", Vector3(-17.0, y, -174.0), 0.0)
	_props.add_jersey_barrier("RedHQ_BarE", Vector3(17.0, y, -174.0), 0.0)
	_props.add_ammo_box("RedHQ_Ammo", Vector3(8.0, y, -176.5), -10.0)
	_props.add_barrel("RedHQ_Barrel", "red", Vector3(-13.5, y, -178.0))
	_props.add_lamp("RedHQ_LampL", Vector3(-9.5, y, -172.0), 90.0)
	_props.add_lamp("RedHQ_LampR", Vector3(9.5, y, -172.0), -90.0)


func _build_vehicle_pads() -> void:
	for item in current_map_def.get("vehicle_pads", []) as Array:
		var vp: Dictionary = item as Dictionary
		var p: Vector3 = vp["pos"] as Vector3
		var owner: int = int(vp["owner"])
		var yaw: float = float(vp["yaw"])
		var tint: StandardMaterial3D = _mats.sector_material_for(owner)
		var pad: MeshInstance3D = MeshInstance3D.new()
		pad.name = "VehiclePad_%s" % str(vp["id"])
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(5.6, 0.06, 9.0)
		pad.mesh = box
		pad.position = p + Vector3(0.0, 0.05, 0.0)
		pad.rotation = Vector3(0.0, yaw, 0.0)
		pad.material_override = _mats.concrete_slab
		pad.layers = Game.RENDER_WORLD
		pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pad)

		var stripe: MeshInstance3D = MeshInstance3D.new()
		var sbox: BoxMesh = BoxMesh.new()
		sbox.size = Vector3(5.2, 0.03, 0.6)
		stripe.mesh = sbox
		stripe.position = p + Vector3(0.0, 0.09, -3.9 * cos(yaw))
		stripe.rotation = Vector3(0.0, yaw, 0.0)
		stripe.material_override = tint
		stripe.layers = Game.RENDER_WORLD
		stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(stripe)


func _build_checkpoints() -> void:
	# Roadside tactical ambush checkpoints between HQs and NOVOGRAD
	var pts: Array[Vector2] = [
		Vector2(-10.5, 114.0),
		Vector2(10.5, 114.0),
		Vector2(-10.5, -94.0),
		Vector2(10.5, -94.0),
	]
	for i in range(pts.size()):
		var pt: Vector2 = pts[i]
		var y: float = _gy(pt.x, pt.y)
		_props.add_sandbag_wall(
			"Chk_Bag_%d" % i, Vector3(pt.x, y, pt.y), 14.0 if pt.x < 0 else -14.0
		)
		_props.add_road_block("Chk_Blk_%d" % i, Vector3(pt.x * 0.72, y, pt.y + 4.0), 0.0)
	_props.add_vehicle("MidW_Burned", "burned", Vector3(-62.0, _gy(-62.0, 102.0), 102.0), 58.0)
	_props.add_vehicle("MidE_Burned", "burned_van", Vector3(62.0, _gy(62.0, -76.0), -76.0), -64.0)
	_props.add_rubble("MidW_Rub", Vector3(-50.0, _gy(-50.0, 24.0), 24.0), 28.0)
	_props.add_rubble("MidE_Rub", Vector3(58.0, _gy(58.0, -14.0), -14.0), 112.0)


func _build_sector_beacons() -> void:
	var sectors: Array = current_map_def.get("sectors", []) as Array
	for item in sectors:
		var s: Dictionary = item as Dictionary
		var sid: String = str(s["id"])
		var pos: Vector3 = s["pos"] as Vector3
		var pole: MeshInstance3D = MeshInstance3D.new()
		pole.name = "SectorPole_%s" % sid
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.08
		cyl.bottom_radius = 0.11
		cyl.height = 12.0
		cyl.radial_segments = 6
		pole.mesh = cyl
		pole.position = pos + Vector3(0.0, 6.0, 0.0)
		pole.material_override = _mats.metal
		pole.layers = Game.RENDER_WORLD
		add_child(pole)

		var flag: MeshInstance3D = MeshInstance3D.new()
		flag.name = "SectorFlag_%s" % sid
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(3.8, 1.9, 0.12)
		flag.mesh = box
		flag.position = pos + Vector3(1.9, 10.9, 0.0)
		flag.material_override = _mats.sector_neutral
		flag.layers = Game.RENDER_WORLD
		add_child(flag)
		_sector_flags[sid] = flag

		var radius: float = float(s.get("radius", 18.0))
		var ring: MeshInstance3D = MeshInstance3D.new()
		ring.name = "SectorRing_%s" % sid
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = maxf(1.0, radius - 0.34)
		torus.outer_radius = radius
		torus.rings = 36
		torus.ring_segments = 6
		ring.mesh = torus
		ring.position = pos + Vector3(0.0, 0.14, 0.0)
		ring.material_override = _mats.sector_neutral
		ring.layers = Game.RENDER_WORLD
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_sector_rings[sid] = ring


func _register_cover_points() -> void:
	if _cover_registry == null:
		return
	_cover_registry.clear_all()
	var specs: Array[Dictionary] = [
		# Sector B (Novograd)
		{"x": -12.5, "z": 10.0, "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"x": 12.5, "z": 10.0, "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"x": -12.5, "z": -10.0, "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"x": 12.5, "z": -10.0, "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"x": -15.5, "z": -0.5, "n": Vector3(1.0, 0.0, 0.0), "low": true},
		{"x": 15.5, "z": 0.5, "n": Vector3(-1.0, 0.0, 0.0), "low": true},
		{"x": -8.8, "z": 5.0, "n": Vector3(0.5, 0.0, -0.86), "low": false},
		{"x": 9.2, "z": -5.0, "n": Vector3(-0.5, 0.0, 0.86), "low": true},
		# Sector A (Zelenka)
		{"x": -106.0, "z": 40.8, "n": Vector3(0.2, 0.0, -0.98), "low": true},
		{"x": -123.0, "z": 50.8, "n": Vector3(-0.2, 0.0, -0.98), "low": true},
		{"x": -110.0, "z": 36.2, "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"x": -102.0, "z": 51.2, "n": Vector3(1.0, 0.0, 0.0), "low": true},
		{"x": -111.0, "z": 52.5, "n": Vector3(0.5, 0.0, 0.86), "low": false},
		{"x": -124.0, "z": 40.5, "n": Vector3(-0.8, 0.0, 0.6), "low": false},
		# Sector C (Sawmill)
		{"x": 110.0, "z": -27.8, "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"x": 124.0, "z": -40.8, "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"x": 119.0, "z": -27.2, "n": Vector3(-0.4, 0.0, 0.9), "low": false},
		{"x": 114.0, "z": -38.5, "n": Vector3(0.4, 0.0, -0.9), "low": true},
		# Sector D (Ridge KPP)
		{"x": -66.0, "z": -85.2, "n": Vector3(0.2, 0.0, 0.98), "low": true},
		{"x": -53.2, "z": -98.0, "n": Vector3(1.0, 0.0, 0.0), "low": true},
		{"x": -78.0, "z": -92.8, "n": Vector3(-0.5, 0.0, 0.86), "low": true},
		{"x": -68.0, "z": -92.2, "n": Vector3(0.0, 0.0, 1.0), "low": true},
		# Sector E (Fuel Depot)
		{"x": 76.0, "z": 97.2, "n": Vector3(-0.5, 0.0, 0.86), "low": true},
		{"x": 92.0, "z": 102.8, "n": Vector3(0.4, 0.0, -0.9), "low": true},
		{"x": 86.0, "z": 114.8, "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"x": 84.0, "z": 89.5, "n": Vector3(0.3, 0.0, 0.95), "low": false},
		# Checkpoints + Blue/Red HQs
		{"x": -10.5, "z": 112.8, "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"x": 10.5, "z": 112.8, "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"x": -10.5, "z": -92.8, "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"x": 10.5, "z": -92.8, "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"x": -10.0, "z": 175.2, "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"x": 10.0, "z": 175.2, "n": Vector3(0.0, 0.0, -1.0), "low": true},
		{"x": -10.0, "z": -175.2, "n": Vector3(0.0, 0.0, 1.0), "low": true},
		{"x": 10.0, "z": -175.2, "n": Vector3(0.0, 0.0, 1.0), "low": true},
	]
	for sp in specs:
		var sx: float = float(sp["x"])
		var sz: float = float(sp["z"])
		_cover_registry.register_cover(
			Vector3(sx, _gy(sx, sz) + 0.2, sz), sp["n"] as Vector3, bool(sp["low"])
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
