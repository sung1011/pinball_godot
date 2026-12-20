class_name QuakeCaster
extends HeroCaster

## Quake (震锤) hero skill kit (Heavy archetype):
## 1: 摆锤 (Momentum-Scaled 120° Warhammer Swing without slowing horse)
## 2: 裂地 (6.5m Rock Fissure Wave + Slowing Ground Crack)
## 3: 踏岳 (4.5m Airborne Leap Over Obstacles + 0.6s Stun Slam)
## 4: 怒铠 (War Roar Push + 40 Shield + +18 Armor-Piercing Spear Buff)
## 5: 陨星贯阵 (7.5m Meteor Shove Charge + Mega Quake + Wall Slam Bonus)


func _init() -> void:
	hero_id = "quake"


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
			info["half_rad"] = deg_to_rad(60.0)
			info["range"] = 3.6
		2:
			info["shape"] = "band"
			info["p0"] = body.pos
			info["p1"] = body.pos + dir * 6.5
			info["half_width"] = 0.85
		3:
			info["shape"] = "circle"
			info["center"] = clamp_place_point(body, 4.5, dir, false, Vector2.ZERO)
			info["range"] = 2.8
		4:
			info["shape"] = "circle"
			info["center"] = body.pos
			info["range"] = 2.6
		5:
			info["shape"] = "ult_arrow"
			info["range"] = 7.5
	return info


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
			effect = {"kind": "windup", "slot": 1, "remain": 0.12, "total": 0.12, "dir": dir}
		2:
			effect = {"kind": "windup", "slot": 2, "remain": 0.20, "total": 0.20, "dir": dir}
		3:
			effect = {"kind": "windup", "slot": 3, "remain": 0.10, "total": 0.10, "dir": dir}
		4:
			body.grant_shield(40.0, 3.0)
			body.quake_crush_remain = 4.0
			if body.speed() < 8.0:
				body.vel = dir * 8.0
				body.allow_over_cap = true
			for enemy in pick_enemies_in_radius(body, roster, body.pos, 2.6):
				var h := CombatDamage.apply_skill_damage(enemy, body, 16.0, false, roster)
				if not h.is_empty():
					h["tag"] = "怒铠战吼"
					_pending_hits.append(h)
				var away := (enemy.pos - body.pos).normalized() if enemy.pos.distance_to(body.pos) > PinballConstants.EPS else dir
				enemy.vel = away * 5.0
			_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.98, 0.48, 0.18), "r": 2.8})


func _finish_meteor(body: KnightBody, roster: Array[KnightBody], wall_hit: bool, fields: ArenaFields) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var carried: Array = effect.get("carried", [])
	effect.clear()
	body.friction_mul = 1.0
	body.suppress_combat = false
	body.allow_over_cap = false

	for enemy in pick_enemies_in_radius(body, roster, body.pos, 4.0):
		var dmg := 54.0
		var tag := "陨星巨震!"
		if wall_hit and carried.has(enemy.id):
			dmg += 26.0
			enemy.stun_remain = maxf(enemy.stun_remain, 1.1)
			tag = "碎壁陨星!"
		var h := CombatDamage.apply_skill_damage(enemy, body, dmg, true, roster)
		if not h.is_empty():
			h["tag"] = tag
			hits.append(h)
	if fields != null:
		fields.add_quake_fissure(body, body.pos - Vector2(1.5, 0.0), body.pos + Vector2(1.5, 0.0), 2.5, 0.65, 3.5)
	_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(1.0, 0.36, 0.12), "r": 4.4})
	return hits


func tick(
	body: KnightBody,
	dt: float,
	roster: Array[KnightBody],
	pillars_on: bool,
	posts_on: bool,
	fields: ArenaFields = null
) -> Array[Dictionary]:
	var step := _tick_common_cds(body, dt)
	if not body.in_play:
		body.airborne_height = 0.0
		effect.clear()
		body.active_skill_state = ""
		return _drain_pending_hits()

	var hits := _drain_pending_hits()
	var kind: String = effect.get("kind", "")

	if kind == "windup":
		effect["remain"] = float(effect["remain"]) - step
		if float(effect["remain"]) <= TIME_EPS:
			var slot: int = int(effect["slot"])
			var dir: Vector2 = effect["dir"]
			effect.clear()
			if slot == 1:
				var bonus := minf(20.0, body.speed() * 2.2)
				var dmg := 24.0 + bonus
				for enemy in pick_enemies_in_cone(body, roster, dir, deg_to_rad(60.0), 3.6, 0.4):
					var h := CombatDamage.apply_skill_damage(enemy, body, dmg, false, roster)
					if not h.is_empty():
						h["tag"] = "重锤摆击!" if bonus >= 12.0 else "摆锤"
						hits.append(h)
					var push := (enemy.pos - body.pos).normalized() if enemy.pos.distance_to(body.pos) > PinballConstants.EPS else dir
					enemy.vel = push * 8.5
					enemy.allow_over_cap = true
				_fx_events.append({"kind": "skill_cone", "pos": body.pos, "dir": dir, "range": 3.6, "color": Color(0.98, 0.44, 0.16)})
			elif slot == 2:
				var p0 := body.pos
				var p1 := Vector2(
					clampf(p0.x + dir.x * 6.5, 1.0, PinballConstants.MAP_WIDTH - 1.0),
					clampf(p0.y + dir.y * 6.5, 1.0, PinballConstants.MAP_HEIGHT - 1.0)
				)
				for enemy in pick_enemies_in_band(body, roster, p0, p1, 0.85):
					var h := CombatDamage.apply_skill_damage(enemy, body, 28.0, false, roster)
					if not h.is_empty():
						h["tag"] = "岩裂!"
						hits.append(h)
					enemy.apply_slow(0.55, 1.8)
				if fields != null:
					fields.add_quake_fissure(body, p0, p1, 0.85, 0.55, 2.2)
				_fx_events.append({"kind": "skill_beam", "p0": p0, "p1": p1, "color": Color(0.98, 0.42, 0.14)})
			elif slot == 3:
				var spd := 4.5 / 0.40
				effect = {"kind": "leap", "dir": dir, "remain": 0.40, "total": 0.40, "speed": spd}
				body.vel = dir * spd
				body.allow_over_cap = true
				body.friction_mul = 0.0
				body.suppress_combat = true
			elif slot == 5:
				effect = {
					"kind": "ult_meteor",
					"dir": dir,
					"remain_dist": 7.5,
					"speed": 14.5,
					"carried": [],
				}
				body.vel = dir * 14.5
				body.allow_over_cap = true
				body.friction_mul = 0.0
				body.suppress_combat = true
				_fx_events.append({"kind": "ult_launch", "owner_id": body.id, "team": body.team, "pos": body.pos, "dir": dir})
	elif kind == "leap":
		effect["remain"] = float(effect["remain"]) - step
		var t := 1.0 - clampf(float(effect["remain"]) / maxf(0.01, float(effect["total"])), 0.0, 1.0)
		body.airborne_height = sin(PI * t) * 2.6
		var d: Vector2 = effect["dir"]
		body.vel = d * float(effect["speed"])
		body.facing = d
		body.allow_over_cap = true
		body.friction_mul = 0.0
		body.suppress_combat = true
		if float(effect["remain"]) <= TIME_EPS:
			body.airborne_height = 0.0
			effect.clear()
			ArenaPhysics.resolve_arena_obstacles(body, pillars_on, posts_on)
			body.vel = d * 6.5
			for enemy in pick_enemies_in_radius(body, roster, body.pos, 2.8):
				var h := CombatDamage.apply_skill_damage(enemy, body, 30.0, false, roster)
				if not h.is_empty():
					h["tag"] = "踏岳震晕!"
					hits.append(h)
				enemy.stun_remain = maxf(enemy.stun_remain, 0.6)
			_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(1.0, 0.46, 0.14), "r": 3.0})
	elif kind == "ult_meteor":
		var d: Vector2 = effect["dir"]
		body.vel = d * float(effect["speed"])
		body.facing = d
		body.allow_over_cap = true
		body.friction_mul = 0.0
		body.suppress_combat = true

	body.active_skill_state = effect.get("kind", "")
	return hits


func after_physics(
	body: KnightBody,
	dt: float,
	roster: Array[KnightBody],
	wall_hit: bool,
	fields: ArenaFields = null
) -> Array[Dictionary]:
	if not body.in_play or effect.get("kind", "") != "ult_meteor":
		return []
	var step := maxf(0.0, dt)
	var d: Vector2 = effect["dir"]
	var carried: Array = effect["carried"]
	for other in roster:
		if not other.in_play or other.team == body.team or other.invincible_remain > 0.0:
			continue
		if other.pos.distance_to(body.pos) <= body.radius + other.radius + 0.35:
			if not carried.has(other.id):
				carried.append(other.id)
			other.pos = body.pos + d * (body.radius + other.radius + 0.06)
			other.vel = d * float(effect["speed"])
			other.allow_over_cap = true
	effect["remain_dist"] = float(effect["remain_dist"]) - float(effect["speed"]) * step
	if wall_hit or float(effect["remain_dist"]) <= 0.0:
		return _finish_meteor(body, roster, wall_hit, fields)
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
	if body.ult_energy >= PinballConstants.ULT_ENERGY_MAX and e_dist <= 7.2 and rng.randf() < 0.80:
		return {"slot": 5, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[0] <= 0.0 and e_dist <= 3.7:
		return {"slot": 1, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[1] <= 0.0 and e_dist <= 6.2:
		return {"slot": 2, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[2] <= 0.0 and e_dist >= 2.5 and e_dist <= 5.4 and rng.randf() < 0.70:
		return {"slot": 3, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[3] <= 0.0 and e_dist <= 4.2:
		return {"slot": 4, "dir": e_dir, "pointer_pos": body.pos}
	return {}
