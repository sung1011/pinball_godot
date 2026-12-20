class_name KnightBody
extends RefCounted

## Pure simulation state for a mounted knight on the 2D logical arena plane.
## Supports all 10 heroes and 4 chassis archetypes (heavy, light, balanced, arcane).

var id: int = 0
var team: String = "red" # "red" | "blue"
var label: String = "红1"
var slot_index: int = 1 # 1 or 2 within team
var is_player: bool = false
var hero_id: String = "hook"
var archetype_id: String = "balanced"

var in_play: bool = true
var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2.RIGHT
var aim: Vector2 = Vector2.RIGHT
var has_aim: bool = false

# Chassis / Archetype stats
var radius: float = PinballConstants.BALL_RADIUS
var mass: float = 1.0
var speed_cap: float = PinballConstants.SPEED_CAP
var floor_speed: float = PinballConstants.FLOOR_SPEED
var turn_scale: float = 1.0
var low_speed_turn_scale: float = 1.0
var uturn_brake_scale: float = 1.0
var spear_cd: float = PinballConstants.SPEAR_TIP_CD
var spear_damage_cap: float = PinballConstants.COLLISION_DAMAGE_CAP
var active_ram_cap: float = PinballConstants.ACTIVE_RAM_DAMAGE_CAP
var knockback_taken_mul: float = 1.0
var joust_power_bonus: float = 0.0
var spear_range_mul: float = 1.0
var skill_ult_gain_mul: float = 1.0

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
var silence_remain: float = 0.0
var steer_lock_remain: float = 0.0
var phasing_remain: float = 0.0
var airborne_height: float = 0.0

# Hero combat buff & debuff states
var damage_taken_mul: float = 1.0
var damage_taken_mul_remain: float = 0.0
var slow_mul: float = 1.0
var slow_remain: float = 0.0

var refract_remain: float = 0.0
var refract_owner_id: int = -1
var mirror_ledger: float = 0.0
var thorn_remain: float = 0.0
var arc_graze_remain: float = 0.0
var arc_mark_remain: float = 0.0
var arc_mark_owner_id: int = -1
var quake_crush_remain: float = 0.0
var prism_stacks: int = 0
var prism_stack_remain: float = 0.0
var gale_speed_remain: float = 0.0
var gale_speed_cap: float = 9.2
var gale_turn_boost_remain: float = 0.0
var wall_slam_remain: float = 0.0
var wall_slam_owner_id: int = -1
var ring_glow_remain: float = 0.0
var chain_tether_target_id: int = -1
var chain_tether_remain: float = 0.0
var chain_tether_kind: String = "" # "heal" | "leech" | "tow"
var bomb_carrier_active: bool = false
var ring_tilt_boost_remain: float = 0.0
var rally_boost_remain: float = 0.0
var rally_boost_cap: float = 0.0
var royale_speed_bonus: float = 0.0
var royale_dmg_mul: float = 1.0
var royale_lifesteal: float = 0.0
var bounty_gold: int = 0
var bounty_stars: int = 2
var is_boss: bool = false
var boss_scale: float = 1.0
var mount_coat_color: Color = Color(0.0, 0.0, 0.0, 0.0) # alpha > 0 overrides 3D horse coat color!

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
var heal_flash_remain: float = 0.0
var joust_win_flash: float = 0.0
var active_skill_state: String = ""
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
	HeroCatalog.apply_archetype(body, p_hero_id)
	var hero_name: String = HeroCatalog.get_hero_info(body.hero_id)["name"]
	body.label = ("%s%d·%s" % [ModeCatalog.team_zh(p_team), p_slot_index, hero_name])
	body.spawn_pos = p_spawn_pos
	body.spawn_facing = p_spawn_facing.normalized() if p_spawn_facing.length_squared() > PinballConstants.EPS else Vector2.RIGHT
	body.reset_for_match()
	return body


func set_hero(p_hero_id: String) -> void:
	HeroCatalog.apply_archetype(self, p_hero_id)
	var hero_name: String = HeroCatalog.get_hero_info(hero_id)["name"]
	label = ("%s%d·%s" % [ModeCatalog.team_zh(team), slot_index, hero_name])
	reset_for_match()


func _clear_combat_statuses() -> void:
	shield_hp = 0.0
	shield_remain = 0.0
	active_ram_remain = 0.0
	fine_tune_remain = 0.0
	wall_rebound_ready = false
	spear_cd_remain = 0.0
	stun_remain = 0.0
	pin_remain = 0.0
	pin_pos = pos
	hook_yank_remain = 0.0
	silence_remain = 0.0
	steer_lock_remain = 0.0
	phasing_remain = 0.0
	airborne_height = 0.0
	damage_taken_mul = 1.0
	damage_taken_mul_remain = 0.0
	slow_mul = 1.0
	slow_remain = 0.0
	refract_remain = 0.0
	refract_owner_id = -1
	mirror_ledger = 0.0
	thorn_remain = 0.0
	arc_graze_remain = 0.0
	arc_mark_remain = 0.0
	arc_mark_owner_id = -1
	quake_crush_remain = 0.0
	prism_stacks = 0
	prism_stack_remain = 0.0
	gale_speed_remain = 0.0
	gale_speed_cap = 9.2
	gale_turn_boost_remain = 0.0
	wall_slam_remain = 0.0
	wall_slam_owner_id = -1
	ring_glow_remain = 0.0
	chain_tether_target_id = -1
	chain_tether_remain = 0.0
	chain_tether_kind = ""
	bomb_carrier_active = false
	ring_tilt_boost_remain = 0.0
	rally_boost_remain = 0.0
	rally_boost_cap = 0.0
	potion_damage_remain = 0.0
	potion_speed_remain = 0.0
	bounty_speed_remain = 0.0
	allow_over_cap = false
	friction_mul = 1.0
	suppress_combat = false
	active_skill_state = ""
	active_skill_progress = 0.0


func reset_for_match() -> void:
	in_play = true
	pos = spawn_pos
	facing = spawn_facing
	aim = spawn_facing
	has_aim = false
	vel = Vector2.ZERO
	royale_speed_bonus = 0.0
	royale_dmg_mul = 1.0
	royale_lifesteal = 0.0
	bounty_gold = 0
	bounty_stars = 2
	hp = max_hp
	invincible_remain = 0.0
	_clear_combat_statuses()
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
	heal_flash_remain = 0.0
	joust_win_flash = 0.0


func respawn_now() -> void:
	in_play = true
	pos = spawn_pos
	facing = spawn_facing
	aim = spawn_facing
	has_aim = false
	vel = spawn_facing * floor_speed
	hp = max_hp
	invincible_remain = PinballConstants.SPAWN_INVINCIBLE_SEC
	_clear_combat_statuses()
	respawn_remain = 0.0
	last_attacker_id = -1
	recent_damage_by.clear()
	reset_gait()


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
	var cap := speed_cap + royale_speed_bonus
	if bomb_carrier_active:
		cap *= 1.26
	if ring_tilt_boost_remain > 0.0:
		cap = maxf(cap, 9.6)
	if rally_boost_remain > 0.0:
		cap = maxf(cap, rally_boost_cap)
	if potion_speed_remain > 0.0 or bounty_speed_remain > 0.0:
		cap = maxf(cap, PinballConstants.POTION_SPEED_CAP)
	if gale_speed_remain > 0.0:
		cap = maxf(cap, gale_speed_cap)
	if slow_remain > 0.0:
		cap = maxf(floor_speed, cap * slow_mul)
	return cap


func outgoing_damage_mul() -> float:
	var base := PinballConstants.POTION_DAMAGE_MUL if potion_damage_remain > 0.0 else 1.0
	return base * royale_dmg_mul


func skills_blocked() -> bool:
	return stun_remain > 0.0 or pin_remain > 0.0 or hook_yank_remain > 0.0 or silence_remain > 0.0


func open_active_ram(duration: float = PinballConstants.ACTIVE_RAM_WINDOW) -> void:
	active_ram_remain = maxf(active_ram_remain, duration)


func open_fine_tune(duration: float = PinballConstants.FINE_TUNE_WINDOW) -> void:
	fine_tune_remain = maxf(fine_tune_remain, duration)


func apply_slow(mul: float, duration: float) -> void:
	if invincible_remain > 0.0:
		return
	if slow_remain <= 0.0 or mul < slow_mul:
		slow_mul = clampf(mul, 0.35, 1.0)
	slow_remain = maxf(slow_remain, duration)


func apply_damage_reduction(mul: float, duration: float) -> void:
	if damage_taken_mul_remain <= 0.0 or mul < damage_taken_mul:
		damage_taken_mul = clampf(mul, 0.25, 1.0)
	damage_taken_mul_remain = maxf(damage_taken_mul_remain, duration)


func grant_shield(amount: float, duration: float) -> void:
	if amount <= 0.0 or duration <= 0.0:
		return
	shield_hp = maxf(shield_hp, amount)
	shield_remain = maxf(shield_remain, duration)


func heal_hp(amount: float) -> float:
	if not in_play or amount <= 0.0:
		return 0.0
	var before := hp
	hp = minf(max_hp, hp + amount)
	var healed := hp - before
	if healed > 0.1:
		heal_flash_remain = 0.22
	return healed


func add_prism_stack() -> void:
	prism_stacks = mini(2, prism_stacks + 1)
	prism_stack_remain = 4.5


## Applies incoming damage against reduction, shield, then HP.
## Returns {"hp_lost": float, "shield_absorbed": float, "mitigated": float}.
func apply_hp_loss(incoming: float, armor_pen_ratio: float = 0.0) -> Dictionary:
	if not in_play or invincible_remain > 0.0 or incoming <= 0.0:
		return {"hp_lost": 0.0, "shield_absorbed": 0.0, "mitigated": 0.0}
	var effective_mul := 1.0
	if damage_taken_mul_remain > 0.0 and damage_taken_mul < 1.0:
		var red := (1.0 - damage_taken_mul) * (1.0 - clampf(armor_pen_ratio, 0.0, 1.0))
		effective_mul = 1.0 - red
	var after_red := incoming * effective_mul
	var mitigated := maxf(0.0, incoming - after_red)
	var remain := after_red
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
	return {"hp_lost": hp_lost, "shield_absorbed": absorbed, "mitigated": mitigated}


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
	if silence_remain > 0.0:
		silence_remain = maxf(0.0, silence_remain - step)
	if steer_lock_remain > 0.0:
		steer_lock_remain = maxf(0.0, steer_lock_remain - step)
	if phasing_remain > 0.0:
		phasing_remain = maxf(0.0, phasing_remain - step)
	if damage_taken_mul_remain > 0.0:
		damage_taken_mul_remain = maxf(0.0, damage_taken_mul_remain - step)
		if damage_taken_mul_remain <= 0.0:
			damage_taken_mul = 1.0
	if slow_remain > 0.0:
		slow_remain = maxf(0.0, slow_remain - step)
		if slow_remain <= 0.0:
			slow_mul = 1.0
	if refract_remain > 0.0:
		refract_remain = maxf(0.0, refract_remain - step)
		if refract_remain <= 0.0:
			refract_owner_id = -1
	if thorn_remain > 0.0:
		thorn_remain = maxf(0.0, thorn_remain - step)
	if arc_graze_remain > 0.0:
		arc_graze_remain = maxf(0.0, arc_graze_remain - step)
	if arc_mark_remain > 0.0:
		arc_mark_remain = maxf(0.0, arc_mark_remain - step)
		if arc_mark_remain <= 0.0:
			arc_mark_owner_id = -1
	if quake_crush_remain > 0.0:
		quake_crush_remain = maxf(0.0, quake_crush_remain - step)
	if prism_stack_remain > 0.0:
		prism_stack_remain = maxf(0.0, prism_stack_remain - step)
		if prism_stack_remain <= 0.0:
			prism_stacks = 0
	if gale_speed_remain > 0.0:
		gale_speed_remain = maxf(0.0, gale_speed_remain - step)
	if gale_turn_boost_remain > 0.0:
		gale_turn_boost_remain = maxf(0.0, gale_turn_boost_remain - step)
	if wall_slam_remain > 0.0:
		wall_slam_remain = maxf(0.0, wall_slam_remain - step)
		if wall_slam_remain <= 0.0:
			wall_slam_owner_id = -1
	if ring_glow_remain > 0.0:
		ring_glow_remain = maxf(0.0, ring_glow_remain - step)
	if chain_tether_remain > 0.0:
		chain_tether_remain = maxf(0.0, chain_tether_remain - step)
		if chain_tether_remain <= 0.0:
			chain_tether_target_id = -1
			chain_tether_kind = ""
	if ring_tilt_boost_remain > 0.0:
		ring_tilt_boost_remain = maxf(0.0, ring_tilt_boost_remain - step)
	if rally_boost_remain > 0.0:
		rally_boost_remain = maxf(0.0, rally_boost_remain - step)
		if rally_boost_remain <= 0.0:
			rally_boost_cap = 0.0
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
	if heal_flash_remain > 0.0:
		heal_flash_remain = maxf(0.0, heal_flash_remain - step)
	if joust_win_flash > 0.0:
		joust_win_flash = maxf(0.0, joust_win_flash - step)
