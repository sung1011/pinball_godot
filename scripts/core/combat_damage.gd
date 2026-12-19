class_name CombatDamage
extends RefCounted

## Spear-tip directional capsule collision, asymmetric joust momentum damage,
## same-frame joust win suppression, skill damage, and ultimate energy charging.

static func spear_aim_dir(body: KnightBody) -> Vector2:
	if body.has_aim and body.aim.length_squared() >= PinballConstants.EPS:
		return body.aim.normalized()
	if body.facing.length_squared() >= PinballConstants.EPS:
		return body.facing.normalized()
	return Vector2.RIGHT


static func spear_tip_pos(body: KnightBody) -> Vector2:
	return body.pos + spear_aim_dir(body) * PinballConstants.SPEAR_TIP_DIST


## Checks whether attacker's spear blade capsule (1.42..2.24 along aim) intersects victim's body circle.
static func spear_tip_hits_body(attacker: KnightBody, victim: KnightBody) -> bool:
	var dir := spear_aim_dir(attacker)
	var blade_start := attacker.pos + dir * PinballConstants.SPEAR_BLADE_START
	var seg_len := maxf(0.1, PinballConstants.SPEAR_TIP_DIST - PinballConstants.SPEAR_BLADE_START)
	var to_victim := victim.pos - blade_start
	var proj := clampf(to_victim.dot(dir), 0.0, seg_len)
	var closest := blade_start + dir * proj
	var dist := victim.pos.distance_to(closest)
	return dist <= victim.radius + PinballConstants.SPEAR_TIP_RADIUS + PinballConstants.EPS


static func joust_effective_speed(self_forward: float, foe_forward: float) -> float:
	return (
		PinballConstants.JOUST_SELF_SPEED_WEIGHT * maxf(0.0, self_forward)
		+ PinballConstants.JOUST_FOE_SPEED_WEIGHT * maxf(0.0, foe_forward)
	)


static func collision_damage(effective_speed: float, active_ram: bool = false) -> float:
	if effective_speed <= 0.0:
		return 0.0
	var mul := PinballConstants.ACTIVE_RAM_DAMAGE_MUL if active_ram else 1.0
	var cap := PinballConstants.ACTIVE_RAM_DAMAGE_CAP if active_ram else PinballConstants.COLLISION_DAMAGE_CAP
	return minf(cap, PinballConstants.COLLISION_DAMAGE_SCALE * effective_speed * mul)


static func knockback_speed(rel_speed: float) -> float:
	var t := clampf(rel_speed / PinballConstants.KNOCKBACK_SPEED_SPAN, 0.0, 1.0)
	if t <= 0.0:
		return 0.0
	return minf(PinballConstants.KNOCKBACK_FEEL_CAP, PinballConstants.KNOCKBACK_SCALE * t)


static func can_spear_strike(source: KnightBody, victim: KnightBody) -> bool:
	return source.spear_cd_remain <= 0.0 and spear_tip_hits_body(source, victim)


static func can_reach_spear_strike(source: KnightBody, victim: KnightBody) -> bool:
	if not can_spear_strike(source, victim):
		return false
	return source.active_ram_remain > 0.0 or source.speed() >= PinballConstants.SPEAR_REACH_MIN_SPEED


static func _resolve_net_forwards(
	a: KnightBody,
	b: KnightBody,
	normal: Vector2,
	rel_speed: float,
	pre_net_a: float,
	pre_net_b: float
) -> Vector2:
	if rel_speed <= PinballConstants.EPS:
		return Vector2.ZERO
	if pre_net_a >= 0.0 and pre_net_b >= 0.0:
		if pre_net_a + pre_net_b > PinballConstants.EPS:
			return Vector2(pre_net_a, pre_net_b)
		var spd_a := a.speed()
		var spd_b := b.speed()
		var sum := spd_a + spd_b
		if sum > PinballConstants.EPS:
			return Vector2(rel_speed * (spd_a / sum), rel_speed * (spd_b / sum))
		return Vector2.ZERO
	var vn_a := a.vel.dot(normal)
	var vn_b := b.vel.dot(normal)
	var net_a := maxf(0.0, vn_a - maxf(0.0, vn_b))
	var net_b := maxf(0.0, -vn_b - maxf(0.0, -vn_a))
	if net_a + net_b > PinballConstants.EPS:
		return Vector2(net_a, net_b)
	var sa := a.speed()
	var sb := b.speed()
	if sa + sb <= PinballConstants.EPS:
		return Vector2(rel_speed * 0.5, rel_speed * 0.5)
	return Vector2(rel_speed * (sa / (sa + sb)), rel_speed * (sb / (sa + sb)))


static func _hit_victim(
	victim: KnightBody,
	source: KnightBody,
	knock_normal: Vector2,
	rel_speed: float,
	effective_speed: float,
	joust_dmg_mul: float,
	joust_kb_mul: float,
	joust_result: String,
	spear_reach: bool
) -> Dictionary:
	if not can_spear_strike(source, victim):
		return {}
	if spear_reach and not can_reach_spear_strike(source, victim):
		return {}
	var active_ram := source.active_ram_remain > 0.0
	var base := collision_damage(effective_speed, active_ram) * joust_dmg_mul
	var incoming := base * source.outgoing_damage_mul()
	if incoming <= 0.0:
		return {}
	var loss := victim.apply_hp_loss(incoming)
	var hp_lost: float = loss["hp_lost"]
	var absorbed: float = loss["shield_absorbed"]
	if hp_lost <= 0.0 and absorbed <= 0.0:
		return {}

	source.spear_cd_remain = PinballConstants.SPEAR_TIP_CD
	var kb := minf(PinballConstants.KNOCKBACK_FEEL_CAP, knockback_speed(rel_speed) * joust_kb_mul)
	victim.vel += knock_normal * kb
	if joust_result == "win":
		source.joust_win_flash = 0.45

	return {
		"victim_id": victim.id,
		"source_id": source.id,
		"victim_label": victim.label,
		"source_label": source.label,
		"damage": hp_lost,
		"shield_absorbed": absorbed,
		"knockback": kb,
		"rel_speed": rel_speed,
		"hit_kind": "basic",
		"joust_result": joust_result,
		"active_ram_crit": active_ram and (hp_lost + absorbed) >= 22.0,
		"spear_reach": spear_reach,
		"no_ult_credit": false,
		"pos": (victim.pos + source.pos) * 0.5,
	}


static func apply_collision_combat(
	a: KnightBody,
	b: KnightBody,
	normal: Vector2,
	rel_speed: float,
	pre_net_a: float = -1.0,
	pre_net_b: float = -1.0,
	spear_reach: bool = false
) -> Array[Dictionary]:
	if rel_speed <= PinballConstants.EPS:
		return []
	if a.invincible_remain > 0.0 or b.invincible_remain > 0.0:
		return []
	if a.suppress_combat or b.suppress_combat:
		return []
	if a.team == b.team:
		return []

	var nets := _resolve_net_forwards(a, b, normal, rel_speed, pre_net_a, pre_net_b)
	var net_a := nets.x
	var net_b := nets.y
	var eff_a := joust_effective_speed(net_a, net_b)
	var eff_b := joust_effective_speed(net_b, net_a)

	var a_dmg_mul := 1.0
	var b_dmg_mul := 1.0
	var a_victim_kb_mul := 1.0
	var b_victim_kb_mul := 1.0
	var a_joust := ""
	var b_joust := ""

	if can_spear_strike(a, b) and can_spear_strike(b, a):
		var power_a := net_a + (PinballConstants.JOUST_RAM_POWER_BONUS if a.active_ram_remain > 0.0 else 0.0)
		var power_b := net_b + (PinballConstants.JOUST_RAM_POWER_BONUS if b.active_ram_remain > 0.0 else 0.0)
		if power_a - power_b >= PinballConstants.JOUST_WIN_MARGIN:
			b_dmg_mul = PinballConstants.JOUST_LOSER_DAMAGE_MUL
			b_victim_kb_mul = 1.3
			a_victim_kb_mul = 0.5
			a_joust = "win"
			b_joust = "lose"
		elif power_b - power_a >= PinballConstants.JOUST_WIN_MARGIN:
			a_dmg_mul = PinballConstants.JOUST_LOSER_DAMAGE_MUL
			a_victim_kb_mul = 1.3
			b_victim_kb_mul = 0.5
			b_joust = "win"
			a_joust = "lose"

	var hits: Array[Dictionary] = []
	var hit_a := _hit_victim(a, b, -normal, rel_speed, eff_b, b_dmg_mul, a_victim_kb_mul, b_joust, spear_reach)
	var hit_b := _hit_victim(b, a, normal, rel_speed, eff_a, a_dmg_mul, b_victim_kb_mul, a_joust, spear_reach)
	if not hit_a.is_empty():
		hits.append(hit_a)
	if not hit_b.is_empty():
		hits.append(hit_b)
	return hits


static func apply_spear_reach_combat(a: KnightBody, b: KnightBody) -> Array[Dictionary]:
	if a.hook_yank_remain > 0.0 or b.hook_yank_remain > 0.0:
		return []
	if a.invincible_remain > 0.0 or b.invincible_remain > 0.0:
		return []
	if a.suppress_combat or b.suppress_combat:
		return []
	if a.team == b.team:
		return []
	if not can_reach_spear_strike(a, b) and not can_reach_spear_strike(b, a):
		return []
	var delta := b.pos - a.pos
	var normal := delta.normalized() if delta.length_squared() > PinballConstants.EPS else Vector2.RIGHT
	var rel_speed := (a.vel - b.vel).length()
	if rel_speed <= PinballConstants.EPS:
		return []
	return apply_collision_combat(a, b, normal, rel_speed, -1.0, -1.0, true)


static func apply_skill_damage(
	victim: KnightBody,
	source: KnightBody,
	raw_amount: float,
	no_ult_credit: bool = false
) -> Dictionary:
	if not victim.in_play or victim.invincible_remain > 0.0 or raw_amount <= 0.0:
		return {}
	if victim.team == source.team and victim.id != source.id:
		return {}
	var incoming := raw_amount * source.outgoing_damage_mul()
	var loss := victim.apply_hp_loss(incoming)
	var hp_lost: float = loss["hp_lost"]
	var absorbed: float = loss["shield_absorbed"]
	if hp_lost <= 0.0 and absorbed <= 0.0:
		return {}
	return {
		"victim_id": victim.id,
		"source_id": source.id,
		"victim_label": victim.label,
		"source_label": source.label,
		"damage": hp_lost,
		"shield_absorbed": absorbed,
		"knockback": 0.0,
		"rel_speed": 0.0,
		"hit_kind": "skill",
		"joust_result": "",
		"active_ram_crit": false,
		"spear_reach": false,
		"no_ult_credit": no_ult_credit,
		"pos": victim.pos,
	}


static func tick_ult_energy(body: KnightBody, dt: float) -> void:
	var step := maxf(0.0, dt)
	if step <= 0.0 or not body.in_play:
		return
	var passive := PinballConstants.ULT_ENERGY_PASSIVE_PER_SEC * step
	var want_bonus := body.ult_combat_credit * PinballConstants.ULT_ENERGY_BONUS_PER_DAMAGE
	var bonus := minf(want_bonus, PinballConstants.ULT_ENERGY_BONUS_CAP_PER_SEC * step)
	body.ult_combat_credit = maxf(0.0, body.ult_combat_credit - bonus / PinballConstants.ULT_ENERGY_BONUS_PER_DAMAGE)
	var gain := minf(passive + bonus, PinballConstants.ULT_ENERGY_TOTAL_CAP_PER_SEC * step)
	body.ult_energy = minf(PinballConstants.ULT_ENERGY_MAX, body.ult_energy + gain)


static func credit_ult_combat(bodies: Array[KnightBody], hits: Array[Dictionary]) -> void:
	for hit in hits:
		var dmg: float = hit.get("damage", 0.0)
		var no_credit: bool = hit.get("no_ult_credit", false)
		var src_id: int = hit.get("source_id", -1)
		var vic_id: int = hit.get("victim_id", -1)
		if dmg <= 0.0 or no_credit or src_id < 0 or src_id == vic_id:
			continue
		for body in bodies:
			if body.id == src_id:
				body.ult_combat_credit += dmg
				break
