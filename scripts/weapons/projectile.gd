class_name Projectile
extends Node3D

## Pooled physical ballistic projectile with gravity drop, segment raycasting,
## material penetration, grazing ricochets, tracer visuals and near-miss
## suppression crack detection.

const MAX_LIFETIME: float = 2.4
const BASE_GRAVITY: float = 9.8
const NEAR_MISS_RADIUS: float = 3.2

var _velocity: Vector3 = Vector3.ZERO
var _damage: float = 30.0
var _penetration: float = 1.0
var _suppression: float = 0.22
var _gravity_scale: float = 0.6
var _life: float = 0.0
var _bounces: int = 0
var _shooter: Node3D = null
var _owner_pool: ObjectPool = null
var _audio: AudioDirector = null
var _targets: Array[Node3D] = []
var _near_missed: Array[Node3D] = []
var _ray_query: PhysicsRayQueryParameters3D
var _exclude_rids: Array[RID] = []
var _tracer: MeshInstance3D
var _tracer_glow: MeshInstance3D
var _visual_offset: Vector3 = Vector3.ZERO
var _age: float = 0.0


func _ready() -> void:
	_ray_query = PhysicsRayQueryParameters3D.create(
		Vector3.ZERO, Vector3.ZERO, Game.MASK_BULLET | Game.LAYER_PLAYER | Game.LAYER_ENEMY
	)
	_ray_query.collide_with_areas = true
	_ray_query.collide_with_bodies = true
	_ray_query.exclude = _exclude_rids
	_tracer = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.018, 0.018, 2.3)
	_tracer.mesh = box
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.96, 0.80, 0.98)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tracer.material_override = mat
	_tracer.layers = Game.RENDER_EFFECTS
	_tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tracer)

	_tracer_glow = MeshInstance3D.new()
	var gbox: BoxMesh = BoxMesh.new()
	gbox.size = Vector3(0.056, 0.056, 2.8)
	_tracer_glow.mesh = gbox
	var gmat: StandardMaterial3D = StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.albedo_color = Color(1.0, 0.68, 0.24, 0.42)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tracer_glow.material_override = gmat
	_tracer_glow.layers = Game.RENDER_EFFECTS
	_tracer_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tracer.add_child(_tracer_glow)


func _physics_process(delta: float) -> void:
	_life -= delta
	_age += delta
	if _life <= 0.0:
		_finish()
		return

	var prev_pos: Vector3 = global_position
	_velocity.y -= BASE_GRAVITY * _gravity_scale * delta
	var next_pos: Vector3 = prev_pos + _velocity * delta
	_check_near_misses(prev_pos, next_pos)

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	_ray_query.from = prev_pos
	_ray_query.to = next_pos
	_exclude_rids.clear()
	if _shooter != null and is_instance_valid(_shooter):
		_exclude_rids.append(_shooter.get_rid())
	_ray_query.exclude = _exclude_rids

	var hit: Dictionary = space.intersect_ray(_ray_query)
	if hit.is_empty():
		global_position = next_pos
		var blend: float = clampf(1.0 - _age / 0.08, 0.0, 1.0)
		_tracer.position = _visual_offset * blend
		if _velocity.length_squared() > 0.1:
			look_at(next_pos + _velocity, Vector3.UP)
		return

	_handle_hit(hit)


func setup_pool(pool: ObjectPool, audio: AudioDirector) -> void:
	_owner_pool = pool
	_audio = audio


func launch(
	origin: Vector3,
	direction: Vector3,
	data: WeaponData,
	show_tracer: bool,
	shooter: Node3D,
	potential_targets: Array[Node3D],
	visual_origin: Vector3 = Vector3.ZERO
) -> void:
	global_position = origin
	_velocity = direction.normalized() * data.muzzle_velocity
	_damage = data.damage
	_penetration = data.penetration
	_suppression = data.suppression_power
	_gravity_scale = data.gravity_scale
	_life = MAX_LIFETIME
	_age = 0.0
	_bounces = 0
	_shooter = shooter
	_targets.assign(potential_targets)
	_near_missed.clear()
	_tracer.visible = show_tracer
	if _velocity.length_squared() > 0.1:
		look_at(origin + _velocity, Vector3.UP)
	if visual_origin != Vector3.ZERO:
		_visual_offset = global_transform.basis.inverse() * (visual_origin - origin)
		_tracer.position = _visual_offset
	else:
		_visual_offset = Vector3.ZERO
		_tracer.position = Vector3.ZERO


func _handle_hit(hit: Dictionary) -> void:
	var collider: Object = hit["collider"]
	var hit_pos: Vector3 = hit["position"] as Vector3
	var hit_normal: Vector3 = hit["normal"] as Vector3

	if collider != null and collider.has_method("apply_hitbox_damage"):
		if collider is HitZone and (collider as HitZone).owner_actor == _shooter:
			global_position = hit_pos + _velocity.normalized() * 0.45
			return
		var mult: float = float(collider.call("get_damage_multiplier"))
		var is_head: bool = bool(collider.call("is_head_zone"))
		var killed: bool = bool(
			collider.call("apply_hitbox_damage", _damage * mult, hit_pos, _shooter)
		)
		EventBus.bullet_impact.emit(hit_pos, hit_normal, Game.SURFACE_FLESH)
		if _shooter != null and _shooter.is_in_group(Game.GROUP_PLAYER):
			EventBus.hit_confirmed.emit(killed, is_head)
		_finish()
		return

	if collider is Node and (collider as Node).has_method("apply_bullet_damage"):
		(collider as Node).call("apply_bullet_damage", _damage, global_position, _shooter)
		EventBus.bullet_impact.emit(hit_pos, hit_normal, Game.SURFACE_FLESH)
		_finish()
		return

	var surface: StringName = Game.SURFACE_CONCRETE
	if collider is Node and (collider as Node).has_meta(&"surface"):
		surface = (collider as Node).get_meta(&"surface") as StringName
	EventBus.bullet_impact.emit(hit_pos, hit_normal, surface)

	if collider is DestructibleCover:
		(collider as DestructibleCover).apply_damage(_damage)
		if _penetration > 0.65:
			_penetration -= 0.55
			_damage *= 0.65
			global_position = hit_pos + _velocity.normalized() * 0.65
			return

	var incidence: float = absf(_velocity.normalized().dot(hit_normal))
	if _bounces == 0 and incidence < 0.24 and surface == Game.SURFACE_METAL:
		_bounces = 1
		_velocity = _velocity.bounce(hit_normal) * 0.55
		_damage *= 0.55
		global_position = hit_pos + hit_normal * 0.08
		if _audio != null:
			_audio.play_ricochet_at(hit_pos)
		return

	_finish()


func _check_near_misses(a: Vector3, b: Vector3) -> void:
	var seg: Vector3 = b - a
	var seg_len_sq: float = seg.length_squared()
	if seg_len_sq < 0.001:
		return
	for target in _targets:
		if not is_instance_valid(target) or target == _shooter:
			continue
		if _near_missed.has(target):
			continue
		var center: Vector3 = target.global_position + Vector3(0.0, 1.1, 0.0)
		var t: float = clampf((center - a).dot(seg) / seg_len_sq, 0.0, 1.0)
		var closest: Vector3 = a + seg * t
		var dist: float = closest.distance_to(center)
		if dist < NEAR_MISS_RADIUS:
			_near_missed.append(target)
			var intensity: float = clampf(1.0 - dist / NEAR_MISS_RADIUS, 0.15, 1.0)
			if target.has_method("apply_suppression"):
				target.call("apply_suppression", _suppression * intensity)
			elif target.is_in_group(Game.GROUP_PLAYER):
				var p: PlayerController = target as PlayerController
				if p != null:
					p.health.add_suppression(_suppression * intensity)
			EventBus.projectile_passed_near.emit(target, intensity, closest)


func _finish() -> void:
	if _owner_pool != null:
		_owner_pool.release(self)
