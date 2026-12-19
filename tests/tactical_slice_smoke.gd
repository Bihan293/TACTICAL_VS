extends SceneTree

## Headless integration smoke test for the full TACTICAL VS vertical slice.
## Avoids direct autoload references at parse time so Godot --script loads it cleanly.
## Run: godot --headless --path . --script res://tests/tactical_slice_smoke.gd


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var failures: Array[String] = []
	var packed: PackedScene = load("res://scenes/world/tactical_slice.tscn") as PackedScene
	if packed == null:
		push_error("[SliceSmoke] Failed to load tactical_slice.tscn")
		quit(1)
		return

	var game_node: Node = root.get_node_or_null("/root/Game")
	if game_node == null:
		push_error("[SliceSmoke] Autoload /root/Game is missing")
		quit(1)
		return

	var world: Node = packed.instantiate()
	if world == null:
		push_error("[SliceSmoke] Failed to instantiate tactical_slice.tscn")
		quit(1)
		return

	root.add_child(world)
	await process_frame
	await physics_frame

	var cover_reg: Node = world.get("cover_registry") as Node
	var bot_dir: Node = world.get("bot_director") as Node
	var proj_pool: Node = world.get("projectile_pool") as Node
	var builder: Node = world.get("world_builder") as Node
	var player: Node = world.get("player") as Node
	var weapons: Node = world.get("weapon_system") as Node
	var battle: Node = world.get("battle_director") as Node

	if cover_reg == null or int(cover_reg.call("count")) < 8:
		failures.append("too few cover points")
	if bot_dir == null or int(bot_dir.call("total_count")) != 6:
		failures.append("expected 6 squad bots")
	var max_proj: int = int(game_node.get("MAX_POOL_PROJECTILES"))
	if proj_pool == null or int(proj_pool.call("capacity")) != max_proj:
		failures.append("projectile pool capacity mismatch")
	if builder == null or (builder.get("destructibles") as Array).size() < 4:
		failures.append("expected destructible cover pieces")
	if player == null or player.get("camera_rig") == null:
		failures.append("player camera rig missing")
	if weapons == null or weapons.call("get_current_weapon") == null:
		failures.append("active weapon data missing")

	if bot_dir != null and player != null:
		var bots: Array = bot_dir.get("bots") as Array
		if not bots.is_empty():
			var first_bot: Node3D = bots[0] as Node3D
			var killed: bool = bool(
				first_bot.call("apply_damage", 120.0, first_bot.global_position, player, true)
			)
			if not killed or not bool(first_bot.get("is_dead")):
				failures.append("headshot damage did not eliminate bot")
			if int(bot_dir.call("alive_count")) != 5:
				failures.append("alive count did not drop to 5 after kill")

	world.call("restart_match")
	await process_frame
	if bot_dir != null and int(bot_dir.call("alive_count")) != 6:
		failures.append("restart did not restore full bot squad")
	if battle != null and int(battle.get("match_state")) != 0:
		failures.append("restart did not reset match state")

	if failures.is_empty():
		print("TACTICAL_SLICE_SMOKE_OK")
		quit(0)
		return

	for msg in failures:
		push_error("[SliceSmoke] " + msg)
	print("TACTICAL_SLICE_SMOKE_FAILED | %d issue(s)" % failures.size())
	quit(1)
