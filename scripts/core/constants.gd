class_name PinballConstants
extends RefCounted

## Core simulation constants ported faithfully from idea9_pinball (v0.0.163).
## Logical arena coordinates live on the XZ ground plane: (logic_x, 0.0, logic_y).

const EPS: float = 1e-6

# Landscape arena aspect locked to 956:440 with height 20.0 logical meters.
const LOGICAL_ASPECT_W: float = 956.0
const LOGICAL_ASPECT_H: float = 440.0
const MAP_HEIGHT: float = 20.0
const MAP_WIDTH: float = MAP_HEIGHT * LOGICAL_ASPECT_W / LOGICAL_ASPECT_H # ~43.454545
const ARENA_CORNER_RADIUS: float = 1.5

# Knight physics body
const BALL_RADIUS: float = 1.0
const SPEED_CAP: float = 8.0
const CRAWL_SPEED: float = 0.4
const FRICTION: float = 1.4978661367769954 # ln(8.0 / 0.4) / 2.0
const REST_SPEED: float = 0.05
const FLOOR_SPEED: float = 2.5
const WALL_RESTITUTION: float = 1.0

# Steering & windows
const WEAK_STEER_DEG_PER_SEC: float = 45.0
const STRONG_STEER_DEG_PER_SEC: float = 120.0
const WEAK_STEER_RAD_PER_SEC: float = deg_to_rad(WEAK_STEER_DEG_PER_SEC)
const STRONG_STEER_RAD_PER_SEC: float = deg_to_rad(STRONG_STEER_DEG_PER_SEC)
const FINE_TUNE_WINDOW: float = 0.30
const ACTIVE_RAM_WINDOW: float = 0.25
const WALL_REBOUND_BOOST: float = 1.35
const SKILL_INPUT_BUFFER_SEC: float = 0.14

# Combat & jousting damage
const MAX_HP: float = 300.0
const SPEAR_BLADE_START: float = 1.42
const SPEAR_TIP_DIST: float = 2.24
const SPEAR_TIP_RADIUS: float = 0.20
const SPEAR_TIP_CD: float = 1.50
const SPEAR_REACH_MIN_SPEED: float = 4.50

const COLLISION_DAMAGE_SCALE: float = 2.4
const COLLISION_DAMAGE_CAP: float = 22.0
const ACTIVE_RAM_DAMAGE_MUL: float = 1.35
const ACTIVE_RAM_DAMAGE_CAP: float = 34.0
const JOUST_SELF_SPEED_WEIGHT: float = 1.6
const JOUST_FOE_SPEED_WEIGHT: float = 0.4
const JOUST_WIN_MARGIN: float = 2.0
const JOUST_RAM_POWER_BONUS: float = 3.5
const JOUST_LOSER_DAMAGE_MUL: float = 0.5
const KNOCKBACK_SCALE: float = 2.0
const KNOCKBACK_SPEED_SPAN: float = 8.0
const KNOCKBACK_FEEL_CAP: float = 2.5

# Ultimate energy
const ULT_ENERGY_MAX: float = 100.0
const ULT_ENERGY_PASSIVE_PER_SEC: float = 2.0
const ULT_ENERGY_BONUS_PER_DAMAGE: float = 0.1
const ULT_ENERGY_BONUS_CAP_PER_SEC: float = 2.0
const ULT_ENERGY_TOTAL_CAP_PER_SEC: float = 4.0

# Modes
const MODE_EIGHT_KILL: String = "eight_kill"
const MODE_CONTROL_POINT: String = "control_point"

# Match phases
const PHASE_COUNTDOWN: String = "countdown"
const PHASE_PLAYING: String = "playing"
const PHASE_OVERTIME: String = "overtime"
const PHASE_RESULT: String = "result"

# Match timers
const MATCH_COUNTDOWN_SEC: float = 5.0
const MATCH_PLAY_SEC: float = 240.0
const MATCH_OVERTIME_SEC: float = 30.0
const OPENING_CHARGE_SEC: float = 1.0
const OPENING_CHARGE_SPEED: float = 7.5
const OPENING_CHARGE_RAMP_SEC: float = 0.20
const OPENING_CHARGE_START_SPEED: float = 2.5
const OPENING_CHARGE_STEER_RAD_PER_SEC: float = deg_to_rad(6.0)
const RESPAWN_SEC_EIGHT_KILL: float = 5.0
const RESPAWN_SEC_CONTROL: float = 8.0
const SPAWN_INVINCIBLE_SEC: float = 2.0
const ASSIST_WINDOW_SEC: float = 3.0

# Spawns & Stall fences
const STALL_DEPTH: float = 2.4
const STALL_Y_PAD: float = ARENA_CORNER_RADIUS
const SPAWN_X_INSET: float = 1.2
const SPAWN_Y_TOP: float = MAP_HEIGHT * 0.25
const SPAWN_Y_BOT: float = MAP_HEIGHT * 0.75

# Control Point (Tug-of-War Altar) mode
const CONTROL_CENTER: Vector2 = Vector2(MAP_WIDTH * 0.5, MAP_HEIGHT * 0.5)
const CONTROL_POINT_RADIUS: float = 3.6
const CONTROL_AFTERGLOW_SEC: float = 2.0
const ALTAR_RAIL_HALF_SPAN: float = 14.2
const ALTAR_MIN_X: float = MAP_WIDTH * 0.5 - ALTAR_RAIL_HALF_SPAN
const ALTAR_MAX_X: float = MAP_WIDTH * 0.5 + ALTAR_RAIL_HALF_SPAN
const ALTAR_BELL_RADIUS: float = 0.56
const ALTAR_PUSH_SPEED_SOLO: float = 0.72
const ALTAR_PUSH_SPEED_DUO: float = 1.08
const ALTAR_BELL_RAM_MIN_SPEED: float = 5.8
const ALTAR_BELL_RAM_SHIFT: float = 1.14
const ALTAR_BELL_RAM_ICD: float = 1.6
const MATCH_SCORE_LIMIT: float = 100.0

# Control Point diagonal low pillars (2x1 capsule)
const PILLAR_WIDTH: float = 2.0
const PILLAR_HEIGHT: float = 1.0
const LEFT_PILLAR: Vector2 = Vector2(MAP_WIDTH * 0.22, MAP_HEIGHT * 0.80)
const RIGHT_PILLAR: Vector2 = Vector2(MAP_WIDTH * 0.78, MAP_HEIGHT * 0.20)

# Eight-Kill mode
const EIGHT_KILL_LIMIT: int = 8
const EIGHT_KILL_MATCH_POINT: int = 7
const EIGHT_KILL_POST_RADIUS: float = 0.75
const LEFT_JOUST_POST: Vector2 = Vector2(MAP_WIDTH * 0.34, MAP_HEIGHT * 0.28)
const RIGHT_JOUST_POST: Vector2 = Vector2(MAP_WIDTH * 0.66, MAP_HEIGHT * 0.72)
const BOUNTY_STREAK_MIN: int = 2
const BOUNTY_SHUTDOWN_ULT: float = 40.0
const BOUNTY_SHUTDOWN_SPEED_SEC: float = 2.5

# Chalice / Potion pickups (Eight-Kill)
const POTION_FIRST_SEC: float = 10.0
const POTION_INTERVAL_SEC: float = 24.0
const POTION_WARN_SEC: float = 4.0
const POTION_RADIUS: float = 0.45
const POTION_DAMAGE_SEC: float = 8.0
const POTION_DAMAGE_MUL: float = 1.5
const POTION_SPEED_SEC: float = 8.0
const POTION_SPEED_CAP: float = 10.0
const POTION_HEAL: float = 80.0
const POTION_SHIELD: float = 80.0
const POTION_SHIELD_SEC: float = 10.0

# Hook Hero (钩刺) Skill Constants
const HOOK_PULL_CD: float = 8.0
const HOOK_PULL_MISS_CD: float = 4.0
const HOOK_PULL_WINDUP: float = 0.22
const HOOK_PULL_FAN_DEG: float = 18.0
const HOOK_PULL_RANGE: float = 10.0
const HOOK_PULL_SPEED: float = 18.0
const HOOK_PULL_MAX_SEC: float = 0.56
const HOOK_PULL_FRONT_GAP: float = 0.16
const HOOK_PULL_DAMAGE: float = 16.0
const HOOK_PULL_FAR_RATIO: float = 0.70
const HOOK_PULL_FAR_DAMAGE: float = 26.0
const HOOK_PULL_ARRIVE_HOLD_SEC: float = 0.35
const HOOK_PULL_CASTER_BRACE_CAP: float = 4.5

const HOOK_STAB_CD: float = 6.0
const HOOK_STAB_WINDUP: float = 0.14
const HOOK_STAB_FAN_DEG: float = 74.0
const HOOK_STAB_RANGE: float = 3.4
const HOOK_STAB_FINISHER_BONUS_RANGE: float = 0.45
const HOOK_STAB_BODY_PAD: float = 0.72
const HOOK_STAB_INTERVAL: float = 0.12
const HOOK_STAB_DAMAGES: Array[float] = [14.0, 14.0, 22.0]
const HOOK_STAB_SELF_PUSH: float = 0.45
const HOOK_STAB_LUNGE_SPEED: float = 6.8
const HOOK_STAB_TRACK_MAX_DEG: float = 32.0
const HOOK_STAB_HIT_SLOW_MUL: float = 0.72
const HOOK_STAB_THIRD_STUN: float = 0.40

const HOOK_SHOVE_CD: float = 10.0
const HOOK_SHOVE_WINDUP: float = 0.35
const HOOK_SHOVE_DASH_DIST: float = 4.5
const HOOK_SHOVE_DASH_TIME: float = 0.35
const HOOK_SHOVE_HIT_PUSH: float = 12.0
const HOOK_SHOVE_DAMAGE: float = 22.0
const HOOK_SHOVE_KEEP_SPEED: float = 0.70

const HOOK_BRAKE_CD: float = 12.0
const HOOK_BRAKE_TIME: float = 0.66
const HOOK_BRAKE_MIN_HOLD: float = 0.20
const HOOK_BRAKE_FRICTION_MUL: float = 10.0
const HOOK_BRAKE_MIN_POP_SPEED: float = 11.5
const HOOK_BRAKE_POP_SPEED: float = 16.5

const HOOK_ULT_COST: float = 100.0
const HOOK_ULT_STEPS: int = 3
const HOOK_ULT_STEP_TIME: float = 0.87
const HOOK_ULT_STEP_DIST: float = 0.65
const HOOK_ULT_CHARGE_SPEED0: float = 9.5
const HOOK_ULT_CHARGE_ACCEL: float = 12.0
const HOOK_ULT_CHARGE_CAP: float = 16.0
const HOOK_ULT_TURN_DEG_PER_SEC: float = 125.0
const HOOK_ULT_DAMAGE: float = 56.0
const HOOK_ULT_REHIT_CD: float = 0.55
const HOOK_ULT_STALL_ABORT_SEC: float = 0.25

# Bot AI pacing
const BOT_INTERVAL_SEC: float = 1.25
const BOT_INTERVAL_JITTER_SEC: float = 0.55
const BOT_AIM_JITTER_RAD: float = 0.22


static func logic_to_world(logic_pos: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(logic_pos.x, height, logic_pos.y)


static func world_to_logic(world_pos: Vector3) -> Vector2:
	return Vector2(world_pos.x, world_pos.z)


## Converts a 2D logical direction (dx, dy) into Godot 3D Y-axis rotation (radians)
## assuming the 3D rig faces local +X.
static func logic_dir_to_yaw(dir: Vector2) -> float:
	if dir.length_squared() < EPS:
		return 0.0
	return atan2(-dir.y, dir.x)


static func facing_toward_control(pos: Vector2) -> Vector2:
	var delta := CONTROL_CENTER - pos
	if delta.length_squared() < EPS:
		return Vector2(1.0 if pos.x < CONTROL_CENTER.x else -1.0, 0.0)
	return delta.normalized()


static func red_spawns() -> Array[Dictionary]:
	var p1 := Vector2(SPAWN_X_INSET, SPAWN_Y_TOP)
	var p2 := Vector2(SPAWN_X_INSET, SPAWN_Y_BOT)
	return [
		{"pos": p1, "facing": facing_toward_control(p1)},
		{"pos": p2, "facing": facing_toward_control(p2)},
	]


static func blue_spawns() -> Array[Dictionary]:
	var p1 := Vector2(MAP_WIDTH - SPAWN_X_INSET, SPAWN_Y_TOP)
	var p2 := Vector2(MAP_WIDTH - SPAWN_X_INSET, SPAWN_Y_BOT)
	return [
		{"pos": p1, "facing": facing_toward_control(p1)},
		{"pos": p2, "facing": facing_toward_control(p2)},
	]


static func wrap_angle(rad: float) -> float:
	var a := rad
	while a > PI:
		a -= TAU
	while a < -PI:
		a += TAU
	return a
