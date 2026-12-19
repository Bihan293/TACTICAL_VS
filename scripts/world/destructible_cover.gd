class_name DestructibleCover
extends StaticBody3D

## Thin penetrable wooden crates and light barricades on LAYER_WORLD_DESTRUCTIBLE.
## Reacts to bullet hits and explosions, degrades visually, and shatters cleanly.

const MAX_HP: float = 75.0

var hp: float = MAX_HP
var broken: bool = false

var _mesh: MeshInstance3D
var _shape: CollisionShape3D
var _base_material: StandardMaterial3D


func setup(box_size: Vector3, mat: StandardMaterial3D, surface: StringName) -> void:
	collision_layer = Game.LAYER_WORLD_DESTRUCTIBLE
	collision_mask = 0
	set_meta(&"surface", surface)
	set_meta(&"penetrable", true)
	set_meta(&"thickness", minf(box_size.x, box_size.z))
	_base_material = mat.duplicate() as StandardMaterial3D

	var box_mesh: BoxMesh = BoxMesh.new()
	box_mesh.size = box_size
	_mesh = MeshInstance3D.new()
	_mesh.mesh = box_mesh
	_mesh.material_override = _base_material
	_mesh.layers = Game.RENDER_WORLD
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_mesh)

	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = box_size
	_shape = CollisionShape3D.new()
	_shape.shape = box_shape
	add_child(_shape)


func apply_damage(amount: float) -> void:
	if broken:
		return
	hp -= amount
	var ratio: float = clampf(hp / MAX_HP, 0.0, 1.0)
	if _base_material != null:
		_base_material.albedo_color = Color(0.46, 0.33, 0.21).lerp(
			Color(0.24, 0.16, 0.10), 1.0 - ratio
		)
	if hp <= 0.0:
		_break_cover()


func reset_cover() -> void:
	hp = MAX_HP
	broken = false
	visible = true
	if _shape != null:
		_shape.set_deferred("disabled", false)
	if _base_material != null:
		_base_material.albedo_color = Color(0.46, 0.33, 0.21)


func _break_cover() -> void:
	broken = true
	visible = false
	if _shape != null:
		_shape.set_deferred("disabled", true)
	EventBus.bullet_impact.emit(global_position, Vector3.UP, Game.SURFACE_WOOD)
