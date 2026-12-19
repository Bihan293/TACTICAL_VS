class_name MainScene
extends Node3D

## Composition root wiring the entire TACTICAL VS vertical slice without
## coupling gameplay systems to each other or hardcoding scene paths.

var world_builder: WorldBuilder
var cover_registry: CoverRegistry
var lighting: WorldLighting
var audio_director: AudioDirector
var effects_pool: EffectsPool
var projectile_pool: ObjectPool
var player: PlayerController
var weapon_system: WeaponSystem
var grenade_system: GrenadeSystem
var bot_director: BotDirector
var battle_director: BattleDirector
var hud: TacticalHUD


func _ready() -> void:
	cover_registry = CoverRegistry.new()
	cover_registry.name = "CoverRegistry"
	add_child(cover_registry)

	lighting = WorldLighting.new()
	lighting.name = "Lighting"
	add_child(lighting)

	world_builder = WorldBuilder.new()
	world_builder.name = "StaticGeometry"
	add_child(world_builder)
	world_builder.build(cover_registry)

	audio_director = AudioDirector.new()
	audio_director.name = "AudioDirector"
	add_child(audio_director)

	effects_pool = EffectsPool.new()
	effects_pool.name = "EffectsPool"
	add_child(effects_pool)

	projectile_pool = ObjectPool.new()
	projectile_pool.name = "ProjectilePool"
	add_child(projectile_pool)
	projectile_pool.setup(Game.MAX_POOL_PROJECTILES, _make_projectile)

	player = PlayerController.new()
	player.name = "Player"
	add_child(player)
	player.set_spawn_position(WorldBuilder.SPAWN_POS)
	audio_director.set_listener_ref(player)

	weapon_system = WeaponSystem.new()
	weapon_system.name = "WeaponSystem"
	player.add_child(weapon_system)

	grenade_system = GrenadeSystem.new()
	grenade_system.name = "GrenadeSystem"
	add_child(grenade_system)

	bot_director = BotDirector.new()
	bot_director.name = "EnemySquad"
	add_child(bot_director)
	bot_director.setup(cover_registry, player, projectile_pool)

	weapon_system.setup(
		player.camera_rig.camera, projectile_pool, effects_pool, _get_combat_targets
	)
	grenade_system.setup(player, effects_pool, _get_blast_targets)
	player.attach_systems(weapon_system, grenade_system)

	battle_director = BattleDirector.new()
	battle_director.name = "BattleDirector"
	add_child(battle_director)
	battle_director.setup(bot_director, player, grenade_system, audio_director)

	hud = TacticalHUD.new()
	hud.name = "HUD"
	add_child(hud)
	hud.setup(player, weapon_system, audio_director, restart_match)

	print(
		(
			"[TACTICAL VS] READY | cover=%d bots=%d proj_pool=%d"
			% [cover_registry.count(), bot_director.total_count(), projectile_pool.capacity()]
		)
	)


func restart_match() -> void:
	projectile_pool.release_all()
	effects_pool.reset_effects()
	world_builder.reset_destructibles()
	player.reset_player()
	bot_director.reset_squad()
	battle_director.reset_match()
	hud.hide_end_panel()


func _make_projectile() -> Node3D:
	var proj: Projectile = Projectile.new()
	proj.setup_pool(projectile_pool, audio_director)
	return proj


func _get_combat_targets() -> Array[Node3D]:
	return bot_director.get_alive_targets()


func _get_blast_targets() -> Array[Node3D]:
	var result: Array[Node3D] = bot_director.get_alive_targets()
	result.append(player)
	return result
