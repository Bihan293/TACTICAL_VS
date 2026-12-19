class_name MapConfigs
extends RefCounted

## Single source of truth for CHERNOVODSK VALLEY (480 x 480 m playable Arma-style
## valley inside a 576 x 576 m rolling mountain ring).
## Exact analytical heightfield matches HeightMapShape3D + ArrayMesh 1:1 so
## flat graded town pads, motor pools, enterable buildings, roads, cover,
## foliage and spawn pools all rest flush on terrain with zero floating/sinking.

const WORLD_SIZE: float = 480.0
const WORLD_HALF: float = 240.0
const TERRAIN_SPAN: float = 576.0
const TERRAIN_GRID: int = 97
const PLATEAU_HEIGHT: float = 1.8

const PADS: Array[Dictionary] = [
	{
		"id": "blue_hq",
		"shape": "rect",
		"cx": 0.0,
		"cz": 198.0,
		"hx": 48.0,
		"hz": 28.0,
		"blend": 16.0,
		"y": 2.0,
	},
	{
		"id": "red_hq",
		"shape": "rect",
		"cx": 0.0,
		"cz": -198.0,
		"hx": 48.0,
		"hz": 28.0,
		"blend": 16.0,
		"y": 2.0,
	},
	{
		"id": "A",
		"shape": "circle",
		"cx": -116.0,
		"cz": 46.0,
		"r": 36.0,
		"blend": 18.0,
		"y": 3.5,
	},
	{
		"id": "B",
		"shape": "rect",
		"cx": 0.0,
		"cz": 0.0,
		"hx": 40.0,
		"hz": 34.0,
		"blend": 18.0,
		"y": 1.8,
	},
	{
		"id": "C",
		"shape": "circle",
		"cx": 120.0,
		"cz": -34.0,
		"r": 34.0,
		"blend": 18.0,
		"y": 5.0,
	},
	{
		"id": "D",
		"shape": "circle",
		"cx": -68.0,
		"cz": -98.0,
		"r": 29.0,
		"blend": 24.0,
		"y": 10.5,
	},
	{
		"id": "E",
		"shape": "circle",
		"cx": 86.0,
		"cz": 100.0,
		"r": 34.0,
		"blend": 18.0,
		"y": 1.2,
	},
]

const ROADS: Array[Dictionary] = [
	{
		"name": "HighwayNS",
		"asphalt": true,
		"width": 11.0,
		"pts":
		[
			Vector2(0.0, 206.0),
			Vector2(0.0, 128.0),
			Vector2(0.0, 0.0),
			Vector2(0.0, -128.0),
			Vector2(0.0, -206.0),
		],
	},
	{
		"name": "WestLoop",
		"asphalt": true,
		"width": 9.0,
		"pts":
		[
			Vector2(-12.0, 190.0),
			Vector2(-108.0, 146.0),
			Vector2(-116.0, 46.0),
			Vector2(-102.0, -34.0),
			Vector2(-68.0, -98.0),
			Vector2(-12.0, -190.0),
		],
	},
	{
		"name": "EastLoop",
		"asphalt": true,
		"width": 9.0,
		"pts":
		[
			Vector2(12.0, 190.0),
			Vector2(86.0, 100.0),
			Vector2(120.0, -34.0),
			Vector2(102.0, -138.0),
			Vector2(12.0, -190.0),
		],
	},
	{
		"name": "CentralEW",
		"asphalt": false,
		"width": 8.0,
		"pts":
		[
			Vector2(-116.0, 46.0),
			Vector2(-56.0, 26.0),
			Vector2(0.0, 0.0),
			Vector2(62.0, -16.0),
			Vector2(120.0, -34.0),
		],
	},
	{
		"name": "NorthFlank",
		"asphalt": false,
		"width": 7.0,
		"pts":
		[
			Vector2(-68.0, -98.0),
			Vector2(0.0, -92.0),
			Vector2(64.0, -76.0),
			Vector2(120.0, -34.0),
		],
	},
	{
		"name": "SouthFlank",
		"asphalt": false,
		"width": 7.0,
		"pts":
		[
			Vector2(-116.0, 46.0),
			Vector2(-58.0, 104.0),
			Vector2(0.0, 114.0),
			Vector2(86.0, 100.0),
		],
	},
]


static func get_map() -> Dictionary:
	return {
		"id": "chernovodsk_valley",
		"name": "CHERNOVODSK VALLEY",
		"desc": "480x480m Arma valley: 5 sectors (A-E), forests, roads & enterable towns.",
		"size": Game.WORLD_SIZE_M,
		"half_extent": Game.WORLD_HALF_EXTENT_M,
		"artillery_target": Vector3(0.0, 1.8, 0.0),
		"hqs":
		[
			{
				"id": "blue_hq",
				"label": "BLUE HQ",
				"owner": Game.SectorOwner.BLUE,
				"pos": Vector3(0.0, ground_height_at(0.0, 198.0), 198.0),
			},
			{
				"id": "red_hq",
				"label": "RED HQ",
				"owner": Game.SectorOwner.RED,
				"pos": Vector3(0.0, ground_height_at(0.0, -198.0), -198.0),
			},
		],
		"sectors":
		[
			{
				"id": "A",
				"label": "ZELENKA",
				"pos": Vector3(-116.0, ground_height_at(-116.0, 46.0), 46.0),
				"radius": 18.0,
				"initial_owner": Game.SectorOwner.NEUTRAL,
			},
			{
				"id": "B",
				"label": "NOVOGRAD",
				"pos": Vector3(0.0, ground_height_at(0.0, 0.0), 0.0),
				"radius": 20.0,
				"initial_owner": Game.SectorOwner.NEUTRAL,
			},
			{
				"id": "C",
				"label": "SAWMILL",
				"pos": Vector3(120.0, ground_height_at(120.0, -34.0), -34.0),
				"radius": 18.0,
				"initial_owner": Game.SectorOwner.NEUTRAL,
			},
			{
				"id": "D",
				"label": "RIDGE KPP",
				"pos": Vector3(-68.0, ground_height_at(-68.0, -98.0), -98.0),
				"radius": 16.0,
				"initial_owner": Game.SectorOwner.NEUTRAL,
			},
			{
				"id": "E",
				"label": "FUEL DEPOT",
				"pos": Vector3(86.0, ground_height_at(86.0, 100.0), 100.0),
				"radius": 18.0,
				"initial_owner": Game.SectorOwner.NEUTRAL,
			},
		],
		"vehicle_pads": _vehicle_pads(),
		"spawn_pools":
		{
			"blue_hq": _hq_spawns(1.0),
			"red_hq": _hq_spawns(-1.0),
			"A": _sector_a_spawns(),
			"B": _sector_b_spawns(),
			"C": _sector_c_spawns(),
			"D": _sector_d_spawns(),
			"E": _sector_e_spawns(),
		},
	}


static func ground_height_at(x: float, z: float) -> float:
	var h: float = _rolling_hills_height(x, z)
	for pad in PADS:
		var d: float = _pad_distance(x, z, pad)
		if d <= 0.0:
			return float(pad["y"])
		var blend: float = float(pad["blend"])
		if d < blend:
			var t: float = _smoothstep(0.0, 1.0, d / blend)
			h = lerpf(float(pad["y"]), h, t)
	# Outer valley mountain ring beyond playable +-235m edge
	var edge: float = maxf(absf(x), absf(z))
	if edge > 234.0:
		var rim_t: float = clampf((edge - 234.0) / 54.0, 0.0, 1.0)
		var ridge_var: float = 0.72 + 0.28 * sin(x * 0.045 + z * 0.032)
		h += rim_t * rim_t * 36.0 * ridge_var
	return h


static func distance_to_nearest_road(x: float, z: float) -> float:
	var p: Vector2 = Vector2(x, z)
	var best: float = 9999.0
	for road in ROADS:
		var hw: float = float(road["width"]) * 0.5
		var pts: Array = road["pts"] as Array
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i] as Vector2
			var b: Vector2 = pts[i + 1] as Vector2
			var d: float = _dist_point_segment(p, a, b) - hw
			if d < best:
				best = d
	return best


static func is_clear_for_foliage(x: float, z: float, margin: float = 2.0) -> bool:
	if absf(x) > 236.0 or absf(z) > 236.0:
		return false
	for pad in PADS:
		if _pad_distance(x, z, pad) < margin:
			return false
	if distance_to_nearest_road(x, z) < margin + 1.8:
		return false
	return true


static func _rolling_hills_height(x: float, z: float) -> float:
	var w1: float = sin(x * 0.017 + 0.5) * cos(z * 0.015 - 0.3) * 4.2
	var w2: float = sin((x + z) * 0.026) * 2.1
	var w3: float = cos(x * 0.041 - z * 0.037) * 0.9
	# Gentle ridge rise along west-northwest flanking hills
	var nw_hill: float = exp(-((x + 150.0) * (x + 150.0) + (z + 110.0) * (z + 110.0)) / 9200.0)
	var ne_hill: float = exp(-((x - 165.0) * (x - 165.0) + (z + 120.0) * (z + 120.0)) / 9800.0)
	var sw_hill: float = exp(-((x + 165.0) * (x + 165.0) + (z - 140.0) * (z - 140.0)) / 8600.0)
	var h: float = 1.6 + w1 + w2 + w3 + nw_hill * 9.5 + ne_hill * 7.0 + sw_hill * 6.5
	return maxf(0.2, h)


static func _pad_distance(x: float, z: float, pad: Dictionary) -> float:
	var dx: float = x - float(pad["cx"])
	var dz: float = z - float(pad["cz"])
	if str(pad["shape"]) == "circle":
		return sqrt(dx * dx + dz * dz) - float(pad["r"])
	var ox: float = maxf(absf(dx) - float(pad["hx"]), 0.0)
	var oz: float = maxf(absf(dz) - float(pad["hz"]), 0.0)
	return sqrt(ox * ox + oz * oz)


static func _dist_point_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _vehicle_pads() -> Array[Dictionary]:
	return [
		{
			"id": "blue_pad_1",
			"owner": Game.SectorOwner.BLUE,
			"label": "BLUE MOTOR POOL W",
			"pos": Vector3(-28.0, ground_height_at(-28.0, 184.0), 184.0),
			"yaw": 0.0,
		},
		{
			"id": "blue_pad_2",
			"owner": Game.SectorOwner.BLUE,
			"label": "BLUE MOTOR POOL E",
			"pos": Vector3(28.0, ground_height_at(28.0, 184.0), 184.0),
			"yaw": 0.0,
		},
		{
			"id": "red_pad_1",
			"owner": Game.SectorOwner.RED,
			"label": "RED MOTOR POOL W",
			"pos": Vector3(-28.0, ground_height_at(-28.0, -184.0), -184.0),
			"yaw": PI,
		},
		{
			"id": "red_pad_2",
			"owner": Game.SectorOwner.RED,
			"label": "RED MOTOR POOL E",
			"pos": Vector3(28.0, ground_height_at(28.0, -184.0), -184.0),
			"yaw": PI,
		},
		{
			"id": "sector_e_pad",
			"owner": Game.SectorOwner.NEUTRAL,
			"label": "DEPOT GARAGE",
			"pos": Vector3(98.0, ground_height_at(98.0, 114.0), 114.0),
			"yaw": -0.6,
		},
		{
			"id": "sector_c_pad",
			"owner": Game.SectorOwner.NEUTRAL,
			"label": "SAWMILL YARD",
			"pos": Vector3(106.0, ground_height_at(106.0, -18.0), -18.0),
			"yaw": -1.2,
		},
	]


static func _hq_spawns(z_sign: float) -> Array[Dictionary]:
	# 32 spaced, non-overlapping infantry spots per HQ (ready for 32v32!)
	var list: Array[Dictionary] = []
	var yaw: float = 0.0 if z_sign > 0.0 else PI
	var z_rows: Array[float] = [194.0, 200.0, 206.0, 212.0]
	var x_cols: Array[float] = [-16.0, -11.5, -7.0, -2.5, 2.5, 7.0, 11.5, 16.0]
	for zr in z_rows:
		for xc in x_cols:
			list.append(_sp(xc, zr * z_sign, yaw))
	return list


static func _sector_a_spawns() -> Array[Dictionary]:
	return [
		_sp(-115.0, 48.0, 0.2),
		_sp(-106.0, 47.0, 0.5),
		_sp(-125.0, 48.0, -0.4),
		_sp(-116.0, 60.0, 0.0),
		_sp(-109.0, 32.0, 2.8),
		_sp(-126.0, 31.0, 2.5),
		_sp(-98.0, 46.0, 1.3),
		_sp(-118.0, 69.0, 0.1),
		_sp(-128.0, 69.0, -0.3),
		_sp(-106.0, 22.0, 2.9),
	]


static func _sector_b_spawns() -> Array[Dictionary]:
	return [
		_sp(-11.0, 15.0, 0.0),
		_sp(11.0, 15.0, 0.0),
		_sp(-11.0, -15.0, PI),
		_sp(11.0, -15.0, PI),
		_sp(-19.0, 4.0, -1.2),
		_sp(19.0, -4.0, 1.2),
		_sp(-19.0, -5.0, -1.6),
		_sp(19.0, 5.0, 1.6),
		_sp(-29.0, 10.0, -0.8),
		_sp(29.0, -10.0, 2.4),
		_sp(-9.0, 24.0, 0.1),
		_sp(9.0, -24.0, PI - 0.1),
	]


static func _sector_c_spawns() -> Array[Dictionary]:
	return [
		_sp(118.0, -35.0, -1.2),
		_sp(111.0, -25.0, -0.8),
		_sp(122.0, -48.0, -1.8),
		_sp(104.0, -32.0, 1.4),
		_sp(125.0, -18.0, 0.4),
		_sp(114.0, -18.0, 0.0),
		_sp(100.0, -44.0, 2.2),
		_sp(120.0, -61.0, 2.9),
		_sp(106.0, -12.0, 0.2),
		_sp(134.0, -29.0, -1.5),
	]


static func _sector_d_spawns() -> Array[Dictionary]:
	return [
		_sp(-66.0, -96.0, 2.8),
		_sp(-74.0, -96.0, 2.5),
		_sp(-58.0, -98.0, 1.7),
		_sp(-68.0, -106.0, 0.2),
		_sp(-76.0, -109.0, -0.3),
		_sp(-62.0, -110.0, 0.5),
		_sp(-69.0, -82.0, 3.0),
		_sp(-58.0, -76.0, 2.4),
		_sp(-85.0, -90.0, -1.4),
		_sp(-66.0, -118.0, 0.0),
	]


static func _sector_e_spawns() -> Array[Dictionary]:
	return [
		_sp(86.0, 101.0, -0.5),
		_sp(76.0, 102.0, -0.2),
		_sp(96.0, 102.0, -0.9),
		_sp(84.0, 110.0, 0.0),
		_sp(92.0, 112.0, -0.3),
		_sp(76.0, 118.0, 0.2),
		_sp(88.0, 84.0, 2.9),
		_sp(84.0, 74.0, 3.0),
		_sp(104.0, 105.0, -1.2),
		_sp(72.0, 94.0, 0.7),
	]


static func _sp(x: float, z: float, yaw: float) -> Dictionary:
	return {
		"pos": Vector3(x, ground_height_at(x, z) + 0.10, z),
		"yaw": yaw,
	}
