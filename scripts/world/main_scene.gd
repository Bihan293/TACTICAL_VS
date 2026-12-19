class_name MainScene
extends Node3D

## Composition root and app-flow state machine for TACTICAL VS:
## MENU -> SETUP -> LOADING -> DEPLOY (live top-down map) -> PLAYING -> ENDED.

var config: MatchConfig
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
var main_menu: MainMenu
var setup_screen: MatchSetupScreen
var loading_screen: LoadingScreen
var deploy_screen: DeployMapScreen
var menu_camera: Camera3D
var map_camera: Camera3D
var flow: Game.AppFlow = Game.AppFlow.MENU

var _current_map_def: Dictionary = {}
var _menu_orbit_angle: float = 0.0
var _loading_busy: bool = false


func _ready() -> void:
	config = MatchConfig.new()
	config.load_settings()

	cover_registry = CoverRegistry.new()
	cover_registry.name = "CoverRegistry"
	add_child(cover_registry)

	lighting = WorldLighting.new()
	lighting.name = "Lighting"
	add_child(lighting)

	world_builder = WorldBuilder.new()
	world_builder.name = "StaticGeometry"
	add_child(world_builder)

	audio_director = AudioDirector.new()
	audio_director.name = "AudioDirector"
	add_child(audio_director)
	audio_director.set_muted(config.muted)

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

	battle_director = BattleDirector.new()
	battle_director.name = "BattleDirector"
	add_child(battle_director)
	battle_director.setup(bot_director, player, grenade_system, audio_director)

	_build_cameras()
	_current_map_def = world_builder.build_map(cover_registry, config.map_id, config.quality)
	lighting.apply_preset(config.time_of_day, config.quality)

	weapon_system.setup(
		player.camera_rig.camera, projectile_pool, effects_pool, _get_combat_targets
	)
	grenade_system.setup(player, effects_pool, _get_blast_targets)
	player.attach_systems(weapon_system, grenade_system)
	_apply_role_and_settings()

	hud = TacticalHUD.new()
	hud.name = "HUD"
	add_child(hud)
	hud.setup(
		player, weapon_system, audio_director, restart_match, open_deploy_from_game, return_to_menu
	)
	hud.set_hud_scale(config.hud_scale)

	main_menu = MainMenu.new()
	main_menu.name = "MainMenu"
	add_child(main_menu)
	main_menu.setup(config, open_setup, start_operation, _apply_role_and_settings)

	setup_screen = MatchSetupScreen.new()
	setup_screen.name = "MatchSetupScreen"
	add_child(setup_screen)
	setup_screen.setup(config, return_to_menu, start_operation)

	loading_screen = LoadingScreen.new()
	loading_screen.name = "LoadingScreen"
	add_child(loading_screen)

	deploy_screen = DeployMapScreen.new()
	deploy_screen.name = "DeployMapScreen"
	add_child(deploy_screen)
	deploy_screen.setup(config, map_camera, bot_director, deploy_player, return_to_menu)

	EventBus.deploy_map_requested.connect(open_deploy_from_game)
	EventBus.match_ended.connect(_on_match_ended)

	_set_flow(Game.AppFlow.MENU)
	print(
		(
			"[TACTICAL VS] READY | flow=MENU maps=3 glbs=%d proj_pool=%d"
			% [AssetLibrary.ALL_MODELS.size(), projectile_pool.capacity()]
		)
	)


func _process(delta: float) -> void:
	if flow == Game.AppFlow.MENU or flow == Game.AppFlow.SETUP:
		_menu_orbit_angle += delta * 0.14
		var r: float = 34.0
		menu_camera.global_position = Vector3(
			cos(_menu_orbit_angle) * r, 20.0, sin(_menu_orbit_angle) * r
		)
		menu_camera.look_at(Vector3(0.0, 2.0, -4.0), Vector3.UP)


func open_setup() -> void:
	_set_flow(Game.AppFlow.SETUP)


func return_to_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_flow(Game.AppFlow.MENU)


func start_operation() -> void:
	if _loading_busy:
		return
	_run_loading_sequence()


func open_deploy_from_game() -> void:
	var mid_match: bool = flow == Game.AppFlow.PLAYING
	player.set_active_control(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	deploy_screen.open_screen(_current_map_def, mid_match)
	_set_flow(Game.AppFlow.DEPLOY)


func deploy_player() -> void:
	_apply_role_and_settings()
	var deploys: Array = _current_map_def.get("deploy_points", []) as Array
	var spawn_pos: Vector3 = WorldBuilder.DEFAULT_SPAWN
	if not deploys.is_empty():
		var idx: int = clampi(config.deploy_index, 0, deploys.size() - 1)
		spawn_pos = (deploys[idx] as Dictionary)["pos"] as Vector3
	player.set_spawn_position(spawn_pos)
	var arty_raw: Variant = _current_map_def.get("artillery_target", Vector3(0, 0, -28))
	player.artillery_target = arty_raw as Vector3
	player.reset_player()
	hud.hide_end_panel()
	if hud.touch_controls != null:
		hud.touch_controls.reset_touch_state()
	player.set_active_control(true)
	_set_flow(Game.AppFlow.PLAYING)


func restart_match() -> void:
	projectile_pool.release_all()
	effects_pool.reset_effects()
	world_builder.reset_destructibles()
	bot_director.reset_squad()
	battle_director.reset_match()
	deploy_player()


func _run_loading_sequence() -> void:
	_loading_busy = true
	_set_flow(Game.AppFlow.LOADING)
	loading_screen.set_progress(0.15, "Preloading 3D assets (GLB)...")
	await get_tree().process_frame
	AssetLibrary.preload_batch(AssetLibrary.ALL_MODELS)

	loading_screen.set_progress(0.52, "Building %s combat zone..." % config.map_name())
	await get_tree().process_frame
	projectile_pool.release_all()
	effects_pool.reset_effects()
	_current_map_def = world_builder.build_map(cover_registry, config.map_id, config.quality)
	lighting.apply_preset(config.time_of_day, config.quality)

	loading_screen.set_progress(
		0.80, "Deploying squads (%d vs %d)..." % [config.ally_count + 1, config.enemy_count]
	)
	await get_tree().process_frame
	bot_director.setup(cover_registry, player, projectile_pool, config, _current_map_def)
	battle_director.configure_match(config.game_mode, _current_map_def)

	loading_screen.set_progress(1.0, "Ready for tactical insertion")
	await get_tree().process_frame
	_loading_busy = false
	deploy_screen.open_screen(_current_map_def, false)
	_set_flow(Game.AppFlow.DEPLOY)


func _build_cameras() -> void:
	menu_camera = Camera3D.new()
	menu_camera.name = "MenuCamera"
	menu_camera.fov = 58.0
	menu_camera.far = 280.0
	add_child(menu_camera)

	map_camera = Camera3D.new()
	map_camera.name = "DeployMapCamera"
	map_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	map_camera.size = 104.0
	map_camera.position = Vector3(12.0, 92.0, 0.0)
	map_camera.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	map_camera.far = 160.0
	add_child(map_camera)


func _apply_role_and_settings() -> void:
	audio_director.set_muted(config.muted)
	player.apply_settings(config)
	lighting.apply_preset(config.time_of_day, config.quality)
	var rstats: Dictionary = config.role_stats()
	player.health.configure_role(int(rstats["bandages"]), float(rstats["heal_mult"]))
	grenade_system.configure_counts(int(rstats["frags"]), int(rstats["smokes"]))
	weapon_system.configure_loadout(
		config.primary_weapon_id,
		config.sidearm_weapon_id,
		config.role_id == MatchConfig.RoleId.RECON,
		config.base_fov
	)
	if hud != null:
		hud.set_hud_scale(config.hud_scale)


func _set_flow(next_flow: Game.AppFlow) -> void:
	flow = next_flow
	main_menu.visible = flow == Game.AppFlow.MENU
	setup_screen.visible = flow == Game.AppFlow.SETUP
	loading_screen.visible = flow == Game.AppFlow.LOADING
	deploy_screen.visible = flow == Game.AppFlow.DEPLOY
	hud.visible = flow == Game.AppFlow.PLAYING or flow == Game.AppFlow.ENDED
	player.set_active_control(flow == Game.AppFlow.PLAYING)

	if flow == Game.AppFlow.MENU or flow == Game.AppFlow.SETUP:
		menu_camera.current = true
	elif flow == Game.AppFlow.DEPLOY:
		map_camera.current = true
	else:
		player.camera_rig.camera.current = true


func _on_match_ended(_victory: bool, _kills: int, _headshots: int, _elapsed: float) -> void:
	if flow == Game.AppFlow.PLAYING:
		flow = Game.AppFlow.ENDED
		player.set_active_control(false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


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
