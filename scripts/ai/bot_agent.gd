class_name BotAgent
extends CharacterBody3D

## Player-like tactical soldier AI tuned for 32v32 Arma-style battles on mobile:
## - Grounded movement speeds (stops/plants to fire, slow crouch, zero prone skating)
## - Dual-ray LOS (130m), 16-target scan, no suppression mute deadlock, burst rhythm
## - Persistent wall-follow detour memory + smart low-obstacle vaulting
## - Dynamic HitZone sync matching stand/crouch/prone + distance-tiered AI LOD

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
const WALK_SPEED: float = 2.85
const SPRINT_SPEED: float = 4.45
const CROUCH_SPEED: float = 1.75
const AIM_STRAFE_SPEED: float = 0.95
const SIGHT_RANGE: float = 130.0
const GRAVITY: float = 14.5
const MAG_SIZE: int = 24
const RELOAD_SEC: float = 2.35
const ASSIST_WINDOW_SEC: float = 10.0

var state: State = State.PATROL
var role: Role = Role.RIFLEMAN
var team: Team = Team.ENEMY
var display_name: String = "Bot"
var role_label: String = "RIF"
var hp: float = MAX_HP
var suppression: float = 0.0
var is_dead: bool = false
var dead_time: float = 0.0
var kills: int = 0
var deaths: int = 0
var assists: int = 0
var score: int = 0
var captures: int = 0
var last_known_target: Vector3 = Vector3.ZERO
var has_target_sight: bool = false
var is_crouching_now: bool = false
var is_prone_now: bool = false
var last_killed_by_headshot: bool = false
var unstuck_count: int = 0

var _home_pos: Vector3 = Vector3.ZERO
var _home_yaw: float = 0.0
var _move_goal: Vector3 = Vector3.ZERO
var _objective_goal: Vector3 = Vector3.ZERO
var _temp_waypoint: Vector3 = Vector3.ZERO
var _temp_waypoint_timer: float = 0.0
var _has_objective: bool = false
var _steer_dir: Vector3 = Vector3.ZERO
var _cover_id: int = -1
var _cover_registry: CoverRegistry
var _smoke_registry: SmokeRegistry
var _target_node: Node3D
var _last_attacker: Node3D
var _last_attacker_time: float = -99.0
var _target_provider: Callable
var _separation_provider: Callable
var _projectile_pool: ObjectPool
var _damage_scale: float = 1.0
var _spread_scale: float = 1.0
var _cast_shadow: bool = true
var _bot_weapon_data: WeaponData
var _ammo: int = MAG_SIZE
var _reload_timer: float = 0.0
var _burst_left: int = 0
var _burst_pause_timer: float = 0.0
var _reaction_timer: float = 0.0
var _fire_timer: float = 0.0
var _tick_timer: float = 0.0
var _ai_interval: float = Game.AI_TICK_INTERVAL
var _lod_tier: int = 0
var _life_clock: float = 0.0
var _suppress_memory: float = 0.0
var _detour_side: float = 1.0
var _detour_timer: float = 0.0
var _stuck_check_timer: float = 0.0
var _stuck_streak: int = 0
var _stuck_anchor: Vector3 = Vector3.ZERO
var _unstuck_timer: float = 0.0
var _unstuck_dir: Vector3 = Vector3.ZERO
var _evade_timer: float = 0.0
var _evade_dir: Vector3 = Vector3.ZERO
var _stance_lock_timer: float = 0.0
var _peek_timer: float = 0.0
var _peek_up: bool = true
var _step_accum: float = 0.0
var _aim_pitch: float = 0.0
var _recent_damagers: Dictionary = {}
var _visual: SoldierVisual
var _col_shape: CollisionShape3D
var _head_zone: HitZone
var _torso_zone: HitZone
var _hitboxes: Array[HitZone] = []


func _ready() -> void:
	_bot_weapon_data = _make_bot_weapon()
	_build_body()
	_visual = SoldierVisual.new()
	_visual.name = "SoldierVisual"
	add_child(_visual)
	_tick_timer = randf_range(0.0, Game.AI_TICK_INTERVAL)


func _physics_process(delta: float) -> void:
	_life_clock += delta
	if is_dead:
		dead_time += delta
		_visual.update_pose(delta, 0.0, false, false, 0.0)
		return
	suppression = maxf(0.0, suppression - delta * 0.22)
	_stance_lock_timer = maxf(0.0, _stance_lock_timer - delta)
	_detour_timer = maxf(0.0, _detour_timer - delta)
	_temp_waypoint_timer = maxf(0.0, _temp_waypoint_timer - delta)
	_peek_timer -= delta
	if _peek_timer <= 0.0:
		_peek_up = not _peek_up
		_peek_timer = randf_range(1.2, 2.2) if _peek_up else randf_range(0.85, 1.45)

	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = _ai_interval
		_ai_tick()

	_update_reload_and_fire(delta)
	_update_stance(delta)
	_move_toward_goal(delta)
	var h_speed: float = Vector2(velocity.x, velocity.z).length()
	if _lod_tier == 0 and is_on_floor() and h_speed > 0.7 and not is_prone_now:
		_step_accum += h_speed * delta
		if _step_accum >= 1.55:
			_step_accum = 0.0
			var intensity: float = clampf(h_speed / SPRINT_SPEED, 0.22, 0.80)
			EventBus.footstep_emitted.emit(global_position, Game.SURFACE_SAND, false, intensity)
	else:
		_step_accum = 0.0
	_visual.update_pose(delta, h_speed, is_crouching_now, is_prone_now, _aim_pitch)


func configure_difficulty(dmg_scale: float, spread_scale: float, cast_shadow: bool) -> void:
	_damage_scale = dmg_scale
	_spread_scale = spread_scale
	_cast_shadow = cast_shadow


func configure_identity(
	nick: String, role_txt: String, stagger_offset: float, smoke_registry: SmokeRegistry
) -> void:
	display_name = nick
	role_label = role_txt
	_tick_timer = clampf(stagger_offset, 0.0, Game.AI_TICK_INTERVAL)
	_smoke_registry = smoke_registry


func set_ai_lod_dist(dist_sq: float) -> void:
	if dist_sq < 4900.0:
		_lod_tier = 0
		_ai_interval = 0.20
	elif dist_sq < 21025.0:
		_lod_tier = 1
		_ai_interval = 0.40
	else:
		_lod_tier = 2
		_ai_interval = 0.80


func set_hero_lod(enabled: bool) -> void:
	if _visual != null:
		_visual.set_hero_lod(enabled)


func set_objective_goal(goal_pos: Vector3) -> void:
	_objective_goal = goal_pos
	_has_objective = true
	if state == State.PATROL and not has_target_sight and _temp_waypoint_timer <= 0.0:
		_move_goal = goal_pos


func setup(
	spawn_pos: Vector3,
	bot_role: Role,
	bot_team: Team,
	cover_registry: CoverRegistry,
	projectile_pool: ObjectPool,
	target_provider: Callable,
	yaw: float = 0.0
) -> void:
	_home_pos = spawn_pos
	_home_yaw = yaw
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
	reset_bot(true)


func reset_bot(clear_stats: bool = false) -> void:
	if clear_stats:
		kills = 0
		deaths = 0
		assists = 0
		score = 0
		captures = 0
	respawn_at(_home_pos, _home_yaw)


func set_separation_provider(cb: Callable) -> void:
	_separation_provider = cb


func get_weapon_tag() -> String:
	if role == Role.AUTORIFLE:
		return "AK-74M"
	if team == Team.ALLY:
		return "M4A1"
	return "AK-74M" if role == Role.FLANKER else "M4A1"


func respawn_at(pos: Vector3, yaw: float = 0.0) -> void:
	is_dead = false
	is_crouching_now = false
	is_prone_now = false
	last_killed_by_headshot = false
	dead_time = 0.0
	hp = MAX_HP
	suppression = 0.0
	state = State.PATROL
	has_target_sight = false
	_target_node = null
	_last_attacker = null
	_last_attacker_time = -99.0
	_ammo = MAG_SIZE
	_reload_timer = 0.0
	_burst_left = 0
	_burst_pause_timer = 0.0
	_reaction_timer = 0.0
	_fire_timer = 0.0
	_suppress_memory = 0.0
	_detour_timer = 0.0
	_temp_waypoint_timer = 0.0
	_stuck_check_timer = 0.0
	_stuck_streak = 0
	_unstuck_timer = 0.0
	_evade_timer = 0.0
	_stance_lock_timer = 0.0
	_step_accum = 0.0
	_aim_pitch = 0.0
	_stuck_anchor = pos
	_recent_damagers.clear()
	_move_goal = _objective_goal if _has_objective else pos
	_steer_dir = Vector3.ZERO
	global_position = pos
	rotation = Vector3(0.0, yaw, 0.0)
	velocity = Vector3.ZERO
	if _cover_registry != null:
		_cover_registry.release_for_bot(self)
	_cover_id = -1
	_sync_hitboxes()
	if _col_shape != null:
		_col_shape.set_deferred("disabled", false)
	if _visual != null:
		_visual.set_dead(false)
	for hz in _hitboxes:
		hz.set_deferred("monitorable", team == Team.ENEMY)


func consume_recent_assisters(killer: Node3D) -> Array[Node3D]:
	var result: Array[Node3D] = []
	var killer_id: int = killer.get_instance_id() if killer != null else -1
	for key in _recent_damagers.keys():
		var entry: Dictionary = _recent_damagers[key] as Dictionary
		var t: float = float(entry["t"])
		var node: Variant = entry["node"]
		if _life_clock - t <= ASSIST_WINDOW_SEC and node is Node3D and is_instance_valid(node):
			var attacker: Node3D = node as Node3D
			if attacker.get_instance_id() != killer_id and attacker != self:
				result.append(attacker)
	_recent_damagers.clear()
	return result


func apply_damage(
	amount: float, hit_pos: Vector3, killer: Node3D, is_headshot: bool = false
) -> bool:
	if is_dead:
		return false
	hp -= amount
	apply_suppression(0.28)
	if _visual != null:
		_visual.trigger_stagger()
	if killer != null and is_instance_valid(killer) and killer != self:
		_recent_damagers[killer.get_instance_id()] = {"node": killer, "t": _life_clock}
		_last_attacker = killer
		_last_attacker_time = _life_clock
		last_known_target = killer.global_position
		_suppress_memory = 2.6
		_reaction_timer = 0.0
		_burst_pause_timer = 0.0
		var away: Vector3 = global_position - killer.global_position
		away.y = 0.0
		if away.length_squared() > 0.01:
			var side: Vector3 = away.normalized().cross(Vector3.UP)
			_evade_dir = side * (1.0 if randf() > 0.5 else -1.0)
			_evade_timer = 0.72
		if state == State.PATROL:
			state = State.ENGAGE
		if _burst_left <= 0:
			_burst_left = 4
	EventBus.actor_damaged.emit(self, amount, killer)
	if hp <= 0.0:
		_die(killer, hit_pos, is_headshot)
		return true
	return false


func apply_hitbox_damage_direct(amount: float, origin: Vector3, killer: Node3D) -> void:
	if team == Team.ALLY and killer != null and killer.is_in_group(Game.GROUP_PLAYER):
		return
	if team == Team.ALLY and killer != null and killer.is_in_group(Game.GROUP_ALLY):
		return
	apply_damage(amount, origin, killer, false)


func apply_bullet_damage(amount: float, origin: Vector3, killer: Node3D) -> void:
	if team == Team.ALLY and killer != null and killer.is_in_group(Game.GROUP_PLAYER):
		return
	if team == Team.ALLY and killer != null and killer.is_in_group(Game.GROUP_ALLY):
		return
	if team == Team.ENEMY and killer != null and killer.is_in_group(Game.GROUP_ENEMY):
		return
	apply_damage(amount, origin, killer, false)


func apply_suppression(amount: float) -> void:
	if is_dead:
		return
	suppression = clampf(suppression + amount, 0.0, 1.0)
	EventBus.suppression_changed.emit(self, suppression)
	if suppression > 0.65 and state != State.SEEK_COVER and state != State.RELOAD:
		state = State.SEEK_COVER
		_pick_cover()


func notify_alert(threat_pos: Vector3) -> void:
	if is_dead:
		return
	last_known_target = threat_pos
	_suppress_memory = maxf(_suppress_memory, 1.5)
	if state == State.PATROL:
		state = State.FLANK if role == Role.FLANKER else State.SEEK_COVER
		_pick_cover()


func get_sound_key() -> StringName:
	return &"shot_ak" if role == Role.AUTORIFLE else &"shot_rifle"


func _ai_tick() -> void:
	var prev_sight: bool = has_target_sight
	var prev_target: Node3D = _target_node
	_target_node = _select_best_target()

	if _temp_waypoint_timer > 0.0 and global_position.distance_to(_temp_waypoint) < 3.2:
		_temp_waypoint_timer = 0.0

	if _target_node == null:
		has_target_sight = false
		_suppress_memory = maxf(0.0, _suppress_memory - _ai_interval)
		if _has_objective:
			_move_goal = _temp_waypoint if _temp_waypoint_timer > 0.0 else _objective_goal
			_steer_dir = _compute_avoidance_dir()
			_update_stuck_recovery()
		else:
			_steer_dir = Vector3.ZERO
		if _suppress_memory <= 0.0 and state != State.RELOAD:
			state = State.PATROL
		return

	var dist: float = global_position.distance_to(_target_node.global_position)
	has_target_sight = true
	if _target_node != prev_target or not prev_sight:
		var recently_hit: bool = (_life_clock - _last_attacker_time) < 2.5
		_reaction_timer = 0.0 if recently_hit else randf_range(0.16, 0.36)
	last_known_target = _target_node.global_position
	_suppress_memory = 2.1

	if _ammo <= 0 and state != State.RELOAD:
		state = State.RELOAD
		_reload_timer = RELOAD_SEC
		_burst_left = 0
		_pick_cover()
		return

	if _burst_left <= 0 and _burst_pause_timer <= 0.0:
		if suppression > 0.72:
			_burst_left = 2
		else:
			_burst_left = 6 if role == Role.AUTORIFLE else randi_range(3, 5)

	_update_fsm(dist)
	_steer_dir = _compute_avoidance_dir()
	_update_stuck_recovery()


func _update_fsm(dist: float) -> void:
	match state:
		State.PATROL:
			if has_target_sight:
				state = State.ENGAGE
				if dist > 18.0:
					_pick_cover()
		State.SEEK_COVER:
			if _cover_id >= 0 and global_position.distance_to(_move_goal) < 2.0:
				state = State.SUPPRESS if role == Role.AUTORIFLE else State.ENGAGE
			elif has_target_sight and dist < 24.0:
				state = State.ENGAGE
		State.ENGAGE, State.SUPPRESS:
			if has_target_sight and dist > 48.0 and _cover_id < 0:
				_move_goal = _target_node.global_position.lerp(global_position, 0.45)
			elif not has_target_sight:
				if role == Role.FLANKER:
					state = State.FLANK
					_pick_cover()
				elif _has_objective:
					state = State.PATROL
					_move_goal = _objective_goal
		State.FLANK:
			if has_target_sight and dist < 34.0:
				state = State.ENGAGE


func _select_best_target() -> Node3D:
	if not _target_provider.is_valid():
		return null
	var raw: Variant = _target_provider.call(team)
	if not (raw is Array):
		return null
	var range_sq: float = SIGHT_RANGE * SIGHT_RANGE
	var candidates: Array[Dictionary] = []
	for item in raw:
		if not (item is Node3D) or not is_instance_valid(item):
			continue
		var candidate: Node3D = item as Node3D
		if candidate is PlayerController and (candidate as PlayerController).health.is_dead:
			continue
		if candidate is BotAgent and (candidate as BotAgent).is_dead:
			continue
		var d_sq: float = global_position.distance_squared_to(candidate.global_position)
		if d_sq > range_sq:
			continue
		var weight_d: float = d_sq
		if candidate == _last_attacker and (_life_clock - _last_attacker_time) < 4.0:
			weight_d *= 0.25
		candidates.append({"node": candidate, "score": weight_d, "d_sq": d_sq})
	if candidates.is_empty():
		return null
	candidates.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) < float(b["score"])
	)
	var limit: int = mini(candidates.size(), 16 if _lod_tier == 0 else 8)
	for i in range(limit):
		var c: Node3D = candidates[i]["node"] as Node3D
		var allow_chest: bool = _lod_tier == 0 and float(candidates[i]["d_sq"]) < 5625.0
		if _check_los_to(c, allow_chest):
			return c
	return null


func _check_los_to(target: Node3D, chest_fallback: bool = true) -> bool:
	var eye_h: float = 0.50 if is_prone_now else (1.02 if is_crouching_now else 1.48)
	var eye_from: Vector3 = global_position + Vector3(0.0, eye_h, 0.0)
	var eye_to: Vector3 = _get_aim_point(target)
	if target.has_method("get_eye_position"):
		eye_to = target.call("get_eye_position") as Vector3
	if _smoke_registry != null and _smoke_registry.segment_blocked(eye_from, eye_to):
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		eye_from, eye_to, Game.MASK_WORLD_BLOCKERS
	)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	q.exclude = [get_rid()]
	if space.intersect_ray(q).is_empty():
		return true
	if not chest_fallback:
		return false
	var chest_from: Vector3 = global_position + Vector3(0.0, maxf(0.45, eye_h - 0.28), 0.0)
	var chest_to: Vector3 = _get_aim_point(target)
	var q2: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		chest_from, chest_to, Game.MASK_WORLD_BLOCKERS
	)
	q2.collide_with_areas = false
	q2.collide_with_bodies = true
	q2.exclude = [get_rid()]
	return space.intersect_ray(q2).is_empty()


func _compute_avoidance_dir() -> Vector3:
	var goal: Vector3 = _temp_waypoint if _temp_waypoint_timer > 0.0 else _move_goal
	var to_goal: Vector3 = goal - global_position
	to_goal.y = 0.0
	if to_goal.length() < 1.1:
		return Vector3.ZERO
	var desired: Vector3 = to_goal.normalized()
	var origin: Vector3 = global_position + Vector3(0.0, 0.95, 0.0)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var self_rid: Array[RID] = [get_rid()]

	var fwd_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin, origin + desired * 3.8, Game.MASK_WORLD_BLOCKERS
	)
	fwd_q.collide_with_areas = false
	fwd_q.exclude = self_rid
	var fwd_blocked: bool = not space.intersect_ray(fwd_q).is_empty()

	if fwd_blocked and _detour_timer <= 0.0:
		_pick_detour_side(origin, desired, space, self_rid)

	var base_dir: Vector3 = desired
	if _lod_tier < 2:
		var rep: Vector3 = Vector3.ZERO
		for sgn in [-1.0, 1.0]:
			var sdir: Vector3 = desired.rotated(Vector3.UP, float(sgn) * 1.45)
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				origin, origin + sdir * 1.35, Game.MASK_WORLD_BLOCKERS
			)
			rq.collide_with_areas = false
			rq.exclude = self_rid
			var rhit: Dictionary = space.intersect_ray(rq)
			if not rhit.is_empty():
				var d: float = origin.distance_to(rhit["position"] as Vector3)
				rep -= sdir * clampf(1.0 - d / 1.35, 0.0, 1.0)
		base_dir = (desired + rep * 0.45).normalized()

	if _separation_provider.is_valid() and not fwd_blocked:
		var sep: Vector3 = _separation_provider.call(self) as Vector3
		var sep_cand: Vector3 = (base_dir + sep * 0.50).normalized()
		if sep_cand.length_squared() > 0.01:
			base_dir = sep_cand

	if not fwd_blocked and _detour_timer <= 0.0:
		return base_dir

	var s: float = _detour_side
	var angles: Array[float] = [
		0.0, 0.55 * s, 1.05 * s, 1.55 * s, -0.55 * s, -1.05 * s, -1.55 * s
	]
	for ang in angles:
		var cand: Vector3 = base_dir.rotated(Vector3.UP, ang)
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			origin, origin + cand * 3.4, Game.MASK_WORLD_BLOCKERS
		)
		q.collide_with_areas = false
		q.exclude = self_rid
		if space.intersect_ray(q).is_empty():
			return cand
	return desired.rotated(Vector3.UP, PI * 0.65 * s)


func _pick_detour_side(
	origin: Vector3, desired: Vector3, space: PhysicsDirectSpaceState3D, self_rid: Array[RID]
) -> void:
	var score_l: float = 0.0
	var score_r: float = 0.0
	for ang in [0.85, 1.45]:
		var ql: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			origin, origin + desired.rotated(Vector3.UP, ang) * 6.0, Game.MASK_WORLD_BLOCKERS
		)
		ql.collide_with_areas = false
		ql.exclude = self_rid
		var hl: Dictionary = space.intersect_ray(ql)
		score_l += 6.0 if hl.is_empty() else origin.distance_to(hl["position"] as Vector3)

		var qr: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			origin, origin + desired.rotated(Vector3.UP, -ang) * 6.0, Game.MASK_WORLD_BLOCKERS
		)
		qr.collide_with_areas = false
		qr.exclude = self_rid
		var hr: Dictionary = space.intersect_ray(qr)
		score_r += 6.0 if hr.is_empty() else origin.distance_to(hr["position"] as Vector3)
	_detour_side = 1.0 if score_l >= score_r else -1.0
	_detour_timer = 1.9


func _update_stuck_recovery() -> void:
	if _unstuck_timer > 0.0 or state == State.RELOAD or is_prone_now:
		return
	var planting: bool = has_target_sight and _burst_left > 0
	var dist_to_goal: float = global_position.distance_to(_move_goal)
	if dist_to_goal < 1.8 or planting:
		_stuck_check_timer = 0.0
		_stuck_streak = 0
		_stuck_anchor = global_position
		return
	_stuck_check_timer += _ai_interval
	if _stuck_check_timer < 0.95:
		return
	var moved: float = global_position.distance_to(_stuck_anchor)
	_stuck_check_timer = 0.0
	_stuck_anchor = global_position
	if moved < 0.45:
		_trigger_unstuck()
	else:
		_stuck_streak = 0


func _trigger_unstuck() -> void:
	unstuck_count += 1
	_stuck_streak += 1
	var origin_lo: Vector3 = global_position + Vector3(0.0, 0.85, 0.0)
	var origin_hi: Vector3 = global_position + Vector3(0.0, 1.75, 0.0)
	var fwd: Vector3 = -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var left_v: Vector3 = fwd.rotated(Vector3.UP, PI * 0.5)
	var right_v: Vector3 = -left_v
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var self_rid: Array[RID] = [get_rid()]
	var ql: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin_lo, origin_lo + left_v * 5.0, Game.MASK_WORLD_BLOCKERS
	)
	var qr: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin_lo, origin_lo + right_v * 5.0, Game.MASK_WORLD_BLOCKERS
	)
	ql.collide_with_areas = false
	qr.collide_with_areas = false
	ql.exclude = self_rid
	qr.exclude = self_rid
	var open_l: bool = space.intersect_ray(ql).is_empty()
	var open_r: bool = space.intersect_ray(qr).is_empty()
	_detour_side = 1.0 if open_l else (-1.0 if open_r else -_detour_side)
	var strafe: Vector3 = left_v * _detour_side
	_unstuck_dir = (-fwd * 0.45 + strafe * 0.90).normalized()
	_unstuck_timer = 1.20
	_detour_timer = 2.2
	# Vault ONLY if low obstacle is blocking waist while head space is clear
	var q_lo: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin_lo, origin_lo + fwd * 1.9, Game.MASK_WORLD_BLOCKERS
	)
	var q_hi: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin_hi, origin_hi + fwd * 1.9, Game.MASK_WORLD_BLOCKERS
	)
	q_lo.collide_with_areas = false
	q_hi.collide_with_areas = false
	q_lo.exclude = self_rid
	q_hi.exclude = self_rid
	if (
		is_on_floor()
		and not space.intersect_ray(q_lo).is_empty()
		and space.intersect_ray(q_hi).is_empty()
	):
		velocity.y = 4.6
	if _stuck_streak >= 2:
		_temp_waypoint = global_position + strafe * 14.0
		_temp_waypoint_timer = 3.5
		_stuck_streak = 0


func _pick_cover() -> void:
	if _cover_registry == null:
		return
	var threat: Vector3 = last_known_target
	if threat == Vector3.ZERO and _target_node != null:
		threat = _target_node.global_position
	var best: int = _cover_registry.find_best_cover(global_position, threat, self, 42.0)
	if best >= 0:
		_cover_id = best
		_move_goal = _cover_registry.claim_cover(best, self)
	elif role == Role.FLANKER and threat != Vector3.ZERO:
		var side: Vector3 = (global_position - threat).cross(Vector3.UP).normalized()
		_move_goal = threat + side * 16.0
	elif _has_objective:
		_move_goal = _objective_goal


func _update_reload_and_fire(delta: float) -> void:
	if state == State.RELOAD:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_ammo = MAG_SIZE
			state = State.ENGAGE if has_target_sight else State.PATROL
		return
	_fire_timer = maxf(0.0, _fire_timer - delta)
	_burst_pause_timer = maxf(0.0, _burst_pause_timer - delta)
	_reaction_timer = maxf(0.0, _reaction_timer - delta)
	if _reaction_timer > 0.0 or _burst_pause_timer > 0.0:
		return
	var can_suppress: bool = _suppress_memory > 0.2 and last_known_target != Vector3.ZERO
	if _burst_left <= 0 or _fire_timer > 0.0 or (not has_target_sight and not can_suppress):
		return
	if _target_node == null and not can_suppress:
		return
	var aim_pos: Vector3 = (
		_get_aim_point(_target_node)
		if has_target_sight and _target_node != null and is_instance_valid(_target_node)
		else last_known_target + Vector3(0.0, 1.1, 0.0)
	)
	var to_t: Vector3 = aim_pos - global_position
	var h_dist: float = Vector2(to_t.x, to_t.z).length()
	if h_dist > 0.5:
		_aim_pitch = clampf(atan2(to_t.y - 1.25, h_dist), -0.45, 0.45)
	to_t.y = 0.0
	var fwd: Vector3 = -global_transform.basis.z
	fwd.y = 0.0
	if to_t.length_squared() > 0.05 and fwd.length_squared() > 0.01:
		if fwd.normalized().dot(to_t.normalized()) < 0.85:
			return
	_burst_left -= 1
	_ammo -= 1
	_fire_timer = 0.13 if role == Role.AUTORIFLE else 0.18
	if _burst_left <= 0:
		_burst_pause_timer = randf_range(0.50, 0.95) if h_dist > 22.0 else randf_range(0.28, 0.55)
	_fire_at_target()


func _update_stance(_delta: float) -> void:
	if _stance_lock_timer > 0.0:
		return
	var h_speed: float = Vector2(velocity.x, velocity.z).length()
	var want_prone: bool = false
	var want_crouch: bool = false
	if state == State.RELOAD:
		want_crouch = true
	elif h_speed < 0.75 and (
		(suppression > 0.78 and _cover_id >= 0)
		or (role == Role.AUTORIFLE and has_target_sight and _cover_id >= 0 and _target_far(34.0))
	):
		want_prone = true
	elif (
		(suppression > 0.58 and h_speed < 2.2)
		or (
			_cover_id >= 0
			and _cover_registry != null
			and _cover_registry.point_is_low(_cover_id)
			and (not _peek_up or not has_target_sight)
		)
	):
		want_crouch = true

	if want_prone != is_prone_now or want_crouch != is_crouching_now:
		is_prone_now = want_prone
		is_crouching_now = want_crouch
		_stance_lock_timer = 1.25
		if is_prone_now:
			velocity.x *= 0.20
			velocity.z *= 0.20
		_sync_hitboxes()


func _target_far(min_d: float) -> bool:
	if _target_node == null or not is_instance_valid(_target_node):
		return false
	return global_position.distance_squared_to(_target_node.global_position) > min_d * min_d


func _sync_hitboxes() -> void:
	if _head_zone != null:
		_head_zone.position.y = 0.38 if is_prone_now else (1.02 if is_crouching_now else 1.56)
	if _torso_zone != null:
		_torso_zone.position.y = 0.26 if is_prone_now else (0.68 if is_crouching_now else 1.02)


func _get_aim_point(target: Node3D) -> Vector3:
	if target is PlayerController:
		var st: PlayerController.Stance = (target as PlayerController).stance
		if st == PlayerController.Stance.PRONE:
			return target.global_position + Vector3(0.0, 0.36, 0.0)
		if st == PlayerController.Stance.CROUCH:
			return target.global_position + Vector3(0.0, 0.84, 0.0)
		return target.global_position + Vector3(0.0, 1.24, 0.0)
	if target is BotAgent:
		var ba: BotAgent = target as BotAgent
		if ba.is_prone_now:
			return target.global_position + Vector3(0.0, 0.34, 0.0)
		if ba.is_crouching_now:
			return target.global_position + Vector3(0.0, 0.86, 0.0)
	return target.global_position + Vector3(0.0, 1.18, 0.0)


func _fire_at_target() -> void:
	if _projectile_pool == null:
		return
	var muzzle: Vector3 = _visual.muzzle_point.global_position
	var target_pt: Vector3 = last_known_target + Vector3(0.0, 1.15, 0.0)
	var is_suppress_shot: bool = not has_target_sight
	if has_target_sight and _target_node != null and is_instance_valid(_target_node):
		target_pt = _get_aim_point(_target_node)
	var base_dir: Vector3 = (target_pt - muzzle).normalized()
	var spread: float = (0.048 + suppression * 0.085) * _spread_scale
	if is_suppress_shot:
		spread += 0.055
	if is_prone_now:
		spread *= 0.65
	elif is_crouching_now:
		spread *= 0.80
	if _target_node is PlayerController and (_target_node as PlayerController).stance == 2:
		spread += 0.022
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
	var targets: Array[Node3D] = []
	if _target_node != null and is_instance_valid(_target_node):
		targets.append(_target_node)
	proj.launch(muzzle + dir * 0.45, dir, _bot_weapon_data, true, self, targets)
	_visual.trigger_flash()
	EventBus.weapon_fired.emit(self, muzzle, dir)


func _compute_target_speed() -> float:
	if state == State.RELOAD:
		return 0.0
	if is_prone_now:
		return 0.40 if _unstuck_timer > 0.0 else 0.0
	var shooting_now: bool = has_target_sight and _burst_left > 0 and _burst_pause_timer <= 0.0
	if is_crouching_now:
		return 0.0 if shooting_now else CROUCH_SPEED
	if shooting_now:
		var close: bool = not _target_far(28.0)
		return AIM_STRAFE_SPEED if close else 0.0
	if _unstuck_timer > 0.0:
		return WALK_SPEED
	if (state == State.SEEK_COVER or state == State.FLANK) and not has_target_sight:
		return SPRINT_SPEED
	return WALK_SPEED


func _move_toward_goal(delta: float) -> void:
	var move_dir: Vector3 = _steer_dir
	if _unstuck_timer > 0.0:
		_unstuck_timer = maxf(0.0, _unstuck_timer - delta)
		move_dir = _unstuck_dir
	elif _evade_timer > 0.0 and not is_prone_now:
		_evade_timer = maxf(0.0, _evade_timer - delta)
		move_dir = (move_dir + _evade_dir * 0.85).normalized()

	var spd: float = _compute_target_speed()
	if move_dir.length_squared() > 0.05 and spd > 0.05:
		var accel: float = clampf(delta * 10.0, 0.0, 1.0)
		velocity.x = lerpf(velocity.x, move_dir.x * spd, accel)
		velocity.z = lerpf(velocity.z, move_dir.z * spd, accel)
	else:
		var brake: float = clampf(delta * 14.0, 0.0, 1.0)
		velocity.x = lerpf(velocity.x, 0.0, brake)
		velocity.z = lerpf(velocity.z, 0.0, brake)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()

	var watch_threat: bool = has_target_sight or _suppress_memory > 0.4
	var look_pt: Vector3 = (
		last_known_target
		if watch_threat
		else (_temp_waypoint if _temp_waypoint_timer > 0.0 else _move_goal)
	)
	look_pt.y = global_position.y
	if global_position.distance_squared_to(look_pt) > 0.25:
		var desired_dir: Vector3 = (look_pt - global_position).normalized()
		var target_yaw: float = atan2(-desired_dir.x, -desired_dir.z)
		var turn_spd: float = 10.5 if has_target_sight else 7.2
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * turn_spd, 0.0, 1.0))
	if not watch_threat:
		_aim_pitch = lerpf(_aim_pitch, 0.0, clampf(delta * 6.0, 0.0, 1.0))


func _die(killer: Node3D, _hit_pos: Vector3, is_headshot: bool) -> void:
	is_dead = true
	last_killed_by_headshot = is_headshot
	dead_time = 0.0
	deaths += 1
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
	floor_snap_length = 0.42
	floor_max_angle = deg_to_rad(50.0)
	_col_shape = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.78
	_col_shape.shape = cap
	_col_shape.position = Vector3(0.0, 0.89, 0.0)
	add_child(_col_shape)

	_head_zone = HitZone.new()
	_head_zone.position = Vector3(0.0, 1.56, 0.0)
	var hs: SphereShape3D = SphereShape3D.new()
	hs.radius = 0.22
	_head_zone.setup(self, 3.0, true, hs)
	add_child(_head_zone)
	_hitboxes.append(_head_zone)

	_torso_zone = HitZone.new()
	_torso_zone.position = Vector3(0.0, 1.02, 0.0)
	var ts: BoxShape3D = BoxShape3D.new()
	ts.size = Vector3(0.54, 0.84, 0.34)
	_torso_zone.setup(self, 1.0, false, ts)
	add_child(_torso_zone)
	_hitboxes.append(_torso_zone)


func _make_bot_weapon() -> WeaponData:
	var w: WeaponData = WeaponData.new()
	if team == Team.ALLY:
		w.damage = 14.0
	else:
		w.damage = (11.0 if role == Role.AUTORIFLE else 9.0) * _damage_scale
	w.muzzle_velocity = 152.0
	w.gravity_scale = 0.42
	w.penetration = 0.65
	w.suppression_power = 0.16
	return w
