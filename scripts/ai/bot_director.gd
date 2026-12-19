class_name BotDirector
extends Node3D

## Spawns Blue & Red GLB squads using fair SpawnSystem cover pools, staggers
## AI ticks across frames, continuously respawns dead bots in timed waves on
## HQ / uncontested owned sectors, directs bots to capture/defend sectors,
## and feeds live K/D/A scoreboard rows.

const WAVE_CHECK_INTERVAL: float = 1.0
const BOT_RESPAWN_DELAY: float = 6.5
const MIN_BOT_SPAWN_ENEMY_DIST: float = 20.0

const ALLY_NAMES: PackedStringArray = [
	"ALPHA-1", "ALPHA-2", "BRAVO-1", "BRAVO-2", "CHARLIE-1", "CHARLIE-2"
]
const ENEMY_NAMES: PackedStringArray = [
	"VIPER-1",
	"VIPER-2",
	"VIPER-3",
	"VIPER-4",
	"GHOST-1",
	"GHOST-2",
	"GHOST-3",
	"GHOST-4",
	"KESTREL-1",
	"KESTREL-2",
	"KESTREL-3",
	"KESTREL-4",
	"RAVEN-1",
	"RAVEN-2",
	"RAVEN-3",
	"RAVEN-4",
]

var bots: Array[BotAgent] = []
var allies: Array[BotAgent] = []
var respawn_enabled: bool = true

var _player_ref: PlayerController
var _cover_registry: CoverRegistry
var _projectile_pool: ObjectPool
var _smoke_registry: SmokeRegistry
var _spawn_system: SpawnSystem
var _map_def: Dictionary = {}
var _sector_states_provider: Callable
var _can_respawn_provider: Callable
var _callout_cooldown: float = 0.0
var _wave_timer: float = 0.0
var _objective_timer: float = 0.0
var _cached_sectors: Array[Dictionary] = []


func _process(delta: float) -> void:
	if _callout_cooldown > 0.0:
		_callout_cooldown = maxf(0.0, _callout_cooldown - delta)
	_wave_timer += delta
	if _wave_timer >= WAVE_CHECK_INTERVAL:
		_wave_timer = 0.0
		_process_respawn_wave()
	_objective_timer += delta
	if _objective_timer >= 2.2:
		_objective_timer = 0.0
		_refresh_squad_objectives()


func setup(
	cover_registry: CoverRegistry,
	player_ref: PlayerController,
	projectile_pool: ObjectPool,
	config: MatchConfig,
	map_def: Dictionary,
	smoke_registry: SmokeRegistry,
	spawn_system: SpawnSystem
) -> void:
	_cover_registry = cover_registry
	_player_ref = player_ref
	_projectile_pool = projectile_pool
	_smoke_registry = smoke_registry
	_spawn_system = spawn_system
	_map_def = map_def
	_clear_all()

	var use_shadows: bool = config.shadows_enabled()
	var dmg_scale: float = config.difficulty_damage_scale()
	var spread_scale: float = config.difficulty_spread_scale()
	var total_bots: int = maxi(1, config.enemy_count + config.ally_count)
	var pools: Dictionary = map_def.get("spawn_pools", {}) as Dictionary
	var red_pool: Array = pools.get("red_hq", []) as Array
	var blue_pool: Array = pools.get("blue_hq", []) as Array

	for i in range(config.enemy_count):
		var sp: Dictionary = _fallback_pool_entry(red_pool, i, Vector3(0.0, 0.08, -72.0), PI)
		var role_i: BotAgent.Role = _role_for_index(i)
		var bot: BotAgent = BotAgent.new()
		bot.name = "EnemyBot_%d" % i
		bot.configure_difficulty(dmg_scale, spread_scale, use_shadows)
		add_child(bot)
		var slot: float = float(i) * (Game.AI_TICK_INTERVAL / float(total_bots))
		bot.configure_identity(
			ENEMY_NAMES[i % ENEMY_NAMES.size()], _role_short(role_i), slot, _smoke_registry
		)
		bot.set_separation_provider(_compute_peer_separation)
		bot.setup(
			sp["pos"] as Vector3,
			role_i,
			BotAgent.Team.ENEMY,
			_cover_registry,
			_projectile_pool,
			_targets_for_team,
			float(sp["yaw"])
		)
		bots.append(bot)

	for j in range(config.ally_count):
		var asp: Dictionary = _fallback_pool_entry(blue_pool, j, Vector3(0.0, 0.08, 72.0), 0.0)
		var arole: BotAgent.Role = (
			BotAgent.Role.AUTORIFLE if (j % 2) == 1 else BotAgent.Role.RIFLEMAN
		)
		var ally: BotAgent = BotAgent.new()
		ally.name = "AllyBot_%d" % j
		ally.configure_difficulty(1.0, 1.0, use_shadows)
		add_child(ally)
		var slot_a: float = (
			float(config.enemy_count + j) * (Game.AI_TICK_INTERVAL / float(total_bots))
		)
		ally.configure_identity(
			ALLY_NAMES[j % ALLY_NAMES.size()], _role_short(arole), slot_a, _smoke_registry
		)
		ally.set_separation_provider(_compute_peer_separation)
		ally.setup(
			asp["pos"] as Vector3,
			arole,
			BotAgent.Team.ALLY,
			_cover_registry,
			_projectile_pool,
			_targets_for_team,
			float(asp["yaw"])
		)
		allies.append(ally)

	if not EventBus.noise_emitted.is_connected(_on_noise_emitted):
		EventBus.noise_emitted.connect(_on_noise_emitted)
	if not EventBus.actor_died.is_connected(_on_actor_died):
		EventBus.actor_died.connect(_on_actor_died)


func bind_battle_hooks(sector_states_cb: Callable, can_respawn_cb: Callable) -> void:
	_sector_states_provider = sector_states_cb
	_can_respawn_provider = can_respawn_cb


func set_sector_objectives(sectors: Array[Dictionary]) -> void:
	_cached_sectors = sectors
	_refresh_squad_objectives()


func reset_squad(clear_stats: bool = true) -> void:
	for bot in bots:
		if is_instance_valid(bot):
			bot.reset_bot(clear_stats)
	for ally in allies:
		if is_instance_valid(ally):
			ally.reset_bot(clear_stats)
	_refresh_squad_objectives()


func respawn_enemies_only() -> void:
	for bot in bots:
		if is_instance_valid(bot):
			_respawn_single_bot(bot)


func force_respawn_bot(bot: BotAgent) -> Vector3:
	if not is_instance_valid(bot):
		return Vector3.ZERO
	return _respawn_single_bot(bot)


func alive_count() -> int:
	var n: int = 0
	for bot in bots:
		if is_instance_valid(bot) and not bot.is_dead:
			n += 1
	return n


func ally_alive_count() -> int:
	var n: int = 0
	for ally in allies:
		if is_instance_valid(ally) and not ally.is_dead:
			n += 1
	return n


func total_count() -> int:
	return bots.size()


func get_alive_targets() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for bot in bots:
		if is_instance_valid(bot) and not bot.is_dead:
			result.append(bot)
	return result


func get_all_positions() -> Dictionary:
	var enemy_pos: Array[Vector3] = []
	var ally_pos: Array[Vector3] = []
	for b in bots:
		if is_instance_valid(b) and not b.is_dead:
			enemy_pos.append(b.global_position)
	for a in allies:
		if is_instance_valid(a) and not a.is_dead:
			ally_pos.append(a.global_position)
	return {"enemies": enemy_pos, "allies": ally_pos}


func get_scoreboard_rows(player_row: Dictionary) -> Dictionary:
	var blue: Array[Dictionary] = [player_row]
	var red: Array[Dictionary] = []
	for a in allies:
		if is_instance_valid(a):
			blue.append(_row_for_bot(a))
	for b in bots:
		if is_instance_valid(b):
			red.append(_row_for_bot(b))
	blue.sort_custom(_sort_rows)
	red.sort_custom(_sort_rows)
	return {"blue": blue, "red": red}


func _row_for_bot(bot: BotAgent) -> Dictionary:
	return {
		"name": bot.display_name,
		"role": bot.role_label,
		"kills": bot.kills,
		"deaths": bot.deaths,
		"assists": bot.assists,
		"score": bot.score,
		"captures": bot.captures,
		"alive": not bot.is_dead,
		"is_player": false,
	}


func _sort_rows(a: Dictionary, b: Dictionary) -> bool:
	var sa: int = int(a["score"])
	var sb: int = int(b["score"])
	if sa != sb:
		return sa > sb
	return int(a["kills"]) > int(b["kills"])


func _process_respawn_wave() -> void:
	if not respawn_enabled:
		return
	var blue_ok: bool = true
	var red_ok: bool = true
	if _can_respawn_provider.is_valid():
		blue_ok = bool(_can_respawn_provider.call(Game.SectorOwner.BLUE))
		red_ok = bool(_can_respawn_provider.call(Game.SectorOwner.RED))
	if red_ok:
		for bot in bots:
			if is_instance_valid(bot) and bot.is_dead and bot.dead_time >= BOT_RESPAWN_DELAY:
				_respawn_single_bot(bot)
	if blue_ok:
		for ally in allies:
			if is_instance_valid(ally) and ally.is_dead and ally.dead_time >= BOT_RESPAWN_DELAY:
				_respawn_single_bot(ally)


func _respawn_single_bot(bot: BotAgent) -> Vector3:
	var team_owner: int = (
		Game.SectorOwner.BLUE if bot.team == BotAgent.Team.ALLY else Game.SectorOwner.RED
	)
	var sector_states: Dictionary = {}
	if _sector_states_provider.is_valid():
		sector_states = _sector_states_provider.call() as Dictionary
	var node_id: String = "blue_hq" if team_owner == Game.SectorOwner.BLUE else "red_hq"
	if _spawn_system != null:
		var valid_nodes: Array[String] = _spawn_system.get_spawn_nodes_for_team(
			team_owner, _map_def, sector_states
		)
		if valid_nodes.size() > 1:
			# Prefer forward captured uncontested sectors 65% of the time
			node_id = valid_nodes[1 + (randi() % (valid_nodes.size() - 1))]
			if randf() < 0.35:
				node_id = valid_nodes[0]
		var space: PhysicsDirectSpaceState3D = (
			get_world_3d().direct_space_state if get_world_3d() != null else null
		)
		var enemies: Array[Node3D] = _targets_for_team(bot.team)
		var pick: Dictionary = _spawn_system.pick_safe_spawn(
			node_id, team_owner, _map_def, sector_states, space, enemies, MIN_BOT_SPAWN_ENEMY_DIST
		)
		var pos: Vector3 = pick["pos"] as Vector3
		var yaw: float = float(pick["yaw"])
		bot.respawn_at(pos, yaw)
		return pos
	bot.reset_bot(false)
	return bot.global_position


func _refresh_squad_objectives() -> void:
	if _cached_sectors.is_empty():
		return
	var blue_targets: Array[Vector3] = []
	var red_targets: Array[Vector3] = []
	for s in _cached_sectors:
		var owner: int = int(s.get("owner", Game.SectorOwner.NEUTRAL))
		var contested: bool = bool(s.get("contested", false))
		var pos: Vector3 = s["pos"] as Vector3
		if owner != Game.SectorOwner.BLUE or contested:
			blue_targets.append(pos)
		if owner != Game.SectorOwner.RED or contested:
			red_targets.append(pos)
	var fallback_pt: Vector3 = (
		(_cached_sectors[1]["pos"] as Vector3) if _cached_sectors.size() > 1 else Vector3.ZERO
	)
	if blue_targets.is_empty():
		blue_targets.append(fallback_pt)
	if red_targets.is_empty():
		red_targets.append(fallback_pt)
	for i in range(allies.size()):
		var ally: BotAgent = allies[i]
		if is_instance_valid(ally):
			var base_p: Vector3 = blue_targets[i % blue_targets.size()]
			var ang: float = float(i) * 2.1
			ally.set_objective_goal(base_p + Vector3(cos(ang) * 4.5, 0.0, sin(ang) * 4.5))
	for j in range(bots.size()):
		var enemy: BotAgent = bots[j]
		if is_instance_valid(enemy):
			var ebase: Vector3 = red_targets[j % red_targets.size()]
			var eang: float = float(j) * 2.1 + 0.7
			enemy.set_objective_goal(ebase + Vector3(cos(eang) * 4.5, 0.0, sin(eang) * 4.5))


func _clear_all() -> void:
	for child in get_children():
		child.queue_free()
	bots.clear()
	allies.clear()


func _fallback_pool_entry(
	pool: Array, idx: int, default_pos: Vector3, default_yaw: float
) -> Dictionary:
	if pool.is_empty():
		return {"pos": default_pos, "yaw": default_yaw}
	var base: Dictionary = pool[idx % pool.size()] as Dictionary
	var ring: int = idx / pool.size()
	var pos: Vector3 = base["pos"] as Vector3
	if ring > 0:
		var ang: float = float(idx) * 2.0
		pos += Vector3(cos(ang) * 2.4 * float(ring), 0.0, sin(ang) * 2.4 * float(ring))
	return {"pos": pos, "yaw": float(base["yaw"])}


func _role_for_index(i: int) -> BotAgent.Role:
	if (i % 4) == 2:
		return BotAgent.Role.AUTORIFLE
	if (i % 3) == 1:
		return BotAgent.Role.FLANKER
	return BotAgent.Role.RIFLEMAN


func _role_short(r: BotAgent.Role) -> String:
	if r == BotAgent.Role.AUTORIFLE:
		return "SUP"
	if r == BotAgent.Role.FLANKER:
		return "FLK"
	return "RIF"


func _targets_for_team(asking_team: BotAgent.Team) -> Array[Node3D]:
	var result: Array[Node3D] = []
	if asking_team == BotAgent.Team.ALLY:
		for enemy in bots:
			if is_instance_valid(enemy) and not enemy.is_dead:
				result.append(enemy)
		return result
	if _player_ref != null and is_instance_valid(_player_ref) and not _player_ref.health.is_dead:
		result.append(_player_ref)
	for ally in allies:
		if is_instance_valid(ally) and not ally.is_dead:
			result.append(ally)
	return result


func _compute_peer_separation(asking: BotAgent) -> Vector3:
	var pool: Array[BotAgent] = allies if asking.team == BotAgent.Team.ALLY else bots
	var push: Vector3 = Vector3.ZERO
	var my_pos: Vector3 = asking.global_position
	for peer in pool:
		if peer == asking or not is_instance_valid(peer) or peer.is_dead:
			continue
		var diff: Vector3 = my_pos - peer.global_position
		diff.y = 0.0
		var d_sq: float = diff.length_squared()
		if d_sq > 0.01 and d_sq < 6.25:
			push += diff.normalized() * (1.0 - sqrt(d_sq) / 2.5)
	return push.limit_length(1.0)


func _on_noise_emitted(pos: Vector3, loudness: float, source: Node3D) -> void:
	if source == null or not source.is_in_group(Game.GROUP_PLAYER):
		return
	for bot in bots:
		if not is_instance_valid(bot) or bot.is_dead:
			continue
		if bot.global_position.distance_to(pos) <= loudness:
			bot.notify_alert(pos)
	if _callout_cooldown <= 0.0 and alive_count() > 0:
		_callout_cooldown = 10.0
		EventBus.radio_callout_emitted.emit("Squad: contact engaged, pushing ridge!")


func _on_actor_died(actor: Node3D, _killer: Node3D) -> void:
	if actor == null:
		return
	if actor.is_in_group(Game.GROUP_ENEMY):
		EventBus.radio_callout_emitted.emit("Hostile down! (%d active)" % alive_count())
	elif actor.is_in_group(Game.GROUP_ALLY):
		EventBus.radio_callout_emitted.emit("Man down! Friendly casualty reported.")
