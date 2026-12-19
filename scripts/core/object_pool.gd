class_name ObjectPool
extends Node3D

## Generic zero-allocation pool for combat objects (projectiles, effects,
## decals, shell casings). Objects are prewarmed once during level load and
## recycled via hide() + set_physics_process(false).

var _factory: Callable
var _available: Array[Node3D] = []
var _all_items: Array[Node3D] = []
var _capacity: int = 0
var _round_robin_index: int = 0


func setup(capacity: int, factory: Callable) -> void:
	_capacity = maxi(1, capacity)
	_factory = factory
	_available.clear()
	_all_items.clear()
	_round_robin_index = 0
	for _i in range(_capacity):
		var item: Node3D = _factory.call() as Node3D
		if item == null:
			push_error("[ObjectPool] factory returned null")
			continue
		item.add_to_group(Game.GROUP_POOLED)
		add_child(item)
		_deactivate(item)
		_all_items.append(item)
		_available.append(item)


func acquire(steal_oldest: bool = true) -> Node3D:
	var item: Node3D = null
	if not _available.is_empty():
		item = _available.pop_back()
	elif steal_oldest and not _all_items.is_empty():
		item = _all_items[_round_robin_index]
		_round_robin_index = (_round_robin_index + 1) % _all_items.size()
	if item != null:
		item.visible = true
		item.set_physics_process(true)
		item.set_process(true)
	return item


func release(item: Node3D) -> void:
	if item == null:
		return
	_deactivate(item)
	if not _available.has(item):
		_available.append(item)


func release_all() -> void:
	_available.clear()
	for item in _all_items:
		_deactivate(item)
		_available.append(item)


func active_count() -> int:
	return _all_items.size() - _available.size()


func capacity() -> int:
	return _capacity


func _deactivate(item: Node3D) -> void:
	item.visible = false
	item.set_physics_process(false)
	item.set_process(false)
	if item is Area3D:
		(item as Area3D).set_deferred("monitoring", false)
		(item as Area3D).set_deferred("monitorable", false)
