class_name KnightBody
extends RefCounted

## Pure simulation state for a mounted knight on the 2D logical arena plane.

var id: int = 0
var team: String = "red" # "red" | "blue"
var label: String = "红1"
var slot_index: int = 1 # 1 or 2 within team
var is_player: bool = false
var hero_id: String = "hook"

var in_play: bool = true
var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2.RIGHT
var aim: Vector2 = Vector2.RIGHT
var has_aim: bool = false

var radius: float = PinballConstants.BALL_RADIUS
var mass: float = 1.0
var speed_cap: float = PinballConstants.SPEED_CAP
var floor_speed: float = PinballConstants.FLOOR_SPEED
var allow_over_cap: bool = false
var friction_mul: float = 1.0
var suppress_combat: bool = false

var hp: float = PinballConstants.MAX_HP
var max_hp: float = PinballConstants.MAX_HP
var shield_hp: float = 0.0
var shield_remain: float = 0.0

var invincible_remain: float = 0.0
var active_ram_remain: float = 0.0
var fine_tune_remain: float = 0.0
var wall_rebound_ready: bool = false
var spear_cd_remain: float = 0.0
var stun_remain: float = 0.0
var pin_remain: float = 0.0
var pin_pos: Vector2 = Vector2.ZERO
var hook_yank_remain: float = 0.0

# Potion & bounty temporary buffs
var potion_damage_remain: float = 0.0
var potion_speed_remain: float = 0.0
var bounty_speed_remain: float = 0.0

# Ult energy
var ult_energy: float = 0.0
var ult_combat_credit: float = 0.0

# Warhorse gait state
var horse_drive_remain: float = 0.0
var gallop_charge: float = 0.0
var reining_intensity: float = 0.0
var haunch_spring: float = 0.0
var turn_lean: float = 0.0
var turn_commit_sign: int = 0

# Match lifecycle & stats
var spawn_pos: Vector2 = Vector2.ZERO
var spawn_facing: Vector2 = Vector2.RIGHT
var respawn_remain: float = 0.0
var kill_streak: int = 0
var kills: int = 0
var deaths: int = 0
var assists: int = 0
var damage_dealt: float = 0.0
var last_attacker_id: int = -1
var recent_damage_by: Dictionary = {} # attacker_id -> match_elapsed_sec

# Visual feedback pulse timers (consumed by 3D view)
var hit_flash_remain: float = 0.0
var joust_win_flash: float = 0.0
var active_skill_state: String = "" # "", "brake", "dash", "windup", "stab", "ult_back", "ult_charge", "yanked"
var active_skill_progress: float = 0.0


static func create(
	p_id: int,
	p_team: String,
	p_slot_index: int,
	p_is_player: bool,
	p_spawn_pos: Vector2,
	p_spawn_facing: Vector2,
	p_hero_id: String = "hook"
) -> KnightBody:
	var body := KnightBody.new()
	body.id = p_id
	body.team = p_team
	body.slot_index = p_slot_index
	body.is_player = p_is_player
	body.hero_id = p_hero_id
	body.label = ("%s%d" % ["红" if p_team == "red" else "蓝", p_slot_index])
	body.spawn_pos = p_spawn_pos
	body.spawn_facing = p_spawn_facing.normalized() if p_spawn_facing.length_squared() > PinballConstants.EPS else Vector2.RIGHT
	body.reset_for_match()
	return body


func reset_for_match() -> void:
	in_play = true
	pos = spawn_pos
	facing = spawn_facing
	aim = spawn_facing
	has_aim = false
	vel = Vector2.ZERO
	hp = max_hp
	shield_hp = 0.0
	shield_remain = 0.0
	invincible_remain = 0.0
	active_ram_remain = 0.0
	fine_tune_remain = 0.0
	wall_rebound_ready = false
	spear_cd_remain = 0.0
	stun_remain = 0.0
	pin_remain = 0.0
	pin_pos = pos
	hook_yank_remain = 0.0
	potion_damage_remain = 0.0
	potion_speed_remain = 0.0
	bounty_speed_remain = 0.0
	allow_over_cap = false
	friction_mul = 1.0
	suppress_combat = false
	ult_energy = 0.0
	ult_combat_credit = 0.0
	reset_gait()
	respawn_remain = 0.0
	kill_streak = 0
	kills = 0
	deaths = 0
	assists = 0
	damage_dealt = 0.0
	last_attacker_id = -1
	recent_damage_by.clear()
	hit_flash_remain = 0.0
	joust_win_flash = 0.0
	active_skill_state = ""
	active_skill_progress = 0.0


func respawn_now() -> void:
	in_play = true
	pos = spawn_pos
	facing = spawn_facing
	aim = spawn_facing
	has_aim = false
	vel = spawn_facing * floor_speed
	hp = max_hp
	shield_hp = 0.0
	shield_remain = 0.0
	invincible_remain = PinballConstants.SPAWN_INVINCIBLE_SEC
	active_ram_remain = 0.0
	fine_tune_remain = 0.0
	wall_rebound_ready = false
	spear_cd_remain = 0.0
	stun_remain = 0.0
	pin_remain = 0.0
	hook_yank_remain = 0.0
	potion_damage_remain = 0.0
	potion_speed_remain = 0.0
	bounty_speed_remain = 0.0
	allow_over_cap = false
	friction_mul = 1.0
	suppress_combat = false
	respawn_remain = 0.0
	last_attacker_id = -1
	recent_damage_by.clear()
	reset_gait()
	active_skill_state = ""
	active_skill_progress = 0.0


func reset_gait() -> void:
	horse_drive_remain = 0.0
	gallop_charge = 0.0
	reining_intensity = 0.0
	haunch_spring = 0.0
	turn_lean = 0.0
	turn_commit_sign = 0


func speed() -> float:
	return vel.length()


func effective_speed_cap() -> float:
	var cap := speed_cap
	if potion_speed_remain > 0.0 or bounty_speed_remain > 0.0:
		cap = maxf(cap, PinballConstants.POTION_SPEED_CAP)
	return cap


func outgoing_damage_mul() -> float:
	return PinballConstants.POTION_DAMAGE_MUL if potion_damage_remain > 0.0 else 1.0


func skills_blocked() -> bool:
	return stun_remain > 0.0 or pin_remain > 0.0 or hook_yank_remain > 0.0


func open_active_ram(duration: float = PinballConstants.ACTIVE_RAM_WINDOW) -> void:
	active_ram_remain = maxf(active_ram_remain, duration)


func open_fine_tune(duration: float = PinballConstants.FINE_TUNE_WINDOW) -> void:
	fine_tune_remain = maxf(fine_tune_remain, duration)


## Applies incoming damage against shield first, then HP.
## Returns {"hp_lost": float, "shield_absorbed": float}.
func apply_hp_loss(incoming: float) -> Dictionary:
	if not in_play or invincible_remain > 0.0 or incoming <= 0.0:
		return {"hp_lost": 0.0, "shield_absorbed": 0.0}
	var remain := incoming
	var absorbed := 0.0
	if shield_hp > 0.0 and shield_remain > 0.0:
		absorbed = minf(shield_hp, remain)
		shield_hp -= absorbed
		remain -= absorbed
		if shield_hp <= PinballConstants.EPS:
			shield_hp = 0.0
			shield_remain = 0.0
	var before := hp
	hp = maxf(0.0, hp - remain)
	var hp_lost := before - hp
	if hp_lost > 0.0 or absorbed > 0.0:
		hit_flash_remain = 0.16
	return {"hp_lost": hp_lost, "shield_absorbed": absorbed}


func tick_timers(dt: float) -> void:
	var step := maxf(0.0, dt)
	if active_ram_remain > 0.0:
		active_ram_remain = maxf(0.0, active_ram_remain - step)
	if fine_tune_remain > 0.0:
		fine_tune_remain = maxf(0.0, fine_tune_remain - step)
		if fine_tune_remain <= 0.0:
			wall_rebound_ready = false
	if spear_cd_remain > 0.0:
		spear_cd_remain = maxf(0.0, spear_cd_remain - step)
	if invincible_remain > 0.0:
		invincible_remain = maxf(0.0, invincible_remain - step)
	if stun_remain > 0.0:
		stun_remain = maxf(0.0, stun_remain - step)
	if pin_remain > 0.0:
		pin_remain = maxf(0.0, pin_remain - step)
		if pos.distance_to(pin_pos) >= 1.0:
			pin_remain = 0.0
	if hook_yank_remain > 0.0:
		hook_yank_remain = maxf(0.0, hook_yank_remain - step)
	if shield_remain > 0.0:
		shield_remain = maxf(0.0, shield_remain - step)
		if shield_remain <= 0.0:
			shield_hp = 0.0
	if potion_damage_remain > 0.0:
		potion_damage_remain = maxf(0.0, potion_damage_remain - step)
	if potion_speed_remain > 0.0:
		potion_speed_remain = maxf(0.0, potion_speed_remain - step)
	if bounty_speed_remain > 0.0:
		bounty_speed_remain = maxf(0.0, bounty_speed_remain - step)
	if hit_flash_remain > 0.0:
		hit_flash_remain = maxf(0.0, hit_flash_remain - step)
	if joust_win_flash > 0.0:
		joust_win_flash = maxf(0.0, joust_win_flash - step)
