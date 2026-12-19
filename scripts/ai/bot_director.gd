class_name BotDirector
extends Node3D

## Coordinates an 8-soldier enemy force across Courtyard, Checkpoint, Flank
## Alley and Artillery Objective plus 2 friendly riflemen advancing with the
## player for Squad/Arma-style firefights.

const ENEMY_SPAWNS: Array[Dictionary] = [
	{"pos": Vector3(-5.8, 0.08, 17.8), "role": BotAgent.Role.RIFLEMAN},
	{"pos": Vector3(6.2, 0.08, 16.8), "role": BotAgent.Role.FLANKER},
	{"pos": Vector3(4.2, 0.08, 8.0), "role": BotAgent.Role.RIFLEMAN},
	{"pos": Vector3(-6.4, 0.08, -2.5), "role": BotAgent.Role.AUTORIFLE},
	{"pos": Vector3(6.4, 0.08, -2.5), "role": BotAgent.Role.RIFLEMAN},
	{"pos": Vector3(26.0, 0.08, -9.5), "role": BotAgent.Role.FLANKER},
	{"pos": Vector3(-4.0, 0.08, -29.5), "role": BotAgent.Role.AUTORIFLE},
	{"pos": Vector3(4.5, 0.08, -32.0), "role": BotAgent.Role.RIFLEMAN},
]

const ALLY_SPAWNS: Array[Dictionary] = [
	{"pos": Vector3(-4.2, 0.08, 32.8), "role": BotAgent.Role.RIFLEMAN},
	{"pos": Vector3(4.2, 0.08, 32.8), "role": BotAgent.Role.AUTORIFLE},
]

var bots: Array[BotAgent] = []
var allies: Array[BotAgent] = []

var _player_ref: PlayerController


func setup(
	cover_registry: CoverRegistry, player_ref: PlayerController, projectile_pool: ObjectPool
) -> void:
	_player_ref = player_ref
	bots.clear()
	allies.clear()
	for i in range(ENEMY_SPAWNS.size()):
		var cfg: Dictionary = ENEMY_SPAWNS[i]
		var bot: BotAgent = BotAgent.new()
		bot.name = "EnemyBot_%d" % i
		add_child(bot)
		bot.setup(
			cfg["pos"] as Vector3,
			int(cfg["role"]) as BotAgent.Role,
			BotAgent.Team.ENEMY,
			cover_registry,
			projectile_pool,
			_targets_for_team
		)
		bots.append(bot)
	for j in range(ALLY_SPAWNS.size()):
		var acfg: Dictionary = ALLY_SPAWNS[j]
		var ally: BotAgent = BotAgent.new()
		ally.name = "AllyBot_%d" % j
		add_child(ally)
		ally.setup(
			acfg["pos"] as Vector3,
			int(acfg["role"]) as BotAgent.Role,
			BotAgent.Team.ALLY,
			cover_registry,
			projectile_pool,
			_targets_for_team
		)
		allies.append(ally)
	EventBus.noise_emitted.connect(_on_noise_emitted)


func reset_squad() -> void:
	for bot in bots:
		if is_instance_valid(bot):
			bot.reset_bot()
	for ally in allies:
		if is_instance_valid(ally):
			ally.reset_bot()


func alive_count() -> int:
	var n: int = 0
	for bot in bots:
		if is_instance_valid(bot) and not bot.is_dead:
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
