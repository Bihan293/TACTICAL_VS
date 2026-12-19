class_name WeaponData
extends Resource

## Typed configuration for a single GLB tactical firearm. optic_height matches
## the exact local Y coordinate of the sight reticle/iron notch after rotating
## the GLB model 180 deg around Y (barrel pointing downrange along -Z).

@export var id: StringName = &"m4a1"
@export var display_name: String = "M4A1"
@export var glb_path: String = "weapons/rifle_m4.glb"
@export var sound_key: StringName = &"shot_rifle"
@export var damage: float = 34.0
@export var muzzle_velocity: float = 240.0
@export var gravity_scale: float = 0.55
@export var penetration: float = 1.15
@export var fire_interval: float = 0.082
@export var allow_auto: bool = true
@export var mag_size: int = 30
@export var reserve_ammo: int = 150
@export var reload_time: float = 1.90
@export var ads_fov: float = 48.0
@export var optic_height: float = 0.156
@export var ads_z: float = 0.25
@export var recoil_pitch: float = 0.014
@export var recoil_yaw: float = 0.006
@export var hip_spread: float = 0.020
@export var ads_spread: float = 0.003
@export var suppression_power: float = 0.26
@export var loudness: float = 68.0
@export var tracer_every: int = 3
@export var muzzle_offset: Vector3 = Vector3(0.0, 0.062, -0.616)
@export var eject_offset: Vector3 = Vector3(0.025, 0.080, -0.088)
@export var right_wrist: Vector3 = Vector3(0.004, -0.048, 0.006)
@export var left_wrist: Vector3 = Vector3(-0.012, 0.040, -0.262)
@export var has_holo_dot: bool = false
@export var holo_dot_pos: Vector3 = Vector3(0.0, 0.156, -0.115)
@export var is_pistol: bool = false
