class_name WorldLighting
extends Node3D

## Configures late-afternoon Golden Hour, Overcast or Dusk lighting presets and
## adjusts directional shadows according to graphics quality (Low/Balanced/High).

var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _sky_mat: ProceduralSkyMaterial
var _env: Environment
var _sky: Sky


func _ready() -> void:
	_sun = DirectionalLight3D.new()
	_sun.name = "SunLight"
	_sun.shadow_bias = 0.03
	_sun.shadow_normal_bias = 1.15
	add_child(_sun)

	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnvironment"
	add_child(_world_env)
	apply_preset(MatchConfig.TimeOfDay.GOLDEN, MatchConfig.Quality.BALANCED)


func apply_preset(tod: MatchConfig.TimeOfDay, quality: MatchConfig.Quality) -> void:
	if _sun == null or _world_env == null:
		return
	if _env == null:
		_sky_mat = ProceduralSkyMaterial.new()
		_env = Environment.new()
		_sky = Sky.new()
		_sky.sky_material = _sky_mat
		_env.sky = _sky
		_world_env.environment = _env
	var potato: bool = quality == MatchConfig.Quality.POTATO
	var sky_mat: ProceduralSkyMaterial = _sky_mat
	var env: Environment = _env
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = (Environment.TONE_MAPPER_LINEAR if potato else Environment.TONE_MAPPER_ACES)
	env.fog_enabled = true
	env.adjustment_enabled = not potato
	env.adjustment_contrast = 1.08

	match tod:
		MatchConfig.TimeOfDay.OVERCAST:
			_sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
			_sun.light_color = Color(0.92, 0.94, 0.98)
			_sun.light_energy = 1.35
			sky_mat.sky_top_color = Color(0.36, 0.40, 0.45)
			sky_mat.sky_horizon_color = Color(0.68, 0.70, 0.72)
			sky_mat.ground_horizon_color = Color(0.46, 0.46, 0.46)
			env.ambient_light_energy = 0.85
			env.fog_light_color = Color(0.64, 0.66, 0.68)
			env.fog_density = 0.0040
			env.tonemap_exposure = 1.02
		MatchConfig.TimeOfDay.DUSK:
			_sun.rotation_degrees = Vector3(-14.0, -56.0, 0.0)
			_sun.light_color = Color(1.0, 0.62, 0.40)
			_sun.light_energy = 1.15
			sky_mat.sky_top_color = Color(0.10, 0.14, 0.26)
			sky_mat.sky_horizon_color = Color(0.58, 0.36, 0.28)
			sky_mat.ground_horizon_color = Color(0.24, 0.20, 0.18)
			env.ambient_light_energy = 0.46
			env.fog_light_color = Color(0.32, 0.24, 0.26)
			env.fog_density = 0.0042
			env.tonemap_exposure = 1.12
		_:
			_sun.rotation_degrees = Vector3(-30.0, -44.0, 0.0)
			_sun.light_color = Color(1.0, 0.89, 0.72)
			_sun.light_energy = 1.95
			sky_mat.sky_top_color = Color(0.22, 0.33, 0.48)
			sky_mat.sky_horizon_color = Color(0.76, 0.70, 0.60)
			sky_mat.ground_horizon_color = Color(0.52, 0.47, 0.40)
			env.ambient_light_energy = 0.68
			env.fog_light_color = Color(0.66, 0.62, 0.54)
			env.fog_density = 0.0032
			env.tonemap_exposure = 1.05

	env.fog_sky_affect = 0.0 if potato else 0.32

	_sun.shadow_enabled = (
		quality == MatchConfig.Quality.BALANCED or quality == MatchConfig.Quality.HIGH
	)
	_sun.directional_shadow_mode = (
		DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		if quality != MatchConfig.Quality.HIGH
		else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	)
	var sdist: float = 60.0 if quality == MatchConfig.Quality.BALANCED else 140.0
	_sun.directional_shadow_max_distance = sdist
