class_name RoyalPinballMode
extends RefCounted

## Royal Pinball (圣殿弹珠台) 4-knight FFA arcade pinball score attack:
## - 90s base match (extendable up to 135s via +4s Drop-Target Bank Clears!)
## - 5 High-Elasticity Golden Bell Bumpers (min 6.8 / 8.2 Fever bounce + +2.0 surge, +150xmul, +10 Fever)
## - 3 Drop-Target Banks x 3 targets (+200xmul per target; Bank Clear awards +600xmul, +4s time, +25 Fever)
## - 2 Turbo Boost Ramps (launches knight along ramp up to 10.5 speed + +250xmul + +12 Fever)
## - Central Golden Shrine Chest: unlocks during 10s Fever Mode for +800xmul Jackpot + 4 Multiball Orbs!
## - Combo multiplier (x1..x5) + 3s combat revive (+400 kill steal & +18 Fever)

const PLAY_SEC: float = 90.0
const MAX_TIME_SEC: float = 135.0
const BANK_CLEAR_TIME_BONUS: float = 4.0
const COMBO_WINDOW_SEC: float = 3.2
const FEVER_COMBO_WINDOW_SEC: float = 5.0
const FEVER_DURATION_SEC: float = 10.0
const FEVER_MAX: float = 100.0
const BUMPER_RADIUS: float = 1.15
const TARGET_RADIUS: float = 0.62
const SHRINE_RADIUS: float = 2.0
const MIN_BOUNCE_SPEED: float = 6.8
const FEVER_BOUNCE_SPEED: float = 8.2
const RAMP_SPEED: float = 10.5
const REVIVE_DELAY_SEC: float = 3.0
const KILL_BONUS_SCORE: int = 400
const KILL_FEVER_BONUS: float = 18.0
const KILL_HEAL: float = 60.0
const KILL_ULT: float = 20.0

var layout_index: int = 0
var layout_name: String = "梅花圣殿"
var bumpers: Array[Dictionary] = [] # {id, pos, flash}
var banks: Array[Dictionary] = [] # {id, name, targets: Array[{id, pos, lit}]}
var ramps: Array[Dictionary] = [] # {id, p0, p1, dir, half_w}
var shrine_pos: Vector2 = PinballConstants.CONTROL_CENTER
var shrine_cd: float = 0.0
var multiball_orbs: Array[Dictionary] = [] # {id, pos, age}

var scores: Dictionary = {} # body_id -> int
var combos: Dictionary = {} # body_id -> int
var combo_remains: Dictionary = {} # body_id -> float
var fever_energy: float = 0.0
var fever_remain: float = 0.0
var total_time_bonus: float = 0.0

var _hit_icds: Dictionary = {}
var _next_orb_id: int = 1
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func get_spawns() -> Array[Dictionary]:
	var w := PinballConstants.MAP_WIDTH
	var h := PinballConstants.MAP_HEIGHT
	return [
		{"team": "red", "pos": Vector2(6.4, h * 0.5), "facing": Vector2.RIGHT},
		{"team": "blue", "pos": Vector2(18.6, 5.4), "facing": Vector2(0.5, 0.86).normalized()},
		{"team": "gold", "pos": Vector2(24.8, h - 5.4), "facing": Vector2(-0.5, -0.86).normalized()},
		{"team": "jade", "pos": Vector2(w - 5.05, h * 0.5), "facing": Vector2.LEFT},
	]


static func combo_multiplier(combo: int) -> int:
	if combo >= 35:
		return 5
	if combo >= 22:
		return 4
	if combo >= 12:
		return 3
	if combo >= 5:
		return 2
	return 1


func _init(seed_val: int = 808) -> void:
	_rng.seed = seed_val


func reset(roster: Array[KnightBody]) -> void:
	scores.clear()
	combos.clear()
	combo_remains.clear()
	multiball_orbs.clear()
	_hit_icds.clear()
	fever_energy = 0.0
	fever_remain = 0.0
	shrine_cd = 0.0
	total_time_bonus = 0.0
	_next_orb_id = 1
	layout_index = _rng.randi_range(0, 2)
	_build_layout(layout_index)

	for b in roster:
		scores[b.id] = 0
		combos[b.id] = 0
		combo_remains[b.id] = 0.0


func _build_layout(idx: int) -> void:
	var w := PinballConstants.MAP_WIDTH
	var h := PinballConstants.MAP_HEIGHT
	var cx := w * 0.5
	var cy := h * 0.5
	bumpers.clear()
	banks.clear()
	ramps.clear()
	shrine_pos = Vector2(cx, cy)

	var b_pts: Array[Vector2] = []
	var b_banks: Array[Dictionary] = []
	var b_ramps: Array[Dictionary] = []

	if idx == 1:
		layout_name = "双漏斗殿堂"
		b_pts = [Vector2(13.0, 5.8), Vector2(16.8, 13.8), Vector2(26.6, 6.2), Vector2(30.4, 14.2), Vector2(36.0, 7.2)]
		b_banks = [
			{"name": "北冠圣徽", "pts": [Vector2(cx - 1.85, 2.0), Vector2(cx, 2.0), Vector2(cx + 1.85, 2.0)]},
			{"name": "西南圣徽", "pts": [Vector2(9.6, h - 2.0), Vector2(11.4, h - 2.0), Vector2(13.2, h - 2.0)]},
			{"name": "东南圣徽", "pts": [Vector2(30.2, h - 2.0), Vector2(32.0, h - 2.0), Vector2(33.8, h - 2.0)]},
		]
		b_ramps = [
			{"id": 0, "p0": Vector2(5.4, 4.2), "p1": Vector2(14.0, 2.8), "half_w": 1.25},
			{"id": 1, "p0": Vector2(38.2, 15.4), "p1": Vector2(29.6, 16.8), "half_w": 1.25},
		]
	elif idx == 2:
		layout_name = "圣十字辉台"
		b_pts = [Vector2(13.8, 10.0), Vector2(29.6, 10.0), Vector2(cx, 4.4), Vector2(cx, 15.6), Vector2(35.8, 14.2)]
		b_banks = [
			{"name": "西北圣徽", "pts": [Vector2(10.2, 2.0), Vector2(12.0, 2.0), Vector2(13.8, 2.0)]},
			{"name": "东北圣徽", "pts": [Vector2(29.6, 2.0), Vector2(31.4, 2.0), Vector2(33.2, 2.0)]},
			{"name": "南廊圣徽", "pts": [Vector2(cx - 1.85, h - 2.0), Vector2(cx, h - 2.0), Vector2(cx + 1.85, h - 2.0)]},
		]
		b_ramps = [
			{"id": 0, "p0": Vector2(5.4, 15.2), "p1": Vector2(9.6, 4.8), "half_w": 1.25},
			{"id": 1, "p0": Vector2(36.6, 4.4), "p1": Vector2(38.0, 15.6), "half_w": 1.25},
		]
	else:
		layout_name = "梅花圣殿"
		b_pts = [Vector2(14.2, 5.2), Vector2(29.2, 5.2), Vector2(14.2, 14.8), Vector2(29.2, 14.8), Vector2(35.2, 10.0)]
		b_banks = [
			{"name": "北翼圣徽", "pts": [Vector2(cx - 1.85, 2.0), Vector2(cx, 2.0), Vector2(cx + 1.85, 2.0)]},
			{"name": "南翼圣徽", "pts": [Vector2(cx - 1.85, h - 2.0), Vector2(cx, h - 2.0), Vector2(cx + 1.85, h - 2.0)]},
			{"name": "东廊圣徽", "pts": [Vector2(w - 2.1, cy - 1.9), Vector2(w - 2.1, cy), Vector2(w - 2.1, cy + 1.9)]},
		]
		b_ramps = [
			{"id": 0, "p0": Vector2(5.4, 15.2), "p1": Vector2(9.6, 4.8), "half_w": 1.25},
			{"id": 1, "p0": Vector2(36.6, 4.4), "p1": Vector2(38.0, 15.6), "half_w": 1.25},
		]

	for i in range(b_pts.size()):
		bumpers.append({"id": i, "pos": b_pts[i], "flash": 0.0})
	var tid := 1
	for bi in range(b_banks.size()):
		var bdef: Dictionary = b_banks[bi]
		var t_list: Array[Dictionary] = []
		for pt: Vector2 in bdef["pts"]:
			t_list.append({"id": tid, "pos": pt, "lit": false})
			tid += 1
		banks.append({"id": bi, "name": bdef["name"], "targets": t_list})
	for rdef in b_ramps:
		var p0: Vector2 = rdef["p0"]
		var p1: Vector2 = rdef["p1"]
		ramps.append({
			"id": int(rdef["id"]),
			"p0": p0,
			"p1": p1,
			"dir": (p1 - p0).normalized(),
			"half_w": float(rdef["half_w"]),
		})


func score_of(body_id: int) -> int:
	return int(scores.get(body_id, 0))


func combo_of(body_id: int) -> int:
	return int(combos.get(body_id, 0))


func get_leader(roster: Array[KnightBody]) -> KnightBody:
	var best: KnightBody = null
	var best_s := -1
	for b in roster:
		var s := score_of(b.id)
		if s > best_s:
			best_s = s
			best = b
	return best


func _award_points(body: KnightBody, base_pts: int, fever_add: float, pos: Vector2, tag: String, events: Array[Dictionary], big: bool = false) -> void:
	var c := combo_of(body.id) + 1
	combos[body.id] = c
	combo_remains[body.id] = FEVER_COMBO_WINDOW_SEC if fever_remain > 0.0 else COMBO_WINDOW_SEC
	var mul := combo_multiplier(c) * (2 if fever_remain > 0.0 else 1)
	var pts := base_pts * mul
	scores[body.id] = score_of(body.id) + pts

	if fever_remain <= 0.0 and fever_add > 0.0:
		fever_energy = minf(FEVER_MAX, fever_energy + fever_add)
		if fever_energy >= FEVER_MAX:
			fever_remain = FEVER_DURATION_SEC
			fever_energy = 0.0
			events.append({"kind": "pinball_fever", "pos": shrine_pos})

	events.append({
		"kind": "pinball_score",
		"unit_id": body.id,
		"label": body.label,
		"points": pts,
		"tag": "%s +%d" % [tag, pts] if not tag.is_empty() else "+%d" % pts,
		"pos": pos,
		"big": big,
	})


func handle_knockout(victim: KnightBody, killer: KnightBody) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	combos[victim.id] = 0
	combo_remains[victim.id] = 0.0
	if killer != null and killer.id != victim.id:
		killer.heal_hp(KILL_HEAL)
		killer.ult_energy = minf(PinballConstants.ULT_ENERGY_MAX, killer.ult_energy + KILL_ULT)
		_award_points(killer, KILL_BONUS_SCORE, KILL_FEVER_BONUS, victim.pos, "掠分!", events, true)
	return events


func step(dt: float, roster: Array[KnightBody]) -> Dictionary:
	var step_dt := maxf(0.0, dt)
	var events: Array[Dictionary] = []
	var time_bonus := 0.0

	for k in _hit_icds.keys():
		var rem: float = float(_hit_icds[k]) - step_dt
		if rem <= 0.0:
			_hit_icds.erase(k)
		else:
			_hit_icds[k] = rem

	if fever_remain > 0.0:
		fever_remain = maxf(0.0, fever_remain - step_dt)
	if shrine_cd > 0.0:
		shrine_cd = maxf(0.0, shrine_cd - step_dt)

	for bmp in bumpers:
		bmp["flash"] = maxf(0.0, float(bmp["flash"]) - step_dt)

	for b in roster:
		if float(combo_remains.get(b.id, 0.0)) > 0.0:
			var rem := maxf(0.0, float(combo_remains[b.id]) - step_dt)
			combo_remains[b.id] = rem
			if rem <= 0.0:
				combos[b.id] = 0

	# 1. Golden Bell Bumpers (elastic pinball bounce!)
	for bmp in bumpers:
		var bpos: Vector2 = bmp["pos"]
		for b in roster:
			if not b.in_play:
				continue
			var delta := b.pos - bpos
			var dist := delta.length()
			var min_d := b.radius + BUMPER_RADIUS
			if dist >= min_d:
				continue
			var n := delta / dist if dist > PinballConstants.EPS else Vector2.RIGHT
			b.pos = bpos + n * (min_d + 0.04)
			var base_min := FEVER_BOUNCE_SPEED if fever_remain > 0.0 else MIN_BOUNCE_SPEED
			var spd := clampf(maxf(base_min, b.speed() + 2.0), base_min, 11.2)
			var refl := b.vel.bounce(n).normalized() if b.vel.length_squared() > PinballConstants.EPS else n
			if refl.dot(n) < 0.25:
				refl = (refl + n * 0.8).normalized()
			b.vel = refl * spd
			b.allow_over_cap = true
			b.rally_boost_remain = maxf(b.rally_boost_remain, 0.65)
			b.rally_boost_cap = maxf(b.rally_boost_cap, 11.2)
			b.open_fine_tune(0.4)

			var key := "bmp_%d_%d" % [b.id, int(bmp["id"])]
			if not _hit_icds.has(key):
				_hit_icds[key] = 0.40
				bmp["flash"] = 0.25
				_award_points(b, 150, 10.0, bpos, "金钟!", events, false)

	# 2. Drop-Target Banks
	for bank in banks:
		var targets: Array = bank["targets"]
		var bank_hit_by: KnightBody = null
		for tgt in targets:
			if bool(tgt["lit"]):
				continue
			var tpos: Vector2 = tgt["pos"]
			for b in roster:
				if not b.in_play:
					continue
				var tip := CombatDamage.spear_tip_pos(b)
				if b.pos.distance_to(tpos) <= b.radius + TARGET_RADIUS + 0.25 or tip.distance_to(tpos) <= TARGET_RADIUS + 0.35:
					tgt["lit"] = true
					bank_hit_by = b
					_award_points(b, 200, 9.0, tpos, "圣徽", events, false)
					break
		if bank_hit_by != null:
			var all_lit := true
			for tgt in targets:
				if not bool(tgt["lit"]):
					all_lit = false
					break
			if all_lit:
				for tgt in targets:
					tgt["lit"] = false
				time_bonus += BANK_CLEAR_TIME_BONUS
				total_time_bonus += BANK_CLEAR_TIME_BONUS
				_award_points(bank_hit_by, 600, 25.0, bank_hit_by.pos, "清靶 +4秒!", events, true)

	# 3. Turbo Boost Ramps
	for ramp in ramps:
		var p0: Vector2 = ramp["p0"]
		var p1: Vector2 = ramp["p1"]
		var rdir: Vector2 = ramp["dir"]
		var hw: float = float(ramp["half_w"])
		for b in roster:
			if not b.in_play:
				continue
			var key := "ramp_%d_%d" % [b.id, int(ramp["id"])]
			if _hit_icds.has(key):
				continue
			var res := ArenaFields._closest_point_on_segment(b.pos, p0, p1)
			var cp: Vector2 = res["point"]
			if b.pos.distance_to(cp) <= hw + b.radius * 0.35:
				_hit_icds[key] = 1.2
				b.vel = rdir * RAMP_SPEED
				b.allow_over_cap = true
				b.rally_boost_remain = maxf(b.rally_boost_remain, 0.9)
				b.rally_boost_cap = maxf(b.rally_boost_cap, 11.2)
				_award_points(b, 250, 12.0, b.pos, "冲坡!", events, false)

	# 4. Central Golden Shrine (unlocked during Fever Mode!)
	if fever_remain > 0.0 and shrine_cd <= 0.0:
		for b in roster:
			if b.in_play and b.pos.distance_to(shrine_pos) <= SHRINE_RADIUS + b.radius:
				shrine_cd = 2.6
				_award_points(b, 800, 0.0, shrine_pos, "圣箱大奖!", events, true)
				for k_i in range(4):
					var ang := TAU * float(k_i) / 4.0 + _rng.randf_range(-0.2, 0.2)
					multiball_orbs.append({
						"id": _next_orb_id,
						"pos": shrine_pos + Vector2(cos(ang), sin(ang)) * 4.2,
						"age": 0.0,
					})
					_next_orb_id += 1
				break

	# 5. Multiball Orbs
	var keep_orbs: Array[Dictionary] = []
	for orb in multiball_orbs:
		orb["age"] = float(orb["age"]) + step_dt
		var opos: Vector2 = orb["pos"]
		var picker: KnightBody = null
		for b in roster:
			if b.in_play and b.pos.distance_to(opos) <= b.radius + 0.72:
				picker = b
				break
		if picker != null:
			_award_points(picker, 300, 6.0, opos, "圣珠", events, false)
		elif float(orb["age"]) < 14.0:
			keep_orbs.append(orb)
	multiball_orbs = keep_orbs

	return {"events": events, "time_bonus": time_bonus}


func get_best_target_for(pos: Vector2) -> Vector2:
	if fever_remain > 0.0 and shrine_cd <= 0.0:
		return shrine_pos
	if not multiball_orbs.is_empty():
		return multiball_orbs[0]["pos"]
	var best_pos := shrine_pos
	var best_d := INF
	for bank in banks:
		for tgt in bank["targets"]:
			if not bool(tgt["lit"]):
				var tp: Vector2 = tgt["pos"]
				var d := pos.distance_to(tp)
				if d < best_d:
					best_d = d
					best_pos = tp
	if best_d < INF:
		return best_pos
	for bmp in bumpers:
		var bp: Vector2 = bmp["pos"]
		var d := pos.distance_to(bp)
		if d < best_d:
			best_d = d
			best_pos = bp
	return best_pos
