class_name MirrorCaster
extends HeroCaster

## Mirror (镜卫) hero skill kit (Arcane archetype):
## 1: 折光 (2.2s 50% Damage Reduction + Ledger Record + Expiry Splash)
## 2: 反照 (Consume Ledger to Fire Radiant Cone Beam up to 78 dmg)
## 3: 裂镜 (Self-Damage 16 -> +28 Ledger + 34 AoE Splash)
## 4: 镜壁 (3.5m Physical Mirror Wall that Damages Enemies & Credits Ledger)
## 5: 圣镜棱光 (Ally Refract Aura + Non-Consuming Ledger Prism Volley)

var _refract_splash_armed: bool = false


func _init() -> void:
	hero_id = "mirror"


func reset() -> void:
	super.reset()
	_refract_splash_armed = false


func _wall_endpoints(body: KnightBody, dir: Vector2) -> Dictionary:
	var cx := body.pos + dir * 1.95
	var perp := Vector2(-dir.y, dir.x)
	var half := 1.75
	return {"p0": cx - perp * half, "p1": cx + perp * half}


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
			info["range"] = 3.0
		2:
			info["shape"] = "cone"
			info["half_rad"] = deg_to_rad(25.0)
			info["range"] = 5.5
		3:
			info["shape"] = "circle"
			info["center"] = body.pos
			info["range"] = 3.3
		4:
			var seg := _wall_endpoints(body, dir)
			info["shape"] = "band"
			info["p0"] = seg["p0"]
			info["p1"] = seg["p1"]
			info["half_width"] = 0.28
		5:
			info["shape"] = "circle"
			info["center"] = body.pos
			info["range"] = 6.2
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
		body.mirror_ledger = minf(78.0, body.mirror_ledger + 30.0)
		for other in roster:
			if other.in_play and other.team == body.team and other.pos.distance_to(body.pos) <= 4.4:
				other.apply_damage_reduction(0.50, 2.2)
				other.refract_remain = maxf(other.refract_remain, 2.2)
				other.refract_owner_id = body.id
		var dmg_val := minf(68.0, 36.0 + body.mirror_ledger * 0.5)
		for enemy in pick_enemies_in_radius(body, roster, body.pos, 6.2):
			var h := CombatDamage.apply_skill_damage(enemy, body, dmg_val, true, roster)
			if not h.is_empty():
				h["tag"] = "圣镜棱光!"
				_pending_hits.append(h)
			var away := (enemy.pos - body.pos).normalized() if enemy.pos.distance_to(body.pos) > PinballConstants.EPS else dir
			enemy.vel += away * 3.5
			_fx_events.append({"kind": "skill_beam", "p0": body.pos, "p1": enemy.pos, "color": Color(1.0, 0.96, 0.72)})
		_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(1.0, 0.96, 0.70), "r": 6.2})
		return

	cds[slot - 1] = _skill_cd(slot)

	match slot:
		1:
			body.apply_damage_reduction(0.50, 2.2)
			body.refract_remain = 2.2
			body.refract_owner_id = body.id
			body.mirror_ledger = minf(78.0, body.mirror_ledger + 16.0)
			_refract_splash_armed = true
			_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.98, 0.94, 0.72), "r": 2.2})
		2:
			var ledger := body.mirror_ledger
			body.mirror_ledger = 0.0
			var dmg_val := clampf(24.0 + ledger, 24.0, 78.0)
			var targets := pick_enemies_in_cone(body, roster, dir, deg_to_rad(25.0), 5.5, 0.35)
			for enemy in targets:
				var h := CombatDamage.apply_skill_damage(enemy, body, dmg_val, false, roster)
				if not h.is_empty():
					h["tag"] = "满账反照!" if ledger >= 24.0 else "反照"
					_pending_hits.append(h)
			_fx_events.append({"kind": "skill_cone", "pos": body.pos, "dir": dir, "range": 5.5, "color": Color(1.0, 0.95, 0.65)})
		3:
			var safe_floor := body.max_hp * 0.25
			if body.hp > safe_floor + 1.0:
				body.hp = maxf(safe_floor, body.hp - 16.0)
			body.mirror_ledger = minf(78.0, body.mirror_ledger + 28.0)
			for enemy in pick_enemies_in_radius(body, roster, body.pos, 3.3):
				var h := CombatDamage.apply_skill_damage(enemy, body, 34.0, false, roster)
				if not h.is_empty():
					h["tag"] = "裂镜!"
					_pending_hits.append(h)
			_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(1.0, 0.92, 0.56), "r": 3.3})
		4:
			var seg := _wall_endpoints(body, dir)
			if fields != null:
				fields.add_mirror_wall(body, seg["p0"], seg["p1"], 0.22, 3.4)
			_fx_events.append({"kind": "skill_beam", "p0": seg["p0"], "p1": seg["p1"], "color": Color(1.0, 0.96, 0.76)})


func tick(
	body: KnightBody,
	dt: float,
	roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields = null
) -> Array[Dictionary]:
	_tick_common_cds(body, dt)
	if not body.in_play:
		_refract_splash_armed = false
		body.active_skill_state = ""
		return _drain_pending_hits()

	var hits := _drain_pending_hits()

	if _refract_splash_armed and body.refract_remain <= 0.0:
		_refract_splash_armed = false
		for enemy in pick_enemies_in_radius(body, roster, body.pos, 3.0):
			var h := CombatDamage.apply_skill_damage(enemy, body, 18.0, false, roster)
			if not h.is_empty():
				h["tag"] = "折光余爆"
				hits.append(h)
		_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(1.0, 0.94, 0.68), "r": 3.0})

	body.active_skill_state = "mirror_refract" if body.refract_remain > 0.0 else ""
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
	if body.ult_energy >= PinballConstants.ULT_ENERGY_MAX and e_dist <= 6.0 and rng.randf() < 0.78:
		return {"slot": 5, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[1] <= 0.0 and e_dist <= 5.2 and (body.mirror_ledger >= 22.0 or enemy.hp < 45.0):
		return {"slot": 2, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[2] <= 0.0 and e_dist <= 3.3 and body.hp > body.max_hp * 0.40:
		return {"slot": 3, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[0] <= 0.0 and e_dist <= 4.5:
		return {"slot": 1, "dir": e_dir, "pointer_pos": body.pos}
	if cds[3] <= 0.0 and e_dist >= 2.0 and e_dist <= 5.5 and rng.randf() < 0.65:
		return {"slot": 4, "dir": e_dir, "pointer_pos": enemy.pos}
	return {}
