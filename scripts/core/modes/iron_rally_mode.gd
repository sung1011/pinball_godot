class_name IronRallyMode
extends RefCounted

## Iron Rally (铁蹄狂飙) 8-knight 3-lap medieval racetrack sprint:
## - Central rounded-rect stone island splits the 43.45 x 20 arena into a fast clockwise oval track
## - 6 strict sequential clockwise checkpoints (CP1 -> CP2 -> CP3 -> CP4 -> CP5 -> CP0 +1 lap)
## - 3 Cyan-Jade Boost Pads (10.2 surge), Slipstream Drafting behind ahead riders,
##   North Inner Mud & periodic erupting Lava Vent shortcut hazard
## - Combat allowed with 3s fast revive at last checkpoint & Kill Surge (+45 HP, +25 Ult, 9.8 speed)
## - First rider to finish 3 laps wins (150s max)

const TARGET_LAPS: int = 3
const PLAY_SEC: float = 150.0
const REVIVE_DELAY_SEC: float = 3.0
const PAD_SPEED: float = 10.2
const PAD_BOOST_SEC: float = 1.15
const DRAFT_SPEED: float = 9.4
const KILL_HEAL: float = 45.0
const KILL_ULT: float = 25.0
const KILL_SURGE_CAP: float = 9.8
const KILL_SURGE_SEC: float = 2.0

const ISLAND_MIN_X: float = 10.6
const ISLAND_MAX_X: float = 32.85
const ISLAND_MIN_Y: float = 6.5
const ISLAND_MAX_Y: float = 13.5
const ISLAND_CORNER_R: float = 1.8

const LAVA_VENT_POS: Vector2 = Vector2(21.725, 5.25)
const LAVA_VENT_RADIUS: float = 1.85
const LAVA_CYCLE_SEC: float = 5.5
const LAVA_WARN_SEC: float = 1.2

var rider_progress: Dictionary = {} # body_id -> {lap: int, next_cp: int, total_cp: int, finished: bool, finish_time: float, last_cp_pos: Vector2, last_cp_dir: Vector2}
var pad_icds: Dictionary = {} # "bodyId_padId" -> float
var lava_timer: float = 0.0
var lava_warning: bool = false
var lava_burst_flash: float = 0.0
var winner_id: int = -1


static func get_checkpoints() -> Array[Dictionary]:
	var cx := PinballConstants.MAP_WIDTH * 0.5
	return [
		{"index": 0, "name": "起终点拱门", "axis": "x", "pos": Vector2(cx, 16.75), "half_span": 3.3, "dir": Vector2.RIGHT},
		{"index": 1, "name": "东南入弯门", "axis": "y", "pos": Vector2(38.0, 13.6), "half_span": 5.3, "dir": Vector2.UP},
		{"index": 2, "name": "东北出弯门", "axis": "y", "pos": Vector2(38.0, 6.4), "half_span": 5.3, "dir": Vector2.LEFT},
		{"index": 3, "name": "北岭竞速门", "axis": "x", "pos": Vector2(cx, 3.25), "half_span": 3.3, "dir": Vector2.LEFT},
		{"index": 4, "name": "西北入弯门", "axis": "y", "pos": Vector2(5.4, 6.4), "half_span": 5.3, "dir": Vector2.DOWN},
		{"index": 5, "name": "西南冲刺门", "axis": "y", "pos": Vector2(5.4, 13.6), "half_span": 5.3, "dir": Vector2.RIGHT},
	]


static func get_boost_pads() -> Array[Dictionary]:
	return [
		{"id": 1, "p0": Vector2(24.5, 16.8), "p1": Vector2(29.8, 16.8), "half_w": 1.35, "dir": Vector2.RIGHT},
		{"id": 2, "p0": Vector2(24.0, 2.3), "p1": Vector2(18.5, 2.3), "half_w": 1.25, "dir": Vector2.LEFT},
		{"id": 3, "p0": Vector2(11.5, 16.8), "p1": Vector2(16.5, 16.8), "half_w": 1.35, "dir": Vector2.RIGHT},
	]


static func get_spawns() -> Array[Dictionary]:
	var teams: Array[String] = BombTagMode.TEAM_ORDER
	var spots: Array[Vector2] = [
		Vector2(17.5, 15.2),
		Vector2(19.8, 15.2),
		Vector2(19.8, 18.2),
		Vector2(17.5, 18.2),
		Vector2(15.2, 15.2),
		Vector2(15.2, 18.2),
		Vector2(12.8, 15.4),
		Vector2(12.8, 18.0),
	]
	var out: Array[Dictionary] = []
	for i in range(teams.size()):
		out.append({"team": teams[i], "pos": spots[i], "facing": Vector2.RIGHT})
	return out


func reset(roster: Array[KnightBody]) -> void:
	rider_progress.clear()
	pad_icds.clear()
	lava_timer = 0.0
	lava_warning = false
	lava_burst_flash = 0.0
	winner_id = -1
	for b in roster:
		rider_progress[b.id] = {
			"lap": 1,
			"next_cp": 1, # Start behind CP0/racing east toward CP1
			"total_cp": 0,
			"finished": false,
			"finish_time": 0.0,
			"last_cp_pos": b.spawn_pos,
			"last_cp_dir": Vector2.RIGHT,
		}


func lap_of(body_id: int) -> int:
	return int(rider_progress.get(body_id, {}).get("lap", 1))


func next_checkpoint_for(body_id: int) -> Dictionary:
	var cps := get_checkpoints()
	var idx: int = int(rider_progress.get(body_id, {}).get("next_cp", 1))
	return cps[clampi(idx, 0, cps.size() - 1)]


func progress_score_of(body: KnightBody) -> float:
	var pr: Dictionary = rider_progress.get(body.id, {})
	if pr.is_empty():
		return 0.0
	var total_cp: int = int(pr["total_cp"])
	var cp := next_checkpoint_for(body.id)
	var cp_pos: Vector2 = cp["pos"]
	var dist := body.pos.distance_to(cp_pos)
	var fin_bonus := 1000.0 - float(pr["finish_time"]) if bool(pr["finished"]) else 0.0
	return fin_bonus + float(total_cp) * 40.0 - dist


func rank_of(body: KnightBody, roster: Array[KnightBody]) -> int:
	var my_sc := progress_score_of(body)
	var r := 1
	for other in roster:
		if other.id != body.id and progress_score_of(other) > my_sc:
			r += 1
	return r


func get_leader(roster: Array[KnightBody]) -> KnightBody:
	var best: KnightBody = null
	var best_sc := -INF
	for b in roster:
		var sc := progress_score_of(b)
		if sc > best_sc:
			best_sc = sc
			best = b
	return best


func handle_knockout(victim: KnightBody, killer: KnightBody) -> void:
	var pr: Dictionary = rider_progress.get(victim.id, {})
	if not pr.is_empty():
		victim.spawn_pos = pr["last_cp_pos"]
		victim.spawn_facing = pr["last_cp_dir"]
	if killer != null and killer.id != victim.id and killer.in_play:
		killer.heal_hp(KILL_HEAL)
		killer.ult_energy = minf(PinballConstants.ULT_ENERGY_MAX, killer.ult_energy + KILL_ULT)
		killer.rally_boost_remain = maxf(killer.rally_boost_remain, KILL_SURGE_SEC)
		killer.rally_boost_cap = maxf(killer.rally_boost_cap, KILL_SURGE_CAP)


func step(dt: float, play_elapsed: float, roster: Array[KnightBody]) -> Dictionary:
	var step_dt := maxf(0.0, dt)
	var events: Array[Dictionary] = []
	var hits: Array[Dictionary] = []
	var cps := get_checkpoints()
	var pads := get_boost_pads()

	for k in pad_icds.keys():
		var rem: float = float(pad_icds[k]) - step_dt
		if rem <= 0.0:
			pad_icds.erase(k)
		else:
			pad_icds[k] = rem

	# 1. Lava Vent hazard cycle on north inner lane
	lava_burst_flash = maxf(0.0, lava_burst_flash - step_dt)
	lava_timer += step_dt
	lava_warning = lava_timer >= (LAVA_CYCLE_SEC - LAVA_WARN_SEC)
	if lava_timer >= LAVA_CYCLE_SEC:
		lava_timer -= LAVA_CYCLE_SEC
		lava_warning = false
		lava_burst_flash = 0.45
		events.append({"kind": "rally_lava", "pos": LAVA_VENT_POS})
		for b in roster:
			if b.in_play and b.airborne_height <= 0.2 and b.pos.distance_to(LAVA_VENT_POS) <= LAVA_VENT_RADIUS + b.radius:
				var loss := b.apply_hp_loss(26.0)
				b.apply_slow(0.65, 0.85)
				if float(loss["hp_lost"]) > 0.0 or float(loss["shield_absorbed"]) > 0.0:
					hits.append({
						"victim_id": b.id,
						"source_id": -1,
						"damage": float(loss["hp_lost"]),
						"shield_absorbed": float(loss["shield_absorbed"]),
						"hit_kind": "skill",
						"tag": "熔岩喷口!",
						"no_ult_credit": true,
						"pos": LAVA_VENT_POS,
					})

	# 2. Checkpoints, Boost Pads, Mud slowdown, Slipstream Drafting
	for b in roster:
		if not b.in_play:
			continue
		var pr: Dictionary = rider_progress.get(b.id, {})
		if pr.is_empty():
			continue

		# Mud zone (north inner lane around lava vent)
		if b.airborne_height <= 0.1 and b.pos.x >= 16.0 and b.pos.x <= 27.5 and b.pos.y >= 4.2 and b.pos.y <= 6.5:
			b.apply_slow(0.84, 0.12)

		# Boost Pads
		for pad in pads:
			var key := "%d_%d" % [b.id, int(pad["id"])]
			if pad_icds.has(key):
				continue
			var p0: Vector2 = pad["p0"]
			var p1: Vector2 = pad["p1"]
			var res := ArenaFields._closest_point_on_segment(b.pos, p0, p1)
			var cp_pt: Vector2 = res["point"]
			if b.pos.distance_to(cp_pt) <= float(pad["half_w"]) + b.radius * 0.4:
				pad_icds[key] = 0.85
				var pdir: Vector2 = pad["dir"]
				b.rally_boost_remain = maxf(b.rally_boost_remain, PAD_BOOST_SEC)
				b.rally_boost_cap = maxf(b.rally_boost_cap, PAD_SPEED)
				b.vel = pdir * maxf(b.speed() + 1.8, PAD_SPEED)
				b.allow_over_cap = true
				events.append({"kind": "rally_pad", "pos": b.pos, "unit_id": b.id})

		# Slipstream drafting behind an ahead rider
		var b_spd := b.speed()
		if b_spd > 4.5:
			var b_dir := b.vel / b_spd
			for other in roster:
				if other.id == b.id or not other.in_play:
					continue
				var delta := other.pos - b.pos
				var dist := delta.length()
				if dist >= 2.2 and dist <= 7.5 and (delta / dist).dot(b_dir) >= 0.90:
					b.rally_boost_remain = maxf(b.rally_boost_remain, 0.35)
					b.rally_boost_cap = maxf(b.rally_boost_cap, DRAFT_SPEED)
					break

		# Checkpoint gate crossing
		var cp_idx: int = int(pr["next_cp"])
		var cp: Dictionary = cps[cp_idx]
		var cp_pos: Vector2 = cp["pos"]
		var axis: String = cp["axis"]
		var half_span: float = float(cp["half_span"])
		var passed := false
		if axis == "x":
			passed = absf(b.pos.x - cp_pos.x) <= 2.1 and absf(b.pos.y - cp_pos.y) <= half_span
		else:
			passed = absf(b.pos.y - cp_pos.y) <= 2.1 and absf(b.pos.x - cp_pos.x) <= half_span

		if passed:
			pr["total_cp"] = int(pr["total_cp"]) + 1
			pr["last_cp_pos"] = cp_pos
			pr["last_cp_dir"] = cp["dir"]
			if cp_idx == 0:
				var cur_lap: int = int(pr["lap"])
				if cur_lap >= TARGET_LAPS:
					pr["finished"] = true
					pr["finish_time"] = play_elapsed
					if winner_id < 0:
						winner_id = b.id
						events.append({
							"kind": "rally_finish",
							"unit_id": b.id,
							"label": b.label,
							"team": b.team,
							"pos": b.pos,
						})
						return {
							"ended": true,
							"winner": b.team,
							"reason": "%s 率先完成 %d 圈铁蹄狂飙夺冠！" % [b.label, TARGET_LAPS],
							"hits": hits,
							"events": events,
						}
				else:
					pr["lap"] = cur_lap + 1
					events.append({
						"kind": "rally_lap",
						"unit_id": b.id,
						"label": b.label,
						"lap": pr["lap"],
						"pos": b.pos,
					})
			pr["next_cp"] = (cp_idx + 1) % cps.size()

	return {"ended": false, "winner": "", "reason": "", "hits": hits, "events": events}
