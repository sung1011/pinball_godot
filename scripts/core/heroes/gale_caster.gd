class_name GaleCaster
extends HeroCaster

## Gale (风镰) hero skill kit (Light archetype):
## 1: 旋镰 (Boomerang Scythe: 22 out / 28 return, catch refunds 25% CD + boost)
## 2: 风轨 (7m Directional Slipstream Lane: 9.6 ally speed + 2x turn, enemy cut 18 dmg)
## 3: 燕返 (Blink-Slash to Active Boomerang for 26 AoE / Evade Dash + Wind Bolt)
## 4: 龙卷 (Wandering Deflecting Cyclone 16 DPS)
## 5: 暴风骑阵 (3.2s Tempest Orbit with 3 Rotating Scythes + 36 Finale Burst)


func _init() -> void:
	hero_id = "gale"


func get_aim_preview(
	body: KnightBody,
	_roster: Array[KnightBody],
	aim_dir: Vector2,
	_pillars_on: bool,
	_posts_on: bool,
	_pointer_pos: Vector2 = Vector2.ZERO,
	_has_pointer: bool = false,
	fields: ArenaFields = null
) -> Dictionary:
	if aiming_slot == 0 or not body.in_play:
		return {}
	var dir := resolve_aim_dir(body, true, aim_dir)
	var info := {"slot": aiming_slot, "dir": dir, "has_lock": false}
	match aiming_slot:
		1:
			info["shape"] = "lane"
			info["range"] = 6.5
		2:
			info["shape"] = "band"
			info["p0"] = body.pos
			info["p1"] = body.pos + dir * 7.0
			info["half_width"] = 1.35
		3:
			var bm := fields.find_owner_boomerang(body.id) if fields != null else {}
			if not bm.is_empty():
				info["shape"] = "circle"
				info["center"] = bm["pos"]
				info["range"] = 2.6
			else:
				info["shape"] = "lane"
				info["range"] = 5.5
		4:
			info["shape"] = "lane"
			info["range"] = 6.5
		5:
			info["shape"] = "circle"
			info["center"] = body.pos
			info["range"] = 4.2
	return info


func _release_slot(
	body: KnightBody,
	slot: int,
	has_aim: bool,
	aim_vec: Vector2,
	_has_ptr: bool,
	_ptr_pos: Vector2,
	roster: Array[KnightBody],
	pillars_on: bool,
	posts_on: bool,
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
		effect = {
			"kind": "ult_orbit",
			"remain": 3.2,
			"angle": 0.0,
			"hit_cds": {},
		}
		body.gale_speed_remain = maxf(body.gale_speed_remain, 3.2)
		body.gale_speed_cap = maxf(body.gale_speed_cap, 9.2)
		_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.28, 0.96, 0.80), "r": 4.2})
		return

	cds[slot - 1] = _skill_cd(slot)

	match slot:
		1:
			effect = {"kind": "windup", "slot": 1, "remain": 0.12, "total": 0.12, "dir": dir}
		2:
			if fields != null:
				fields.add_gale_slipstream(body, body.pos, dir, 7.0, 1.35, 4.0)
			_fx_events.append({"kind": "skill_beam", "p0": body.pos, "p1": body.pos + dir * 7.0, "color": Color(0.32, 0.96, 0.82)})
		3:
			var bm := fields.find_owner_boomerang(body.id) if fields != null else {}
			if not bm.is_empty():
				var p0 := body.pos
				var dest: Vector2 = bm["pos"]
				fields.remove_owner_boomerang(body.id)
				body.pos = dest
				ArenaPhysics.resolve_arena_obstacles(body, pillars_on, posts_on)
				body.vel = dir * maxf(body.speed(), 7.2)
				body.open_active_ram()
				for enemy in pick_enemies_in_radius(body, roster, body.pos, 2.6):
					var h := CombatDamage.apply_skill_damage(enemy, body, 26.0, false, roster)
					if not h.is_empty():
						h["tag"] = "燕返环斩!"
						_pending_hits.append(h)
				_fx_events.append({"kind": "skill_beam", "p0": p0, "p1": body.pos, "color": Color(0.30, 0.96, 0.82)})
				_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.30, 0.96, 0.82), "r": 2.6})
			else:
				var p0 := body.pos
				body.pos += dir * 3.4
				ArenaPhysics.resolve_arena_obstacles(body, pillars_on, posts_on)
				body.vel = dir * maxf(body.speed(), 7.4)
				var p1 := body.pos + dir * 5.5
				for enemy in pick_enemies_in_band(body, roster, body.pos, p1, 0.75):
					var h := CombatDamage.apply_skill_damage(enemy, body, 22.0, false, roster)
					if not h.is_empty():
						h["tag"] = "破风刃"
						_pending_hits.append(h)
				_fx_events.append({"kind": "skill_beam", "p0": p0, "p1": p1, "color": Color(0.36, 0.96, 0.86)})
		4:
			effect = {"kind": "windup", "slot": 4, "remain": 0.15, "total": 0.15, "dir": dir}


func tick(
	body: KnightBody,
	dt: float,
	roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	fields: ArenaFields = null
) -> Array[Dictionary]:
	var step := _tick_common_cds(body, dt)
	if not body.in_play:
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
			if slot == 1 and fields != null:
				fields.add_gale_boomerang(body, body.pos + dir * 0.8, dir)
			elif slot == 4 and fields != null:
				fields.add_gale_cyclone(body, body.pos + dir * 1.4, dir, 2.8)
				_fx_events.append({"kind": "ring_pulse", "pos": body.pos + dir * 1.4, "color": Color(0.32, 0.95, 0.80), "r": 2.2})
	elif kind == "ult_orbit":
		effect["remain"] = float(effect["remain"]) - step
		effect["angle"] = float(effect["angle"]) + 7.2 * step
		var hit_cds: Dictionary = effect["hit_cds"]
		for k in hit_cds.keys():
			var r: float = float(hit_cds[k]) - step
			if r <= 0.0:
				hit_cds.erase(k)
			else:
				hit_cds[k] = r

		var base_ang: float = float(effect["angle"])
		for i in range(3):
			var a := base_ang + TAU * float(i) / 3.0
			var bpos := body.pos + Vector2(cos(a), sin(a)) * 2.85
			for enemy in roster:
				if not enemy.in_play or enemy.team == body.team or enemy.invincible_remain > 0.0 or hit_cds.has(enemy.id):
					continue
				if enemy.pos.distance_to(bpos) <= 0.82 + enemy.radius:
					hit_cds[enemy.id] = 0.55
					var h := CombatDamage.apply_skill_damage(enemy, body, 18.0, true, roster)
					if not h.is_empty():
						h["tag"] = "暴风镰斩!"
						hits.append(h)
					_fx_events.append({"kind": "ring_pulse", "pos": enemy.pos, "color": Color(0.28, 0.98, 0.84), "r": 1.6})

		if float(effect["remain"]) <= TIME_EPS:
			effect.clear()
			for enemy in pick_enemies_in_radius(body, roster, body.pos, 4.2):
				var h := CombatDamage.apply_skill_damage(enemy, body, 36.0, true, roster)
				if not h.is_empty():
					h["tag"] = "暴风终结!"
					hits.append(h)
			_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.30, 1.0, 0.86), "r": 4.4})

	body.active_skill_state = effect.get("kind", "")
	if body.active_skill_state == "ult_orbit":
		body.active_skill_progress = float(effect.get("angle", 0.0))
	return hits


func on_boomerang_caught() -> void:
	cds[0] = maxf(0.0, cds[0] - 7.5 * 0.25)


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
	if body.ult_energy >= PinballConstants.ULT_ENERGY_MAX and e_dist <= 5.5 and rng.randf() < 0.78:
		return {"slot": 5, "dir": e_dir, "pointer_pos": enemy.pos}
	var bm := fields.find_owner_boomerang(body.id) if fields != null else {}
	if cds[2] <= 0.0 and not bm.is_empty() and enemy.pos.distance_to(bm["pos"]) <= 2.7:
		return {"slot": 3, "dir": e_dir, "pointer_pos": bm["pos"]}
	if cds[0] <= 0.0 and e_dist <= 6.8:
		return {"slot": 1, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[3] <= 0.0 and e_dist <= 6.5 and rng.randf() < 0.65:
		return {"slot": 4, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[1] <= 0.0 and e_dist >= 3.0 and e_dist <= 8.5 and rng.randf() < 0.60:
		return {"slot": 2, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[2] <= 0.0 and e_dist <= 5.2 and rng.randf() < 0.50:
		return {"slot": 3, "dir": e_dir, "pointer_pos": enemy.pos}
	return {}
