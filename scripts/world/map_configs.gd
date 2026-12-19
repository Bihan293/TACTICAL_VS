class_name MapConfigs
extends RefCounted

## Single large, multi-elevation tactical map: SECTOR VALLEY (180 x 180 m).
## Exact analytical terrain height matches static box/ramp colliders 1:1 so
## buildings, cover, spawn pools, bots and players always rest cleanly on ground.

const PLATEAU_HALF_X: float = 26.0
const PLATEAU_HALF_Z: float = 16.0
const PLATEAU_HEIGHT: float = 1.8
const RAMP_RUN: float = 12.0
const RAMP_HALF_NS_X: float = 8.5
const RAMP_HALF_EW_Z: float = 6.5


static func get_map() -> Dictionary:
	return {
		"id": "sector_valley",
		"name": "SECTOR VALLEY",
		"desc": "180x180m valley: West Village (A), Elevated Ridge KPP (B), Fuel Depot (C).",
		"size": Game.WORLD_SIZE_M,
		"half_extent": Game.WORLD_HALF_EXTENT_M,
		"artillery_target": Vector3(0.0, PLATEAU_HEIGHT, 0.0),
		"hqs":
		[
			{
				"id": "blue_hq",
				"label": "BLUE HQ",
				"owner": Game.SectorOwner.BLUE,
				"pos": Vector3(0.0, 0.0, 72.0),
			},
			{
				"id": "red_hq",
				"label": "RED HQ",
				"owner": Game.SectorOwner.RED,
				"pos": Vector3(0.0, 0.0, -72.0),
			},
		],
		"sectors":
		[
			{
				"id": "A",
				"label": "VILLAGE",
				"pos": Vector3(-48.0, 0.0, 6.0),
				"radius": 12.5,
				"initial_owner": Game.SectorOwner.NEUTRAL,
			},
			{
				"id": "B",
				"label": "RIDGE KPP",
				"pos": Vector3(0.0, PLATEAU_HEIGHT, 0.0),
				"radius": 13.5,
				"initial_owner": Game.SectorOwner.NEUTRAL,
			},
			{
				"id": "C",
				"label": "FUEL DEPOT",
				"pos": Vector3(48.0, 0.0, -6.0),
				"radius": 12.5,
				"initial_owner": Game.SectorOwner.NEUTRAL,
			},
		],
		"spawn_pools":
		{
			"blue_hq": _blue_hq_spawns(),
			"red_hq": _red_hq_spawns(),
			"A": _sector_a_spawns(),
			"B": _sector_b_spawns(),
			"C": _sector_c_spawns(),
		},
	}


static func ground_height_at(x: float, z: float) -> float:
	var ax: float = absf(x)
	var az: float = absf(z)
	if ax <= PLATEAU_HALF_X and az <= PLATEAU_HALF_Z:
		return PLATEAU_HEIGHT
	if ax <= RAMP_HALF_NS_X and az > PLATEAU_HALF_Z and az <= PLATEAU_HALF_Z + RAMP_RUN:
		var t_ns: float = 1.0 - (az - PLATEAU_HALF_Z) / RAMP_RUN
		return PLATEAU_HEIGHT * clampf(t_ns, 0.0, 1.0)
	if az <= RAMP_HALF_EW_Z and ax > PLATEAU_HALF_X and ax <= PLATEAU_HALF_X + RAMP_RUN:
		var t_ew: float = 1.0 - (ax - PLATEAU_HALF_X) / RAMP_RUN
		return PLATEAU_HEIGHT * clampf(t_ew, 0.0, 1.0)
	return 0.0


static func _blue_hq_spawns() -> Array[Dictionary]:
	return [
		_sp(-8.0, 72.0, 0.0),
		_sp(8.0, 72.0, 0.0),
		_sp(-18.0, 70.0, -0.2),
		_sp(18.0, 70.0, 0.2),
		_sp(-26.0, 66.0, -0.35),
		_sp(26.0, 66.0, 0.35),
		_sp(-4.0, 77.5, 0.0),
		_sp(4.0, 77.5, 0.0),
	]


static func _red_hq_spawns() -> Array[Dictionary]:
	return [
		_sp(-8.0, -72.0, PI),
		_sp(8.0, -72.0, PI),
		_sp(-18.0, -70.0, PI - 0.2),
		_sp(18.0, -70.0, PI + 0.2),
		_sp(-26.0, -66.0, PI - 0.35),
		_sp(26.0, -66.0, PI + 0.35),
		_sp(-4.0, -77.5, PI),
		_sp(4.0, -77.5, PI),
	]


static func _sector_a_spawns() -> Array[Dictionary]:
	return [
		_sp(-55.0, 14.0, -0.5),
		_sp(-42.0, 14.5, 0.2),
		_sp(-57.0, 0.0, -1.2),
		_sp(-40.0, -3.5, 0.5),
		_sp(-54.0, -6.5, 2.5),
		_sp(-63.0, 8.0, -0.8),
	]


static func _sector_b_spawns() -> Array[Dictionary]:
	return [
		_sp(-13.0, 9.5, 0.0),
		_sp(13.0, 9.5, 0.0),
		_sp(-14.0, -9.5, PI),
		_sp(14.0, -9.5, PI),
		_sp(-19.0, 0.0, -1.4),
		_sp(19.0, 0.0, 1.4),
	]


static func _sector_c_spawns() -> Array[Dictionary]:
	return [
		_sp(42.0, 3.0, 0.3),
		_sp(55.0, 4.0, 0.5),
		_sp(40.0, -13.0, 2.7),
		_sp(56.0, -13.5, 2.5),
		_sp(61.0, -5.0, 1.4),
		_sp(52.0, -18.0, 2.9),
	]


static func _sp(x: float, z: float, yaw: float) -> Dictionary:
	return {
		"pos": Vector3(x, ground_height_at(x, z) + 0.08, z),
		"yaw": yaw,
	}
