class_name NailCaster
extends HeroCaster

## Nail (钉壳) hero skill kit (Heavy archetype):
## 1: 甲垒 (Iron Armor 60% reduction + Heal + Push)
## 2: 刺盾 (Counter Thorn Shield / Thorn Burst Cone)
## 3: 顶冲 (Unstoppable Iron Ram Dash + 0.55s Pin)
## 4: 钉锚 (Cone Iron Anchor Pin 1.25s)
## 5: 铁壁撼地 (Earthshaker AoE 4.2m Pin + Iron Armor)

var _thorn_elapsed: float = 0.0


func _init() -> void:
	hero_id = "nail"


func reset() -> void:
	super.reset()
	_thorn_elapsed = 0.0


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
			info["shape"] = "circle"
			info["center"] = body.pos
			info["range"] = 2.6
		2:
			info["shape"] = "cone"
			info["half_rad"] = deg_to_rad(42.5)
			info["range"] = 3.8
		3:
			info["shape"] = "lane"
			info["range"] = 3.75 if body.damage_taken_mul_remain > 0.0 else 3.0
		4:
			info["shape"] = "cone"
			info["half_rad"] = deg_to_rad(22.5)
			info["range"] = 5.0
		5:
			info["shape"] = "circle"
			info["center"] = body.pos
			info["range"] = 4.2
	return info


func _handle_active_repress(
	body: KnightBody,
	slot: int,
	has_aim: bool,
	aim_vec: Vector2,
	roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields
) -> bool:
	if slot == 2 and body.thorn_remain > 0.0 and _thorn_elapsed >= 0.25:
		_fire_thorn_burst(body, resolve_aim_dir(body, has_aim, aim_vec), roster)
		return true
	return false


func _fire_thorn_burst(body: KnightBody, dir: Vector2, roster: Array[KnightBody]) -> void:
	body.thorn_remain = 0.0
	for other in pick_enemies_in_cone(body, roster, dir, deg_to_rad(42.5), 3.8, 0.3):
		var h := CombatDamage.apply_skill_damage(other, body, 26.0, false, roster)
		if not h.is_empty():
			h["tag"] = "刺盾爆发!"
			_pending_hits.append(h)
		var push := (other.pos - body.pos).normalized() if other.pos.distance_to(body.pos) > PinballConstants.EPS else dir
		other.vel = push * 7.5
	_fx_events.append({"kind": "skill_cone", "pos": body.pos, "dir": dir, "range": 3.8, "color": Color(0.92, 0.62, 0.28)})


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
		effect = {"kind": "windup", "slot": 5, "remain": 0.25, "total": 0.25, "dir": dir}
		return

	cds[slot - 1] = _skill_cd(slot)

	match slot:
		1:
			body.apply_damage_reduction(0.40, 3.5)
			var healed := body.heal_hp(28.0)
			if healed > 0.5:
				_fx_events.append({"kind": "heal_pulse", "pos": body.pos, "amount": healed})
			for other in pick_enemies_in_radius(body, roster, body.pos, 2.6):
				var push := (other.pos - body.pos).normalized() if other.pos.distance_to(body.pos) > PinballConstants.EPS else dir
				other.vel = push * 4.5
			_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.86, 0.58, 0.24), "r": 2.6})
		2:
			body.thorn_remain = 3.0
			_thorn_elapsed = 0.0
			_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.95, 0.72, 0.26), "r": 2.0})
		3:
			var dist := 3.75 if body.damage_taken_mul_remain > 0.0 else 3.0
			var spd := dist / 0.25
			effect = {
				"kind": "dash",
				"dir": dir,
				"remain_time": 0.25,
				"remain_dist": dist,
				"speed": spd,
				"last_pos": body.pos,
			}
			body.vel = dir * spd
			body.allow_over_cap = true
			body.friction_mul = 0.0
			body.suppress_combat = true
		4:
			effect = {"kind": "windup", "slot": 4, "remain": 0.30, "total": 0.30, "dir": dir}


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
		effect.clear()
		body.active_skill_state = ""
		return _drain_pending_hits()

	var hits := _drain_pending_hits()
	if body.thorn_remain > 0.0:
		_thorn_elapsed += step

	var kind: String = effect.get("kind", "")
	if kind == "windup":
		effect["remain"] = float(effect["remain"]) - step
		if float(effect["remain"]) <= TIME_EPS:
			var slot: int = int(effect["slot"])
			var dir: Vector2 = effect["dir"]
			effect.clear()
			if slot == 4:
				var picked := pick_enemies_in_cone(body, roster, dir, deg_to_rad(22.5), 5.0, 0.3)
				if not picked.is_empty():
					var target := picked[0]
					var h := CombatDamage.apply_skill_damage(target, body, 24.0, false, roster)
					if not h.is_empty():
						h["tag"] = "铁锚定身!"
						hits.append(h)
					target.vel = Vector2.ZERO
					target.pin_remain = maxf(target.pin_remain, 1.25)
					target.pin_pos = target.pos
					_fx_events.append({"kind": "skill_beam", "p0": body.pos, "p1": target.pos, "color": Color(0.84, 0.56, 0.24)})
					_fx_events.append({"kind": "ring_pulse", "pos": target.pos, "color": Color(0.95, 0.68, 0.25), "r": 2.0})
				else:
					cds[3] = minf(cds[3], 6.0)
					_fx_events.append({"kind": "skill_beam", "p0": body.pos, "p1": body.pos + dir * 5.0, "color": Color(0.70, 0.62, 0.50)})
			elif slot == 5:
				body.apply_damage_reduction(0.50, 3.0)
				for other in pick_enemies_in_radius(body, roster, body.pos, 4.2):
					var h := CombatDamage.apply_skill_damage(other, body, 42.0, true, roster)
					if not h.is_empty():
						h["tag"] = "铁壁撼地!"
						hits.append(h)
					var away := (other.pos - body.pos).normalized() if other.pos.distance_to(body.pos) > PinballConstants.EPS else dir
					other.vel = away * 5.5
					other.pin_remain = maxf(other.pin_remain, 1.1)
					other.pin_pos = other.pos
				_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.96, 0.62, 0.18), "r": 4.4})
	elif kind == "dash":
		var d: Vector2 = effect["dir"]
		body.vel = d * float(effect["speed"])
		body.facing = d
		body.allow_over_cap = true
		body.friction_mul = 0.0
		body.suppress_combat = true

	if body.thorn_remain > 0.0:
		body.active_skill_state = "nail_thorn"
	elif body.damage_taken_mul_remain > 0.0:
		body.active_skill_state = "nail_armor"
	else:
		body.active_skill_state = effect.get("kind", "")
	return hits


func after_physics(
	body: KnightBody,
	dt: float,
	roster: Array[KnightBody],
	wall_hit: bool,
	_fields: ArenaFields = null
) -> Array[Dictionary]:
	if not body.in_play or effect.get("kind", "") != "dash":
		return []
	var step := maxf(0.0, dt)
	var touched: KnightBody = null
	var best_d := INF
	for other in roster:
		if not other.in_play or other.id == body.id or other.team == body.team:
			continue
		var d := other.pos.distance_to(body.pos)
		if d <= body.radius + other.radius + TOUCH_PAD and d < best_d:
			best_d = d
			touched = other
	if touched != null:
		var hits: Array[Dictionary] = []
		var h := CombatDamage.apply_skill_damage(touched, body, 26.0, false, roster)
		if not h.is_empty():
			h["tag"] = "铁砧顶冲!"
			hits.append(h)
		touched.vel = Vector2.ZERO
		touched.pin_remain = maxf(touched.pin_remain, 0.55)
		touched.pin_pos = touched.pos
		body.open_active_ram()
		_fx_events.append({"kind": "shove_slam", "pos": (body.pos + touched.pos) * 0.5, "dir": effect["dir"]})
		effect.clear()
		return hits

	if wall_hit:
		effect.clear()
		return []
	effect["remain_time"] = float(effect["remain_time"]) - step
	effect["remain_dist"] = float(effect["remain_dist"]) - float(effect["speed"]) * step
	if float(effect["remain_time"]) <= TIME_EPS or float(effect["remain_dist"]) <= PinballConstants.EPS:
		effect.clear()
	return []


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
	if body.ult_energy >= PinballConstants.ULT_ENERGY_MAX and e_dist <= 4.0 and rng.randf() < 0.80:
		return {"slot": 5, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[0] <= 0.0 and (body.hp < body.max_hp * 0.78 or e_dist <= 3.2):
		return {"slot": 1, "dir": e_dir, "pointer_pos": body.pos}
	if cds[3] <= 0.0 and e_dist <= 4.8:
		return {"slot": 4, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[2] <= 0.0 and e_dist <= 3.8:
		return {"slot": 3, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[1] <= 0.0 and body.thorn_remain <= 0.0 and e_dist <= 4.5 and rng.randf() < 0.65:
		return {"slot": 2, "dir": e_dir, "pointer_pos": enemy.pos}
	return {}
