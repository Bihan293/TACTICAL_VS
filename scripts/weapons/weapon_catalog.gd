class_name WeaponCatalog
extends RefCounted

## Factory returning the three distinct tactical weapons in the vertical slice:
## M4A1 SOPMOD 5.56, AK-74M 5.45, and M9A3 9mm FDE.


static func build_all() -> Array[WeaponData]:
	return [_make_m4a1(), _make_ak74m(), _make_m9a3()]


static func _make_m4a1() -> WeaponData:
	var w: WeaponData = WeaponData.new()
	w.id = &"m4a1"
	w.display_name = "M4A1 5.56"
	w.sound_key = &"shot_rifle"
	w.damage = 34.0
	w.muzzle_velocity = 240.0
	w.gravity_scale = 0.55
	w.penetration = 1.15
	w.fire_interval = 0.082
	w.allow_auto = true
	w.mag_size = 30
	w.reserve_ammo = 150
	w.reload_time = 1.90
	w.ads_fov = 48.0
	w.optic_height = M4A1Builder.OPTIC_Y
	w.ads_z = 0.24
	w.recoil_pitch = 0.014
	w.recoil_yaw = 0.006
	w.hip_spread = 0.020
	w.ads_spread = 0.0030
	w.suppression_power = 0.26
	w.loudness = 68.0
	w.tracer_every = 3
	w.is_pistol = false
	return w


static func _make_ak74m() -> WeaponData:
	var w: WeaponData = WeaponData.new()
	w.id = &"ak74m"
	w.display_name = "AK-74M"
	w.sound_key = &"shot_ak"
	w.damage = 46.0
	w.muzzle_velocity = 220.0
	w.gravity_scale = 0.68
	w.penetration = 1.48
	w.fire_interval = 0.102
	w.allow_auto = true
	w.mag_size = 30
	w.reserve_ammo = 120
	w.reload_time = 2.15
	w.ads_fov = 50.0
	w.optic_height = AK74MBuilder.OPTIC_Y
	w.ads_z = 0.23
	w.recoil_pitch = 0.022
	w.recoil_yaw = 0.010
	w.hip_spread = 0.025
	w.ads_spread = 0.0042
	w.suppression_power = 0.35
	w.loudness = 78.0
	w.tracer_every = 2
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
	w.fire_interval = 0.140
	w.allow_auto = false
	w.mag_size = 15
	w.reserve_ammo = 75
	w.reload_time = 1.32
	w.ads_fov = 58.0
	w.optic_height = M9A3Builder.OPTIC_Y
	w.ads_z = 0.28
	w.recoil_pitch = 0.018
	w.recoil_yaw = 0.008
	w.hip_spread = 0.023
	w.ads_spread = 0.0062
	w.suppression_power = 0.14
	w.loudness = 46.0
	w.tracer_every = 4
	w.is_pistol = true
	return w
