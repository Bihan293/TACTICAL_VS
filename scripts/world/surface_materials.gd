class_name SurfaceMaterials
extends RefCounted

## Shared PBR material library for CHERNOVODSK VALLEY combining PNG environment
## textures, procedural seamless relief textures and vertex-colored terrain/foliage
## shaders. Potato Mode omits normal maps & heavy triplanar sampling for fast GPUs.

var asphalt: StandardMaterial3D
var concrete: StandardMaterial3D
var concrete_dark: StandardMaterial3D
var concrete_slab: StandardMaterial3D
var brick: StandardMaterial3D
var plaster_cream: StandardMaterial3D
var plaster_olive: StandardMaterial3D
var roof_tile: StandardMaterial3D
var roof_metal: StandardMaterial3D
var floor_wood: StandardMaterial3D
var sandbag: StandardMaterial3D
var wood: StandardMaterial3D
var dirt: StandardMaterial3D
var grass_dry: StandardMaterial3D
var terrain_vertex: StandardMaterial3D
var foliage_vertex: StandardMaterial3D
var grass_tuft: StandardMaterial3D
var bush_leaf: StandardMaterial3D
var hazard: StandardMaterial3D
var glass_dark: StandardMaterial3D
var tire_rubber: StandardMaterial3D
var road_paint: StandardMaterial3D
var metal: StandardMaterial3D
var metal_rust: StandardMaterial3D
var sector_neutral: StandardMaterial3D
var sector_blue: StandardMaterial3D
var sector_red: StandardMaterial3D


func _init(potato_mode: bool = false, enable_normals: bool = false) -> void:
	asphalt = _make_png_textured(
		"res://assets/textures/environment/asphalt_albedo.png",
		"res://assets/textures/environment/asphalt_normal.png",
		Color(0.64, 0.64, 0.63),
		0.95,
		0.0,
		Vector3(0.22, 0.22, 0.22),
		0.85,
		potato_mode,
		enable_normals
	)
	concrete = _make_png_textured(
		"res://assets/textures/environment/concrete_albedo.png",
		"res://assets/textures/environment/concrete_normal.png",
		Color(0.82, 0.78, 0.70),
		0.92,
		0.0,
		Vector3(0.28, 0.28, 0.28),
		0.95,
		potato_mode,
		enable_normals
	)
	concrete_dark = _make_png_textured(
		"res://assets/textures/environment/concrete_albedo.png",
		"res://assets/textures/environment/concrete_normal.png",
		Color(0.46, 0.45, 0.42),
		0.95,
		0.0,
		Vector3(0.30, 0.30, 0.30),
		1.05,
		potato_mode,
		enable_normals
	)
	concrete_slab = _make_png_textured(
		"res://assets/textures/environment/concrete_albedo.png",
		"res://assets/textures/environment/concrete_normal.png",
		Color(0.68, 0.65, 0.59),
		0.94,
		0.0,
		Vector3(0.25, 0.25, 0.25),
		0.80,
		potato_mode,
		enable_normals
	)
	metal = _make_png_textured(
		"res://assets/textures/environment/metal_albedo.png",
		"res://assets/textures/environment/metal_normal.png",
		Color(0.56, 0.60, 0.62),
		0.52 if not potato_mode else 0.80,
		0.70 if not potato_mode else 0.15,
		Vector3(0.45, 0.45, 0.45),
		0.85,
		potato_mode,
		enable_normals
	)
	metal_rust = _make_png_textured(
		"res://assets/textures/environment/metal_albedo.png",
		"res://assets/textures/environment/metal_normal.png",
		Color(0.48, 0.35, 0.25),
		0.80,
		0.36 if not potato_mode else 0.10,
		Vector3(0.40, 0.40, 0.40),
		0.95,
		potato_mode,
		enable_normals
	)
	brick = _make_proc_textured(
		&"brick", Color.WHITE, 0.94, 0.0, 0.48, 1.1, potato_mode, enable_normals
	)
	plaster_cream = _make_png_textured(
		"res://assets/textures/environment/concrete_albedo.png",
		"res://assets/textures/environment/concrete_normal.png",
		Color(0.84, 0.79, 0.66),
		0.95,
		0.0,
		Vector3(0.32, 0.32, 0.32),
		0.55,
		potato_mode,
		enable_normals
	)
	plaster_olive = _make_png_textured(
		"res://assets/textures/environment/concrete_albedo.png",
		"res://assets/textures/environment/concrete_normal.png",
		Color(0.66, 0.68, 0.56),
		0.95,
		0.0,
		Vector3(0.32, 0.32, 0.32),
		0.55,
		potato_mode,
		enable_normals
	)
	roof_tile = _make_proc_textured(
		&"brick", Color(0.56, 0.30, 0.23), 0.90, 0.0, 0.62, 0.9, potato_mode, enable_normals
	)
	roof_metal = _make_png_textured(
		"res://assets/textures/environment/metal_albedo.png",
		"res://assets/textures/environment/metal_normal.png",
		Color(0.34, 0.37, 0.38),
		0.72,
		0.42 if not potato_mode else 0.10,
		Vector3(0.38, 0.38, 0.38),
		0.65,
		potato_mode,
		enable_normals
	)
	floor_wood = _make_proc_textured(
		&"wood", Color(0.76, 0.64, 0.50), 0.90, 0.0, 0.52, 0.85, potato_mode, enable_normals
	)
	sandbag = _make_proc_textured(
		&"sandbag", Color.WHITE, 0.96, 0.0, 0.85, 1.0, potato_mode, enable_normals
	)
	wood = _make_proc_textured(
		&"wood", Color.WHITE, 0.89, 0.0, 0.68, 0.95, potato_mode, enable_normals
	)
	dirt = _make_proc_textured(
		&"dirt", Color(0.92, 0.84, 0.68), 0.98, 0.0, 0.22, 0.8, potato_mode, enable_normals
	)
	grass_dry = _make_proc_textured(
		&"dirt", Color(0.58, 0.64, 0.42), 0.98, 0.0, 0.18, 0.7, potato_mode, enable_normals
	)
	terrain_vertex = _make_terrain_mat(potato_mode, enable_normals)
	foliage_vertex = _make_foliage_mat()
	grass_tuft = _make_grass_tuft_mat()
	bush_leaf = _make_solid(Color(0.24, 0.31, 0.17), 0.96, 0.0)
	hazard = _make_proc_textured(
		&"hazard", Color.WHITE, 0.76, 0.05, 0.85, 0.55, potato_mode, enable_normals
	)
	glass_dark = _make_solid(Color(0.10, 0.13, 0.16), 0.28, 0.25)
	tire_rubber = _make_solid(Color(0.12, 0.12, 0.13), 0.95, 0.0)
	road_paint = _make_solid(Color(0.82, 0.78, 0.58), 0.94, 0.0)
	sector_neutral = _make_solid(Color(0.74, 0.76, 0.78), 0.65, 0.0)
	sector_blue = _make_solid(Color(0.20, 0.56, 0.96), 0.55, 0.0)
	sector_blue.emission_enabled = true
	sector_blue.emission = Color(0.12, 0.36, 0.72)
	sector_blue.emission_energy_multiplier = 0.65
	sector_red = _make_solid(Color(0.92, 0.24, 0.20), 0.55, 0.0)
	sector_red.emission_enabled = true
	sector_red.emission = Color(0.68, 0.14, 0.10)
	sector_red.emission_energy_multiplier = 0.65


func sector_material_for(owner: int) -> StandardMaterial3D:
	if owner == Game.SectorOwner.BLUE:
		return sector_blue
	if owner == Game.SectorOwner.RED:
		return sector_red
	return sector_neutral


func _make_terrain_mat(potato_mode: bool, enable_normals: bool = false) -> StandardMaterial3D:
	var pair: Dictionary = ProceduralTextures.get_pair(&"dirt")
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.0, 1.0)
	mat.roughness = 0.98
	mat.metallic = 0.0
	mat.albedo_texture = pair["albedo"] as Texture2D
	mat.uv1_scale = Vector3(0.08, 0.08, 0.08)
	mat.uv1_triplanar = not potato_mode
	mat.uv1_world_triplanar = not potato_mode
	mat.texture_filter = (
		BaseMaterial3D.TEXTURE_FILTER_LINEAR
		if potato_mode
		else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	)
	if not potato_mode and enable_normals:
		mat.normal_enabled = true
		mat.normal_texture = pair["normal"] as Texture2D
		mat.normal_scale = 0.55
	return mat


func _make_foliage_mat() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.94
	mat.metallic = 0.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _make_grass_tuft_mat() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = ProceduralTextures.get_grass_tuft()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.45
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.95
	mat.metallic = 0.0
	return mat


func _make_png_textured(
	albedo_path: String,
	normal_path: String,
	tint: Color,
	roughness: float,
	metallic: float,
	uv_scale: Vector3,
	normal_scale: float,
	potato_mode: bool,
	enable_normals: bool = false
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = roughness
	mat.metallic = metallic
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = not potato_mode
	mat.uv1_world_triplanar = not potato_mode
	mat.texture_filter = (
		BaseMaterial3D.TEXTURE_FILTER_LINEAR
		if potato_mode
		else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	)
	if ResourceLoader.exists(albedo_path):
		mat.albedo_texture = load(albedo_path) as Texture2D
	if not potato_mode and enable_normals and ResourceLoader.exists(normal_path):
		mat.normal_enabled = true
		mat.normal_texture = load(normal_path) as Texture2D
		mat.normal_scale = normal_scale
	return mat


func _make_proc_textured(
	kind: StringName,
	tint: Color,
	roughness: float,
	metallic: float,
	scale_val: float,
	normal_scale: float,
	potato_mode: bool,
	enable_normals: bool = false
) -> StandardMaterial3D:
	var pair: Dictionary = ProceduralTextures.get_pair(kind)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = roughness
	mat.metallic = metallic
	mat.uv1_scale = Vector3(scale_val, scale_val, scale_val)
	mat.uv1_triplanar = not potato_mode
	mat.uv1_world_triplanar = not potato_mode
	mat.texture_filter = (
		BaseMaterial3D.TEXTURE_FILTER_LINEAR
		if potato_mode
		else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	)
	mat.albedo_texture = pair["albedo"] as Texture2D
	if not potato_mode and enable_normals:
		mat.normal_enabled = true
		mat.normal_texture = pair["normal"] as Texture2D
		mat.normal_scale = normal_scale
	return mat


func _make_solid(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat
