class_name BotAgent
extends CharacterBody3D

## Tactical enemy soldier driven by a 5 Hz decision tick (Game.AI_TICK_INTERVAL).
## Uses CoverRegistry reservations, reacts to suppression and incoming noise,
## fires tracer bursts with realistic spread, reloads, and exposes head/torso
## hitboxes on Game.LAYER_HITBOX.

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

const MAX_HP: float = 100.0
const MOVE_SPEED: float = 3.55
const GRAVITY: float = 14.5
const MAG_SIZE: int = 24
const RELOAD_SEC: float = 2.4

var state: State = State.PATROL
var role: Role = Role.RIFLEMAN
var hp: float = MAX_HP
var suppression: float = 0.0
var is_dead: bool = false
var last_known_target: Vector3 = Vector3.ZERO
var has_target_sight: bool = false

var _home_pos: Vector3 = Vector3.ZERO
var _move_goal: Vector3 = Vector3.ZERO
var _cover_id: int = -1
var _cover_registry: CoverRegistry
var _player_ref: PlayerController
var _projectile_pool: ObjectPool
var _bot_weapon_data: WeaponData
var _ammo: int = MAG_SIZE
var _reload_timer: float = 0.0
var _burst_left: int = 0
var _fire_timer: float = 0.0
var _tick_timer: float = 0.0
var _visual_root: Node3D
var _col_shape: CollisionShape3D
var _hitboxes: Array[HitZone] = []


func _ready() -> void:
	add_to_group(Game.GROUP_ENEMY)
	collision_layer = Game.LAYER_ENEMY
	collision_mask = Game.MASK_ENEMY_BODY
	_bot_weapon_data = _make_bot_weapon()
	_build_body()
	_build_soldier_visuals()
	_tick_timer = randf_range(0.0, Game.AI_TICK_INTERVAL)


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	suppression = maxf(0.0, suppression - delta * 0.24)
	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = Game.AI_TICK_INTERVAL
		_ai_tick()

	_update_reload_and_fire(delta)
	_move_toward_goal(delta)


func setup(
	spawn_pos: Vector3,
	bot_role: Role,
	cover_registry: CoverRegistry,
	player_ref: PlayerController,
	projectile_pool: ObjectPool
) -> void:
	_home_pos = spawn_pos
	_move_goal = spawn_pos
	role = bot_role
	_cover_registry = cover_registry
	_player_ref = player_ref
	_projectile_pool = projectile_pool
	global_position = spawn_pos
	reset_bot()


func reset_bot() -> void:
	is_dead = false
	hp = MAX_HP
	suppression = 0.0
	state = State.PATROL
	has_target_sight = false
	_ammo = MAG_SIZE
	_reload_timer = 0.0
	_burst_left = 0
	_fire_timer = 0.0
	_move_goal = _home_pos
	global_position = _home_pos
	velocity = Vector3.ZERO
	if _cover_registry != null:
		_cover_registry.release_for_bot(self)
	_cover_id = -1
	if _col_shape != null:
		_col_shape.set_deferred("disabled", false)
	if _visual_root != null:
		_visual_root.rotation = Vector3.ZERO
		_visual_root.position = Vector3.ZERO
	for hz in _hitboxes:
		hz.set_deferred("monitorable", true)


func apply_damage(
	amount: float, hit_pos: Vector3, killer: Node3D, is_headshot: bool = false
) -> bool:
	if is_dead:
		return false
	hp -= amount
	apply_suppression(0.42)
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
	if _player_ref == null or _player_ref.health.is_dead:
		has_target_sight = false
		return

	var dist: float = global_position.distance_to(_player_ref.global_position)
	has_target_sight = dist < 68.0 and _check_los_to_player()
	if has_target_sight:
		last_known_target = _player_ref.global_position

	if _ammo <= 0 and state != State.RELOAD:
		state = State.RELOAD
		_reload_timer = RELOAD_SEC
		_pick_cover()
		return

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


func _check_los_to_player() -> bool:
	var eye_from: Vector3 = global_position + Vector3(0.0, 1.48, 0.0)
	var eye_to: Vector3 = _player_ref.get_eye_position()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		eye_from, eye_to, Game.MASK_WORLD_BLOCKERS
	)
	var hit: Dictionary = space.intersect_ray(query)
	return hit.is_empty()


func _pick_cover() -> void:
	if _cover_registry == null:
		return
	var threat: Vector3 = last_known_target
	if threat == Vector3.ZERO and _player_ref != null:
		threat = _player_ref.global_position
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
	if _burst_left <= 0 or _fire_timer > 0.0 or not has_target_sight:
		return
	_burst_left -= 1
	_ammo -= 1
	_fire_timer = 0.14 if role == Role.AUTORIFLE else 0.19
	_fire_at_player()


func _fire_at_player() -> void:
	if _projectile_pool == null or _player_ref == null:
		return
	var muzzle: Vector3 = global_position + Vector3(0.0, 1.42, 0.0)
	var target_pt: Vector3 = _player_ref.global_position + Vector3(0.0, 1.15, 0.0)
	var base_dir: Vector3 = (target_pt - muzzle).normalized()
	var spread: float = 0.055 + suppression * 0.075
	if _player_ref.stance == PlayerController.Stance.PRONE:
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
	var targets: Array[Node3D] = [_player_ref]
	proj.launch(muzzle + dir * 0.7, dir, _bot_weapon_data, true, self, targets)
	EventBus.weapon_fired.emit(self, muzzle + dir * 0.7, dir)


func _move_toward_goal(delta: float) -> void:
	var to_goal: Vector3 = _move_goal - global_position
	to_goal.y = 0.0
	var dist: float = to_goal.length()
	if dist > 0.55 and state != State.RELOAD:
		var dir: Vector3 = to_goal / dist
		velocity.x = lerpf(velocity.x, dir.x * MOVE_SPEED, clampf(delta * 7.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, dir.z * MOVE_SPEED, clampf(delta * 7.0, 0.0, 1.0))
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
	if _visual_root != null:
		_visual_root.rotation = Vector3(deg_to_rad(-88.0), 0.0, deg_to_rad(10.0))
		_visual_root.position = Vector3(0.0, 0.22, 0.0)
	EventBus.actor_died.emit(self, killer)


func _build_body() -> void:
	_col_shape = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.78
	_col_shape.shape = cap
	_col_shape.position = Vector3(0.0, 0.89, 0.0)
	add_child(_col_shape)

	# Anatomical hitboxes: Head (3x), Torso (1x)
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
	ts.size = Vector3(0.56, 0.86, 0.34)
	torso_zone.setup(self, 1.0, false, ts)
	add_child(torso_zone)
	_hitboxes.append(torso_zone)


func _build_soldier_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "SoldierVisual"
	add_child(_visual_root)

	var uniform_mat: StandardMaterial3D = _make_mat(Color(0.32, 0.29, 0.22), 0.94, 0.0)
	var vest_mat: StandardMaterial3D = _make_mat(Color(0.20, 0.20, 0.17), 0.90, 0.0)
	var helmet_mat: StandardMaterial3D = _make_mat(Color(0.22, 0.23, 0.18), 0.72, 0.1)
	var skin_mat: StandardMaterial3D = _make_mat(Color(0.66, 0.50, 0.38), 0.88, 0.0)
	var band_mat: StandardMaterial3D = _make_mat(Color(0.76, 0.18, 0.16), 0.80, 0.0)
	var gun_mat: StandardMaterial3D = _make_mat(Color(0.12, 0.12, 0.13), 0.45, 0.7)

	_add_limb("Legs", Vector3(0.0, 0.42, 0.0), Vector3(0.36, 0.84, 0.22), uniform_mat)
	_add_limb("Torso", Vector3(0.0, 1.08, 0.0), Vector3(0.46, 0.56, 0.28), vest_mat)
	_add_limb("Armband", Vector3(0.26, 1.18, 0.0), Vector3(0.10, 0.09, 0.16), band_mat)
	_add_limb("Head", Vector3(0.0, 1.52, 0.0), Vector3(0.24, 0.26, 0.24), skin_mat)
	_add_limb("Helmet", Vector3(0.0, 1.62, 0.0), Vector3(0.29, 0.15, 0.30), helmet_mat)
	_add_limb("Rifle", Vector3(0.18, 1.18, -0.36), Vector3(0.07, 0.10, 0.78), gun_mat)


func _add_limb(node_name: String, pos: Vector3, size: Vector3, mat: StandardMaterial3D) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = node_name
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	inst.layers = Game.RENDER_CHARACTERS
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_visual_root.add_child(inst)


func _make_mat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func _make_bot_weapon() -> WeaponData:
	var w: WeaponData = WeaponData.new()
	w.damage = 14.0 if role == Role.AUTORIFLE else 12.0
	w.muzzle_velocity = 135.0
	w.gravity_scale = 0.45
	w.penetration = 0.65
	w.suppression_power = 0.20
	return w
