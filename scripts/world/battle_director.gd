class_name BattleDirector
extends Node

## Manages CONQUEST (300v300 tickets, sectors A/B/C ownership & bleed),
## SKIRMISH (120v120 respawn firefight) and DEFENSE (3 escalating waves),
## K/D/A/score tracking for player & bots, assists and artillery barrages.

const ARTILLERY_COOLDOWN: float = 26.0
const ARTILLERY_SHELLS: int = 3
const ARTILLERY_RADIUS: float = 14.0
const DEFENSE_WAVES: int = 3
const CONQUEST_TICKETS: int = 300
const SKIRMISH_TICKETS: int = 120
const DEFENSE_BLUE_TICKETS: int = 150
const BLEED_INTERVAL: float = 2.0

var match_state: Game.MatchState = Game.MatchState.ACTIVE
var kills: int = 0
var deaths: int = 0
var assists: int = 0
var score: int = 0
var captures: int = 0
var headshots: int = 0
var blue_tickets: int = CONQUEST_TICKETS
var red_tickets: int = CONQUEST_TICKETS
var elapsed_sec: float = 0.0
var artillery_cooldown: float = 0.0
var wave: int = 1
var sectors: Array[Dictionary] = []

var _bot_director: BotDirector
var _player: PlayerController
var _grenades: GrenadeSystem
var _audio: AudioDirector
var _world_builder: WorldBuilder
var _mode: MatchConfig.GameMode = MatchConfig.GameMode.CONQUEST
var _pending_shells: Array[Dictionary] = []
var _last_alive_reported: int = -1
var _last_arty_reported: bool = false
var _sector_tick: float = 0.0
var _bleed_accum: float = 0.0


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
		_tick_sectors(0.25)
		_check_objective_updates()


func setup(
	bot_director: BotDirector,
	player: PlayerController,
	grenades: GrenadeSystem,
	audio: AudioDirector,
	world_builder: WorldBuilder = null
) -> void:
	_bot_director = bot_director
	_player = player
	_grenades = grenades
	_audio = audio
	_world_builder = world_builder
	if _bot_director != null:
		_bot_director.bind_battle_hooks(get_sector_states, can_team_respawn)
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
		var init_owner: int = int(s.get("initial_owner", Game.SectorOwner.NEUTRAL))
		(
			sectors
			. append(
				{
					"id": str(s["id"]),
					"label": str(s["label"]),
					"pos": s["pos"] as Vector3,
					"radius": float(s["radius"]),
					"progress": 1.0 if init_owner == Game.SectorOwner.BLUE else 0.0,
					"owner": init_owner,
					"contested": false,
				}
			)
		)
	reset_match()


func reset_match() -> void:
	var prev: int = match_state
	match_state = Game.MatchState.ACTIVE
	kills = 0
	deaths = 0
	assists = 0
	score = 0
	captures = 0
	headshots = 0
	elapsed_sec = 0.0
	artillery_cooldown = 0.0
	wave = 1
	_bleed_accum = 0.0
	_pending_shells.clear()
	_last_alive_reported = -1
	_last_arty_reported = false
	if _mode == MatchConfig.GameMode.SKIRMISH:
		blue_tickets = SKIRMISH_TICKETS
		red_tickets = SKIRMISH_TICKETS
	elif _mode == MatchConfig.GameMode.DEFENSE:
		blue_tickets = DEFENSE_BLUE_TICKETS
		red_tickets = 90
	else:
		blue_tickets = CONQUEST_TICKETS
		red_tickets = CONQUEST_TICKETS
	for s in sectors:
		s["progress"] = 0.0
		s["owner"] = Game.SectorOwner.NEUTRAL
		s["contested"] = false
		if _world_builder != null:
			_world_builder.set_sector_flag_owner(str(s["id"]), Game.SectorOwner.NEUTRAL, false)
		EventBus.sector_ownership_changed.emit(str(s["id"]), Game.SectorOwner.NEUTRAL, false, 0.0)
	if _bot_director != null:
		_bot_director.respawn_enabled = true
		_bot_director.set_sector_objectives(sectors)
	EventBus.game_state_changed.emit(prev, match_state)
	EventBus.tickets_updated.emit(blue_tickets, red_tickets)
	_check_objective_updates()


func get_sector_states() -> Dictionary:
	var out: Dictionary = {}
	for s in sectors:
		out[str(s["id"])] = {
			"owner": int(s["owner"]),
			"contested": bool(s["contested"]),
			"progress": float(s["progress"]),
			"pos": s["pos"] as Vector3,
			"label": str(s["label"]),
		}
	return out


func can_team_respawn(team: int) -> bool:
	if match_state != Game.MatchState.ACTIVE:
		return false
	if team == Game.SectorOwner.BLUE:
		return blue_tickets > 0
	return red_tickets > 0


func get_player_stats_row(role_short: String) -> Dictionary:
	return {
		"name": "YOU",
		"role": role_short,
		"kills": kills,
		"deaths": deaths,
		"assists": assists,
		"score": score,
		"captures": captures,
		"alive": _player != null and not _player.health.is_dead,
		"is_player": true,
	}


func request_artillery(center: Vector3, radius: float) -> void:
	if match_state != Game.MatchState.ACTIVE or artillery_cooldown > 0.0:
		return
	artillery_cooldown = ARTILLERY_COOLDOWN
	EventBus.hud_message_requested.emit("ARTILLERY INBOUND!", 2.8)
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
	var blue_owned: int = 0
	var red_owned: int = 0
	var player_sec_hit: bool = false
	var parts: PackedStringArray = PackedStringArray()
	for s in sectors:
		var sid: String = str(s["id"])
		var pos: Vector3 = s["pos"] as Vector3
		var rad: float = float(s["radius"])
		var blue_in: Array[Node3D] = _count_blue_in_sector(pos, rad)
		var red_in: Array[Node3D] = _count_red_in_sector(pos, rad)
		var prev_owner: int = int(s["owner"])
		var prev_contested: bool = bool(s["contested"])
		var contested: bool = blue_in.size() > 0 and red_in.size() > 0
		var prog: float = float(s["progress"])
		if not contested:
			if blue_in.size() > 0:
				prog = clampf(prog + dt * (0.14 + float(blue_in.size()) * 0.06), -1.0, 1.0)
			elif red_in.size() > 0:
				prog = clampf(prog - dt * (0.14 + float(red_in.size()) * 0.06), -1.0, 1.0)
		var new_owner: int = prev_owner
		if prog >= 1.0 and prev_owner != Game.SectorOwner.BLUE:
			new_owner = Game.SectorOwner.BLUE
			_reward_capture(blue_in, sid, true)
		elif prog <= -1.0 and prev_owner != Game.SectorOwner.RED:
			new_owner = Game.SectorOwner.RED
			_reward_capture(red_in, sid, false)
		elif absf(prog) < 0.08 and prev_owner != Game.SectorOwner.NEUTRAL:
			new_owner = Game.SectorOwner.NEUTRAL
		s["progress"] = prog
		s["owner"] = new_owner
		s["contested"] = contested
		if new_owner == Game.SectorOwner.BLUE:
			blue_owned += 1
			parts.append("[%s:B]" % sid)
		elif new_owner == Game.SectorOwner.RED:
			red_owned += 1
			parts.append("[%s:R]" % sid)
		else:
			parts.append("%s:%d%%" % [sid, int(round(absf(prog) * 100.0))])
		if _player != null and not _player.health.is_dead:
			if _player.global_position.distance_to(pos) <= rad:
				player_sec_hit = true
				EventBus.player_sector_updated.emit(
					true, sid, str(s["label"]), prog, new_owner, contested
				)
		if new_owner != prev_owner or contested != prev_contested:
			if _world_builder != null:
				_world_builder.set_sector_flag_owner(sid, new_owner, contested)
			EventBus.sector_ownership_changed.emit(sid, new_owner, contested, prog)
			_bot_director.set_sector_objectives(sectors)

	if not player_sec_hit:
		EventBus.player_sector_updated.emit(false, "", "", 0.0, Game.SectorOwner.NEUTRAL, false)
	EventBus.sector_status_updated.emit(" ".join(parts), blue_owned, sectors.size())
	_tick_ticket_bleed(dt, blue_owned, red_owned)


func _tick_ticket_bleed(dt: float, blue_owned: int, red_owned: int) -> void:
	if _mode != MatchConfig.GameMode.CONQUEST:
		return
	_bleed_accum += dt
	if _bleed_accum < BLEED_INTERVAL:
		return
	_bleed_accum = 0.0
	if blue_owned > red_owned:
		red_tickets = maxi(0, red_tickets - (blue_owned - red_owned) * 2)
		EventBus.tickets_updated.emit(blue_tickets, red_tickets)
	elif red_owned > blue_owned:
		blue_tickets = maxi(0, blue_tickets - (red_owned - blue_owned) * 2)
		EventBus.tickets_updated.emit(blue_tickets, red_tickets)
	_check_ticket_victory()


func _reward_capture(actors: Array[Node3D], sid: String, by_blue: bool) -> void:
	var msg: String = "SECTOR %s SECURED!" % sid if by_blue else "SECTOR %s LOST!" % sid
	EventBus.hud_message_requested.emit(msg, 2.5)
	EventBus.radio_callout_emitted.emit(msg)
	for a in actors:
		if a == _player:
			captures += 1
			score += 100
		elif a is BotAgent:
			var bot: BotAgent = a as BotAgent
			bot.captures += 1
			bot.score += 100


func _count_blue_in_sector(pos: Vector3, rad: float) -> Array[Node3D]:
	var arr: Array[Node3D] = []
	var p_alive: bool = _player != null and not _player.health.is_dead
	if p_alive and _player.global_position.distance_to(pos) <= rad:
		arr.append(_player)
	for a in _bot_director.allies:
		if is_instance_valid(a) and not a.is_dead and a.global_position.distance_to(pos) <= rad:
			arr.append(a)
	return arr


func _count_red_in_sector(pos: Vector3, rad: float) -> Array[Node3D]:
	var arr: Array[Node3D] = []
	for b in _bot_director.bots:
		if is_instance_valid(b) and not b.is_dead and b.global_position.distance_to(pos) <= rad:
			arr.append(b)
	return arr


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
		score += 40


func _on_actor_died(actor: Node3D, killer: Node3D) -> void:
	if match_state != Game.MatchState.ACTIVE:
		return
	if killer == _player and actor != _player:
		kills += 1
		score += 50
	elif killer is BotAgent and killer != actor:
		var kb: BotAgent = killer as BotAgent
		kb.kills += 1
		kb.score += 50

	if actor is BotAgent:
		var victim_bot: BotAgent = actor as BotAgent
		var assisters: Array[Node3D] = victim_bot.consume_recent_assisters(killer)
		for ast in assisters:
			if ast == _player:
				assists += 1
				score += 25
			elif ast is BotAgent:
				var ab: BotAgent = ast as BotAgent
				ab.assists += 1
				ab.score += 25
		_emit_kill_feed(killer, victim_bot.display_name, victim_bot.last_killed_by_headshot)
	elif actor == _player:
		_emit_kill_feed(killer, "YOU", false)

	if actor == _player:
		deaths += 1
		blue_tickets = maxi(0, blue_tickets - 1)
		EventBus.tickets_updated.emit(blue_tickets, red_tickets)
		if blue_tickets <= 0:
			_end_match(false)
		return

	if actor != null and actor.is_in_group(Game.GROUP_ALLY):
		blue_tickets = maxi(0, blue_tickets - 1)
		EventBus.tickets_updated.emit(blue_tickets, red_tickets)
		_check_ticket_victory()
	elif actor != null and actor.is_in_group(Game.GROUP_ENEMY):
		red_tickets = maxi(0, red_tickets - 1)
		EventBus.tickets_updated.emit(blue_tickets, red_tickets)
		if _mode == MatchConfig.GameMode.DEFENSE and red_tickets <= 0 and wave < DEFENSE_WAVES:
			wave += 1
			red_tickets = 90
			EventBus.hud_message_requested.emit("WAVE %d/%d!" % [wave, DEFENSE_WAVES], 2.5)
			EventBus.radio_callout_emitted.emit("Alert: enemy reinforcements wave %d!" % wave)
			if _bot_director != null:
				_bot_director.respawn_enemies_only()
			EventBus.tickets_updated.emit(blue_tickets, red_tickets)
			return
		_check_ticket_victory()


func _emit_kill_feed(killer: Node3D, victim_name: String, is_headshot: bool) -> void:
	var k_name: String = "BLAST"
	var w_tag: String = "FRAG"
	var k_blue: bool = false
	if killer == _player:
		k_name = "YOU"
		k_blue = true
		if _player != null and _player.weapon_system != null:
			var cur_w: WeaponData = _player.weapon_system.call("get_current_weapon") as WeaponData
			if cur_w != null:
				w_tag = cur_w.display_name.split(" ")[0]
	elif killer is BotAgent:
		var kb: BotAgent = killer as BotAgent
		k_name = kb.display_name
		w_tag = kb.get_weapon_tag()
		k_blue = kb.team == BotAgent.Team.ALLY
	EventBus.kill_feed_emitted.emit(k_name, victim_name, w_tag, is_headshot, k_blue)


func _check_ticket_victory() -> void:
	if match_state != Game.MatchState.ACTIVE:
		return
	if red_tickets <= 0:
		_end_match(true)
	elif blue_tickets <= 0:
		_end_match(false)


func _end_match(victory: bool) -> void:
	var prev: int = match_state
	match_state = Game.MatchState.VICTORY if victory else Game.MatchState.DEFEAT
	if _bot_director != null:
		_bot_director.respawn_enabled = false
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
		var phase_txt: String = "CONQUEST"
		if _mode == MatchConfig.GameMode.SKIRMISH:
			phase_txt = "SKIRMISH"
		elif _mode == MatchConfig.GameMode.DEFENSE:
			phase_txt = "WAVE %d/%d" % [wave, DEFENSE_WAVES]
		EventBus.objective_updated.emit(alive, _bot_director.total_count(), phase_txt, arty_ready)
