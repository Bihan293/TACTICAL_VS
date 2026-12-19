class_name MainScene
extends Node3D

## Composition root and app-flow state machine for TACTICAL VS (SECTOR VALLEY):
## MENU -> SETUP -> LOADING -> DEPLOY <-> LOADOUT (3D) -> PLAYING -> ENDED.

const MIN_PLAYER_SPAWN_ENEMY_DIST: float = 32.0

var config: MatchConfig
var smoke_registry: SmokeRegistry
var spawn_system: SpawnSystem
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
var loadout_layer: CanvasLayer
var loadout_screen: LoadoutScreen
var menu_camera: Camera3D
var map_camera: Camera3D
var flow: Game.AppFlow = Game.AppFlow.MENU

var _current_map_def: Dictionary = {}
var _menu_orbit_angle: float = 0.0
var _loading_busy: bool = false
var _loadout_return_flow: Game.AppFlow = Game.AppFlow.DEPLOY
var _death_transition_timer: float = 0.0
var _tactical_map_open: bool = false


func _ready() -> void:
	config = MatchConfig.new()
	config.load_settings()

	smoke_registry = SmokeRegistry.new()
	smoke_registry.name = "SmokeRegistry"
	add_child(smoke_registry)
	spawn_system = SpawnSystem.new()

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
	battle_director.setup(bot_director, player, grenade_system, audio_director, world_builder)

	_build_cameras()
	_current_map_def = world_builder.build_map(cover_registry, config.quality)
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
	(
		hud
		. setup(
			player,
			weapon_system,
			audio_director,
			config,
			{
				"on_restart": restart_match,
				"on_deploy": open_deploy_from_game,
				"on_loadout": open_loadout_screen,
				"on_menu": return_to_menu,
				"on_settings": _apply_role_and_settings,
				"scoreboard": _get_scoreboard_data,
				"markers": _get_hud_markers_data,
			}
		)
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
	(
		deploy_screen
		. setup(
			config,
			map_camera,
			{
				"bot_director": bot_director,
				"battle_director": battle_director,
				"spawn_system": spawn_system,
				"player": player,
			},
			{
				"on_deploy": deploy_player,
				"on_resume": resume_from_deploy,
				"on_loadout": open_loadout_screen,
				"on_menu": return_to_menu,
			}
		)
	)

	loadout_layer = CanvasLayer.new()
	loadout_layer.name = "LoadoutLayer"
	loadout_layer.layer = 6
	add_child(loadout_layer)
	loadout_screen = LoadoutScreen.new()
	loadout_screen.name = "LoadoutScreen"
	loadout_layer.add_child(loadout_screen)
	loadout_screen.loadout_confirmed.connect(_on_loadout_confirmed)
	loadout_screen.deploy_requested.connect(deploy_player)

	EventBus.deploy_map_requested.connect(open_tactical_map_overlay)
	EventBus.loadout_requested.connect(_on_loadout_event)
	EventBus.scoreboard_toggled.connect(_on_scoreboard_toggled)
	EventBus.actor_died.connect(_on_any_actor_died)
	EventBus.match_ended.connect(_on_match_ended)

	_set_flow(Game.AppFlow.MENU)
	print(
		(
			"[TACTICAL VS] READY | map=CHERNOVODSK_VALLEY size=%.0f glbs=%d proj_pool=%d"
			% [Game.WORLD_SIZE_M, AssetLibrary.ALL_MODELS.size(), projectile_pool.capacity()]
		)
	)


func _process(delta: float) -> void:
	if _death_transition_timer > 0.0:
		_death_transition_timer -= delta
		if player != null and player.camera_rig != null:
			player.camera_rig.update_death_fall(delta)
		if _death_transition_timer <= 0.0:
			hud.hide_death_overlay()
			if battle_director.match_state == Game.MatchState.ACTIVE:
				open_deploy_from_game()
	if flow == Game.AppFlow.MENU or flow == Game.AppFlow.SETUP:
		_menu_orbit_angle += delta * 0.08
		var r: float = 136.0
		menu_camera.global_position = Vector3(
			cos(_menu_orbit_angle) * r, 58.0, sin(_menu_orbit_angle) * r
		)
		menu_camera.look_at(Vector3(0.0, 3.0, 0.0), Vector3.UP)


func open_setup() -> void:
	_set_flow(Game.AppFlow.SETUP)


func return_to_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.hide_scoreboard()
	_set_flow(Game.AppFlow.MENU)


func start_operation() -> void:
	if _loading_busy:
		return
	_run_loading_sequence()


func open_tactical_map_overlay() -> void:
	if flow == Game.AppFlow.DEPLOY and _tactical_map_open:
		resume_from_deploy()
		return
	if flow != Game.AppFlow.PLAYING or player.health.is_dead:
		return
	_tactical_map_open = true
	player.set_active_control(false)
	hud.hide_scoreboard()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	deploy_screen.open_screen(_current_map_def, true)
	_set_flow(Game.AppFlow.DEPLOY)


func open_deploy_from_game() -> void:
	_tactical_map_open = false
	_death_transition_timer = 0.0
	player.set_active_control(false)
	hud.hide_scoreboard()
	hud.hide_end_panel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	deploy_screen.open_screen(_current_map_def, false)
	_set_flow(Game.AppFlow.DEPLOY)


func resume_from_deploy() -> void:
	if player.health.is_dead:
		deploy_player()
		return
	_tactical_map_open = false
	loadout_screen.close()
	hud.hide_end_panel()
	if hud.touch_controls != null:
		hud.touch_controls.reset_touch_state()
	player.set_active_control(true)
	_set_flow(Game.AppFlow.PLAYING)


func open_loadout_screen() -> void:
	if flow != Game.AppFlow.LOADOUT:
		_loadout_return_flow = flow
	player.set_active_control(false)
	hud.hide_scoreboard()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	loadout_screen.open(config)
	_set_flow(Game.AppFlow.LOADOUT)


func deploy_player() -> void:
	_tactical_map_open = false
	_death_transition_timer = 0.0
	loadout_screen.close()
	_apply_role_and_settings()
	var states: Dictionary = battle_director.get_sector_states() if battle_director != null else {}
	var space: PhysicsDirectSpaceState3D = (
		get_world_3d().direct_space_state if get_world_3d() != null else null
	)
	var enemies: Array[Node3D] = bot_director.get_alive_targets()
	var pick: Dictionary = spawn_system.pick_safe_spawn(
		config.selected_spawn_id,
		Game.SectorOwner.BLUE,
		_current_map_def,
		states,
		space,
		enemies,
		MIN_PLAYER_SPAWN_ENEMY_DIST
	)
	config.selected_spawn_id = str(pick["node_id"])
	player.set_spawn_position(pick["pos"] as Vector3, float(pick["yaw"]))
	var arty_raw: Variant = _current_map_def.get("artillery_target", Vector3(0.0, 1.8, 0.0))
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
	bot_director.reset_squad(true)
	battle_director.reset_match()
	config.selected_spawn_id = "blue_hq"
	deploy_player()


func _run_loading_sequence() -> void:
	_loading_busy = true
	_set_flow(Game.AppFlow.LOADING)
	loading_screen.set_progress(0.15, "Preloading 3D assets (GLB)...")
	await get_tree().process_frame
	AssetLibrary.preload_batch(AssetLibrary.ALL_MODELS)

	loading_screen.set_progress(0.50, "Building CHERNOVODSK VALLEY (480x480m)...")
	await get_tree().process_frame
	projectile_pool.release_all()
	effects_pool.reset_effects()
	_current_map_def = world_builder.build_map(cover_registry, config.quality)
	lighting.apply_preset(config.time_of_day, config.quality)

	loading_screen.set_progress(
		0.80, "Deploying squads (%d vs %d)..." % [config.ally_count + 1, config.enemy_count]
	)
	await get_tree().process_frame
	bot_director.setup(
		cover_registry,
		player,
		projectile_pool,
		config,
		_current_map_def,
		smoke_registry,
		spawn_system
	)
	battle_director.configure_match(config.game_mode, _current_map_def)

	loading_screen.set_progress(1.0, "Ready for tactical insertion")
	await get_tree().process_frame
	_loading_busy = false
	config.selected_spawn_id = "blue_hq"
	deploy_screen.open_screen(_current_map_def, false)
	_set_flow(Game.AppFlow.DEPLOY)


func _build_cameras() -> void:
	menu_camera = Camera3D.new()
	menu_camera.name = "MenuCamera"
	menu_camera.fov = 58.0
	menu_camera.far = 680.0
	add_child(menu_camera)

	map_camera = Camera3D.new()
	map_camera.name = "DeployMapCamera"
	map_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	map_camera.size = 500.0
	map_camera.position = Vector3(0.0, 260.0, 0.0)
	map_camera.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	map_camera.far = 360.0
	add_child(map_camera)


func _apply_role_and_settings() -> void:
	audio_director.set_muted(config.muted)
	player.apply_settings(config)
	lighting.apply_preset(config.time_of_day, config.quality)
	var potato: bool = config.quality == MatchConfig.Quality.POTATO
	effects_pool.configure(potato, config.particle_scale(), smoke_registry)
	if bot_director != null:
		bot_director.set_hero_budget(config.hero_bot_budget())
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = config.render_scale()
	var rstats: Dictionary = config.role_stats()
	player.health.configure_role(int(rstats["bandages"]), float(rstats["heal_mult"]))
	grenade_system.configure_counts(int(rstats["frags"]), int(rstats["smokes"]))
	weapon_system.configure_loadout(
		config.primary_weapon_id,
		config.sidearm_weapon_id,
		float(rstats["reserve_mult"]),
		float(rstats["ads_fov_delta"]),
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
	loadout_layer.visible = flow == Game.AppFlow.LOADOUT
	hud.visible = flow == Game.AppFlow.PLAYING or flow == Game.AppFlow.ENDED
	player.set_active_control(flow == Game.AppFlow.PLAYING and not player.health.is_dead)

	if flow == Game.AppFlow.MENU or flow == Game.AppFlow.SETUP:
		menu_camera.current = true
	elif flow == Game.AppFlow.DEPLOY:
		map_camera.current = true
	else:
		player.camera_rig.camera.current = true


func _on_loadout_confirmed() -> void:
	loadout_screen.close()
	_apply_role_and_settings()
	if _loadout_return_flow == Game.AppFlow.DEPLOY or player.health.is_dead:
		open_deploy_from_game()
	else:
		player.set_active_control(true)
		_set_flow(Game.AppFlow.PLAYING)


func _on_loadout_event() -> void:
	# Disallow opening Loadout mid-firefight; open only from Deploy Screen
	if flow == Game.AppFlow.DEPLOY and not _tactical_map_open:
		open_loadout_screen()


func _on_scoreboard_toggled() -> void:
	if flow == Game.AppFlow.PLAYING or flow == Game.AppFlow.ENDED:
		hud.toggle_scoreboard()


func _on_any_actor_died(actor: Node3D, killer: Node3D) -> void:
	if actor == player and battle_director.match_state == Game.MatchState.ACTIVE:
		player.set_active_control(false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var k_txt: String = "Взрыв"
		if killer is BotAgent:
			var kb: BotAgent = killer as BotAgent
			k_txt = "Убил: %s [%s]" % [kb.display_name, kb.get_weapon_tag()]
		_death_transition_timer = 1.75
		hud.show_death_overlay(k_txt, _death_transition_timer)


func _on_match_ended(_victory: bool, _kills: int, _headshots: int, _elapsed: float) -> void:
	if flow == Game.AppFlow.PLAYING:
		flow = Game.AppFlow.ENDED
		player.set_active_control(false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _get_scoreboard_data() -> Dictionary:
	var role_short: String = str(config.role_stats()["short"])
	var p_row: Dictionary = battle_director.get_player_stats_row(role_short)
	var rows: Dictionary = bot_director.get_scoreboard_rows(p_row)
	rows["blue_tickets"] = battle_director.blue_tickets
	rows["red_tickets"] = battle_director.red_tickets
	return rows


func _get_hud_markers_data() -> Dictionary:
	var sector_list: Array[Dictionary] = []
	if battle_director != null:
		for s in battle_director.sectors:
			sector_list.append(s)
	var ally_list: Array = []
	if bot_director != null:
		ally_list = bot_director.get_all_positions()["allies"] as Array
	return {"sectors": sector_list, "allies": ally_list}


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
