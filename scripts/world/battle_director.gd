class_name BattleDirector
extends Node

## Tracks match progression, kills/headshots, artillery barrage requests
## and Victory / Defeat transitions via EventBus.

const ARTILLERY_COOLDOWN: float = 28.0
const ARTILLERY_SHELLS: int = 3
const ARTILLERY_RADIUS: float = 12.0

var match_state: Game.MatchState = Game.MatchState.ACTIVE
var kills: int = 0
var headshots: int = 0
var elapsed_sec: float = 0.0
var artillery_cooldown: float = 0.0

var _bot_director: BotDirector
var _player: PlayerController
var _grenades: GrenadeSystem
var _audio: AudioDirector
var _pending_shells: Array[Dictionary] = []
var _last_alive_reported: int = -1
var _last_arty_reported: bool = false


func _process(delta: float) -> void:
	if match_state != Game.MatchState.ACTIVE:
		return
	elapsed_sec += delta
	if artillery_cooldown > 0.0:
		artillery_cooldown = maxf(0.0, artillery_cooldown - delta)
	_tick_artillery_shells(delta)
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
	EventBus.actor_died.connect(_on_actor_died)
	EventBus.hit_confirmed.connect(_on_hit_confirmed)
	EventBus.artillery_strike_requested.connect(request_artillery)
	reset_match()


func reset_match() -> void:
	var prev: int = match_state
	match_state = Game.MatchState.ACTIVE
	kills = 0
	headshots = 0
	elapsed_sec = 0.0
	artillery_cooldown = 0.0
	_pending_shells.clear()
	_last_alive_reported = -1
	_last_arty_reported = false
	EventBus.game_state_changed.emit(prev, match_state)
	_check_objective_updates()


func request_artillery(center: Vector3, radius: float) -> void:
	if match_state != Game.MatchState.ACTIVE or artillery_cooldown > 0.0:
		return
	artillery_cooldown = ARTILLERY_COOLDOWN
	EventBus.hud_message_requested.emit("Артподдержка на подлёте!", 2.8)
	if _audio != null:
		_audio.play_whistle_at(center + Vector3(0.0, 14.0, 0.0))
	for i in range(ARTILLERY_SHELLS):
		var offset: Vector3 = Vector3(
			randf_range(-radius * 0.45, radius * 0.45),
			0.0,
			randf_range(-radius * 0.45, radius * 0.45)
		)
		(
			_pending_shells
			. append(
				{
					"pos": center + offset,
					"radius": radius * 0.85,
					"delay": 1.35 + float(i) * 0.65,
				}
			)
		)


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
		var prev: int = match_state
		match_state = Game.MatchState.DEFEAT
		EventBus.game_state_changed.emit(prev, match_state)
		EventBus.match_ended.emit(false, kills, headshots, elapsed_sec)
		return
	if actor != null and actor.is_in_group(Game.GROUP_ENEMY):
		kills += 1
		if _bot_director != null and _bot_director.alive_count() <= 0:
			var prev_win: int = match_state
			match_state = Game.MatchState.VICTORY
			EventBus.game_state_changed.emit(prev_win, match_state)
			EventBus.match_ended.emit(true, kills, headshots, elapsed_sec)


func _check_objective_updates() -> void:
	if _bot_director == null:
		return
	var alive: int = _bot_director.alive_count()
	var arty_ready: bool = artillery_cooldown <= 0.0
	if alive != _last_alive_reported or arty_ready != _last_arty_reported:
		_last_alive_reported = alive
		_last_arty_reported = arty_ready
		EventBus.objective_updated.emit(
			alive, _bot_director.total_count(), "Зачистите блокпост КПП", arty_ready
		)
