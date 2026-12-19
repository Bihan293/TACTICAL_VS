class_name PropBuilder
extends RefCounted

## Builds detailed reusable military/urban props (stacked sandbag bunkers,
## tapered concrete barriers, corrugated containers, ruined multi-story
## buildings, 8-wheel BTR wreck, barrels, street lamps and distant skyline).

var _parent: Node3D
var _mats: SurfaceMaterials


func setup(parent: Node3D, mats: SurfaceMaterials) -> void:
	_parent = parent
	_mats = mats


func add_solid_box(
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: StandardMaterial3D,
	surface: StringName,
	cast_shadow: bool = true
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = Game.LAYER_WORLD_STATIC
	body.collision_mask = 0
	body.set_meta(&"surface", surface)
	body.set_meta(&"penetrable", false)
	_attach_box_mesh(body, "Mesh", Vector3.ZERO, size, mat, cast_shadow)
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	_parent.add_child(body)
	return body


func add_visual_box(
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: StandardMaterial3D,
	cast_shadow: bool = false
) -> MeshInstance3D:
	var inst: MeshInstance3D = _make_box_mesh(node_name, pos, size, mat, cast_shadow)
	_parent.add_child(inst)
	return inst


func add_sandbag_bunker(
	node_name: String, pos: Vector3, width: float, height: float, rot_y_deg: float
) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	body.collision_layer = Game.LAYER_WORLD_STATIC
	body.collision_mask = 0
	body.set_meta(&"surface", Game.SURFACE_SAND)
	body.set_meta(&"penetrable", false)

	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(width, height, 0.96)
	col.shape = shape
	col.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(col)

	var rows: int = maxi(2, int(round(height / 0.27)))
	var cols: int = maxi(2, int(round(width / 0.72)))
	var bag_len: float = width / float(cols)
	var bag_h: float = height / float(rows)
	for r in range(rows):
		var stagger: float = (bag_len * 0.24) if (r % 2) == 1 else (-bag_len * 0.14)
		for c in range(cols):
			var bx: float = -width * 0.5 + (float(c) + 0.5) * bag_len + stagger * 0.4
			var bz: float = -0.18 if (c % 2) == 0 else 0.16
			var bag: MeshInstance3D = MeshInstance3D.new()
			var cap: CapsuleMesh = CapsuleMesh.new()
			cap.radius = bag_h * 0.58
			cap.height = maxf(0.45, bag_len * 0.96)
			cap.radial_segments = 6
			cap.rings = 3
			bag.mesh = cap
			bag.material_override = _mats.sandbag
			bag.position = Vector3(bx, (float(r) + 0.5) * bag_h, bz)
			bag.rotation_degrees = Vector3(0.0, randf_range(-5.0, 5.0), 90.0)
			bag.layers = Game.RENDER_WORLD
			bag.cast_shadow = (
				GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				if r == rows - 1
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			)
			body.add_child(bag)
	_attach_box_mesh(
		body,
		"PostL",
		Vector3(-width * 0.48, height * 0.55, 0.0),
		Vector3(0.12, height * 1.1, 0.12),
		_mats.wood,
		false
	)
	_attach_box_mesh(
		body,
		"PostR",
		Vector3(width * 0.48, height * 0.55, 0.0),
		Vector3(0.12, height * 1.1, 0.12),
		_mats.wood,
		false
	)
	_parent.add_child(body)


func add_jersey_barrier(node_name: String, pos: Vector3, length: float, rot_y_deg: float) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	body.collision_layer = Game.LAYER_WORLD_STATIC
	body.collision_mask = 0
	body.set_meta(&"surface", Game.SURFACE_CONCRETE)
	body.set_meta(&"penetrable", false)

	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(length, 1.24, 0.72)
	col.shape = shape
	col.position = Vector3(0.0, 0.62, 0.0)
	body.add_child(col)

	_attach_box_mesh(
		body,
		"Base",
		Vector3(0.0, 0.24, 0.0),
		Vector3(length, 0.48, 0.74),
		_mats.concrete_dark,
		true
	)
	_attach_box_mesh(
		body, "Top", Vector3(0.0, 0.86, 0.0), Vector3(length, 0.76, 0.36), _mats.concrete, true
	)
	_attach_box_mesh(
		body,
		"StripeL",
		Vector3(-length * 0.44, 0.96, 0.0),
		Vector3(0.32, 0.26, 0.39),
		_mats.hazard,
		false
	)
	_attach_box_mesh(
		body,
		"StripeR",
		Vector3(length * 0.44, 0.96, 0.0),
		Vector3(0.32, 0.26, 0.39),
		_mats.hazard,
		false
	)
	_parent.add_child(body)


func add_shipping_container(
	node_name: String, pos: Vector3, size: Vector3, rot_y_deg: float, rusty: bool
) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	body.collision_layer = Game.LAYER_WORLD_STATIC
	body.collision_mask = 0
	body.set_meta(&"surface", Game.SURFACE_METAL)
	body.set_meta(&"penetrable", false)

	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = Vector3(0.0, size.y * 0.5, 0.0)
	body.add_child(col)

	var main_mat: StandardMaterial3D = _mats.metal_rust if rusty else _mats.metal
	_attach_box_mesh(body, "Hull", Vector3(0.0, size.y * 0.5, 0.0), size, main_mat, true)
	var rib_count: int = maxi(3, int(round(size.z / 0.85)))
	for i in range(rib_count):
		var step: float = size.z * 0.9 / maxf(1.0, float(rib_count - 1))
		var z_off: float = -size.z * 0.45 + float(i) * step
		_attach_box_mesh(
			body,
			"Rib_%d" % i,
			Vector3(0.0, size.y * 0.5, z_off),
			Vector3(size.x + 0.08, size.y - 0.16, 0.16),
			_mats.metal_rust if not rusty else _mats.metal,
			false
		)
	_attach_box_mesh(
		body,
		"TrimTop",
		Vector3(0.0, size.y - 0.06, 0.0),
		Vector3(size.x + 0.12, 0.14, size.z + 0.12),
		_mats.concrete_dark,
		false
	)
	_parent.add_child(body)


func add_ruined_building(
	node_name: String, pos: Vector3, size: Vector3, rot_y_deg: float, use_brick: bool
) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	body.collision_layer = Game.LAYER_WORLD_STATIC
	body.collision_mask = 0
	body.set_meta(&"surface", Game.SURFACE_CONCRETE)
	body.set_meta(&"penetrable", false)

	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = Vector3(0.0, size.y * 0.5, 0.0)
	body.add_child(col)

	var wall_mat: StandardMaterial3D = _mats.brick if use_brick else _mats.concrete
	_attach_box_mesh(body, "Core", Vector3(0.0, size.y * 0.5, 0.0), size, wall_mat, true)
	# Concrete cornice belt, roof parapet and recessed dark windows for realistic scale
	_attach_box_mesh(
		body,
		"Plinth",
		Vector3(0.0, 0.45, 0.0),
		Vector3(size.x + 0.22, 0.9, size.z + 0.22),
		_mats.concrete_dark,
		false
	)
	_attach_box_mesh(
		body,
		"RoofCap",
		Vector3(0.0, size.y + 0.22, 0.0),
		Vector3(size.x + 0.30, 0.44, size.z + 0.30),
		_mats.concrete_dark,
		false
	)
	var floors: int = maxi(1, int(floor(size.y / 3.4)))
	var wins_z: int = maxi(1, int(floor(size.z / 4.0)))
	for f in range(floors):
		var wy: float = 2.1 + float(f) * 3.3
		if wy > size.y - 1.2:
			continue
		for w in range(wins_z):
			var w_step: float = size.z * 0.68 / maxf(1.0, float(wins_z - 1))
			var wz: float = -size.z * 0.34 + float(w) * w_step
			if wins_z == 1:
				wz = 0.0
			_attach_box_mesh(
				body,
				"WinL_%d_%d" % [f, w],
				Vector3(-size.x * 0.5 - 0.02, wy, wz),
				Vector3(0.10, 1.55, 1.35),
				_mats.glass_dark,
				false
			)
			_attach_box_mesh(
				body,
				"WinR_%d_%d" % [f, w],
				Vector3(size.x * 0.5 + 0.02, wy, wz),
				Vector3(0.10, 1.55, 1.35),
				_mats.glass_dark,
				false
			)
			_attach_box_mesh(
				body,
				"SillL_%d_%d" % [f, w],
				Vector3(-size.x * 0.5 - 0.10, wy - 0.85, wz),
				Vector3(0.24, 0.14, 1.55),
				_mats.concrete,
				false
			)
			_attach_box_mesh(
				body,
				"SillR_%d_%d" % [f, w],
				Vector3(size.x * 0.5 + 0.10, wy - 0.85, wz),
				Vector3(0.24, 0.14, 1.55),
				_mats.concrete,
				false
			)
	_parent.add_child(body)


func add_apc_wreck(pos: Vector3, rot_y_deg: float) -> void:
	var root: Node3D = Node3D.new()
	root.name = "RustedAPC"
	root.position = pos
	root.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	_parent.add_child(root)

	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = Game.LAYER_WORLD_STATIC
	body.collision_mask = 0
	body.set_meta(&"surface", Game.SURFACE_METAL)
	body.set_meta(&"penetrable", false)
	var hull_col: CollisionShape3D = CollisionShape3D.new()
	var hull_box: BoxShape3D = BoxShape3D.new()
	hull_box.size = Vector3(2.95, 2.05, 6.8)
	hull_col.shape = hull_box
	hull_col.position = Vector3(0.0, 1.15, 0.0)
	body.add_child(hull_col)
	root.add_child(body)

	# Armored sloped hull, nose glacis, skirts, turret, mantlet and barrel
	_attach_box_mesh(
		body, "LowerHull", Vector3(0.0, 0.85, 0.0), Vector3(2.6, 0.9, 6.4), _mats.metal_rust, true
	)
	_attach_box_mesh(
		body,
		"UpperHull",
		Vector3(0.0, 1.48, -0.1),
		Vector3(2.85, 0.65, 6.1),
		_mats.metal_rust,
		true
	)
	_attach_box_mesh(
		body, "Nose", Vector3(0.0, 1.18, -3.2), Vector3(2.6, 0.72, 0.85), _mats.metal, false
	)
	_attach_box_mesh(
		body, "SkirtL", Vector3(-1.42, 0.95, 0.0), Vector3(0.14, 0.55, 5.8), _mats.metal, false
	)
	_attach_box_mesh(
		body, "SkirtR", Vector3(1.42, 0.95, 0.0), Vector3(0.14, 0.55, 5.8), _mats.metal, false
	)
	_attach_box_mesh(
		body, "Turret", Vector3(0.0, 2.12, -0.55), Vector3(1.55, 0.68, 1.75), _mats.metal, true
	)
	_attach_box_mesh(
		body,
		"Hatch",
		Vector3(-0.35, 2.50, -0.45),
		Vector3(0.55, 0.14, 0.55),
		_mats.metal_rust,
		false
	)
	var barrel: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.075
	cyl.bottom_radius = 0.095
	cyl.height = 2.85
	cyl.radial_segments = 8
	barrel.mesh = cyl
	barrel.material_override = _mats.metal
	barrel.position = Vector3(0.0, 2.16, -2.55)
	barrel.rotation_degrees = Vector3(88.0, 0.0, 0.0)
	barrel.layers = Game.RENDER_WORLD
	barrel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(barrel)

	# 8 armored wheeled tires
	var wheel_z: Array[float] = [-2.25, -0.78, 0.78, 2.25]
	for wz in wheel_z:
		for sx in [-1.36, 1.36]:
			var wheel: MeshInstance3D = MeshInstance3D.new()
			var wc: CylinderMesh = CylinderMesh.new()
			wc.top_radius = 0.52
			wc.bottom_radius = 0.52
			wc.height = 0.36
			wc.radial_segments = 10
			wheel.mesh = wc
			wheel.material_override = _mats.tire_rubber
			wheel.position = Vector3(sx, 0.52, wz)
			wheel.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			wheel.layers = Game.RENDER_WORLD
			wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(wheel)


func add_barrel(node_name: String, pos: Vector3, hazard_band: bool) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = Game.LAYER_WORLD_STATIC
	body.collision_mask = 0
	body.set_meta(&"surface", Game.SURFACE_METAL)
	body.set_meta(&"penetrable", false)
	var col: CollisionShape3D = CollisionShape3D.new()
	var cs: CylinderShape3D = CylinderShape3D.new()
	cs.radius = 0.34
	cs.height = 0.96
	col.shape = cs
	col.position = Vector3(0.0, 0.48, 0.0)
	body.add_child(col)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.34
	cyl.bottom_radius = 0.34
	cyl.height = 0.96
	cyl.radial_segments = 10
	mesh.mesh = cyl
	mesh.material_override = _mats.hazard if hazard_band else _mats.metal_rust
	mesh.position = Vector3(0.0, 0.48, 0.0)
	mesh.layers = Game.RENDER_WORLD
	body.add_child(mesh)
	_parent.add_child(body)


func add_street_lamp(node_name: String, pos: Vector3, arm_dir_x: float) -> void:
	add_visual_box(
		node_name + "Pole",
		pos + Vector3(0.0, 3.6, 0.0),
		Vector3(0.18, 7.2, 0.18),
		_mats.metal,
		false
	)
	add_visual_box(
		node_name + "Arm",
		pos + Vector3(arm_dir_x * 0.9, 7.1, 0.0),
		Vector3(1.9, 0.14, 0.14),
		_mats.metal,
		false
	)
	add_visual_box(
		node_name + "Head",
		pos + Vector3(arm_dir_x * 1.75, 6.95, 0.0),
		Vector3(0.55, 0.18, 0.32),
		_mats.concrete_dark,
		false
	)


func add_distant_skyline() -> void:
	var skyline: Array[Dictionary] = [
		{"pos": Vector3(-56.0, 14.0, -76.0), "size": Vector3(22.0, 28.0, 16.0)},
		{"pos": Vector3(-24.0, 19.0, -82.0), "size": Vector3(20.0, 38.0, 18.0)},
		{"pos": Vector3(8.0, 13.0, -78.0), "size": Vector3(24.0, 26.0, 16.0)},
		{"pos": Vector3(44.0, 21.0, -80.0), "size": Vector3(22.0, 42.0, 18.0)},
		{"pos": Vector3(-76.0, 15.0, -28.0), "size": Vector3(16.0, 30.0, 26.0)},
		{"pos": Vector3(-78.0, 12.0, 16.0), "size": Vector3(18.0, 24.0, 28.0)},
		{"pos": Vector3(76.0, 16.0, -24.0), "size": Vector3(16.0, 32.0, 28.0)},
		{"pos": Vector3(78.0, 14.0, 20.0), "size": Vector3(18.0, 28.0, 26.0)},
		{"pos": Vector3(0.0, 15.0, 82.0), "size": Vector3(38.0, 30.0, 16.0)},
		{"pos": Vector3(-42.0, 12.0, 80.0), "size": Vector3(24.0, 24.0, 16.0)},
		{"pos": Vector3(44.0, 17.0, 80.0), "size": Vector3(24.0, 34.0, 16.0)},
	]
	for i in range(skyline.size()):
		var cfg: Dictionary = skyline[i]
		add_visual_box(
			"Skyline_%d" % i,
			cfg["pos"] as Vector3,
			cfg["size"] as Vector3,
			_mats.concrete_dark if (i % 2) == 0 else _mats.brick,
			false
		)


func _attach_box_mesh(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: StandardMaterial3D,
	cast_shadow: bool
) -> void:
	parent.add_child(_make_box_mesh(node_name, pos, size, mat, cast_shadow))


func _make_box_mesh(
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: StandardMaterial3D,
	cast_shadow: bool
) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = node_name
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	inst.layers = Game.RENDER_WORLD
	inst.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	return inst
