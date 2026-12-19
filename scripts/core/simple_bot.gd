class_name SimpleBot
extends RefCounted

## Tactical AI controller for 2v2 Hook knights (teammate Red 2 and enemies Blue 1 / Blue 2).

var body: KnightBody
var caster: HookCaster
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _think_timer: float = 0.6
var _wobble_phase: float = 0.0
var _aim_dir: Vector2 = Vector2.RIGHT


func _init(p_body: KnightBody, seed_val: int = 0) -> void:
	body = p_body
	caster = HookCaster.new()
	if seed_val != 0:
		_rng.seed = seed_val
	else:
		_rng.randomize()
	_wobble_phase = _rng.randf_range(0.0, TAU)
	_think_timer = _rng.randf_range(0.4, 1.1)
	_aim_dir = body.facing


func reset() -> void:
	caster.reset()
	_think_timer = _rng.randf_range(0.4, 1.1)
	_aim_dir = body.facing


func _pick_priority_enemy(roster: Array[KnightBody]) -> KnightBody:
	var best: KnightBody = null
	var best_score := INF
	for other in roster:
		if not other.in_play or other.id == body.id or other.team == body.team:
			continue
		var d := body.pos.distance_to(other.pos)
		var hp_ratio := other.hp / maxf(1.0, other.max_hp)
		var exec_bonus := 3.2 if hp_ratio < 0.35 else (1.4 if hp_ratio < 0.60 else 0.0)
		var streak_bonus := 2.6 if other.kill_streak >= PinballConstants.BOUNTY_STREAK_MIN else 0.0
		var score := d - exec_bonus - streak_bonus
		if score < best_score:
			best_score = score
			best = other
	return best


func _lead_target(enemy: KnightBody) -> Vector2:
	var dist := body.pos.distance_to(enemy.pos)
	var lead_sec := clampf(dist / 13.5, 0.0, 0.34)
	var pred := enemy.pos + enemy.vel * lead_sec
	return Vector2(
		clampf(pred.x, 1.5, PinballConstants.MAP_WIDTH - 1.5),
		clampf(pred.y, 1.5, PinballConstants.MAP_HEIGHT - 1.5)
	)


func tick(
	dt: float,
	roster: Array[KnightBody],
	phase: String,
	charge_remain: float,
	ctx: Dictionary
) -> Array[Dictionary]:
	var step := maxf(0.0, dt)
	_wobble_phase += step * 2.1
	var pillars_on: bool = ctx.get("pillars_enabled", false)
	var posts_on: bool = ctx.get("posts_enabled", false)

	CombatDamage.tick_ult_energy(body, step)

	if not body.in_play:
		return caster.tick(body, step, roster, pillars_on, posts_on)

	if phase == PinballConstants.PHASE_COUNTDOWN:
		var center_dir := PinballConstants.facing_toward_control(body.pos)
		WarhorseGait.step_gait(body, step, true, center_dir, true, false)
		return caster.tick(body, step, roster, pillars_on, posts_on)

	if charge_remain > 0.0:
		WarhorseGait.apply_opening_charge(body, step, charge_remain)
		return caster.tick(body, step, roster, pillars_on, posts_on)

	if phase == PinballConstants.PHASE_RESULT:
		WarhorseGait.step_gait(body, step, false, Vector2.ZERO, false, false)
		return caster.tick(body, step, roster, pillars_on, posts_on)

	var enemy := _pick_priority_enemy(roster)
	var seek_pos := PinballConstants.CONTROL_CENTER
	var has_objective := false

	# Mode-specific objective seeking: potions in Eight-Kill, Altar Ring in Control Point.
	var potion: Dictionary = ctx.get("potion", {})
	if not potion.is_empty():
		var p_pos: Vector2 = potion["pos"]
		var p_dist := body.pos.distance_to(p_pos)
		var hp_low := body.hp < body.max_hp * 0.65
		if p_dist < (18.0 if hp_low else 11.5):
			seek_pos = p_pos
			has_objective = true

	var altar: Dictionary = ctx.get("altar", {})
	if not has_objective and not altar.is_empty():
		var altar_pos: Vector2 = altar["pos"]
		var altar_dist := body.pos.distance_to(altar_pos)
		var enemy_dist := body.pos.distance_to(enemy.pos) if enemy != null else INF
		if altar_dist > PinballConstants.CONTROL_POINT_RADIUS * 0.85 and (enemy == null or enemy_dist > 7.5):
			seek_pos = altar_pos
			has_objective = true

	var target_point := seek_pos
	if not has_objective and enemy != null:
		target_point = _lead_target(enemy)
	elif enemy != null and body.pos.distance_to(enemy.pos) < 5.5:
		target_point = _lead_target(enemy)

	# Keep away from sharp wall corners slightly for cleaner jousting lines.
	var to_target := target_point - body.pos
	if to_target.length_squared() > PinballConstants.EPS:
		var base_ang := atan2(to_target.y, to_target.x)
		var wobble := sin(_wobble_phase) * 0.08
		_aim_dir = Vector2(cos(base_ang + wobble), sin(base_ang + wobble))

	var sample := {
		"has_aim": true,
		"aim": _aim_dir,
		"skill_press": 0,
		"confirm_release": false,
		"cancel_aim": false,
	}

	_think_timer -= step
	if _think_timer <= 0.0 and enemy != null and not caster.is_hard_busy() and not body.skills_blocked():
		_think_timer = PinballConstants.BOT_INTERVAL_SEC + _rng.randf() * PinballConstants.BOT_INTERVAL_JITTER_SEC
		var e_lead := _lead_target(enemy)
		var e_vec := e_lead - body.pos
		var e_dist := e_vec.length()
		var e_dir := e_vec.normalized() if e_dist > PinballConstants.EPS else _aim_dir
		var jitter := _rng.randf_range(-PinballConstants.BOT_AIM_JITTER_RAD, PinballConstants.BOT_AIM_JITTER_RAD)
		var cast_dir := e_dir.rotated(jitter)

		if body.ult_energy >= PinballConstants.HOOK_ULT_COST and e_dist <= 15.0 and _rng.randf() < 0.72:
			sample["aim"] = e_dir
			sample["skill_press"] = 5
			sample["confirm_release"] = true
		elif caster.cds[1] <= 0.0 and e_dist <= PinballConstants.HOOK_STAB_RANGE + 0.85:
			sample["aim"] = e_dir
			sample["skill_press"] = 2
			sample["confirm_release"] = true
		elif caster.cds[0] <= 0.0 and e_dist >= 2.8 and e_dist <= PinballConstants.HOOK_PULL_RANGE - 0.6 and not ArenaPhysics.segment_blocked(body.pos, enemy.pos, pillars_on, posts_on):
			sample["aim"] = cast_dir
			sample["skill_press"] = 1
			sample["confirm_release"] = true
		elif caster.cds[2] <= 0.0 and e_dist >= 2.4 and e_dist <= PinballConstants.HOOK_SHOVE_DASH_DIST + 0.8 and _rng.randf() < 0.68:
			sample["aim"] = cast_dir
			sample["skill_press"] = 3
			sample["confirm_release"] = true
		elif caster.cds[3] <= 0.0 and not caster.brake_armed and e_dist >= 5.2 and e_dist <= 13.0 and _rng.randf() < 0.45:
			sample["aim"] = e_dir
			sample["skill_press"] = 4
			sample["confirm_release"] = true

	# If braking and lined up on an enemy, release early for a lethal slingshot.
	if caster.brake_armed and caster.brake_elapsed >= 0.35 and enemy != null:
		var e_dir := (enemy.pos - body.pos).normalized()
		sample["aim"] = e_dir
		sample["confirm_release"] = true

	caster.handle_input(body, sample, roster, pillars_on, posts_on)
	if sample["skill_press"] > 0 and caster.aiming_slot == int(sample["skill_press"]):
		caster.handle_input(body, {
			"has_aim": true,
			"aim": sample["aim"],
			"skill_press": 0,
			"confirm_release": true,
			"cancel_aim": false,
		}, roster, pillars_on, posts_on)

	body.aim = _aim_dir
	body.has_aim = true
	var hits := caster.tick(body, step, roster, pillars_on, posts_on)

	if body.in_play and not caster.is_displacing() and is_equal_approx(body.friction_mul, 1.0):
		WarhorseGait.step_gait(
			body,
			step,
			true,
			_aim_dir,
			false,
			caster.aiming_slot != 0 or not caster.get_windup_info().is_empty()
		)
		WarhorseGait.try_wall_rebound_boost(body, _aim_dir)
	else:
		body.horse_drive_remain = 0.0
	return hits


func after_physics(dt: float, roster: Array[KnightBody], wall_hit: bool) -> Array[Dictionary]:
	return caster.after_physics(body, dt, roster, wall_hit)
