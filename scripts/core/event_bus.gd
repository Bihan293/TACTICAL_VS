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
