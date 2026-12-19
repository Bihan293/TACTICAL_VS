class_name TerrainBuilder
extends RefCounted

## Builds the 576 x 576 m rolling valley terrain (ArrayMesh + exact matching
## HeightMapShape3D), conforming asphalt/dirt road network ribbons, highway
## dashed center markings and unobtrusive perimeter boundary posts/colliders.

const COL_MEADOW: Color = Color(0.56, 0.66, 0.42)
const COL_STEPPE: Color = Color(0.72, 0.68, 0.46)
const COL_DIRT: Color = Color(0.70, 0.61, 0.46)
const COL_ROCK: Color = Color(0.52, 0.50, 0.46)
const COL_PAD_GRAVEL: Color = Color(0.66, 0.63, 0.56)

var _parent: Node3D
var _mats: SurfaceMaterials
var _shadows_on: bool = true


func setup(parent: Node3D, mats: SurfaceMaterials, shadows_on: bool) -> void:
	_parent = parent
	_mats = mats
	_shadows_on = shadows_on


func build_all(potato: bool) -> void:
	_build_heightfield_terrain()
	_build_road_network(potato)
	_build_perimeter_bounds()


func _build_heightfield_terrain() -> void:
	var n: int = MapConfigs.TERRAIN_GRID
	var span: float = MapConfigs.TERRAIN_SPAN
	var cell: float = span / float(n - 1)
	var half: float = span * 0.5

	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(n * n)
	for gz in range(n):
		var wz: float = -half + float(gz) * cell
		for gx in range(n):
			var wx: float = -half + float(gx) * cell
			heights[gz * n + gx] = MapConfigs.ground_height_at(wx, wz)

	var body: StaticBody3D = StaticBody3D.new()
	body.name = "ValleyTerrain"
	body.collision_layer = Game.LAYER_WORLD_STATIC
	body.collision_mask = 0
	body.set_meta(&"surface", Game.SURFACE_SAND)
	body.set_meta(&"penetrable", false)

	var col: CollisionShape3D = CollisionShape3D.new()
	var hshape: HeightMapShape3D = HeightMapShape3D.new()
	hshape.map_width = n
	hshape.map_depth = n
	hshape.map_data = heights
	col.shape = hshape
	col.scale = Vector3(cell, 1.0, cell)
	body.add_child(col)

	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	mesh_inst.name = "TerrainMesh"
	mesh_inst.mesh = _build_terrain_mesh(heights, n, cell, half)
	mesh_inst.material_override = _mats.terrain_vertex
	mesh_inst.layers = Game.RENDER_WORLD
	mesh_inst.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if _shadows_on
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	body.add_child(mesh_inst)
	_parent.add_child(body)


func _build_terrain_mesh(
	heights: PackedFloat32Array, n: int, cell: float, half: float
) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	verts.resize(n * n)
	normals.resize(n * n)
	colors.resize(n * n)
	uvs.resize(n * n)

	for gz in range(n):
		var wz: float = -half + float(gz) * cell
		for gx in range(n):
			var wx: float = -half + float(gx) * cell
			var idx: int = gz * n + gx
			var h: float = heights[idx]
			verts[idx] = Vector3(wx, h, wz)
			uvs[idx] = Vector2(wx * 0.05, wz * 0.05)

			var hl: float = heights[gz * n + maxi(0, gx - 1)]
			var hr: float = heights[gz * n + mini(n - 1, gx + 1)]
			var hd: float = heights[maxi(0, gz - 1) * n + gx]
			var hu: float = heights[mini(n - 1, gz + 1) * n + gx]
			var nrm: Vector3 = Vector3(hl - hr, 2.0 * cell, hd - hu).normalized()
			normals[idx] = nrm
			colors[idx] = _sample_terrain_color(wx, wz, h, nrm.y)

	var quad_count: int = (n - 1) * (n - 1)
	indices.resize(quad_count * 6)
	var k: int = 0
	for gz in range(n - 1):
		for gx in range(n - 1):
			var i00: int = gz * n + gx
			var i10: int = i00 + 1
			var i01: int = i00 + n
			var i11: int = i01 + 1
			# Clockwise front face looking from +Y -> outward +Y normal in Godot
			indices[k] = i00
			indices[k + 1] = i10
			indices[k + 2] = i01
			indices[k + 3] = i10
			indices[k + 4] = i11
			indices[k + 5] = i01
			k += 6

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _sample_terrain_color(wx: float, wz: float, h: float, ny: float) -> Color:
	var patch: float = sin(wx * 0.042 + 1.1) * cos(wz * 0.039 - 0.6) * 0.5 + 0.5
	var c: Color = COL_MEADOW.lerp(COL_STEPPE, patch * 0.72)
	var road_d: float = MapConfigs.distance_to_nearest_road(wx, wz)
	if road_d < 4.5:
		var verge_t: float = 1.0 - clampf(road_d / 4.5, 0.0, 1.0)
		c = c.lerp(COL_DIRT, verge_t * 0.65)
	if absf(wx) < 50.0 and absf(absf(wz) - 198.0) < 30.0:
		c = c.lerp(COL_PAD_GRAVEL, 0.55)
	if h > 11.0:
		var hi_t: float = clampf((h - 11.0) / 14.0, 0.0, 1.0)
		c = c.lerp(COL_ROCK, hi_t * 0.78)
	var slope: float = 1.0 - ny
	if slope > 0.05:
		var st: float = clampf((slope - 0.05) / 0.16, 0.0, 1.0)
		c = c.lerp(COL_ROCK, st * 0.85)
	return c


func _build_road_network(potato: bool) -> void:
	var dashes: Array[Transform3D] = []
	for road in MapConfigs.ROADS:
		var rname: String = str(road["name"])
		var is_asphalt: bool = bool(road["asphalt"])
		var width: float = float(road["width"])
		var pts: Array = road["pts"] as Array
		var mat: StandardMaterial3D = _mats.asphalt if is_asphalt else _mats.dirt
		var y_lift: float = 0.10 if is_asphalt else 0.075
		_build_road_ribbon(rname, pts, width, y_lift, mat)
		if is_asphalt and not potato:
			_collect_road_dashes(pts, dashes, y_lift + 0.025)

	if not dashes.is_empty():
		var dmesh: BoxMesh = BoxMesh.new()
		dmesh.size = Vector3(0.28, 0.015, 3.8)
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = dmesh
		mm.instance_count = dashes.size()
		for i in range(dashes.size()):
			mm.set_instance_transform(i, dashes[i])
		var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
		inst.name = "RoadDashes"
		inst.multimesh = mm
		inst.material_override = _mats.road_paint
		inst.layers = Game.RENDER_WORLD
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.visibility_range_end = 180.0
		_parent.add_child(inst)


func _build_road_ribbon(
	rname: String, pts: Array, width: float, y_lift: float, mat: StandardMaterial3D
) -> void:
	var hw: float = width * 0.5
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v_accum: float = 0.0

	for seg in range(pts.size() - 1):
		var a: Vector2 = pts[seg] as Vector2
		var b: Vector2 = pts[seg + 1] as Vector2
		var delta: Vector2 = b - a
		var seg_len: float = delta.length()
		if seg_len < 0.1:
			continue
		var fwd: Vector2 = delta / seg_len
		var right: Vector2 = Vector2(-fwd.y, fwd.x)
		var steps: int = maxi(1, int(ceil(seg_len / 5.0)))
		for s in range(steps):
			var t0: float = float(s) / float(steps)
			var t1: float = float(s + 1) / float(steps)
			var p0: Vector2 = a.lerp(b, t0)
			var p1: Vector2 = a.lerp(b, t1)
			var v0: float = v_accum * 0.18
			v_accum += p0.distance_to(p1)
			var v1: float = v_accum * 0.18

			var l0_xy: Vector2 = p0 - right * hw
			var r0_xy: Vector2 = p0 + right * hw
			var l1_xy: Vector2 = p1 - right * hw
			var r1_xy: Vector2 = p1 + right * hw

			var l0: Vector3 = Vector3(
				l0_xy.x, MapConfigs.ground_height_at(l0_xy.x, l0_xy.y) + y_lift, l0_xy.y
			)
			var r0: Vector3 = Vector3(
				r0_xy.x, MapConfigs.ground_height_at(r0_xy.x, r0_xy.y) + y_lift, r0_xy.y
			)
			var l1: Vector3 = Vector3(
				l1_xy.x, MapConfigs.ground_height_at(l1_xy.x, l1_xy.y) + y_lift, l1_xy.y
			)
			var r1: Vector3 = Vector3(
				r1_xy.x, MapConfigs.ground_height_at(r1_xy.x, r1_xy.y) + y_lift, r1_xy.y
			)
			var mid_h0: float = MapConfigs.ground_height_at(p0.x, p0.y)
			var mid_h1: float = MapConfigs.ground_height_at(p1.x, p1.y)
			l0.y = maxf(l0.y, mid_h0 + y_lift)
			r0.y = maxf(r0.y, mid_h0 + y_lift)
			l1.y = maxf(l1.y, mid_h1 + y_lift)
			r1.y = maxf(r1.y, mid_h1 + y_lift)

			_emit_quad_up(st, l0, r0, l1, r1, v0, v1)

	var mesh: ArrayMesh = st.commit()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = rname
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = Game.RENDER_WORLD
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parent.add_child(mi)


func _emit_quad_up(
	st: SurfaceTool, l0: Vector3, r0: Vector3, l1: Vector3, r1: Vector3, v0: float, v1: float
) -> void:
	# Ensure triangle faces upward (+Y) regardless of polyline travel direction
	var n_test: Vector3 = (l1 - l0).cross(r0 - l0)
	if n_test.y >= 0.0:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, v0))
		st.add_vertex(l0)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, v0))
		st.add_vertex(r0)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, v1))
		st.add_vertex(l1)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, v0))
		st.add_vertex(r0)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, v1))
		st.add_vertex(r1)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, v1))
		st.add_vertex(l1)
	else:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, v0))
		st.add_vertex(l0)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, v1))
		st.add_vertex(l1)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, v0))
		st.add_vertex(r0)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, v0))
		st.add_vertex(r0)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, v1))
		st.add_vertex(l1)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, v1))
		st.add_vertex(r1)


func _collect_road_dashes(pts: Array, out_xf: Array[Transform3D], y_lift: float) -> void:
	var stride: float = 11.0
	for seg in range(pts.size() - 1):
		var a: Vector2 = pts[seg] as Vector2
		var b: Vector2 = pts[seg + 1] as Vector2
		var delta: Vector2 = b - a
		var seg_len: float = delta.length()
		if seg_len < stride:
			continue
		var yaw: float = atan2(delta.x, delta.y)
		var count: int = int(floor((seg_len - 4.0) / stride))
		for i in range(count):
			var dist: float = 6.0 + float(i) * stride
			var p: Vector2 = a.lerp(b, dist / seg_len)
			var y: float = MapConfigs.ground_height_at(p.x, p.y) + y_lift
			var p_next: Vector2 = a.lerp(b, minf(1.0, (dist + 1.5) / seg_len))
			var y_next: float = MapConfigs.ground_height_at(p_next.x, p_next.y) + y_lift
			var pitch: float = -atan2(y_next - y, p.distance_to(p_next))
			var basis: Basis = Basis.IDENTITY.rotated(Vector3.UP, yaw).rotated(Vector3.RIGHT, pitch)
			out_xf.append(Transform3D(basis, Vector3(p.x, y, p.y)))


func _build_perimeter_bounds() -> void:
	# Invisible collision walls at +-242m so surrounding natural mountain slopes
	# remain completely visible without concrete arena walls.
	var half: float = Game.WORLD_HALF_EXTENT_M + 2.0
	var length: float = Game.WORLD_SIZE_M + 12.0
	var walls: Array[Dictionary] = [
		{"n": "BoundN", "p": Vector3(0.0, 18.0, -half), "s": Vector3(length, 46.0, 3.0)},
		{"n": "BoundS", "p": Vector3(0.0, 18.0, half), "s": Vector3(length, 46.0, 3.0)},
		{"n": "BoundE", "p": Vector3(half, 18.0, 0.0), "s": Vector3(3.0, 46.0, length)},
		{"n": "BoundW", "p": Vector3(-half, 18.0, 0.0), "s": Vector3(3.0, 46.0, length)},
	]
	for w in walls:
		var body: StaticBody3D = StaticBody3D.new()
		body.name = str(w["n"])
		body.position = w["p"] as Vector3
		body.collision_layer = Game.LAYER_WORLD_STATIC
		body.collision_mask = 0
		var col: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = w["s"] as Vector3
		col.shape = box
		body.add_child(col)
		_parent.add_child(body)

	# Batched subtle wooden/red-white perimeter marker posts
	var posts: Array[Transform3D] = []
	for i in range(-11, 12):
		var c: float = float(i) * 20.0
		var pts: Array[Vector2] = [
			Vector2(c, -236.0), Vector2(c, 236.0), Vector2(-236.0, c), Vector2(236.0, c)
		]
		for p in pts:
			var y: float = MapConfigs.ground_height_at(p.x, p.y) + 0.75
			posts.append(Transform3D(Basis.IDENTITY, Vector3(p.x, y, p.y)))
	var pmesh: BoxMesh = BoxMesh.new()
	pmesh.size = Vector3(0.22, 1.5, 0.22)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = pmesh
	mm.instance_count = posts.size()
	for i in range(posts.size()):
		mm.set_instance_transform(i, posts[i])
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = "PerimeterPosts"
	inst.multimesh = mm
	inst.material_override = _mats.wood
	inst.layers = Game.RENDER_WORLD
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.visibility_range_end = 150.0
	_parent.add_child(inst)
