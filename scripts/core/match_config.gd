class_name MatchConfig
extends RefCounted

## Holds match settings for Sector Valley (180 x 180 m), player loadout
## (role, primary, sidearm, gear pack, selected spawn node) and persisted
## user/graphics settings including Potato Mode for weak Android GPUs.

enum GameMode {
	CONQUEST,
	SKIRMISH,
	DEFENSE,
}

enum TimeOfDay {
	OVERCAST,
	GOLDEN,
	DUSK,
}

enum Difficulty {
	RECRUIT,
	TACTICAL,
	VETERAN,
}

enum RoleId {
	ASSAULT,
	SNIPER,
	SUPPORT,
	MEDIC,
}

enum GearPack {
	BALANCED,
	FRAG_HEAVY,
	SMOKE_COVER,
}

enum Quality {
	POTATO,
	LOW,
	BALANCED,
	HIGH,
}

const SETTINGS_PATH: String = "user://tactical_vs_settings.cfg"

var game_mode: GameMode = GameMode.CONQUEST
var enemy_count: int = 32
var ally_count: int = 31
var time_of_day: TimeOfDay = TimeOfDay.GOLDEN
var difficulty: Difficulty = Difficulty.TACTICAL
var role_id: RoleId = RoleId.ASSAULT
var primary_weapon_id: StringName = &"m4a1"
var sidearm_weapon_id: StringName = &"glock17"
var gear_pack: GearPack = GearPack.BALANCED
var selected_spawn_id: String = "blue_hq"

# Persisted user settings
var sensitivity: float = 0.0046
var invert_y: bool = false
var muted: bool = false
var base_fov: float = 74.0
var hud_scale: float = 1.0
var quality: Quality = Quality.BALANCED


func load_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	sensitivity = clampf(float(cfg.get_value("input", "sensitivity", sensitivity)), 0.0018, 0.012)
	invert_y = bool(cfg.get_value("input", "invert_y", invert_y))
	hud_scale = clampf(float(cfg.get_value("input", "hud_scale", hud_scale)), 0.80, 1.25)
	muted = bool(cfg.get_value("audio", "muted", muted))
	base_fov = clampf(float(cfg.get_value("video", "fov", base_fov)), 64.0, 90.0)
	quality = clampi(int(cfg.get_value("video", "quality", quality)), 0, 3) as Quality


func save_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("input", "sensitivity", sensitivity)
	cfg.set_value("input", "invert_y", invert_y)
	cfg.set_value("input", "hud_scale", hud_scale)
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("video", "fov", base_fov)
	cfg.set_value("video", "quality", int(quality))
	cfg.save(SETTINGS_PATH)


func apply_role_defaults(new_role: RoleId) -> void:
	role_id = new_role
	match role_id:
		RoleId.ASSAULT:
			primary_weapon_id = &"m4a1"
			sidearm_weapon_id = &"glock17"
			gear_pack = GearPack.BALANCED
		RoleId.SNIPER:
			primary_weapon_id = &"m4a1"
			sidearm_weapon_id = &"glock17"
			gear_pack = GearPack.SMOKE_COVER
		RoleId.SUPPORT:
			primary_weapon_id = &"ak74m"
			sidearm_weapon_id = &"deagle"
			gear_pack = GearPack.FRAG_HEAVY
		RoleId.MEDIC:
			primary_weapon_id = &"m4a1"
			sidearm_weapon_id = &"glock17"
			gear_pack = GearPack.SMOKE_COVER


func role_stats() -> Dictionary:
	var base: Dictionary
	match role_id:
		RoleId.SNIPER:
			base = {
				"name": "SNIPER",
				"short": "SNP",
				"desc": "Tighter ADS zoom (-14 FOV) & lower sway",
				"frags": 1,
				"smokes": 2,
				"bandages": 3,
				"heal_mult": 1.0,
				"reserve_mult": 1.0,
				"ads_fov_delta": -14.0,
			}
		RoleId.SUPPORT:
			base = {
				"name": "SUPPORT",
				"short": "SUP",
				"desc": "+60% reserve ammo & extra frag grenades",
				"frags": 3,
				"smokes": 2,
				"bandages": 3,
				"heal_mult": 1.0,
				"reserve_mult": 1.6,
				"ads_fov_delta": 0.0,
			}
		RoleId.MEDIC:
			base = {
				"name": "MEDIC",
				"short": "MED",
				"desc": "6 bandages & 1.9x faster field healing",
				"frags": 2,
				"smokes": 4,
				"bandages": 6,
				"heal_mult": 1.9,
				"reserve_mult": 1.0,
				"ads_fov_delta": 0.0,
			}
		_:
			base = {
				"name": "ASSAULT",
				"short": "ASR",
				"desc": "Balanced combat kit with steady recoil",
				"frags": 3,
				"smokes": 2,
				"bandages": 3,
				"heal_mult": 1.0,
				"reserve_mult": 1.15,
				"ads_fov_delta": -2.0,
			}
	match gear_pack:
		GearPack.FRAG_HEAVY:
			base["frags"] = int(base["frags"]) + 2
			base["smokes"] = maxi(1, int(base["smokes"]) - 1)
		GearPack.SMOKE_COVER:
			base["smokes"] = int(base["smokes"]) + 2
			base["frags"] = maxi(1, int(base["frags"]) - 1)
	return base


func gear_pack_name() -> String:
	match gear_pack:
		GearPack.FRAG_HEAVY:
			return "FRAG HEAVY"
		GearPack.SMOKE_COVER:
			return "SMOKE COVER"
	return "BALANCED"


func mode_name() -> String:
	match game_mode:
		GameMode.SKIRMISH:
			return "SKIRMISH"
		GameMode.DEFENSE:
			return "DEFENSE"
	return "CONQUEST"


func time_name() -> String:
	match time_of_day:
		TimeOfDay.OVERCAST:
			return "OVERCAST"
		TimeOfDay.DUSK:
			return "DUSK"
	return "GOLDEN"


func difficulty_name() -> String:
	match difficulty:
		Difficulty.RECRUIT:
			return "RECRUIT"
		Difficulty.VETERAN:
			return "VETERAN"
	return "TACTICAL"


func quality_name() -> String:
	match quality:
		Quality.POTATO:
			return "POTATO"
		Quality.LOW:
			return "LOW"
		Quality.HIGH:
			return "HIGH"
	return "BALANCED"


func render_scale() -> float:
	match quality:
		Quality.POTATO:
			return 0.58
		Quality.LOW:
			return 0.78
		Quality.BALANCED:
			return 0.90
	return 1.0


func shadows_enabled() -> bool:
	return quality == Quality.BALANCED or quality == Quality.HIGH


func post_fx_enabled() -> bool:
	return quality != Quality.POTATO


func particle_scale() -> float:
	match quality:
		Quality.POTATO:
			return 0.45
		Quality.LOW:
			return 0.70
	return 1.0


func prop_distance_scale() -> float:
	match quality:
		Quality.POTATO:
			return 0.52
		Quality.LOW:
			return 0.74
	return 1.0


func hero_bot_budget() -> int:
	match quality:
		Quality.POTATO:
			return 4
		Quality.LOW:
			return 8
		Quality.HIGH:
			return 18
	return 14


func difficulty_damage_scale() -> float:
	match difficulty:
		Difficulty.RECRUIT:
			return 0.65
		Difficulty.VETERAN:
			return 1.32
	return 1.0


func difficulty_spread_scale() -> float:
	match difficulty:
		Difficulty.RECRUIT:
			return 1.45
		Difficulty.VETERAN:
			return 0.74
	return 1.0
