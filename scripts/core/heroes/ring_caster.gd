class_name RingCaster
extends HeroCaster

## Ring (磁环) hero skill kit:
## 1: 辉环 (Magnetic Field aura)
## 2: 斥波 (Repulse Cone + wall-slam bonus)
## 3: 壁行 (Magnetic Wall-Slide & Superconduct Launch)
## 4: 囚环 (Electric Trap Cage)
## 5: 沉磁井 (Gravity Magnet Well + Delayed Blast)

var _field_remain: float = 0.0
var _field_dps_accum: Dictionary = {}
var _slide_active: bool = false
var _slide_remain: float = 0.0
var _slide_elapsed: float = 0.0
var _slide_wall_charged: bool = false
var _impact_remain: float = 0.0
var _impact_charged: bool = false
var _impact_hit_ids: Dictionary = {}


func _init() -> void:
	hero_id = "ring"


func reset() -> void:
	super.reset()
	_field_remain = 0.0
	_field_dps_accum.clear()
	_slide_active = false
	_slide_remain = 0.0
	_slide_elapsed = 0.0
	_slide_wall_charged = false
	_impact_remain = 0.0
	_impact_charged = false
	_impact_hit_ids.clear()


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
			info["shape"] = "circle"
			info["center"] = body.pos
			info["range"] = 3.4
		2:
			info["shape"] = "cone"
			info["half_rad"] = deg_to_rad(35.0)
			info["range"] = 4.0
		3:
			info["shape"] = "arrow"
			info["range"] = 6.0
		4:
			info["shape"] = "circle"
			info["center"] = clamp_place_point(body, 4.0, dir, has_pointer, pointer_pos)
			info["range"] = 2.5
		5:
			info["shape"] = "circle"
			info["center"] = clamp_place_point(body, 6.0, dir, has_pointer, pointer_pos)
			info["range"] = 4.0
	return info


func _handle_active_repress(
	body: KnightBody,
	slot: int,
	has_aim: bool,
	aim_vec: Vector2,
	_roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields
) -> bool:
	if slot == 3 and _slide_active and _slide_elapsed >= 0.25:
		_pop_slide(body, resolve_aim_dir(body, has_aim, aim_vec))
		return true
	return false


func _handle_active_confirm(
	body: KnightBody,
	has_aim: bool,
	aim_vec: Vector2,
	_roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields
) -> void:
	if _slide_active and _slide_elapsed >= 0.25:
		_pop_slide(body, resolve_aim_dir(body, has_aim, aim_vec))


func _pop_slide(body: KnightBody, dir: Vector2) -> void:
	var charged := _slide_wall_charged
	_slide_active = false
	_slide_remain = 0.0
	_slide_elapsed = 0.0
	_slide_wall_charged = false
	var pop_spd := 14.2 if charged else 12.5
	body.facing = dir
	body.vel = dir * pop_spd
	body.allow_over_cap = true
	body.open_active_ram()
	_impact_remain = 0.45
	_impact_charged = charged
	_impact_hit_ids.clear()
	_fx_events.append({
		"kind": "ring_pulse",
		"pos": body.pos,
		"color": Color(0.20, 0.92, 1.0) if charged else Color(0.45, 0.80, 1.0),
		"r": 3.0 if charged else 2.2,
	})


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
		var center := clamp_place_point(body, 6.0, dir, has_ptr, ptr_pos)
		if fields != null:
			fields.add_magnet_well(body, center, 4.0, 3.0)
		_fx_events.append({"kind": "ring_pulse", "pos": center, "color": Color(0.20, 0.86, 1.0), "r": 4.0})
		return

	cds[slot - 1] = _skill_cd(slot)

	match slot:
		1:
			_field_remain = 5.0
			_field_dps_accum.clear()
			body.ring_glow_remain = 5.0
			for other in pick_enemies_in_radius(body, roster, body.pos, 3.4):
				var h := CombatDamage.apply_skill_damage(other, body, 14.0, false, roster)
				if not h.is_empty():
					h["tag"] = "辉环"
					_pending_hits.append(h)
				other.apply_slow(0.82, 0.6)
			_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.24, 0.88, 1.0), "r": 3.4})
		2:
			var picked := pick_enemies_in_cone(body, roster, dir, deg_to_rad(35.0), 4.0, 0.4)
			for other in picked:
				var h := CombatDamage.apply_skill_damage(other, body, 24.0, false, roster)
				if not h.is_empty():
					h["tag"] = "斥波"
					_pending_hits.append(h)
				var push_dir := (other.pos - body.pos).normalized() if other.pos.distance_to(body.pos) > PinballConstants.EPS else dir
				other.vel = push_dir * 9.0
				other.allow_over_cap = true
				other.wall_slam_remain = 0.45
				other.wall_slam_owner_id = body.id
			_fx_events.append({"kind": "skill_cone", "pos": body.pos, "dir": dir, "range": 4.0, "color": Color(0.24, 0.88, 1.0)})
		3:
			_slide_active = true
			_slide_remain = 4.0
			_slide_elapsed = 0.0
			_slide_wall_charged = false
			if body.speed() < 7.4:
				body.vel = dir * 7.4
			_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.32, 0.84, 1.0), "r": 1.8})
		4:
			var center := clamp_place_point(body, 4.0, dir, has_ptr, ptr_pos)
			effect = {
				"kind": "windup",
				"slot": 4,
				"remain": 0.35,
				"total": 0.35,
				"center": center,
				"dir": dir,
			}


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
		_field_remain = 0.0
		_slide_active = false
		_impact_remain = 0.0
		effect.clear()
		body.active_skill_state = ""
		return _drain_pending_hits()

	var hits := _drain_pending_hits()

	if effect.get("kind", "") == "windup":
		effect["remain"] = float(effect["remain"]) - step
		if float(effect["remain"]) <= TIME_EPS:
			var center: Vector2 = effect["center"]
			effect.clear()
			if fields != null:
				fields.add_trap_cage(body, center, 2.5, 3.0)
			for other in pick_enemies_in_radius(body, roster, center, 2.5):
				var h := CombatDamage.apply_skill_damage(other, body, 16.0, false, roster)
				if not h.is_empty():
					h["tag"] = "囚环"
					hits.append(h)
			_fx_events.append({"kind": "ring_pulse", "pos": center, "color": Color(0.22, 0.86, 1.0), "r": 2.6})

	# Skill 1: Active Magnetic Glow Field
	if _field_remain > 0.0:
		_field_remain = maxf(0.0, _field_remain - step)
		body.ring_glow_remain = _field_remain
		for other in pick_enemies_in_radius(body, roster, body.pos, 3.4):
			other.apply_slow(0.84, 0.20)
			var acc: float = float(_field_dps_accum.get(other.id, 0.0)) + 12.0 * step
			if acc >= 4.0:
				var h := CombatDamage.apply_skill_damage(other, body, acc, false, roster)
				if not h.is_empty():
					hits.append(h)
				acc = 0.0
			_field_dps_accum[other.id] = acc

	# Skill 3: Wall-Slide charge
	if _slide_active:
		_slide_remain -= step
		_slide_elapsed += step
		if body.speed() < 7.4:
			var d := body.vel.normalized() if body.speed() > PinballConstants.EPS else body.facing
			body.vel = d * 7.4
		if _slide_remain <= TIME_EPS:
			_pop_slide(body, CombatDamage.spear_aim_dir(body))

	# Post-slide impact window
	if _impact_remain > 0.0:
		_impact_remain = maxf(0.0, _impact_remain - step)

	_sync_state(body)
	return hits


func after_physics(
	body: KnightBody,
	_dt: float,
	roster: Array[KnightBody],
	wall_hit: bool,
	_fields: ArenaFields = null
) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	if not body.in_play:
		return hits
	if _slide_active and wall_hit:
		_slide_wall_charged = true
		_fx_events.append({"kind": "ring_pulse", "pos": body.pos, "color": Color(0.35, 0.95, 1.0), "r": 2.0})
	if _impact_remain > 0.0:
		for other in roster:
			if not other.in_play or other.team == body.team or _impact_hit_ids.has(other.id):
				continue
			if other.pos.distance_to(body.pos) <= body.radius + other.radius + 0.25:
				_impact_hit_ids[other.id] = true
				var dmg := 30.0 if _impact_charged else 22.0
				var h := CombatDamage.apply_skill_damage(other, body, dmg, false, roster)
				if not h.is_empty():
					h["tag"] = "超导重撞!" if _impact_charged else "磁撞!"
					hits.append(h)
				var push := (other.pos - body.pos).normalized() if other.pos.distance_to(body.pos) > PinballConstants.EPS else body.facing
				other.vel = push * 9.5
				other.allow_over_cap = true
	return hits


func _sync_state(body: KnightBody) -> void:
	if _slide_active:
		body.active_skill_state = "ring_slide_charged" if _slide_wall_charged else "ring_slide"
		body.active_skill_progress = clampf(_slide_elapsed / 4.0, 0.0, 1.0)
	elif not effect.is_empty():
		body.active_skill_state = effect.get("kind", "")
	else:
		body.active_skill_state = ""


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
	if _slide_active and _slide_elapsed >= 0.45 and (_slide_wall_charged or e_dist <= 5.5):
		return {"slot": 3, "dir": e_dir, "pointer_pos": enemy.pos}
	if body.ult_energy >= PinballConstants.ULT_ENERGY_MAX and e_dist <= 6.5 and rng.randf() < 0.78:
		return {"slot": 5, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[1] <= 0.0 and e_dist <= 4.0:
		return {"slot": 2, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[3] <= 0.0 and e_dist <= 4.5 and rng.randf() < 0.72:
		return {"slot": 4, "dir": e_dir, "pointer_pos": enemy.pos}
	if cds[0] <= 0.0 and e_dist <= 3.8:
		return {"slot": 1, "dir": e_dir, "pointer_pos": body.pos}
	if cds[2] <= 0.0 and not _slide_active and e_dist >= 3.5 and e_dist <= 10.0 and rng.randf() < 0.50:
		return {"slot": 3, "dir": e_dir, "pointer_pos": enemy.pos}
	return {}
