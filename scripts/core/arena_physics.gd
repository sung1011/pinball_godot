class_name ArenaPhysics
extends RefCounted

## Deterministic 2D-plane pinball/jousting physics solver (3 collision iterations/frame).

const MAX_DT: float = 1.0 / 20.0
const COLLISION_ITERS: int = 3


static func bounce_along_inward_normal(body: KnightBody, normal: Vector2) -> bool:
	var vn := body.vel.dot(normal)
	if vn >= 0.0:
		return false
	if body.horse_drive_remain > 0.0:
		var spd := body.speed()
		var tangent := body.vel - normal * vn
		var impact_sin := minf(1.0, -vn / spd) if spd > PinballConstants.EPS else 1.0
		if impact_sin <= 0.28:
			# Shallow rail scrape: modest deflection and mild speed scrub.
			body.vel = tangent * 0.86 - normal * (0.36 * vn)
			body.gallop_charge *= 0.72
		else:
			# Direct rail impact breaks charge momentum and bounces firmly.
			body.vel = tangent * 0.78 - normal * (0.62 * vn)
			body.gallop_charge *= 0.20
			body.haunch_spring = 0.0
		return true
	var scale := 1.0 + PinballConstants.WALL_RESTITUTION
	body.vel -= normal * (scale * vn)
	return true


static func resolve_arena_wall(body: KnightBody) -> bool:
	var r := body.radius
	var min_x := r
	var max_x := PinballConstants.MAP_WIDTH - r
	var min_y := r
	var max_y := PinballConstants.MAP_HEIGHT - r
	var corner_r := maxf(0.0, PinballConstants.ARENA_CORNER_RADIUS - r)
	var left_c := min_x + corner_r
	var right_c := max_x - corner_r
	var top_c := min_y + corner_r
	var bottom_c := max_y - corner_r

	var orig := body.pos
	var normal := Vector2.ZERO
	var hit := false

	if body.pos.x >= left_c and body.pos.x <= right_c:
		if body.pos.y < min_y:
			body.pos.y = min_y
			normal = Vector2(0.0, 1.0)
			hit = true
		elif body.pos.y > max_y:
			body.pos.y = max_y
			normal = Vector2(0.0, -1.0)
			hit = true
	elif body.pos.y >= top_c and body.pos.y <= bottom_c:
		if body.pos.x < min_x:
			body.pos.x = min_x
			normal = Vector2(1.0, 0.0)
			hit = true
		elif body.pos.x > max_x:
			body.pos.x = max_x
			normal = Vector2(-1.0, 0.0)
			hit = true
	else:
		var corner_center := Vector2(
			left_c if body.pos.x < left_c else right_c,
			top_c if body.pos.y < top_c else bottom_c
		)
		var delta := body.pos - corner_center
		var dist := delta.length()
		if dist > corner_r:
			var inv := 1.0 / dist if dist > PinballConstants.EPS else 0.0
			body.pos = corner_center + delta * (inv * corner_r)
			normal = body.pos - orig
			hit = true

	if not hit or normal.length_squared() < PinballConstants.EPS:
		return false
	return bounce_along_inward_normal(body, normal.normalized())


static func resolve_pillar_wall(body: KnightBody, pillar_pos: Vector2) -> bool:
	var half_len := (PinballConstants.PILLAR_WIDTH - PinballConstants.PILLAR_HEIGHT) * 0.5
	var closest_x := clampf(body.pos.x, pillar_pos.x - half_len, pillar_pos.x + half_len)
	var closest := Vector2(closest_x, pillar_pos.y)
	var delta := body.pos - closest
	var dist := delta.length()
	var min_dist := body.radius + PinballConstants.PILLAR_HEIGHT * 0.5
	if dist >= min_dist:
		return false
	var normal := delta / dist if dist >= PinballConstants.EPS else Vector2(1.0 if body.pos.x >= pillar_pos.x else -1.0, 0.0)
	body.pos = closest + normal * min_dist
	return bounce_along_inward_normal(body, normal)


static func resolve_round_post_wall(body: KnightBody, post_pos: Vector2, post_radius: float) -> bool:
	var delta := body.pos - post_pos
	var dist := delta.length()
	var min_dist := body.radius + post_radius
	if dist >= min_dist:
		return false
	var normal := delta / dist if dist >= PinballConstants.EPS else Vector2(1.0 if body.pos.x >= post_pos.x else -1.0, 0.0)
	body.pos = post_pos + normal * min_dist
	return bounce_along_inward_normal(body, normal)


static func resolve_stall_inner(body: KnightBody, fence: Dictionary) -> bool:
	var left: float = fence["min_x"] + body.radius
	var right: float = fence["max_x"] - body.radius
	var top: float = fence["min_y"] + body.radius
	var bottom: float = fence["max_y"] - body.radius
	var hit := false
	if body.pos.x < left:
		body.pos.x = left
		bounce_along_inward_normal(body, Vector2(1.0, 0.0))
		hit = true
	elif body.pos.x > right:
		body.pos.x = right
		bounce_along_inward_normal(body, Vector2(-1.0, 0.0))
		hit = true
	if body.pos.y < top:
		body.pos.y = top
		bounce_along_inward_normal(body, Vector2(0.0, 1.0))
		hit = true
	elif body.pos.y > bottom:
		body.pos.y = bottom
		bounce_along_inward_normal(body, Vector2(0.0, -1.0))
		hit = true
	return hit


static func resolve_arena_obstacles(body: KnightBody, pillars_enabled: bool, posts_enabled: bool) -> bool:
	var hit := resolve_arena_wall(body)
	if body.airborne_height > 0.1:
		return hit
	if pillars_enabled:
		if resolve_pillar_wall(body, PinballConstants.LEFT_PILLAR):
			hit = true
		if resolve_pillar_wall(body, PinballConstants.RIGHT_PILLAR):
			hit = true
	if posts_enabled:
		if resolve_round_post_wall(body, PinballConstants.LEFT_JOUST_POST, PinballConstants.EIGHT_KILL_POST_RADIUS):
			hit = true
		if resolve_round_post_wall(body, PinballConstants.RIGHT_JOUST_POST, PinballConstants.EIGHT_KILL_POST_RADIUS):
			hit = true
	return hit


static func _dist_point_to_segment(pt: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq <= PinballConstants.EPS:
		return pt.distance_to(a)
	var t := clampf((pt - a).dot(ab) / len_sq, 0.0, 1.0)
	return pt.distance_to(a + ab * t)


## Checks whether a hook line between p0 and p1 is blocked by arena pillars or joust posts.
static func segment_blocked(p0: Vector2, p1: Vector2, pillars_enabled: bool, posts_enabled: bool) -> bool:
	if pillars_enabled:
		var half_len := (PinballConstants.PILLAR_WIDTH - PinballConstants.PILLAR_HEIGHT) * 0.5
		var rad := PinballConstants.PILLAR_HEIGHT * 0.5
		for pillar in [PinballConstants.LEFT_PILLAR, PinballConstants.RIGHT_PILLAR]:
			for offset_x in [-half_len, 0.0, half_len]:
				var c := Vector2(pillar.x + offset_x, pillar.y)
				if _dist_point_to_segment(c, p0, p1) <= rad:
					return true
	if posts_enabled:
		for post in [PinballConstants.LEFT_JOUST_POST, PinballConstants.RIGHT_JOUST_POST]:
			if _dist_point_to_segment(post, p0, p1) <= PinballConstants.EIGHT_KILL_POST_RADIUS:
				return true
	return false


static func resolve_ball_ball(a: KnightBody, b: KnightBody) -> Dictionary:
	if a.hook_yank_remain > 0.0 or b.hook_yank_remain > 0.0:
		return {}
	if a.phasing_remain > 0.0 or b.phasing_remain > 0.0:
		return {}
	if a.airborne_height > 0.1 or b.airborne_height > 0.1:
		return {}
	var delta := b.pos - a.pos
	var dist := delta.length()
	var min_dist := a.radius + b.radius
	if dist >= min_dist:
		return {}
	var normal := delta / dist if dist >= PinballConstants.EPS else Vector2.RIGHT
	var rel_vel := a.vel - b.vel
	var rel_speed := rel_vel.length()
	var vn_a := a.vel.dot(normal)
	var vn_b := b.vel.dot(normal)
	var rel := vn_b - vn_a
	var approaching := rel <= 0.0
	var net_a := maxf(0.0, vn_a - maxf(0.0, vn_b)) if approaching else 0.0
	var net_b := maxf(0.0, -vn_b - maxf(0.0, -vn_a)) if approaching else 0.0

	var overlap := min_dist - dist
	var inv_a := 1.0 / maxf(0.1, a.mass)
	var inv_b := 1.0 / maxf(0.1, b.mass)
	var inv_sum := inv_a + inv_b
	a.pos -= normal * (overlap * (inv_a / inv_sum))
	b.pos += normal * (overlap * (inv_b / inv_sum))

	if rel <= 0.0:
		if a.team == b.team:
			# Teammate soft shoulder brush + gentle parallel slipstream boost.
			var soften := 0.62
			a.vel += normal * (rel * soften)
			b.vel -= normal * (rel * soften)
			var spd_a := a.speed()
			var spd_b := b.speed()
			if spd_a > 0.5 and spd_b > 0.5:
				var align := a.vel.dot(b.vel) / (spd_a * spd_b)
				if align > 0.35:
					var mul_a := minf(1.07, a.effective_speed_cap() / spd_a)
					var mul_b := minf(1.07, b.effective_speed_cap() / spd_b)
					if mul_a > 1.0:
						a.vel *= mul_a
					if mul_b > 1.0:
						b.vel *= mul_b
		else:
			var imp := (2.0 * rel) / inv_sum
			a.vel += normal * (imp * inv_a)
			b.vel -= normal * (imp * inv_b)

	return {
		"normal": normal,
		"rel_speed": rel_speed,
		"approaching": approaching,
		"net_forward_a": net_a,
		"net_forward_b": net_b,
	}


static func _apply_floor_speed(body: KnightBody) -> void:
	var spd := body.speed()
	if spd >= body.floor_speed:
		return
	var dir := body.vel / spd if spd > PinballConstants.EPS else (body.facing.normalized() if body.facing.length_squared() > PinballConstants.EPS else Vector2.RIGHT)
	body.vel = dir * body.floor_speed


static func _apply_friction_and_facing(body: KnightBody, dt: float) -> void:
	if body.hook_yank_remain > 0.0:
		return
	var mul := maxf(0.0, body.friction_mul)
	var cap := body.effective_speed_cap()
	var spd0 := body.speed()
	var horse_driven := body.horse_drive_remain > 0.0 and is_equal_approx(mul, 1.0) and body.pin_remain <= 0.0 and body.stun_remain <= 0.0
	if body.horse_drive_remain > 0.0:
		body.horse_drive_remain = maxf(0.0, body.horse_drive_remain - dt)
	if horse_driven:
		if spd0 > cap:
			var damp := exp(-PinballConstants.FRICTION * mul * dt)
			var next_spd := maxf(cap, spd0 * damp)
			body.vel *= (next_spd / spd0)
		_apply_floor_speed(body)
	else:
		var damp := exp(-PinballConstants.FRICTION * mul * dt)
		body.vel *= damp
		if is_equal_approx(mul, 1.0) and body.pin_remain <= 0.0:
			_apply_floor_speed(body)
	var spd := body.speed()
	if spd > PinballConstants.EPS and body.stun_remain <= 0.0:
		body.facing = body.vel / spd


static func _cap_speed(body: KnightBody) -> void:
	var cap := body.effective_speed_cap()
	var spd := body.speed()
	if spd <= cap:
		body.allow_over_cap = false
		return
	if body.allow_over_cap:
		return
	body.vel *= (cap / spd)


static func default_stalls() -> Array[Dictionary]:
	return [
		{
			"team": "red",
			"min_x": 0.0,
			"max_x": PinballConstants.STALL_DEPTH,
			"min_y": PinballConstants.STALL_Y_PAD,
			"max_y": PinballConstants.MAP_HEIGHT - PinballConstants.STALL_Y_PAD,
		},
		{
			"team": "blue",
			"min_x": PinballConstants.MAP_WIDTH - PinballConstants.STALL_DEPTH,
			"max_x": PinballConstants.MAP_WIDTH,
			"min_y": PinballConstants.STALL_Y_PAD,
			"max_y": PinballConstants.MAP_HEIGHT - PinballConstants.STALL_Y_PAD,
		},
	]


static func resolve_rounded_rect_outer(
	body: KnightBody,
	min_x: float,
	max_x: float,
	min_y: float,
	max_y: float,
	corner_r: float
) -> bool:
	var cr := minf(corner_r, minf((max_x - min_x) * 0.45, (max_y - min_y) * 0.45))
	var ix0 := min_x + cr
	var ix1 := max_x - cr
	var iy0 := min_y + cr
	var iy1 := max_y - cr
	var closest := Vector2(clampf(body.pos.x, ix0, ix1), clampf(body.pos.y, iy0, iy1))
	var delta := body.pos - closest
	var dist := delta.length()
	var min_d := cr + body.radius
	if dist >= min_d:
		return false
	var normal := Vector2.UP
	if dist > PinballConstants.EPS:
		normal = delta / dist
	else:
		# Inside inner rect: push toward nearest edge
		var dl := absf(body.pos.x - min_x)
		var dr := absf(max_x - body.pos.x)
		var dt := absf(body.pos.y - min_y)
		var db := absf(max_y - body.pos.y)
		var m := minf(minf(dl, dr), minf(dt, db))
		if m == dt:
			normal = Vector2.UP
			closest = Vector2(clampf(body.pos.x, ix0, ix1), iy0)
		elif m == db:
			normal = Vector2.DOWN
			closest = Vector2(clampf(body.pos.x, ix0, ix1), iy1)
		elif m == dl:
			normal = Vector2.LEFT
			closest = Vector2(ix0, clampf(body.pos.y, iy0, iy1))
		else:
			normal = Vector2.RIGHT
			closest = Vector2(ix1, clampf(body.pos.y, iy0, iy1))
	body.pos = closest + normal * min_d
	return bounce_along_inward_normal(body, normal)


## Advances all knights one physics frame.
## opts keys: pillars_enabled (bool), posts_enabled (bool), polo_obstacles (bool), rally_obstacles (bool), stalls (Array[Dictionary]), altar_bell (Dictionary or empty).
static func step_physics(bodies: Array[KnightBody], dt: float, opts: Dictionary = {}) -> Dictionary:
	var step_dt := clampf(dt, 0.0, MAX_DT)
	var pillars_enabled: bool = opts.get("pillars_enabled", false)
	var posts_enabled: bool = opts.get("posts_enabled", false)
	var polo_obstacles: bool = opts.get("polo_obstacles", false)
	var rally_obstacles: bool = opts.get("rally_obstacles", false)
	var stalls: Array = opts.get("stalls", [])
	var altar_bell: Dictionary = opts.get("altar_bell", {})
	var fields: ArenaFields = opts.get("fields", null)

	var live: Array[KnightBody] = []
	for b in bodies:
		if b.in_play:
			live.append(b)
			b.pos += b.vel * step_dt

	var seen_pairs: Dictionary = {}
	var collided_ids: Dictionary = {}
	var wall_hit_ids: Dictionary = {}
	var bell_ram_ids: Array[int] = []
	var pending_contacts: Array[Dictionary] = []
	var hits: Array[Dictionary] = []

	for _iter in range(COLLISION_ITERS):
		for b in live:
			var blocked := resolve_arena_obstacles(b, pillars_enabled, posts_enabled)
			if polo_obstacles and b.airborne_height <= 0.1:
				for gp in RoyalPoloMode.get_goal_posts():
					if resolve_round_post_wall(b, gp, RoyalPoloMode.POST_RADIUS):
						blocked = true
				for obs in RoyalPoloMode.get_field_obstacles():
					if resolve_round_post_wall(b, obs["pos"], float(obs["radius"])):
						blocked = true
			if rally_obstacles and b.airborne_height <= 0.15:
				if resolve_rounded_rect_outer(
					b,
					IronRallyMode.ISLAND_MIN_X,
					IronRallyMode.ISLAND_MAX_X,
					IronRallyMode.ISLAND_MIN_Y,
					IronRallyMode.ISLAND_MAX_Y,
					IronRallyMode.ISLAND_CORNER_R
				):
					blocked = true
			if not altar_bell.is_empty():
				var bell_pos: Vector2 = altar_bell["pos"]
				var bell_rad: float = altar_bell["radius"]
				var d := b.pos - bell_pos
				var dist := d.length()
				var min_d := b.radius + bell_rad
				if dist < min_d:
					var normal := d / dist if dist > PinballConstants.EPS else Vector2(-1.0 if b.vel.x >= 0.0 else 1.0, 0.0)
					var pre_spd := b.speed()
					var had_ram := b.active_ram_remain > 0.0
					var approaching := b.vel.dot(normal) < -0.05
					b.pos = bell_pos + normal * min_d
					if bounce_along_inward_normal(b, normal):
						blocked = true
					b.open_active_ram()
					if approaching and (pre_spd >= PinballConstants.ALTAR_BELL_RAM_MIN_SPEED or had_ram):
						if not bell_ram_ids.has(b.id):
							bell_ram_ids.append(b.id)
			for fence in stalls:
				if fence["team"] == b.team and resolve_stall_inner(b, fence):
					blocked = true
			if blocked:
				collided_ids[b.id] = true
				wall_hit_ids[b.id] = true

		if fields != null:
			hits.append_array(fields.resolve_physics_obstacles(live, step_dt / float(COLLISION_ITERS)))

		for i in range(live.size()):
			for j in range(i + 1, live.size()):
				var a := live[i]
				var b := live[j]
				var contact := resolve_ball_ball(a, b)
				if contact.is_empty() or not contact["approaching"]:
					continue
				collided_ids[a.id] = true
				collided_ids[b.id] = true
				var key := "%d:%d" % [mini(a.id, b.id), maxi(a.id, b.id)]
				if seen_pairs.has(key):
					continue
				seen_pairs[key] = true
				pending_contacts.append({
					"a": a,
					"b": b,
					"normal": contact["normal"],
					"rel_speed": contact["rel_speed"],
					"net_forward_a": contact["net_forward_a"],
					"net_forward_b": contact["net_forward_b"],
				})

	for c in pending_contacts:
		hits.append_array(CombatDamage.apply_collision_combat(
			c["a"],
			c["b"],
			c["normal"],
			c["rel_speed"],
			c["net_forward_a"],
			c["net_forward_b"],
			false,
			bodies
		))

	# Mid-range spear reach pass for pairs that did not collide body-to-body this frame.
	for i in range(live.size()):
		for j in range(i + 1, live.size()):
			var a := live[i]
			var b := live[j]
			var key := "%d:%d" % [mini(a.id, b.id), maxi(a.id, b.id)]
			if seen_pairs.has(key):
				continue
			hits.append_array(CombatDamage.apply_spear_reach_combat(a, b, bodies))

	for b in live:
		_apply_friction_and_facing(b, step_dt)
		_cap_speed(b)
		b.tick_timers(step_dt)
		if collided_ids.has(b.id):
			b.open_fine_tune()
			if wall_hit_ids.has(b.id):
				b.wall_rebound_ready = true
				# Prism passive: bouncing off walls builds star-prism stacks!
				if b.hero_id == "prism":
					b.add_prism_stack()
				# Ring 2 (斥波): knocking enemy into wall triggers 16 wall-slam bonus damage!
				if b.wall_slam_remain > 0.0 and b.wall_slam_owner_id >= 0:
					var slam_owner: KnightBody = null
					for cand in bodies:
						if cand.id == b.wall_slam_owner_id:
							slam_owner = cand
							break
					b.wall_slam_remain = 0.0
					b.wall_slam_owner_id = -1
					if slam_owner != null:
						var wh := CombatDamage.apply_skill_damage(b, slam_owner, 16.0, false, bodies)
						if not wh.is_empty():
							wh["tag"] = "斥波撞壁!"
							hits.append(wh)

	return {
		"hits": hits,
		"collided_ids": collided_ids,
		"wall_hit_ids": wall_hit_ids,
		"bell_ram_ids": bell_ram_ids,
	}
