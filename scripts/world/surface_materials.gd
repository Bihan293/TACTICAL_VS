class_name SurfaceMaterials
extends RefCounted

## Shared PBR material library combining the repo's 512x512 PNG environment
## textures (fixed to real-world triplanar scale in meters per tile) with
## seamless procedural textures for sandbags, wood, brick, dirt, guns and gear.

var asphalt: StandardMaterial3D
var concrete: StandardMaterial3D
var concrete_dark: StandardMaterial3D
var brick: StandardMaterial3D
var metal: StandardMaterial3D
var metal_rust: StandardMaterial3D
var sandbag: StandardMaterial3D
var wood: StandardMaterial3D
var dirt: StandardMaterial3D
var hazard: StandardMaterial3D
var glass_dark: StandardMaterial3D
var tire_rubber: StandardMaterial3D
var road_paint: StandardMaterial3D


func _init() -> void:
	asphalt = _make_png_textured(
		"res://assets/textures/environment/asphalt_albedo.png",
		"res://assets/textures/environment/asphalt_normal.png",
		Color(0.76, 0.75, 0.74),
		0.92,
		0.0,
		Vector3(0.28, 0.28, 0.28),
		1.0
	)
	concrete = _make_png_textured(
		"res://assets/textures/environment/concrete_albedo.png",
		"res://assets/textures/environment/concrete_normal.png",
		Color(0.86, 0.83, 0.76),
		0.90,
		0.0,
		Vector3(0.32, 0.32, 0.32),
		1.15
	)
	concrete_dark = _make_png_textured(
		"res://assets/textures/environment/concrete_albedo.png",
		"res://assets/textures/environment/concrete_normal.png",
		Color(0.56, 0.54, 0.50),
		0.94,
		0.0,
		Vector3(0.38, 0.38, 0.38),
		1.25
	)
	metal = _make_png_textured(
		"res://assets/textures/environment/metal_albedo.png",
		"res://assets/textures/environment/metal_normal.png",
		Color(0.58, 0.62, 0.64),
		0.46,
		0.76,
		Vector3(0.45, 0.45, 0.45),
		0.95
	)
	metal_rust = _make_png_textured(
		"res://assets/textures/environment/metal_albedo.png",
		"res://assets/textures/environment/metal_normal.png",
		Color(0.50, 0.36, 0.26),
		0.72,
		0.48,
		Vector3(0.42, 0.42, 0.42),
		1.1
	)
	brick = _make_proc_textured(&"brick", Color.WHITE, 0.92, 0.0, 0.55, 1.3)
	sandbag = _make_proc_textured(&"sandbag", Color.WHITE, 0.96, 0.0, 0.85, 1.15)
	wood = _make_proc_textured(&"wood", Color.WHITE, 0.86, 0.0, 0.70, 1.1)
	dirt = _make_proc_textured(&"dirt", Color.WHITE, 0.97, 0.0, 0.35, 1.0)
	hazard = _make_proc_textured(&"hazard", Color.WHITE, 0.70, 0.08, 0.85, 0.6)
	glass_dark = _make_solid(Color(0.10, 0.13, 0.16), 0.22, 0.35)
	tire_rubber = _make_solid(Color(0.12, 0.12, 0.13), 0.95, 0.0)
	road_paint = _make_solid(Color(0.76, 0.72, 0.56), 0.92, 0.0)


func _make_png_textured(
	albedo_path: String,
	normal_path: String,
	tint: Color,
	roughness: float,
	metallic: float,
	uv_scale: Vector3,
	normal_scale: float
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = roughness
	mat.metallic = metallic
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(albedo_path):
		mat.albedo_texture = load(albedo_path) as Texture2D
	if ResourceLoader.exists(normal_path):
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
	normal_scale: float
) -> StandardMaterial3D:
	var pair: Dictionary = ProceduralTextures.get_pair(kind)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = roughness
	mat.metallic = metallic
	mat.uv1_scale = Vector3(scale_val, scale_val, scale_val)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.albedo_texture = pair["albedo"] as Texture2D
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
