class_name WeaponCatalog
extends RefCounted

## Factory returning the four validated GLB tactical firearms:
## M4A1 5.56, AK-74M 5.45, Glock 17 9MM and Desert Eagle .45.


static func build_all() -> Array[WeaponData]:
	return [_make_m4a1(), _make_ak74m(), _make_glock17(), _make_deagle()]


static func get_by_id(weapon_id: StringName) -> WeaponData:
	for w in build_all():
		if w.id == weapon_id:
			return w
	return _make_m4a1()


static func _make_m4a1() -> WeaponData:
	var w: WeaponData = WeaponData.new()
	w.id = &"m4a1"
	w.display_name = "M4A1 5.56"
	w.glb_path = "weapons/rifle_m4.glb"
	w.sound_key = &"shot_rifle"
	w.damage = 34.0
	w.muzzle_velocity = 245.0
	w.gravity_scale = 0.55
	w.penetration = 1.15
	w.fire_interval = 0.082
	w.allow_auto = true
	w.mag_size = 30
	w.reserve_ammo = 150
	w.reload_time = 1.90
	w.ads_fov = 48.0
	w.optic_height = 0.155
	w.ads_z = 0.24
	w.recoil_pitch = 0.014
	w.recoil_yaw = 0.006
	w.hip_spread = 0.020
	w.ads_spread = 0.0028
	w.suppression_power = 0.26
	w.loudness = 68.0
	w.tracer_every = 3
	w.muzzle_offset = Vector3(0.0, 0.062, -0.616)
	w.eject_offset = Vector3(0.028, 0.080, -0.088)
	w.right_wrist = Vector3(0.004, -0.048, 0.006)
	w.left_wrist = Vector3(-0.012, 0.040, -0.262)
	w.has_holo_dot = true
	w.holo_dot_pos = Vector3(0.0, 0.155, -0.106)
	w.is_pistol = false
	return w


static func _make_ak74m() -> WeaponData:
	var w: WeaponData = WeaponData.new()
	w.id = &"ak74m"
	w.display_name = "AK-74M"
	w.glb_path = "weapons/rifle_ak.glb"
	w.sound_key = &"shot_ak"
	w.damage = 46.0
	w.muzzle_velocity = 225.0
	w.gravity_scale = 0.68
	w.penetration = 1.48
	w.fire_interval = 0.102
	w.allow_auto = true
	w.mag_size = 30
	w.reserve_ammo = 120
	w.reload_time = 2.15
	w.ads_fov = 50.0
	w.optic_height = 0.114
	w.ads_z = 0.30
	w.recoil_pitch = 0.022
	w.recoil_yaw = 0.010
	w.hip_spread = 0.025
	w.ads_spread = 0.0040
	w.suppression_power = 0.35
	w.loudness = 78.0
	w.tracer_every = 2
	w.muzzle_offset = Vector3(0.0, 0.055, -0.591)
	w.eject_offset = Vector3(0.028, 0.044, -0.078)
	w.right_wrist = Vector3(0.004, -0.048, 0.006)
	w.left_wrist = Vector3(-0.012, 0.036, -0.285)
	w.has_holo_dot = false
	w.is_pistol = false
	return w


static func _make_glock17() -> WeaponData:
	var w: WeaponData = WeaponData.new()
	w.id = &"glock17"
	w.display_name = "GLOCK 17"
	w.glb_path = "weapons/pistol_9mm.glb"
	w.sound_key = &"shot_pistol"
	w.damage = 28.0
	w.muzzle_velocity = 170.0
	w.gravity_scale = 0.85
	w.penetration = 0.55
	w.fire_interval = 0.140
	w.allow_auto = false
	w.mag_size = 17
	w.reserve_ammo = 85
	w.reload_time = 1.32
	w.ads_fov = 58.0
	w.optic_height = 0.055
	w.ads_z = 0.29
	w.recoil_pitch = 0.018
	w.recoil_yaw = 0.008
	w.hip_spread = 0.023
	w.ads_spread = 0.0060
	w.suppression_power = 0.14
	w.loudness = 46.0
	w.tracer_every = 4
	w.muzzle_offset = Vector3(0.0, 0.036, -0.145)
	w.eject_offset = Vector3(0.020, 0.042, -0.046)
	w.right_wrist = Vector3(0.004, -0.048, 0.008)
	w.has_holo_dot = false
	w.is_pistol = true
	return w


static func _make_deagle() -> WeaponData:
	var w: WeaponData = WeaponData.new()
	w.id = &"deagle"
	w.display_name = "DEAGLE .45"
	w.glb_path = "weapons/pistol_heavy.glb"
	w.sound_key = &"shot_ak"
	w.damage = 58.0
	w.muzzle_velocity = 195.0
	w.gravity_scale = 0.78
	w.penetration = 0.95
	w.fire_interval = 0.220
	w.allow_auto = false
	w.mag_size = 8
	w.reserve_ammo = 48
	w.reload_time = 1.55
	w.ads_fov = 56.0
	w.optic_height = 0.085
	w.ads_z = 0.31
	w.recoil_pitch = 0.034
	w.recoil_yaw = 0.014
	w.hip_spread = 0.026
	w.ads_spread = 0.0052
	w.suppression_power = 0.28
	w.loudness = 72.0
	w.tracer_every = 2
	w.muzzle_offset = Vector3(0.0, 0.048, -0.219)
	w.eject_offset = Vector3(0.022, 0.060, -0.070)
	w.right_wrist = Vector3(0.004, -0.050, 0.008)
	w.has_holo_dot = false
	w.is_pistol = true
	return w
