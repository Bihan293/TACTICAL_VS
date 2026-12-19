class_name SurfaceMaterials
extends RefCounted

## Shared PBR material library built from the repo's 512x512 seamless
## textures plus lightweight mobile-budget materials for props and accents.

var asphalt: StandardMaterial3D
var concrete: StandardMaterial3D
var concrete_dark: StandardMaterial3D
var metal: StandardMaterial3D
var metal_rust: StandardMaterial3D
var sandbag: StandardMaterial3D
var wood: StandardMaterial3D
var dirt: StandardMaterial3D
var hazard: StandardMaterial3D


func _init() -> void:
	asphalt = _make_textured(
		"res://assets/textures/environment/asphalt_albedo.png",
		"res://assets/textures/environment/asphalt_normal.png",
		Color(0.76, 0.76, 0.78),
		0.92,
		0.0,
		Vector3(14.0, 14.0, 1.0),
		0.85
	)
	concrete = _make_textured(
		"res://assets/textures/environment/concrete_albedo.png",
		"res://assets/textures/environment/concrete_normal.png",
		Color(0.84, 0.81, 0.76),
		0.90,
		0.0,
		Vector3(2.2, 2.2, 1.0),
		0.9
	)
	concrete_dark = _make_textured(
		"res://assets/textures/environment/concrete_albedo.png",
		"res://assets/textures/environment/concrete_normal.png",
		Color(0.54, 0.52, 0.49),
		0.94,
		0.0,
		Vector3(1.6, 1.6, 1.0),
		1.0
	)
	metal = _make_textured(
		"res://assets/textures/environment/metal_albedo.png",
		"res://assets/textures/environment/metal_normal.png",
		Color(0.56, 0.60, 0.62),
		0.48,
		0.72,
		Vector3(1.5, 1.5, 1.0),
		0.85
	)
	metal_rust = _make_textured(
		"res://assets/textures/environment/metal_albedo.png",
		"res://assets/textures/environment/metal_normal.png",
		Color(0.45, 0.36, 0.28),
		0.74,
		0.45,
		Vector3(1.8, 1.8, 1.0),
		1.0
	)
	sandbag = _make_solid(Color(0.55, 0.49, 0.36), 0.96, 0.0)
	wood = _make_solid(Color(0.46, 0.33, 0.21), 0.88, 0.0)
	dirt = _make_solid(Color(0.36, 0.31, 0.25), 0.98, 0.0)
	hazard = _make_solid(Color(0.74, 0.48, 0.14), 0.68, 0.05)


func _make_textured(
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
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(albedo_path):
		mat.albedo_texture = load(albedo_path) as Texture2D
	if ResourceLoader.exists(normal_path):
		mat.normal_enabled = true
		mat.normal_texture = load(normal_path) as Texture2D
		mat.normal_scale = normal_scale
	return mat


func _make_solid(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat
