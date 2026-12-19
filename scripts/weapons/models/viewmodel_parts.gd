class_name ViewmodelParts
extends RefCounted

## Shared primitive mesh and PBR material builders for first-person weapons
## and gloved arms. Every mesh renders on Game.RENDER_VIEWMODEL with no shadows.


static func make_materials() -> Dictionary:
	var metal_pair: Dictionary = ProceduralTextures.get_pair(&"gun_metal")
	var wood_pair: Dictionary = ProceduralTextures.get_pair(&"wood")
	var camo_pair: Dictionary = ProceduralTextures.get_pair(&"camo_ally")

	return {
		"steel": _make_tex_mat(metal_pair, Color(0.20, 0.21, 0.23), 0.36, 0.86, 4.0, 0.55),
		"steel_dark": _make_tex_mat(metal_pair, Color(0.11, 0.12, 0.13), 0.42, 0.78, 5.0, 0.45),
		"fde": _make_tex_mat(metal_pair, Color(0.56, 0.47, 0.34), 0.60, 0.18, 4.0, 0.40),
		"polymer": _make_tex_mat(metal_pair, Color(0.14, 0.14, 0.15), 0.72, 0.08, 6.0, 0.35),
		"bakelite": _make_tex_mat(wood_pair, Color(0.58, 0.26, 0.14), 0.52, 0.06, 4.0, 0.45),
		"ak_wood": _make_tex_mat(wood_pair, Color(0.52, 0.29, 0.15), 0.62, 0.0, 3.0, 0.70),
		"sleeve": _make_tex_mat(camo_pair, Color(0.92, 0.94, 0.88), 0.94, 0.0, 3.5, 0.65),
		"glove": _make_tex_mat(metal_pair, Color(0.15, 0.14, 0.12), 0.88, 0.0, 6.0, 0.45),
		"skin": _make_solid(Color(0.68, 0.52, 0.40), 0.86, 0.0),
		"optic_glass": _make_glass(),
		"red_dot": _make_unshaded(Color(1.0, 0.20, 0.14)),
		"green_dot": _make_unshaded(Color(0.32, 1.0, 0.42)),
	}


static func add_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: StandardMaterial3D,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = node_name
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.layers = Game.RENDER_VIEWMODEL
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst


static func add_cyl(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	length: float,
	mat: StandardMaterial3D,
	rot_deg: Vector3 = Vector3(90.0, 0.0, 0.0)
) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = node_name
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = length
	cyl.radial_segments = 10
	inst.mesh = cyl
	inst.material_override = mat
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.layers = Game.RENDER_VIEWMODEL
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst


static func _make_tex_mat(
	pair: Dictionary, tint: Color, rough: float, metal: float, uv_s: float, n_scale: float
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = rough
	mat.metallic = metal
	mat.uv1_scale = Vector3(uv_s, uv_s, uv_s)
	mat.albedo_texture = pair["albedo"] as Texture2D
	mat.normal_enabled = true
	mat.normal_texture = pair["normal"] as Texture2D
	mat.normal_scale = n_scale
	return mat


static func _make_solid(color: Color, rough: float, metal: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = metal
	return mat


static func _make_glass() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.56, 0.66, 0.22)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.08
	mat.metallic = 0.2
	return mat


static func _make_unshaded(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat
