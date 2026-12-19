class_name CoverRegistry
extends Node3D

## Tracks tactical cover points across the combat zone, supports reservation
## so bots never stack on the same corner, and scores cover against a threat.

var _points: Array[Dictionary] = []


func register_cover(position: Vector3, cover_normal: Vector3, is_low: bool) -> void:
	var id: int = _points.size()
	(
		_points
		. append(
			{
				"id": id,
				"position": position,
				"normal": cover_normal.normalized(),
				"is_low": is_low,
				"owner": null,
			}
		)
	)
	var area: Area3D = Area3D.new()
	area.name = "Cover_%d" % id
	area.position = position
	area.collision_layer = Game.LAYER_COVER
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	var shape: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 0.75
	shape.shape = sphere
	area.add_child(shape)
	area.add_to_group(Game.GROUP_COVER)
	add_child(area)


func find_best_cover(
	agent_pos: Vector3, threat_pos: Vector3, bot: Node3D, max_range: float = 34.0
) -> int:
	var best_id: int = -1
	var best_score: float = -INF
	var threat_dir_xz: Vector3
	for entry in _points:
		var owner: Variant = entry["owner"]
		if owner != null and owner != bot and is_instance_valid(owner):
			continue
		var pos: Vector3 = entry["position"] as Vector3
		var dist_agent: float = agent_pos.distance_to(pos)
		if dist_agent > max_range:
			continue
		var dist_threat: float = pos.distance_to(threat_pos)
		if dist_threat < 6.0:
			continue
		threat_dir_xz = (threat_pos - pos)
		threat_dir_xz.y = 0.0
		if threat_dir_xz.length_squared() < 0.01:
			continue
		var normal: Vector3 = entry["normal"] as Vector3
		var protection: float = normal.dot(threat_dir_xz.normalized())
		if protection < 0.15:
			continue
		var ideal_dist_bonus: float = 1.0 - clampf(absf(dist_threat - 22.0) / 30.0, 0.0, 1.0)
		var score: float = protection * 3.0 + ideal_dist_bonus * 1.4 - dist_agent * 0.08
		if score > best_score:
			best_score = score
			best_id = int(entry["id"])
	return best_id


func claim_cover(cover_id: int, bot: Node3D) -> Vector3:
	release_for_bot(bot)
	if cover_id < 0 or cover_id >= _points.size():
		return Vector3.ZERO
	_points[cover_id]["owner"] = bot
	return _points[cover_id]["position"] as Vector3


func release_for_bot(bot: Node3D) -> void:
	for entry in _points:
		if entry["owner"] == bot:
			entry["owner"] = null


func point_position(cover_id: int) -> Vector3:
	if cover_id < 0 or cover_id >= _points.size():
		return Vector3.ZERO
	return _points[cover_id]["position"] as Vector3


func point_is_low(cover_id: int) -> bool:
	if cover_id < 0 or cover_id >= _points.size():
		return false
	return bool(_points[cover_id]["is_low"])


func count() -> int:
	return _points.size()


func clear_all() -> void:
	for child in get_children():
		child.queue_free()
	_points.clear()
