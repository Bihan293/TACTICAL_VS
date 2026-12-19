extends Node

## Typed, decoupled gameplay event hub.
##
## Use signals for cross-system notifications (weapon fired, actor damaged,
## suppression changed). Use direct calls inside one system. Never reach into
## another system's scene tree for one-shot gameplay events.

signal weapon_fired(shooter: Node3D, muzzle_position: Vector3, direction: Vector3)
signal bullet_impact(position: Vector3, normal: Vector3, surface: StringName)
signal actor_damaged(actor: Node3D, amount: float, source: Node3D)
signal actor_died(actor: Node3D, killer: Node3D)
signal suppression_changed(actor: Node3D, amount: float)
signal noise_emitted(position: Vector3, loudness: float, source: Node3D)
signal camera_shake_requested(strength: float, duration: float)
signal artillery_strike_requested(center: Vector3, radius: float)
signal game_state_changed(previous_state: int, current_state: int)
signal hud_message_requested(text: String, duration: float)
signal hit_confirmed(is_kill: bool, is_headshot: bool)
signal player_damaged_from(world_origin: Vector3, amount: float)
signal weapon_state_changed(
	weapon_name: String, ammo: int, reserve: int, fire_mode: String, is_reloading: bool
)
signal player_health_changed(
	hp: float, max_hp: float, bandages: int, is_bleeding: bool, is_healing: bool
)
signal grenade_count_changed(frag_count: int, smoke_count: int)
signal objective_updated(
	alive_enemies: int, total_enemies: int, phase_text: String, arty_ready: bool
)
signal projectile_passed_near(target: Node3D, intensity: float, world_pos: Vector3)
signal match_ended(victory: bool, kills: int, headshots: int, elapsed_sec: float)
signal footstep_emitted(position: Vector3, surface: StringName, is_player: bool, intensity: float)
signal explosion_occurred(position: Vector3, radius: float)
signal reload_stage_sound(stage: StringName)
signal dry_fire_triggered
signal sector_status_updated(summary_text: String, captured: int, total: int)
signal radio_callout_emitted(text: String)
signal deploy_map_requested
signal loadout_requested
signal scoreboard_toggled
signal tickets_updated(blue_tickets: int, red_tickets: int)
signal sector_ownership_changed(sector_id: String, owner: int, contested: bool, progress: float)
signal kill_feed_emitted(
	killer_name: String,
	victim_name: String,
	weapon_tag: String,
	is_headshot: bool,
	killer_is_blue: bool
)
signal player_sector_updated(
	in_sector: bool, sector_id: String, label: String, progress: float, owner: int, contested: bool
)
