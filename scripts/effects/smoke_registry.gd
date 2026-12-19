class_name SmokeRegistry
extends Node

## Tracks active tactical smoke volumes in pure math so bot LOS checks block
## vision through smoke grenades cleanly with zero extra physics bodies.

var _volumes: Array[Dictionary] = []


func _process(delta: float) -> void:
	var i: int = _volumes.size() - 1
	while i >= 0:
		var entry: Dictionary = _volumes[i]
		var life: float = float(entry["life"]) - delta
		if life <= 0.0:
			_volumes.remove_at(i)
		else:
			entry["life"] = life
			var age: float = float(entry["max_life"]) - life
			var fade_in: float = clampf(age / 1.4, 0.25, 1.0)
			var fade_out: float = clampf(life / 2.2, 0.0, 1.0)
			entry["active_radius"] = float(entry["radius"]) * minf(fade_in, fade_out)
		i -= 1


func register_smoke(center: Vector3, radius: float, duration: float) -> void:
	(
		_volumes
		. append(
			{
				"center": center,
				"radius": radius,
				"active_radius": radius * 0.35,
				"life": duration,
				"max_life": duration,
			}
		)
	)


func clear_all() -> void:
	_volumes.clear()


func active_count() -> int:
	return _volumes.size()


func segment_blocked(a: Vector3, b: Vector3) -> bool:
	if _volumes.is_empty():
		return false
	var ab: Vector3 = b - a
	var ab_len_sq: float = ab.length_squared()
	if ab_len_sq < 0.0001:
		return false
	for entry in _volumes:
		var r: float = float(entry["active_radius"])
		if r < 1.2:
			continue
		var c: Vector3 = entry["center"] as Vector3
		var t: float = clampf((c - a).dot(ab) / ab_len_sq, 0.0, 1.0)
		var closest: Vector3 = a + ab * t
		if closest.distance_squared_to(c) <= r * r:
			return true
	return false
