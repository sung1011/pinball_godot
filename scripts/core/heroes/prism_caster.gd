class_name PrismCaster
extends HeroCaster

## Prism (折星) hero skill kit (Arcane archetype):
## 1: 飞梭 (Bouncing Crystal Shuttle - up to 2 mirror reflections off walls/pillars/boards)
## 2: 锁舵 (7m Rudder-Lock Dart: 16 dmg + 1.5s steer lock)
## 3: 斜板 (3.6m Physical Elastic Bounce Board: x1.25 mirror bounce for knights & shuttles)
## 4: 弹壁 (Crystal Prism Charge: instant 2 Star-Prism stacks + 30 Shield; also triggers passively on wall bounce)
## 5: 星轨狂飙 (3.5s 10.8-speed Star Comet: pierces enemies for 32 dmg, wall-bounces auto-aim nearest foe!)


func _init() -> void:
	hero_id = "prism"


func _board_segment(body: KnightBody, dir: Vector2, has_ptr: bool, ptr_pos: Vector2) -> Dictionary:
	var center := body.pos + dir * 2.35
	if has_ptr:
		var d := ptr_pos - body.pos
		var dist := d.length()
		if dist > PinballConstants.EPS:
			center = body.pos + (d / dist) * clampf(dist, 1.85, 5.5)
	var perp := Vector2(-dir.y, dir.x)
	var half := 1.8
	return {"p0": center - perp * half, "p1": center + perp * half, "normal": dir}


func get_aim_preview(
	body: KnightBody,
	_roster: Array[KnightBody],
	aim_dir: Vector2,
	_pillars_on: bool,
	_posts_on: bool,
	pointer_pos: Vector2 = Vector2.ZERO,
	has_pointer: bool = false,
	_fields: ArenaFields = null
) -> Dictionary:
	if aiming_slot == 0 or not body.in_play:
		return {}
	var dir := resolve_aim_dir(body, true, aim_dir)
	var info := {"slot": aiming_slot, "dir": dir, "has_lock": false}
	match aiming_slot:
		1:
			info["shape"] = "lane"
			info["range"] = 9.2
		2:
			info["shape"] = "lane"
			info["range"] = 7.0
		3:
			var seg := _board_segment(body, dir, has_pointer, pointer_pos)
			info["shape"] = "band"
			info["p0"] = seg["p0"]
			info["p1"] = seg["p1"]
			info["half_width"] = 0.28
		4:
			info["shape"] = "circle"
			info["center"] = body.pos
			info["range"] = 2.2
		5:
			info["shape"] = "ult_arrow"
			info["range"] = 8.5
	return info


func _release_slot(
	body: KnightBody,
	slot: int,
	has_aim: bool,
	aim_vec: Vector2,
	has_ptr: bool,
	ptr_pos: Vector2,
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
		effect = {"kind": "windup", "slot": 5, "remain": 0.10, "total": 0.10, "dir": dir}
		return

	cds[slot - 1] = _skill_cd(slot)

	match slot:
		1:
			effect = {"kind": "windup", "slot": 1, "remain": 0.10, "total": 0.10, "dir": dir}
		2:
			effect = {"kind": "windup", "slot": 2, "remain": 0.10, "total": 0.10, "dir": dir}
		3:
			var seg := _board_segment(body, dir, has_ptr, ptr_pos)
			effect = {"kind": "windup", "slot": 3, "remain": 0.14, "total": 0.14, "dir": dir, "seg": seg}
		4:
			body.prism_stacks = 2
			body.prism_stack_remain = 4.5
			body.grant_shield(30.0, 2.5)
			_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.88, 0.44, 1.0), "r": 2.4})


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
			var seg: Dictionary = effect.get("seg", {})
			effect.clear()
			if slot == 1 and fields != null:
				var mul := 1.0 + 0.30 * float(body.prism_stacks)
				body.prism_stacks = 0
				body.prism_stack_remain = 0.0
				fields.add_prism_shuttle(body, body.pos + dir * 0.8, dir, 22.0 * mul, 2)
			elif slot == 2:
				var p0 := body.pos
				var p1 := body.pos + dir * 7.0
				var picked := pick_enemies_in_band(body, roster, p0, p1, 0.65)
				if not picked.is_empty():
					var target := picked[0]
					var h := CombatDamage.apply_skill_damage(target, body, 16.0, false, roster)
					if not h.is_empty():
						h["tag"] = "锁舵!"
						hits.append(h)
					target.steer_lock_remain = maxf(target.steer_lock_remain, 1.5)
					_fx_events.append({"kind": "skill_beam", "p0": p0, "p1": target.pos, "color": Color(0.88, 0.44, 1.0)})
				else:
					_fx_events.append({"kind": "skill_beam", "p0": p0, "p1": p1, "color": Color(0.75, 0.48, 0.90)})
			elif slot == 3 and fields != null:
				fields.add_prism_board(body, seg["p0"], seg["p1"], seg["normal"], 0.24, 4.5)
				_fx_events.append({"kind": "skill_beam", "p0": seg["p0"], "p1": seg["p1"], "color": Color(0.90, 0.48, 1.0)})
			elif slot == 5:
				effect = {
					"kind": "ult_comet",
					"remain": 3.5,
					"dir": dir,
					"hit_cds": {},
				}
				body.vel = dir * 10.8
				body.phasing_remain = maxf(body.phasing_remain, 3.5)
				body.allow_over_cap = true
				body.friction_mul = 0.0
				body.suppress_combat = true
				_fx_events.append({"kind": "ult_launch", "owner_id": body.id, "team": body.team, "pos": body.pos, "dir": dir})
	elif kind == "ult_comet":
		effect["remain"] = float(effect["remain"]) - step
		var hit_cds: Dictionary = effect["hit_cds"]
		for k in hit_cds.keys():
			var r: float = float(hit_cds[k]) - step
			if r <= 0.0:
				hit_cds.erase(k)
			else:
				hit_cds[k] = r
		var d: Vector2 = effect["dir"]
		body.vel = d * 10.8
		body.facing = d
		body.phasing_remain = maxf(body.phasing_remain, 0.15)
		body.allow_over_cap = true
		body.friction_mul = 0.0
		body.suppress_combat = true

		for enemy in roster:
			if not enemy.in_play or enemy.team == body.team or enemy.invincible_remain > 0.0 or hit_cds.has(enemy.id):
				continue
			if enemy.pos.distance_to(body.pos) <= 1.18 + enemy.radius:
				hit_cds[enemy.id] = 0.50
				var h := CombatDamage.apply_skill_damage(enemy, body, 32.0, true, roster)
				if not h.is_empty():
					h["tag"] = "星轨贯穿!"
					hits.append(h)
				_fx_events.append({"kind": "ring_pulse", "pos": enemy.pos, "color": Color(0.92, 0.46, 1.0), "r": 2.2})

		if float(effect["remain"]) <= TIME_EPS:
			effect.clear()
			body.phasing_remain = 0.0
			body.allow_over_cap = false
			body.friction_mul = 1.0
			body.suppress_combat = false

	body.active_skill_state = effect.get("kind", "")
	return hits


func after_physics(
	body: KnightBody,
	_dt: float,
	roster: Array[KnightBody],
	wall_hit: bool,
	_fields: ArenaFields = null
) -> Array[Dictionary]:
	if not body.in_play or effect.get("kind", "") != "ult_comet":
		return []
	if wall_hit:
		# Ricochet auto-aims toward nearest live enemy knight!
		var enemy := pick_nearest_enemy(body, roster, 60.0)
		var prev_dir: Vector2 = effect["dir"]
		var new_dir: Vector2 = body.vel.normalized() if body.speed() > PinballConstants.EPS else -prev_dir
		if enemy != null and enemy.pos.distance_to(body.pos) > PinballConstants.EPS:
			new_dir = (enemy.pos - body.pos).normalized()
		effect["dir"] = new_dir
		body.vel = new_dir * 10.8
		body.facing = new_dir
		_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.94, 0.52, 1.0), "r": 2.4})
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
	if body.ult_energy >= PinballConstants.ULT_ENERGY_MAX and e_dist <= 10.0 and rng.randf() < 0.78:
		return {"slot": 5, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[3] <= 0.0 and body.prism_stacks == 0 and e_dist <= 8.0:
		return {"slot": 4, "dir": e_dir, "pointer_pos": body.pos}
	if cds[0] <= 0.0 and e_dist <= 11.0:
		return {"slot": 1, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[1] <= 0.0 and e_dist <= 6.8:
		return {"slot": 2, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[2] <= 0.0 and e_dist >= 2.2 and e_dist <= 6.5 and rng.randf() < 0.60:
		return {"slot": 3, "dir": e_dir, "pointer_pos": (body.pos + enemy.pos) * 0.5}
	return {}
