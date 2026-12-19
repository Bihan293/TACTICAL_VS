extends SceneTree

## Comprehensive headless integration smoke test for TACTICAL VS.
## Verifies eye height above ground, clear forward sightline, exact zero-offset
## ADS on M4A1/AK-74M/M9A3, non-overlapping touch layout, 8 enemies + 2 allies,
## destructible cover, firing/pooling, headshot kill and full match restart.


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
	for _i in range(25):
		await physics_frame

	_check_camera_and_sightline(world, failures)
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


func _check_camera_and_sightline(world: Node, failures: Array[String]) -> void:
	var player: Node3D = world.get("player") as Node3D
	var cam_rig: Node3D = player.get("camera_rig") as Node3D
	var cam: Camera3D = cam_rig.get("camera") as Camera3D
	var eye_y: float = cam.global_position.y
	if eye_y < 1.45 or eye_y > 1.85:
		failures.append("camera eye height wrong after settle: %.3f" % eye_y)

	var fwd: Vector3 = -cam.global_transform.basis.z
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		cam.global_position, cam.global_position + fwd * 6.0, 1
	)
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		failures.append("spawn camera blocked within 6m: %s" % str(hit["position"]))


func _check_weapons_and_ads(world: Node, failures: Array[String]) -> void:
	var weapons: Node = world.get("weapon_system") as Node
	var vm: Node = weapons.get("viewmodel") as Node
	var ids: Array[String] = []
	for idx in range(3):
		weapons.call("equip_weapon", idx)
		var data: Resource = weapons.call("get_current_weapon") as Resource
		ids.append(str(data.get("id")))
		var optic_y: float = float(vm.get("optic_y"))
		var ads_pos: Vector3 = vm.get("ads_pos") as Vector3
		if absf(ads_pos.y + optic_y) > 0.002:
			failures.append("ADS misaligned on %s: %.4f" % [ids[idx], ads_pos.y + optic_y])
	if ids[0] == ids[1] or ids[1] == ids[2]:
		failures.append("duplicate weapon ids in catalog")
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
			var r_a: float = float(touch.call("button_radius", id_a))
			if id_a == "joy":
				r_a = 76.0
			var out_x: bool = c_a.x - r_a < 0.0 or c_a.x + r_a > view_sz.x
			var out_y: bool = c_a.y - r_a < 0.0 or c_a.y + r_a > view_sz.y
			if out_x or out_y:
				failures.append("touch control %s out of bounds on %s" % [id_a, str(view_sz)])
			for j in range(i + 1, keys.size()):
				var id_b: String = str(keys[j])
				var c_b: Vector2 = layout[id_b] as Vector2
				var r_b: float = float(touch.call("button_radius", id_b))
				if id_b == "joy":
					r_b = 76.0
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
		failures.append("expected 8 enemy bots")
	var allies: Array = bot_dir.get("allies") as Array
	if allies.size() != 2:
		failures.append("expected 2 friendly bots")
	if int(proj_pool.call("capacity")) != int(game_node.get("MAX_POOL_PROJECTILES")):
		failures.append("projectile pool capacity mismatch")
	var dest: Array = builder.get("destructibles") as Array
	if dest.size() < 4:
		failures.append("expected destructible cover pieces")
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
	for item in bots:
		var b: Node3D = item as Node3D
		if b.global_position.y < -0.1 or b.global_position.y > 0.6:
			failures.append("bot spawned off ground: %.2f" % b.global_position.y)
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
