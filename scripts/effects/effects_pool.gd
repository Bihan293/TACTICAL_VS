class_name EffectsPool
extends Node3D

## Prewarmed zero-allocation VFX pools: multi-plane muzzle flash + optional light,
## brass casings bouncing on terrain height, directional sparks/dust/blood bursts,
## multi-layer explosions (fireball + shockwave ring + debris + smoke plume) and
## dense multi-billboard tactical smoke grenades registered in SmokeRegistry.

var _impact_pool: ObjectPool
var _decal_pool: ObjectPool
var _casing_pool: ObjectPool
var _explosion_pool: ObjectPool
var _shockwave_pool: ObjectPool
var _smoke_pool: ObjectPool
var _spark_pool: ObjectPool
var _scorch_pool: ObjectPool
var _muzzle_flash: Node3D
var _muzzle_light: OmniLight3D
var _blast_light: OmniLight3D
var _muzzle_timer: float = 0.0
var _blast_light_timer: float = 0.0
var _decal_tex: ImageTexture
var _smoke_tex: ImageTexture
var _blood_tex: ImageTexture
var _smoke_registry: SmokeRegistry
var _potato_mode: bool = false
var _particle_scale: float = 1.0

var _active_bursts: Array[Dictionary] = []
var _active_casings: Array[Dictionary] = []
var _active_explosions: Array[Dictionary] = []
var _active_shockwaves: Array[Dictionary] = []
var _active_smoke: Array[Dictionary] = []
var _active_sparks: Array[Dictionary] = []


func _ready() -> void:
	_decal_tex = ProceduralTextures.get_bullet_decal()
	_smoke_tex = ProceduralTextures.get_smoke_puff()
	_blood_tex = ProceduralTextures.get_blood_splat()
	_impact_pool = _create_pool("ImpactPool", Game.MAX_POOL_IMPACTS, _make_impact_node)
	_decal_pool = _create_pool("DecalPool", Game.MAX_POOL_DECALS, _make_decal_node)
	_casing_pool = _create_pool("CasingPool", Game.MAX_POOL_CASINGS, _make_casing_node)
	_explosion_pool = _create_pool("ExplosionPool", Game.MAX_POOL_EXPLOSIONS, _make_explosion_node)
	_shockwave_pool = _create_pool("ShockwavePool", Game.MAX_POOL_SHOCKWAVES, _make_shockwave_node)
	_smoke_pool = _create_pool("SmokePool", Game.MAX_POOL_SMOKE, _make_smoke_node)
	_spark_pool = _create_pool("SparkPool", Game.MAX_POOL_SPARKS, _make_spark_node)
	_scorch_pool = _create_pool("ScorchPool", 8, _make_scorch_node)
	_build_muzzle_flash()
	EventBus.bullet_impact.connect(_on_bullet_impact)
	EventBus.explosion_occurred.connect(_on_explosion_occurred)


func _process(delta: float) -> void:
	if _muzzle_timer > 0.0:
		_muzzle_timer -= delta
		if _muzzle_timer <= 0.0:
			_muzzle_flash.visible = false
			_muzzle_light.visible = false
	if _blast_light_timer > 0.0:
		_blast_light_timer -= delta
		if _blast_light_timer <= 0.0:
			_blast_light.visible = false
		else:
			_blast_light.light_energy = 7.5 * (_blast_light_timer / 0.24)
	_tick_bursts(delta)
	_tick_casings(delta)
	_tick_explosions(delta)
	_tick_shockwaves(delta)
	_tick_smoke(delta)
	_tick_sparks(delta)


func configure(potato_mode: bool, particle_scale: float, smoke_registry: SmokeRegistry) -> void:
	_potato_mode = potato_mode
	_particle_scale = clampf(particle_scale, 0.35, 1.0)
	_smoke_registry = smoke_registry


func spawn_muzzle_flash(world_pos: Vector3, scale_val: float = 1.0) -> void:
	_muzzle_flash.global_position = world_pos
	_muzzle_flash.scale = Vector3.ONE * randf_range(0.85, 1.40) * scale_val
	_muzzle_flash.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	_muzzle_flash.visible = true
	if not _potato_mode:
		_muzzle_light.global_position = world_pos
		_muzzle_light.light_energy = 3.8 * scale_val
		_muzzle_light.visible = true
	_muzzle_timer = 0.045


func spawn_muzzle_smoke(world_pos: Vector3, forward: Vector3) -> void:
	if _potato_mode:
		return
	_spawn_smoke_sprite(
		world_pos + forward.normalized() * 0.14,
		0.42,
		0.48,
		Color(0.82, 0.82, 0.78, 0.30),
		0.55
	)


func spawn_casing(world_pos: Vector3, right_dir: Vector3, up_dir: Vector3) -> void:
	if _potato_mode and randf() > 0.45:
		return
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
	_active_casings.append({"node": item, "vel": vel, "life": 1.25})


func spawn_tactical_smoke(world_pos: Vector3, radius: float = 5.2, duration: float = 14.0) -> void:
	if _smoke_registry != null:
		_smoke_registry.register_smoke(world_pos + Vector3(0.0, 1.8, 0.0), radius, duration)
	var puff_count: int = 4 if _potato_mode else 6
	var offsets: Array[Vector3] = [
		Vector3(0.0, 1.5, 0.0),
		Vector3(radius * 0.42, 1.4, 0.0),
		Vector3(-radius * 0.42, 1.4, 0.0),
		Vector3(0.0, 1.4, radius * 0.42),
		Vector3(0.0, 1.4, -radius * 0.42),
		Vector3(0.0, 2.7, 0.0),
	]
	for i in range(puff_count):
		_spawn_smoke_sprite(
			world_pos + offsets[i],
			radius * randf_range(0.78, 1.08),
			duration,
			Color(0.74, 0.75, 0.72, 0.86),
			0.18
		)


func spawn_smoke_cloud(world_pos: Vector3, radius: float = 4.2, duration: float = 8.0) -> void:
	_spawn_smoke_sprite(
		world_pos + Vector3(0.0, 1.6, 0.0), radius, duration, Color(0.32, 0.30, 0.28, 0.72), 0.75
	)


func reset_effects() -> void:
	_active_bursts.clear()
	_active_casings.clear()
	_active_explosions.clear()
	_active_shockwaves.clear()
	_active_smoke.clear()
	_active_sparks.clear()
	_muzzle_flash.visible = false
	_muzzle_light.visible = false
	_blast_light.visible = false
	_blast_light_timer = 0.0
	_impact_pool.release_all()
	_decal_pool.release_all()
	_casing_pool.release_all()
	_explosion_pool.release_all()
	_shockwave_pool.release_all()
	_smoke_pool.release_all()
	_spark_pool.release_all()
	_scorch_pool.release_all()
	if _smoke_registry != null:
		_smoke_registry.clear_all()


func _spawn_smoke_sprite(
	pos: Vector3, target_scale: float, duration: float, tint: Color, rise_speed: float
) -> void:
	var item: Node3D = _smoke_pool.acquire()
	if item == null:
		return
	item.global_position = pos
	item.scale = Vector3.ONE * 0.6
	var spr: Sprite3D = item as Sprite3D
	spr.modulate = Color(tint.r, tint.g, tint.b, 0.0)
	(
		_active_smoke
		. append(
			{
				"node": item,
				"life": duration,
				"max_life": duration,
				"target_scale": target_scale,
				"base_alpha": tint.a,
				"tint": tint,
				"rise_speed": rise_speed,
			}
		)
	)


func _spawn_spark(pos: Vector3, vel: Vector3, col: Color, life: float, scale_v: float) -> void:
	var node: Node3D = _spark_pool.acquire()
	if node == null:
		return
	node.global_position = pos
	node.scale = Vector3.ONE * scale_v
	var mat: StandardMaterial3D = (node as MeshInstance3D).material_override as StandardMaterial3D
	mat.albedo_color = col
	_active_sparks.append({"node": node, "vel": vel, "life": life, "max_life": life})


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
	mat.albedo_color = Color(1.0, 0.80, 0.34, 0.96)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var sizes: Array[Vector3] = [
		Vector3(0.30, 0.055, 0.02),
		Vector3(0.055, 0.30, 0.02),
		Vector3(0.055, 0.055, 0.32),
		Vector3(0.18, 0.18, 0.02),
	]
	for i in range(sizes.size()):
		var blade: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = sizes[i]
		blade.mesh = box
		blade.material_override = mat
		blade.layers = Game.RENDER_EFFECTS
		blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i == 3:
			blade.rotation.z = PI * 0.25
		_muzzle_flash.add_child(blade)
	_muzzle_flash.visible = false
	add_child(_muzzle_flash)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.name = "MuzzleFlashLight"
	_muzzle_light.light_color = Color(1.0, 0.72, 0.32)
	_muzzle_light.light_energy = 3.8
	_muzzle_light.omni_range = 8.5
	_muzzle_light.shadow_enabled = false
	_muzzle_light.visible = false
	add_child(_muzzle_light)

	_blast_light = OmniLight3D.new()
	_blast_light.name = "BlastFlashLight"
	_blast_light.light_color = Color(1.0, 0.64, 0.22)
	_blast_light.light_energy = 7.5
	_blast_light.omni_range = 20.0
	_blast_light.shadow_enabled = false
	_blast_light.visible = false
	add_child(_blast_light)


func _on_bullet_impact(pos: Vector3, normal: Vector3, surface: StringName) -> void:
	var burst: Node3D = _impact_pool.acquire()
	if burst != null:
		burst.global_position = pos + normal * 0.05
		var spr: Sprite3D = burst as Sprite3D
		var is_flesh: bool = surface == Game.SURFACE_FLESH
		spr.texture = _blood_tex if is_flesh else _smoke_tex
		var col: Color = _impact_color(surface)
		spr.modulate = col
		burst.scale = Vector3.ONE * (0.45 if is_flesh else 0.35)
		(
			_active_bursts
			. append(
				{
					"node": burst,
					"life": 0.34 if is_flesh else 0.28,
					"max_life": 0.34 if is_flesh else 0.28,
					"color": col,
					"target_scale": 1.35 if is_flesh else 0.95,
				}
			)
		)

	var n_sparks: int = maxi(1, int(round(4.0 * _particle_scale)))
	if surface == Game.SURFACE_FLESH:
		for _i in range(n_sparks):
			var jv: Vector3 = Vector3(
				randf_range(-0.8, 0.8), randf_range(0.1, 0.9), randf_range(-0.8, 0.8)
			)
			var v: Vector3 = (normal + jv).normalized() * randf_range(2.2, 4.8)
			_spawn_spark(pos + normal * 0.05, v, Color(0.72, 0.06, 0.05, 0.95), 0.32, 1.0)
		return

	if surface == Game.SURFACE_METAL:
		for _j in range(n_sparks + 1):
			var js: Vector3 = Vector3(
				randf_range(-0.7, 0.7), randf_range(0.2, 0.9), randf_range(-0.7, 0.7)
			)
			var sv: Vector3 = (normal + js).normalized() * randf_range(4.5, 8.5)
			_spawn_spark(pos + normal * 0.04, sv, Color(1.0, 0.88, 0.38, 0.98), 0.26, 0.85)
	else:
		var dust_n: int = maxi(1, int(round(2.0 * _particle_scale)))
		for _k in range(dust_n):
			var jd: Vector3 = Vector3(
				randf_range(-0.6, 0.6), randf_range(0.2, 0.8), randf_range(-0.6, 0.6)
			)
			var dv: Vector3 = (normal + jd).normalized() * randf_range(1.6, 3.8)
			_spawn_spark(pos + normal * 0.05, dv, _impact_color(surface), 0.30, 0.75)

	var decal: Node3D = _decal_pool.acquire()
	if decal != null:
		decal.global_position = pos + normal * 0.016
		if absf(normal.dot(Vector3.UP)) < 0.98:
			decal.look_at(pos + normal * 1.0, Vector3.UP)
		else:
			decal.rotation = Vector3(deg_to_rad(-90.0), randf() * TAU, 0.0)


func _on_explosion_occurred(pos: Vector3, radius: float) -> void:
	var ball: Node3D = _explosion_pool.acquire()
	if ball != null:
		ball.global_position = pos + Vector3(0.0, 1.0, 0.0)
		ball.scale = Vector3.ONE * 0.8
		var mat: StandardMaterial3D = (
			(ball as MeshInstance3D).material_override as StandardMaterial3D
		)
		mat.albedo_color = Color(1.0, 0.86, 0.36, 0.95)
		_active_explosions.append(
			{"node": ball, "life": 0.60, "max_life": 0.60, "target_scale": radius * 0.82}
		)

	var ring: Node3D = _shockwave_pool.acquire()
	if ring != null:
		ring.global_position = pos + Vector3(0.0, 0.25, 0.0)
		ring.scale = Vector3(0.4, 1.0, 0.4)
		_active_shockwaves.append(
			{"node": ring, "life": 0.48, "max_life": 0.48, "target_scale": radius * 1.65}
		)

	var scorch: Node3D = _scorch_pool.acquire()
	if scorch != null:
		var floor_y: float = MapConfigs.ground_height_at(pos.x, pos.z) + 0.028
		scorch.global_position = Vector3(pos.x, floor_y, pos.z)
		scorch.rotation = Vector3(deg_to_rad(-90.0), randf() * TAU, 0.0)
		scorch.scale = Vector3.ONE * clampf(radius * 0.45, 2.2, 5.5)

	if not _potato_mode:
		_blast_light.global_position = pos + Vector3(0.0, 1.8, 0.0)
		_blast_light.light_energy = 7.5
		_blast_light.visible = true
		_blast_light_timer = 0.24

	var debris_n: int = maxi(4, int(round(12.0 * _particle_scale)))
	for _i in range(debris_n):
		var vel: Vector3 = (
			(
				Vector3(randf_range(-1.0, 1.0), randf_range(0.55, 1.35), randf_range(-1.0, 1.0))
				. normalized()
			)
			* randf_range(6.5, 15.0)
		)
		var col: Color = (
			Color(1.0, 0.72, 0.22, 0.98) if randf() > 0.4 else Color(0.24, 0.20, 0.16, 0.95)
		)
		_spawn_spark(pos + Vector3(0.0, 0.6, 0.0), vel, col, randf_range(0.45, 0.85), 1.6)

	var smoke_n: int = 2 if _potato_mode else 4
	for s in range(smoke_n):
		var ang: float = float(s) * TAU / float(smoke_n)
		var off: Vector3 = Vector3(cos(ang) * 1.8, 1.2 + float(s) * 0.5, sin(ang) * 1.8)
		_spawn_smoke_sprite(
			pos + off, radius * randf_range(0.48, 0.72), 6.5, Color(0.26, 0.24, 0.22, 0.78), 0.95
		)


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
			var spr: Sprite3D = entry["node"] as Sprite3D
			var u: float = 1.0 - life / float(entry["max_life"])
			spr.scale = Vector3.ONE * lerpf(0.35, float(entry["target_scale"]), u)
			var c: Color = entry["color"] as Color
			spr.modulate = Color(c.r, c.g, c.b, c.a * (1.0 - u))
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
			var floor_y: float = (
				MapConfigs.ground_height_at(node.global_position.x, node.global_position.z) + 0.03
			)
			if node.global_position.y < floor_y:
				node.global_position.y = floor_y
				vel.y = absf(vel.y) * 0.34
				vel.x *= 0.62
				vel.z *= 0.62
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
			node.scale = Vector3.ONE * lerpf(0.8, float(entry["target_scale"]), sqrt(u))
			var mat: StandardMaterial3D = (
				(node as MeshInstance3D).material_override as StandardMaterial3D
			)
			mat.albedo_color = Color(
				1.0, lerpf(0.86, 0.24, u), lerpf(0.36, 0.05, u), 0.94 * (1.0 - u)
			)
		i -= 1


func _tick_shockwaves(delta: float) -> void:
	var i: int = _active_shockwaves.size() - 1
	while i >= 0:
		var entry: Dictionary = _active_shockwaves[i]
		var life: float = float(entry["life"]) - delta
		if life <= 0.0:
			_shockwave_pool.release(entry["node"] as Node3D)
			_active_shockwaves.remove_at(i)
		else:
			entry["life"] = life
			var node: Node3D = entry["node"] as Node3D
			var u: float = 1.0 - life / float(entry["max_life"])
			var s: float = lerpf(0.4, float(entry["target_scale"]), sqrt(u))
			node.scale = Vector3(s, 1.0, s)
			var mat: StandardMaterial3D = (
				(node as MeshInstance3D).material_override as StandardMaterial3D
			)
			mat.albedo_color = Color(0.96, 0.88, 0.72, 0.58 * (1.0 - u))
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
			var spr: Sprite3D = entry["node"] as Sprite3D
			var max_l: float = float(entry["max_life"])
			var elapsed: float = max_l - life
			var u: float = elapsed / max_l
			var grow: float = minf(1.0, elapsed / 1.4)
			var fade_in: float = minf(1.0, elapsed / 0.8)
			var fade_out: float = clampf(life / 3.0, 0.0, 1.0)
			var alpha: float = float(entry["base_alpha"]) * fade_in * fade_out
			var tint: Color = entry["tint"] as Color
			spr.modulate = Color(tint.r, tint.g, tint.b, alpha)
			var s_tgt: float = float(entry["target_scale"]) * (1.0 + u * 0.2)
			spr.scale = Vector3.ONE * lerpf(0.6, s_tgt, grow)
			spr.position.y += float(entry["rise_speed"]) * delta
		i -= 1


func _tick_sparks(delta: float) -> void:
	var i: int = _active_sparks.size() - 1
	while i >= 0:
		var entry: Dictionary = _active_sparks[i]
		var life: float = float(entry["life"]) - delta
		if life <= 0.0:
			_spark_pool.release(entry["node"] as Node3D)
			_active_sparks.remove_at(i)
		else:
			entry["life"] = life
			var node: Node3D = entry["node"] as Node3D
			var vel: Vector3 = entry["vel"] as Vector3
			vel.y -= 13.5 * delta
			node.global_position += vel * delta
			entry["vel"] = vel
		i -= 1


func _impact_color(surface: StringName) -> Color:
	match surface:
		Game.SURFACE_METAL:
			return Color(1.0, 0.86, 0.42, 0.92)
		Game.SURFACE_WOOD, Game.SURFACE_SAND:
			return Color(0.70, 0.58, 0.42, 0.88)
		Game.SURFACE_FLESH:
			return Color(0.68, 0.08, 0.07, 0.94)
	return Color(0.78, 0.76, 0.70, 0.85)


func _make_impact_node() -> Node3D:
	var spr: Sprite3D = Sprite3D.new()
	spr.texture = _smoke_tex
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.pixel_size = 0.015
	spr.layers = Game.RENDER_EFFECTS
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return spr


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
	mat.albedo_color = Color(1.0, 0.62, 0.16, 0.88)
	mesh_inst.material_override = mat
	mesh_inst.layers = Game.RENDER_EFFECTS
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh_inst



func _make_shockwave_node() -> Node3D:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.84
	torus.outer_radius = 1.0
	torus.rings = 16
	torus.ring_segments = 6
	mesh_inst.mesh = torus
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.96, 0.88, 0.72, 0.56)
	mesh_inst.material_override = mat
	mesh_inst.layers = Game.RENDER_EFFECTS
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh_inst



func _make_smoke_node() -> Node3D:
	var spr: Sprite3D = Sprite3D.new()
	spr.texture = _smoke_tex
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.pixel_size = 0.032
	spr.layers = Game.RENDER_EFFECTS
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return spr


func _make_spark_node() -> Node3D:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.055, 0.055, 0.16)
	mesh_inst.mesh = box
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.88, 0.40, 0.96)
	mesh_inst.material_override = mat
	mesh_inst.layers = Game.RENDER_EFFECTS
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh_inst



func _make_scorch_node() -> Node3D:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	mesh_inst.mesh = quad
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _decal_tex
	mat.albedo_color = Color(0.08, 0.07, 0.06, 0.88)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_inst.material_override = mat
	mesh_inst.layers = Game.RENDER_DECALS
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh_inst
