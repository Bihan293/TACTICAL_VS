class_name AudioDirector
extends Node3D

## Spatialized 3D + 2D pooled audio playback driven entirely by EventBus.
## Zero AudioStreamPlayer nodes are allocated or freed during combat.

const POOL_3D_SIZE: int = 20
const POOL_2D_SIZE: int = 8

var muted: bool = false

var _bank: Dictionary = {}
var _players_3d: Array[AudioStreamPlayer3D] = []
var _players_2d: Array[AudioStreamPlayer] = []
var _idx_3d: int = 0
var _idx_2d: int = 0
var _listener_ref: Node3D = null


func _ready() -> void:
	_bank = ProceduralAudio.build_bank()
	for _i in range(POOL_3D_SIZE):
		var p3d: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p3d.max_distance = 140.0
		p3d.unit_size = 10.0
		p3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p3d)
		_players_3d.append(p3d)
	for _i in range(POOL_2D_SIZE):
		var p2d: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(p2d)
		_players_2d.append(p2d)
	_connect_events()


func set_listener_ref(node: Node3D) -> void:
	_listener_ref = node


func set_muted(value: bool) -> void:
	muted = value
	AudioServer.set_bus_mute(0, muted)


func play_whistle_at(position: Vector3) -> void:
	play_3d(&"artillery_whistle", position, 4.0, 1.0)


func play_ricochet_at(position: Vector3) -> void:
	play_3d(&"ricochet", position, -3.0, randf_range(0.88, 1.18))


func play_3d(key: StringName, position: Vector3, volume_db: float, pitch: float) -> void:
	if muted or not _bank.has(key) or _players_3d.is_empty():
		return
	var player: AudioStreamPlayer3D = _players_3d[_idx_3d]
	_idx_3d = (_idx_3d + 1) % _players_3d.size()
	player.global_position = position
	player.stream = _bank[key] as AudioStream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


func play_2d(key: StringName, volume_db: float, pitch: float) -> void:
	if muted or not _bank.has(key) or _players_2d.is_empty():
		return
	var player: AudioStreamPlayer = _players_2d[_idx_2d]
	_idx_2d = (_idx_2d + 1) % _players_2d.size()
	player.stream = _bank[key] as AudioStream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


func _connect_events() -> void:
	EventBus.weapon_fired.connect(_on_weapon_fired)
	EventBus.bullet_impact.connect(_on_bullet_impact)
	EventBus.hit_confirmed.connect(_on_hit_confirmed)
	EventBus.projectile_passed_near.connect(_on_projectile_passed_near)
	EventBus.footstep_emitted.connect(_on_footstep_emitted)
	EventBus.explosion_occurred.connect(_on_explosion_occurred)
	EventBus.reload_stage_sound.connect(_on_reload_stage_sound)
	EventBus.dry_fire_triggered.connect(_on_dry_fire)
	EventBus.sector_ownership_changed.connect(_on_sector_ownership_changed)


func _on_weapon_fired(shooter: Node3D, muzzle_position: Vector3, _direction: Vector3) -> void:
	var key: StringName = &"shot_rifle"
	var vol: float = 0.0
	if shooter != null and shooter.has_method("get_sound_key"):
		key = shooter.call("get_sound_key") as StringName
	if shooter != null and shooter.is_in_group(Game.GROUP_PLAYER):
		play_2d(key, vol - 1.5, randf_range(0.95, 1.05))
		return
	play_3d(key, muzzle_position, 2.5, randf_range(0.90, 1.08))


func _on_bullet_impact(position: Vector3, _normal: Vector3, surface: StringName) -> void:
	var key: StringName = &"impact_concrete"
	match surface:
		Game.SURFACE_METAL:
			key = &"impact_metal"
		Game.SURFACE_WOOD, Game.SURFACE_SAND:
			key = &"impact_wood"
		Game.SURFACE_FLESH:
			key = &"impact_flesh"
	play_3d(key, position, -4.0, randf_range(0.88, 1.15))


func _on_hit_confirmed(is_kill: bool, is_headshot: bool) -> void:
	if is_kill:
		play_2d(&"kill_confirm", 0.5, 1.24 if is_headshot else 1.0)
		if is_headshot:
			play_2d(&"impact_metal", -7.0, 1.75)
		return
	play_2d(&"hitmarker", -3.0 if is_headshot else -4.5, 1.38 if is_headshot else 1.0)


func _on_projectile_passed_near(target: Node3D, intensity: float, _world_pos: Vector3) -> void:
	if target != _listener_ref:
		return
	var vol: float = lerpf(-10.0, 1.5, clampf(intensity, 0.0, 1.0))
	play_2d(&"crack", vol, randf_range(0.90, 1.16))


func _on_footstep_emitted(
	position: Vector3, surface: StringName, is_player: bool, intensity: float
) -> void:
	var pitch_base: float = 1.0
	var vol_bias: float = 0.0
	if surface == Game.SURFACE_METAL:
		pitch_base = 1.24
		vol_bias = 2.0
	elif surface == Game.SURFACE_SAND:
		pitch_base = 0.80
		vol_bias = -2.5
	elif surface == Game.SURFACE_WOOD:
		pitch_base = 0.92
	var vol: float = lerpf(-18.0, -6.5, clampf(intensity, 0.0, 1.0)) + vol_bias
	var pitch: float = pitch_base * randf_range(0.88, 1.10)
	if is_player:
		play_2d(&"footstep", vol, pitch)
		return
	play_3d(&"footstep", position, vol + 4.0, pitch)


func _on_explosion_occurred(position: Vector3, _radius: float) -> void:
	play_3d(&"explosion", position, 8.0, randf_range(0.92, 1.06))


func _on_reload_stage_sound(stage: StringName) -> void:
	match stage:
		&"mag_out":
			play_2d(&"reload_out", -5.0, randf_range(0.96, 1.04))
		&"mag_in":
			play_2d(&"reload_in", -4.0, randf_range(0.96, 1.04))
		&"bolt":
			play_2d(&"reload_bolt", -2.5, randf_range(0.96, 1.04))


func _on_dry_fire() -> void:
	play_2d(&"dry_fire", -4.0, 1.0)


func _on_sector_ownership_changed(
	_sector_id: String, owner: int, contested: bool, _progress: float
) -> void:
	if contested:
		return
	if owner == Game.SectorOwner.BLUE:
		play_2d(&"kill_confirm", -4.0, 1.32)
	elif owner == Game.SectorOwner.RED:
		play_2d(&"dry_fire", -2.0, 0.65)
