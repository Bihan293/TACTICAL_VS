class_name SurfaceMaterials
extends RefCounted

## Shared PBR material library combining the repo's 512x512 PNG environment
## textures (fixed to real-world triplanar scale in meters per tile) with
## seamless procedural textures. Potato Mode omits normal maps & heavy sheen.

var asphalt: StandardMaterial3D
var concrete: StandardMaterial3D
var concrete_dark: StandardMaterial3D
var brick: StandardMaterial3D
var metal: StandardMaterial3D
var metal_rust: StandardMaterial3D
var sandbag: StandardMaterial3D
var wood: StandardMaterial3D
var dirt: StandardMaterial3D
var grass_dry: StandardMaterial3D
var hazard: StandardMaterial3D
var glass_dark: StandardMaterial3D
var tire_rubber: StandardMaterial3D
var road_paint: StandardMaterial3D
var sector_neutral: StandardMaterial3D
var sector_blue: StandardMaterial3D
var sector_red: StandardMaterial3D


func _init(potato_mode: bool = false) -> void:
	asphalt = _make_png_textured(
		"res://assets/textures/environment/asphalt_albedo.png",
		"res://assets/textures/environment/asphalt_normal.png",
		Color(0.68, 0.67, 0.66),
		0.94,
		0.0,
		Vector3(0.24, 0.24, 0.24),
		0.95,
		potato_mode
	)
	concrete = _make_png_textured(
		"res://assets/textures/environment/concrete_albedo.png",
		"res://assets/textures/environment/concrete_normal.png",
		Color(0.84, 0.80, 0.72),
		0.92,
		0.0,
		Vector3(0.28, 0.28, 0.28),
		1.05,
		potato_mode
	)
	concrete_dark = _make_png_textured(
		"res://assets/textures/environment/concrete_albedo.png",
		"res://assets/textures/environment/concrete_normal.png",
		Color(0.50, 0.48, 0.44),
		0.95,
		0.0,
		Vector3(0.32, 0.32, 0.32),
		1.15,
		potato_mode
	)
	metal = _make_png_textured(
		"res://assets/textures/environment/metal_albedo.png",
		"res://assets/textures/environment/metal_normal.png",
		Color(0.56, 0.60, 0.62),
		0.52 if not potato_mode else 0.78,
		0.70 if not potato_mode else 0.15,
		Vector3(0.45, 0.45, 0.45),
		0.90,
		potato_mode
	)
	metal_rust = _make_png_textured(
		"res://assets/textures/environment/metal_albedo.png",
		"res://assets/textures/environment/metal_normal.png",
		Color(0.50, 0.36, 0.26),
		0.78,
		0.38 if not potato_mode else 0.10,
		Vector3(0.42, 0.42, 0.42),
		1.0,
		potato_mode
	)
	brick = _make_proc_textured(&"brick", Color.WHITE, 0.93, 0.0, 0.50, 1.2, potato_mode)
	sandbag = _make_proc_textured(&"sandbag", Color.WHITE, 0.96, 0.0, 0.85, 1.05, potato_mode)
	wood = _make_proc_textured(&"wood", Color.WHITE, 0.88, 0.0, 0.68, 1.0, potato_mode)
	dirt = _make_proc_textured(
		&"dirt", Color(0.96, 0.91, 0.80), 0.97, 0.0, 0.28, 0.9, potato_mode
	)
	grass_dry = _make_proc_textured(
		&"dirt", Color(0.64, 0.68, 0.48), 0.98, 0.0, 0.22, 0.8, potato_mode
	)
	hazard = _make_proc_textured(&"hazard", Color.WHITE, 0.74, 0.06, 0.85, 0.55, potato_mode)
	glass_dark = _make_solid(Color(0.10, 0.13, 0.16), 0.28, 0.25)
	tire_rubber = _make_solid(Color(0.12, 0.12, 0.13), 0.95, 0.0)
	road_paint = _make_solid(Color(0.78, 0.74, 0.56), 0.94, 0.0)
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


func _make_png_textured(
	albedo_path: String,
	normal_path: String,
	tint: Color,
	roughness: float,
	metallic: float,
	uv_scale: Vector3,
	normal_scale: float,
	potato_mode: bool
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
	if not potato_mode and ResourceLoader.exists(normal_path):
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
	potato_mode: bool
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
	if not potato_mode:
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
