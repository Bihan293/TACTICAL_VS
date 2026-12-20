class_name WeaponSystem
extends Node3D

## Manages player weapon inventory, fire modes, magazines, staged mechanical
## reloads, spread/recoil recovery and pooled ballistic projectile spawning.

var viewmodel: WeaponViewmodel

var _weapons: Array[WeaponData] = []
var _mag_ammo: Array[int] = []
var _reserve_ammo: Array[int] = []
var _auto_mode: Array[bool] = []
var _current_index: int = 0
var _fire_cooldown: float = 0.0
var _reload_timer: float = 0.0
var _reload_stage: int = 0
var _is_reloading: bool = false
var _shot_counter: int = 0
var _bloom: float = 0.0
var _trigger_was_held: bool = false
var _reserve_mult: float = 1.0
var _ads_fov_delta: float = 0.0
var _base_fov: float = 74.0
var _projectile_pool: ObjectPool = null
var _effects: EffectsPool = null
var _targets_provider: Callable
var _shot_targets: Array[Node3D] = []


func setup(
	camera: Camera3D, projectile_pool: ObjectPool, effects: EffectsPool, targets_provider: Callable
) -> void:
	_projectile_pool = projectile_pool
	_effects = effects
	_targets_provider = targets_provider
	viewmodel = WeaponViewmodel.new()
	viewmodel.name = "WeaponViewmodel"
	camera.add_child(viewmodel)
	_weapons = WeaponCatalog.build_all()
	reset_weapons()


func reset_weapons() -> void:
	_mag_ammo.clear()
	_reserve_ammo.clear()
	_auto_mode.clear()
	for w in _weapons:
		_mag_ammo.append(w.mag_size)
		_reserve_ammo.append(int(round(float(w.reserve_ammo) * _reserve_mult)))
		_auto_mode.append(w.allow_auto)
	_current_index = 0
	_fire_cooldown = 0.0
	_is_reloading = false
	_reload_timer = 0.0
	_reload_stage = 0
	_bloom = 0.0
	_shot_counter = 0
	_equip(0)


func tick_weapon(delta: float, input: PlayerInput, player: PlayerController) -> void:
	if _weapons.is_empty():
		return
	_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	_bloom = maxf(0.0, _bloom - delta * 0.065)
	_handle_switch_input(input, player)

	if input.fire_mode_pressed:
		var cur: WeaponData = _weapons[_current_index]
		if cur.allow_auto:
			_auto_mode[_current_index] = not _auto_mode[_current_index]
			_emit_state()

	if input.reload_pressed and not _is_reloading:
		_start_reload()

	if _is_reloading:
		_tick_reload(delta)

	var is_auto: bool = _auto_mode[_current_index]
	var wants_fire: bool = input.firing if is_auto else (input.firing and not _trigger_was_held)
	_trigger_was_held = input.firing

	var can_fire: bool = (
		wants_fire
		and not _is_reloading
		and not player.is_sprinting_now
		and not player.health.is_healing
	)
	if can_fire:
		_try_fire(player)

	var prog: float = 0.0
	if _is_reloading:
		var dur: float = _weapons[_current_index].reload_time
		prog = clampf(1.0 - _reload_timer / maxf(dur, 0.1), 0.0, 1.0)
	viewmodel.set_reload_state(_is_reloading, prog)
	viewmodel.update_motion(
		delta,
		player.ads_factor,
		player.is_sprinting_now,
		player.speed_ratio,
		input.look_delta,
		player.wall_pullback,
		input.lean_axis,
		int(player.stance)
	)


func configure_loadout(
	primary_id: StringName,
	sidearm_id: StringName,
	reserve_mult: float,
	ads_fov_delta: float,
	base_fov: float
) -> void:
	_reserve_mult = clampf(reserve_mult, 0.5, 2.5)
	_ads_fov_delta = clampf(ads_fov_delta, -20.0, 10.0)
	_base_fov = base_fov
	_weapons = [WeaponCatalog.get_by_id(primary_id), WeaponCatalog.get_by_id(sidearm_id)]
	reset_weapons()


func get_target_fov() -> float:
	if _weapons.is_empty():
		return _base_fov
	var w: WeaponData = _weapons[_current_index]
	var delta_fov: float = _ads_fov_delta if not w.is_pistol else 0.0
	var ads_fov: float = w.ads_fov + delta_fov
	return lerpf(_base_fov, maxf(30.0, ads_fov), _current_ads_hint())


func get_crosshair_spread() -> float:
	if _weapons.is_empty():
		return 0.02
	var w: WeaponData = _weapons[_current_index]
	return lerpf(w.hip_spread, w.ads_spread, _current_ads_hint()) + _bloom


func equip_weapon_by_id(weapon_id: StringName) -> void:
	var data: WeaponData = WeaponCatalog.get_by_id(weapon_id)
	viewmodel.rebuild_for_weapon(data)


func get_current_weapon() -> WeaponData:
	return _weapons[_current_index]


func get_reload_state() -> Dictionary:
	var prog: float = get_reload_progress()
	return {"active": _is_reloading, "progress": prog}


func is_reloading() -> bool:
	return _is_reloading


func get_reload_progress() -> float:
	if _is_reloading and not _weapons.is_empty():
		var dur: float = maxf(_weapons[_current_index].reload_time, 0.1)
		return clampf(1.0 - _reload_timer / dur, 0.0, 1.0)
	return 0.0


func equip_weapon(index: int) -> void:
	_is_reloading = false
	_equip(index)


func _current_ads_hint() -> float:
	var p: PlayerController = get_parent() as PlayerController
	return p.ads_factor if p != null else 0.0


func _handle_switch_input(input: PlayerInput, player: PlayerController) -> void:
	var next_idx: int = -1
	if input.switch_weapon_slot >= 0 and input.switch_weapon_slot < _weapons.size():
		next_idx = input.switch_weapon_slot
	elif input.cycle_weapon_pressed:
		next_idx = (_current_index + 1) % _weapons.size()
	if next_idx >= 0 and next_idx != _current_index:
		_is_reloading = false
		_equip(next_idx)
		player.set_sound_key(_weapons[_current_index].sound_key)


func _equip(index: int) -> void:
	_current_index = clampi(index, 0, _weapons.size() - 1)
	var data: WeaponData = _weapons[_current_index]
	viewmodel.rebuild_for_weapon(data)
	var p: PlayerController = get_parent() as PlayerController
	if p != null:
		p.set_sound_key(data.sound_key)
	_emit_state()


func _try_fire(player: PlayerController) -> void:
	if _fire_cooldown > 0.0:
		return
	var data: WeaponData = _weapons[_current_index]
	if _mag_ammo[_current_index] <= 0:
		_fire_cooldown = 0.25
		EventBus.dry_fire_triggered.emit()
		if _reserve_ammo[_current_index] > 0:
			_start_reload()
		return

	_mag_ammo[_current_index] -= 1
	_fire_cooldown = data.fire_interval
	_shot_counter += 1

	var cam: Camera3D = player.camera_rig.camera
	var forward: Vector3 = -cam.global_transform.basis.z
	var spread: float = lerpf(data.hip_spread, data.ads_spread, player.ads_factor) + _bloom
	if player.is_moving:
		spread += 0.012 * player.speed_ratio
	if player.stance == PlayerController.Stance.PRONE:
		spread *= 0.55
	var dir: Vector3 = (
		(
			forward
			+ cam.global_transform.basis.x * randf_range(-spread, spread)
			+ cam.global_transform.basis.y * randf_range(-spread, spread)
		)
		. normalized()
	)

	var muzzle_pos: Vector3 = viewmodel.muzzle_point.global_position
	var shot_origin: Vector3 = cam.global_position + forward * 0.45
	var show_tracer: bool = (_shot_counter % maxi(1, data.tracer_every)) == 0
	var proj: Projectile = _projectile_pool.acquire() as Projectile
	if proj != null:
		_shot_targets.clear()
		var raw_targets: Variant = _targets_provider.call()
		if raw_targets is Array:
			for item in raw_targets:
				if item is Node3D:
					_shot_targets.append(item as Node3D)
		proj.launch(shot_origin, dir, data, show_tracer, player, _shot_targets, muzzle_pos)

	if _effects != null:
		_effects.spawn_muzzle_flash(muzzle_pos, 0.85 if data.is_pistol else 1.25)
		_effects.spawn_muzzle_smoke(muzzle_pos, forward)
		_effects.spawn_casing(
			viewmodel.ejection_point.global_position,
			cam.global_transform.basis.x,
			cam.global_transform.basis.y
		)

	var recoil_scale: float = 0.72 if player.ads_factor > 0.5 else 1.0
	if player.stance == PlayerController.Stance.CROUCH:
		recoil_scale *= 0.80
	elif player.stance == PlayerController.Stance.PRONE:
		recoil_scale *= 0.58
	player.camera_rig.add_recoil(
		data.recoil_pitch * recoil_scale,
		randf_range(-data.recoil_yaw, data.recoil_yaw) * recoil_scale
	)
	player.camera_rig.add_shot_fov_punch(-1.15 if not data.is_pistol else -0.65)
	viewmodel.trigger_shot_kick()
	_bloom = minf(0.045, _bloom + 0.008)

	EventBus.weapon_fired.emit(player, muzzle_pos, dir)
	EventBus.noise_emitted.emit(player.global_position, data.loudness, player)
	_emit_state()


func _start_reload() -> void:
	var data: WeaponData = _weapons[_current_index]
	if _mag_ammo[_current_index] >= data.mag_size or _reserve_ammo[_current_index] <= 0:
		return
	_is_reloading = true
	_reload_timer = data.reload_time
	_reload_stage = 0
	EventBus.reload_stage_sound.emit(&"mag_out")
	_emit_state()


func _tick_reload(delta: float) -> void:
	var data: WeaponData = _weapons[_current_index]
	_reload_timer -= delta
	var ratio: float = 1.0 - _reload_timer / maxf(data.reload_time, 0.1)
	if _reload_stage == 0 and ratio >= 0.38:
		_reload_stage = 1
		EventBus.reload_stage_sound.emit(&"mag_in")
		var p1: PlayerController = get_parent() as PlayerController
		if p1 != null and p1.camera_rig != null:
			p1.camera_rig.add_reload_nod(-0.016)
	elif _reload_stage == 1 and ratio >= 0.72:
		_reload_stage = 2
		EventBus.reload_stage_sound.emit(&"bolt")
		var p2: PlayerController = get_parent() as PlayerController
		if p2 != null and p2.camera_rig != null:
			p2.camera_rig.add_reload_nod(0.022)

	if _reload_timer <= 0.0:
		var need: int = data.mag_size - _mag_ammo[_current_index]
		var taken: int = mini(need, _reserve_ammo[_current_index])
		_mag_ammo[_current_index] += taken
		_reserve_ammo[_current_index] -= taken
		_is_reloading = false
		_emit_state()


func _emit_state() -> void:
	var data: WeaponData = _weapons[_current_index]
	var mode_str: String = "AUTO" if _auto_mode[_current_index] else "SEMI"
	EventBus.weapon_state_changed.emit(
		data.display_name,
		_mag_ammo[_current_index],
		_reserve_ammo[_current_index],
		mode_str,
		_is_reloading
	)
