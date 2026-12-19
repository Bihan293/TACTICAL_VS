class_name EffectsPool
extends Node3D

## Prewarmed zero-allocation VFX pools tuned for action clarity and realistic
## lifetimes: varied muzzle flashes + light + 1s barrel smoke, long-lived dust
## clouds (1.6-2.5s) with gravel debris, directional blood mist (0.8-1.2s),
## multi-layer explosions with 5-6s smoke plumes + scorch decals, and dense
## rotating smoke grenades (Potato Mode reduces sprite counts, NOT lifetimes).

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
	_scorch_pool = _create_pool("ScorchPool", 10, _make_scorch_node)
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
			_blast_light.light_energy = 8.5 * (_blast_light_timer / 0.28)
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
	var sx: float = randf_range(0.75, 1.45) * scale_val
	var sy: float = randf_range(0.75, 1.45) * scale_val
	var sz: float = randf_range(0.90, 1.55) * scale_val
	_muzzle_flash.scale = Vector3(sx, sy, sz)
	_muzzle_flash.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	_muzzle_flash.visible = true
	if not _potato_mode:
		_muzzle_light.global_position = world_pos
		_muzzle_light.light_energy = randf_range(3.2, 4.4) * scale_val
		_muzzle_light.visible = true
	_muzzle_timer = randf_range(0.036, 0.056)


func spawn_muzzle_smoke(world_pos: Vector3, forward: Vector3) -> void:
	var life: float = randf_range(0.95, 1.45)
	var col: Color = Color(0.84, 0.84, 0.80, 0.28 if _potato_mode else 0.34)
	_spawn_smoke_sprite(world_pos + forward.normalized() * 0.16, 0.65, life, col, 0.42, 0.65, 0.25)


func spawn_casing(world_pos: Vector3, right_dir: Vector3, up_dir: Vector3) -> void:
	if _potato_mode and randf() > 0.50:
		return
	var item: Node3D = _casing_pool.acquire()
	if item == null:
		return
	item.global_position = world_pos
	item.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	var vel: Vector3 = (
		right_dir * randf_range(2.2, 3.8)
		+ up_dir * randf_range(1.6, 2.9)
		+ Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
	)
	_active_casings.append({"node": item, "vel": vel, "life": 1.35})


func spawn_tactical_smoke(world_pos: Vector3, radius: float = 5.6, duration: float = 15.0) -> void:
	if _smoke_registry != null:
		_smoke_registry.register_smoke(world_pos + Vector3(0.0, 1.8, 0.0), radius, duration)
	var puff_count: int = 5 if _potato_mode else 8
	var offsets: Array[Vector3] = [
		Vector3(0.0, 1.6, 0.0),
		Vector3(radius * 0.42, 1.5, 0.0),
		Vector3(-radius * 0.42, 1.5, 0.0),
		Vector3(0.0, 1.5, radius * 0.42),
		Vector3(0.0, 1.5, -radius * 0.42),
		Vector3(radius * 0.30, 2.6, radius * 0.30),
		Vector3(-radius * 0.30, 2.6, -radius * 0.30),
		Vector3(0.0, 3.4, 0.0),
	]
	for i in range(puff_count):
		var col: Color = Color(0.76, 0.77, 0.74, 0.90)
		var rot_spd: float = randf_range(-0.35, 0.35)
		var tgt_s: float = radius * randf_range(0.85, 1.18)
		_spawn_smoke_sprite(world_pos + offsets[i], tgt_s, duration, col, 0.14, 2.5, 3.5, rot_spd)


func spawn_smoke_cloud(world_pos: Vector3, radius: float = 4.2, duration: float = 8.0) -> void:
	var col: Color = Color(0.28, 0.26, 0.24, 0.80)
	_spawn_smoke_sprite(world_pos + Vector3(0.0, 1.6, 0.0), radius, duration, col, 0.65, 1.6, 2.6)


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
	pos: Vector3,
	target_scale: float,
	duration: float,
	tint: Color,
	rise_speed: float,
	grow_sec: float,
	fade_out_sec: float,
	rot_speed: float = 0.22
) -> void:
	var item: Node3D = _smoke_pool.acquire()
	if item == null:
		return
	item.global_position = pos
	item.scale = Vector3.ONE * 0.45
	item.rotation.z = randf() * TAU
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
				"grow_sec": maxf(0.15, grow_sec),
				"fade_out_sec": maxf(0.2, fade_out_sec),
				"rot_speed": rot_speed,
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
	mat.albedo_color = Color(1.0, 0.84, 0.40, 0.96)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var sizes: Array[Vector3] = [
		Vector3(0.32, 0.055, 0.02),
		Vector3(0.055, 0.32, 0.02),
		Vector3(0.06, 0.06, 0.36),
		Vector3(0.22, 0.22, 0.02),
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
	_muzzle_light.omni_range = 9.0
	_muzzle_light.shadow_enabled = false
	_muzzle_light.visible = false
	add_child(_muzzle_light)

	_blast_light = OmniLight3D.new()
	_blast_light.name = "BlastFlashLight"
	_blast_light.light_color = Color(1.0, 0.64, 0.22)
	_blast_light.light_energy = 8.5
	_blast_light.omni_range = 24.0
	_blast_light.shadow_enabled = false
	_blast_light.visible = false
	add_child(_blast_light)


func _on_bullet_impact(pos: Vector3, normal: Vector3, surface: StringName) -> void:
	var is_flesh: bool = surface == Game.SURFACE_FLESH
	var burst: Node3D = _impact_pool.acquire()
	if burst != null:
		burst.global_position = pos + normal * 0.06
		var spr: Sprite3D = burst as Sprite3D
		spr.texture = _blood_tex if is_flesh else _smoke_tex
		var col: Color = _impact_color(surface)
		spr.modulate = col
		burst.scale = Vector3.ONE * (0.48 if is_flesh else 0.42)
		var life_b: float = randf_range(0.80, 1.20) if is_flesh else randf_range(1.65, 2.45)
		var tgt_s: float = 1.65 if is_flesh else 1.85
		(
			_active_bursts
			. append(
				{
					"node": burst,
					"life": life_b,
					"max_life": life_b,
					"color": col,
					"target_scale": tgt_s,
					"rise": 0.14 if is_flesh else 0.26,
				}
			)
		)

	var n_sparks: int = maxi(2, int(round(5.0 * _particle_scale)))
	if is_flesh:
		for _i in range(n_sparks):
			var jv: Vector3 = Vector3(
				randf_range(-0.8, 0.8), randf_range(0.1, 0.9), randf_range(-0.8, 0.8)
			)
			var v: Vector3 = (normal + jv).normalized() * randf_range(2.6, 5.4)
			_spawn_spark(pos + normal * 0.05, v, Color(0.68, 0.05, 0.04, 0.96), 0.55, 1.05)
		return

	if surface == Game.SURFACE_METAL:
		for _j in range(n_sparks + 2):
			var js: Vector3 = Vector3(
				randf_range(-0.7, 0.7), randf_range(0.2, 0.9), randf_range(-0.7, 0.7)
			)
			var sv: Vector3 = (normal + js).normalized() * randf_range(5.2, 9.5)
			_spawn_spark(pos + normal * 0.04, sv, Color(1.0, 0.90, 0.42, 0.98), 0.42, 0.95)
	else:
		# Sparks + flying gravel/earth debris chunks with gravity
		for _k in range(n_sparks):
			var jd: Vector3 = Vector3(
				randf_range(-0.7, 0.7), randf_range(0.25, 0.95), randf_range(-0.7, 0.7)
			)
			var dv: Vector3 = (normal + jd).normalized() * randf_range(2.6, 6.2)
			var is_spark: bool = _k == 0 and surface != Game.SURFACE_SAND
			var pcol: Color = (
				Color(1.0, 0.82, 0.36, 0.95) if is_spark else _impact_color(surface).darkened(0.22)
			)
			_spawn_spark(pos + normal * 0.05, dv, pcol, randf_range(0.45, 0.78), 1.05)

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
		ball.global_position = pos + Vector3(0.0, 1.05, 0.0)
		ball.scale = Vector3.ONE * 0.9
		var mat: StandardMaterial3D = (
			(ball as MeshInstance3D).material_override as StandardMaterial3D
		)
		mat.albedo_color = Color(1.0, 0.88, 0.42, 0.98)
		_active_explosions.append(
			{"node": ball, "life": 0.75, "max_life": 0.75, "target_scale": radius * 0.92}
		)

	var ring: Node3D = _shockwave_pool.acquire()
	if ring != null:
		ring.global_position = pos + Vector3(0.0, 0.25, 0.0)
		ring.scale = Vector3(0.4, 1.0, 0.4)
		_active_shockwaves.append(
			{"node": ring, "life": 0.62, "max_life": 0.62, "target_scale": radius * 1.85}
		)

	var scorch: Node3D = _scorch_pool.acquire()
	if scorch != null:
		var floor_y: float = MapConfigs.ground_height_at(pos.x, pos.z) + 0.028
		scorch.global_position = Vector3(pos.x, floor_y, pos.z)
		scorch.rotation = Vector3(deg_to_rad(-90.0), randf() * TAU, 0.0)
		scorch.scale = Vector3.ONE * clampf(radius * 0.48, 2.4, 6.0)

	if not _potato_mode:
		_blast_light.global_position = pos + Vector3(0.0, 2.0, 0.0)
		_blast_light.light_energy = 8.5
		_blast_light.visible = true
		_blast_light_timer = 0.28

	var debris_n: int = maxi(5, int(round(16.0 * _particle_scale)))
	for _i in range(debris_n):
		var v_raw: Vector3 = Vector3(
			randf_range(-1.0, 1.0), randf_range(0.55, 1.45), randf_range(-1.0, 1.0)
		)
		var vel: Vector3 = v_raw.normalized() * randf_range(7.0, 17.5)
		var col: Color = (
			Color(1.0, 0.72, 0.22, 0.98) if randf() > 0.45 else Color(0.20, 0.17, 0.14, 0.96)
		)
		_spawn_spark(pos + Vector3(0.0, 0.7, 0.0), vel, col, randf_range(0.68, 1.18), 1.8)

	# Dense black-orange smoke column lasting 4.8-6.0s (Potato keeps full lifetime, fewer sprites)
	var smoke_n: int = 3 if _potato_mode else 6
	for s in range(smoke_n):
		var ang: float = float(s) * TAU / float(smoke_n)
		var off: Vector3 = Vector3(cos(ang) * 1.6, 1.1 + float(s) * 0.75, sin(ang) * 1.6)
		var dark_t: Color = (
			Color(0.32, 0.20, 0.12, 0.88) if s == 0 else Color(0.18, 0.17, 0.16, 0.86)
		)
		var life_s: float = randf_range(4.8, 6.0)
		var tgt_s: float = radius * randf_range(0.58, 0.85)
		var rot_s: float = randf_range(-0.4, 0.4)
		_spawn_smoke_sprite(pos + off, tgt_s, life_s, dark_t, 1.05, 1.1, 2.2, rot_s)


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
			spr.scale = Vector3.ONE * lerpf(0.42, float(entry["target_scale"]), sqrt(u))
			spr.position.y += float(entry["rise"]) * delta
			var c: Color = entry["color"] as Color
			spr.modulate = Color(c.r, c.g, c.b, c.a * clampf((1.0 - u) * 1.25, 0.0, 1.0))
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
			node.scale = Vector3.ONE * lerpf(0.9, float(entry["target_scale"]), sqrt(u))
			var mat: StandardMaterial3D = (
				(node as MeshInstance3D).material_override as StandardMaterial3D
			)
			var g_col: float = lerpf(0.88, 0.20, u)
			var b_col: float = lerpf(0.42, 0.04, u)
			mat.albedo_color = Color(1.0, g_col, b_col, 0.96 * (1.0 - u))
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
			mat.albedo_color = Color(0.96, 0.88, 0.72, 0.62 * (1.0 - u))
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
			var grow: float = minf(1.0, elapsed / float(entry["grow_sec"]))
			var fade_in: float = minf(1.0, elapsed / 0.65)
			var fade_out: float = clampf(life / float(entry["fade_out_sec"]), 0.0, 1.0)
			var alpha: float = float(entry["base_alpha"]) * fade_in * fade_out
			var tint: Color = entry["tint"] as Color
			spr.modulate = Color(tint.r, tint.g, tint.b, alpha)
			var s_tgt: float = float(entry["target_scale"]) * (1.0 + u * 0.25)
			spr.scale = Vector3.ONE * lerpf(0.45, s_tgt, sqrt(grow))
			spr.position.y += float(entry["rise_speed"]) * delta
			spr.rotation.z += float(entry["rot_speed"]) * delta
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
			var fy: float = MapConfigs.ground_height_at(
				node.global_position.x, node.global_position.z
			)
			if node.global_position.y < fy + 0.02:
				node.global_position.y = fy + 0.02
				vel.y = absf(vel.y) * 0.28
				vel.x *= 0.55
				vel.z *= 0.55
			entry["vel"] = vel
		i -= 1


func _impact_color(surface: StringName) -> Color:
	match surface:
		Game.SURFACE_METAL:
			return Color(1.0, 0.86, 0.42, 0.92)
		Game.SURFACE_WOOD, Game.SURFACE_SAND:
			return Color(0.72, 0.60, 0.44, 0.90)
		Game.SURFACE_FLESH:
			return Color(0.68, 0.08, 0.07, 0.94)
	return Color(0.80, 0.78, 0.72, 0.88)


func _make_impact_node() -> Node3D:
	var spr: Sprite3D = Sprite3D.new()
	spr.texture = _smoke_tex
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.pixel_size = 0.016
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
	mat.albedo_color = Color(1.0, 0.62, 0.16, 0.90)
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
	mat.albedo_color = Color(0.96, 0.88, 0.72, 0.60)
	mesh_inst.material_override = mat
	mesh_inst.layers = Game.RENDER_EFFECTS
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh_inst


func _make_smoke_node() -> Node3D:
	var spr: Sprite3D = Sprite3D.new()
	spr.texture = _smoke_tex
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.pixel_size = 0.034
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
	mat.albedo_color = Color(0.08, 0.07, 0.06, 0.90)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_inst.material_override = mat
	mesh_inst.layers = Game.RENDER_DECALS
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh_inst
