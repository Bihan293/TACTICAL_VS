extends Node

## Stateless project-wide vocabulary: physics/render layers, collision masks,
## scene groups and shared timing constants.
##
## The bit values MUST stay in sync with Project Settings > Layer Names.
## Never hard-code a raw layer number in gameplay code — use these constants.

# --- Match states --------------------------------------------------------

enum MatchState {
	ACTIVE,
	VICTORY,
	DEFEAT,
	PAUSED,
}

enum AppFlow {
	MENU,
	SETUP,
	LOADING,
	DEPLOY,
	LOADOUT,
	PLAYING,
	ENDED,
}

enum SectorOwner {
	NEUTRAL,
	BLUE,
	RED,
}

# --- 3D physics layers (editor 1..10, code bit 0..9) ---------------------

const LAYER_WORLD_STATIC: int = 1 << 0
const LAYER_WORLD_DESTRUCTIBLE: int = 1 << 1
const LAYER_PLAYER: int = 1 << 2
const LAYER_ENEMY: int = 1 << 3
const LAYER_BULLET: int = 1 << 4
const LAYER_HITBOX: int = 1 << 5
const LAYER_COVER: int = 1 << 6
const LAYER_TRIGGER: int = 1 << 7
const LAYER_PICKUP: int = 1 << 8
const LAYER_VEHICLE: int = 1 << 9

# --- 3D render layers ----------------------------------------------------

const RENDER_WORLD: int = 1 << 0
const RENDER_CHARACTERS: int = 1 << 1
const RENDER_VIEWMODEL: int = 1 << 2
const RENDER_EFFECTS: int = 1 << 3
const RENDER_DECALS: int = 1 << 4

# --- Collision masks -----------------------------------------------------

const MASK_WORLD_BLOCKERS: int = LAYER_WORLD_STATIC | LAYER_WORLD_DESTRUCTIBLE
const MASK_PLAYER_BODY: int = MASK_WORLD_BLOCKERS | LAYER_ENEMY | LAYER_VEHICLE
const MASK_ENEMY_BODY: int = MASK_WORLD_BLOCKERS | LAYER_PLAYER | LAYER_ENEMY | LAYER_VEHICLE
const MASK_BULLET: int = MASK_WORLD_BLOCKERS | LAYER_HITBOX | LAYER_VEHICLE
const MASK_COVER_PROBE: int = MASK_WORLD_BLOCKERS
const MASK_AI_VISION: int = MASK_WORLD_BLOCKERS | LAYER_PLAYER | LAYER_ENEMY
const MASK_TRIGGER: int = LAYER_PLAYER | LAYER_ENEMY
const MASK_PICKUP: int = LAYER_PLAYER

# --- Scene groups --------------------------------------------------------

const GROUP_PLAYER: StringName = &"player"
const GROUP_ALLY: StringName = &"ally"
const GROUP_ENEMY: StringName = &"enemy"
const GROUP_COVER: StringName = &"cover"
const GROUP_POOLED: StringName = &"pooled"

# --- Surface names -------------------------------------------------------

const SURFACE_CONCRETE: StringName = &"concrete"
const SURFACE_ASPHALT: StringName = &"asphalt"
const SURFACE_METAL: StringName = &"metal"
const SURFACE_WOOD: StringName = &"wood"
const SURFACE_SAND: StringName = &"sand"
const SURFACE_FLESH: StringName = &"flesh"

# --- Shared budgets and timing ------------------------------------------

const TARGET_FPS: int = 60
const AI_TICK_HZ: float = 5.0
const AI_TICK_INTERVAL: float = 0.2
const WORLD_SIZE_M: float = 480.0
const WORLD_HALF_EXTENT_M: float = 240.0
const MAX_POOL_PROJECTILES: int = 112
const MAX_POOL_IMPACTS: int = 80
const MAX_POOL_DECALS: int = 72
const MAX_POOL_CASINGS: int = 40
const MAX_POOL_EXPLOSIONS: int = 12
const MAX_POOL_SMOKE: int = 72
const MAX_POOL_SPARKS: int = 80
const MAX_POOL_SHOCKWAVES: int = 10
