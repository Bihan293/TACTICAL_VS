class_name BotDirector
extends Node3D

## Dynamically spawns enemy and friendly GLB squads from map spawn lists,
## scales difficulty from MatchConfig, supports Defense wave resets and
## emits tactical radio callouts.

var bots: Array[BotAgent] = []
var allies: Array[BotAgent] = []

var _player_ref: PlayerController
var _cover_registry: CoverRegistry
var _projectile_pool: ObjectPool
var _enemy_points: Array[Vector3] = []
var _ally_points: Array[Vector3] = []
var _callout_cooldown: float = 0.0


func _process(delta: float) -> void:
	if _callout_cooldown > 0.0:
		_callout_cooldown = maxf(0.0, _callout_cooldown - delta)


func setup(
	cover_registry: CoverRegistry,
	player_ref: PlayerController,
	projectile_pool: ObjectPool,
	config: MatchConfig,
	map_def: Dictionary
) -> void:
	_cover_registry = cover_registry
	_player_ref = player_ref
	_projectile_pool = projectile_pool
	_clear_all()
	_enemy_points = _to_vec3_array(map_def["enemy_spawns"] as Array)
	_ally_points = _to_vec3_array(map_def["ally_spawns"] as Array)
	var use_shadows: bool = config.quality != MatchConfig.Quality.LOW
	var dmg_scale: float = config.difficulty_damage_scale()
	var spread_scale: float = config.difficulty_spread_scale()

	for i in range(config.enemy_count):
		var pos: Vector3 = _pick_spawn(_enemy_points, i)
		var role_i: BotAgent.Role = _role_for_index(i)
		var bot: BotAgent = BotAgent.new()
		bot.name = "EnemyBot_%d" % i
		bot.configure_difficulty(dmg_scale, spread_scale, use_shadows)
		add_child(bot)
		bot.setup(
			pos, role_i, BotAgent.Team.ENEMY, _cover_registry, _projectile_pool, _targets_for_team
		)
		bots.append(bot)

	for j in range(config.ally_count):
		var apos: Vector3 = _pick_spawn(_ally_points, j)
		var arole: BotAgent.Role = (
			BotAgent.Role.AUTORIFLE if (j % 2) == 1 else BotAgent.Role.RIFLEMAN
		)
		var ally: BotAgent = BotAgent.new()
		ally.name = "AllyBot_%d" % j
		ally.configure_difficulty(1.0, 1.0, use_shadows)
		add_child(ally)
		ally.setup(
			apos, arole, BotAgent.Team.ALLY, _cover_registry, _projectile_pool, _targets_for_team
		)
		allies.append(ally)

	if not EventBus.noise_emitted.is_connected(_on_noise_emitted):
		EventBus.noise_emitted.connect(_on_noise_emitted)
	if not EventBus.actor_died.is_connected(_on_actor_died):
		EventBus.actor_died.connect(_on_actor_died)


func reset_squad() -> void:
	for bot in bots:
		if is_instance_valid(bot):
			bot.reset_bot()
	for ally in allies:
		if is_instance_valid(ally):
			ally.reset_bot()


func respawn_enemies_only() -> void:
	for bot in bots:
		if is_instance_valid(bot):
			bot.reset_bot()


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


func _clear_all() -> void:
	for child in get_children():
		child.queue_free()
	bots.clear()
	allies.clear()


func _to_vec3_array(raw: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for v in raw:
		out.append(v as Vector3)
	return out


func _pick_spawn(points: Array[Vector3], index: int) -> Vector3:
	if points.is_empty():
		return Vector3(0.0, 0.08, -10.0)
	var base: Vector3 = points[index % points.size()]
	var ring: int = index / points.size()
	if ring == 0:
		return base
	var angle: float = float(index) * 2.1
	return base + Vector3(cos(angle) * 2.2 * float(ring), 0.0, sin(angle) * 2.2 * float(ring))


func _role_for_index(i: int) -> BotAgent.Role:
	if (i % 4) == 2:
		return BotAgent.Role.AUTORIFLE
	if (i % 3) == 1:
		return BotAgent.Role.FLANKER
	return BotAgent.Role.RIFLEMAN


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


func _on_noise_emitted(pos: Vector3, loudness: float, source: Node3D) -> void:
	if source == null or not source.is_in_group(Game.GROUP_PLAYER):
		return
	for bot in bots:
		if not is_instance_valid(bot) or bot.is_dead:
			continue
		if bot.global_position.distance_to(pos) <= loudness:
			bot.notify_alert(pos)
	if _callout_cooldown <= 0.0 and alive_count() > 0:
		_callout_cooldown = 9.0
		EventBus.radio_callout_emitted.emit("Squad: contact engaged, pushing forward!")


func _on_actor_died(actor: Node3D, _killer: Node3D) -> void:
	if actor == null:
		return
	if actor.is_in_group(Game.GROUP_ENEMY):
		EventBus.radio_callout_emitted.emit("Hostile down! (%d left)" % alive_count())
	elif actor.is_in_group(Game.GROUP_ALLY):
		EventBus.radio_callout_emitted.emit("Man down! Friendly casualty reported.")
