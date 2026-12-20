class_name RingTiltMode
extends RefCounted

## Ring Tilt (疾驰挑金环) 4-knight medieval tournament jousting-ring race:
## - 90s race (last 25s Finale Frenzy with 6 active rings)
## - Gallop through levitating 3D Bronze (100), Wind (150 + speed boost), and Royal Gold (250) rings
## - Bullseye center alignment grants +50% points + 9.6 speed boost
## - Consecutive rings within 6s build Combo Multiplier (x1.5 at 3+, x2.0 at 6+, x2.5 at 10+)
## - PvP knockouts steal points (+150 killer / -80 victim, 3s fast revive)

const PLAY_SEC: float = 90.0
const FINALE_SEC: float = 25.0
const TARGET_RINGS: int = 5
const FINALE_RINGS: int = 6
const ROYAL_INTERVAL_SEC: float = 12.0
const MIN_SPEED: float = 3.5
const STREAK_WINDOW_SEC: float = 6.0
const REVIVE_DELAY_SEC: float = 3.0
const KILL_BONUS_SCORE: int = 150
const VICTIM_LOSE_SCORE: int = 80
const KILL_HEAL: float = 60.0
const KILL_ULT: float = 20.0

var rings: Array[Dictionary] = [] # {id, kind, pos, dir, radius, base_points, age}
var scores: Dictionary = {} # body_id -> int
var streaks: Dictionary = {} # body_id -> int
var streak_remains: Dictionary = {} # body_id -> float
var ring_counts: Dictionary = {} # body_id -> int
var finale_active: bool = false

var _next_ring_id: int = 1
var _royal_timer: float = 8.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func get_spawns() -> Array[Dictionary]:
	var w := PinballConstants.MAP_WIDTH
	var h := PinballConstants.MAP_HEIGHT
	return [
		{"team": "red", "pos": Vector2(6.0, 5.5), "facing": Vector2(0.94, 0.34).normalized()},
		{"team": "blue", "pos": Vector2(w - 6.0, 5.5), "facing": Vector2(-0.94, 0.34).normalized()},
		{"team": "gold", "pos": Vector2(6.0, h - 5.5), "facing": Vector2(0.94, -0.34).normalized()},
		{"team": "jade", "pos": Vector2(w - 6.0, h - 5.5), "facing": Vector2(-0.94, -0.34).normalized()},
	]


static func streak_multiplier(streak: int) -> float:
	if streak >= 10:
		return 2.5
	if streak >= 6:
		return 2.0
	if streak >= 3:
		return 1.5
	return 1.0


func _init(seed_val: int = 505) -> void:
	_rng.seed = seed_val


func reset(roster: Array[KnightBody]) -> void:
	rings.clear()
	scores.clear()
	streaks.clear()
	streak_remains.clear()
	ring_counts.clear()
	finale_active = false
	_next_ring_id = 1
	_royal_timer = 8.0
	for b in roster:
		scores[b.id] = 0
		streaks[b.id] = 0
		streak_remains[b.id] = 0.0
		ring_counts[b.id] = 0
	for _i in range(TARGET_RINGS):
		_spawn_ring("bronze")


func _spawn_ring(kind: String) -> void:
	var w := PinballConstants.MAP_WIDTH
	var h := PinballConstants.MAP_HEIGHT
	var pos := Vector2(w * 0.5, h * 0.5)
	for _attempt in range(16):
		var cand := Vector2(_rng.randf_range(5.5, w - 5.5), _rng.randf_range(3.5, h - 3.5))
		var too_close := false
		for existing in rings:
			if existing["pos"].distance_to(cand) < 5.2:
				too_close = true
				break
		if not too_close:
			pos = cand
			break
	var ang := _rng.randf_range(0.0, TAU)
	var base_pts := 100
	var rad := 1.45
	if kind == "royal":
		base_pts = 250
		rad = 1.65
	elif kind == "wind":
		base_pts = 150
		rad = 1.55
	rings.append({
		"id": _next_ring_id,
		"kind": kind,
		"pos": pos,
		"dir": Vector2(cos(ang), sin(ang)),
		"radius": rad,
		"base_points": base_pts,
		"age": 0.0,
	})
	_next_ring_id += 1


func score_of(body_id: int) -> int:
	return int(scores.get(body_id, 0))


func streak_of(body_id: int) -> int:
	return int(streaks.get(body_id, 0))


func handle_knockout(victim: KnightBody, killer: KnightBody) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var v_score := score_of(victim.id)
	var lost := mini(v_score, VICTIM_LOSE_SCORE)
	scores[victim.id] = v_score - lost
	streaks[victim.id] = 0
	streak_remains[victim.id] = 0.0
	if killer != null and killer.id != victim.id:
		scores[killer.id] = score_of(killer.id) + KILL_BONUS_SCORE
		killer.heal_hp(KILL_HEAL)
		killer.ult_energy = minf(PinballConstants.ULT_ENERGY_MAX, killer.ult_energy + KILL_ULT)
		events.append({
			"kind": "ring_score",
			"unit_id": killer.id,
			"label": killer.label,
			"pos": victim.pos,
			"points": KILL_BONUS_SCORE,
			"tag": "掠分 +%d!" % KILL_BONUS_SCORE,
			"bullseye": true,
		})
	return events


func step(dt: float, time_remain: float, roster: Array[KnightBody]) -> Array[Dictionary]:
	var step_dt := maxf(0.0, dt)
	var events: Array[Dictionary] = []

	if not finale_active and time_remain <= FINALE_SEC:
		finale_active = true
		events.append({"kind": "ring_finale"})

	for b in roster:
		if float(streak_remains.get(b.id, 0.0)) > 0.0:
			var rem := maxf(0.0, float(streak_remains[b.id]) - step_dt)
			streak_remains[b.id] = rem
			if rem <= 0.0:
				streaks[b.id] = 0

	# Spawn Royal Gold Ring periodically
	_royal_timer -= step_dt
	if _royal_timer <= 0.0:
		var has_royal := false
		for r in rings:
			if r["kind"] == "royal":
				has_royal = true
				break
		if not has_royal:
			_spawn_ring("royal")
		_royal_timer = ROYAL_INTERVAL_SEC

	var want_count := FINALE_RINGS if finale_active else TARGET_RINGS
	while rings.size() < want_count:
		var kind := "wind" if _rng.randf() < 0.28 else "bronze"
		_spawn_ring(kind)

	# Check riders piercing rings
	var keep_rings: Array[Dictionary] = []
	for ring in rings:
		ring["age"] = float(ring["age"]) + step_dt
		var rpos: Vector2 = ring["pos"]
		var rdir: Vector2 = ring["dir"]
		var rrad: float = float(ring["radius"])
		var scorer: KnightBody = null
		var is_bullseye := false

		for b in roster:
			if not b.in_play or b.speed() < MIN_SPEED:
				continue
			var tip := CombatDamage.spear_tip_pos(b)
			var dist_body := b.pos.distance_to(rpos)
			var dist_tip := tip.distance_to(rpos)
			if dist_body <= rrad + b.radius * 0.45 or dist_tip <= rrad:
				scorer = b
				var move_dir := b.vel.normalized()
				var align := absf(move_dir.dot(rdir))
				is_bullseye = (align >= 0.88 and minf(dist_body, dist_tip) <= 0.72)
				break

		if scorer != null:
			var next_streak := streak_of(scorer.id) + 1
			streaks[scorer.id] = next_streak
			streak_remains[scorer.id] = STREAK_WINDOW_SEC
			ring_counts[scorer.id] = int(ring_counts.get(scorer.id, 0)) + 1
			var mul := streak_multiplier(next_streak) * (1.5 if is_bullseye else 1.0)
			var pts := int(round(float(ring["base_points"]) * mul))
			scores[scorer.id] = score_of(scorer.id) + pts
			if is_bullseye or ring["kind"] == "wind" or ring["kind"] == "royal":
				scorer.ring_tilt_boost_remain = maxf(scorer.ring_tilt_boost_remain, 2.4)
			var tag := "红心 +%d!" % pts if is_bullseye else ("御环 +%d!" % pts if ring["kind"] == "royal" else "+%d" % pts)
			events.append({
				"kind": "ring_score",
				"unit_id": scorer.id,
				"label": scorer.label,
				"pos": rpos,
				"points": pts,
				"tag": tag,
				"bullseye": is_bullseye or ring["kind"] == "royal",
				"streak": next_streak,
			})
		else:
			keep_rings.append(ring)
	rings = keep_rings

	return events


func get_best_ring_for(pos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_score := INF
	for r in rings:
		var d := pos.distance_to(r["pos"])
		var bonus := 6.0 if r["kind"] == "royal" else (2.5 if r["kind"] == "wind" else 0.0)
		var sc := d - bonus
		if sc < best_score:
			best_score = sc
			best = r
	return best


func get_leader(roster: Array[KnightBody]) -> KnightBody:
	var best: KnightBody = null
	var best_s := -1
	for b in roster:
		var s := score_of(b.id)
		if s > best_s:
			best_s = s
			best = b
	return best
