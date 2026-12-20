class_name WarhorseGait
extends RefCounted

## 3-stage heavy warhorse kinematics (straight gallop, corner banking, u-turn braking/pivot)
## plus opening stall charge and wall-rebound boost, faithfully ported from warhorseGait.ts.

const DRIVE_LEASE_SEC: float = 0.08
const CHARGE_CONE_RAD: float = deg_to_rad(26.0)
const UTURN_THRESHOLD_RAD: float = deg_to_rad(105.0)
const COMMIT_ENTER_RAD: float = deg_to_rad(118.0)
const COMMIT_DEADBAND_RAD: float = deg_to_rad(148.0)
const COMMIT_EXIT_RAD: float = deg_to_rad(64.0)

const ACCEL_BASE: float = 1.48
const ACCEL_MID_SURGE: float = 1.62
const COAST_EASE_BASE: float = 1.15
const COAST_EASE_HIGH: float = 0.65
const HAUNCH_LAUNCH_ACCEL: float = 2.15
const BRAKE_DECEL_MIN: float = 7.6
const BRAKE_DECEL_MAX: float = 10.6

const CHARGE_TURN_LOW_DEG: float = 78.0
const CHARGE_TURN_HIGH_DEG: float = 46.0
const BANK_TURN_LOW_DEG: float = 112.0
const BANK_TURN_HIGH_DEG: float = 54.0
const UTURN_HIGH_SPEED_DEG: float = 66.0
const UTURN_COLLECTED_DEG: float = 148.0
const NECK_LEAD_HIGH_SPEED_DEG: float = 48.0
const NECK_LEAD_COLLECTED_DEG: float = 82.0


static func step_gait(
	body: KnightBody,
	dt: float,
	has_aim: bool,
	aim_dir: Vector2,
	stalled: bool = false,
	lock_raw_aim: bool = false
) -> void:
	var step := maxf(0.0, dt)
	if not body.in_play or step <= 0.0:
		return
	if body.stun_remain > 0.0 or body.pin_remain > 0.0 or body.hook_yank_remain > 0.0:
		body.reset_gait()
		return

	var floor_spd := body.floor_speed
	var cap := body.effective_speed_cap()
	var speed_span := maxf(0.1, cap - floor_spd)

	var spd := body.speed()
	var vel_ang: float
	if spd < PinballConstants.EPS:
		var seed_dir := aim_dir if (has_aim and aim_dir.length_squared() >= PinballConstants.EPS) else body.facing
		vel_ang = atan2(seed_dir.y, seed_dir.x) if seed_dir.length_squared() >= PinballConstants.EPS else 0.0
		spd = floor_spd
	else:
		vel_ang = atan2(body.vel.y, body.vel.x)
		if spd < floor_spd:
			spd = floor_spd

	var valid_aim := has_aim and aim_dir.length_squared() >= PinballConstants.EPS
	if body.steer_lock_remain > 0.0:
		valid_aim = false
	var norm_aim := aim_dir.normalized() if valid_aim else Vector2.from_angle(vel_ang)
	var raw_target_ang := atan2(norm_aim.y, norm_aim.x) if valid_aim else vel_ang
	var raw_delta := PinballConstants.wrap_angle(raw_target_ang - vel_ang) if valid_aim else 0.0
	var abs_delta := absf(raw_delta)

	var turn_sign: int = 1 if raw_delta >= 0.0 else -1
	if not valid_aim or abs_delta < COMMIT_EXIT_RAD:
		body.turn_commit_sign = 0
	elif abs_delta > COMMIT_ENTER_RAD:
		if body.turn_commit_sign == 0 or abs_delta <= COMMIT_DEADBAND_RAD:
			body.turn_commit_sign = 1 if raw_delta >= 0.0 else -1
		turn_sign = body.turn_commit_sign
	elif body.turn_commit_sign != 0:
		turn_sign = body.turn_commit_sign

	if stalled:
		body.horse_drive_remain = 0.0
		body.gallop_charge = 0.0
		body.reining_intensity = 0.0
		body.haunch_spring = 0.0
		var stall_step := minf(abs_delta, deg_to_rad(125.0) * body.low_speed_turn_scale * step)
		var next_ang := vel_ang + float(turn_sign) * stall_step if valid_aim else vel_ang
		var dir_vec := Vector2(cos(next_ang), sin(next_ang))
		body.vel = dir_vec * floor_spd
		body.facing = dir_vec
		body.has_aim = valid_aim
		if valid_aim:
			body.aim = norm_aim
		return

	body.horse_drive_remain = DRIVE_LEASE_SEC
	var u := clampf((spd - floor_spd) / speed_span, 0.0, 1.0)
	var fine_tune_on := body.fine_tune_remain > 0.0
	var next_speed := spd
	var max_turn_step := 0.0
	var completing_pivot := valid_aim and body.haunch_spring > 0.26 and abs_delta > CHARGE_CONE_RAD
	var turn_mul := lerpf(body.low_speed_turn_scale, body.turn_scale, u) * (2.0 if body.gale_turn_boost_remain > 0.0 else 1.0) * (1.32 if body.bomb_carrier_active else 1.0)

	if not valid_aim:
		if body.steer_lock_remain > 0.0:
			next_speed = maxf(spd, minf(cap, spd + 1.2 * step))
		elif spd <= cap:
			var ease_decel := COAST_EASE_BASE + COAST_EASE_HIGH * u
			next_speed = maxf(floor_spd, spd - ease_decel * step)
		body.haunch_spring = maxf(0.0, body.haunch_spring - step * 2.8)
		body.reining_intensity = maxf(0.0, body.reining_intensity - step * 6.0)
	elif abs_delta <= CHARGE_CONE_RAD:
		var base_turn_rad := deg_to_rad(lerpf(CHARGE_TURN_LOW_DEG, CHARGE_TURN_HIGH_DEG, u)) * turn_mul
		var turn_rate := maxf(base_turn_rad, PinballConstants.STRONG_STEER_RAD_PER_SEC) if fine_tune_on else base_turn_rad
		max_turn_step = minf(abs_delta, turn_rate * step)
		if next_speed < cap:
			var stride_curve := ACCEL_BASE + ACCEL_MID_SURGE * sin(PI * pow(u, 0.82))
			var spring_boost := body.haunch_spring * HAUNCH_LAUNCH_ACCEL if body.haunch_spring > 0.0 else 0.0
			var align_keep := maxf(0.78, cos(abs_delta * 1.25))
			next_speed = minf(cap, next_speed + (stride_curve + spring_boost) * align_keep * step)
		body.haunch_spring = maxf(0.0, body.haunch_spring - step * 2.8)
		body.reining_intensity = maxf(0.0, body.reining_intensity - step * 6.0)
	elif abs_delta <= UTURN_THRESHOLD_RAD and not completing_pivot:
		var severity := (abs_delta - CHARGE_CONE_RAD) / (UTURN_THRESHOLD_RAD - CHARGE_CONE_RAD)
		var bank_deg := lerpf(BANK_TURN_LOW_DEG, BANK_TURN_HIGH_DEG, u)
		var turn_rate := deg_to_rad(bank_deg) * turn_mul * (1.18 if fine_tune_on else 1.0)
		max_turn_step = minf(abs_delta, turn_rate * step)
		var corner_target := cap - speed_span * (0.30 + 0.42 * severity)
		if spd <= cap + 0.05:
			if spd > corner_target:
				var scrub := (3.4 + 4.8 * severity) * step
				next_speed = maxf(corner_target, spd - scrub)
				body.reining_intensity = clampf(maxf(body.reining_intensity - step * 2.5, 0.42 * severity), 0.0, 1.0)
			else:
				var climb := 0.82 * (1.0 - 0.6 * severity) * step
				next_speed = minf(corner_target, spd + climb)
				body.reining_intensity = maxf(0.0, body.reining_intensity - step * 5.0)
		body.haunch_spring = minf(0.45, body.haunch_spring + severity * 0.55 * step)
	else:
		var uturn_t := clampf((abs_delta - UTURN_THRESHOLD_RAD) / maxf(0.1, PI - UTURN_THRESHOLD_RAD), 0.0, 1.0)
		var skip_brake := body.wall_rebound_ready and fine_tune_on
		if not skip_brake and spd > floor_spd and spd <= cap + 0.5:
			var decel := lerpf(BRAKE_DECEL_MIN, BRAKE_DECEL_MAX, uturn_t) * body.uturn_brake_scale
			next_speed = maxf(floor_spd, spd - decel * step)
			body.reining_intensity = clampf(body.reining_intensity + step * 7.5, 0.0, 1.0)
			body.haunch_spring = minf(0.85, body.haunch_spring + step * 1.9)
		else:
			body.reining_intensity = clampf(maxf(body.reining_intensity, 0.48), 0.0, 1.0)
			body.haunch_spring = minf(0.75, body.haunch_spring + step * 1.4)
		var u_next := clampf((next_speed - floor_spd) / speed_span, 0.0, 1.0)
		var pivot_deg := UTURN_HIGH_SPEED_DEG + (UTURN_COLLECTED_DEG - UTURN_HIGH_SPEED_DEG) * pow(1.0 - u_next, 1.15)
		var turn_rate := deg_to_rad(pivot_deg) * turn_mul * (1.16 if fine_tune_on else 1.0)
		max_turn_step = minf(abs_delta, turn_rate * step)

	var next_vel_ang := PinballConstants.wrap_angle(vel_ang + float(turn_sign) * max_turn_step) if valid_aim else vel_ang
	var next_dir := Vector2(cos(next_vel_ang), sin(next_vel_ang))
	body.vel = next_dir * next_speed
	body.facing = next_dir
	body.gallop_charge = clampf((next_speed - floor_spd) / speed_span, 0.0, 1.0)

	var raw_lean := clampf((float(turn_sign) * minf(abs_delta, 1.35)) / 1.1, -1.0, 1.0) * (0.30 + 0.70 * body.gallop_charge) if valid_aim else 0.0
	var lean_k := 1.0 - exp(-step * 10.0)
	body.turn_lean += (raw_lean - body.turn_lean) * lean_k
	if absf(body.turn_lean) < 1e-3:
		body.turn_lean = 0.0

	if not valid_aim:
		body.has_aim = false
		return
	if lock_raw_aim or next_speed <= PinballConstants.REST_SPEED + 1e-4:
		body.aim = norm_aim
		body.has_aim = true
		return
	var rem_delta := PinballConstants.wrap_angle(raw_target_ang - next_vel_ang)
	var max_neck_lead := deg_to_rad(lerpf(NECK_LEAD_COLLECTED_DEG, NECK_LEAD_HIGH_SPEED_DEG, body.gallop_charge))
	if absf(rem_delta) <= max_neck_lead:
		body.aim = norm_aim
	else:
		var lead_sign: int = body.turn_commit_sign if body.turn_commit_sign != 0 else (1 if rem_delta >= 0.0 else -1)
		var clamped_ang := next_vel_ang + float(lead_sign) * max_neck_lead
		body.aim = Vector2(cos(clamped_ang), sin(clamped_ang))
	body.has_aim = true


## Grants a snappy speed kick when rebounding off a wall and immediately steering back into the field.
static func try_wall_rebound_boost(body: KnightBody, aim_dir: Vector2) -> bool:
	if not body.wall_rebound_ready or body.fine_tune_remain <= 0.0:
		return false
	var spd := body.speed()
	if spd < 1e-5 or aim_dir.length_squared() < 1e-5:
		return false
	var dot := body.vel.normalized().dot(aim_dir.normalized())
	if dot < 0.55:
		body.wall_rebound_ready = false
		var cap := body.effective_speed_cap()
		var next_spd := minf(cap, spd + PinballConstants.WALL_REBOUND_BOOST)
		if next_spd > spd:
			body.vel *= (next_spd / spd)
			return true
	return false


static func charge_speed_at(remain: float) -> float:
	var elapsed := PinballConstants.OPENING_CHARGE_SEC - maxf(0.0, remain)
	var t := clampf(elapsed / maxf(0.001, PinballConstants.OPENING_CHARGE_RAMP_SEC), 0.0, 1.0)
	return lerpf(PinballConstants.OPENING_CHARGE_START_SPEED, PinballConstants.OPENING_CHARGE_SPEED, t)


static func snap_charge_facing(body: KnightBody) -> void:
	var dir := PinballConstants.facing_toward_control(body.pos)
	body.facing = dir
	body.vel = dir * PinballConstants.OPENING_CHARGE_START_SPEED
	body.aim = dir
	body.has_aim = true


static func apply_opening_charge(body: KnightBody, dt: float, remain: float) -> void:
	if not body.in_play:
		return
	var target_dir := PinballConstants.facing_toward_control(body.pos)
	var spd := charge_speed_at(remain)
	var cur_dir := body.vel.normalized() if body.speed() > PinballConstants.EPS else body.facing
	if dt > 0.0 and body.stun_remain <= 0.0:
		var cur_ang := atan2(cur_dir.y, cur_dir.x)
		var want_ang := atan2(target_dir.y, target_dir.x)
		var delta := PinballConstants.wrap_angle(want_ang - cur_ang)
		var max_step := PinballConstants.OPENING_CHARGE_STEER_RAD_PER_SEC * dt
		var next_ang := cur_ang + clampf(delta, -max_step, max_step)
		cur_dir = Vector2(cos(next_ang), sin(next_ang))
	body.vel = cur_dir * spd
	body.facing = cur_dir
	body.aim = target_dir
	body.has_aim = true
	body.gallop_charge = clampf((spd - body.floor_speed) / maxf(0.1, body.speed_cap - body.floor_speed), 0.0, 1.0)
