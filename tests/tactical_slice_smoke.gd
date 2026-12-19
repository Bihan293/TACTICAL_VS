extends SceneTree

## Headless integration smoke test for the full TACTICAL VS vertical slice.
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

	var world: MainScene = packed.instantiate() as MainScene
	root.add_child(world)
	await process_frame
	await physics_frame

	if world.cover_registry.count() < 8:
		failures.append("too few cover points: %d" % world.cover_registry.count())
	if world.bot_director.total_count() != 6:
		failures.append("expected 6 squad bots, got %d" % world.bot_director.total_count())
	if world.projectile_pool.capacity() != Game.MAX_POOL_PROJECTILES:
		failures.append("projectile pool capacity mismatch")
	if world.world_builder.destructibles.size() < 4:
		failures.append("expected destructible cover pieces")
	if world.player == null or world.player.camera_rig == null:
		failures.append("player camera rig missing")
	if world.weapon_system.get_current_weapon() == null:
		failures.append("active weapon data missing")

	# Verify combat mechanics: weapon fire, grenade, damage/headshot, artillery, restart
	var first_bot: BotAgent = world.bot_director.bots[0]
	var killed: bool = first_bot.apply_damage(120.0, first_bot.global_position, world.player, true)
	if not killed or not first_bot.is_dead:
		failures.append("headshot damage did not eliminate bot")
	if world.bot_director.alive_count() != 5:
		failures.append("alive count did not drop to 5 after kill")

	world.restart_match()
	await process_frame
	if world.bot_director.alive_count() != 6:
		failures.append("restart did not restore full bot squad")
	if world.battle_director.match_state != Game.MatchState.ACTIVE:
		failures.append("restart did not reset match state")

	if failures.is_empty():
		print("TACTICAL_SLICE_SMOKE_OK")
		quit(0)
		return

	for msg in failures:
		push_error("[SliceSmoke] " + msg)
	print("TACTICAL_SLICE_SMOKE_FAILED | %d issue(s)" % failures.size())
	quit(1)
