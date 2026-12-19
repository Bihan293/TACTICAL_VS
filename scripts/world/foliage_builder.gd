class_name FoliageBuilder
extends RefCounted

## Populates CHERNOVODSK VALLEY with Arma-scale pine & broadleaf forests,
## tactical shrubs, swaying-style crossed grass tufts and hillside boulders
## using MultiMeshInstance3D (only a handful of draw calls total!) plus real
## slim cylinder trunk colliders so vehicles and soldiers collide with trunks
## while shooting cleanly through foliage.

var _parent: Node3D
var _mats: SurfaceMaterials
var _shadows_on: bool = true
var _dist_scale: float = 1.0


func setup(
	parent: Node3D, mats: SurfaceMaterials, shadows_on: bool, dist_scale: float
) -> void:
	_parent = parent
	_mats = mats
	_shadows_on = shadows_on
	_dist_scale = clampf(dist_scale, 0.5, 1.0)


func build_forests_and_grass(potato: bool) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261219

	var pine_xfs: Array[Transform3D] = []
	var leaf_xfs: Array[Transform3D] = []
	var trunk_pos: Array[Vector3] = []
	var shrub_xfs: Array[Transform3D] = []
	var grass_xfs: Array[Transform3D] = []
	var rock_xfs: Array[Transform3D] = []

	# Named woodland groves framing approaches, ridges & flanks
	var groves: Array[Dictionary] = [
		{"cx": -168.0, "cz": 122.0, "r": 52.0, "n": 42, "pine": 0.72},
		{"cx": -175.0, "cz": -10.0, "r": 48.0, "n": 44, "pine": 0.80},
		{"cx": -155.0, "cz": -132.0, "r": 56.0, "n": 48, "pine": 0.86},
		{"cx": 168.0, "cz": -125.0, "r": 54.0, "n": 46, "pine": 0.84},
		{"cx": 176.0, "cz": 26.0, "r": 48.0, "n": 40, "pine": 0.70},
		{"cx": 152.0, "cz": 150.0, "r": 48.0, "n": 36, "pine": 0.65},
		{"cx": -56.0, "cz": 126.0, "r": 30.0, "n": 18, "pine": 0.45},
		{"cx": 52.0, "cz": -126.0, "r": 34.0, "n": 22, "pine": 0.75},
		{"cx": 58.0, "cz": 36.0, "r": 24.0, "n": 14, "pine": 0.35},
		{"cx": -54.0, "cz": -32.0, "r": 22.0, "n": 14, "pine": 0.40},
		{"cx": 42.0, "cz": 152.0, "r": 26.0, "n": 14, "pine": 0.50},
		{"cx": -46.0, "cz": -156.0, "r": 26.0, "n": 14, "pine": 0.80},
	]
	var density: float = 0.62 if potato else 1.0
	for g in groves:
		var count: int = maxi(4, int(round(float(g["n"]) * density)))
		var r_max: float = float(g["r"])
		var pine_p: float = float(g["pine"])
		for _i in range(count):
			var a: float = rng.randf() * TAU
			var dist: float = sqrt(rng.randf()) * r_max
			var tx: float = float(g["cx"]) + cos(a) * dist
			var tz: float = float(g["cz"]) + sin(a) * dist
			if not MapConfigs.is_clear_for_foliage(tx, tz, 4.5):
				continue
			if _too_close(trunk_pos, tx, tz, 5.2):
				continue
			var ty: float = MapConfigs.ground_height_at(tx, tz) - 0.12
			var sc: float = rng.randf_range(0.84, 1.38)
			var b: Basis = Basis.IDENTITY.rotated(Vector3.UP, rng.randf() * TAU).scaled(
				Vector3(sc, sc * rng.randf_range(0.92, 1.18), sc)
			)
			var xf: Transform3D = Transform3D(b, Vector3(tx, ty, tz))
			if rng.randf() <= pine_p:
				pine_xfs.append(xf)
			else:
				leaf_xfs.append(xf)
			trunk_pos.append(Vector3(tx, ty, tz))

	# Tactical roadside & field shrubs (concealment, zero collision)
	var shrub_target: int = 85 if potato else 175
	for _s in range(shrub_target * 2):
		if shrub_xfs.size() >= shrub_target:
			break
		var sx: float = rng.randf_range(-224.0, 224.0)
		var sz: float = rng.randf_range(-224.0, 224.0)
		if not MapConfigs.is_clear_for_foliage(sx, sz, 2.2):
			continue
		var sy: float = MapConfigs.ground_height_at(sx, sz) - 0.08
		var sc_s: float = rng.randf_range(0.75, 1.45)
		var bs: Basis = Basis.IDENTITY.rotated(Vector3.UP, rng.randf() * TAU).scaled(
			Vector3(sc_s, sc_s * rng.randf_range(0.65, 1.0), sc_s)
		)
		shrub_xfs.append(Transform3D(bs, Vector3(sx, sy, sz)))

	# Crossed alpha-cutout meadow grass tufts (batched 1 draw call!)
	var grass_target: int = 260 if potato else 980
	for _gr in range(grass_target * 2):
		if grass_xfs.size() >= grass_target:
			break
		var gx: float = rng.randf_range(-220.0, 220.0)
		var gz: float = rng.randf_range(-220.0, 220.0)
		if not MapConfigs.is_clear_for_foliage(gx, gz, 0.8):
			continue
		var gy: float = MapConfigs.ground_height_at(gx, gz)
		var sc_g: float = rng.randf_range(0.75, 1.45)
		var bg: Basis = Basis.IDENTITY.rotated(Vector3.UP, rng.randf() * TAU).scaled(
			Vector3(sc_g, sc_g * rng.randf_range(0.70, 1.25), sc_g)
		)
		grass_xfs.append(Transform3D(bg, Vector3(gx, gy, gz)))

	# Hillside boulders & rocky outcrops
	var rock_target: int = 42 if potato else 92
	for _rk in range(rock_target * 2):
		if rock_xfs.size() >= rock_target:
			break
		var rx: float = rng.randf_range(-224.0, 224.0)
		var rz: float = rng.randf_range(-224.0, 224.0)
		if not MapConfigs.is_clear_for_foliage(rx, rz, 3.0):
			continue
		var ry: float = MapConfigs.ground_height_at(rx, rz) + 0.15
		var sc_r: float = rng.randf_range(0.85, 2.2)
		var br: Basis = Basis.IDENTITY.rotated(Vector3.UP, rng.randf() * TAU).scaled(
			Vector3(sc_r, sc_r * 0.58, sc_r * rng.randf_range(0.75, 1.25))
		)
		rock_xfs.append(Transform3D(br, Vector3(rx, ry, rz)))

	_add_multimesh(
		"PineTrees", _build_pine_mesh(), _mats.foliage_vertex, pine_xfs, 420.0, _shadows_on
	)
	_add_multimesh(
		"BroadleafTrees", _build_leaf_mesh(), _mats.foliage_vertex, leaf_xfs, 400.0, _shadows_on
	)
	_add_multimesh("Shrubs", _build_shrub_mesh(), _mats.bush_leaf, shrub_xfs, 200.0, false)
	_add_multimesh("GrassTufts", _build_grass_mesh(), _mats.grass_tuft, grass_xfs, 105.0, false)
	_add_multimesh("HillBoulders", _build_rock_mesh(), _mats.concrete_dark, rock_xfs, 240.0, false)
	_add_trunk_colliders(trunk_pos)


func _too_close(existing: Array[Vector3], x: float, z: float, min_d: float) -> bool:
	var min_sq: float = min_d * min_d
	for p in existing:
		var dx: float = x - p.x
		var dz: float = z - p.z
		if dx * dx + dz * dz < min_sq:
			return true
	return false


func _add_trunk_colliders(positions: Array[Vector3]) -> void:
	if positions.is_empty():
		return
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "ForestTrunkColliders"
	body.collision_layer = Game.LAYER_WORLD_STATIC
	body.collision_mask = 0
	body.set_meta(&"surface", Game.SURFACE_WOOD)
	body.set_meta(&"penetrable", false)
	var shared_cyl: CylinderShape3D = CylinderShape3D.new()
	shared_cyl.radius = 0.28
	shared_cyl.height = 4.5
	for p in positions:
		var col: CollisionShape3D = CollisionShape3D.new()
		col.shape = shared_cyl
		col.position = Vector3(p.x, p.y + 2.25, p.z)
		body.add_child(col)
	_parent.add_child(body)


func _add_multimesh(
	node_name: String,
	mesh: Mesh,
	mat: StandardMaterial3D,
	xfs: Array[Transform3D],
	vis_end: float,
	cast_shadow: bool
) -> void:
	if xfs.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.material_override = mat
	inst.layers = Game.RENDER_WORLD
	inst.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	inst.visibility_range_end = vis_end * _dist_scale
	_parent.add_child(inst)


func _build_pine_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_taper_tube(st, Vector3.ZERO, 0.28, 0.14, 7.6, 6, Color(0.28, 0.20, 0.14))
	# 4 layered spruce bough cones with natural forest green gradient
	_add_cone(st, 2.3, 2.35, 2.7, 7, Color(0.14, 0.23, 0.13), Color(0.20, 0.30, 0.16))
	_add_cone(st, 4.1, 1.90, 2.5, 7, Color(0.16, 0.26, 0.14), Color(0.23, 0.34, 0.18))
	_add_cone(st, 5.8, 1.42, 2.2, 6, Color(0.19, 0.30, 0.16), Color(0.26, 0.38, 0.20))
	_add_cone(st, 7.3, 0.88, 1.85, 6, Color(0.22, 0.34, 0.18), Color(0.30, 0.42, 0.22))
	return st.commit()


func _build_leaf_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_taper_tube(st, Vector3.ZERO, 0.30, 0.16, 4.8, 6, Color(0.32, 0.25, 0.18))
	# Layered faceted deciduous canopy clusters
	_add_octa_lobe(st, Vector3(0.0, 5.3, 0.0), Vector3(2.5, 2.0, 2.4), Color(0.27, 0.38, 0.18))
	_add_octa_lobe(st, Vector3(1.15, 4.8, 0.85), Vector3(1.7, 1.45, 1.65), Color(0.32, 0.43, 0.20))
	_add_octa_lobe(st, Vector3(-1.2, 4.9, -0.65), Vector3(1.65, 1.4, 1.6), Color(0.23, 0.33, 0.16))
	return st.commit()


func _build_shrub_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_octa_lobe(st, Vector3(0.0, 0.55, 0.0), Vector3(1.15, 0.72, 1.08), Color.WHITE)
	_add_octa_lobe(st, Vector3(0.55, 0.42, 0.45), Vector3(0.75, 0.52, 0.72), Color.WHITE)
	return st.commit()


func _build_grass_mesh() -> ArrayMesh:
	# Crossed 3-card tuft for lush 360-deg coverage in only 6 triangles!
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = 0.52
	var hh: float = 0.78
	for ang_deg in [0.0, 60.0, 120.0]:
		var ang: float = deg_to_rad(float(ang_deg))
		var dx: float = cos(ang) * hw
		var dz: float = sin(ang) * hw
		var bl: Vector3 = Vector3(-dx, 0.0, -dz)
		var br: Vector3 = Vector3(dx, 0.0, dz)
		var tl: Vector3 = Vector3(-dx, hh, -dz)
		var tr: Vector3 = Vector3(dx, hh, dz)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(bl)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(br)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(tl)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(br)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(tr)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(tl)
	return st.commit()


func _build_rock_mesh() -> BoxMesh:
	var b: BoxMesh = BoxMesh.new()
	b.size = Vector3(1.5, 1.0, 1.2)
	return b


func _add_taper_tube(
	st: SurfaceTool,
	base: Vector3,
	r_bot: float,
	r_top: float,
	height: float,
	segs: int,
	col: Color
) -> void:
	for i in range(segs):
		var a0: float = float(i) * TAU / float(segs)
		var a1: float = float(i + 1) * TAU / float(segs)
		var n0: Vector3 = Vector3(cos(a0), 0.15, sin(a0)).normalized()
		var n1: Vector3 = Vector3(cos(a1), 0.15, sin(a1)).normalized()
		var b0: Vector3 = base + Vector3(cos(a0) * r_bot, 0.0, sin(a0) * r_bot)
		var b1: Vector3 = base + Vector3(cos(a1) * r_bot, 0.0, sin(a1) * r_bot)
		var t0: Vector3 = base + Vector3(cos(a0) * r_top, height, sin(a0) * r_top)
		var t1: Vector3 = base + Vector3(cos(a1) * r_top, height, sin(a1) * r_top)
		st.set_color(col * 0.78)
		st.set_normal(n0)
		st.add_vertex(b0)
		st.set_color(col * 0.78)
		st.set_normal(n1)
		st.add_vertex(b1)
		st.set_color(col)
		st.set_normal(n0)
		st.add_vertex(t0)
		st.set_color(col * 0.78)
		st.set_normal(n1)
		st.add_vertex(b1)
		st.set_color(col)
		st.set_normal(n1)
		st.add_vertex(t1)
		st.set_color(col)
		st.set_normal(n0)
		st.add_vertex(t0)


func _add_cone(
	st: SurfaceTool,
	base_y: float,
	radius: float,
	height: float,
	segs: int,
	col_bot: Color,
	col_tip: Color
) -> void:
	var tip: Vector3 = Vector3(0.0, base_y + height, 0.0)
	for i in range(segs):
		var a0: float = float(i) * TAU / float(segs)
		var a1: float = float(i + 1) * TAU / float(segs)
		var r0: float = radius * (0.90 if (i % 2) == 1 else 1.08)
		var r1: float = radius * (0.90 if ((i + 1) % 2) == 1 else 1.08)
		var p0: Vector3 = Vector3(cos(a0) * r0, base_y, sin(a0) * r0)
		var p1: Vector3 = Vector3(cos(a1) * r1, base_y, sin(a1) * r1)
		var n_mid: Vector3 = Vector3(cos((a0 + a1) * 0.5), 0.55, sin((a0 + a1) * 0.5)).normalized()
		st.set_color(col_bot)
		st.set_normal(n_mid)
		st.add_vertex(p0)
		st.set_color(col_bot)
		st.set_normal(n_mid)
		st.add_vertex(p1)
		st.set_color(col_tip)
		st.set_normal(Vector3.UP)
		st.add_vertex(tip)


func _add_octa_lobe(
	st: SurfaceTool, center: Vector3, radii: Vector3, col: Color
) -> void:
	var top: Vector3 = center + Vector3(0.0, radii.y, 0.0)
	var bot: Vector3 = center + Vector3(0.0, -radii.y * 0.72, 0.0)
	var ring: Array[Vector3] = []
	for i in range(6):
		var a: float = float(i) * TAU / 6.0
		ring.append(center + Vector3(cos(a) * radii.x, 0.0, sin(a) * radii.z))
	for i in range(6):
		var p0: Vector3 = ring[i]
		var p1: Vector3 = ring[(i + 1) % 6]
		var mid_n: Vector3 = ((p0 + p1) * 0.5 - center).normalized()
		st.set_color(col * 1.12)
		st.set_normal((mid_n + Vector3.UP * 0.6).normalized())
		st.add_vertex(p0)
		st.set_color(col * 1.12)
		st.set_normal((mid_n + Vector3.UP * 0.6).normalized())
		st.add_vertex(p1)
		st.set_color(col * 1.24)
		st.set_normal(Vector3.UP)
		st.add_vertex(top)
		st.set_color(col * 0.72)
		st.set_normal((mid_n + Vector3.DOWN * 0.5).normalized())
		st.add_vertex(p1)
		st.set_color(col * 0.72)
		st.set_normal((mid_n + Vector3.DOWN * 0.5).normalized())
		st.add_vertex(p0)
		st.set_color(col * 0.58)
		st.set_normal(Vector3.DOWN)
		st.add_vertex(bot)
