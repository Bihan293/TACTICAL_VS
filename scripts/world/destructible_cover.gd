class_name DestructibleCover
extends StaticBody3D

## Thin destructible wood or military crate backed by a real GLB model on
## Game.LAYER_WORLD_DESTRUCTIBLE. Degrades visually and breaks cleanly.

const MAX_HP: float = 80.0

var hp: float = MAX_HP
var broken: bool = false

var _shape: CollisionShape3D
var _visual: Node3D


func setup_glb(
	glb_path: String, col_size: Vector3, surface: StringName, cast_shadow: bool = false
) -> void:
	collision_layer = Game.LAYER_WORLD_DESTRUCTIBLE
	collision_mask = 0
	set_meta(&"surface", surface)
	set_meta(&"penetrable", true)
	set_meta(&"thickness", minf(col_size.x, col_size.z))

	_visual = AssetLibrary.instantiate_model(glb_path, Game.RENDER_WORLD, cast_shadow, 180.0, 85.0)
	add_child(_visual)

	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = col_size
	_shape = CollisionShape3D.new()
	_shape.shape = box_shape
	_shape.position = Vector3(0.0, col_size.y * 0.5, 0.0)
	add_child(_shape)


func apply_damage(amount: float) -> void:
	if broken:
		return
	hp -= amount
	if hp <= 0.0:
		_break_cover()


func reset_cover() -> void:
	hp = MAX_HP
	broken = false
	visible = true
	if _shape != null:
		_shape.set_deferred("disabled", false)


func _break_cover() -> void:
	broken = true
	visible = false
	if _shape != null:
		_shape.set_deferred("disabled", true)
	var impact_pos: Vector3 = global_position + Vector3(0.0, 0.35, 0.0)
	EventBus.bullet_impact.emit(impact_pos, Vector3.UP, Game.SURFACE_WOOD)
