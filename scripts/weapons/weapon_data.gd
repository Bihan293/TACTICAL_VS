class_name WeaponData
extends Resource

## Typed configuration for a single tactical firearm. Zero gameplay logic here;
## WeaponSystem and WeaponViewmodel read these stats.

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
@export var ads_fov: float = 52.0
@export var recoil_pitch: float = 0.015
@export var recoil_yaw: float = 0.007
@export var hip_spread: float = 0.022
@export var ads_spread: float = 0.004
@export var suppression_power: float = 0.24
@export var loudness: float = 65.0
@export var tracer_every: int = 3
@export var body_color: Color = Color(0.16, 0.17, 0.18)
@export var accent_color: Color = Color(0.32, 0.29, 0.22)
@export var barrel_length: float = 0.42
@export var is_pistol: bool = false
