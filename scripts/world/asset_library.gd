class_name AssetLibrary
extends RefCounted

## Centralized cache and instancer for all 33 validated GLB models in
## res://assets/models/tvs/. Enforces render layers, rotation convention
## (GLB +Z forward -> Godot -Z forward), visibility range and mobile shadows.

const BASE_DIR: String = "res://assets/models/tvs/"

const ALL_MODELS: Array[String] = [
	"weapons/rifle_m4.glb",
	"weapons/rifle_ak.glb",
	"weapons/pistol_9mm.glb",
	"weapons/pistol_heavy.glb",
	"soldiers/soldier_blue.glb",
	"soldiers/soldier_blue_leader.glb",
	"soldiers/soldier_red.glb",
	"soldiers/soldier_red_leader.glb",
	"vehicles/hummer.glb",
	"vehicles/car_sedan.glb",
	"vehicles/car_hatchback.glb",
	"vehicles/van.glb",
	"vehicles/car_burned.glb",
	"vehicles/car_burned_van.glb",
	"buildings/house_brick_2f.glb",
	"buildings/house_plaster_1f.glb",
	"buildings/house_ruined.glb",
	"props/crate_wood.glb",
	"props/crate_military.glb",
	"props/ammo_box.glb",
	"props/barrel.glb",
	"props/barrel_blue.glb",
	"props/barrel_olive.glb",
	"props/barrel_yellow.glb",
	"props/barrel_burned.glb",
	"props/sandbag_wall.glb",
	"props/barrier_jersey.glb",
	"props/road_block.glb",
	"props/tank_trap.glb",
	"props/street_lamp.glb",
	"props/tree_pine.glb",
	"props/tree_dead.glb",
	"props/rubble_pile.glb",
]

static var _cache: Dictionary = {}


static func preload_batch(paths: Array[String]) -> void:
	for rel in paths:
		get_scene(rel)


static func get_scene(rel_path: String) -> PackedScene:
	if _cache.has(rel_path):
		return _cache[rel_path] as PackedScene
	var full: String = BASE_DIR + rel_path
	if not ResourceLoader.exists(full):
		push_error("[AssetLibrary] Missing GLB: " + full)
		return null
	var packed: PackedScene = load(full) as PackedScene
	if packed != null:
		_cache[rel_path] = packed
	return packed


static func instantiate_model(
	rel_path: String,
	render_layer: int,
	cast_shadow: bool,
	rot_y_deg: float = 180.0,
	vis_end: float = 0.0
) -> Node3D:
	var packed: PackedScene = get_scene(rel_path)
	if packed == null:
		return Node3D.new()
	var inst: Node3D = packed.instantiate() as Node3D
	inst.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	_configure_visuals(inst, render_layer, cast_shadow, vis_end)
	return inst


static func _configure_visuals(
	node: Node, render_layer: int, cast_shadow: bool, vis_end: float
) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.layers = render_layer
		mi.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if cast_shadow
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		if vis_end > 0.0:
			mi.visibility_range_end = vis_end
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for child in node.get_children():
		_configure_visuals(child, render_layer, cast_shadow, vis_end)
