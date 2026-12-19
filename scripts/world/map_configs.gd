class_name MapConfigs
extends RefCounted

## Data definitions for the three playable tactical maps: deploy points for the
## live top-down Deploy Map, capture sectors for Assault mode, enemy/ally spawn
## points and artillery strike coordinates.


static func get_map(map_id: MatchConfig.MapId) -> Dictionary:
	match map_id:
		MatchConfig.MapId.OUTSKIRTS:
			return _outskirts()
		MatchConfig.MapId.COMPOUND:
			return _compound()
	return _checkpoint()


static func _checkpoint() -> Dictionary:
	return {
		"name": "CHECKPOINT",
		"desc": "Urban avenue KPP: ruined brick blocks, Humvee wreck & flank alley.",
		"artillery_target": Vector3(-2.0, 0.0, -30.0),
		"deploy_points":
		[
			{"label": "SOUTH HQ", "pos": Vector3(0.0, 0.08, 36.0)},
			{"label": "WEST COVER", "pos": Vector3(-11.5, 0.08, 28.0)},
			{"label": "EAST ALLEY", "pos": Vector3(24.0, 0.08, 22.0)},
			{"label": "FORWARD KPP", "pos": Vector3(0.0, 0.08, 12.0)},
		],
		"sectors":
		[
			{"id": "A", "label": "COURTYARD", "pos": Vector3(0.0, 0.0, 14.0), "radius": 8.0},
			{"id": "B", "label": "CHECKPOINT", "pos": Vector3(0.0, 0.0, -6.0), "radius": 8.5},
			{"id": "C", "label": "RADIO POST", "pos": Vector3(-2.0, 0.0, -30.0), "radius": 9.0},
		],
		"enemy_spawns":
		[
			Vector3(-5.8, 0.08, 15.0),
			Vector3(6.8, 0.08, 12.0),
			Vector3(-6.2, 0.08, -2.5),
			Vector3(6.2, 0.08, -2.5),
			Vector3(24.0, 0.08, -8.0),
			Vector3(-4.0, 0.08, -28.0),
			Vector3(5.0, 0.08, -31.0),
			Vector3(-12.0, 0.08, -18.0),
		],
		"ally_spawns":
		[
			Vector3(-4.0, 0.08, 32.5),
			Vector3(4.0, 0.08, 32.5),
			Vector3(-8.0, 0.08, 30.0),
			Vector3(8.0, 0.08, 30.0),
		],
	}


static func _outskirts() -> Dictionary:
	return {
		"name": "OUTSKIRTS",
		"desc": "Residential crossfire: houses, parked sedans, pines & narrow yards.",
		"artillery_target": Vector3(2.0, 0.0, -28.0),
		"deploy_points":
		[
			{"label": "MAIN ROAD", "pos": Vector3(0.0, 0.08, 36.0)},
			{"label": "PINE GROVE", "pos": Vector3(-20.0, 0.08, 26.0)},
			{"label": "YARD FLANK", "pos": Vector3(22.0, 0.08, 24.0)},
			{"label": "MID STREET", "pos": Vector3(2.0, 0.08, 10.0)},
		],
		"sectors":
		[
			{"id": "A", "label": "CROSSROAD", "pos": Vector3(0.0, 0.0, 12.0), "radius": 8.0},
			{"id": "B", "label": "RESIDENCE", "pos": Vector3(-12.0, 0.0, -8.0), "radius": 8.5},
			{"id": "C", "label": "NORTH YARD", "pos": Vector3(2.0, 0.0, -28.0), "radius": 9.0},
		],
		"enemy_spawns":
		[
			Vector3(-8.0, 0.08, 10.0),
			Vector3(9.0, 0.08, 8.0),
			Vector3(-12.0, 0.08, -8.0),
			Vector3(12.0, 0.08, -10.0),
			Vector3(0.0, 0.08, -18.0),
			Vector3(-6.0, 0.08, -28.0),
			Vector3(7.0, 0.08, -28.0),
			Vector3(20.0, 0.08, -6.0),
		],
		"ally_spawns":
		[
			Vector3(-3.5, 0.08, 32.0),
			Vector3(3.5, 0.08, 32.0),
			Vector3(-16.0, 0.08, 24.0),
			Vector3(16.0, 0.08, 24.0),
		],
	}


static func _compound() -> Dictionary:
	return {
		"name": "COMPOUND",
		"desc": "Military FOB: Humvee convoy, sandbag rings, tank traps & long lines.",
		"artillery_target": Vector3(0.0, 0.0, -26.0),
		"deploy_points":
		[
			{"label": "CONVOY GATE", "pos": Vector3(0.0, 0.08, 37.0)},
			{"label": "WEST BERM", "pos": Vector3(-22.0, 0.08, 24.0)},
			{"label": "EAST BERM", "pos": Vector3(22.0, 0.08, 24.0)},
			{"label": "INNER RING", "pos": Vector3(0.0, 0.08, 11.0)},
		],
		"sectors":
		[
			{"id": "A", "label": "OUTER GATE", "pos": Vector3(0.0, 0.0, 15.0), "radius": 8.5},
			{"id": "B", "label": "DEPOT", "pos": Vector3(0.0, 0.0, -5.0), "radius": 9.0},
			{"id": "C", "label": "COMMAND", "pos": Vector3(0.0, 0.0, -26.0), "radius": 9.0},
		],
		"enemy_spawns":
		[
			Vector3(-9.0, 0.08, 12.0),
			Vector3(9.0, 0.08, 12.0),
			Vector3(-6.0, 0.08, -4.0),
			Vector3(6.0, 0.08, -4.0),
			Vector3(-18.0, 0.08, -8.0),
			Vector3(18.0, 0.08, -8.0),
			Vector3(-5.0, 0.08, -26.0),
			Vector3(5.0, 0.08, -26.0),
		],
		"ally_spawns":
		[
			Vector3(-4.0, 0.08, 33.0),
			Vector3(4.0, 0.08, 33.0),
			Vector3(-12.0, 0.08, 28.0),
			Vector3(12.0, 0.08, 28.0),
		],
	}
