class_name BombTagMode
extends RefCounted

## Bomb Tag (炙弹传劫) 8-knight FFA hot-potato elimination mode:
## - 8 distinct teams spawn in a ring around the arena
## - After 1.6s grace, 1-2 hot bombs ignite on random live riders (8.5s..6.5s fuse)
## - Bomb carriers gain +26% speed & +32% turn boost; bumping or hitting another rider passes the bomb!
## - Clutch pass (<2.0s fuse) grants +15 Ult and extends fuse to 2.2s
## - Normal combat is non-lethal (HP floors at 25% + 18 HP/s regen); bomb explosion eliminates carrier!
## - Shrinking Flame Safe Zone accelerates fuse burn 1.45x and pushes riders inward

const PLAY_SEC: float = 120.0
const GRACE_SEC: float = 1.6
const PASS_IMMUNE_SEC: float = 1.15
const CLUTCH_THRESHOLD: float = 2.0
const CLUTCH_MIN_FUSE: float = 2.2
const PASS_SEP_SPEED: float = 5.8
const BLAST_RADIUS: float = 4.6
const BLAST_PUSH: float = 11.4
const HAZARD_FUSE_RATE: float = 1.45
const HAZARD_PUSH_ACCEL: float = 10.5
const NONLETHAL_HP_RATIO: float = 0.25
const REGEN_PER_SEC: float = 18.0

const TEAM_ORDER: Array[String] = ["red", "blue", "gold", "jade", "purple", "orange", "teal", "rose"]

var round_num: int = 1
var round_phase: String = "grace" # "grace" | "ticking"
var grace_remain: float = GRACE_SEC
var bombs: Array[Dictionary] = [] # {id, holder_id, fuse_remain, fuse_total}
var rider_states: Dictionary = {} # body_id -> {eliminated, rank, pass_immune, pass_count, clutch_count}
var eliminated_count: int = 0

var _next_bomb_id: int = 1
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func spawn_ring() -> Array[Dictionary]:
	var w := PinballConstants.MAP_WIDTH
	var h := PinballConstants.MAP_HEIGHT
	var cx := w * 0.5
	var cy := h * 0.5
	return [
		{"team": "red", "pos": Vector2(6.5, cy), "facing": Vector2(1.0, 0.0)},
		{"team": "blue", "pos": Vector2(13.0, 4.2), "facing": Vector2(0.6, 0.8).normalized()},
		{"team": "gold", "pos": Vector2(cx, 3.4), "facing": Vector2(0.0, 1.0)},
		{"team": "jade", "pos": Vector2(29.2, 5.0), "facing": Vector2(-0.6, 0.8).normalized()},
		{"team": "purple", "pos": Vector2(w - 6.5, cy), "facing": Vector2(-1.0, 0.0)},
		{"team": "orange", "pos": Vector2(w - 13.0, h - 4.2), "facing": Vector2(-0.6, -0.8).normalized()},
		{"team": "teal", "pos": Vector2(cx, h - 3.4), "facing": Vector2(0.0, -1.0)},
		{"team": "rose", "pos": Vector2(w - 29.2, h - 5.0), "facing": Vector2(0.6, -0.8).normalized()},
	]


func _init(seed_val: int = 404) -> void:
	_rng.seed = seed_val


func reset(roster: Array[KnightBody]) -> void:
	round_num = 1
	round_phase = "grace"
	grace_remain = GRACE_SEC
	bombs.clear()
	rider_states.clear()
	eliminated_count = 0
	_next_bomb_id = 1
	for b in roster:
		b.bomb_carrier_active = false
		rider_states[b.id] = {
			"eliminated": false,
			"rank": 1,
			"pass_immune": 0.0,
			"pass_count": 0,
			"clutch_count": 0,
		}


func safe_rect() -> Dictionary:
	var w := PinballConstants.MAP_WIDTH
	var h := PinballConstants.MAP_HEIGHT
	if eliminated_count <= 0:
		return {"min_x": 0.0, "max_x": w, "min_y": 0.0, "max_y": h, "active": false, "stage": 0}
	if eliminated_count <= 2:
		return {"min_x": 3.6, "max_x": w - 3.6, "min_y": 1.8, "max_y": h - 1.8, "active": true, "stage": 1}
	if eliminated_count <= 4:
		return {"min_x": 7.2, "max_x": w - 7.2, "min_y": 3.3, "max_y": h - 3.3, "active": true, "stage": 2}
	return {"min_x": 10.6, "max_x": w - 10.6, "min_y": 4.6, "max_y": h - 4.6, "active": true, "stage": 3}


func _find_body(roster: Array[KnightBody], uid: int) -> KnightBody:
	for b in roster:
		if b.id == uid:
			return b
	return null


func _is_holding(body_id: int) -> bool:
	for bm in bombs:
		if int(bm["holder_id"]) == body_id:
			return true
	return false


func _get_bomb_of(body_id: int) -> Dictionary:
	for bm in bombs:
		if int(bm["holder_id"]) == body_id:
			return bm
	return {}


func _ignite_bombs(roster: Array[KnightBody], events: Array[Dictionary]) -> void:
	var alive: Array[KnightBody] = []
	for b in roster:
		if b.in_play and not bool(rider_states.get(b.id, {}).get("eliminated", false)):
			alive.append(b)
	if alive.size() <= 1:
		return
	var count := 2 if alive.size() >= 6 else 1
	var fuse := clampf(9.0 - float(round_num - 1) * 0.45, 6.2, 9.0)
	bombs.clear()
	var bag := alive.duplicate()
	for _i in range(mini(count, bag.size())):
		var idx := _rng.randi_range(0, bag.size() - 1)
		var carrier: KnightBody = bag[idx]
		bag.remove_at(idx)
		bombs.append({
			"id": _next_bomb_id,
			"holder_id": carrier.id,
			"fuse_remain": fuse,
			"fuse_total": fuse,
		})
		_next_bomb_id += 1
		events.append({
			"kind": "bomb_ignite",
			"holder_id": carrier.id,
			"label": carrier.label,
			"pos": carrier.pos,
		})
	round_phase = "ticking"


func step(dt: float, roster: Array[KnightBody], hits: Array[Dictionary]) -> Dictionary:
	var step_dt := maxf(0.0, dt)
	var events: Array[Dictionary] = []
	var sr := safe_rect()

	# Keep non-eliminated knights alive (25% HP floor + passive regen) & enforce shrinking safe zone
	var alive_list: Array[KnightBody] = []
	for b in roster:
		var st: Dictionary = rider_states.get(b.id, {})
		if bool(st.get("eliminated", false)):
			b.in_play = false
			b.bomb_carrier_active = false
			continue
		if b.in_play:
			alive_list.append(b)
			var floor_hp := b.max_hp * NONLETHAL_HP_RATIO
			if b.hp < floor_hp:
				b.hp = floor_hp
			b.heal_hp(REGEN_PER_SEC * step_dt)
			if float(st.get("pass_immune", 0.0)) > 0.0:
				st["pass_immune"] = maxf(0.0, float(st["pass_immune"]) - step_dt)
			b.bomb_carrier_active = _is_holding(b.id)
			# Safe rect push inward
			if sr["active"]:
				var push := Vector2.ZERO
				if b.pos.x < float(sr["min_x"]):
					push.x += 1.0
				elif b.pos.x > float(sr["max_x"]):
					push.x -= 1.0
				if b.pos.y < float(sr["min_y"]):
					push.y += 1.0
				elif b.pos.y > float(sr["max_y"]):
					push.y -= 1.0
				if push.length_squared() > 0.0:
					b.vel += push.normalized() * (HAZARD_PUSH_ACCEL * step_dt)

	if alive_list.size() <= 1:
		var win_team := alive_list[0].team if not alive_list.is_empty() else "red"
		return {"ended": true, "winner": win_team, "reason": "%s队活到最后，炙弹夺冠！" % ModeCatalog.team_zh(win_team), "events": events}

	if round_phase == "grace":
		grace_remain -= step_dt
		if grace_remain <= 0.0:
			_ignite_bombs(roster, events)
		return {"ended": false, "winner": "", "reason": "", "events": events}

	# Check pass transfers via proximity or combat hits
	for bm in bombs:
		var holder := _find_body(roster, int(bm["holder_id"]))
		if holder == null or not holder.in_play:
			continue
		var receiver: KnightBody = null
		# Direct body contact or weapon hit pass
		for other in alive_list:
			if other.id == holder.id or _is_holding(other.id):
				continue
			var ost: Dictionary = rider_states[other.id]
			if float(ost["pass_immune"]) > 0.0:
				continue
			if holder.pos.distance_to(other.pos) <= holder.radius + other.radius + 0.35:
				receiver = other
				break
		if receiver == null:
			for h in hits:
				if int(h.get("source_id", -1)) == holder.id:
					var vic := _find_body(roster, int(h.get("victim_id", -1)))
					if vic != null and vic.in_play and not _is_holding(vic.id) and float(rider_states[vic.id]["pass_immune"]) <= 0.0:
						receiver = vic
						break
		if receiver != null:
			var clutch := float(bm["fuse_remain"]) <= CLUTCH_THRESHOLD
			if clutch:
				bm["fuse_remain"] = maxf(float(bm["fuse_remain"]), CLUTCH_MIN_FUSE)
				holder.ult_energy = minf(PinballConstants.ULT_ENERGY_MAX, holder.ult_energy + 15.0)
				rider_states[holder.id]["clutch_count"] = int(rider_states[holder.id]["clutch_count"]) + 1
			else:
				holder.ult_energy = minf(PinballConstants.ULT_ENERGY_MAX, holder.ult_energy + 8.0)
			rider_states[holder.id]["pass_count"] = int(rider_states[holder.id]["pass_count"]) + 1
			rider_states[holder.id]["pass_immune"] = PASS_IMMUNE_SEC
			bm["holder_id"] = receiver.id
			holder.bomb_carrier_active = false
			receiver.bomb_carrier_active = true
			var sep := (holder.pos - receiver.pos).normalized() if holder.pos.distance_to(receiver.pos) > PinballConstants.EPS else Vector2.RIGHT
			holder.vel = sep * PASS_SEP_SPEED
			receiver.vel = -sep * (PASS_SEP_SPEED * 0.7)
			events.append({
				"kind": "bomb_pass",
				"from_label": holder.label,
				"to_label": receiver.label,
				"p0": holder.pos,
				"p1": receiver.pos,
				"clutch": clutch,
			})

	# Tick bomb fuses & detonate expired bombs
	var remaining_bombs: Array[Dictionary] = []
	var exploded_any := false
	for bm in bombs:
		var holder := _find_body(roster, int(bm["holder_id"]))
		if holder == null or not holder.in_play:
			continue
		var rate := 1.0
		if sr["active"] and (
			holder.pos.x < float(sr["min_x"]) or holder.pos.x > float(sr["max_x"])
			or holder.pos.y < float(sr["min_y"]) or holder.pos.y > float(sr["max_y"])
		):
			rate = HAZARD_FUSE_RATE
		bm["fuse_remain"] = float(bm["fuse_remain"]) - step_dt * rate
		if float(bm["fuse_remain"]) <= 0.0:
			exploded_any = true
			eliminated_count += 1
			var rank := maxi(1, roster.size() - eliminated_count + 1)
			rider_states[holder.id]["eliminated"] = true
			rider_states[holder.id]["rank"] = rank
			holder.in_play = false
			holder.hp = 0.0
			holder.vel = Vector2.ZERO
			holder.deaths += 1
			holder.bomb_carrier_active = false
			# Blast shockwave pushes nearby riders away
			for other in alive_list:
				if other.id == holder.id or not other.in_play:
					continue
				var d := other.pos - holder.pos
				if d.length() <= BLAST_RADIUS and d.length() > PinballConstants.EPS:
					other.vel = d.normalized() * BLAST_PUSH
					other.allow_over_cap = true
			events.append({
				"kind": "bomb_explode",
				"victim_id": holder.id,
				"victim_label": holder.label,
				"victim_team": holder.team,
				"pos": holder.pos,
				"rank": rank,
			})
		else:
			remaining_bombs.append(bm)
	bombs = remaining_bombs

	if exploded_any and bombs.is_empty():
		round_num += 1
		round_phase = "grace"
		grace_remain = GRACE_SEC

	# Re-check alive survivors
	var survivors: Array[KnightBody] = []
	for b in roster:
		if b.in_play and not bool(rider_states.get(b.id, {}).get("eliminated", false)):
			survivors.append(b)
	if survivors.size() <= 1:
		var win_team := survivors[0].team if not survivors.is_empty() else "red"
		return {"ended": true, "winner": win_team, "reason": "%s队活到最后，炙弹夺冠！" % ModeCatalog.team_zh(win_team), "events": events}

	return {"ended": false, "winner": "", "reason": "", "events": events}


func alive_count(roster: Array[KnightBody]) -> int:
	var n := 0
	for b in roster:
		if b.in_play and not bool(rider_states.get(b.id, {}).get("eliminated", false)):
			n += 1
	return n
