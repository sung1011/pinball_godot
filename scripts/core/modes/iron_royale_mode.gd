class_name IronRoyaleMode
extends RefCounted

## Iron Royale (铁骑吃鸡) 8-knight shrinking fire-ring battle royale mode:
## - 8 knights drop around the arena with Wood & Iron supply crates + periodic Airdrop crates
## - Smashing crates (by colliding or hitting them) drops glowing Loot Orbs
## - Picking up Loot Orbs auto-equips stackable Royale Perks (up to 6 slots):
##   swift_hooves, tempered_lance, blood_hunter, aegis_plate, arcane_fountain, juggernaut
## - Early 35s grants 1 emergency revive per rider; after 35s knockouts are permanent eliminations
## - Circular Fire Ring shrinks toward center (radius 24.0 -> 4.2), burning riders outside
## - Last survivor wins!

const PLAY_SEC: float = 150.0
const REVIVE_WINDOW_SEC: float = 35.0
const REVIVE_DELAY_SEC: float = 3.0
const FIRE_START_SEC: float = 20.0
const FIRE_FINAL_SEC: float = 115.0
const FIRE_MAX_RADIUS: float = 24.5
const FIRE_FINAL_RADIUS: float = 4.2
const FIRE_TICK_SEC: float = 0.5
const FIRE_DMG_BASE: float = 9.0
const FIRE_DMG_FINAL: float = 13.0
const MAX_PERK_SLOTS: int = 6

const WOOD_CRATE_HP: float = 45.0
const IRON_CRATE_HP: float = 85.0
const AIRDROP_CRATE_HP: float = 110.0

const PERK_POOL: Array[Dictionary] = [
	{"id": "swift_hooves", "name": "铁蹄踏风", "desc": "极速+1.25", "color": Color(0.28, 0.72, 1.0)},
	{"id": "tempered_lance", "name": "淬火枪尖", "desc": "伤害×1.20", "color": Color(1.0, 0.45, 0.18)},
	{"id": "blood_hunter", "name": "嗜血猎手", "desc": "吸血+22%", "color": Color(0.92, 0.22, 0.34)},
	{"id": "aegis_plate", "name": "圣盾壁垒", "desc": "周期+70盾", "color": Color(0.98, 0.84, 0.24)},
	{"id": "arcane_fountain", "name": "秘术涌泉", "desc": "必杀+35%", "color": Color(0.72, 0.42, 1.0)},
	{"id": "juggernaut", "name": "重装霸体", "desc": "上限+65血", "color": Color(0.24, 0.88, 0.48)},
]

var crates: Array[Dictionary] = [] # {id, kind, pos, radius, hp, max_hp, hit_flash}
var orbs: Array[Dictionary] = [] # {id, tier, pos, age}
var rider_states: Dictionary = {} # body_id -> {eliminated, revives_left, rank, perks: Array[String], aegis_cd: float}
var eliminated_count: int = 0
var fire_center: Vector2 = PinballConstants.CONTROL_CENTER
var fire_radius: float = FIRE_MAX_RADIUS
var fire_active: bool = false

var _next_crate_id: int = 1
var _next_orb_id: int = 1
var _fire_tick_acc: float = 0.0
var _airdrop_stage: int = 0
var _crate_hit_icds: Dictionary = {} # "bodyId_crateId" -> remain
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func spawn_ring() -> Array[Dictionary]:
	return BombTagMode.spawn_ring()


func _init(seed_val: int = 707) -> void:
	_rng.seed = seed_val


func reset(roster: Array[KnightBody]) -> void:
	crates.clear()
	orbs.clear()
	rider_states.clear()
	_crate_hit_icds.clear()
	eliminated_count = 0
	_next_crate_id = 1
	_next_orb_id = 1
	_fire_tick_acc = 0.0
	_airdrop_stage = 0
	fire_center = PinballConstants.CONTROL_CENTER
	fire_radius = FIRE_MAX_RADIUS
	fire_active = false

	for b in roster:
		var empty_perks: Array[String] = []
		rider_states[b.id] = {
			"eliminated": false,
			"revives_left": 1,
			"rank": 1,
			"perks": empty_perks,
			"aegis_cd": 0.0,
		}

	# Spawn initial wood & iron crates across the arena
	var w := PinballConstants.MAP_WIDTH
	var h := PinballConstants.MAP_HEIGHT
	var wood_spots: Array[Vector2] = [
		Vector2(w * 0.28, h * 0.30),
		Vector2(w * 0.72, h * 0.30),
		Vector2(w * 0.28, h * 0.70),
		Vector2(w * 0.72, h * 0.70),
		Vector2(w * 0.50, h * 0.24),
		Vector2(w * 0.50, h * 0.76),
	]
	for sp: Vector2 in wood_spots:
		_spawn_crate("wood", sp)
	_spawn_crate("iron", Vector2(w * 0.38, h * 0.50))
	_spawn_crate("iron", Vector2(w * 0.62, h * 0.50))


func _spawn_crate(kind: String, pos: Vector2) -> void:
	var hp := WOOD_CRATE_HP
	var rad := 0.85
	if kind == "iron":
		hp = IRON_CRATE_HP
		rad = 0.95
	elif kind == "airdrop":
		hp = AIRDROP_CRATE_HP
		rad = 1.05
	crates.append({
		"id": _next_crate_id,
		"kind": kind,
		"pos": pos,
		"radius": rad,
		"hp": hp,
		"max_hp": hp,
		"hit_flash": 0.0,
	})
	_next_crate_id += 1


func _spawn_orb(tier: String, pos: Vector2) -> void:
	orbs.append({
		"id": _next_orb_id,
		"tier": tier,
		"pos": pos,
		"age": 0.0,
	})
	_next_orb_id += 1


func get_fire_ring() -> Dictionary:
	return {
		"center": fire_center,
		"radius": fire_radius,
		"active": fire_active,
	}


func alive_count(roster: Array[KnightBody]) -> int:
	var n := 0
	for b in roster:
		if not bool(rider_states.get(b.id, {}).get("eliminated", false)):
			n += 1
	return n


func perk_count_of(body_id: int) -> int:
	var st: Dictionary = rider_states.get(body_id, {})
	if st.has("perks"):
		var arr: Array = st["perks"]
		return arr.size()
	return 0


func _grant_perk(body: KnightBody, tier: String, events: Array[Dictionary]) -> void:
	var st: Dictionary = rider_states.get(body.id, {})
	if st.is_empty():
		return
	var perks: Array = st["perks"]
	var perk_def: Dictionary = PERK_POOL[_rng.randi_range(0, PERK_POOL.size() - 1)]
	if perks.size() < MAX_PERK_SLOTS:
		perks.append(perk_def["id"])
		var pid: String = perk_def["id"]
		match pid:
			"swift_hooves":
				body.royale_speed_bonus += 1.25
			"tempered_lance":
				body.royale_dmg_mul *= 1.20
			"blood_hunter":
				body.royale_lifesteal = minf(0.55, body.royale_lifesteal + 0.22)
			"aegis_plate":
				body.grant_shield(70.0, 12.0)
				st["aegis_cd"] = 10.0
			"arcane_fountain":
				body.ult_energy = minf(PinballConstants.ULT_ENERGY_MAX, body.ult_energy + 35.0)
			"juggernaut":
				body.max_hp += 65.0
				body.heal_hp(65.0)
	var heal_amt := 55.0 if tier == "airdrop" else (35.0 if tier == "iron" else 22.0)
	body.heal_hp(heal_amt)
	if tier == "airdrop":
		body.ult_energy = minf(PinballConstants.ULT_ENERGY_MAX, body.ult_energy + 30.0)
		body.grant_shield(60.0, 8.0)
	events.append({
		"kind": "royale_perk",
		"unit_id": body.id,
		"unit_label": body.label,
		"perk_name": perk_def["name"],
		"perk_desc": perk_def["desc"],
		"tier": tier,
		"pos": body.pos,
	})


func handle_knockout(victim: KnightBody, killer: KnightBody, roster: Array[KnightBody], play_elapsed: float) -> Dictionary:
	var st: Dictionary = rider_states.get(victim.id, {})
	if killer != null and killer.id != victim.id and killer.in_play:
		killer.heal_hp(55.0)
		killer.ult_energy = minf(PinballConstants.ULT_ENERGY_MAX, killer.ult_energy + 25.0)
	_spawn_orb("iron", victim.pos)

	var can_revive := play_elapsed <= REVIVE_WINDOW_SEC and int(st.get("revives_left", 0)) > 0
	if can_revive:
		st["revives_left"] = int(st["revives_left"]) - 1
		return {"eliminated": false, "delay": REVIVE_DELAY_SEC, "rank": 0}

	eliminated_count += 1
	var rank := maxi(1, roster.size() - eliminated_count + 1)
	st["eliminated"] = true
	st["rank"] = rank
	return {"eliminated": true, "delay": 0.0, "rank": rank}


func step(dt: float, play_elapsed: float, roster: Array[KnightBody]) -> Dictionary:
	var step_dt := maxf(0.0, dt)
	var events: Array[Dictionary] = []
	var hits: Array[Dictionary] = []

	for k in _crate_hit_icds.keys():
		var rem: float = float(_crate_hit_icds[k]) - step_dt
		if rem <= 0.0:
			_crate_hit_icds.erase(k)
		else:
			_crate_hit_icds[k] = rem

	# 1. Periodic Airdrop supply crates at 25s and 55s
	if _airdrop_stage == 0 and play_elapsed >= 25.0:
		_airdrop_stage = 1
		var drop_pos := fire_center + Vector2(_rng.randf_range(-5.0, 5.0), _rng.randf_range(-3.0, 3.0))
		_spawn_crate("airdrop", drop_pos)
		events.append({"kind": "royale_airdrop", "pos": drop_pos})
	elif _airdrop_stage == 1 and play_elapsed >= 55.0:
		_airdrop_stage = 2
		var drop_pos := fire_center + Vector2(_rng.randf_range(-3.5, 3.5), _rng.randf_range(-2.2, 2.2))
		_spawn_crate("airdrop", drop_pos)
		events.append({"kind": "royale_airdrop", "pos": drop_pos})

	# 2. Update circular Fire Ring shrink
	if play_elapsed >= FIRE_START_SEC:
		fire_active = true
		var t := clampf((play_elapsed - FIRE_START_SEC) / maxf(1.0, FIRE_FINAL_SEC - FIRE_START_SEC), 0.0, 1.0)
		fire_radius = lerpf(FIRE_MAX_RADIUS, FIRE_FINAL_RADIUS, t)
	else:
		fire_active = false
		fire_radius = FIRE_MAX_RADIUS

	# 3. Periodic Aegis shields & Fire Ring burn damage
	for b in roster:
		if not b.in_play:
			continue
		var st: Dictionary = rider_states.get(b.id, {})
		var perks: Array = st.get("perks", [])
		if perks.has("aegis_plate"):
			var acd: float = float(st.get("aegis_cd", 0.0)) - step_dt
			if acd <= 0.0:
				b.grant_shield(70.0, 8.0)
				acd = 10.0
			st["aegis_cd"] = acd

	if fire_active:
		_fire_tick_acc += step_dt
		if _fire_tick_acc >= FIRE_TICK_SEC:
			_fire_tick_acc -= FIRE_TICK_SEC
			var t_dmg := clampf((play_elapsed - FIRE_START_SEC) / maxf(1.0, FIRE_FINAL_SEC - FIRE_START_SEC), 0.0, 1.0)
			var burn := lerpf(FIRE_DMG_BASE, FIRE_DMG_FINAL, t_dmg)
			for b in roster:
				if not b.in_play or b.invincible_remain > 0.0:
					continue
				if b.pos.distance_to(fire_center) > fire_radius:
					var loss := b.apply_hp_loss(burn)
					if float(loss["hp_lost"]) > 0.0 or float(loss["shield_absorbed"]) > 0.0:
						hits.append({
							"victim_id": b.id,
							"source_id": -1,
							"damage": float(loss["hp_lost"]),
							"shield_absorbed": float(loss["shield_absorbed"]),
							"hit_kind": "skill",
							"tag": "毒焰!",
							"no_ult_credit": true,
							"pos": b.pos,
						})

	# 4. Crate collisions & smashing
	var keep_crates: Array[Dictionary] = []
	for cr in crates:
		cr["hit_flash"] = maxf(0.0, float(cr["hit_flash"]) - step_dt)
		var cpos: Vector2 = cr["pos"]
		var crad: float = float(cr["radius"])
		var broken := false
		for b in roster:
			if not b.in_play:
				continue
			var tip := CombatDamage.spear_tip_pos(b)
			var hit_tip := tip.distance_to(cpos) <= crad + PinballConstants.SPEAR_TIP_RADIUS
			var hit_body := b.pos.distance_to(cpos) <= crad + b.radius + 0.12
			if not hit_tip and not hit_body:
				continue
			if hit_body:
				var d := b.pos - cpos
				var dist := d.length()
				var min_d := b.radius + crad
				if dist < min_d:
					var n := d / dist if dist > PinballConstants.EPS else Vector2.RIGHT
					b.pos = cpos + n * min_d
					var vn := b.vel.dot(n)
					if vn < 0.0:
						b.vel -= n * (1.5 * vn)
			var key := "%d_%d" % [b.id, int(cr["id"])]
			if not _crate_hit_icds.has(key):
				_crate_hit_icds[key] = 0.35
				var dmg := (28.0 + b.speed() * 3.8) * b.outgoing_damage_mul()
				cr["hp"] = float(cr["hp"]) - dmg
				cr["hit_flash"] = 0.16
				if float(cr["hp"]) <= 0.0:
					broken = true
					_spawn_orb(cr["kind"], cpos)
					if cr["kind"] == "airdrop":
						_spawn_orb("airdrop", cpos + Vector2(0.9, 0.0))
					events.append({"kind": "royale_crate_break", "crate_kind": cr["kind"], "pos": cpos})
					break
		if not broken:
			keep_crates.append(cr)
	crates = keep_crates

	# 5. Loot Orb pickups
	var keep_orbs: Array[Dictionary] = []
	for orb in orbs:
		orb["age"] = float(orb["age"]) + step_dt
		var opos: Vector2 = orb["pos"]
		var picker: KnightBody = null
		for b in roster:
			if b.in_play and b.pos.distance_to(opos) <= b.radius + 0.72:
				picker = b
				break
		if picker != null:
			_grant_perk(picker, orb["tier"], events)
		elif float(orb["age"]) < 35.0:
			keep_orbs.append(orb)
	orbs = keep_orbs

	# 6. Last survivor victory check
	var remaining: Array[KnightBody] = []
	for b in roster:
		if not bool(rider_states.get(b.id, {}).get("eliminated", false)):
			remaining.append(b)
	if remaining.size() <= 1:
		var win_t := remaining[0].team if not remaining.is_empty() else "red"
		return {
			"ended": true,
			"winner": win_t,
			"reason": "%s队大吉大利，铁骑吃鸡！" % ModeCatalog.team_zh(win_t),
			"hits": hits,
			"events": events,
		}

	return {"ended": false, "winner": "", "reason": "", "hits": hits, "events": events}


func get_nearest_loot_or_crate(pos: Vector2) -> Dictionary:
	var best_pos := Vector2.ZERO
	var best_d := INF
	var found := false
	for orb in orbs:
		var op: Vector2 = orb["pos"]
		var d := pos.distance_to(op) - (4.0 if orb["tier"] == "airdrop" else 1.5)
		if d < best_d:
			best_d = d
			best_pos = op
			found = true
	for cr in crates:
		var cp: Vector2 = cr["pos"]
		var d := pos.distance_to(cp) - (3.5 if cr["kind"] == "airdrop" else 0.0)
		if d < best_d:
			best_d = d
			best_pos = cp
			found = true
	return {"found": found, "pos": best_pos}
