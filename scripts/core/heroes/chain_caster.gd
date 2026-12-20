class_name ChainCaster
extends HeroCaster

## Chain (链生) hero skill kit:
## 1: 愈链 (Healing / Leech Holy Chain tether)
## 2: 盾脉 (Damage-reduction Leech Tether + Burst Detonation)
## 3: 援勾 (Ally Rescue Pull + Shield / Enemy Tether Yank)
## 4: 扰锋 (AoE Silence & Momentum Break)
## 5: 均血 (HP Equalize + Ally 10% Heal + Guaranteed Enemy Judgment Damage)

var _heal_tether: Dictionary = {} # {target_id, is_ally, remain, accum}
var _leech: Dictionary = {} # {target_id, remain, elapsed, accum}


func _init() -> void:
	hero_id = "chain"


func reset() -> void:
	super.reset()
	_heal_tether.clear()
	_leech.clear()


func get_aim_preview(
	body: KnightBody,
	_roster: Array[KnightBody],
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
			info["half_rad"] = deg_to_rad(25.0)
			info["range"] = 6.0
		2:
			info["shape"] = "circle"
			info["center"] = body.pos
			info["range"] = 5.0
		3:
			info["shape"] = "cone"
			info["half_rad"] = deg_to_rad(55.0)
			info["range"] = 8.0
		4:
			info["shape"] = "circle"
			info["center"] = body.pos
			info["range"] = 5.0
		5:
			info["shape"] = "circle"
			info["center"] = body.pos
			info["range"] = 4.0
	return info


func _handle_active_repress(
	body: KnightBody,
	slot: int,
	_has_aim: bool,
	_aim_vec: Vector2,
	roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields
) -> bool:
	if slot == 2 and not _leech.is_empty() and float(_leech["elapsed"]) >= 0.25:
		_detonate_leech(body, roster)
		return true
	return false


func _handle_active_confirm(
	body: KnightBody,
	_has_aim: bool,
	_aim_vec: Vector2,
	roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields
) -> void:
	if not _leech.is_empty() and float(_leech["elapsed"]) >= 0.25:
		_detonate_leech(body, roster)


func _find_body_in(roster: Array[KnightBody], uid: int) -> KnightBody:
	for b in roster:
		if b.id == uid:
			return b
	return null


func _detonate_leech(body: KnightBody, roster: Array[KnightBody]) -> void:
	if _leech.is_empty():
		return
	var target := _find_body_in(roster, int(_leech["target_id"]))
	_leech.clear()
	body.chain_tether_remain = 0.0
	if target != null and target.in_play:
		var h := CombatDamage.apply_skill_damage(target, body, 24.0, false, roster)
		if not h.is_empty():
			h["tag"] = "盾脉爆裂!"
			_pending_hits.append(h)
		var away := (target.pos - body.pos).normalized() if target.pos.distance_to(body.pos) > PinballConstants.EPS else body.facing
		target.vel = away * 7.2
		body.vel = -away * 4.0
		_fx_events.append({"kind": "ring_pulse", "pos": target.pos, "color": Color(0.35, 0.95, 0.56), "r": 2.4})


func _release_slot(
	body: KnightBody,
	slot: int,
	has_aim: bool,
	aim_vec: Vector2,
	_has_ptr: bool,
	_ptr_pos: Vector2,
	roster: Array[KnightBody],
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
		_resolve_equalize_ult(body, roster)
		return

	cds[slot - 1] = _skill_cd(slot)

	match slot:
		1:
			effect = {"kind": "windup", "slot": 1, "remain": 0.30, "total": 0.30, "dir": dir}
		2:
			var enemy := pick_nearest_enemy(body, roster, 5.0)
			if enemy != null:
				_leech = {"target_id": enemy.id, "remain": 3.0, "elapsed": 0.0, "accum": 0.0}
				body.apply_damage_reduction(0.55, 3.0)
				body.chain_tether_target_id = enemy.id
				body.chain_tether_remain = 3.0
				body.chain_tether_kind = "leech"
				_fx_events.append({"kind": "ring_pulse", "pos": enemy.pos, "color": Color(0.32, 0.92, 0.55), "r": 2.0})
			else:
				# Solo surge & shield fallback (6s CD)
				cds[1] = 6.0
				body.apply_damage_reduction(0.55, 1.8)
				body.grant_shield(45.0, 1.8)
				body.vel = dir * maxf(body.speed(), 6.8)
				_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.45, 0.96, 0.65), "r": 2.2})
		3:
			_resolve_tow(body, dir, roster)
		4:
			effect = {"kind": "windup", "slot": 4, "remain": 0.20, "total": 0.20, "dir": dir}


func _resolve_heal_chain(body: KnightBody, roster: Array[KnightBody]) -> void:
	var ally := pick_weakest_ally(body, roster, 6.2)
	if ally != null and ally.hp < ally.max_hp - 1.0:
		_heal_tether = {"target_id": ally.id, "is_ally": true, "remain": 4.0, "accum": 0.0}
		body.chain_tether_target_id = ally.id
		body.chain_tether_remain = 4.0
		body.chain_tether_kind = "heal"
		if ally.speed() < 5.8:
			ally.vel = ally.facing * 5.8
		_fx_events.append({"kind": "ring_pulse", "pos": ally.pos, "color": Color(0.34, 0.96, 0.54), "r": 2.2})
		return
	var enemy := pick_nearest_enemy(body, roster, 6.0)
	if enemy != null:
		_heal_tether = {"target_id": enemy.id, "is_ally": false, "remain": 4.0, "accum": 0.0}
		body.chain_tether_target_id = enemy.id
		body.chain_tether_remain = 4.0
		body.chain_tether_kind = "leech"
		_fx_events.append({"kind": "ring_pulse", "pos": enemy.pos, "color": Color(0.92, 0.84, 0.26), "r": 2.0})
	else:
		body.heal_hp(28.0)
		_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.34, 0.96, 0.54), "r": 2.0})


func _resolve_tow(body: KnightBody, dir: Vector2, roster: Array[KnightBody]) -> void:
	var half_rad := deg_to_rad(55.0)
	# Check ally in cone first
	var best_ally: KnightBody = null
	var best_ad := INF
	for other in roster:
		if not other.in_play or other.id == body.id or other.team != body.team:
			continue
		var delta := other.pos - body.pos
		var d := delta.length()
		if d <= 8.0 and d > PinballConstants.EPS and absf(dir.angle_to(delta)) <= half_rad:
			if d < best_ad:
				best_ad = d
				best_ally = other
	if best_ally != null:
		var pull_dir := (body.pos - best_ally.pos).normalized()
		best_ally.pos += pull_dir * minf(2.2, maxf(0.0, best_ad - 2.2))
		best_ally.grant_shield(55.0, 2.2)
		best_ally.apply_damage_reduction(0.65, 1.8)
		_fx_events.append({"kind": "skill_beam", "p0": body.pos, "p1": best_ally.pos, "color": Color(0.35, 0.96, 0.58)})
		_fx_events.append({"kind": "ring_pulse", "pos": best_ally.pos, "color": Color(0.35, 0.96, 0.58), "r": 2.2})
		return

	# Check enemy in cone
	var enemies := pick_enemies_in_cone(body, roster, dir, half_rad, 8.0, 0.3)
	if not enemies.is_empty():
		var enemy := enemies[0]
		var h := CombatDamage.apply_skill_damage(enemy, body, 26.0, false, roster)
		if not h.is_empty():
			h["tag"] = "援勾栓锁"
			_pending_hits.append(h)
		var pull_dir := (body.pos - enemy.pos).normalized() if enemy.pos.distance_to(body.pos) > PinballConstants.EPS else -dir
		enemy.vel = pull_dir * 7.2
		enemy.apply_slow(0.65, 2.2)
		_fx_events.append({"kind": "skill_beam", "p0": body.pos, "p1": enemy.pos, "color": Color(0.95, 0.82, 0.25)})
		return

	cds[2] = 2.0
	_fx_events.append({"kind": "skill_beam", "p0": body.pos, "p1": body.pos + dir * 7.0, "color": Color(0.70, 0.90, 0.70)})


func _resolve_equalize_ult(body: KnightBody, roster: Array[KnightBody]) -> void:
	var allies: Array[KnightBody] = [body]
	var enemies: Array[KnightBody] = []
	for other in roster:
		if not other.in_play or other.id == body.id:
			continue
		if other.pos.distance_to(body.pos) <= 4.0 + other.radius * 0.5:
			if other.team == body.team:
				allies.append(other)
			elif other.invincible_remain <= 0.0:
				enemies.append(other)

	var ratio_sum := 0.0
	var count := allies.size() + enemies.size()
	for a in allies:
		ratio_sum += a.hp / maxf(1.0, a.max_hp)
	for e in enemies:
		ratio_sum += e.hp / maxf(1.0, e.max_hp)
	var avg_ratio := ratio_sum / float(maxi(1, count))

	for a in allies:
		var target_hp := maxf(a.hp, (avg_ratio + 0.10) * a.max_hp)
		var healed := a.heal_hp(target_hp - a.hp)
		if healed > 0.5:
			_fx_events.append({"kind": "heal_pulse", "pos": a.pos, "amount": healed})

	for e in enemies:
		var eq_drop := maxf(0.0, e.hp - avg_ratio * e.max_hp)
		var dmg_val := clampf(maxf(eq_drop, 42.0), 42.0, 90.0)
		var h := CombatDamage.apply_skill_damage(e, body, dmg_val, true, roster)
		if not h.is_empty():
			h["tag"] = "圣链均血!"
			_pending_hits.append(h)

	_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.45, 1.0, 0.62), "r": 4.2})


func tick(
	body: KnightBody,
	dt: float,
	roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields = null
) -> Array[Dictionary]:
	var step := _tick_common_cds(body, dt)
	if not body.in_play:
		_heal_tether.clear()
		_leech.clear()
		effect.clear()
		body.chain_tether_remain = 0.0
		body.active_skill_state = ""
		return _drain_pending_hits()

	var hits := _drain_pending_hits()

	if effect.get("kind", "") == "windup":
		effect["remain"] = float(effect["remain"]) - step
		if float(effect["remain"]) <= TIME_EPS:
			var slot: int = int(effect["slot"])
			effect.clear()
			if slot == 1:
				_resolve_heal_chain(body, roster)
			elif slot == 4:
				for other in pick_enemies_in_radius(body, roster, body.pos, 5.0):
					var h := CombatDamage.apply_skill_damage(other, body, 28.0, false, roster)
					if not h.is_empty():
						h["tag"] = "沉默扰锋!"
						hits.append(h)
					other.vel = other.facing * other.floor_speed
					other.silence_remain = maxf(other.silence_remain, 2.5)
					other.apply_slow(0.65, 2.5)
				_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.95, 0.85, 0.32), "r": 5.0})

	# Active Skill 1 tether
	if not _heal_tether.is_empty():
		_heal_tether["remain"] = float(_heal_tether["remain"]) - step
		var target := _find_body_in(roster, int(_heal_tether["target_id"]))
		if target == null or not target.in_play or target.pos.distance_to(body.pos) > 7.5 or float(_heal_tether["remain"]) <= 0.0:
			_heal_tether.clear()
		else:
			body.chain_tether_target_id = target.id
			body.chain_tether_remain = maxf(0.1, float(_heal_tether["remain"]))
			if _heal_tether["is_ally"]:
				target.heal_hp(14.0 * step)
			else:
				var acc: float = float(_heal_tether["accum"]) + 15.0 * step
				if acc >= 5.0:
					var h := CombatDamage.apply_skill_damage(target, body, acc, false, roster)
					if not h.is_empty():
						hits.append(h)
					body.heal_hp(acc * 0.5)
					acc = 0.0
				_heal_tether["accum"] = acc

	# Active Skill 2 leech
	if not _leech.is_empty():
		_leech["remain"] = float(_leech["remain"]) - step
		_leech["elapsed"] = float(_leech["elapsed"]) + step
		var target := _find_body_in(roster, int(_leech["target_id"]))
		if target == null or not target.in_play or target.pos.distance_to(body.pos) > 6.5:
			_leech.clear()
		else:
			body.chain_tether_target_id = target.id
			body.chain_tether_remain = maxf(0.1, float(_leech["remain"]))
			body.chain_tether_kind = "leech"
			var acc: float = float(_leech["accum"]) + 18.0 * step
			if acc >= 6.0:
				var h := CombatDamage.apply_skill_damage(target, body, acc, false, roster)
				if not h.is_empty():
					hits.append(h)
				body.heal_hp(acc * 0.5)
				acc = 0.0
			_leech["accum"] = acc
			if float(_leech["remain"]) <= 0.0:
				_detonate_leech(body, roster)
				hits.append_array(_drain_pending_hits())

	body.active_skill_state = "chain_leech" if not _leech.is_empty() else (effect.get("kind", ""))
	return hits


func bot_choose_skill(
	body: KnightBody,
	enemy: KnightBody,
	ally: KnightBody,
	_roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields,
	rng: RandomNumberGenerator
) -> Dictionary:
	if ally != null and ally.in_play and ally.hp < ally.max_hp * 0.72:
		var ad := body.pos.distance_to(ally.pos)
		var adir := (ally.pos - body.pos).normalized() if ad > PinballConstants.EPS else body.facing
		if cds[2] <= 0.0 and ad <= 7.8 and ally.hp < ally.max_hp * 0.45:
			return {"slot": 3, "dir": adir, "pointer_pos": ally.pos}
		if cds[0] <= 0.0 and ad <= 6.0:
			return {"slot": 1, "dir": adir, "pointer_pos": ally.pos}
	if enemy == null:
		return {}
	var e_vec := enemy.pos - body.pos
	var e_dist := e_vec.length()
	var e_dir := e_vec.normalized() if e_dist > PinballConstants.EPS else body.facing
	if body.ult_energy >= PinballConstants.ULT_ENERGY_MAX and e_dist <= 4.0 and rng.randf() < 0.80:
		return {"slot": 5, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[3] <= 0.0 and e_dist <= 4.8:
		return {"slot": 4, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[1] <= 0.0 and _leech.is_empty() and e_dist <= 4.8:
		return {"slot": 2, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[2] <= 0.0 and e_dist <= 7.6 and rng.randf() < 0.65:
		return {"slot": 3, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[0] <= 0.0 and e_dist <= 5.8:
		return {"slot": 1, "dir": e_dir, "pointer_pos": enemy.pos}
	return {}
