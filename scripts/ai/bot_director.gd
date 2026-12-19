class_name BotDirector
extends Node3D

## Coordinates the enemy squad staged across Courtyard, Checkpoint, Flank Alley
## and Artillery Objective. Shares noise alerts and tracks alive hostiles.

const SQUAD_SPAWNS: Array[Dictionary] = [
	{"pos": Vector3(-5.5, 0.25, 11.5), "role": BotAgent.Role.RIFLEMAN},
	{"pos": Vector3(6.8, 0.25, 8.5), "role": BotAgent.Role.FLANKER},
	{"pos": Vector3(-6.5, 0.25, -2.5), "role": BotAgent.Role.AUTORIFLE},
	{"pos": Vector3(7.0, 0.25, -2.8), "role": BotAgent.Role.RIFLEMAN},
	{"pos": Vector3(26.0, 0.25, -8.5), "role": BotAgent.Role.FLANKER},
	{"pos": Vector3(-3.5, 0.25, -29.0), "role": BotAgent.Role.AUTORIFLE},
]

var bots: Array[BotAgent] = []


func setup(
	cover_registry: CoverRegistry, player_ref: PlayerController, projectile_pool: ObjectPool
) -> void:
	bots.clear()
	for i in range(SQUAD_SPAWNS.size()):
		var cfg: Dictionary = SQUAD_SPAWNS[i]
		var bot: BotAgent = BotAgent.new()
		bot.name = "EnemyBot_%d" % i
		add_child(bot)
		bot.setup(
			cfg["pos"] as Vector3,
			int(cfg["role"]) as BotAgent.Role,
			cover_registry,
			player_ref,
			projectile_pool
		)
		bots.append(bot)
	EventBus.noise_emitted.connect(_on_noise_emitted)


func reset_squad() -> void:
	for bot in bots:
		if is_instance_valid(bot):
			bot.reset_bot()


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


func _on_noise_emitted(pos: Vector3, loudness: float, source: Node3D) -> void:
	if source == null or not source.is_in_group(Game.GROUP_PLAYER):
		return
	for bot in bots:
		if not is_instance_valid(bot) or bot.is_dead:
			continue
		if bot.global_position.distance_to(pos) <= loudness:
			bot.notify_alert(pos)
