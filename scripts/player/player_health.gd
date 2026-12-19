class_name PlayerHealth
extends Node

## Realistic Squad/Arma health model: HP, bleeding trauma after heavy hits,
## bandage healing timer, and incoming suppression buildup/recovery.

const MAX_HP: float = 100.0
const START_BANDAGES: int = 3
const HEAL_DURATION_SEC: float = 2.6
const HEAL_AMOUNT: float = 48.0
const BLEED_RATE_PER_SEC: float = 2.2
const SUPPRESSION_DECAY_PER_SEC: float = 0.28

var hp: float = MAX_HP
var bandages: int = START_BANDAGES
var is_bleeding: bool = false
var is_healing: bool = false
var is_dead: bool = false
var suppression: float = 0.0

var _start_bandages: int = START_BANDAGES
var _heal_mult: float = 1.0
var _heal_timer: float = 0.0
var _owner_actor: Node3D


func configure_role(bandage_count: int, heal_speed_mult: float) -> void:
	_start_bandages = maxi(1, bandage_count)
	_heal_mult = maxf(0.5, heal_speed_mult)


func setup(owner_actor: Node3D) -> void:
	_owner_actor = owner_actor
	reset_state()


func reset_state() -> void:
	hp = MAX_HP
	bandages = _start_bandages
	is_bleeding = false
	is_healing = false
	is_dead = false
	suppression = 0.0
	_heal_timer = 0.0
	_emit_health()
	EventBus.suppression_changed.emit(_owner_actor, 0.0)


func tick(delta: float) -> void:
	if is_dead:
		return
	var changed: bool = false
	if suppression > 0.0:
		suppression = maxf(0.0, suppression - SUPPRESSION_DECAY_PER_SEC * delta)
		EventBus.suppression_changed.emit(_owner_actor, suppression)
	if is_healing:
		_heal_timer -= delta
		if _heal_timer <= 0.0:
			is_healing = false
			is_bleeding = false
			hp = minf(MAX_HP, hp + HEAL_AMOUNT)
			changed = true
	elif is_bleeding:
		hp = maxf(1.0, hp - BLEED_RATE_PER_SEC * delta)
		changed = true
	if changed:
		_emit_health()


func apply_damage(amount: float, source_origin: Vector3, killer: Node3D) -> void:
	if is_dead:
		return
	hp = maxf(0.0, hp - amount)
	if amount >= 18.0:
		is_bleeding = true
	add_suppression(clampf(amount * 0.015, 0.12, 0.45))
	EventBus.player_damaged_from.emit(source_origin, amount)
	EventBus.actor_damaged.emit(_owner_actor, amount, killer)
	_emit_health()
	if hp <= 0.0:
		is_dead = true
		EventBus.actor_died.emit(_owner_actor, killer)


func add_suppression(amount: float) -> void:
	if is_dead:
		return
	suppression = clampf(suppression + amount, 0.0, 1.0)
	EventBus.suppression_changed.emit(_owner_actor, suppression)


func start_heal() -> bool:
	if is_dead or is_healing or bandages <= 0:
		return false
	if hp >= MAX_HP - 1.0 and not is_bleeding:
		return false
	bandages -= 1
	is_healing = true
	_heal_timer = HEAL_DURATION_SEC / _heal_mult
	_emit_health()
	EventBus.hud_message_requested.emit("Перевязка...", _heal_timer)
	return true


func cancel_heal() -> void:
	if not is_healing:
		return
	is_healing = false
	bandages += 1
	_emit_health()


func _emit_health() -> void:
	EventBus.player_health_changed.emit(hp, MAX_HP, bandages, is_bleeding, is_healing)
