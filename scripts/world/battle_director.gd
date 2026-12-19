class_name BattleDirector
extends Node

## Manages Skirmish, Assault (3-sector capture A/B/C) and Defense (3 waves)
## game modes, artillery barrage timing, kills/headshots and match outcome.

const ARTILLERY_COOLDOWN: float = 26.0
const ARTILLERY_SHELLS: int = 3
const ARTILLERY_RADIUS: float = 12.0
const DEFENSE_WAVES: int = 3

var match_state: Game.MatchState = Game.MatchState.ACTIVE
var kills: int = 0
var headshots: int = 0
var elapsed_sec: float = 0.0
var artillery_cooldown: float = 0.0
var wave: int = 1
var sectors: Array[Dictionary] = []

var _bot_director: BotDirector
var _player: PlayerController
var _grenades: GrenadeSystem
var _audio: AudioDirector
var _mode: MatchConfig.GameMode = MatchConfig.GameMode.ASSAULT
var _pending_shells: Array[Dictionary] = []
var _last_alive_reported: int = -1
var _last_arty_reported: bool = false
var _sector_tick: float = 0.0


func _process(delta: float) -> void:
	if match_state != Game.MatchState.ACTIVE:
		return
	elapsed_sec += delta
	if artillery_cooldown > 0.0:
		artillery_cooldown = maxf(0.0, artillery_cooldown - delta)
	_tick_artillery_shells(delta)
	_sector_tick += delta
	if _sector_tick >= 0.25:
		_sector_tick = 0.0
		if _mode == MatchConfig.GameMode.ASSAULT:
			_tick_sectors(0.25)
		_check_objective_updates()


func setup(
	bot_director: BotDirector,
	player: PlayerController,
	grenades: GrenadeSystem,
	audio: AudioDirector
) -> void:
	_bot_director = bot_director
	_player = player
	_grenades = grenades
	_audio = audio
	if not EventBus.actor_died.is_connected(_on_actor_died):
		EventBus.actor_died.connect(_on_actor_died)
	if not EventBus.hit_confirmed.is_connected(_on_hit_confirmed):
		EventBus.hit_confirmed.connect(_on_hit_confirmed)
	if not EventBus.artillery_strike_requested.is_connected(request_artillery):
		EventBus.artillery_strike_requested.connect(request_artillery)


func configure_match(mode: MatchConfig.GameMode, map_def: Dictionary) -> void:
	_mode = mode
	sectors.clear()
	var raw_sectors: Array = map_def.get("sectors", []) as Array
	for item in raw_sectors:
		var s: Dictionary = item as Dictionary
		(
			sectors
			. append(
				{
					"id": str(s["id"]),
					"label": str(s["label"]),
					"pos": s["pos"] as Vector3,
					"radius": float(s["radius"]),
					"progress": 0.0,
					"captured": false,
				}
			)
		)
	reset_match()


func reset_match() -> void:
	var prev: int = match_state
	match_state = Game.MatchState.ACTIVE
	kills = 0
	headshots = 0
	elapsed_sec = 0.0
	artillery_cooldown = 0.0
	wave = 1
	_pending_shells.clear()
	_last_alive_reported = -1
	_last_arty_reported = false
	for s in sectors:
		s["progress"] = 0.0
		s["captured"] = false
	EventBus.game_state_changed.emit(prev, match_state)
	_check_objective_updates()


func request_artillery(center: Vector3, radius: float) -> void:
	if match_state != Game.MatchState.ACTIVE or artillery_cooldown > 0.0:
		return
	artillery_cooldown = ARTILLERY_COOLDOWN
	EventBus.hud_message_requested.emit("Артподдержка на подлёте!", 2.8)
	EventBus.radio_callout_emitted.emit("HQ: fire mission inbound, danger close!")
	if _audio != null:
		_audio.play_whistle_at(center + Vector3(0.0, 14.0, 0.0))
	for i in range(ARTILLERY_SHELLS):
		var off: Vector3 = Vector3(
			randf_range(-radius * 0.45, radius * 0.45),
			0.0,
			randf_range(-radius * 0.45, radius * 0.45)
		)
		_pending_shells.append(
			{"pos": center + off, "radius": radius * 0.85, "delay": 1.35 + float(i) * 0.65}
		)


func _tick_sectors(dt: float) -> void:
	if _player == null or _bot_director == null:
		return
	var captured_count: int = 0
	var parts: PackedStringArray = PackedStringArray()
	for s in sectors:
		var pos: Vector3 = s["pos"] as Vector3
		var rad: float = float(s["radius"])
		var player_in: bool = (
			not _player.health.is_dead and _player.global_position.distance_to(pos) <= rad
		)
		var enemy_in: bool = false
		for b in _bot_director.bots:
			if is_instance_valid(b) and not b.is_dead and b.global_position.distance_to(pos) <= rad:
				enemy_in = true
				break
		if not bool(s["captured"]):
			var prog: float = float(s["progress"])
			if player_in and not enemy_in:
				prog = minf(1.0, prog + dt * 0.24)
				if prog >= 1.0:
					s["captured"] = true
					EventBus.hud_message_requested.emit("Сектор %s захвачен!" % str(s["id"]), 2.6)
					EventBus.radio_callout_emitted.emit("Sector %s secured!" % str(s["id"]))
			s["progress"] = prog
		if bool(s["captured"]):
			captured_count += 1
			parts.append("[%s*]" % str(s["id"]))
		else:
			parts.append("%s:%d%%" % [str(s["id"]), int(round(float(s["progress"]) * 100.0))])
	EventBus.sector_status_updated.emit(" ".join(parts), captured_count, sectors.size())
	if captured_count >= sectors.size() and not sectors.is_empty():
		_end_match(true)


func _tick_artillery_shells(delta: float) -> void:
	var i: int = _pending_shells.size() - 1
	while i >= 0:
		var shell: Dictionary = _pending_shells[i]
		var delay: float = float(shell["delay"]) - delta
		if delay <= 0.0:
			if _grenades != null:
				_grenades.detonate_blast(
					shell["pos"] as Vector3, float(shell["radius"]), 155.0, _player
				)
			_pending_shells.remove_at(i)
		else:
			shell["delay"] = delay
		i -= 1


func _on_hit_confirmed(is_kill: bool, is_headshot: bool) -> void:
	if is_kill and is_headshot:
		headshots += 1


func _on_actor_died(actor: Node3D, _killer: Node3D) -> void:
	if match_state != Game.MatchState.ACTIVE:
		return
	if actor == _player:
		_end_match(false)
		return
	if actor != null and actor.is_in_group(Game.GROUP_ENEMY):
		kills += 1
		if _bot_director != null and _bot_director.alive_count() <= 0:
			if _mode == MatchConfig.GameMode.DEFENSE and wave < DEFENSE_WAVES:
				wave += 1
				EventBus.hud_message_requested.emit("Волна %d/%d!" % [wave, DEFENSE_WAVES], 2.5)
				EventBus.radio_callout_emitted.emit("Alert: enemy reinforcements wave %d!" % wave)
				_bot_director.respawn_enemies_only()
				return
			_end_match(true)


func _end_match(victory: bool) -> void:
	var prev: int = match_state
	match_state = Game.MatchState.VICTORY if victory else Game.MatchState.DEFEAT
	EventBus.game_state_changed.emit(prev, match_state)
	EventBus.match_ended.emit(victory, kills, headshots, elapsed_sec)


func _check_objective_updates() -> void:
	if _bot_director == null:
		return
	var alive: int = _bot_director.alive_count()
	var arty_ready: bool = artillery_cooldown <= 0.0
	if alive != _last_alive_reported or arty_ready != _last_arty_reported:
		_last_alive_reported = alive
		_last_arty_reported = arty_ready
		var phase_txt: String = "ASSAULT SECTORS"
		if _mode == MatchConfig.GameMode.SKIRMISH:
			phase_txt = "SKIRMISH"
		elif _mode == MatchConfig.GameMode.DEFENSE:
			phase_txt = "WAVE %d/%d" % [wave, DEFENSE_WAVES]
		EventBus.objective_updated.emit(alive, _bot_director.total_count(), phase_txt, arty_ready)
