class_name SpawnSystem
extends RefCounted

## Fair dynamic spawn selector. Allows spawning ONLY on a team's own main HQ
## or capture sectors owned by that team and not contested. Picks safe cover
## positions validated against enemy distance and direct line-of-sight rays.

const LOS_CHECK_MAX_DIST: float = 65.0
const EYE_OFFSET: Vector3 = Vector3(0.0, 1.45, 0.0)

var _round_robin: int = 0


func is_node_spawnable(node_id: String, team: int, sector_states: Dictionary) -> bool:
	if team == Game.SectorOwner.BLUE and node_id == "blue_hq":
		return true
	if team == Game.SectorOwner.RED and node_id == "red_hq":
		return true
	if not sector_states.has(node_id):
		return false
	var st: Dictionary = sector_states[node_id] as Dictionary
	var owner: int = int(st.get("owner", Game.SectorOwner.NEUTRAL))
	var contested: bool = bool(st.get("contested", false))
	return owner == team and not contested


func get_spawn_nodes_for_team(
	team: int, map_def: Dictionary, sector_states: Dictionary
) -> Array[String]:
	var result: Array[String] = []
	var hq_id: String = "blue_hq" if team == Game.SectorOwner.BLUE else "red_hq"
	result.append(hq_id)
	var sectors: Array = map_def.get("sectors", []) as Array
	for item in sectors:
		var s: Dictionary = item as Dictionary
		var sid: String = str(s["id"])
		if is_node_spawnable(sid, team, sector_states):
			result.append(sid)
	return result


func pick_safe_spawn(
	node_id: String,
	team: int,
	map_def: Dictionary,
	sector_states: Dictionary,
	space_state: PhysicsDirectSpaceState3D,
	enemies: Array[Node3D],
	min_enemy_dist: float
) -> Dictionary:
	var hq_id: String = "blue_hq" if team == Game.SectorOwner.BLUE else "red_hq"
	var chosen_node: String = node_id
	if not is_node_spawnable(chosen_node, team, sector_states):
		chosen_node = hq_id

	var pools: Dictionary = map_def.get("spawn_pools", {}) as Dictionary
	var candidates: Array = pools.get(chosen_node, []) as Array
	if candidates.is_empty():
		candidates = pools.get(hq_id, []) as Array
	if candidates.is_empty():
		return {"pos": Vector3(0.0, 0.08, 72.0), "yaw": 0.0, "safe": false, "node_id": hq_id}

	var count: int = candidates.size()
	var start_idx: int = _round_robin % count
	_round_robin += 1

	var best_pos: Vector3 = (candidates[start_idx] as Dictionary)["pos"] as Vector3
	var best_yaw: float = float((candidates[start_idx] as Dictionary)["yaw"])
	var best_score: float = -100000.0
	var found_safe: bool = false

	for offset in range(count):
		var idx: int = (start_idx + offset) % count
		var entry: Dictionary = candidates[idx] as Dictionary
		var pos: Vector3 = entry["pos"] as Vector3
		var yaw: float = float(entry["yaw"])
		var eval: Dictionary = _evaluate_spot(pos, space_state, enemies, min_enemy_dist)
		var is_safe: bool = bool(eval["safe"])
		var score: float = float(eval["score"])
		if is_safe and not found_safe:
			found_safe = true
			best_score = score
			best_pos = pos
			best_yaw = yaw
		elif is_safe == found_safe and score > best_score:
			best_score = score
			best_pos = pos
			best_yaw = yaw

	return {
		"pos": best_pos,
		"yaw": best_yaw,
		"safe": found_safe,
		"node_id": chosen_node,
	}


func _evaluate_spot(
	pos: Vector3,
	space_state: PhysicsDirectSpaceState3D,
	enemies: Array[Node3D],
	min_enemy_dist: float
) -> Dictionary:
	var nearest_dist: float = 999.0
	var los_hits: int = 0
	var eye_origin: Vector3 = pos + EYE_OFFSET
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var enemy_pos: Vector3 = enemy.global_position
		var dist: float = pos.distance_to(enemy_pos)
		if dist < nearest_dist:
			nearest_dist = dist
		if dist <= LOS_CHECK_MAX_DIST and space_state != null:
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				eye_origin, enemy_pos + EYE_OFFSET, Game.MASK_WORLD_BLOCKERS
			)
			var hit: Dictionary = space_state.intersect_ray(query)
			if hit.is_empty():
				los_hits += 1
	var is_safe: bool = nearest_dist >= min_enemy_dist and los_hits == 0
	var score: float = minf(nearest_dist, 90.0) - float(los_hits) * 45.0
	if nearest_dist < min_enemy_dist:
		score -= (min_enemy_dist - nearest_dist) * 3.0
	return {"safe": is_safe, "score": score}
