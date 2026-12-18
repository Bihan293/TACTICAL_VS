extends Control

## Phase 0 smoke test. The scene must boot on desktop and Android and report
## a green status only when the mobile-first project contract is intact.

const EXPECTED_RENDERER: String = "mobile"
const EXPECTED_PHYSICS: String = "Jolt Physics"
const MIN_GODOT_MAJOR: int = 4
const MIN_GODOT_MINOR: int = 4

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

@onready var status_label: Label = %Status
@onready var info_label: Label = %Info


func _ready() -> void:
	var failures: Array[String] = []
	var version: Dictionary = Engine.get_version_info()
	var version_string: String = str(version.get("string", "unknown"))
	var major: int = int(version.get("major", 0))
	var minor: int = int(version.get("minor", 0))

	if major < MIN_GODOT_MAJOR or (major == MIN_GODOT_MAJOR and minor < MIN_GODOT_MINOR):
		failures.append(
			"Godot %d.%d+ required, running %s" % [MIN_GODOT_MAJOR, MIN_GODOT_MINOR, version_string]
		)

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

	if get_node_or_null("/root/Game") == null:
		failures.append("autoload Game is missing")
	if get_node_or_null("/root/EventBus") == null:
		failures.append("autoload EventBus is missing")

	var adapter: String = RenderingServer.get_video_adapter_name()
	var window_size: Vector2i = DisplayServer.window_get_size()
	var lines: PackedStringArray = []
	lines.append("Godot %s · %s" % [version_string, OS.get_name()])
	lines.append("Renderer: %s · %s" % [renderer, adapter])
	lines.append("Physics: %s" % physics_engine)
	lines.append("Viewport: %d × %d" % [window_size.x, window_size.y])
	lines.append("Layers: %d checked" % EXPECTED_LAYERS.size())
	info_label.text = "\n".join(lines)

	if failures.is_empty():
		status_label.text = "PHASE 0 OK — mobile project configured"
		status_label.add_theme_color_override("font_color", Color(0.55, 0.82, 0.58))
		var message: String = (
			"[Phase 0] OK | Godot=%s | renderer=%s | adapter=%s | physics=%s"
			% [version_string, renderer, adapter, physics_engine]
		)
		print(message)
	else:
		status_label.text = "PHASE 0 FAILED — %d issue(s), see console" % failures.size()
		status_label.add_theme_color_override("font_color", Color(0.92, 0.36, 0.36))
		for failure in failures:
			push_error("[Phase 0] " + failure)
		print("[Phase 0] FAILED | %d issue(s)" % failures.size())
