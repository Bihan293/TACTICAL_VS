class_name WorldLighting
extends Node3D

## Dramatic late-afternoon tactical atmosphere matching Squad/Arma mood:
## warm directional sun with 2048px shadows, cool overcast sky fill, crisp ACES
## filmic tonemapping and aerial perspective haze. Zero SDFGI/SSR/SSAO.


func _ready() -> void:
	_build_sun()
	_build_environment()


func _build_sun() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation_degrees = Vector3(-30.0, -44.0, 0.0)
	sun.light_color = Color(1.0, 0.89, 0.72)
	sun.light_energy = 1.95
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 120.0
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.15
	add_child(sun)


func _build_environment() -> void:
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.33, 0.48)
	sky_mat.sky_horizon_color = Color(0.76, 0.70, 0.60)
	sky_mat.ground_bottom_color = Color(0.20, 0.17, 0.14)
	sky_mat.ground_horizon_color = Color(0.52, 0.47, 0.40)
	sky_mat.sun_angle_max = 14.0
	sky_mat.sky_energy_multiplier = 1.12

	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.62, 0.54)
	env.fog_density = 0.0072
	env.fog_sky_affect = 0.38
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.06

	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)
