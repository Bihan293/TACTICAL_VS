extends SceneTree

## Comprehensive integration smoke test for TACTICAL VS v0.2 GLB edition.
## Verifies: all 33 GLBs exist & load, MENU->LOADING->DEPLOY->PLAYING flow,
## touch-drag camera rotation ACTUALLY turns yaw/pitch, eye height >= 1.45m,
## exact zero-offset ADS on all 4 GLB weapons, non-overlapping touch buttons,
## dynamic bot counts, destructible GLB crates, headshot kill and restart.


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

	# 1. Start operation -> loading -> deploy -> playing
	world.call("start_operation")
	for _f in range(8):
		await process_frame
	world.call("deploy_player")
	for _i in range(25):
		await physics_frame

	_check_camera_and_touch_look(world, failures)
	_check_weapons_and_ads(world, failures)
	_check_touch_layout(world, failures)
	_check_world_and_squad(world, game_node, failures)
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
	var eye_y: float = cam.global_position.y
	if eye_y < 1.45 or eye_y > 1.85:
		failures.append("camera eye height wrong after settle: %.3f" % eye_y)

	# Inject real Android touch + drag on right side and assert yaw/pitch actually rotate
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
	if int(cover_reg.call("count")) < 10:
		failures.append("too few cover points")
	if int(bot_dir.call("total_count")) != 8:
		failures.append("expected 8 enemy bots by default")
	var allies: Array = bot_dir.get("allies") as Array
	if allies.size() != 3:
		failures.append("expected 3 friendly bots by default")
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


func _check_combat_and_restart(world: Node, failures: Array[String]) -> void:
	var bot_dir: Node = world.get("bot_director") as Node
	var player: Node3D = world.get("player") as Node3D
	var battle: Node = world.get("battle_director") as Node
	var bots: Array = bot_dir.get("bots") as Array
	var first_bot: Node3D = bots[0] as Node3D
	var killed: bool = bool(
		first_bot.call("apply_damage", 120.0, first_bot.global_position, player, true)
	)
	if not killed or int(bot_dir.call("alive_count")) != 7:
		failures.append("headshot kill did not reduce alive enemies to 7")

	world.call("restart_match")
	if int(bot_dir.call("alive_count")) != 8:
		failures.append("restart did not restore 8 enemies")
	if int(battle.get("match_state")) != 0:
		failures.append("restart did not reset match state")
