class_name WellCaster
extends HeroCaster

## Well (井绳) hero skill kit (Balanced archetype):
## 1: 索爆 (4-Pulse Dual-Center Blast on Self + Stake)
## 2: 易位 (Swap Position with Enemy or Stake)
## 3: 索桩 (Place Physical Rope Stake + Drop Slam)
## 4: 回索 (Tripwire Band Pin between Self & Stake / Whip Cone)
## 5: 天罗蛛网 (Central Stake + 5 Radial Golden Spider Webs)

var _blast: Dictionary = {} # {pulses_left, next_in}


func _init() -> void:
	hero_id = "well"


func reset() -> void:
	super.reset()
	_blast.clear()


func get_aim_preview(
	body: KnightBody,
	_roster: Array[KnightBody],
	aim_dir: Vector2,
	_pillars_on: bool,
	_posts_on: bool,
	pointer_pos: Vector2 = Vector2.ZERO,
	has_pointer: bool = false,
	fields: ArenaFields = null
) -> Dictionary:
	if aiming_slot == 0 or not body.in_play:
		return {}
	var dir := resolve_aim_dir(body, true, aim_dir)
	var info := {"slot": aiming_slot, "dir": dir, "has_lock": false}
	match aiming_slot:
		1:
			info["shape"] = "circle"
			info["center"] = body.pos
			info["range"] = 3.1
		2:
			info["shape"] = "circle"
			info["center"] = body.pos
			info["range"] = 5.8
		3:
			info["shape"] = "circle"
			info["center"] = clamp_place_point(body, 6.0, dir, has_pointer, pointer_pos)
			info["range"] = 2.0
		4:
			var stake := fields.find_owner_stake(body.id) if fields != null else {}
			if not stake.is_empty():
				info["shape"] = "band"
				info["p0"] = body.pos
				info["p1"] = stake["pos"]
				info["half_width"] = 1.05
			else:
				info["shape"] = "cone"
				info["half_rad"] = deg_to_rad(32.5)
				info["range"] = 4.8
		5:
			info["shape"] = "circle"
			info["center"] = clamp_place_point(body, 6.0, dir, has_pointer, pointer_pos)
			info["range"] = 4.0
	return info


func _release_slot(
	body: KnightBody,
	slot: int,
	has_aim: bool,
	aim_vec: Vector2,
	has_ptr: bool,
	ptr_pos: Vector2,
	roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	fields: ArenaFields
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
		var pt := clamp_place_point(body, 6.0, dir, has_ptr, ptr_pos)
		effect = {"kind": "windup", "slot": 5, "remain": 0.25, "total": 0.25, "center": pt, "dir": dir}
		return

	cds[slot - 1] = _skill_cd(slot)

	match slot:
		1:
			effect = {"kind": "windup", "slot": 1, "remain": 0.20, "total": 0.20, "dir": dir}
		2:
			effect = {"kind": "windup", "slot": 2, "remain": 0.25, "total": 0.25, "dir": dir}
		3:
			var pt := clamp_place_point(body, 6.0, dir, has_ptr, ptr_pos)
			effect = {"kind": "windup", "slot": 3, "remain": 0.30, "total": 0.30, "center": pt, "dir": dir}
		4:
			_resolve_reel(body, dir, roster, fields)


func _do_blast_pulse(body: KnightBody, roster: Array[KnightBody], fields: ArenaFields) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var centers: Array[Vector2] = [body.pos]
	if fields != null:
		var stake := fields.find_owner_stake(body.id)
		if not stake.is_empty():
			centers.append(stake["pos"])
	var hit_count: Dictionary = {}
	for c in centers:
		_fx_events.append({"kind": "ring_pulse", "pos": c, "color": Color(0.95, 0.78, 0.30), "r": 3.1})
		for other in pick_enemies_in_radius(body, roster, c, 3.1):
			var prev: int = int(hit_count.get(other.id, 0))
			hit_count[other.id] = prev + 1
			var dmg_val := 14.0 if prev == 0 else 7.0
			var h := CombatDamage.apply_skill_damage(other, body, dmg_val, false, roster)
			if not h.is_empty():
				hits.append(h)
	return hits


func _resolve_reel(body: KnightBody, dir: Vector2, roster: Array[KnightBody], fields: ArenaFields) -> void:
	var stake := fields.find_owner_stake(body.id) if fields != null else {}
	if not stake.is_empty():
		var sp: Vector2 = stake["pos"]
		var picked := pick_enemies_in_band(body, roster, body.pos, sp, 1.05)
		for other in picked:
			var h := CombatDamage.apply_skill_damage(other, body, 22.0, false, roster)
			if not h.is_empty():
				h["tag"] = "绊马回索!"
				_pending_hits.append(h)
			other.vel = Vector2.ZERO
			other.pin_remain = maxf(other.pin_remain, 2.0)
			other.pin_pos = other.pos
		_fx_events.append({"kind": "skill_beam", "p0": body.pos, "p1": sp, "color": Color(0.96, 0.80, 0.30)})
		return

	# Fallback whip cone when no stake on field
	cds[3] = 7.0
	var enemies := pick_enemies_in_cone(body, roster, dir, deg_to_rad(32.5), 4.8, 0.3)
	for other in enemies:
		var h := CombatDamage.apply_skill_damage(other, body, 20.0, false, roster)
		if not h.is_empty():
			h["tag"] = "猎马套索!"
			_pending_hits.append(h)
		var pull := (body.pos - other.pos).normalized() if other.pos.distance_to(body.pos) > PinballConstants.EPS else -dir
		other.pos += pull * minf(1.6, maxf(0.0, other.pos.distance_to(body.pos) - 2.2))
	_fx_events.append({"kind": "skill_cone", "pos": body.pos, "dir": dir, "range": 4.8, "color": Color(0.94, 0.76, 0.32)})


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
		effect.clear()
		_blast.clear()
		body.active_skill_state = ""
		return _drain_pending_hits()

	var hits := _drain_pending_hits()

	if effect.get("kind", "") == "windup":
		effect["remain"] = float(effect["remain"]) - step
		if float(effect["remain"]) <= TIME_EPS:
			var slot: int = int(effect["slot"])
			var center: Vector2 = effect.get("center", body.pos)
			effect.clear()
			if slot == 1:
				hits.append_array(_do_blast_pulse(body, roster, fields))
				_blast = {"pulses_left": 3, "next_in": 0.35}
			elif slot == 2:
				var enemy := pick_nearest_enemy(body, roster, 5.8)
				if enemy != null:
					var old_self := body.pos
					body.pos = enemy.pos
					enemy.pos = old_self
					ArenaPhysics.resolve_arena_obstacles(body, pillars_on, posts_on)
					ArenaPhysics.resolve_arena_obstacles(enemy, pillars_on, posts_on)
					enemy.vel *= 0.5
					var h := CombatDamage.apply_skill_damage(enemy, body, 24.0, false, roster)
					if not h.is_empty():
						h["tag"] = "易位!"
						hits.append(h)
					_fx_events.append({"kind": "skill_beam", "p0": old_self, "p1": body.pos, "color": Color(0.95, 0.78, 0.28)})
				else:
					var stake := fields.find_owner_stake(body.id) if fields != null else {}
					if not stake.is_empty() and body.pos.distance_to(stake["pos"]) <= 12.0:
						cds[1] = 8.0
						var old_p := body.pos
						body.pos = stake["pos"]
						stake["pos"] = old_p
						for other in pick_enemies_in_radius(body, roster, body.pos, 2.4):
							var h := CombatDamage.apply_skill_damage(other, body, 20.0, false, roster)
							if not h.is_empty():
								hits.append(h)
						_fx_events.append({"kind": "skill_beam", "p0": old_p, "p1": body.pos, "color": Color(0.95, 0.78, 0.28)})
					else:
						cds[1] = 2.0
			elif slot == 3:
				if fields != null:
					fields.add_rope_stake(body, center, 0.32, 7.0)
				for other in pick_enemies_in_radius(body, roster, center, 2.0):
					var h := CombatDamage.apply_skill_damage(other, body, 20.0, false, roster)
					if not h.is_empty():
						h["tag"] = "落桩震荡"
						hits.append(h)
					var away := (other.pos - center).normalized() if other.pos.distance_to(center) > PinballConstants.EPS else Vector2.RIGHT
					other.vel = away * 5.5
				_fx_events.append({"kind": "ring_pulse", "pos": center, "color": Color(0.90, 0.72, 0.30), "r": 2.2})
			elif slot == 5:
				if fields != null:
					fields.add_rope_stake(body, center, 0.38, 3.6)
					fields.add_well_web(body, center, 3.6)
				for other in pick_enemies_in_radius(body, roster, center, 4.0):
					var h := CombatDamage.apply_skill_damage(other, body, 24.0, true, roster)
					if not h.is_empty():
						h["tag"] = "天罗蛛网!"
						hits.append(h)
				_fx_events.append({"kind": "ring_pulse", "pos": center, "color": Color(1.0, 0.84, 0.26), "r": 4.2})

	if not _blast.is_empty():
		_blast["next_in"] = float(_blast["next_in"]) - step
		if float(_blast["next_in"]) <= TIME_EPS:
			hits.append_array(_do_blast_pulse(body, roster, fields))
			var left: int = int(_blast["pulses_left"]) - 1
			if left <= 0:
				_blast.clear()
			else:
				_blast["pulses_left"] = left
				_blast["next_in"] = 0.35

	body.active_skill_state = "well_blast" if not _blast.is_empty() else effect.get("kind", "")
	return hits


func bot_choose_skill(
	body: KnightBody,
	enemy: KnightBody,
	_ally: KnightBody,
	_roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	fields: ArenaFields,
	rng: RandomNumberGenerator
) -> Dictionary:
	if enemy == null:
		return {}
	var e_vec := enemy.pos - body.pos
	var e_dist := e_vec.length()
	var e_dir := e_vec.normalized() if e_dist > PinballConstants.EPS else body.facing
	if body.ult_energy >= PinballConstants.ULT_ENERGY_MAX and e_dist <= 6.2 and rng.randf() < 0.78:
		return {"slot": 5, "dir": e_dir, "pointer_pos": enemy.pos}
	var stake := fields.find_owner_stake(body.id) if fields != null else {}
	if cds[2] <= 0.0 and stake.is_empty() and e_dist <= 6.5:
		return {"slot": 3, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[3] <= 0.0:
		if not stake.is_empty() and ArenaPhysics._dist_point_to_segment(enemy.pos, body.pos, stake["pos"]) <= 1.6:
			return {"slot": 4, "dir": e_dir, "pointer_pos": enemy.pos}
		if stake.is_empty() and e_dist <= 4.5:
			return {"slot": 4, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[0] <= 0.0 and (e_dist <= 3.2 or (not stake.is_empty() and enemy.pos.distance_to(stake["pos"]) <= 3.2)):
		return {"slot": 1, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[1] <= 0.0 and e_dist <= 5.6 and rng.randf() < 0.65:
		return {"slot": 2, "dir": e_dir, "pointer_pos": enemy.pos}
	return {}
