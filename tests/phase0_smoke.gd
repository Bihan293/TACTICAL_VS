extends SceneTree

## Headless Phase 0 check.
## Run: godot --headless --path . --script res://tests/phase0_smoke.gd

const EXPECTED_RENDERER: String = "mobile"
const EXPECTED_PHYSICS: String = "Jolt Physics"
const EXPECTED_LAYERS: Dictionary = {
	"layer_names/3d_physics/layer_1": "world_static",
	"layer_names/3d_physics/layer_2": "world_destructible",
	"layer_names/3d_physics/layer_3": "player",
	"layer_names/3d_physics/layer_4": "enemy",
	"layer_names/3d_physics/layer_5": "bullet",
	"layer_names/3d_physics/layer_6": "hitbox",
	"layer_names/3d_physics/layer_7": "cover",
	"layer_names/3d_physics/layer_8": "trigger",
	"layer_names/3d_physics/layer_9": "pickup",
	"layer_names/3d_physics/layer_10": "vehicle",
}
const REQUIRED_AUTOLOADS: Dictionary = {
	"autoload/Game": "res://scripts/core/game.gd",
	"autoload/EventBus": "res://scripts/core/event_bus.gd",
}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var failures: Array[String] = []

	var renderer: String = str(
		ProjectSettings.get_setting("rendering/renderer/rendering_method", "")
	)
	if renderer != EXPECTED_RENDERER:
		failures.append("renderer is '%s', expected '%s'" % [renderer, EXPECTED_RENDERER])

	var etc2_astc: bool = bool(
		ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc", false)
	)
	if not etc2_astc:
		failures.append("ETC2/ASTC VRAM compression is disabled")

	var physics_engine: String = str(ProjectSettings.get_setting("physics/3d/physics_engine", ""))
	if physics_engine != EXPECTED_PHYSICS:
		failures.append(
			"physics engine is '%s', expected '%s'" % [physics_engine, EXPECTED_PHYSICS]
		)

	for setting_key in EXPECTED_LAYERS:
		var key: String = str(setting_key)
		var expected_name: String = str(EXPECTED_LAYERS[setting_key])
		var actual_name: String = str(ProjectSettings.get_setting(key, ""))
		if actual_name != expected_name:
			failures.append("%s is '%s', expected '%s'" % [key, actual_name, expected_name])

	for setting_key in REQUIRED_AUTOLOADS:
		var key: String = str(setting_key)
		var expected_path: String = str(REQUIRED_AUTOLOADS[setting_key])
		var actual_value: String = str(ProjectSettings.get_setting(key, ""))
		if not actual_value.ends_with(expected_path):
			failures.append("%s is '%s', expected path '%s'" % [key, actual_value, expected_path])

	if not ResourceLoader.exists("res://scenes/dev/bootstrap.tscn"):
		failures.append("bootstrap scene is missing")

	if failures.is_empty():
		print("PHASE0_SMOKE_OK")
		quit(0)
		return

	for failure in failures:
		push_error("[Phase 0] " + failure)
	print("PHASE0_SMOKE_FAILED | %d issue(s)" % failures.size())
	quit(1)
