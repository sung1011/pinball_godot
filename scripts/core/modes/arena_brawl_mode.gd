class_name ArenaBrawlMode
extends RefCounted

## Arena Brawl (破阵擂台) 2v2 arcade mode:
## - First to 6 kills wins (105s match, 3s respawn with min 32% ult)
## - 4 Blazing Lava Pits on north/south flanks: pushed/CC'd enemies suffer instant Ring-Out KO!
##   Self-touch bounces safely inward with minor singe (never self-lethal).
## - War Energy Orbs (mega center spawns + spark combat drops): grant Ult, CD refund, Heal & Speed!

const KILL_LIMIT: int = 6
const MATCH_POINT: int = 5
const PLAY_SEC: float = 105.0
const RESPAWN_SEC: float = 3.0
const RESPAWN_MIN_ULT: float = 32.0
const PUSH_WINDOW_SEC: float = 2.4

const MEGA_ULT: float = 38.0
const MEGA_CD_REFUND: float = 3.0
const MEGA_HEAL: float = 28.0
const MEGA_SPEED_SEC: float = 2.2

const SPARK_ULT: float = 18.0
const SPARK_CD_REFUND: float = 1.5
const SPARK_HEAL: float = 14.0
const SPARK_SPEED_SEC: float = 1.2

var orbs: Array[Dictionary] = []
var _next_orb_id: int = 1
var _mega_timer: float = 1.5
var _mega_cursor: int = 0
var _drop_icds: Dictionary = {}
var _bounce_icds: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func get_pits() -> Array[Dictionary]:
	var w := PinballConstants.MAP_WIDTH
	var h := PinballConstants.MAP_HEIGHT
	return [
		{"id": 0, "pos": Vector2(w * 0.31, 1.38), "radius": 1.62, "side": "north"},
		{"id": 1, "pos": Vector2(w * 0.69, 1.38), "radius": 1.62, "side": "north"},
		{"id": 2, "pos": Vector2(w * 0.31, h - 1.38), "radius": 1.62, "side": "south"},
		{"id": 3, "pos": Vector2(w * 0.69, h - 1.38), "radius": 1.62, "side": "south"},
	]


static func _mega_spots() -> Array[Vector2]:
	var w := PinballConstants.MAP_WIDTH
	var cy := PinballConstants.MAP_HEIGHT * 0.5
	return [Vector2(w * 0.50, cy), Vector2(w * 0.38, cy), Vector2(w * 0.62, cy)]


func _init(seed_val: int = 101) -> void:
	_rng.seed = seed_val


func reset() -> void:
	orbs.clear()
	_next_orb_id = 1
	_mega_timer = 1.5
	_mega_cursor = 0
	_drop_icds.clear()
	_bounce_icds.clear()


func spawn_orb(kind: String, pos: Vector2, drop_victim_id: int = -1) -> Dictionary:
	var safe := _clamp_safe_pos(pos) if kind != "mega" else pos
	var orb := {
		"id": _next_orb_id,
		"kind": kind,
		"pos": safe,
		"radius": 0.66 if kind == "mega" else 0.44,
		"age": 0.0,
		"life": 22.0 if kind == "mega" else 14.0,
		"drop_victim_id": drop_victim_id,
	}
	_next_orb_id += 1
	orbs.append(orb)
	if orbs.size() > 9:
		var removed := false
		for i in range(orbs.size()):
			if orbs[i]["kind"] == "spark":
				orbs.remove_at(i)
				removed = true
				break
		if not removed:
			orbs.pop_front()
	return orb


func _clamp_safe_pos(p: Vector2) -> Vector2:
	var cx := clampf(p.x, 3.2, PinballConstants.MAP_WIDTH - 3.2)
	var cy := clampf(p.y, 3.8, PinballConstants.MAP_HEIGHT - 3.8)
	for pit in get_pits():
		var pit_pos: Vector2 = pit["pos"]
		var d := Vector2(cx, cy) - pit_pos
		var dist := d.length()
		var min_d := float(pit["radius"]) + 1.4
		if dist < min_d:
			if dist < PinballConstants.EPS:
				cy = pit_pos.y + (min_d if pit["side"] == "north" else -min_d)
			else:
				var pushed := pit_pos + (d / dist) * min_d
				cx = pushed.x
				cy = pushed.y
	return Vector2(clampf(cx, 3.0, PinballConstants.MAP_WIDTH - 3.0), clampf(cy, 3.6, PinballConstants.MAP_HEIGHT - 3.6))


func on_combat_hits(hits: Array[Dictionary], bodies: Array[KnightBody]) -> void:
	for hit in hits:
		var dmg: float = float(hit.get("damage", 0.0))
		var vic_id: int = int(hit.get("victim_id", -1))
		var src_id: int = int(hit.get("source_id", -1))
		if dmg < 12.0 or vic_id < 0 or vic_id == src_id:
			continue
		if _drop_icds.has(vic_id):
			continue
		var victim: KnightBody = null
		for b in bodies:
			if b.id == vic_id:
				victim = b
				break
		if victim == null or not victim.in_play:
			continue
		_drop_icds[vic_id] = 1.35
		var ang := _rng.randf_range(0.0, TAU)
		spawn_orb("spark", victim.pos + Vector2(cos(ang), sin(ang)) * 1.45, vic_id)


func on_knockout_drop(pos: Vector2, victim_id: int) -> void:
	for sign_v in [-1.0, 1.0]:
		var ang := (0.25 if sign_v > 0.0 else PI - 0.25) + _rng.randf_range(-0.25, 0.25)
		spawn_orb("spark", pos + Vector2(cos(ang) * 1.2, sin(ang) * 0.9), victim_id)


func step(dt: float, bodies: Array[KnightBody], play_elapsed: float) -> Dictionary:
	var step_dt := maxf(0.0, dt)
	var hits: Array[Dictionary] = []
	var events: Array[Dictionary] = []
	var cd_refunds: Array[Dictionary] = []

	for dict in [_drop_icds, _bounce_icds]:
		for k in dict.keys():
			var rem: float = float(dict[k]) - step_dt
			if rem <= 0.0:
				dict.erase(k)
			else:
				dict[k] = rem

	# 1. Spawn center Mega War Orbs periodically
	_mega_timer -= step_dt
	if _mega_timer <= 0.0:
		var mega_count := 0
		for o in orbs:
			if o["kind"] == "mega":
				mega_count += 1
		if mega_count < 2:
			var spots := _mega_spots()
			for attempt in range(spots.size()):
				var spot := spots[(_mega_cursor + attempt) % spots.size()]
				var occ := false
				for o in orbs:
					if o["pos"].distance_to(spot) < 1.6:
						occ = true
						break
				if not occ:
					spawn_orb("mega", spot)
					_mega_cursor = (_mega_cursor + attempt + 1) % spots.size()
					break
		_mega_timer = 6.8

	# 2. Check 4 Lava Pits
	var pits := get_pits()
	for b in bodies:
		if not b.in_play or b.hp <= 0.0 or b.invincible_remain > 0.0 or b.airborne_height > 0.1:
			continue
		for pit in pits:
			var pit_pos: Vector2 = pit["pos"]
			var pit_r: float = float(pit["radius"])
			if b.pos.distance_to(pit_pos) > pit_r:
				continue
			var pushed_recently := false
			for att_id in b.recent_damage_by.keys():
				if play_elapsed - float(b.recent_damage_by[att_id]) <= PUSH_WINDOW_SEC:
					pushed_recently = true
					break
			var forced_in := pushed_recently or b.stun_remain > 0.0 or b.hook_yank_remain > 0.0 or b.wall_slam_remain > 0.0
			if forced_in:
				var loss := b.apply_hp_loss(b.hp + 999.0, 1.0)
				hits.append({
					"victim_id": b.id,
					"source_id": b.last_attacker_id,
					"victim_label": b.label,
					"source_label": "烈焰熔坑",
					"damage": maxf(1.0, float(loss["hp_lost"])),
					"shield_absorbed": float(loss["shield_absorbed"]),
					"hit_kind": "skill",
					"tag": "熔坑绝杀!",
					"no_ult_credit": true,
					"pos": pit_pos,
				})
				events.append({"kind": "pit_ko", "pos": pit_pos, "victim_label": b.label})
				break
			elif not _bounce_icds.has(b.id):
				_bounce_icds[b.id] = 0.7
				var inward_y := 1.0 if pit["side"] == "north" else -1.0
				b.pos.y = pit_pos.y + inward_y * (pit_r + 0.24)
				b.vel.y = inward_y * maxf(6.4, absf(b.vel.y))
				var non_lethal := maxf(0.0, b.hp - 20.0)
				if non_lethal > 0.0:
					b.apply_hp_loss(minf(12.0, non_lethal))
				events.append({"kind": "ring_pulse", "pos": b.pos, "color": Color(1.0, 0.42, 0.12), "r": 2.0})
			break

	# 3. Orb pickups
	var keep_orbs: Array[Dictionary] = []
	for orb in orbs:
		var age: float = float(orb["age"]) + step_dt
		if age >= float(orb["life"]):
			continue
		orb["age"] = age
		var picker: KnightBody = null
		var best_d := INF
		var opos: Vector2 = orb["pos"]
		var orad: float = float(orb["radius"])
		for b in bodies:
			if not b.in_play or b.hp <= 0.0:
				continue
			if int(orb["drop_victim_id"]) == b.id and age < 0.45:
				continue
			var d := b.pos.distance_to(opos)
			if d <= b.radius + orad + 0.28 and d < best_d:
				best_d = d
				picker = b
		if picker != null:
			var is_mega: bool = orb["kind"] == "mega"
			var ult_add := MEGA_ULT if is_mega else SPARK_ULT
			var cd_ref := MEGA_CD_REFUND if is_mega else SPARK_CD_REFUND
			var heal_add := MEGA_HEAL if is_mega else SPARK_HEAL
			var spd_sec := MEGA_SPEED_SEC if is_mega else SPARK_SPEED_SEC
			picker.ult_energy = minf(PinballConstants.ULT_ENERGY_MAX, picker.ult_energy + ult_add)
			var healed := picker.heal_hp(heal_add)
			picker.potion_speed_remain = maxf(picker.potion_speed_remain, spd_sec)
			cd_refunds.append({"unit_id": picker.id, "seconds": cd_ref})
			events.append({
				"kind": "brawl_orb",
				"orb_kind": orb["kind"],
				"unit_id": picker.id,
				"unit_label": picker.label,
				"pos": opos,
				"healed": healed,
				"ult_add": ult_add,
			})
		else:
			keep_orbs.append(orb)
	orbs = keep_orbs

	return {"hits": hits, "events": events, "cd_refunds": cd_refunds}


func get_nearest_orb(pos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for o in orbs:
		var d := pos.distance_to(o["pos"])
		var score := d - (3.5 if o["kind"] == "mega" else 0.0)
		if score < best_d:
			best_d = score
			best = o
	return best
