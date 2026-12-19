class_name HitZone
extends Area3D

## Anatomical hitbox on Game.LAYER_HITBOX forwarding damage with zone
## multipliers (head 3.0x, torso 1.0x, limbs 0.6x) to its owning actor.

var owner_actor: Node3D
var multiplier: float = 1.0
var is_head: bool = false


func setup(actor: Node3D, zone_mult: float, head_zone: bool, shape: Shape3D) -> void:
	owner_actor = actor
	multiplier = zone_mult
	is_head = head_zone
	collision_layer = Game.LAYER_HITBOX
	collision_mask = 0
	monitoring = false
	monitorable = true
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	add_child(col)


func get_damage_multiplier() -> float:
	return multiplier


func is_head_zone() -> bool:
	return is_head


func apply_hitbox_damage(amount: float, hit_pos: Vector3, killer: Node3D) -> bool:
	if owner_actor == null or owner_actor == killer or not owner_actor.has_method("apply_damage"):
		return false
	return bool(owner_actor.call("apply_damage", amount, hit_pos, killer, is_head))
