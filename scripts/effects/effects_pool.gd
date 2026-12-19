class_name EffectsPool
extends Node3D

## Prewarmed zero-allocation pools for impact bursts, bullet decals, ejected
## brass casings, explosion fireballs and tactical smoke clouds.

var _impact_pool: ObjectPool
var _decal_pool: ObjectPool
var _casing_pool: ObjectPool
var _explosion_pool: ObjectPool
var _smoke_pool: ObjectPool
var _muzzle_flash: Node3D
var _muzzle_light: OmniLight3D
var _muzzle_timer: float = 0.0
var _decal_tex: ImageTexture
var _active_bursts: Array[Dictionary] = []
var _active_casings: Array[Dictionary] = []
var _active_explosions: Array[Dictionary] = []
var _active_smoke: Array[Dictionary] = []


func _ready() -> void:
	_decal_tex = ProceduralTextures.get_bullet_decal()
	_impact_pool = _create_pool("ImpactPool", Game.MAX_POOL_IMPACTS, _make_impact_node)
	_decal_pool = _create_pool("DecalPool", Game.MAX_POOL_DECALS, _make_decal_node)
	_casing_pool = _create_pool("CasingPool", Game.MAX_POOL_CASINGS, _make_casing_node)
	_explosion_pool = _create_pool("ExplosionPool", Game.MAX_POOL_EXPLOSIONS, _make_explosion_node)
	_smoke_pool = _create_pool("SmokePool", Game.MAX_POOL_SMOKE, _make_smoke_node)
	_build_muzzle_flash()
	EventBus.bullet_impact.connect(_on_bullet_impact)
	EventBus.explosion_occurred.connect(_on_explosion_occurred)


func _process(delta: float) -> void:
	if _muzzle_timer > 0.0:
		_muzzle_timer -= delta
		if _muzzle_timer <= 0.0:
			_muzzle_flash.visible = false
			_muzzle_light.visible = false
	_tick_bursts(delta)
	_tick_casings(delta)
	_tick_explosions(delta)
	_tick_smoke(delta)


func spawn_muzzle_flash(world_pos: Vector3, scale_val: float = 1.0) -> void:
	_muzzle_flash.global_position = world_pos
	_muzzle_flash.scale = Vector3.ONE * randf_range(0.75, 1.35) * scale_val
	_muzzle_flash.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	_muzzle_flash.visible = true
	_muzzle_light.global_position = world_pos
	_muzzle_light.light_energy = 3.2 * scale_val
	_muzzle_light.visible = true
	_muzzle_timer = 0.042


func spawn_casing(world_pos: Vector3, right_dir: Vector3, up_dir: Vector3) -> void:
	var item: Node3D = _casing_pool.acquire()
	if item == null:
		return
	item.global_position = world_pos
	item.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	var vel: Vector3 = (
		right_dir * randf_range(2.2, 3.6)
		+ up_dir * randf_range(1.6, 2.8)
		+ Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
	)
	_active_casings.append({"node": item, "vel": vel, "life": 1.35})


func spawn_smoke_cloud(world_pos: Vector3, radius: float = 4.2, duration: float = 9.0) -> void:
	var item: Node3D = _smoke_pool.acquire()
	if item == null:
		return
	item.global_position = world_pos + Vector3(0.0, 1.6, 0.0)
	item.scale = Vector3.ONE * 0.4
	(
		_active_smoke
		. append(
			{
				"node": item,
				"life": duration,
				"max_life": duration,
				"target_scale": radius,
			}
		)
	)


func reset_effects() -> void:
	_active_bursts.clear()
	_active_casings.clear()
	_active_explosions.clear()
	_active_smoke.clear()
	_muzzle_flash.visible = false
	_muzzle_light.visible = false
	_impact_pool.release_all()
	_decal_pool.release_all()
	_casing_pool.release_all()
	_explosion_pool.release_all()
	_smoke_pool.release_all()


func _create_pool(pool_name: String, cap: int, factory: Callable) -> ObjectPool:
	var pool: ObjectPool = ObjectPool.new()
	pool.name = pool_name
	add_child(pool)
	pool.setup(cap, factory)
	return pool


func _build_muzzle_flash() -> void:
	_muzzle_flash = Node3D.new()
	_muzzle_flash.name = "MuzzleFlash"
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.78, 0.30, 0.94)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var sizes: Array[Vector3] = [
		Vector3(0.24, 0.06, 0.02),
		Vector3(0.06, 0.24, 0.02),
		Vector3(0.05, 0.05, 0.26),
	]
	for i in range(sizes.size()):
		var blade: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = sizes[i]
		blade.mesh = box
		blade.material_override = mat
		blade.layers = Game.RENDER_EFFECTS
		blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_muzzle_flash.add_child(blade)
	_muzzle_flash.visible = false
	add_child(_muzzle_flash)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.name = "MuzzleFlashLight"
	_muzzle_light.light_color = Color(1.0, 0.72, 0.34)
	_muzzle_light.light_energy = 3.2
	_muzzle_light.omni_range = 7.5
	_muzzle_light.shadow_enabled = false
	_muzzle_light.visible = false
	add_child(_muzzle_light)


func _on_bullet_impact(pos: Vector3, normal: Vector3, surface: StringName) -> void:
	var burst: Node3D = _impact_pool.acquire()
	if burst != null:
		burst.global_position = pos + normal * 0.04
		burst.scale = Vector3.ONE * 0.65
		var burst_mesh: MeshInstance3D = burst as MeshInstance3D
		var mat: StandardMaterial3D = burst_mesh.material_override as StandardMaterial3D
		mat.albedo_color = _impact_color(surface)
		_active_bursts.append({"node": burst, "life": 0.24, "max_life": 0.24})

	if surface == Game.SURFACE_FLESH:
		return
	var decal: Node3D = _decal_pool.acquire()
	if decal != null:
		decal.global_position = pos + normal * 0.015
		if absf(normal.dot(Vector3.UP)) < 0.98:
			decal.look_at(pos + normal * 1.0, Vector3.UP)
		else:
			decal.rotation = Vector3(deg_to_rad(-90.0), randf() * TAU, 0.0)


func _on_explosion_occurred(pos: Vector3, radius: float) -> void:
	var ball: Node3D = _explosion_pool.acquire()
	if ball != null:
		ball.global_position = pos + Vector3(0.0, 0.9, 0.0)
		ball.scale = Vector3.ONE * 0.6
		_active_explosions.append(
			{"node": ball, "life": 0.55, "max_life": 0.55, "target_scale": radius * 0.9}
		)
	spawn_smoke_cloud(pos, radius * 0.55, 5.5)


func _tick_bursts(delta: float) -> void:
	var i: int = _active_bursts.size() - 1
	while i >= 0:
		var entry: Dictionary = _active_bursts[i]
		var life: float = float(entry["life"]) - delta
		if life <= 0.0:
			_impact_pool.release(entry["node"] as Node3D)
			_active_bursts.remove_at(i)
		else:
			entry["life"] = life
			var node: Node3D = entry["node"] as Node3D
			var u: float = 1.0 - life / float(entry["max_life"])
			node.scale = Vector3.ONE * lerpf(0.65, 1.8, u)
		i -= 1


func _tick_casings(delta: float) -> void:
	var i: int = _active_casings.size() - 1
	while i >= 0:
		var entry: Dictionary = _active_casings[i]
		var life: float = float(entry["life"]) - delta
		if life <= 0.0:
			_casing_pool.release(entry["node"] as Node3D)
			_active_casings.remove_at(i)
		else:
			entry["life"] = life
			var node: Node3D = entry["node"] as Node3D
			var vel: Vector3 = entry["vel"] as Vector3
			vel.y -= 12.0 * delta
			node.global_position += vel * delta
			if node.global_position.y < 0.03:
				node.global_position.y = 0.03
				vel.y = absf(vel.y) * 0.32
				vel.x *= 0.65
				vel.z *= 0.65
			entry["vel"] = vel
			node.rotate_x(delta * 10.0)
			node.rotate_z(delta * 7.0)
		i -= 1


func _tick_explosions(delta: float) -> void:
	var i: int = _active_explosions.size() - 1
	while i >= 0:
		var entry: Dictionary = _active_explosions[i]
		var life: float = float(entry["life"]) - delta
		if life <= 0.0:
			_explosion_pool.release(entry["node"] as Node3D)
			_active_explosions.remove_at(i)
		else:
			entry["life"] = life
			var node: Node3D = entry["node"] as Node3D
			var u: float = 1.0 - life / float(entry["max_life"])
			node.scale = Vector3.ONE * lerpf(0.6, float(entry["target_scale"]), u)
		i -= 1


func _tick_smoke(delta: float) -> void:
	var i: int = _active_smoke.size() - 1
	while i >= 0:
		var entry: Dictionary = _active_smoke[i]
		var life: float = float(entry["life"]) - delta
		if life <= 0.0:
			_smoke_pool.release(entry["node"] as Node3D)
			_active_smoke.remove_at(i)
		else:
			entry["life"] = life
			var node: Node3D = entry["node"] as Node3D
			var u: float = 1.0 - life / float(entry["max_life"])
			var grow: float = minf(1.0, u * 4.0)
			node.scale = Vector3.ONE * lerpf(0.4, float(entry["target_scale"]), grow)
		i -= 1


func _impact_color(surface: StringName) -> Color:
	match surface:
		Game.SURFACE_METAL:
			return Color(1.0, 0.84, 0.42, 0.92)
		Game.SURFACE_WOOD, Game.SURFACE_SAND:
			return Color(0.68, 0.56, 0.40, 0.85)
		Game.SURFACE_FLESH:
			return Color(0.62, 0.12, 0.12, 0.88)
	return Color(0.76, 0.74, 0.68, 0.82)


func _make_impact_node() -> Node3D:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.32
	sphere.radial_segments = 6
	sphere.rings = 4
	mesh_inst.mesh = sphere
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.76, 0.74, 0.68, 0.82)
	mesh_inst.material_override = mat
	mesh_inst.layers = Game.RENDER_EFFECTS
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh_inst


func _make_decal_node() -> Node3D:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.11, 0.11)
	mesh_inst.mesh = quad
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _decal_tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_inst.material_override = mat
	mesh_inst.layers = Game.RENDER_DECALS
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh_inst


func _make_casing_node() -> Node3D:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.012, 0.012, 0.044)
	mesh_inst.mesh = box
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.84, 0.66, 0.24)
	mat.metallic = 0.85
	mat.roughness = 0.35
	mesh_inst.material_override = mat
	mesh_inst.layers = Game.RENDER_EFFECTS
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh_inst


func _make_explosion_node() -> Node3D:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 10
	sphere.rings = 6
	mesh_inst.mesh = sphere
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.52, 0.14, 0.78)
	mesh_inst.material_override = mat
	mesh_inst.layers = Game.RENDER_EFFECTS
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh_inst


func _make_smoke_node() -> Node3D:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 1.8
	sphere.radial_segments = 10
	sphere.rings = 6
	mesh_inst.mesh = sphere
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.62, 0.62, 0.60, 0.58)
	mesh_inst.material_override = mat
	mesh_inst.layers = Game.RENDER_EFFECTS
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh_inst
