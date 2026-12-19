class_name WeaponCatalog
extends RefCounted

## Factory returning the three tactical weapons in the vertical slice:
## M4A1 Tactical rifle, AK-74M heavy assault rifle, and M9A3 sidearm.


static func build_all() -> Array[WeaponData]:
	return [_make_m4a1(), _make_ak74m(), _make_m9a3()]


static func _make_m4a1() -> WeaponData:
	var w: WeaponData = WeaponData.new()
	w.id = &"m4a1"
	w.display_name = "M4A1 5.56"
	w.sound_key = &"shot_rifle"
	w.damage = 34.0
	w.muzzle_velocity = 235.0
	w.gravity_scale = 0.55
	w.penetration = 1.15
	w.fire_interval = 0.084
	w.allow_auto = true
	w.mag_size = 30
	w.reserve_ammo = 150
	w.reload_time = 1.9
	w.ads_fov = 48.0
	w.recoil_pitch = 0.014
	w.recoil_yaw = 0.006
	w.hip_spread = 0.020
	w.ads_spread = 0.0032
	w.suppression_power = 0.26
	w.loudness = 68.0
	w.tracer_every = 3
	w.body_color = Color(0.16, 0.17, 0.18)
	w.accent_color = Color(0.46, 0.40, 0.30)
	w.barrel_length = 0.44
	w.is_pistol = false
	return w


static func _make_ak74m() -> WeaponData:
	var w: WeaponData = WeaponData.new()
	w.id = &"ak74m"
	w.display_name = "AK-74M"
	w.sound_key = &"shot_ak"
	w.damage = 44.0
	w.muzzle_velocity = 215.0
	w.gravity_scale = 0.68
	w.penetration = 1.45
	w.fire_interval = 0.104
	w.allow_auto = true
	w.mag_size = 30
	w.reserve_ammo = 120
	w.reload_time = 2.15
	w.ads_fov = 52.0
	w.recoil_pitch = 0.022
	w.recoil_yaw = 0.011
	w.hip_spread = 0.026
	w.ads_spread = 0.0046
	w.suppression_power = 0.34
	w.loudness = 78.0
	w.tracer_every = 2
	w.body_color = Color(0.14, 0.14, 0.15)
	w.accent_color = Color(0.36, 0.22, 0.14)
	w.barrel_length = 0.48
	w.is_pistol = false
	return w


static func _make_m9a3() -> WeaponData:
	var w: WeaponData = WeaponData.new()
	w.id = &"m9a3"
	w.display_name = "M9A3 9MM"
	w.sound_key = &"shot_pistol"
	w.damage = 28.0
	w.muzzle_velocity = 165.0
	w.gravity_scale = 0.85
	w.penetration = 0.55
	w.fire_interval = 0.145
	w.allow_auto = false
	w.mag_size = 15
	w.reserve_ammo = 75
	w.reload_time = 1.35
	w.ads_fov = 60.0
	w.recoil_pitch = 0.018
	w.recoil_yaw = 0.008
	w.hip_spread = 0.024
	w.ads_spread = 0.0065
	w.suppression_power = 0.14
	w.loudness = 46.0
	w.tracer_every = 4
	w.body_color = Color(0.20, 0.20, 0.21)
	w.accent_color = Color(0.50, 0.43, 0.32)
	w.barrel_length = 0.18
	w.is_pistol = true
	return w
