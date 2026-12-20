class_name SimpleBot
extends RefCounted

## Tactical AI controller supporting all 10 knight heroes and all 8 match modes:
## Eight-Kill, Control Point, Arena Brawl, Royal Polo, KOF Duel, Four Teams, Bomb Tag, Ring Tilt.

var body: KnightBody
var caster: HeroCaster
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _think_timer: float = 0.6
var _wobble_phase: float = 0.0
var _aim_dir: Vector2 = Vector2.RIGHT


func _init(p_body: KnightBody, seed_val: int = 0) -> void:
	body = p_body
	caster = HeroCatalog.create_caster(body.hero_id)
	if seed_val != 0:
		_rng.seed = seed_val
	else:
		_rng.randomize()
	_wobble_phase = _rng.randf_range(0.0, TAU)
	_think_timer = _rng.randf_range(0.4, 1.1)
	_aim_dir = body.facing


func set_hero(hero_id: String) -> void:
	body.set_hero(hero_id)
	caster = HeroCatalog.create_caster(body.hero_id)
	reset()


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


func _pick_ally(roster: Array[KnightBody]) -> KnightBody:
	for other in roster:
		if other.in_play and other.id != body.id and other.team == body.team:
			return other
	return null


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
	var fields: ArenaFields = ctx.get("fields", null)

	CombatDamage.tick_ult_energy(body, step)

	if not body.in_play:
		return caster.tick(body, step, roster, pillars_on, posts_on, fields)

	if phase == PinballConstants.PHASE_COUNTDOWN:
		var center_dir := PinballConstants.facing_toward_control(body.pos)
		WarhorseGait.step_gait(body, step, true, center_dir, true, false)
		return caster.tick(body, step, roster, pillars_on, posts_on, fields)

	if charge_remain > 0.0:
		WarhorseGait.apply_opening_charge(body, step, charge_remain)
		return caster.tick(body, step, roster, pillars_on, posts_on, fields)

	if phase == PinballConstants.PHASE_RESULT:
		WarhorseGait.step_gait(body, step, false, Vector2.ZERO, false, false)
		return caster.tick(body, step, roster, pillars_on, posts_on, fields)

	var enemy := _pick_priority_enemy(roster)
	var ally := _pick_ally(roster)
	var seek_pos := PinballConstants.CONTROL_CENTER
	var has_objective := false

	# Mode-specific objective priority
	var safe_rect: Dictionary = ctx.get("safe_rect", {})
	if not safe_rect.is_empty() and bool(safe_rect.get("active", false)):
		var pad := 1.6
		if (
			body.pos.x < float(safe_rect["min_x"]) + pad
			or body.pos.x > float(safe_rect["max_x"]) - pad
			or body.pos.y < float(safe_rect["min_y"]) + pad
			or body.pos.y > float(safe_rect["max_y"]) - pad
		):
			seek_pos = PinballConstants.CONTROL_CENTER
			has_objective = true

	# Circular Fire Ring safety (Iron Royale)
	var fire_ring: Dictionary = ctx.get("fire_ring", {})
	if not has_objective and not fire_ring.is_empty() and bool(fire_ring.get("active", false)):
		var fc: Vector2 = fire_ring["center"]
		var fr: float = float(fire_ring["radius"])
		if body.pos.distance_to(fc) > maxf(2.0, fr - 1.8):
			seek_pos = fc
			has_objective = true

	# Iron Rally: follow clockwise checkpoints around the central island
	var rally_cp: Dictionary = ctx.get("rally_cp", {})
	if not has_objective and not rally_cp.is_empty():
		seek_pos = rally_cp["pos"]
		has_objective = true

	# Royal Pinball: chain drop targets, bumpers, and fever shrine
	var pinball_target: Variant = ctx.get("pinball_target", null)
	if not has_objective and pinball_target is Vector2:
		seek_pos = pinball_target
		has_objective = true

	# Iron Royale: smash crates & collect nearby loot orbs
	var royale_loot: Dictionary = ctx.get("royale_loot", {})
	if not has_objective and not royale_loot.is_empty() and bool(royale_loot.get("found", false)):
		var lpos: Vector2 = royale_loot["pos"]
		if enemy == null or body.pos.distance_to(lpos) < body.pos.distance_to(enemy.pos) * 1.15:
			seek_pos = lpos
			has_objective = true

	# Bounty 8: prioritize high-star bounty target
	var bounty_target: KnightBody = ctx.get("bounty_target", null)
	if not has_objective and bounty_target != null and bounty_target.in_play:
		enemy = bounty_target

	# Bomb Tag: chase if carrying bomb, flee nearest carrier if safe!
	var bomb_ctx: Dictionary = ctx.get("bomb_tag", {})
	if not has_objective and not bomb_ctx.is_empty():
		var bombs: Array = bomb_ctx.get("bombs", [])
		if body.bomb_carrier_active:
			var best_prey: KnightBody = null
			var best_pd := INF
			for other in roster:
				if other.in_play and other.id != body.id and not other.bomb_carrier_active:
					var d := body.pos.distance_to(other.pos)
					if d < best_pd:
						best_pd = d
						best_prey = other
			if best_prey != null:
				seek_pos = _lead_target(best_prey)
				has_objective = true
		elif not bombs.is_empty():
			var threat_pos := Vector2.ZERO
			var threat_d := INF
			for bm in bombs:
				var hid: int = int(bm["holder_id"])
				for other in roster:
					if other.id == hid and other.in_play:
						var d := body.pos.distance_to(other.pos)
						if d < threat_d:
							threat_d = d
							threat_pos = other.pos
						break
			if threat_d < 12.0:
				var away := (body.pos - threat_pos).normalized() if threat_d > PinballConstants.EPS else Vector2.RIGHT
				seek_pos = Vector2(
					clampf(body.pos.x + away.x * 8.0, 4.0, PinballConstants.MAP_WIDTH - 4.0),
					clampf(body.pos.y + away.y * 8.0, 3.0, PinballConstants.MAP_HEIGHT - 3.0)
				)
				has_objective = true

	# Royal Polo: line up behind ball toward opponent goal
	var polo: Dictionary = ctx.get("polo", {})
	if not has_objective and not polo.is_empty() and bool(polo.get("in_play", false)):
		var bpos: Vector2 = polo["pos"]
		var enemy_goal := Vector2(PinballConstants.MAP_WIDTH - 0.5 if body.team == "red" else 0.5, PinballConstants.MAP_HEIGHT * 0.5)
		var goal_dir := (enemy_goal - bpos).normalized()
		var behind_ball := bpos - goal_dir * 1.6
		if body.pos.distance_to(bpos) < 3.2 and (bpos - body.pos).normalized().dot(goal_dir) > 0.25:
			seek_pos = bpos + goal_dir * 1.0
		else:
			seek_pos = behind_ball
		has_objective = true

	# Ring Tilt: race toward best ring
	var ring_target: Dictionary = ctx.get("ring_target", {})
	if not has_objective and not ring_target.is_empty():
		seek_pos = ring_target["pos"]
		has_objective = true

	# Arena Brawl War Energy Orbs
	var brawl_orb: Dictionary = ctx.get("brawl_orb", {})
	if not has_objective and not brawl_orb.is_empty():
		var opos: Vector2 = brawl_orb["pos"]
		if body.pos.distance_to(opos) < (14.0 if brawl_orb["kind"] == "mega" else 8.5):
			seek_pos = opos
			has_objective = true

	# Eight-Kill Potions
	var potion: Dictionary = ctx.get("potion", {})
	if not has_objective and not potion.is_empty():
		var p_pos: Vector2 = potion["pos"]
		var p_dist := body.pos.distance_to(p_pos)
		var hp_low := body.hp < body.max_hp * 0.65
		if p_dist < (18.0 if hp_low else 11.5):
			seek_pos = p_pos
			has_objective = true

	# Control Point Altar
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
	elif enemy != null and polo.is_empty() and ring_target.is_empty() and bomb_ctx.is_empty() and body.pos.distance_to(enemy.pos) < 5.5:
		target_point = _lead_target(enemy)

	var to_target := target_point - body.pos
	if to_target.length_squared() > PinballConstants.EPS:
		var base_ang := atan2(to_target.y, to_target.x)
		var wobble := sin(_wobble_phase) * 0.08
		_aim_dir = Vector2(cos(base_ang + wobble), sin(base_ang + wobble))

	var sample := {
		"has_aim": true,
		"aim": _aim_dir,
		"has_pointer": enemy != null,
		"pointer_pos": enemy.pos if enemy != null else target_point,
		"skill_press": 0,
		"confirm_release": false,
		"cancel_aim": false,
	}

	_think_timer -= step
	if _think_timer <= 0.0 and not caster.is_hard_busy() and not body.skills_blocked():
		_think_timer = PinballConstants.BOT_INTERVAL_SEC + _rng.randf() * PinballConstants.BOT_INTERVAL_JITTER_SEC
		var pick := caster.bot_choose_skill(body, enemy, ally, roster, pillars_on, posts_on, fields, _rng)
		if not pick.is_empty():
			var jitter := _rng.randf_range(-PinballConstants.BOT_AIM_JITTER_RAD, PinballConstants.BOT_AIM_JITTER_RAD)
			var raw_dir: Vector2 = pick.get("dir", _aim_dir)
			sample["aim"] = raw_dir.rotated(jitter)
			sample["pointer_pos"] = pick.get("pointer_pos", enemy.pos if enemy != null else target_point)
			sample["has_pointer"] = true
			sample["skill_press"] = int(pick["slot"])
			sample["confirm_release"] = true

	if caster.brake_armed and caster.brake_elapsed >= 0.35 and enemy != null:
		var e_dir := (enemy.pos - body.pos).normalized()
		sample["aim"] = e_dir
		sample["confirm_release"] = true

	caster.handle_input(body, sample, roster, pillars_on, posts_on, fields)
	if int(sample["skill_press"]) > 0 and caster.aiming_slot == int(sample["skill_press"]):
		caster.handle_input(body, {
			"has_aim": true,
			"aim": sample["aim"],
			"has_pointer": sample["has_pointer"],
			"pointer_pos": sample["pointer_pos"],
			"skill_press": 0,
			"confirm_release": true,
			"cancel_aim": false,
		}, roster, pillars_on, posts_on, fields)

	body.aim = _aim_dir
	body.has_aim = true
	var hits := caster.tick(body, step, roster, pillars_on, posts_on, fields)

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


func after_physics(dt: float, roster: Array[KnightBody], wall_hit: bool, fields: ArenaFields = null) -> Array[Dictionary]:
	return caster.after_physics(body, dt, roster, wall_hit, fields)
