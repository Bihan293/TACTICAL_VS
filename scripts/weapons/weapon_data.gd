class_name WeaponData
extends Resource

## Typed configuration for a single tactical firearm. optic_height matches the
## exact local Y coordinate of the sight reticle so ADS puts it at screen center.

@export var id: StringName = &"m4a1"
@export var display_name: String = "M4A1"
@export var sound_key: StringName = &"shot_rifle"
@export var damage: float = 34.0
@export var muzzle_velocity: float = 220.0
@export var gravity_scale: float = 0.65
@export var penetration: float = 1.0
@export var fire_interval: float = 0.088
@export var allow_auto: bool = true
@export var mag_size: int = 30
@export var reserve_ammo: int = 150
@export var reload_time: float = 1.95
@export var ads_fov: float = 50.0
@export var optic_height: float = 0.088
@export var ads_z: float = 0.24
@export var recoil_pitch: float = 0.015
@export var recoil_yaw: float = 0.007
@export var hip_spread: float = 0.022
@export var ads_spread: float = 0.004
@export var suppression_power: float = 0.24
@export var loudness: float = 65.0
@export var tracer_every: int = 3
@export var is_pistol: bool = false
