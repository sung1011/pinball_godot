class_name ArenaFields
extends RefCounted

## Persistent arena field entities spawned by hero skills:
## - Ring: trap_cages (囚环), magnet_wells (沉磁井)
## - Well: rope_stakes (索桩), well_webs (天罗蛛网)
## - Mirror: mirror_walls (镜壁)
## - Quake: quake_fissures (裂地/碎岩)
## - Gale: gale_boomerangs (旋镰), gale_slipstreams (风轨), gale_cyclones (龙卷)
## - Prism: prism_boards (弹力斜板), prism_shuttles (折角飞梭)

var trap_cages: Array[Dictionary] = []
var magnet_wells: Array[Dictionary] = []
var rope_stakes: Array[Dictionary] = []
var well_webs: Array[Dictionary] = []
var mirror_walls: Array[Dictionary] = []
var quake_fissures: Array[Dictionary] = []
var gale_boomerangs: Array[Dictionary] = []
var gale_slipstreams: Array[Dictionary] = []
var gale_cyclones: Array[Dictionary] = []
var prism_boards: Array[Dictionary] = []
var prism_shuttles: Array[Dictionary] = []

var _fx_events: Array[Dictionary] = []


func reset() -> void:
	trap_cages.clear()
	magnet_wells.clear()
	rope_stakes.clear()
	well_webs.clear()
	mirror_walls.clear()
	quake_fissures.clear()
	gale_boomerangs.clear()
	gale_slipstreams.clear()
	gale_cyclones.clear()
	prism_boards.clear()
	prism_shuttles.clear()
	_fx_events.clear()


func drain_fx_events() -> Array[Dictionary]:
	var out := _fx_events.duplicate()
	_fx_events.clear()
	return out


func find_owner_stake(owner_id: int) -> Dictionary:
	for s in rope_stakes:
		if int(s["owner_id"]) == owner_id:
			return s
	return {}


func find_owner_boomerang(owner_id: int) -> Dictionary:
	for b in gale_boomerangs:
		if int(b["owner_id"]) == owner_id:
			return b
	return {}


func remove_owner_boomerang(owner_id: int) -> void:
	var keep: Array[Dictionary] = []
	for b in gale_boomerangs:
		if int(b["owner_id"]) != owner_id:
			keep.append(b)
	gale_boomerangs = keep


func add_trap_cage(owner: KnightBody, center: Vector2, radius: float = 2.5, duration: float = 3.0) -> void:
	# Replace previous cage by same owner
	var keep: Array[Dictionary] = []
	for c in trap_cages:
		if int(c["owner_id"]) != owner.id:
			keep.append(c)
	trap_cages = keep
	trap_cages.append({
		"owner_id": owner.id,
		"team": owner.team,
		"pos": center,
		"radius": radius,
		"remain": duration,
		"life": duration,
		"shock_cds": {}, # victim_id -> remain
		"shock_counts": {}, # victim_id -> int
	})


func add_magnet_well(owner: KnightBody, center: Vector2, radius: float = 4.0, duration: float = 3.0) -> void:
	magnet_wells.append({
		"owner_id": owner.id,
		"team": owner.team,
		"pos": center,
		"radius": radius,
		"remain": duration,
		"life": duration,
	})


func add_rope_stake(owner: KnightBody, pos: Vector2, radius: float = 0.32, duration: float = 7.0) -> void:
	var keep: Array[Dictionary] = []
	for s in rope_stakes:
		if int(s["owner_id"]) != owner.id:
			keep.append(s)
	rope_stakes = keep
	rope_stakes.append({
		"owner_id": owner.id,
		"team": owner.team,
		"pos": pos,
		"radius": radius,
		"remain": duration,
		"life": duration,
		"hit_cds": {},
	})


func add_well_web(owner: KnightBody, center: Vector2, duration: float = 3.6) -> void:
	var lines: Array[Dictionary] = []
	for i in range(5):
		var ang := (TAU * float(i) / 5.0) + 0.3
		var end_p := Vector2(
			clampf(center.x + cos(ang) * 5.2, 1.0, PinballConstants.MAP_WIDTH - 1.0),
			clampf(center.y + sin(ang) * 5.2, 1.0, PinballConstants.MAP_HEIGHT - 1.0)
		)
		lines.append({"p0": center, "p1": end_p})
	well_webs.append({
		"owner_id": owner.id,
		"team": owner.team,
		"pos": center,
		"lines": lines,
		"remain": duration,
		"life": duration,
		"hit_cds": {},
	})


func add_mirror_wall(owner: KnightBody, p0: Vector2, p1: Vector2, half_width: float = 0.22, duration: float = 3.4) -> void:
	var keep: Array[Dictionary] = []
	for w in mirror_walls:
		if int(w["owner_id"]) != owner.id:
			keep.append(w)
	mirror_walls = keep
	mirror_walls.append({
		"owner_id": owner.id,
		"team": owner.team,
		"p0": p0,
		"p1": p1,
		"half_width": half_width,
		"remain": duration,
		"life": duration,
		"hit_cds": {},
	})


func add_quake_fissure(owner: KnightBody, p0: Vector2, p1: Vector2, half_width: float, slow_mul: float, duration: float) -> void:
	quake_fissures.append({
		"owner_id": owner.id,
		"team": owner.team,
		"p0": p0,
		"p1": p1,
		"half_width": half_width,
		"slow_mul": slow_mul,
		"remain": duration,
		"life": duration,
	})


func add_gale_boomerang(owner: KnightBody, start_pos: Vector2, dir: Vector2) -> void:
	remove_owner_boomerang(owner.id)
	var target := Vector2(
		clampf(start_pos.x + dir.x * 6.5, 1.0, PinballConstants.MAP_WIDTH - 1.0),
		clampf(start_pos.y + dir.y * 6.5, 1.0, PinballConstants.MAP_HEIGHT - 1.0)
	)
	gale_boomerangs.append({
		"owner_id": owner.id,
		"team": owner.team,
		"pos": start_pos,
		"target": target,
		"dir": dir,
		"phase": "out", # "out" | "hover" | "return"
		"hover_remain": 0.35,
		"remain": 3.6,
		"out_hits": {},
		"ret_hits": {},
		"spin": 0.0,
		"caught": false,
	})


func add_gale_slipstream(owner: KnightBody, p0: Vector2, dir: Vector2, length: float = 7.0, half_width: float = 1.35, duration: float = 4.0) -> void:
	var p1 := Vector2(
		clampf(p0.x + dir.x * length, 0.8, PinballConstants.MAP_WIDTH - 0.8),
		clampf(p0.y + dir.y * length, 0.8, PinballConstants.MAP_HEIGHT - 0.8)
	)
	gale_slipstreams.append({
		"owner_id": owner.id,
		"team": owner.team,
		"p0": p0,
		"p1": p1,
		"dir": dir.normalized(),
		"half_width": half_width,
		"remain": duration,
		"life": duration,
		"enemy_hit_cds": {},
	})


func add_gale_cyclone(owner: KnightBody, start_pos: Vector2, dir: Vector2, duration: float = 2.8) -> void:
	gale_cyclones.append({
		"owner_id": owner.id,
		"team": owner.team,
		"pos": start_pos,
		"vel": dir.normalized() * 3.2,
		"radius": 2.2,
		"remain": duration,
		"life": duration,
		"dps_accum": {},
	})


func add_prism_board(owner: KnightBody, p0: Vector2, p1: Vector2, normal: Vector2, half_width: float = 0.24, duration: float = 4.5) -> void:
	var keep: Array[Dictionary] = []
	for b in prism_boards:
		if int(b["owner_id"]) != owner.id:
			keep.append(b)
	prism_boards = keep
	prism_boards.append({
		"owner_id": owner.id,
		"team": owner.team,
		"p0": p0,
		"p1": p1,
		"normal": normal.normalized(),
		"half_width": half_width,
		"remain": duration,
		"life": duration,
		"bounce_cds": {},
	})


func add_prism_shuttle(owner: KnightBody, start_pos: Vector2, dir: Vector2, damage: float = 22.0, max_bounces: int = 2) -> void:
	prism_shuttles.append({
		"owner_id": owner.id,
		"team": owner.team,
		"pos": start_pos,
		"vel": dir.normalized() * 17.5,
		"radius": 0.52,
		"damage": damage,
		"bounces_left": max_bounces,
		"remain": 1.2,
		"hit_cds": {},
		"dist_traveled": 0.0,
		"max_dist": 14.5,
	})


func _find_body(bodies: Array[KnightBody], uid: int) -> KnightBody:
	for b in bodies:
		if b.id == uid:
			return b
	return null


func _tick_cd_dict(dict: Dictionary, dt: float) -> void:
	for k in dict.keys():
		var rem: float = float(dict[k]) - dt
		if rem <= 0.0:
			dict.erase(k)
		else:
			dict[k] = rem


## Called during physics solver to enforce solid field obstacles (cages, stakes, mirror walls, prism boards).
## Returns combat hits triggered by field obstacle impacts.
func resolve_physics_obstacles(bodies: Array[KnightBody], dt: float) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []

	# 1. Ring Trap Cages (囚环): trap enemies inside; shock on rim bounce
	for cage in trap_cages:
		_tick_cd_dict(cage["shock_cds"], dt)
		var owner := _find_body(bodies, int(cage["owner_id"]))
		var cpos: Vector2 = cage["pos"]
		var crad: float = float(cage["radius"])
		var cteam: String = cage["team"]
		for b in bodies:
			if not b.in_play or b.team == cteam or b.phasing_remain > 0.0 or b.airborne_height > 0.1:
				continue
			var delta := b.pos - cpos
			var dist := delta.length()
			var max_in := maxf(0.25, crad - b.radius)
			# If enemy is inside or touching inner rim, keep them locked inside
			if dist > max_in and dist < crad + b.radius * 0.45:
				var inward := -delta.normalized()
				b.pos = cpos - inward * max_in
				ArenaPhysics.bounce_along_inward_normal(b, inward)
				var cnt: int = int(cage["shock_counts"].get(b.id, 0))
				if owner != null and cnt < 2 and not cage["shock_cds"].has(b.id):
					cage["shock_cds"][b.id] = 0.45
					cage["shock_counts"][b.id] = cnt + 1
					var h := CombatDamage.apply_skill_damage(b, owner, 14.0)
					if not h.is_empty():
						h["tag"] = "囚环电震"
						hits.append(h)
						_fx_events.append({"kind": "ring_pulse", "pos": b.pos, "color": Color(0.25, 0.85, 1.0), "r": 1.6})

	# 2. Well Rope Stakes (索桩): solid round obstacle, enemy bounce takes 12 dmg
	for stake in rope_stakes:
		_tick_cd_dict(stake["hit_cds"], dt)
		var owner := _find_body(bodies, int(stake["owner_id"]))
		var spos: Vector2 = stake["pos"]
		var srad: float = float(stake["radius"])
		var steam: String = stake["team"]
		for b in bodies:
			if not b.in_play or b.phasing_remain > 0.0 or b.airborne_height > 0.1:
				continue
			if ArenaPhysics.resolve_round_post_wall(b, spos, srad):
				if b.team != steam and owner != null and not stake["hit_cds"].has(b.id):
					stake["hit_cds"][b.id] = 0.55
					var h := CombatDamage.apply_skill_damage(b, owner, 12.0)
					if not h.is_empty():
						h["tag"] = "索桩反震"
						hits.append(h)

	# 3. Mirror Walls (镜壁): blocks enemies with 22 dmg + 14 ledger; boosts allies
	for wall in mirror_walls:
		_tick_cd_dict(wall["hit_cds"], dt)
		var owner := _find_body(bodies, int(wall["owner_id"]))
		var p0: Vector2 = wall["p0"]
		var p1: Vector2 = wall["p1"]
		var hw: float = float(wall["half_width"])
		var wteam: String = wall["team"]
		for b in bodies:
			if not b.in_play or b.phasing_remain > 0.0 or b.airborne_height > 0.1:
				continue
			var res := _closest_point_on_segment(b.pos, p0, p1)
			var closest: Vector2 = res["point"]
			var delta := b.pos - closest
			var dist := delta.length()
			var min_d := b.radius + hw
			if dist >= min_d:
				continue
			if b.team == wteam:
				if not wall["hit_cds"].has(b.id):
					wall["hit_cds"][b.id] = 0.8
					var spd := maxf(b.speed(), 7.2)
					var dir := b.vel.normalized() if b.speed() > PinballConstants.EPS else b.facing
					b.vel = dir * spd
					b.allow_over_cap = true
			else:
				var normal := delta / dist if dist > PinballConstants.EPS else Vector2(-(p1 - p0).y, (p1 - p0).x).normalized()
				b.pos = closest + normal * min_d
				ArenaPhysics.bounce_along_inward_normal(b, normal)
				if owner != null and not wall["hit_cds"].has(b.id):
					wall["hit_cds"][b.id] = 0.55
					owner.mirror_ledger = minf(78.0, owner.mirror_ledger + 14.0)
					var h := CombatDamage.apply_skill_damage(b, owner, 22.0)
					if not h.is_empty():
						h["tag"] = "镜壁反震"
						hits.append(h)
						_fx_events.append({"kind": "ring_pulse", "pos": closest, "color": Color(0.98, 0.94, 0.65), "r": 2.0})

	# 4. Prism Bounce Boards (弹力斜板): mirror-reflects knights at x1.25 speed!
	for board in prism_boards:
		_tick_cd_dict(board["bounce_cds"], dt)
		var owner := _find_body(bodies, int(board["owner_id"]))
		var p0: Vector2 = board["p0"]
		var p1: Vector2 = board["p1"]
		var hw: float = float(board["half_width"])
		for b in bodies:
			if not b.in_play or b.airborne_height > 0.1:
				continue
			var res := _closest_point_on_segment(b.pos, p0, p1)
			var closest: Vector2 = res["point"]
			var delta := b.pos - closest
			var dist := delta.length()
			var min_d := b.radius + hw
			if dist >= min_d:
				continue
			var board_normal: Vector2 = board["normal"]
			var normal: Vector2 = delta / dist if dist > PinballConstants.EPS else board_normal
			b.pos = closest + normal * min_d
			if not board["bounce_cds"].has(b.id):
				board["bounce_cds"][b.id] = 0.25
				var spd := b.speed()
				var in_dir := b.vel.normalized() if spd > PinballConstants.EPS else b.facing
				var refl := in_dir.bounce(normal).normalized()
				if refl.dot(normal) < 0.15:
					refl = (refl + normal * 0.6).normalized()
				var out_spd := clampf(spd * 1.25, 7.2, 12.5)
				b.vel = refl * out_spd
				b.facing = refl
				b.allow_over_cap = true
				b.open_active_ram()
				if owner != null and b.id == owner.id:
					b.add_prism_stack()
				_fx_events.append({"kind": "ring_pulse", "pos": closest, "color": Color(0.86, 0.45, 1.0), "r": 2.2})

	return hits


## Ticks time-based field entities (magnet wells, webs, fissures, boomerangs, slipstreams, cyclones, shuttles).
func tick_fields(dt: float, bodies: Array[KnightBody], pillars_on: bool, posts_on: bool) -> Array[Dictionary]:
	var step := maxf(0.0, dt)
	var hits: Array[Dictionary] = []

	# Expire trap cages, stakes, mirror walls, prism boards
	trap_cages = _tick_simple_expiry(trap_cages, step)
	rope_stakes = _tick_simple_expiry(rope_stakes, step)
	mirror_walls = _tick_simple_expiry(mirror_walls, step)
	prism_boards = _tick_simple_expiry(prism_boards, step)

	# Magnet Wells (沉磁井)
	var next_wells: Array[Dictionary] = []
	for well in magnet_wells:
		well["remain"] = float(well["remain"]) - step
		var cpos: Vector2 = well["pos"]
		var rad: float = float(well["radius"])
		var wteam: String = well["team"]
		var owner := _find_body(bodies, int(well["owner_id"]))
		var trapped: Array[KnightBody] = []
		for b in bodies:
			if not b.in_play or b.team == wteam or b.invincible_remain > 0.0:
				continue
			var delta := cpos - b.pos
			var dist := delta.length()
			if dist <= rad + b.radius * 0.5:
				trapped.append(b)
				if dist > PinballConstants.EPS:
					var to_c := delta / dist
					var soft := minf(1.0, dist / 0.9)
					b.vel += to_c * (7.0 * soft * step)
					b.pos += to_c * (3.2 * soft * step)
					b.apply_slow(0.78, 0.15)
		if float(well["remain"]) <= 0.0:
			var n := trapped.size()
			var blast_dmg := 30.0 + 14.0 * float(n)
			if owner != null:
				for vic in trapped:
					var h := CombatDamage.apply_skill_damage(vic, owner, blast_dmg, true)
					if not h.is_empty():
						h["tag"] = "沉磁井爆!"
						hits.append(h)
			_fx_events.append({"kind": "ring_pulse", "pos": cpos, "color": Color(0.24, 0.86, 1.0), "r": rad * 1.15})
		else:
			next_wells.append(well)
	magnet_wells = next_wells

	# Well Spider Webs (天罗蛛网)
	var next_webs: Array[Dictionary] = []
	for web in well_webs:
		web["remain"] = float(web["remain"]) - step
		_tick_cd_dict(web["hit_cds"], step)
		var owner := _find_body(bodies, int(web["owner_id"]))
		var wteam: String = web["team"]
		var lines: Array = web["lines"]
		for b in bodies:
			if not b.in_play or b.team == wteam or b.invincible_remain > 0.0 or web["hit_cds"].has(b.id):
				continue
			var crossed := false
			for line in lines:
				if ArenaPhysics._dist_point_to_segment(b.pos, line["p0"], line["p1"]) <= b.radius * 0.85:
					crossed = true
					break
			if crossed and owner != null:
				web["hit_cds"][b.id] = 1.2
				b.vel *= 0.2
				b.pin_remain = maxf(b.pin_remain, 0.9)
				b.pin_pos = b.pos
				var h := CombatDamage.apply_skill_damage(b, owner, 34.0, true)
				if not h.is_empty():
					h["tag"] = "天罗绊马!"
					hits.append(h)
					_fx_events.append({"kind": "ring_pulse", "pos": b.pos, "color": Color(0.95, 0.80, 0.25), "r": 2.0})
		if float(web["remain"]) > 0.0:
			next_webs.append(web)
		else:
			_fx_events.append({"kind": "ring_pulse", "pos": web["pos"], "color": Color(0.95, 0.78, 0.22), "r": 3.8})
	well_webs = next_webs

	# Quake Fissures (裂地/碎岩减速带)
	var next_fissures: Array[Dictionary] = []
	for fis in quake_fissures:
		fis["remain"] = float(fis["remain"]) - step
		var fteam: String = fis["team"]
		for b in bodies:
			if not b.in_play or b.team == fteam or b.airborne_height > 0.1:
				continue
			if ArenaPhysics._dist_point_to_segment(b.pos, fis["p0"], fis["p1"]) <= float(fis["half_width"]) + b.radius * 0.5:
				b.apply_slow(float(fis["slow_mul"]), 0.18)
		if float(fis["remain"]) > 0.0:
			next_fissures.append(fis)
	quake_fissures = next_fissures

	# Gale Boomerangs (旋镰)
	var next_booms: Array[Dictionary] = []
	for bm in gale_boomerangs:
		bm["remain"] = float(bm["remain"]) - step
		bm["spin"] = float(bm["spin"]) + step * 16.0
		var owner := _find_body(bodies, int(bm["owner_id"]))
		var bpos: Vector2 = bm["pos"]
		var phase: String = bm["phase"]
		if phase == "out":
			var target: Vector2 = bm["target"]
			var to_t := target - bpos
			var dist := to_t.length()
			var move := 13.5 * step
			if dist <= move + 0.08:
				bpos = target
				bm["phase"] = "hover"
			else:
				bpos += (to_t / dist) * move
		elif phase == "hover":
			bm["hover_remain"] = float(bm["hover_remain"]) - step
			if float(bm["hover_remain"]) <= 0.0:
				bm["phase"] = "return"
		else:
			if owner == null or not owner.in_play:
				bm["remain"] = 0.0
			else:
				var to_o := owner.pos - bpos
				var dist := to_o.length()
				if dist <= 1.45:
					bm["caught"] = true
					bm["remain"] = 0.0
					owner.gale_speed_remain = maxf(owner.gale_speed_remain, 1.2)
					owner.gale_speed_cap = maxf(owner.gale_speed_cap, 9.2)
					if owner.speed() < 7.4:
						owner.vel = owner.facing * 7.4
					_fx_events.append({"kind": "gale_catch", "owner_id": owner.id, "pos": owner.pos})
				else:
					bpos += (to_o / dist) * (15.0 * step)
		bm["pos"] = bpos

		if owner != null and float(bm["remain"]) > 0.0:
			var is_ret: bool = (bm["phase"] == "return")
			var hit_map: Dictionary = bm["ret_hits"] if is_ret else bm["out_hits"]
			for other in bodies:
				if not other.in_play or other.team == owner.team or other.invincible_remain > 0.0:
					continue
				if hit_map.has(other.id):
					continue
				if other.pos.distance_to(bpos) <= 0.75 + other.radius:
					hit_map[other.id] = true
					var dmg_val := 28.0 if is_ret else 22.0
					var h := CombatDamage.apply_skill_damage(other, owner, dmg_val)
					if not h.is_empty():
						h["tag"] = "回镰!" if is_ret else "旋镰"
						hits.append(h)
						_fx_events.append({"kind": "ring_pulse", "pos": other.pos, "color": Color(0.28, 0.94, 0.78), "r": 1.6})

		if float(bm["remain"]) > 0.0:
			next_booms.append(bm)
	gale_boomerangs = next_booms

	# Gale Slipstreams (风轨)
	var next_slips: Array[Dictionary] = []
	for slip in gale_slipstreams:
		slip["remain"] = float(slip["remain"]) - step
		_tick_cd_dict(slip["enemy_hit_cds"], step)
		var owner := _find_body(bodies, int(slip["owner_id"]))
		var p0: Vector2 = slip["p0"]
		var p1: Vector2 = slip["p1"]
		var sdir: Vector2 = slip["dir"]
		var hw: float = float(slip["half_width"])
		var steam: String = slip["team"]
		for b in bodies:
			if not b.in_play:
				continue
			if ArenaPhysics._dist_point_to_segment(b.pos, p0, p1) > hw + b.radius * 0.4:
				continue
			if b.team == steam:
				b.gale_speed_remain = maxf(b.gale_speed_remain, 0.35)
				b.gale_speed_cap = maxf(b.gale_speed_cap, 9.6)
				b.gale_turn_boost_remain = maxf(b.gale_turn_boost_remain, 0.35)
				b.vel += sdir * (14.0 * step)
				if b.speed() > 9.6:
					b.vel = b.vel.normalized() * 9.6
			else:
				if owner != null and not slip["enemy_hit_cds"].has(b.id):
					slip["enemy_hit_cds"][b.id] = 0.85
					b.vel += sdir * 4.2
					var h := CombatDamage.apply_skill_damage(b, owner, 18.0)
					if not h.is_empty():
						h["tag"] = "逆风割裂"
						hits.append(h)
		if float(slip["remain"]) > 0.0:
			next_slips.append(slip)
	gale_slipstreams = next_slips

	# Gale Cyclones (龙卷)
	var next_cycs: Array[Dictionary] = []
	for cyc in gale_cyclones:
		cyc["remain"] = float(cyc["remain"]) - step
		var cpos: Vector2 = cyc["pos"] + cyc["vel"] * step
		if cpos.x < 1.2 or cpos.x > PinballConstants.MAP_WIDTH - 1.2:
			cyc["vel"].x = -cyc["vel"].x
			cpos.x = clampf(cpos.x, 1.2, PinballConstants.MAP_WIDTH - 1.2)
		if cpos.y < 1.2 or cpos.y > PinballConstants.MAP_HEIGHT - 1.2:
			cyc["vel"].y = -cyc["vel"].y
			cpos.y = clampf(cpos.y, 1.2, PinballConstants.MAP_HEIGHT - 1.2)
		cyc["pos"] = cpos
		var owner := _find_body(bodies, int(cyc["owner_id"]))
		var cteam: String = cyc["team"]
		var rad: float = float(cyc["radius"])
		var accum: Dictionary = cyc["dps_accum"]
		for b in bodies:
			if not b.in_play or b.team == cteam or b.invincible_remain > 0.0:
				continue
			var delta := cpos - b.pos
			var dist := delta.length()
			if dist <= rad + b.radius * 0.5:
				if dist > PinballConstants.EPS:
					b.vel += (delta / dist) * (5.2 * step)
				b.vel = b.vel.rotated(2.4 * step)
				var acc: float = float(accum.get(b.id, 0.0)) + 16.0 * step
				if acc >= 6.0 and owner != null:
					var h := CombatDamage.apply_skill_damage(b, owner, acc)
					if not h.is_empty():
						hits.append(h)
					acc = 0.0
				accum[b.id] = acc
		if float(cyc["remain"]) > 0.0:
			next_cycs.append(cyc)
	gale_cyclones = next_cycs

	# Prism Shuttles (折角飞梭)
	var next_shuttles: Array[Dictionary] = []
	for sh in prism_shuttles:
		sh["remain"] = float(sh["remain"]) - step
		_tick_cd_dict(sh["hit_cds"], step)
		var prev_pos: Vector2 = sh["pos"]
		var vel: Vector2 = sh["vel"]
		var next_pos := prev_pos + vel * step
		sh["dist_traveled"] = float(sh["dist_traveled"]) + prev_pos.distance_to(next_pos)
		var bounced := false
		var r: float = float(sh["radius"])

		# Arena wall reflection
		if next_pos.x < r:
			next_pos.x = r
			vel.x = absf(vel.x)
			bounced = true
		elif next_pos.x > PinballConstants.MAP_WIDTH - r:
			next_pos.x = PinballConstants.MAP_WIDTH - r
			vel.x = -absf(vel.x)
			bounced = true
		if next_pos.y < r:
			next_pos.y = r
			vel.y = absf(vel.y)
			bounced = true
		elif next_pos.y > PinballConstants.MAP_HEIGHT - r:
			next_pos.y = PinballConstants.MAP_HEIGHT - r
			vel.y = -absf(vel.y)
			bounced = true

		# Prism bounce boards reflection
		if not bounced:
			for board in prism_boards:
				var res := _closest_point_on_segment(next_pos, board["p0"], board["p1"])
				var cp: Vector2 = res["point"]
				var d := next_pos - cp
				if d.length() <= r + float(board["half_width"]):
					var b_norm: Vector2 = board["normal"]
					var n: Vector2 = d.normalized() if d.length() > PinballConstants.EPS else b_norm
					vel = vel.bounce(n)
					next_pos = cp + n * (r + float(board["half_width"]) + 0.05)
					bounced = true
					break

		# Pillar / post reflection
		if not bounced and posts_on:
			for post: Vector2 in [PinballConstants.LEFT_JOUST_POST, PinballConstants.RIGHT_JOUST_POST]:
				var d: Vector2 = next_pos - post
				if d.length() <= r + PinballConstants.EIGHT_KILL_POST_RADIUS:
					var n: Vector2 = d.normalized()
					vel = vel.bounce(n)
					next_pos = post + n * (r + PinballConstants.EIGHT_KILL_POST_RADIUS + 0.05)
					bounced = true
					break
		if not bounced and pillars_on:
			var half_len := (PinballConstants.PILLAR_WIDTH - PinballConstants.PILLAR_HEIGHT) * 0.5
			for pil: Vector2 in [PinballConstants.LEFT_PILLAR, PinballConstants.RIGHT_PILLAR]:
				var cx := clampf(next_pos.x, pil.x - half_len, pil.x + half_len)
				var cp := Vector2(cx, pil.y)
				var d := next_pos - cp
				if d.length() <= r + PinballConstants.PILLAR_HEIGHT * 0.5:
					var n := d.normalized() if d.length() > PinballConstants.EPS else Vector2.UP
					vel = vel.bounce(n)
					next_pos = cp + n * (r + PinballConstants.PILLAR_HEIGHT * 0.5 + 0.05)
					bounced = true
					break

		if bounced:
			sh["bounces_left"] = int(sh["bounces_left"]) - 1
			sh["damage"] = float(sh["damage"]) * 1.25
			_fx_events.append({"kind": "ring_pulse", "pos": next_pos, "color": Color(0.88, 0.45, 1.0), "r": 1.3})

		sh["pos"] = next_pos
		sh["vel"] = vel

		var owner := _find_body(bodies, int(sh["owner_id"]))
		if owner != null:
			for other in bodies:
				if not other.in_play or other.team == owner.team or other.invincible_remain > 0.0:
					continue
				if sh["hit_cds"].has(other.id):
					continue
				if ArenaPhysics._dist_point_to_segment(other.pos, prev_pos, next_pos) <= r + other.radius:
					sh["hit_cds"][other.id] = 0.28
					var h := CombatDamage.apply_skill_damage(other, owner, float(sh["damage"]))
					if not h.is_empty():
						h["tag"] = "折角星梭!" if int(sh["bounces_left"]) < 2 else "星梭"
						hits.append(h)
						_fx_events.append({"kind": "ring_pulse", "pos": other.pos, "color": Color(0.86, 0.45, 1.0), "r": 1.6})

		if float(sh["remain"]) > 0.0 and int(sh["bounces_left"]) >= 0 and float(sh["dist_traveled"]) < float(sh["max_dist"]):
			next_shuttles.append(sh)
	prism_shuttles = next_shuttles

	return hits


static func _tick_simple_expiry(arr: Array[Dictionary], dt: float) -> Array[Dictionary]:
	var keep: Array[Dictionary] = []
	for item in arr:
		item["remain"] = float(item["remain"]) - dt
		if float(item["remain"]) > 0.0:
			keep.append(item)
	return keep


static func _closest_point_on_segment(pt: Vector2, a: Vector2, b: Vector2) -> Dictionary:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq <= PinballConstants.EPS:
		return {"point": a, "t": 0.0}
	var t := clampf((pt - a).dot(ab) / len_sq, 0.0, 1.0)
	return {"point": a + ab * t, "t": t}
