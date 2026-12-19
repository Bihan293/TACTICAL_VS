class_name PlayerController
extends CharacterBody3D

## First-person tactical soldier controller with Squad/Arma stance progression
## (Down: Stand->Crouch->Prone, Up: Prone->Crouch->Stand->Jump), auto-sprint,
## inertia, lean, stamina, landing impact, wall pullback and footsteps.

enum Stance {
	STAND,
	CROUCH,
	PRONE,
}

const STAND_SPEED: float = 4.6
const SPRINT_SPEED: float = 7.0
const CROUCH_SPEED: float = 2.95
const PRONE_SPEED: float = 1.45
const JUMP_VELOCITY: float = 4.9
const GRAVITY: float = 14.5
const ACCEL_GROUND: float = 11.5
const DECEL_GROUND: float = 13.0
const STAND_EYE_Y: float = 1.62
const CROUCH_EYE_Y: float = 1.04
const PRONE_EYE_Y: float = 0.44
const STAND_CAPSULE_H: float = 1.82
const CROUCH_CAPSULE_H: float = 1.24
const PRONE_CAPSULE_H: float = 0.66
const WALL_PROBE_DIST: float = 0.85

var stance: Stance = Stance.STAND
var stamina: float = 1.0
var is_moving: bool = false
var is_sprinting_now: bool = false
var speed_ratio: float = 0.0
var ads_factor: float = 0.0
var wall_pullback: float = 0.0
var camera_rig: PlayerCamera
var health: PlayerHealth
var input_hub: PlayerInput
var artillery_target: Vector3 = Vector3(0.0, 1.8, 0.0)
var active_control: bool = true
var weapon_system: Node3D
var grenade_system: Node3D

var _capsule: CapsuleShape3D
var _col_shape: CollisionShape3D
var _bob_phase: float = 0.0
var _step_accum: float = 0.0
var _spawn_pos: Vector3 = Vector3.ZERO
var _spawn_yaw: float = 0.0
var _sound_key: StringName = &"shot_rifle"
var _was_on_floor: bool = true
var _last_air_vy: float = 0.0
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _eye_vel: float = 0.0


func _ready() -> void:
	add_to_group(Game.GROUP_PLAYER)
	collision_layer = Game.LAYER_PLAYER
	collision_mask = Game.MASK_PLAYER_BODY
	_build_body()
	input_hub = PlayerInput.new()
	input_hub.name = "PlayerInput"
	add_child(input_hub)
	health = PlayerHealth.new()
	health.name = "PlayerHealth"
	add_child(health)
	health.setup(self)
	camera_rig = PlayerCamera.new()
	camera_rig.name = "CameraRig"
	camera_rig.position = Vector3(0.0, STAND_EYE_Y, 0.0)
	add_child(camera_rig)


func _physics_process(delta: float) -> void:
	if not active_control or health.is_dead:
		return
	health.tick(delta)
	var look_delta: Vector2 = input_hub.poll_frame_state(delta)
	_handle_stance_input()
	_update_capsule_and_eye(delta)
	_apply_movement(delta)
	camera_rig.apply_look(self, look_delta, ads_factor)
	wall_pullback = _probe_wall_pullback(delta)
	_update_weapon_and_actions(delta)
	var bob: Vector3 = _compute_head_bob(delta)
	var target_fov: float = camera_rig.base_fov
	if weapon_system != null and weapon_system.has_method("get_target_fov"):
		target_fov = float(weapon_system.call("get_target_fov"))
	if is_sprinting_now:
		target_fov += 4.5
	var sway_scale: float = _compute_sway_scale()
	var strafe_ratio: float = clampf(input_hub.move_vector.x, -1.0, 1.0)
	camera_rig.update_rig(
		delta, target_fov, input_hub.lean_axis, strafe_ratio, bob, health.suppression, sway_scale
	)
	if input_hub.map_pressed:
		EventBus.deploy_map_requested.emit()
	if input_hub.tab_pressed:
		EventBus.scoreboard_toggled.emit()
	input_hub.consume_one_shots()


func apply_settings(config: MatchConfig) -> void:
	input_hub.sensitivity = config.sensitivity
	input_hub.invert_y = config.invert_y
	camera_rig.set_base_fov(config.base_fov)


func set_active_control(enabled: bool) -> void:
	active_control = enabled
	if not enabled and input_hub != null:
		input_hub.clear_held()


func attach_systems(weapons: Node3D, grenades: Node3D) -> void:
	weapon_system = weapons
	grenade_system = grenades


func set_spawn_position(pos: Vector3, yaw: float = 0.0) -> void:
	_spawn_pos = pos
	_spawn_yaw = yaw
	global_position = pos
	rotation = Vector3(0.0, yaw, 0.0)
	velocity = Vector3.ZERO
	if camera_rig != null:
		camera_rig.position.y = STAND_EYE_Y


func reset_player() -> void:
	global_position = _spawn_pos
	velocity = Vector3.ZERO
	rotation = Vector3(0.0, _spawn_yaw, 0.0)
	stance = Stance.STAND
	stamina = 1.0
	ads_factor = 0.0
	wall_pullback = 0.0
	_was_on_floor = true
	_last_air_vy = 0.0
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_eye_vel = 0.0
	if _capsule != null:
		_capsule.height = STAND_CAPSULE_H
		_col_shape.position.y = STAND_CAPSULE_H * 0.5
	if camera_rig != null:
		camera_rig.position.y = STAND_EYE_Y
		camera_rig.reset_angles()
	health.reset_state()
	if weapon_system != null and weapon_system.has_method("reset_weapons"):
		weapon_system.call("reset_weapons")
	if grenade_system != null and grenade_system.has_method("reset_grenades"):
		grenade_system.call("reset_grenades")


func apply_bullet_damage(amount: float, origin: Vector3, killer: Node3D) -> void:
	camera_rig.add_flinch(amount * 0.0028)
	health.apply_damage(amount, origin, killer)


func get_sound_key() -> StringName:
	return _sound_key


func set_sound_key(key: StringName) -> void:
	_sound_key = key


func get_eye_position() -> Vector3:
	return camera_rig.camera.global_position


func get_capsule_height() -> float:
	return _capsule.height if _capsule != null else STAND_CAPSULE_H


func _build_body() -> void:
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.34
	_capsule.height = STAND_CAPSULE_H
	_col_shape = CollisionShape3D.new()
	_col_shape.shape = _capsule
	_col_shape.position = Vector3(0.0, STAND_CAPSULE_H * 0.5, 0.0)
	add_child(_col_shape)


func _handle_stance_input() -> void:
	var prev_stance: Stance = stance
	if input_hub.stance_down_pressed:
		if stance == Stance.STAND:
			stance = Stance.CROUCH
		elif stance == Stance.CROUCH:
			stance = Stance.PRONE
	elif input_hub.stance_up_pressed:
		if stance == Stance.PRONE:
			stance = Stance.CROUCH
		elif stance == Stance.CROUCH:
			stance = Stance.STAND
		else:
			_jump_buffer_timer = 0.12
	if input_hub.heal_pressed:
		health.start_heal()
	# Never auto-stand from CROUCH or PRONE when pushing joystick forward;
	# only pressing UP (SPACE) raises the soldier's stance.
	if stance != prev_stance and camera_rig != null:
		var drop_impulse: float = 1.9 if stance > prev_stance else 0.8
		camera_rig.add_landing_impulse(drop_impulse)


func _update_capsule_and_eye(delta: float) -> void:
	var target_h: float = STAND_CAPSULE_H
	var target_eye: float = STAND_EYE_Y
	if stance == Stance.CROUCH:
		target_h = CROUCH_CAPSULE_H
		target_eye = CROUCH_EYE_Y
	elif stance == Stance.PRONE:
		target_h = PRONE_CAPSULE_H
		target_eye = PRONE_EYE_Y
	var k: float = clampf(delta * 10.5, 0.0, 1.0)
	_capsule.height = lerpf(_capsule.height, target_h, k)
	_col_shape.position.y = _capsule.height * 0.5
	# Weighted spring-damper vertical eye transition (body mass feel)
	var stiffness: float = 95.0
	var damping: float = 15.5
	_eye_vel += ((target_eye - camera_rig.position.y) * stiffness - _eye_vel * damping) * delta
	camera_rig.position.y = clampf(camera_rig.position.y + _eye_vel * delta, 0.36, 1.72)


func _apply_movement(delta: float) -> void:
	var input_vec: Vector2 = input_hub.move_vector
	var forward: Vector3 = -global_transform.basis.z
	var right: Vector3 = global_transform.basis.x
	forward.y = 0.0
	right.y = 0.0
	var wish_dir: Vector3 = forward.normalized() * input_vec.y + right.normalized() * input_vec.x
	if wish_dir.length_squared() > 1.0:
		wish_dir = wish_dir.normalized()

	var can_sprint: bool = (
		input_hub.sprinting
		and input_vec.y > 0.25
		and not input_hub.ads_held
		and stance == Stance.STAND
		and stamina > 0.05
		and not health.is_healing
	)
	is_sprinting_now = can_sprint
	if is_sprinting_now:
		stamina = maxf(0.0, stamina - delta * 0.19)
	else:
		stamina = minf(1.0, stamina + delta * 0.17)

	var max_speed: float = _current_max_speed()
	var target_vel: Vector3 = wish_dir * max_speed
	var accel: float = ACCEL_GROUND if wish_dir.length_squared() > 0.01 else DECEL_GROUND
	var k: float = clampf(accel * delta, 0.0, 1.0)
	velocity.x = lerpf(velocity.x, target_vel.x, k)
	velocity.z = lerpf(velocity.z, target_vel.z, k)

	var on_floor: bool = is_on_floor()
	if on_floor:
		_coyote_timer = 0.12
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		velocity.y -= GRAVITY * delta
		_last_air_vy = velocity.y

	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)
		if _coyote_timer > 0.0 and stance == Stance.STAND:
			velocity.y = JUMP_VELOCITY
			_coyote_timer = 0.0
			_jump_buffer_timer = 0.0

	move_and_slide()
	var grounded: bool = is_on_floor()
	if grounded and not _was_on_floor and _last_air_vy < -3.0:
		camera_rig.add_landing_impulse(-_last_air_vy)
		if weapon_system != null and weapon_system.viewmodel != null:
			weapon_system.viewmodel.add_landing_kick(-_last_air_vy)
		EventBus.footstep_emitted.emit(global_position, _probe_ground_surface(), true, 0.95)
	_was_on_floor = grounded
	if grounded:
		_last_air_vy = 0.0

	var h_speed: float = Vector2(velocity.x, velocity.z).length()
	is_moving = h_speed > 0.45
	speed_ratio = clampf(h_speed / SPRINT_SPEED, 0.0, 1.0)
	_emit_footsteps(delta, h_speed)


func _probe_wall_pullback(delta: float) -> float:
	var cam: Camera3D = camera_rig.camera
	var from_pos: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z
	var world: World3D = get_world_3d()
	var target: float = 0.0
	if world != null:
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from_pos, from_pos + fwd * WALL_PROBE_DIST, Game.MASK_WORLD_BLOCKERS
		)
		var hit: Dictionary = world.direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var d: float = from_pos.distance_to(hit["position"] as Vector3)
			target = clampf(1.0 - d / WALL_PROBE_DIST, 0.0, 1.0)
	return lerpf(wall_pullback, target, clampf(delta * 14.0, 0.0, 1.0))


func _current_max_speed() -> float:
	var speed: float = STAND_SPEED
	if stance == Stance.CROUCH:
		speed = CROUCH_SPEED
	elif stance == Stance.PRONE:
		speed = PRONE_SPEED
	elif is_sprinting_now:
		speed = SPRINT_SPEED
	if input_hub.ads_held:
		speed *= 0.62
	if health.is_healing:
		speed *= 0.50
	return speed


func _emit_footsteps(delta: float, h_speed: float) -> void:
	if not is_on_floor() or h_speed < 0.7:
		_step_accum = 0.0
		return
	var stride: float = 2.05 if is_sprinting_now else 1.55
	_step_accum += h_speed * delta
	if _step_accum >= stride:
		_step_accum = 0.0
		var intensity: float = clampf(h_speed / SPRINT_SPEED, 0.2, 1.0)
		EventBus.footstep_emitted.emit(global_position, _probe_ground_surface(), true, intensity)


func _probe_ground_surface() -> StringName:
	var world: World3D = get_world_3d()
	if world == null:
		return Game.SURFACE_SAND
	var origin: Vector3 = global_position + Vector3(0.0, 0.35, 0.0)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin, origin + Vector3(0.0, -0.85, 0.0), Game.MASK_WORLD_BLOCKERS
	)
	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var col: Object = hit["collider"]
		if col is Node and (col as Node).has_meta(&"surface"):
			return (col as Node).get_meta(&"surface") as StringName
	return Game.SURFACE_SAND


func _update_weapon_and_actions(delta: float) -> void:
	var wants_ads: bool = (
		input_hub.ads_held
		and not is_sprinting_now
		and not health.is_healing
		and wall_pullback < 0.55
	)
	ads_factor = lerpf(ads_factor, 1.0 if wants_ads else 0.0, clampf(delta * 12.5, 0.0, 1.0))
	if weapon_system != null:
		weapon_system.call("tick_weapon", delta, input_hub, self)
	if grenade_system != null:
		if input_hub.throw_frag_pressed:
			grenade_system.call(
				"throw_grenade",
				camera_rig.camera.global_position,
				-camera_rig.camera.global_transform.basis.z,
				false
			)
		elif input_hub.throw_smoke_pressed:
			grenade_system.call(
				"throw_grenade",
				camera_rig.camera.global_position,
				-camera_rig.camera.global_transform.basis.z,
				true
			)
	if input_hub.artillery_pressed:
		EventBus.artillery_strike_requested.emit(artillery_target, 14.0)


func _compute_head_bob(delta: float) -> Vector3:
	if not is_moving or not is_on_floor():
		return Vector3.ZERO
	_bob_phase += delta * (7.5 + speed_ratio * 6.0)
	var stance_mult: float = 1.0
	if stance == Stance.CROUCH:
		stance_mult = 0.65
	elif stance == Stance.PRONE:
		stance_mult = 0.35
	var amp: float = lerpf(0.036, 0.008, ads_factor) * speed_ratio * stance_mult
	return Vector3(cos(_bob_phase * 0.5) * amp, sin(_bob_phase) * amp, 0.0)


func _compute_sway_scale() -> float:
	var scale_val: float = 1.0
	if stance == Stance.CROUCH:
		scale_val = 0.65
	elif stance == Stance.PRONE:
		scale_val = 0.35
	if ads_factor > 0.2:
		scale_val *= 0.42
	return scale_val + (1.0 - stamina) * 0.65
