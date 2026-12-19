class_name WorldLighting
extends Node3D

## Overcast late-afternoon tactical atmosphere within the mobile budget:
## one 2048px shadowed DirectionalLight3D, procedural sky, atmospheric haze,
## ACES filmic tone mapping. Zero SDFGI/SSR/SSAO.


func _ready() -> void:
	_build_sun()
	_build_environment()


func _build_sun() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation_degrees = Vector3(-34.0, -38.0, 0.0)
	sun.light_color = Color(1.0, 0.90, 0.76)
	sun.light_energy = 1.65
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 110.0
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.2
	add_child(sun)


func _build_environment() -> void:
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.26, 0.34, 0.44)
	sky_mat.sky_horizon_color = Color(0.68, 0.65, 0.58)
	sky_mat.ground_bottom_color = Color(0.18, 0.16, 0.14)
	sky_mat.ground_horizon_color = Color(0.45, 0.42, 0.37)
	sky_mat.sun_angle_max = 18.0
	sky_mat.sky_energy_multiplier = 1.05

	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.02
	env.fog_enabled = true
	env.fog_light_color = Color(0.58, 0.56, 0.50)
	env.fog_density = 0.0085
	env.fog_sky_affect = 0.35

	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)
