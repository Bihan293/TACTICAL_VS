class_name BotAgent
extends CharacterBody3D

## Articulated tactical soldier (enemy or friendly ally) driven by a 5 Hz
## decision tick (Game.AI_TICK_INTERVAL). Uses CoverRegistry reservations,
## multi-ray obstacle avoidance steering, crouch behind low cover, tracer
## bursts, suppression reactions and anatomical head/torso hitboxes.

enum State {
	PATROL,
	ENGAGE,
	SEEK_COVER,
	SUPPRESS,
	FLANK,
	RELOAD,
	DEAD,
}

enum Role {
	RIFLEMAN,
	AUTORIFLE,
	FLANKER,
}

enum Team {
	ENEMY,
	ALLY,
}

const MAX_HP: float = 100.0
const MOVE_SPEED: float = 3.6
const GRAVITY: float = 14.5
const MAG_SIZE: int = 24
const RELOAD_SEC: float = 2.4

var state: State = State.PATROL
var role: Role = Role.RIFLEMAN
var team: Team = Team.ENEMY
var hp: float = MAX_HP
var suppression: float = 0.0
var is_dead: bool = false
var last_known_target: Vector3 = Vector3.ZERO
var has_target_sight: bool = false

var _home_pos: Vector3 = Vector3.ZERO
var _move_goal: Vector3 = Vector3.ZERO
var _steer_dir: Vector3 = Vector3.ZERO
var _cover_id: int = -1
var _cover_registry: CoverRegistry
var _target_node: Node3D
var _target_provider: Callable
var _projectile_pool: ObjectPool
var _damage_scale: float = 1.0
var _spread_scale: float = 1.0
var _cast_shadow: bool = true
var _bot_weapon_data: WeaponData
var _ammo: int = MAG_SIZE
var _reload_timer: float = 0.0
var _burst_left: int = 0
var _fire_timer: float = 0.0
var _tick_timer: float = 0.0
var _visual: SoldierVisual
var _col_shape: CollisionShape3D
var _hitboxes: Array[HitZone] = []


func _ready() -> void:
	_bot_weapon_data = _make_bot_weapon()
	_build_body()
	_visual = SoldierVisual.new()
	_visual.name = "SoldierVisual"
	add_child(_visual)
	_tick_timer = randf_range(0.0, Game.AI_TICK_INTERVAL)


func _physics_process(delta: float) -> void:
	if is_dead:
		_visual.update_pose(delta, 0.0, false)
		return
	suppression = maxf(0.0, suppression - delta * 0.24)
	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = Game.AI_TICK_INTERVAL
		_ai_tick()

	_update_reload_and_fire(delta)
	_move_toward_goal(delta)
	var h_speed: float = Vector2(velocity.x, velocity.z).length()
	var want_crouch: bool = (
		(suppression > 0.45)
		or (
			_cover_id >= 0
			and _cover_registry != null
			and _cover_registry.point_is_low(_cover_id)
			and _burst_left <= 0
		)
	)
	_visual.update_pose(delta, h_speed, want_crouch)


func configure_difficulty(dmg_scale: float, spread_scale: float, cast_shadow: bool) -> void:
	_damage_scale = dmg_scale
	_spread_scale = spread_scale
	_cast_shadow = cast_shadow


func setup(
	spawn_pos: Vector3,
	bot_role: Role,
	bot_team: Team,
	cover_registry: CoverRegistry,
	projectile_pool: ObjectPool,
	target_provider: Callable
) -> void:
	_home_pos = spawn_pos
	_move_goal = spawn_pos
	role = bot_role
	team = bot_team
	_cover_registry = cover_registry
	_projectile_pool = projectile_pool
	_target_provider = target_provider
	add_to_group(Game.GROUP_ENEMY if team == Team.ENEMY else Game.GROUP_ALLY)
	collision_layer = Game.LAYER_ENEMY if team == Team.ENEMY else Game.LAYER_PLAYER
	collision_mask = Game.MASK_ENEMY_BODY
	_bot_weapon_data = _make_bot_weapon()
	_visual.build(team == Team.ENEMY, role == Role.AUTORIFLE, _cast_shadow)
	global_position = spawn_pos
	reset_bot()


func reset_bot() -> void:
	is_dead = false
	hp = MAX_HP
	suppression = 0.0
	state = State.PATROL
	has_target_sight = false
	_target_node = null
	_ammo = MAG_SIZE
	_reload_timer = 0.0
	_burst_left = 0
	_fire_timer = 0.0
	_move_goal = _home_pos
	_steer_dir = Vector3.ZERO
	global_position = _home_pos
	velocity = Vector3.ZERO
	if _cover_registry != null:
		_cover_registry.release_for_bot(self)
	_cover_id = -1
	if _col_shape != null:
		_col_shape.set_deferred("disabled", false)
	if _visual != null:
		_visual.set_dead(false)
	for hz in _hitboxes:
		hz.set_deferred("monitorable", team == Team.ENEMY)


func apply_damage(
	amount: float, hit_pos: Vector3, killer: Node3D, is_headshot: bool = false
) -> bool:
	if is_dead:
		return false
	hp -= amount
	apply_suppression(0.40)
	if _visual != null:
		_visual.trigger_stagger()
	if killer != null and is_instance_valid(killer):
		last_known_target = killer.global_position
		if state == State.PATROL:
			state = State.SEEK_COVER
	EventBus.actor_damaged.emit(self, amount, killer)
	if hp <= 0.0:
		_die(killer, hit_pos, is_headshot)
		return true
	return false


func apply_hitbox_damage_direct(amount: float, origin: Vector3, killer: Node3D) -> void:
	if team == Team.ALLY and killer != null and killer.is_in_group(Game.GROUP_PLAYER):
		return
	apply_damage(amount, origin, killer, false)


func apply_bullet_damage(amount: float, origin: Vector3, killer: Node3D) -> void:
	if team == Team.ALLY and killer != null and killer.is_in_group(Game.GROUP_PLAYER):
		return
	if team == Team.ENEMY and killer != null and killer.is_in_group(Game.GROUP_ENEMY):
		return
	apply_damage(amount, origin, killer, false)


func apply_suppression(amount: float) -> void:
	if is_dead:
		return
	suppression = clampf(suppression + amount, 0.0, 1.0)
	EventBus.suppression_changed.emit(self, suppression)
	if suppression > 0.55 and state != State.SEEK_COVER and state != State.RELOAD:
		state = State.SEEK_COVER
		_pick_cover()


func notify_alert(threat_pos: Vector3) -> void:
	if is_dead:
		return
	last_known_target = threat_pos
	if state == State.PATROL:
		state = State.FLANK if role == Role.FLANKER else State.SEEK_COVER
		_pick_cover()


func get_sound_key() -> StringName:
	return &"shot_ak" if role == Role.AUTORIFLE else &"shot_rifle"


func _ai_tick() -> void:
	_target_node = _select_nearest_target()
	if _target_node == null:
		has_target_sight = false
		_steer_dir = Vector3.ZERO
		return

	var dist: float = global_position.distance_to(_target_node.global_position)
	has_target_sight = dist < 70.0 and _check_los_to(_target_node)
	if has_target_sight:
		last_known_target = _target_node.global_position
	elif team == Team.ALLY and dist > 18.0:
		_move_goal = _target_node.global_position.lerp(global_position, 0.45)

	if _ammo <= 0 and state != State.RELOAD:
		state = State.RELOAD
		_reload_timer = RELOAD_SEC
		_pick_cover()
		return

	_update_fsm(dist)
	_steer_dir = _compute_avoidance_dir()


func _update_fsm(dist: float) -> void:
	match state:
		State.PATROL:
			if has_target_sight:
				state = State.ENGAGE
				_pick_cover()
		State.SEEK_COVER:
			if _cover_id >= 0 and global_position.distance_to(_move_goal) < 1.3:
				state = State.SUPPRESS if role == Role.AUTORIFLE else State.ENGAGE
		State.ENGAGE, State.SUPPRESS:
			if has_target_sight and _burst_left <= 0 and suppression < 0.72:
				_burst_left = 5 if role == Role.AUTORIFLE else 3
			elif not has_target_sight and role == Role.FLANKER:
				state = State.FLANK
				_pick_cover()
		State.FLANK:
			if has_target_sight and dist < 24.0:
				state = State.ENGAGE
				_burst_left = 3


func _select_nearest_target() -> Node3D:
	if not _target_provider.is_valid():
		return null
	var raw: Variant = _target_provider.call(team)
	if not (raw is Array):
		return null
	var best: Node3D = null
	var best_d: float = INF
	for item in raw:
		if not (item is Node3D) or not is_instance_valid(item):
			continue
		var candidate: Node3D = item as Node3D
		if candidate is PlayerController and (candidate as PlayerController).health.is_dead:
			continue
		if candidate is BotAgent and (candidate as BotAgent).is_dead:
			continue
		var d: float = global_position.distance_squared_to(candidate.global_position)
		if d < best_d:
			best_d = d
			best = candidate
	return best


func _check_los_to(target: Node3D) -> bool:
	var eye_from: Vector3 = global_position + Vector3(0.0, 1.48, 0.0)
	var eye_to: Vector3 = target.global_position + Vector3(0.0, 1.25, 0.0)
	if target.has_method("get_eye_position"):
		eye_to = target.call("get_eye_position") as Vector3
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		eye_from, eye_to, Game.MASK_WORLD_BLOCKERS
	)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _compute_avoidance_dir() -> Vector3:
	var to_goal: Vector3 = _move_goal - global_position
	to_goal.y = 0.0
	if to_goal.length() < 0.65:
		return Vector3.ZERO
	var desired: Vector3 = to_goal.normalized()
	var origin: Vector3 = global_position + Vector3(0.0, 0.9, 0.0)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q_fwd: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin, origin + desired * 2.4, Game.MASK_WORLD_BLOCKERS
	)
	if space.intersect_ray(q_fwd).is_empty():
		return desired
	var left_dir: Vector3 = desired.rotated(Vector3.UP, 0.72)
	var right_dir: Vector3 = desired.rotated(Vector3.UP, -0.72)
	var q_l: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin, origin + left_dir * 2.6, Game.MASK_WORLD_BLOCKERS
	)
	if space.intersect_ray(q_l).is_empty():
		return left_dir
	return right_dir


func _pick_cover() -> void:
	if _cover_registry == null:
		return
	var threat: Vector3 = last_known_target
	if threat == Vector3.ZERO and _target_node != null:
		threat = _target_node.global_position
	var best: int = _cover_registry.find_best_cover(global_position, threat, self)
	if best >= 0:
		_cover_id = best
		_move_goal = _cover_registry.claim_cover(best, self)
	elif role == Role.FLANKER and threat != Vector3.ZERO:
		var side: Vector3 = (global_position - threat).cross(Vector3.UP).normalized()
		_move_goal = threat + side * 14.0


func _update_reload_and_fire(delta: float) -> void:
	if state == State.RELOAD:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_ammo = MAG_SIZE
			state = State.ENGAGE
		return
	_fire_timer = maxf(0.0, _fire_timer - delta)
	if _burst_left <= 0 or _fire_timer > 0.0 or not has_target_sight or _target_node == null:
		return
	_burst_left -= 1
	_ammo -= 1
	_fire_timer = 0.14 if role == Role.AUTORIFLE else 0.19
	_fire_at_target()


func _fire_at_target() -> void:
	if _projectile_pool == null or _target_node == null or not is_instance_valid(_target_node):
		return
	var muzzle: Vector3 = _visual.muzzle_point.global_position
	var target_pt: Vector3 = _target_node.global_position + Vector3(0.0, 1.15, 0.0)
	var base_dir: Vector3 = (target_pt - muzzle).normalized()
	var spread: float = (0.062 + suppression * 0.080) * _spread_scale
	if _target_node is PlayerController and (_target_node as PlayerController).stance == 2:
		spread += 0.025
	var dir: Vector3 = (
		(
			base_dir
			+ Vector3(
				randf_range(-spread, spread),
				randf_range(-spread, spread),
				randf_range(-spread, spread)
			)
		)
		. normalized()
	)
	var proj: Projectile = _projectile_pool.acquire() as Projectile
	if proj == null:
		return
	var targets: Array[Node3D] = [_target_node]
	proj.launch(muzzle + dir * 0.45, dir, _bot_weapon_data, true, self, targets)
	_visual.trigger_flash()
	EventBus.weapon_fired.emit(self, muzzle, dir)


func _move_toward_goal(delta: float) -> void:
	if _steer_dir.length_squared() > 0.05 and state != State.RELOAD:
		velocity.x = lerpf(velocity.x, _steer_dir.x * MOVE_SPEED, clampf(delta * 7.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, _steer_dir.z * MOVE_SPEED, clampf(delta * 7.0, 0.0, 1.0))
	else:
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()

	var look_pt: Vector3 = last_known_target if has_target_sight else _move_goal
	look_pt.y = global_position.y
	if global_position.distance_squared_to(look_pt) > 0.25:
		var desired_dir: Vector3 = (look_pt - global_position).normalized()
		var target_yaw: float = atan2(-desired_dir.x, -desired_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 8.0, 0.0, 1.0))


func _die(killer: Node3D, _hit_pos: Vector3, _is_headshot: bool) -> void:
	is_dead = true
	state = State.DEAD
	if _cover_registry != null:
		_cover_registry.release_for_bot(self)
	if _col_shape != null:
		_col_shape.set_deferred("disabled", true)
	for hz in _hitboxes:
		hz.set_deferred("monitorable", false)
	if _visual != null:
		_visual.set_dead(true)
	EventBus.actor_died.emit(self, killer)


func _build_body() -> void:
	_col_shape = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.78
	_col_shape.shape = cap
	_col_shape.position = Vector3(0.0, 0.89, 0.0)
	add_child(_col_shape)

	var head_zone: HitZone = HitZone.new()
	head_zone.position = Vector3(0.0, 1.56, 0.0)
	var hs: SphereShape3D = SphereShape3D.new()
	hs.radius = 0.22
	head_zone.setup(self, 3.0, true, hs)
	add_child(head_zone)
	_hitboxes.append(head_zone)

	var torso_zone: HitZone = HitZone.new()
	torso_zone.position = Vector3(0.0, 1.02, 0.0)
	var ts: BoxShape3D = BoxShape3D.new()
	ts.size = Vector3(0.54, 0.84, 0.34)
	torso_zone.setup(self, 1.0, false, ts)
	add_child(torso_zone)
	_hitboxes.append(torso_zone)


func _make_bot_weapon() -> WeaponData:
	var w: WeaponData = WeaponData.new()
	if team == Team.ALLY:
		w.damage = 16.0
	else:
		w.damage = (12.0 if role == Role.AUTORIFLE else 10.0) * _damage_scale
	w.muzzle_velocity = 145.0
	w.gravity_scale = 0.45
	w.penetration = 0.65
	w.suppression_power = 0.20
	return w
