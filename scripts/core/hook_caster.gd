class_name HookCaster
extends HeroCaster

## Full Hook (钩刺) hero skill kit:
## 1: 钩矛 (Hook Pull / Yank)
## 2: 连刺 (3-Hit Tracking Thrust)
## 3: 盾冲 (Shield Shove Dash)
## 4: 蓄势 (Heavy Brake & Slingshot Launch)
## 5: 无畏冲锋 (3-Step Stomp + Unstoppable Imperial Lance Charge)

var _pull_origin: Vector2 = Vector2.ZERO

func _init() -> void:
	hero_id = "hook"


static func skill_meta() -> Array[Dictionary]:
	return [
		{
			"slot": 1,
			"key": "1",
			"name": "钩矛",
			"short": "钩",
			"cd": PinballConstants.HOOK_PULL_CD,
			"icon": "res://assets/textures/skill_icons/skill-hook-1-spear.webp",
			"desc": "前摇0.22s，扇面18°距10格锁敌：命中16伤（≥7格远距26伤）生擒拽至枪尖前并重置普攻CD；未中CD减半至4s",
		},
		{
			"slot": 2,
			"key": "2",
			"name": "连刺",
			"short": "刺",
			"cd": PinballConstants.HOOK_STAB_CD,
			"icon": "res://assets/textures/skill_icons/skill-hook-2-thrust.webp",
			"desc": "前摇0.14s，向前踏步三连穿刺（14/14/22伤），自动微追扇内目标，前两刺减速、终结刺眩晕0.4s",
		},
		{
			"slot": 3,
			"key": "3",
			"name": "盾冲",
			"short": "冲",
			"cd": PinballConstants.HOOK_SHOVE_CD,
			"icon": "res://assets/textures/skill_icons/skill-hook-3-charge.webp",
			"desc": "前摇0.35s，高速铁盾突进4.5格：撞飞敌骑（初速12 + 22伤），自身保留70%速并开启主动撞重击窗",
		},
		{
			"slot": 4,
			"key": "4",
			"name": "蓄势",
			"short": "蓄",
			"cd": PinballConstants.HOOK_BRAKE_CD,
			"icon": "res://assets/textures/skill_icons/skill-hook-4-store.webp",
			"desc": "急刹蓄力0.66s（0.2s后可再按4或左键提前弹出），沿活枪尖以最高16.5极速暴射并开主动撞窗",
		},
		{
			"slot": 5,
			"key": "5/空格",
			"name": "无畏冲锋",
			"short": "大",
			"cd": 0.0,
			"icon": "res://assets/textures/skill_icons/skill-hook-5-ult.webp",
			"desc": "满能量100：沉稳后退三步蓄威，随后沿活枪尖持续加速穿刺（9.5→16速），横扫敌骑56伤直至撞墙",
		},
	]


func reset() -> void:
	aiming_slot = 0
	cds = [0.0, 0.0, 0.0, 0.0]
	effect.clear()
	yank.clear()
	_cancel_brake()
	_pending_hits.clear()
	_fx_events.clear()
	_buffered_slot = 0
	_buffer_remain = 0.0


func drain_fx_events() -> Array[Dictionary]:
	var out := _fx_events.duplicate()
	_fx_events.clear()
	return out


func is_hard_busy() -> bool:
	if effect.is_empty():
		return false
	var k: String = effect.get("kind", "")
	return k == "windup" or k == "stab" or k == "dash" or k == "ult_back" or k == "ult_charge"


func is_displacing() -> bool:
	if effect.is_empty():
		return false
	var k: String = effect.get("kind", "")
	return k == "dash" or k == "ult_back" or k == "ult_charge"


func is_ult_active() -> bool:
	if effect.is_empty():
		return false
	var k: String = effect.get("kind", "")
	return k == "ult_back" or k == "ult_charge"


func get_windup_info() -> Dictionary:
	if effect.is_empty():
		return {}
	var k: String = effect.get("kind", "")
	if k == "windup":
		return {"slot": effect["slot"], "remain": effect["remain"], "total": _hook_windup(effect["slot"])}
	if k == "ult_back":
		return {"slot": 5, "remain": effect["remain"], "step": effect["step"]}
	if k == "ult_charge":
		return {"slot": 5, "remain": 0.0}
	return {}


## Returns aiming shape & optional locked target for 3D telegraph rendering.
func get_aim_preview(
	body: KnightBody,
	roster: Array[KnightBody],
	aim_dir: Vector2,
	pillars_on: bool,
	posts_on: bool,
	_pointer_pos: Vector2 = Vector2.ZERO,
	_has_pointer: bool = false,
	_fields: ArenaFields = null
) -> Dictionary:
	if aiming_slot == 0 or not body.in_play:
		return {}
	var dir := aim_dir.normalized() if aim_dir.length_squared() >= PinballConstants.EPS else CombatDamage.spear_aim_dir(body)
	var info := {"slot": aiming_slot, "dir": dir, "has_lock": false, "lock_pos": Vector2.ZERO, "lock_id": -1}
	match aiming_slot:
		1:
			info["shape"] = "cone"
			info["half_rad"] = deg_to_rad(PinballConstants.HOOK_PULL_FAN_DEG * 0.5)
			info["range"] = PinballConstants.HOOK_PULL_RANGE
			var target := _pick_hook_pull(body, roster, dir, pillars_on, posts_on)
			if target != null:
				info["has_lock"] = true
				info["lock_pos"] = target.pos
				info["lock_id"] = target.id
		2:
			info["shape"] = "cone"
			info["half_rad"] = deg_to_rad(PinballConstants.HOOK_STAB_FAN_DEG * 0.5)
			info["range"] = PinballConstants.HOOK_STAB_RANGE
		3:
			info["shape"] = "lane"
			info["half_rad"] = deg_to_rad(4.0)
			info["range"] = PinballConstants.HOOK_SHOVE_DASH_DIST
		4:
			info["shape"] = "arrow"
			info["range"] = 5.5
		5:
			info["shape"] = "ult_arrow"
			info["range"] = 8.0
	return info


func _hook_windup(slot: int) -> float:
	match slot:
		1:
			return PinballConstants.HOOK_PULL_WINDUP
		2:
			return PinballConstants.HOOK_STAB_WINDUP
		3:
			return PinballConstants.HOOK_SHOVE_WINDUP
		_:
			return 0.0


func _hook_cd(slot: int) -> float:
	match slot:
		1:
			return PinballConstants.HOOK_PULL_CD
		2:
			return PinballConstants.HOOK_STAB_CD
		3:
			return PinballConstants.HOOK_SHOVE_CD
		4:
			return PinballConstants.HOOK_BRAKE_CD
		_:
			return 0.0


func _cancel_brake() -> void:
	brake_armed = false
	brake_remain = 0.0
	brake_elapsed = 0.0


func _clear_yank(roster: Array[KnightBody]) -> void:
	if yank.is_empty():
		return
	var tid: int = yank.get("target_id", -1)
	for other in roster:
		if other.id == tid:
			other.hook_yank_remain = 0.0
			break
	yank.clear()


func _can_buffer_accept(body: KnightBody, slot: int) -> bool:
	if not body.in_play or body.skills_blocked() or is_hard_busy():
		return false
	if slot == 5:
		return body.ult_energy + PinballConstants.EPS >= PinballConstants.HOOK_ULT_COST
	if slot >= 1 and slot <= 4:
		return cds[slot - 1] <= PinballConstants.EPS
	return false


func handle_input(
	body: KnightBody,
	sample: Dictionary,
	roster: Array[KnightBody],
	pillars_on: bool,
	posts_on: bool,
	_fields: ArenaFields = null
) -> void:
	if not body.in_play or body.skills_blocked():
		aiming_slot = 0
		var raw_p: int = sample.get("skill_press", 0)
		if raw_p > 0:
			_buffered_slot = raw_p
			_buffer_remain = PinballConstants.SKILL_INPUT_BUFFER_SEC
		return

	if sample.get("cancel_aim", false):
		aiming_slot = 0
		_buffered_slot = 0
		_buffer_remain = 0.0
		return

	var skill_press: int = sample.get("skill_press", 0)
	if skill_press == 0 and _buffered_slot > 0 and _can_buffer_accept(body, _buffered_slot):
		skill_press = _buffered_slot
		_buffered_slot = 0
		_buffer_remain = 0.0

	var confirm: bool = sample.get("confirm_release", false)
	var has_aim: bool = sample.get("has_aim", false)
	var aim_vec: Vector2 = sample.get("aim", body.facing)

	if skill_press > 0:
		var aim_before := aiming_slot
		var busy_before := is_hard_busy()
		if aiming_slot == skill_press:
			_try_release(body, has_aim, aim_vec, roster, pillars_on, posts_on)
		elif skill_press == 4 and brake_armed and brake_elapsed >= PinballConstants.HOOK_BRAKE_MIN_HOLD and not is_hard_busy():
			_early_pop_brake(body, has_aim, aim_vec)
		elif skill_press == 5:
			if body.ult_energy + PinballConstants.EPS >= PinballConstants.HOOK_ULT_COST and not is_hard_busy():
				aiming_slot = 5
		elif skill_press >= 1 and skill_press <= 4:
			if cds[skill_press - 1] <= PinballConstants.EPS and not is_hard_busy():
				aiming_slot = skill_press

		var consumed := (aiming_slot != aim_before) or (is_hard_busy() != busy_before)
		if not consumed and busy_before:
			_buffered_slot = skill_press
			_buffer_remain = PinballConstants.SKILL_INPUT_BUFFER_SEC
		else:
			_buffered_slot = 0
			_buffer_remain = 0.0

	if confirm and aiming_slot != 0:
		_try_release(body, has_aim, aim_vec, roster, pillars_on, posts_on)
	elif confirm and aiming_slot == 0 and brake_armed and brake_elapsed >= PinballConstants.HOOK_BRAKE_MIN_HOLD and not is_hard_busy():
		_early_pop_brake(body, has_aim, aim_vec)


func _early_pop_brake(body: KnightBody, has_aim: bool, aim_vec: Vector2) -> void:
	if has_aim and aim_vec.length_squared() >= PinballConstants.EPS:
		body.aim = aim_vec.normalized()
		body.has_aim = true
	var span := maxf(1e-5, brake_max - PinballConstants.HOOK_BRAKE_MIN_HOLD)
	var ratio := clampf((brake_elapsed - PinballConstants.HOOK_BRAKE_MIN_HOLD) / span, 0.0, 1.0)
	var pop_spd := lerpf(PinballConstants.HOOK_BRAKE_MIN_POP_SPEED, PinballConstants.HOOK_BRAKE_POP_SPEED, ratio)
	_cancel_brake()
	_pop_brake(body, pop_spd)


func _try_release(
	body: KnightBody,
	has_aim: bool,
	aim_vec: Vector2,
	roster: Array[KnightBody],
	pillars_on: bool,
	posts_on: bool
) -> void:
	if aiming_slot == 0 or is_hard_busy() or body.skills_blocked():
		return
	var slot := aiming_slot
	if slot != 5 and cds[slot - 1] > PinballConstants.EPS:
		aiming_slot = 0
		return
	if slot == 5 and body.ult_energy + PinballConstants.EPS < PinballConstants.HOOK_ULT_COST:
		aiming_slot = 0
		return

	var dir := aim_vec.normalized() if (has_aim and aim_vec.length_squared() >= PinballConstants.EPS) else CombatDamage.spear_aim_dir(body)
	body.facing = dir
	body.aim = dir
	body.has_aim = true

	if slot == 5:
		body.ult_energy = maxf(0.0, body.ult_energy - PinballConstants.HOOK_ULT_COST)
		aiming_slot = 0
		_cancel_brake()
		_begin_ult_back(body, 1)
		return

	cds[slot - 1] = _hook_cd(slot)
	aiming_slot = 0

	if slot == 1:
		_pull_origin = body.pos

	if slot == 4:
		brake_max = PinballConstants.HOOK_BRAKE_TIME
		brake_elapsed = 0.0
		brake_remain = brake_max
		brake_armed = true
		_fx_events.append({"kind": "brake_start", "owner_id": body.id, "pos": body.pos, "team": body.team})
		return

	var lock_id := -1
	if slot == 1:
		var picked := _pick_hook_pull(body, roster, dir, pillars_on, posts_on)
		if picked != null:
			lock_id = picked.id
	effect = {
		"kind": "windup",
		"slot": slot,
		"remain": _hook_windup(slot),
		"dir": dir,
		"target_id": lock_id,
	}


func _pick_hook_pull(
	body: KnightBody,
	roster: Array[KnightBody],
	dir: Vector2,
	pillars_on: bool,
	posts_on: bool
) -> KnightBody:
	var half_rad := deg_to_rad(PinballConstants.HOOK_PULL_FAN_DEG * 0.5)
	var max_range := PinballConstants.HOOK_PULL_RANGE
	var best: KnightBody = null
	var best_dist := INF
	for other in roster:
		if not other.in_play or other.id == body.id or other.team == body.team or other.invincible_remain > 0.0:
			continue
		var delta := other.pos - body.pos
		var dist := delta.length()
		if dist > max_range + other.radius or dist < PinballConstants.EPS:
			continue
		var angle := absf(dir.angle_to(delta))
		var body_ang := asin(clampf(other.radius / maxf(dist, other.radius), 0.0, 1.0))
		if angle > half_rad + body_ang:
			continue
		if ArenaPhysics.segment_blocked(body.pos, other.pos, pillars_on, posts_on):
			continue
		if dist < best_dist:
			best_dist = dist
			best = other
	return best


func _resolve_locked_target(
	body: KnightBody,
	roster: Array[KnightBody],
	lock_id: int,
	pillars_on: bool,
	posts_on: bool
) -> KnightBody:
	if lock_id < 0:
		return null
	for other in roster:
		if other.id == lock_id:
			if not other.in_play or other.team == body.team or other.invincible_remain > 0.0:
				return null
			if ArenaPhysics.segment_blocked(body.pos, other.pos, pillars_on, posts_on):
				return null
			return other
	return null


func _resolve_hook(
	body: KnightBody,
	roster: Array[KnightBody],
	lock_id: int,
	dir: Vector2,
	pillars_on: bool,
	posts_on: bool
) -> Array[Dictionary]:
	var target := _resolve_locked_target(body, roster, lock_id, pillars_on, posts_on)
	if target == null:
		target = _pick_hook_pull(body, roster, dir, pillars_on, posts_on)
	if target == null:
		cds[0] = minf(cds[0], PinballConstants.HOOK_PULL_MISS_CD)
		_fx_events.append({
			"kind": "hook_miss",
			"owner_id": body.id,
			"team": body.team,
			"pos": body.pos,
			"end_pos": body.pos + dir * PinballConstants.HOOK_PULL_RANGE,
			"dir": dir,
		})
		return []

	_cancel_brake()
	_clear_yank(roster)
	var hits: Array[Dictionary] = []
	var path_dist := target.pos.distance_to(_pull_origin)
	var is_far := path_dist >= PinballConstants.HOOK_PULL_RANGE * PinballConstants.HOOK_PULL_FAR_RATIO
	var raw_dmg := PinballConstants.HOOK_PULL_FAR_DAMAGE if is_far else PinballConstants.HOOK_PULL_DAMAGE
	var dmg := CombatDamage.apply_skill_damage(target, body, raw_dmg)
	if not dmg.is_empty():
		dmg["tag"] = "★ 远距神钩!" if is_far else ""
		hits.append(dmg)

	var link_dir := (target.pos - body.pos).normalized() if target.pos.distance_to(body.pos) > PinballConstants.EPS else dir
	body.facing = link_dir
	_fx_events.append({
		"kind": "hook_latch",
		"owner_id": body.id,
		"target_id": target.id,
		"team": body.team,
		"pos": body.pos,
		"target_pos": target.pos,
		"dir": link_dir,
		"far_snipe": is_far,
	})

	var landing_dist := body.radius + target.radius + PinballConstants.HOOK_PULL_FRONT_GAP
	if target.hp <= 0.0 or not target.in_play:
		return hits
	if target.pos.distance_to(body.pos) <= landing_dist + 0.14:
		_settle_yanked_target(body, target, link_dir)
		return hits

	yank = {
		"target_id": target.id,
		"remain": PinballConstants.HOOK_PULL_MAX_SEC,
		"dir": link_dir,
	}
	_apply_hook_yank(body, roster, 0.0, pillars_on, posts_on)
	return hits


func _settle_yanked_target(body: KnightBody, target: KnightBody, front_dir: Vector2) -> void:
	target.hook_yank_remain = 0.0
	target.vel = -front_dir * 0.45
	target.pin_remain = maxf(target.pin_remain, PinballConstants.HOOK_PULL_ARRIVE_HOLD_SEC)
	target.pin_pos = target.pos
	body.open_active_ram()
	body.spear_cd_remain = 0.0
	_fx_events.append({
		"kind": "hook_arrive",
		"owner_id": body.id,
		"team": body.team,
		"pos": (body.pos + target.pos) * 0.5,
		"dir": front_dir,
	})


func _apply_hook_yank(
	body: KnightBody,
	roster: Array[KnightBody],
	step: float,
	pillars_on: bool,
	posts_on: bool
) -> void:
	if yank.is_empty():
		return
	yank["remain"] = float(yank["remain"]) - step
	var tid: int = yank["target_id"]
	var target: KnightBody = null
	for other in roster:
		if other.id == tid:
			target = other
			break
	if target == null or not target.in_play:
		if target != null:
			target.hook_yank_remain = 0.0
		yank.clear()
		return

	var fallback_dir: Vector2 = yank["dir"]
	var front_dir: Vector2 = body.facing.normalized() if body.facing.length_squared() > PinballConstants.EPS else fallback_dir
	yank["dir"] = front_dir
	var landing_dist := body.radius + target.radius + PinballConstants.HOOK_PULL_FRONT_GAP
	var anchor := body.pos + front_dir * landing_dist
	var to_anchor := anchor - target.pos
	var dist_to_anchor := to_anchor.length()
	var center_dist := target.pos.distance_to(body.pos)
	var arrive_step := PinballConstants.HOOK_PULL_SPEED * maxf(step, 1.0 / 60.0) * 0.85 + 0.14

	if dist_to_anchor <= arrive_step or center_dist <= landing_dist + 0.08 or float(yank["remain"]) <= TIME_EPS:
		if dist_to_anchor <= arrive_step + 0.35 and not ArenaPhysics.segment_blocked(target.pos, anchor, pillars_on, posts_on):
			target.pos = anchor
			ArenaPhysics.resolve_arena_obstacles(target, pillars_on, posts_on)
		_settle_yanked_target(body, target, front_dir)
		yank.clear()
		return

	target.pin_remain = 0.0
	target.vel = (to_anchor / dist_to_anchor) * PinballConstants.HOOK_PULL_SPEED
	target.allow_over_cap = true
	target.hook_yank_remain = maxf(0.08, float(yank["remain"]) + 0.04)

	if effect.is_empty() and not brake_armed:
		var b_spd := body.speed()
		if b_spd > PinballConstants.HOOK_PULL_CASTER_BRACE_CAP:
			body.vel *= (PinballConstants.HOOK_PULL_CASTER_BRACE_CAP / b_spd)


func _pick_fan_enemies(body: KnightBody, roster: Array[KnightBody], dir: Vector2, half_rad: float, reach: float, body_pad: float) -> Array[KnightBody]:
	var out: Array[KnightBody] = []
	for other in roster:
		if not other.in_play or other.id == body.id or other.team == body.team or other.invincible_remain > 0.0:
			continue
		var delta := other.pos - body.pos
		var dist := delta.length()
		if dist > reach + other.radius * 0.5 + body_pad:
			continue
		if dist > PinballConstants.EPS:
			var ang := absf(dir.angle_to(delta))
			var body_ang := asin(clampf((other.radius * 0.65) / maxf(dist, other.radius * 0.65), 0.0, 1.0))
			if ang > half_rad + body_ang:
				continue
		out.append(other)
	out.sort_custom(func(a: KnightBody, b: KnightBody) -> bool:
		return a.pos.distance_squared_to(body.pos) < b.pos.distance_squared_to(body.pos)
	)
	return out


func _steer_stab_dir(body: KnightBody, base_dir: Vector2, reach: float, roster: Array[KnightBody]) -> Vector2:
	var half_rad := deg_to_rad(PinballConstants.HOOK_STAB_FAN_DEG * 0.5)
	var in_cone := _pick_fan_enemies(body, roster, base_dir, half_rad, reach, PinballConstants.HOOK_STAB_BODY_PAD)
	if in_cone.size() >= 2:
		var sum := Vector2.ZERO
		for t in in_cone:
			var d := t.pos - body.pos
			if d.length_squared() > PinballConstants.EPS:
				sum += d.normalized()
		return sum.normalized() if sum.length_squared() > PinballConstants.EPS else base_dir

	var search_range := reach + PinballConstants.HOOK_STAB_BODY_PAD + 0.9
	var max_cos := cos(deg_to_rad(56.0))
	var best: KnightBody = null
	var best_score := INF
	for other in roster:
		if not other.in_play or other.id == body.id or other.team == body.team or other.invincible_remain > 0.0:
			continue
		var delta := other.pos - body.pos
		var dist := delta.length()
		if dist > search_range or dist < 1e-4:
			continue
		var dot := clampf(delta.dot(base_dir) / dist, -1.0, 1.0)
		if dot < max_cos:
			continue
		var ang := acos(dot)
		var score := dist * (1.0 + ang * 1.6)
		if score < best_score:
			best_score = score
			best = other
	if best == null:
		return base_dir
	var base_ang := atan2(base_dir.y, base_dir.x)
	var want_ang := atan2(best.pos.y - body.pos.y, best.pos.x - body.pos.x)
	var delta_ang := PinballConstants.wrap_angle(want_ang - base_ang)
	var max_turn := deg_to_rad(PinballConstants.HOOK_STAB_TRACK_MAX_DEG)
	var final_ang := base_ang + clampf(delta_ang, -max_turn, max_turn)
	return Vector2(cos(final_ang), sin(final_ang))


func _do_stab(
	body: KnightBody,
	step_index: int,
	base_dir: Vector2,
	roster: Array[KnightBody],
	pillars_on: bool,
	posts_on: bool
) -> Dictionary:
	var is_finisher := (step_index == 2)
	var reach := PinballConstants.HOOK_STAB_RANGE + (PinballConstants.HOOK_STAB_FINISHER_BONUS_RANGE if is_finisher else 0.0)
	var dir := _steer_stab_dir(body, base_dir, reach, roster)

	body.facing = dir
	body.pos += dir * PinballConstants.HOOK_STAB_SELF_PUSH
	var target_spd := maxf(body.speed(), PinballConstants.HOOK_STAB_LUNGE_SPEED)
	body.vel = body.vel * 0.35 + dir * (target_spd * 0.65)
	ArenaPhysics.resolve_arena_obstacles(body, pillars_on, posts_on)

	var picked := _pick_fan_enemies(body, roster, dir, deg_to_rad(PinballConstants.HOOK_STAB_FAN_DEG * 0.5), reach, PinballConstants.HOOK_STAB_BODY_PAD)
	var hits: Array[Dictionary] = []
	var raw_dmg := PinballConstants.HOOK_STAB_DAMAGES[clampi(step_index, 0, 2)]
	for target in picked:
		var dmg := CombatDamage.apply_skill_damage(target, body, raw_dmg)
		if not dmg.is_empty():
			hits.append(dmg)
		if not is_finisher:
			target.vel *= PinballConstants.HOOK_STAB_HIT_SLOW_MUL
		else:
			if target.invincible_remain <= 0.0:
				target.stun_remain = maxf(target.stun_remain, PinballConstants.HOOK_STAB_THIRD_STUN)

	var hit_pos := picked[0].pos if not picked.is_empty() else body.pos + dir * reach
	_fx_events.append({
		"kind": "stab_thrust",
		"owner_id": body.id,
		"team": body.team,
		"pos": body.pos,
		"hit_pos": hit_pos,
		"dir": dir,
		"step_index": step_index,
		"hit": not picked.is_empty(),
	})
	return {"hits": hits, "dir": dir}


func _start_dash(body: KnightBody, dir: Vector2) -> void:
	_cancel_brake()
	var spd := PinballConstants.HOOK_SHOVE_DASH_DIST / PinballConstants.HOOK_SHOVE_DASH_TIME
	effect = {
		"kind": "dash",
		"dir": dir,
		"remain_time": PinballConstants.HOOK_SHOVE_DASH_TIME,
		"remain_dist": PinballConstants.HOOK_SHOVE_DASH_DIST,
		"speed": spd,
		"last_pos": body.pos,
	}
	body.vel = dir * spd
	body.facing = dir
	body.allow_over_cap = true
	body.friction_mul = 0.0
	body.suppress_combat = true


func _pop_brake(body: KnightBody, pop_speed: float = PinballConstants.HOOK_BRAKE_POP_SPEED) -> void:
	var dir := CombatDamage.spear_aim_dir(body)
	body.facing = dir
	body.vel = dir * pop_speed
	body.allow_over_cap = true
	body.open_active_ram()
	_fx_events.append({
		"kind": "brake_brand",
		"owner_id": body.id,
		"team": body.team,
		"pos": body.pos,
		"dir": dir,
	})


func _begin_ult_back(body: KnightBody, step_num: int) -> void:
	var spear := CombatDamage.spear_aim_dir(body)
	var back := -spear
	effect = {
		"kind": "ult_back",
		"step": step_num,
		"remain": PinballConstants.HOOK_ULT_STEP_TIME,
		"remain_dist": PinballConstants.HOOK_ULT_STEP_DIST,
		"dir": back,
	}
	_fx_events.append({
		"kind": "ult_stomp",
		"owner_id": body.id,
		"team": body.team,
		"pos": body.pos,
		"dir": spear,
		"step": step_num,
	})


func _begin_ult_charge(body: KnightBody) -> void:
	var spear := CombatDamage.spear_aim_dir(body)
	body.vel = spear * PinballConstants.HOOK_ULT_CHARGE_SPEED0
	body.facing = spear
	body.allow_over_cap = true
	body.friction_mul = 0.0
	body.suppress_combat = true
	effect = {
		"kind": "ult_charge",
		"speed": PinballConstants.HOOK_ULT_CHARGE_SPEED0,
		"dir": spear,
		"hit_cds": {},
		"last_pos": body.pos,
		"stall": 0.0,
	}
	_fx_events.append({
		"kind": "ult_launch",
		"owner_id": body.id,
		"team": body.team,
		"pos": body.pos,
		"dir": spear,
	})


func _finish_ult(body: KnightBody) -> void:
	body.allow_over_cap = false
	body.friction_mul = 1.0
	body.suppress_combat = false
	var cap := body.effective_speed_cap()
	if body.speed() > cap:
		body.vel = body.vel.normalized() * cap


func tick(
	body: KnightBody,
	dt: float,
	roster: Array[KnightBody],
	pillars_on: bool,
	posts_on: bool,
	_fields: ArenaFields = null
) -> Array[Dictionary]:
	var step := maxf(0.0, dt)
	if _buffer_remain > 0.0:
		_buffer_remain = maxf(0.0, _buffer_remain - step)
		if _buffer_remain <= 0.0:
			_buffered_slot = 0

	for i in range(4):
		cds[i] = maxf(0.0, cds[i] - step)

	body.friction_mul = 1.0
	body.suppress_combat = false

	if not body.in_play:
		if is_ult_active():
			_finish_ult(body)
		aiming_slot = 0
		effect.clear()
		_pending_hits.clear()
		_clear_yank(roster)
		_cancel_brake()
		body.active_skill_state = ""
		body.active_skill_progress = 0.0
		return []

	var hits := _pending_hits.duplicate()
	_pending_hits.clear()

	if is_ult_active() and body.skills_blocked():
		_finish_ult(body)
		effect.clear()
		aiming_slot = 0
		_sync_body_state(body)
		return hits

	var kind: String = effect.get("kind", "")
	if kind == "windup":
		effect["remain"] = float(effect["remain"]) - step
		if float(effect["remain"]) <= TIME_EPS:
			var slot: int = effect["slot"]
			var dir: Vector2 = effect["dir"]
			var tid: int = effect["target_id"]
			effect.clear()
			if slot == 1:
				hits.append_array(_resolve_hook(body, roster, tid, dir, pillars_on, posts_on))
			elif slot == 2:
				_cancel_brake()
				var first := _do_stab(body, 0, dir, roster, pillars_on, posts_on)
				hits.append_array(first["hits"])
				effect = {
					"kind": "stab",
					"next_in": PinballConstants.HOOK_STAB_INTERVAL,
					"index": 1,
					"dir": first["dir"],
				}
			elif slot == 3:
				_start_dash(body, dir)
	elif kind == "stab":
		effect["next_in"] = float(effect["next_in"]) - step
		while effect.get("kind", "") == "stab" and float(effect["next_in"]) <= TIME_EPS:
			var idx: int = effect["index"]
			var step_res := _do_stab(body, idx, effect["dir"], roster, pillars_on, posts_on)
			hits.append_array(step_res["hits"])
			effect["dir"] = step_res["dir"]
			idx += 1
			if idx >= 3:
				effect.clear()
				break
			effect["index"] = idx
			effect["next_in"] = float(effect["next_in"]) + PinballConstants.HOOK_STAB_INTERVAL

	if brake_armed:
		brake_remain -= step
		brake_elapsed += step
		if brake_remain <= TIME_EPS:
			_cancel_brake()
			_pop_brake(body)
		else:
			body.friction_mul = PinballConstants.HOOK_BRAKE_FRICTION_MUL

	_apply_hook_yank(body, roster, step, pillars_on, posts_on)

	kind = effect.get("kind", "")
	if kind == "dash":
		var d: Vector2 = effect["dir"]
		var spd: float = effect["speed"]
		body.vel = d * spd
		body.facing = d
		body.allow_over_cap = true
		body.friction_mul = 0.0
		body.suppress_combat = true
	elif kind == "ult_back":
		effect["remain"] = float(effect["remain"]) - step
		var spear := CombatDamage.spear_aim_dir(body)
		body.facing = spear
		body.suppress_combat = true
		body.friction_mul = 0.0
		if float(effect["remain_dist"]) <= PinballConstants.EPS:
			body.vel = Vector2.ZERO
		else:
			var back_spd := PinballConstants.HOOK_ULT_STEP_DIST / PinballConstants.HOOK_ULT_STEP_TIME
			body.vel = effect["dir"] * back_spd
			body.allow_over_cap = true
		if float(effect["remain"]) <= TIME_EPS:
			var next_step: int = int(effect["step"]) + 1
			if next_step <= PinballConstants.HOOK_ULT_STEPS:
				_begin_ult_back(body, next_step)
			else:
				_begin_ult_charge(body)
	elif kind == "ult_charge":
		var want := CombatDamage.spear_aim_dir(body)
		var cur_ang := atan2(body.vel.y, body.vel.x) if body.speed() > PinballConstants.EPS else atan2(want.y, want.x)
		var target_ang := atan2(want.y, want.x)
		var max_turn := deg_to_rad(PinballConstants.HOOK_ULT_TURN_DEG_PER_SEC) * step
		var next_ang := cur_ang + clampf(PinballConstants.wrap_angle(target_ang - cur_ang), -max_turn, max_turn)
		var next_spd := minf(PinballConstants.HOOK_ULT_CHARGE_CAP, float(effect["speed"]) + PinballConstants.HOOK_ULT_CHARGE_ACCEL * step)
		var ndir := Vector2(cos(next_ang), sin(next_ang))
		effect["speed"] = next_spd
		effect["dir"] = ndir
		body.vel = ndir * next_spd
		body.facing = ndir
		body.allow_over_cap = true
		body.friction_mul = 0.0
		body.suppress_combat = true

	_sync_body_state(body)
	return hits


func after_physics(
	body: KnightBody,
	dt: float,
	roster: Array[KnightBody],
	wall_hit: bool,
	_fields: ArenaFields = null
) -> Array[Dictionary]:
	var step := maxf(0.0, dt)
	if not body.in_play:
		if is_ult_active():
			_finish_ult(body)
		effect.clear()
		_clear_yank(roster)
		_cancel_brake()
		body.active_skill_state = ""
		return []

	if not yank.is_empty():
		var tid: int = yank["target_id"]
		var target: KnightBody = null
		for other in roster:
			if other.id == tid:
				target = other
				break
		if target == null or not target.in_play:
			if target != null:
				target.hook_yank_remain = 0.0
			yank.clear()
		else:
			var fallback_dir: Vector2 = yank["dir"]
			var front_dir: Vector2 = body.facing.normalized() if body.facing.length_squared() > PinballConstants.EPS else fallback_dir
			var landing_dist := body.radius + target.radius + PinballConstants.HOOK_PULL_FRONT_GAP
			var anchor := body.pos + front_dir * landing_dist
			if anchor.distance_to(target.pos) <= 0.24 or target.pos.distance_to(body.pos) <= landing_dist + 0.10:
				_settle_yanked_target(body, target, front_dir)
				yank.clear()

	var kind: String = effect.get("kind", "")
	if kind == "ult_back":
		if wall_hit:
			effect["remain_dist"] = 0.0
			body.vel = Vector2.ZERO
		else:
			effect["remain_dist"] = float(effect["remain_dist"]) - (PinballConstants.HOOK_ULT_STEP_DIST / PinballConstants.HOOK_ULT_STEP_TIME) * step
		body.facing = CombatDamage.spear_aim_dir(body)
		_sync_body_state(body)
		return []

	if kind == "ult_charge":
		var charge_hits := _sweep_ult_hits(body, roster, step)
		var out_of_bounds := (
			body.pos.x < -(body.radius + 0.35)
			or body.pos.x > PinballConstants.MAP_WIDTH + body.radius + 0.35
			or body.pos.y < -(body.radius + 0.35)
			or body.pos.y > PinballConstants.MAP_HEIGHT + body.radius + 0.35
		)
		if wall_hit or out_of_bounds or float(effect["stall"]) >= PinballConstants.HOOK_ULT_STALL_ABORT_SEC:
			if wall_hit:
				_fx_events.append({
					"kind": "ult_wall_slam",
					"owner_id": body.id,
					"team": body.team,
					"pos": body.pos + effect["dir"] * (body.radius * 0.9),
					"dir": effect["dir"],
				})
			_finish_ult(body)
			effect.clear()
			_sync_body_state(body)
			return charge_hits
		body.vel = effect["dir"] * float(effect["speed"])
		body.facing = effect["dir"]
		body.allow_over_cap = true
		body.friction_mul = 0.0
		body.suppress_combat = true
		_sync_body_state(body)
		return charge_hits

	if kind == "dash":
		var last_p: Vector2 = effect["last_pos"]
		if body.pos.distance_to(last_p) > 0.03:
			_fx_events.append({
				"kind": "shove_furrow",
				"owner_id": body.id,
				"team": body.team,
				"p0": last_p,
				"p1": body.pos,
				"dir": effect["dir"],
			})
			effect["last_pos"] = body.pos

		var touched: KnightBody = null
		var best_dist := INF
		for other in roster:
			if not other.in_play or other.id == body.id or other.team == body.team:
				continue
			var d := other.pos.distance_to(body.pos)
			if d <= body.radius + other.radius + TOUCH_PAD and d < best_dist:
				best_dist = d
				touched = other
		if touched != null:
			var hits: Array[Dictionary] = []
			var dmg := CombatDamage.apply_skill_damage(touched, body, PinballConstants.HOOK_SHOVE_DAMAGE)
			if not dmg.is_empty():
				hits.append(dmg)
			var dash_dir: Vector2 = effect["dir"]
			touched.vel = dash_dir * PinballConstants.HOOK_SHOVE_HIT_PUSH
			touched.allow_over_cap = true
			body.vel = dash_dir * (float(effect["speed"]) * PinballConstants.HOOK_SHOVE_KEEP_SPEED)
			body.allow_over_cap = true
			body.open_active_ram()
			_fx_events.append({
				"kind": "shove_slam",
				"owner_id": body.id,
				"team": body.team,
				"pos": (body.pos + touched.pos) * 0.5,
				"dir": dash_dir,
			})
			effect.clear()
			_sync_body_state(body)
			return hits

		if wall_hit:
			effect.clear()
			_sync_body_state(body)
			return []
		effect["remain_time"] = float(effect["remain_time"]) - step
		effect["remain_dist"] = float(effect["remain_dist"]) - float(effect["speed"]) * step
		if float(effect["remain_time"]) <= TIME_EPS or float(effect["remain_dist"]) <= PinballConstants.EPS:
			effect.clear()
		_sync_body_state(body)
		return []

	_sync_body_state(body)
	return []


func _sweep_ult_hits(body: KnightBody, roster: Array[KnightBody], step: float) -> Array[Dictionary]:
	var hit_cds: Dictionary = effect["hit_cds"]
	for key in hit_cds.keys():
		var rem: float = float(hit_cds[key]) - step
		if rem <= 0.0:
			hit_cds.erase(key)
		else:
			hit_cds[key] = rem

	var dir: Vector2 = effect["dir"]
	var last_pos: Vector2 = effect["last_pos"]
	var hits: Array[Dictionary] = []
	for other in roster:
		if not other.in_play or other.id == body.id or other.team == body.team:
			continue
		if hit_cds.has(other.id):
			continue
		var reach := body.radius + other.radius + TOUCH_PAD
		var swept := ArenaPhysics._dist_point_to_segment(other.pos, last_pos, body.pos)
		var now_d := other.pos.distance_to(body.pos)
		if swept > reach and now_d > reach:
			continue
		var dmg := CombatDamage.apply_skill_damage(other, body, PinballConstants.HOOK_ULT_DAMAGE, true)
		hit_cds[other.id] = PinballConstants.HOOK_ULT_REHIT_CD
		if not dmg.is_empty():
			dmg["tag"] = "无畏穿刺!"
			hits.append(dmg)
		# Lateral cleave displacement so Hook blasts straight through without rebounding.
		var perp := Vector2(-dir.y, dir.x)
		var side := 1.0 if (other.pos - body.pos).dot(perp) >= 0.0 else -1.0
		var need := body.radius + other.radius + 0.04
		other.pos = body.pos + perp * (side * need)
		other.vel += perp * (side * 6.5)
		_fx_events.append({
			"kind": "ult_cleave",
			"owner_id": body.id,
			"team": body.team,
			"pos": body.pos + dir * 1.05,
			"dir": dir,
			"side": side,
		})

	var moved := body.pos.distance_to(last_pos)
	if moved > 0.03:
		_fx_events.append({
			"kind": "ult_furrow",
			"owner_id": body.id,
			"team": body.team,
			"p0": last_pos,
			"p1": body.pos,
			"dir": dir,
		})
	if moved < 0.02 and float(effect["speed"]) > 1.0:
		effect["stall"] = float(effect["stall"]) + step
	else:
		effect["stall"] = 0.0
	effect["last_pos"] = body.pos
	return hits


func _sync_body_state(body: KnightBody) -> void:
	if brake_armed:
		body.active_skill_state = "brake"
		body.active_skill_progress = clampf(brake_elapsed / maxf(0.01, brake_max), 0.0, 1.0)
	elif not yank.is_empty():
		body.active_skill_state = "hook_yank"
		body.active_skill_progress = 1.0 - clampf(float(yank["remain"]) / PinballConstants.HOOK_PULL_MAX_SEC, 0.0, 1.0)
	elif not effect.is_empty():
		var k: String = effect["kind"]
		body.active_skill_state = k
		if k == "ult_back":
			body.active_skill_progress = float(effect["step"]) / float(PinballConstants.HOOK_ULT_STEPS)
		elif k == "ult_charge":
			body.active_skill_progress = clampf(
				(float(effect["speed"]) - PinballConstants.HOOK_ULT_CHARGE_SPEED0)
				/ maxf(0.1, PinballConstants.HOOK_ULT_CHARGE_CAP - PinballConstants.HOOK_ULT_CHARGE_SPEED0),
				0.0,
				1.0
			)
		else:
			body.active_skill_progress = 0.5
	else:
		body.active_skill_state = ""
		body.active_skill_progress = 0.0


func bot_choose_skill(
	body: KnightBody,
	enemy: KnightBody,
	_ally: KnightBody,
	_roster: Array[KnightBody],
	pillars_on: bool,
	posts_on: bool,
	_fields: ArenaFields,
	rng: RandomNumberGenerator
) -> Dictionary:
	if enemy == null:
		return {}
	var e_vec := enemy.pos - body.pos
	var e_dist := e_vec.length()
	var e_dir := e_vec.normalized() if e_dist > PinballConstants.EPS else body.facing
	if body.ult_energy >= PinballConstants.HOOK_ULT_COST and e_dist <= 15.0 and rng.randf() < 0.72:
		return {"slot": 5, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[1] <= 0.0 and e_dist <= PinballConstants.HOOK_STAB_RANGE + 0.85:
		return {"slot": 2, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[0] <= 0.0 and e_dist >= 2.8 and e_dist <= PinballConstants.HOOK_PULL_RANGE - 0.6 and not ArenaPhysics.segment_blocked(body.pos, enemy.pos, pillars_on, posts_on):
		return {"slot": 1, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[2] <= 0.0 and e_dist >= 2.4 and e_dist <= PinballConstants.HOOK_SHOVE_DASH_DIST + 0.8 and rng.randf() < 0.68:
		return {"slot": 3, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[3] <= 0.0 and not brake_armed and e_dist >= 5.2 and e_dist <= 13.0 and rng.randf() < 0.45:
		return {"slot": 4, "dir": e_dir, "pointer_pos": enemy.pos}
	return {}
