class_name GrenadeSystem
extends Node3D

## Prewarmed tactical frag and smoke grenades with ballistic throw arc,
## bounce physics, fuse timer, blast damage, suppression and screen shake.

const START_FRAG: int = 3
const START_SMOKE: int = 2
const FRAG_RADIUS: float = 9.0
const FRAG_DAMAGE: float = 140.0
const THROW_SPEED: float = 17.5
const GRAVITY: float = 15.0
const POOL_SIZE: int = 6

var frag_count: int = START_FRAG
var smoke_count: int = START_SMOKE

var _start_frag: int = START_FRAG
var _start_smoke: int = START_SMOKE
var _pool: ObjectPool
var _active: Array[Dictionary] = []
var _effects: EffectsPool
var _targets_provider: Callable
var _player_ref: Node3D
var _frag_mat: StandardMaterial3D
var _smoke_mat: StandardMaterial3D


func _ready() -> void:
	_frag_mat = StandardMaterial3D.new()
	_frag_mat.albedo_color = Color(0.24, 0.30, 0.18)
	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.albedo_color = Color(0.55, 0.58, 0.62)
	_pool = ObjectPool.new()
	_pool.name = "GrenadePool"
	add_child(_pool)
	_pool.setup(POOL_SIZE, _make_grenade_mesh)


func _physics_process(delta: float) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var i: int = _active.size() - 1
	while i >= 0:
		var entry: Dictionary = _active[i]
		var node: Node3D = entry["node"] as Node3D
		var vel: Vector3 = entry["vel"] as Vector3
		var fuse: float = float(entry["fuse"]) - delta
		var is_smoke: bool = bool(entry["smoke"])

		vel.y -= GRAVITY * delta
		var prev_pos: Vector3 = node.global_position
		var next_pos: Vector3 = prev_pos + vel * delta
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			prev_pos, next_pos, Game.MASK_WORLD_BLOCKERS
		)
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			var n: Vector3 = hit["normal"] as Vector3
			next_pos = (hit["position"] as Vector3) + n * 0.09
			vel = vel.bounce(n) * 0.42
		node.global_position = next_pos
		node.rotate_x(delta * 8.0)

		if fuse <= 0.0:
			_detonate(next_pos, is_smoke)
			_pool.release(node)
			_active.remove_at(i)
		else:
			entry["vel"] = vel
			entry["fuse"] = fuse
		i -= 1


func configure_counts(frags: int, smokes: int) -> void:
	_start_frag = maxi(0, frags)
	_start_smoke = maxi(0, smokes)


func setup(player: Node3D, effects: EffectsPool, targets_provider: Callable) -> void:
	_player_ref = player
	_effects = effects
	_targets_provider = targets_provider
	reset_grenades()


func reset_grenades() -> void:
	_active.clear()
	if _pool != null:
		_pool.release_all()
	frag_count = _start_frag
	smoke_count = _start_smoke
	EventBus.grenade_count_changed.emit(frag_count, smoke_count)


func throw_grenade(origin: Vector3, forward: Vector3, is_smoke: bool) -> bool:
	if is_smoke and smoke_count <= 0:
		return false
	if not is_smoke and frag_count <= 0:
		return false
	var body: MeshInstance3D = _pool.acquire() as MeshInstance3D
	if body == null:
		return false
	if is_smoke:
		smoke_count -= 1
		body.material_override = _smoke_mat
	else:
		frag_count -= 1
		body.material_override = _frag_mat
	EventBus.grenade_count_changed.emit(frag_count, smoke_count)

	body.global_position = origin + forward.normalized() * 0.65
	var vel: Vector3 = forward.normalized() * THROW_SPEED + Vector3(0.0, 3.6, 0.0)
	_active.append({"node": body, "vel": vel, "fuse": 2.05, "smoke": is_smoke})
	return true


func detonate_blast(pos: Vector3, radius: float, max_damage: float, source: Node3D) -> void:
	EventBus.explosion_occurred.emit(pos, radius)
	EventBus.noise_emitted.emit(pos, 110.0, source)
	var dist_player: float = 999.0
	if _player_ref != null and is_instance_valid(_player_ref):
		dist_player = _player_ref.global_position.distance_to(pos)
	var shake_strength: float = clampf(1.0 - dist_player / 30.0, 0.12, 1.0) * 1.45
	EventBus.camera_shake_requested.emit(shake_strength, 0.55)

	var raw_targets: Variant = _targets_provider.call()
	if not (raw_targets is Array):
		return
	for item in raw_targets:
		if not (item is Node3D) or not is_instance_valid(item):
			continue
		var target: Node3D = item as Node3D
		var d: float = target.global_position.distance_to(pos)
		if d > radius:
			continue
		var falloff: float = clampf(1.0 - d / radius, 0.0, 1.0)
		if target.has_method("apply_hitbox_damage_direct"):
			target.call("apply_hitbox_damage_direct", max_damage * falloff, pos, source)
		elif target.has_method("apply_bullet_damage"):
			target.call("apply_bullet_damage", max_damage * falloff * 0.55, pos, source)
		if target.has_method("apply_suppression"):
			target.call("apply_suppression", falloff)


func _detonate(pos: Vector3, is_smoke: bool) -> void:
	if is_smoke:
		if _effects != null:
			_effects.spawn_tactical_smoke(pos, 5.2, 14.0)
		EventBus.noise_emitted.emit(pos, 18.0, _player_ref)
		return
	detonate_blast(pos, FRAG_RADIUS, FRAG_DAMAGE, _player_ref)


func _make_grenade_mesh() -> Node3D:
	var body: MeshInstance3D = MeshInstance3D.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.08
	sphere.height = 0.16
	sphere.radial_segments = 8
	sphere.rings = 6
	body.mesh = sphere
	body.material_override = _frag_mat
	body.layers = Game.RENDER_EFFECTS
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return body
