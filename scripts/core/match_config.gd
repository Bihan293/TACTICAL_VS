class_name MatchConfig
extends RefCounted

## Holds match selection (map, mode, bot counts, time of day, difficulty),
## player loadout (role, primary, sidearm, deploy index) and user settings
## persisted to user://tactical_vs_settings.cfg.

enum MapId {
	CHECKPOINT,
	OUTSKIRTS,
	COMPOUND,
}

enum GameMode {
	SKIRMISH,
	ASSAULT,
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
	RIFLEMAN,
	BREACHER,
	MEDIC,
	RECON,
}

enum Quality {
	LOW,
	BALANCED,
	HIGH,
}

const SETTINGS_PATH: String = "user://tactical_vs_settings.cfg"

var map_id: MapId = MapId.CHECKPOINT
var game_mode: GameMode = GameMode.ASSAULT
var enemy_count: int = 8
var ally_count: int = 3
var time_of_day: TimeOfDay = TimeOfDay.GOLDEN
var difficulty: Difficulty = Difficulty.TACTICAL
var role_id: RoleId = RoleId.RIFLEMAN
var primary_weapon_id: StringName = &"m4a1"
var sidearm_weapon_id: StringName = &"glock17"
var deploy_index: int = 0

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
	quality = clampi(int(cfg.get_value("video", "quality", quality)), 0, 2) as Quality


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
		RoleId.RIFLEMAN:
			primary_weapon_id = &"m4a1"
			sidearm_weapon_id = &"glock17"
		RoleId.BREACHER:
			primary_weapon_id = &"ak74m"
			sidearm_weapon_id = &"deagle"
		RoleId.MEDIC:
			primary_weapon_id = &"m4a1"
			sidearm_weapon_id = &"glock17"
		RoleId.RECON:
			primary_weapon_id = &"m4a1"
			sidearm_weapon_id = &"glock17"


func role_stats() -> Dictionary:
	match role_id:
		RoleId.BREACHER:
			return {"name": "BREACHER", "frags": 4, "smokes": 3, "bandages": 2, "heal_mult": 1.0}
		RoleId.MEDIC:
			return {"name": "MEDIC", "frags": 2, "smokes": 4, "bandages": 6, "heal_mult": 1.8}
		RoleId.RECON:
			return {"name": "RECON", "frags": 2, "smokes": 3, "bandages": 3, "heal_mult": 1.0}
	return {"name": "RIFLEMAN", "frags": 3, "smokes": 2, "bandages": 3, "heal_mult": 1.0}


func map_name() -> String:
	match map_id:
		MapId.OUTSKIRTS:
			return "OUTSKIRTS"
		MapId.COMPOUND:
			return "COMPOUND"
	return "CHECKPOINT"


func mode_name() -> String:
	match game_mode:
		GameMode.SKIRMISH:
			return "SKIRMISH"
		GameMode.DEFENSE:
			return "DEFENSE"
	return "ASSAULT"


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


func difficulty_damage_scale() -> float:
	match difficulty:
		Difficulty.RECRUIT:
			return 0.65
		Difficulty.VETERAN:
			return 1.35
	return 1.0


func difficulty_spread_scale() -> float:
	match difficulty:
		Difficulty.RECRUIT:
			return 1.45
		Difficulty.VETERAN:
			return 0.72
	return 1.0
