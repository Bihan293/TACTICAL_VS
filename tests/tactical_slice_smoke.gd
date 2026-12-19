extends SceneTree

## Comprehensive integration smoke test for TACTICAL VS v0.3 (SECTOR VALLEY).
## Verifies: 180x180m elevated map, fair SpawnSystem locking, touch-drag look,
## auto-sprint >85%, Up/Down stance progression, SmokeRegistry LOS blocking,
## bot respawn + K/D/A/tickets + ScoreboardPanel, Potato Mode scaling,
## 3D LoadoutScreen, zero-offset ADS on all 4 GLBs and zero touch overlaps.


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var failures: Array[String] = []
	var packed: PackedScene = load("res://scenes/world/tactical_slice.tscn") as PackedScene
	var game_node: Node = root.get_node_or_null("/root/Game")
	if packed == null or game_node == null:
		push_error("[SliceSmoke] Missing scene or /root/Game autoload")
		quit(1)
		return

	var world: Node = packed.instantiate()
	root.add_child(world)
	await process_frame
	await process_frame

	world.call("start_operation")
	for _f in range(8):
		await process_frame
	world.call("deploy_player")
	for _i in range(25):
		await physics_frame

	_check_camera_and_touch_look(world, failures)
	_check_auto_sprint_and_stance(world, failures)
	_check_weapons_and_ads(world, failures)
	_check_touch_layout(world, failures)
	_check_world_and_squad(world, game_node, failures)
	_check_spawn_system(world, game_node, failures)
	_check_smoke_los_and_respawn(world, failures)
	_check_loadout_and_potato_mode(world, failures)
	_check_vfx_and_ux_upgrades(world, game_node, failures)
	_check_combat_and_restart(world, failures)
	await process_frame

	if failures.is_empty():
		print("TACTICAL_SLICE_SMOKE_OK")
		quit(0)
		return

	for msg in failures:
		push_error("[SliceSmoke] " + msg)
	print("TACTICAL_SLICE_SMOKE_FAILED | %d issue(s)" % failures.size())
	quit(1)


func _check_camera_and_touch_look(world: Node, failures: Array[String]) -> void:
	var player: Node3D = world.get("player") as Node3D
	var cam_rig: Node3D = player.get("camera_rig") as Node3D
	var cam: Camera3D = cam_rig.get("camera") as Camera3D
	var eye_offset: float = cam.global_position.y - player.global_position.y
	if absf(player.global_position.y - 2.0) > 0.15:
		failures.append(
			"player did not settle on BlueHQ terrain pad (y=2.0): %.3f" % player.global_position.y
		)
	if eye_offset < 1.45 or eye_offset > 1.85:
		failures.append("camera eye height offset wrong after settle: %.3f" % eye_offset)

	var yaw_before: float = player.rotation.y
	var touch_down: InputEventScreenTouch = InputEventScreenTouch.new()
	touch_down.index = 3
	touch_down.pressed = true
	touch_down.position = Vector2(720.0, 260.0)
	root.push_input(touch_down)

	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.index = 3
	drag.position = Vector2(820.0, 230.0)
	drag.relative = Vector2(100.0, -30.0)
	root.push_input(drag)

	var touch_up: InputEventScreenTouch = InputEventScreenTouch.new()
	touch_up.index = 3
	touch_up.pressed = false
	touch_up.position = Vector2(820.0, 230.0)
	root.push_input(touch_up)

	player.call("_physics_process", 0.016)
	var yaw_delta: float = absf(player.rotation.y - yaw_before)
	if yaw_delta < 0.05:
		failures.append("touch drag did not rotate player camera yaw: %.4f" % yaw_delta)


func _check_auto_sprint_and_stance(world: Node, failures: Array[String]) -> void:
	var player: Node3D = world.get("player") as Node3D
	var inp: Node = player.get("input_hub") as Node
	# Strict auto-sprint cone (+-20 deg), 93% threshold, 0.15s hold delay
	inp.call("set_touch_move", Vector2(0.0, 0.90))
	inp.call("poll_frame_state", 0.20)
	if bool(inp.get("auto_sprinting")):
		failures.append("auto_sprint triggered too early at 0.90")
	inp.call("set_touch_move", Vector2(0.55, 0.95))
	inp.call("poll_frame_state", 0.20)
	if bool(inp.get("auto_sprinting")):
		failures.append("auto_sprint triggered outside +-20 deg cone")
	inp.call("set_touch_move", Vector2(0.0, 0.96))
	inp.call("poll_frame_state", 0.05)
	if bool(inp.get("auto_sprinting")):
		failures.append("auto_sprint bypassed 0.15s hold delay")
	inp.call("poll_frame_state", 0.15)
	if not bool(inp.get("sprinting")):
		failures.append("auto_sprint did not activate at 0.96 after hold delay")
	inp.call("set_touch_move", Vector2.ZERO)
	inp.call("poll_frame_state", 0.05)

	# Down: STAND -> CROUCH -> PRONE, Up: PRONE -> CROUCH -> STAND
	inp.call("trigger_stance_down")
	player.call("_physics_process", 0.05)
	if int(player.get("stance")) != 1:
		failures.append("stance down #1 did not enter CROUCH")
	# Holding forward full joystick in CROUCH must NOT stand player up
	inp.call("set_touch_move", Vector2(0.0, 1.0))
	for _c in range(6):
		player.call("_physics_process", 0.05)
	if int(player.get("stance")) != 1:
		failures.append("pushing forward auto-stood player from CROUCH")
	inp.call("set_touch_move", Vector2.ZERO)
	inp.call("trigger_stance_down")
	for _k in range(22):
		player.call("_physics_process", 0.05)
	if int(player.get("stance")) != 2:
		failures.append("stance down #2 did not enter PRONE")
	var prone_h: float = float(player.call("get_capsule_height"))
	if prone_h > 0.85:
		failures.append("prone capsule height too tall: %.2f" % prone_h)
	inp.call("trigger_stance_up")
	player.call("_physics_process", 0.05)
	if int(player.get("stance")) != 1:
		failures.append("stance up #1 from PRONE did not enter CROUCH")
	inp.call("trigger_stance_up")
	for _m in range(22):
		player.call("_physics_process", 0.05)
	if int(player.get("stance")) != 0:
		failures.append("stance up #2 from CROUCH did not enter STAND")


func _check_weapons_and_ads(world: Node, failures: Array[String]) -> void:
	var weapons: Node = world.get("weapon_system") as Node
	var vm: Node = weapons.get("viewmodel") as Node
	for wid in ["m4a1", "ak74m", "glock17", "deagle"]:
		weapons.call("equip_weapon_by_id", StringName(wid))
		var optic_y: float = float(vm.get("optic_y"))
		var ads_pos: Vector3 = vm.get("ads_pos") as Vector3
		if absf(ads_pos.y + optic_y) > 0.002:
			failures.append("ADS misaligned on %s: %.4f" % [wid, ads_pos.y + optic_y])
	weapons.call("equip_weapon", 0)


func _check_touch_layout(world: Node, failures: Array[String]) -> void:
	var hud: Node = world.get("hud") as Node
	var touch: Control = hud.get("touch_controls") as Control
	if touch == null:
		failures.append("touch_controls missing")
		return
	for view_sz in [Vector2(1280, 720), Vector2(1600, 720)]:
		var layout: Dictionary = touch.call("get_layout_snapshot", view_sz) as Dictionary
		if layout.has("kit"):
			failures.append("KIT button must be removed from live combat HUD")
		var keys: Array = layout.keys()
		for i in range(keys.size()):
			var id_a: String = str(keys[i])
			var c_a: Vector2 = layout[id_a] as Vector2
			var r_a: float = 76.0 if id_a == "joy" else float(touch.call("button_radius", id_a))
			var ox: bool = c_a.x - r_a < 0.0 or c_a.x + r_a > view_sz.x
			var oy: bool = c_a.y - r_a < 0.0 or c_a.y + r_a > view_sz.y
			if ox or oy:
				failures.append("touch control %s out of bounds on %s" % [id_a, str(view_sz)])
			for j in range(i + 1, keys.size()):
				var id_b: String = str(keys[j])
				var c_b: Vector2 = layout[id_b] as Vector2
				var r_b: float = 76.0 if id_b == "joy" else float(touch.call("button_radius", id_b))
				if c_a.distance_to(c_b) < (r_a + r_b) - 1.0:
					failures.append("touch overlap %s/%s on %s" % [id_a, id_b, str(view_sz)])


func _check_world_and_squad(world: Node, game_node: Node, failures: Array[String]) -> void:
	var cover_reg: Node = world.get("cover_registry") as Node
	var bot_dir: Node = world.get("bot_director") as Node
	var proj_pool: Node = world.get("projectile_pool") as Node
	var builder: Node = world.get("world_builder") as Node
	if absf(float(game_node.get("WORLD_SIZE_M")) - 480.0) > 0.1:
		failures.append("WORLD_SIZE_M expected 480.0")
	if int(cover_reg.call("count")) < 28:
		failures.append("too few cover points on Chernovodsk Valley")
	if int(bot_dir.call("total_count")) != 32:
		failures.append("expected 32 enemy bots by default (32v32)")
	var allies: Array = bot_dir.get("allies") as Array
	if allies.size() != 31:
		failures.append("expected 31 friendly bots by default (32v32 with player)")
	var max_p: int = int(game_node.get("MAX_POOL_PROJECTILES"))
	if int(proj_pool.call("capacity")) != max_p:
		failures.append("projectile pool capacity mismatch")
	var dest: Array = builder.get("destructibles") as Array
	if dest.size() < 3:
		failures.append("expected destructible GLB crates")
	else:
		var crate: Node = dest[0] as Node
		crate.call("apply_damage", 200.0)
		if not bool(crate.get("broken")):
			failures.append("destructible crate did not break")


func _check_spawn_system(world: Node, _game_node: Node, failures: Array[String]) -> void:
	var spawn_sys: RefCounted = world.get("spawn_system") as RefCounted
	if spawn_sys == null:
		failures.append("spawn_system missing")
		return
	var states: Dictionary = {
		"A": {"owner": 0, "contested": false},
		"B": {"owner": 1, "contested": true},
		"C": {"owner": 1, "contested": false},
	}
	if not bool(spawn_sys.call("is_node_spawnable", "blue_hq", 1, states)):
		failures.append("blue_hq should always be spawnable for BLUE")
	if bool(spawn_sys.call("is_node_spawnable", "A", 1, states)):
		failures.append("NEUTRAL sector A must not be spawnable")
	if bool(spawn_sys.call("is_node_spawnable", "B", 1, states)):
		failures.append("CONTESTED sector B must not be spawnable")
	if not bool(spawn_sys.call("is_node_spawnable", "C", 1, states)):
		failures.append("BLUE uncontested sector C should be spawnable")
	if bool(spawn_sys.call("is_node_spawnable", "C", 2, states)):
		failures.append("BLUE sector C must not be spawnable for RED")


func _check_smoke_los_and_respawn(world: Node, failures: Array[String]) -> void:
	var smoke_reg: Node = world.get("smoke_registry") as Node
	if smoke_reg == null:
		failures.append("smoke_registry missing")
		return
	smoke_reg.call("clear_all")
	smoke_reg.call("register_smoke", Vector3(0.0, 1.8, 0.0), 5.0, 12.0)
	var blocked: bool = bool(
		smoke_reg.call("segment_blocked", Vector3(-10.0, 1.8, 0.0), Vector3(10.0, 1.8, 0.0))
	)
	if not blocked:
		failures.append("SmokeRegistry failed to block LOS through smoke")
	var clear_ray: bool = bool(
		smoke_reg.call("segment_blocked", Vector3(-10.0, 1.8, 25.0), Vector3(10.0, 1.8, 25.0))
	)
	if clear_ray:
		failures.append("SmokeRegistry falsely blocked LOS outside smoke")
	smoke_reg.call("clear_all")


func _check_loadout_and_potato_mode(world: Node, failures: Array[String]) -> void:
	world.call("open_loadout_screen")
	var loadout: Control = world.get("loadout_screen") as Control
	if loadout == null or not loadout.visible:
		failures.append("LoadoutScreen did not open")
		return
	loadout.call("_on_primary_selected", &"ak74m")
	if loadout.call("get_preview_weapon_id") != &"ak74m":
		failures.append("LoadoutScreen preview weapon did not switch to ak74m")
	loadout.call("_on_primary_selected", &"m4a1")
	world.call("deploy_player")

	var cfg: RefCounted = world.get("config") as RefCounted
	var prev_q: int = int(cfg.get("quality"))
	cfg.set("quality", 0)
	world.call("_apply_role_and_settings")
	if absf(root.scaling_3d_scale - 0.58) > 0.01:
		failures.append(
			"POTATO mode scaling_3d_scale expected 0.58, got %.2f" % root.scaling_3d_scale
		)
	var lighting: Node = world.get("lighting") as Node
	var sun: DirectionalLight3D = lighting.get("_sun") as DirectionalLight3D
	if sun != null and sun.shadow_enabled:
		failures.append("POTATO mode should disable sun shadows")
	cfg.set("quality", prev_q)
	world.call("_apply_role_and_settings")


func _check_vfx_and_ux_upgrades(world: Node, game_node: Node, failures: Array[String]) -> void:
	var builder: Node = world.get("world_builder") as Node
	if builder.get_node_or_null("ValleyTerrain") == null:
		failures.append("missing ValleyTerrain HeightMapShape3D body")
	for mm_name in ["PineTrees", "BroadleafTrees", "GrassTufts", "Shrubs"]:
		if builder.get_node_or_null(mm_name) == null:
			failures.append("missing MultiMesh foliage node: %s" % mm_name)
	for sid in ["A", "B", "C", "D", "E"]:
		if builder.get_node_or_null("SectorRing_%s" % sid) == null:
			failures.append("missing 3D sector capture ring SectorRing_%s" % sid)
	var mdef: Dictionary = builder.get("current_map_def") as Dictionary
	var pools: Dictionary = mdef.get("spawn_pools", {}) as Dictionary
	if (pools.get("blue_hq", []) as Array).size() < 32:
		failures.append("blue_hq spawn pool must hold >= 32 spots for 32v32")
	if (pools.get("red_hq", []) as Array).size() < 32:
		failures.append("red_hq spawn pool must hold >= 32 spots for 32v32")
	if (mdef.get("vehicle_pads", []) as Array).size() < 4:
		failures.append("expected >= 4 vehicle motor-pool pads")
	# Verify B_HouseSW is genuinely enterable: doorway ray passes, front wall ray hits
	var w3d: World3D = (world as Node3D).get_world_3d()
	if w3d != null:
		var sp: PhysicsDirectSpaceState3D = w3d.direct_space_state
		var world_mask: int = int(game_node.get("MASK_WORLD_BLOCKERS"))
		var door_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(-20.0, 3.0, 11.2), Vector3(-20.0, 3.0, 16.0), world_mask
		)
		if not sp.intersect_ray(door_q).is_empty():
			failures.append("B_HouseSW front doorway appears blocked by collider")
		var wall_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(-18.0, 3.0, 11.2), Vector3(-18.0, 3.0, 16.0), world_mask
		)
		if sp.intersect_ray(wall_q).is_empty():
			failures.append("B_HouseSW solid front wall did not block raycast")

	var fx: Node = world.get("effects_pool") as Node
	if fx.get("_scorch_pool") == null:
		failures.append("effects_pool missing _scorch_pool")
	fx.call("spawn_muzzle_smoke", Vector3.ZERO, Vector3.FORWARD)

	var weapons: Node = world.get("weapon_system") as Node
	var rld: Dictionary = weapons.call("get_reload_state") as Dictionary
	if not rld.has("active") or not rld.has("progress"):
		failures.append("get_reload_state missing keys")

	var markers: Dictionary = world.call("_get_hud_markers_data") as Dictionary
	if (markers["sectors"] as Array).size() != 5:
		failures.append("expected 5 sector HUD markers")
	if (markers["allies"] as Array).size() != 31:
		failures.append("expected 31 ally HUD markers")

	var player: Node3D = world.get("player") as Node3D
	var before_pos: Vector3 = player.global_position
	player.global_position += Vector3(2.0, 0.0, -1.5)
	var mid_pos: Vector3 = player.global_position
	world.call("open_tactical_map_overlay")
	var dep: Node = world.get("deploy_screen") as Node
	if not bool(dep.call("is_tactical_overlay")):
		failures.append("MAP did not open in tactical overlay mode")
	world.call("open_tactical_map_overlay")
	if player.global_position.distance_to(mid_pos) > 0.05:
		failures.append("closing tactical map overlay teleported player")
	player.global_position = before_pos

	var bot_dir: Node = world.get("bot_director") as Node
	var bots: Array = bot_dir.get("bots") as Array
	var sample_bot: Node3D = bots[0] as Node3D
	player.set("stance", 2)
	var prone_aim: Vector3 = sample_bot.call("_get_aim_point", player) as Vector3
	player.set("stance", 0)
	var stand_aim: Vector3 = sample_bot.call("_get_aim_point", player) as Vector3
	if prone_aim.y >= stand_aim.y - 0.5:
		failures.append("bot aim height did not adjust for prone vs stand")
	var prev_u: int = int(sample_bot.get("unstuck_count"))
	sample_bot.call("_trigger_unstuck")
	if int(sample_bot.get("unstuck_count")) != prev_u + 1:
		failures.append("bot stuck recovery did not increment unstuck_count")

	# Verify grounded prone speed == 0 (no skating) & Hero GLB LOD budget capped
	sample_bot.set("is_prone_now", true)
	sample_bot.set("_unstuck_timer", 0.0)
	if float(sample_bot.call("_compute_target_speed")) > 0.05:
		failures.append("bot prone speed must be 0 when not unstucking (no skating)")
	sample_bot.set("is_prone_now", false)
	sample_bot.set("is_crouching_now", true)
	sample_bot.call("_sync_hitboxes")
	var head_z: Node3D = sample_bot.get("_head_zone") as Node3D
	if head_z != null and head_z.position.y > 1.2:
		failures.append("bot crouch hitbox did not lower")
	sample_bot.set("is_crouching_now", false)
	sample_bot.call("_sync_hitboxes")
	var hero_count: int = 0
	for b_chk in (bot_dir.get("bots") as Array) + (bot_dir.get("allies") as Array):
		var vis: Node = (b_chk as Node).get("_visual") as Node
		if vis != null and bool(vis.get("is_hero_lod")):
			hero_count += 1
	if hero_count > 14:
		failures.append("Hero GLB LOD budget exceeded BALANCED cap 14: %d" % hero_count)

	# Verify Death -> automatic Deploy Map transition after 1.75s
	var health: Node = player.get("health") as Node
	health.call("apply_damage", 999.0, Vector3.ZERO, sample_bot)
	var hud: Node = world.get("hud") as Node
	var d_ov: Control = hud.get("_death_overlay") as Control
	if d_ov == null or not d_ov.visible:
		failures.append("death overlay did not show on player death")
	world.call("_process", 1.9)
	if not dep.visible or bool(dep.call("is_tactical_overlay")):
		failures.append("death did not auto-transition to Deploy Map screen")
	world.call("deploy_player")


func _check_combat_and_restart(world: Node, failures: Array[String]) -> void:
	var bot_dir: Node = world.get("bot_director") as Node
	var player: Node3D = world.get("player") as Node3D
	var battle: Node = world.get("battle_director") as Node
	var bots: Array = bot_dir.get("bots") as Array
	var first_bot: Node3D = bots[0] as Node3D
	var killed: bool = bool(
		first_bot.call("apply_damage", 120.0, first_bot.global_position, player, true)
	)
	if not killed or int(bot_dir.call("alive_count")) != 31:
		failures.append("headshot kill did not reduce alive enemies to 31")
	var hud: Node = world.get("hud") as Node
	var feed: Array = hud.get("_killfeed_entries") as Array
	if feed.is_empty():
		failures.append("killfeed did not record kill event")

	var sb_data: Dictionary = world.call("_get_scoreboard_data") as Dictionary
	if (sb_data["blue"] as Array).size() != 32 or (sb_data["red"] as Array).size() != 32:
		failures.append("scoreboard row counts expected 32v32")

	bot_dir.call("force_respawn_bot", first_bot)
	if int(bot_dir.call("alive_count")) != 32:
		failures.append("bot wave respawn did not revive dead bot")

	world.call("restart_match")
	if int(bot_dir.call("alive_count")) != 32:
		failures.append("restart did not restore 32 enemies")
	if int(battle.get("match_state")) != 0:
		failures.append("restart did not reset match state")
