class_name ArcCaster
extends HeroCaster

## Arc (闪弧) hero skill kit (Light archetype):
## 1: 侧闪 (Target Blink Backstab / Free Blink)
## 2: 掠刃 (Reset Spear CD + +22 Lightning Blade Proc)
## 3: 回印 (Lightning Strike + 6s Echo Mark for +28 Spear Detonation)
## 4: 虚影 (2.4s Phasing Thunder Dash + Pass-Through Slash)
## 5: 千雷穿影 (3-Stage Rapid Blink Thunder Strikes)

var _phase_hit_ids: Dictionary = {}
var _phase_elapsed: float = 0.0


func _init() -> void:
	hero_id = "arc"


func reset() -> void:
	super.reset()
	_phase_hit_ids.clear()
	_phase_elapsed = 0.0


func get_aim_preview(
	body: KnightBody,
	roster: Array[KnightBody],
	aim_dir: Vector2,
	_pillars_on: bool,
	_posts_on: bool,
	_pointer_pos: Vector2 = Vector2.ZERO,
	_has_pointer: bool = false,
	_fields: ArenaFields = null
) -> Dictionary:
	if aiming_slot == 0 or not body.in_play:
		return {}
	var dir := resolve_aim_dir(body, true, aim_dir)
	var info := {"slot": aiming_slot, "dir": dir, "has_lock": false}
	match aiming_slot:
		1:
			info["shape"] = "cone"
			info["half_rad"] = deg_to_rad(20.0)
			info["range"] = 6.0
			var targets := pick_enemies_in_cone(body, roster, dir, deg_to_rad(20.0), 6.0, 0.25)
			if not targets.is_empty():
				info["has_lock"] = true
				info["lock_pos"] = targets[0].pos
		2:
			info["shape"] = "arrow"
			info["range"] = 4.0
		3:
			info["shape"] = "circle"
			info["center"] = body.pos
			info["range"] = 5.0
		4:
			info["shape"] = "arrow"
			info["range"] = 6.5
		5:
			info["shape"] = "circle"
			info["center"] = body.pos
			info["range"] = 6.5
	return info


func _handle_active_repress(
	body: KnightBody,
	slot: int,
	_has_aim: bool,
	_aim_vec: Vector2,
	_roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields
) -> bool:
	if slot == 4 and body.phasing_remain > 0.0 and _phase_elapsed >= 0.2:
		body.phasing_remain = 0.0
		body.open_active_ram(0.45)
		return true
	return false


func _release_slot(
	body: KnightBody,
	slot: int,
	has_aim: bool,
	aim_vec: Vector2,
	_has_ptr: bool,
	_ptr_pos: Vector2,
	_roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields
) -> void:
	if slot == 0 or is_hard_busy() or body.skills_blocked():
		return
	if slot != 5 and cds[slot - 1] > PinballConstants.EPS:
		aiming_slot = 0
		return
	if slot == 5 and body.ult_energy + PinballConstants.EPS < PinballConstants.ULT_ENERGY_MAX:
		aiming_slot = 0
		return

	var dir := resolve_aim_dir(body, has_aim, aim_vec)
	body.facing = dir
	body.aim = dir
	body.has_aim = true
	aiming_slot = 0

	if slot == 5:
		body.ult_energy = maxf(0.0, body.ult_energy - PinballConstants.ULT_ENERGY_MAX)
		effect = {"kind": "windup", "slot": 5, "remain": 0.15, "total": 0.15, "dir": dir}
		return

	cds[slot - 1] = _skill_cd(slot)

	match slot:
		1:
			effect = {"kind": "windup", "slot": 1, "remain": 0.15, "total": 0.15, "dir": dir}
		2:
			body.spear_cd_remain = 0.0
			body.arc_graze_remain = 8.0
			if body.speed() < 7.2:
				body.vel = dir * 7.2
			_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.72, 0.46, 1.0), "r": 2.0})
		3:
			effect = {"kind": "windup", "slot": 3, "remain": 0.25, "total": 0.25, "dir": dir}
		4:
			body.phasing_remain = 2.4
			_phase_elapsed = 0.0
			_phase_hit_ids.clear()
			if body.speed() < 6.5:
				body.vel = dir * 6.5
			_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.68, 0.44, 1.0), "r": 2.2})


func _blink_behind(body: KnightBody, target: KnightBody, pillars_on: bool, posts_on: bool) -> void:
	var face := target.facing.normalized() if target.facing.length_squared() > PinballConstants.EPS else Vector2.RIGHT
	var gap := body.radius + target.radius + 0.28
	var p0 := body.pos
	var dest := target.pos - face * gap
	dest.x = clampf(dest.x, body.radius + 0.1, PinballConstants.MAP_WIDTH - body.radius - 0.1)
	dest.y = clampf(dest.y, body.radius + 0.1, PinballConstants.MAP_HEIGHT - body.radius - 0.1)
	body.pos = dest
	ArenaPhysics.resolve_arena_obstacles(body, pillars_on, posts_on)
	var to_t := (target.pos - body.pos).normalized() if target.pos.distance_to(body.pos) > PinballConstants.EPS else face
	body.facing = to_t
	body.aim = to_t
	body.vel = to_t * maxf(body.speed(), 6.5)
	_fx_events.append({"kind": "skill_beam", "p0": p0, "p1": body.pos, "color": Color(0.74, 0.48, 1.0)})


func _execute_ult_strike(body: KnightBody, strike_idx: int, roster: Array[KnightBody], pillars_on: bool, posts_on: bool) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var target := pick_nearest_enemy(body, roster, 6.5)
	if target == null:
		return hits
	_blink_behind(body, target, pillars_on, posts_on)
	var dmg_val := 24.0
	var tag := "千雷穿影!"
	if strike_idx == 2:
		if target.arc_mark_remain > 0.0:
			target.arc_mark_remain = 0.0
			dmg_val += 20.0
			tag = "千雷回印爆!"
		else:
			target.arc_mark_remain = 6.0
			target.arc_mark_owner_id = body.id
	var h := CombatDamage.apply_skill_damage(target, body, dmg_val, true, roster)
	if not h.is_empty():
		h["tag"] = tag
		hits.append(h)
	_fx_events.append({"kind": "ring_pulse", "pos": target.pos, "color": Color(0.78, 0.50, 1.0), "r": 2.4})
	return hits


func tick(
	body: KnightBody,
	dt: float,
	roster: Array[KnightBody],
	pillars_on: bool,
	posts_on: bool,
	_fields: ArenaFields = null
) -> Array[Dictionary]:
	var step := _tick_common_cds(body, dt)
	if not body.in_play:
		effect.clear()
		body.active_skill_state = ""
		return _drain_pending_hits()

	var hits := _drain_pending_hits()

	# Skill 4: Phase pass-through slash
	if body.phasing_remain > 0.0:
		_phase_elapsed += step
		if body.speed() < 6.0:
			var d := body.vel.normalized() if body.speed() > PinballConstants.EPS else body.facing
			body.vel = d * 6.0
		for other in roster:
			if not other.in_play or other.team == body.team or _phase_hit_ids.has(other.id):
				continue
			if other.pos.distance_to(body.pos) <= body.radius + other.radius + 0.18:
				_phase_hit_ids[other.id] = true
				var h := CombatDamage.apply_skill_damage(other, body, 18.0, false, roster)
				if not h.is_empty():
					h["tag"] = "虚影掠斩!"
					hits.append(h)
				body.vel = body.facing * maxf(body.speed(), 7.4)
				body.open_active_ram(0.45)
				_fx_events.append({"kind": "ring_pulse", "pos": other.pos, "color": Color(0.72, 0.48, 1.0), "r": 1.8})

	var kind: String = effect.get("kind", "")
	if kind == "windup":
		effect["remain"] = float(effect["remain"]) - step
		if float(effect["remain"]) <= TIME_EPS:
			var slot: int = int(effect["slot"])
			var dir: Vector2 = effect["dir"]
			effect.clear()
			if slot == 1:
				var targets := pick_enemies_in_cone(body, roster, dir, deg_to_rad(20.0), 6.0, 0.25)
				if not targets.is_empty():
					var t := targets[0]
					_blink_behind(body, t, pillars_on, posts_on)
					body.open_active_ram(0.45)
					body.spear_cd_remain = 0.0
					body.arc_graze_remain = maxf(body.arc_graze_remain, 6.0)
					var h := CombatDamage.apply_skill_damage(t, body, 14.0, false, roster)
					if not h.is_empty():
						h["tag"] = "背刺侧闪!"
						hits.append(h)
				else:
					cds[0] = minf(cds[0], 4.5)
					var p0 := body.pos
					body.pos += dir * 3.2
					ArenaPhysics.resolve_arena_obstacles(body, pillars_on, posts_on)
					body.vel = dir * maxf(body.speed(), 6.8)
					_fx_events.append({"kind": "skill_beam", "p0": p0, "p1": body.pos, "color": Color(0.70, 0.45, 1.0)})
			elif slot == 3:
				var t := pick_nearest_enemy(body, roster, 5.0)
				if t != null:
					var h := CombatDamage.apply_skill_damage(t, body, 14.0, false, roster)
					if not h.is_empty():
						h["tag"] = "雷印!"
						hits.append(h)
					t.arc_mark_remain = 6.0
					t.arc_mark_owner_id = body.id
					_fx_events.append({"kind": "skill_beam", "p0": body.pos, "p1": t.pos, "color": Color(0.84, 0.56, 1.0)})
					_fx_events.append({"kind": "ring_pulse", "pos": t.pos, "color": Color(0.84, 0.56, 1.0), "r": 2.0})
				else:
					cds[2] = minf(cds[2], 3.0)
			elif slot == 5:
				hits.append_array(_execute_ult_strike(body, 0, roster, pillars_on, posts_on))
				effect = {"kind": "ult_strikes", "next_in": 0.18, "index": 1}
	elif kind == "ult_strikes":
		effect["next_in"] = float(effect["next_in"]) - step
		while effect.get("kind", "") == "ult_strikes" and float(effect["next_in"]) <= TIME_EPS:
			var idx: int = int(effect["index"])
			hits.append_array(_execute_ult_strike(body, idx, roster, pillars_on, posts_on))
			idx += 1
			if idx >= 3:
				effect.clear()
				break
			effect["index"] = idx
			effect["next_in"] = float(effect["next_in"]) + 0.18

	if body.phasing_remain > 0.0:
		body.active_skill_state = "arc_phase"
	elif not effect.is_empty():
		body.active_skill_state = effect.get("kind", "")
	else:
		body.active_skill_state = ""
	return hits


func bot_choose_skill(
	body: KnightBody,
	enemy: KnightBody,
	_ally: KnightBody,
	_roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields,
	rng: RandomNumberGenerator
) -> Dictionary:
	if enemy == null:
		return {}
	var e_vec := enemy.pos - body.pos
	var e_dist := e_vec.length()
	var e_dir := e_vec.normalized() if e_dist > PinballConstants.EPS else body.facing
	if body.ult_energy >= PinballConstants.ULT_ENERGY_MAX and e_dist <= 6.2 and rng.randf() < 0.80:
		return {"slot": 5, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[2] <= 0.0 and e_dist <= 4.9 and enemy.arc_mark_remain <= 0.0:
		return {"slot": 3, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[0] <= 0.0 and e_dist >= 2.2 and e_dist <= 5.8:
		return {"slot": 1, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[1] <= 0.0 and e_dist <= 4.5 and body.arc_graze_remain <= 0.0:
		return {"slot": 2, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[3] <= 0.0 and body.phasing_remain <= 0.0 and (body.hp < body.max_hp * 0.55 or e_dist <= 5.5) and rng.randf() < 0.55:
		return {"slot": 4, "dir": e_dir, "pointer_pos": enemy.pos}
	return {}
