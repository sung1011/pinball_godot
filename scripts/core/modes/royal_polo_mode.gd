class_name RoyalPoloMode
extends RefCounted

## Royal Polo (皇家马球) 2v2 3D physics ball mode:
## - First to 3 goals wins (180s match)
## - Physical rolling polo ball with weapon-tip Power Shots (11.4..13.8 speed + fire trail),
##   body dribbling/goalkeeping deflections, 4 goalposts, 2 shield posts, 2 wing posts,
##   and full interaction with hero ArenaFields (mirror walls, prism boards, stakes, cages, magnet wells).

const GOAL_LIMIT: int = 3
const MATCH_POINT: int = 2
const PLAY_SEC: float = 180.0
const BALL_RADIUS: float = 0.86
const BALL_FRICTION: float = 0.62
const BALL_SPEED_CAP: float = 14.5
const SPEAR_SHOT_BASE: float = 11.4
const SPEAR_SHOT_MAX: float = 13.8
const SPEAR_SHOT_CD: float = 0.36
const GOAL_HALF_HEIGHT: float = 3.2
const POST_RADIUS: float = 0.46
const POST_X_INSET: float = 0.32
const GOAL_RESET_SEC: float = 1.3
const GOAL_LINE_INSET: float = 0.22
const WALL_RESTITUTION: float = 0.94

var in_play: bool = true
var pos: Vector2 = PinballConstants.CONTROL_CENTER
var vel: Vector2 = Vector2.ZERO
var spin: float = 0.0
var power_remain: float = 0.0
var power_team: String = ""
var last_touch_id: int = -1
var last_touch_team: String = ""
var last_touch_label: String = ""
var last_touch_power: bool = false
var reset_remain: float = 0.0

var red_goals: int = 0
var blue_goals: int = 0

var _shot_cds: Dictionary = {}


static func goal_y_min() -> float:
	return PinballConstants.MAP_HEIGHT * 0.5 - GOAL_HALF_HEIGHT


static func goal_y_max() -> float:
	return PinballConstants.MAP_HEIGHT * 0.5 + GOAL_HALF_HEIGHT


static func get_goal_posts() -> Array[Vector2]:
	var w := PinballConstants.MAP_WIDTH
	var y0 := goal_y_min()
	var y1 := goal_y_max()
	return [
		Vector2(POST_X_INSET, y0),
		Vector2(POST_X_INSET, y1),
		Vector2(w - POST_X_INSET, y0),
		Vector2(w - POST_X_INSET, y1),
	]


static func get_field_obstacles() -> Array[Dictionary]:
	var w := PinballConstants.MAP_WIDTH
	var h := PinballConstants.MAP_HEIGHT
	return [
		{"pos": Vector2(9.2, h * 0.5), "radius": 1.05, "kind": "shield"},
		{"pos": Vector2(w - 9.2, h * 0.5), "radius": 1.05, "kind": "shield"},
		{"pos": Vector2(w * 0.39, 4.8), "radius": 0.75, "kind": "wing"},
		{"pos": Vector2(w * 0.61, h - 4.8), "radius": 0.75, "kind": "wing"},
	]


func reset() -> void:
	red_goals = 0
	blue_goals = 0
	_shot_cds.clear()
	reset_remain = 0.0
	spin = 0.0
	place_kickoff()


func place_kickoff() -> void:
	pos = PinballConstants.CONTROL_CENTER
	vel = Vector2.ZERO
	in_play = true
	power_remain = 0.0
	power_team = ""
	last_touch_id = -1
	last_touch_team = ""
	last_touch_label = ""
	last_touch_power = false


func _mark_touch(rider: KnightBody, power: bool) -> void:
	last_touch_id = rider.id
	last_touch_team = rider.team
	last_touch_label = rider.label
	last_touch_power = power
	if power:
		power_remain = 0.9
		power_team = rider.team


func _bounce_normal(n: Vector2) -> void:
	var vn := vel.dot(n)
	if vn >= 0.0:
		return
	vel -= n * ((1.0 + WALL_RESTITUTION) * vn)


func _resolve_round_post(post_pos: Vector2, post_r: float) -> void:
	var d := pos - post_pos
	var dist := d.length()
	var min_d := BALL_RADIUS + post_r
	if dist >= min_d:
		return
	var n := d / dist if dist > PinballConstants.EPS else Vector2.RIGHT
	pos = post_pos + n * min_d
	_bounce_normal(n)


func _resolve_pitch_walls() -> void:
	for gp in get_goal_posts():
		_resolve_round_post(gp, POST_RADIUS)
	for obs in get_field_obstacles():
		_resolve_round_post(obs["pos"], float(obs["radius"]))

	var r := BALL_RADIUS
	var min_x := r
	var max_x := PinballConstants.MAP_WIDTH - r
	var min_y := r
	var max_y := PinballConstants.MAP_HEIGHT - r
	var in_mouth := pos.y > goal_y_min() + POST_RADIUS * 0.45 and pos.y < goal_y_max() - POST_RADIUS * 0.45

	if pos.y < min_y:
		pos.y = min_y
		_bounce_normal(Vector2(0.0, 1.0))
	elif pos.y > max_y:
		pos.y = max_y
		_bounce_normal(Vector2(0.0, -1.0))

	if not in_mouth:
		if pos.x < min_x:
			pos.x = min_x
			_bounce_normal(Vector2(1.0, 0.0))
		elif pos.x > max_x:
			pos.x = max_x
			_bounce_normal(Vector2(-1.0, 0.0))


func _resolve_rider_contacts(riders: Array[KnightBody]) -> bool:
	var shot_fired := false
	for rider in riders:
		if not rider.in_play or rider.phasing_remain > 0.0 or rider.airborne_height > 0.1:
			continue
		# 1. Weapon tip power shot
		var cd: float = float(_shot_cds.get(rider.id, 0.0))
		var tip := CombatDamage.spear_tip_pos(rider)
		if cd <= 0.0 and pos.distance_to(tip) <= BALL_RADIUS + PinballConstants.SPEAR_TIP_RADIUS + 0.18:
			var aim := CombatDamage.spear_aim_dir(rider)
			var to_ball := (pos - rider.pos).normalized() if pos.distance_to(rider.pos) > PinballConstants.EPS else aim
			var sdir := (aim * 0.76 + to_ball * 0.24).normalized()
			var fwd := maxf(0.0, rider.vel.dot(sdir))
			var ram_mul := 1.15 if rider.active_ram_remain > 0.0 else 1.0
			var spd := minf(SPEAR_SHOT_MAX, (SPEAR_SHOT_BASE + fwd * 0.38) * ram_mul)
			vel = sdir * spd
			_shot_cds[rider.id] = SPEAR_SHOT_CD
			_mark_touch(rider, true)
			rider.open_fine_tune()
			shot_fired = true

		# 2. Body dribble / goalkeeper block
		var delta := pos - rider.pos
		var dist := delta.length()
		var min_d := rider.radius + BALL_RADIUS
		if dist >= min_d:
			continue
		var n := delta / dist if dist > PinballConstants.EPS else Vector2.RIGHT
		var overlap := min_d - dist
		pos += n * (overlap * 0.78)
		rider.pos -= n * (overlap * 0.22)
		var vn_r := rider.vel.dot(n)
		var vn_b := vel.dot(n)
		var rel := vn_b - vn_r
		if rel < 0.0:
			vel -= n * (rel * 1.48)
			rider.vel += n * (rel * 0.28)
			var ram_pow := rider.active_ram_remain > 0.0 and vn_r > 5.2
			_mark_touch(rider, ram_pow or power_remain > 0.5)
			rider.open_fine_tune()
	return shot_fired


func _resolve_field_interactions(fields: ArenaFields, dt: float) -> void:
	if fields == null:
		return
	for stake in fields.rope_stakes:
		_resolve_round_post(stake["pos"], float(stake["radius"]))
	for wall in fields.mirror_walls:
		var res := ArenaFields._closest_point_on_segment(pos, wall["p0"], wall["p1"])
		var cp: Vector2 = res["point"]
		var d := pos - cp
		var min_d := BALL_RADIUS + float(wall["half_width"])
		if d.length() < min_d:
			var n := d.normalized() if d.length() > PinballConstants.EPS else Vector2.UP
			pos = cp + n * min_d
			_bounce_normal(n)
	for board in fields.prism_boards:
		var res := ArenaFields._closest_point_on_segment(pos, board["p0"], board["p1"])
		var cp: Vector2 = res["point"]
		var d := pos - cp
		var min_d := BALL_RADIUS + float(board["half_width"])
		if d.length() < min_d:
			var b_norm: Vector2 = board["normal"]
			var n: Vector2 = d.normalized() if d.length() > PinballConstants.EPS else b_norm
			pos = cp + n * min_d
			var spd := clampf(vel.length() * 1.25, 8.0, BALL_SPEED_CAP)
			vel = vel.normalized().bounce(n) * spd if vel.length() > PinballConstants.EPS else n * spd
			power_remain = maxf(power_remain, 0.7)
	for well in fields.magnet_wells:
		var d: Vector2 = well["pos"] - pos
		var dist := d.length()
		if dist <= float(well["radius"]) and dist > PinballConstants.EPS:
			vel += (d / dist) * (8.0 * dt)


func _check_goal() -> Dictionary:
	if pos.y <= goal_y_min() or pos.y >= goal_y_max():
		return {}
	var scoring_team := ""
	var burst_x := pos.x
	if pos.x <= GOAL_LINE_INSET:
		scoring_team = "blue"
		burst_x = 0.28
	elif pos.x >= PinballConstants.MAP_WIDTH - GOAL_LINE_INSET:
		scoring_team = "red"
		burst_x = PinballConstants.MAP_WIDTH - 0.28
	else:
		return {}

	if scoring_team == "red":
		red_goals += 1
	else:
		blue_goals += 1

	var own_goal := not last_touch_team.is_empty() and last_touch_team != scoring_team
	var scorer_label := last_touch_label if (last_touch_team == scoring_team and not last_touch_label.is_empty()) else ("红方" if scoring_team == "red" else "蓝方")
	var power_shot := last_touch_power or power_remain > 0.05
	var goal_pos := Vector2(burst_x, pos.y)

	in_play = false
	vel = Vector2.ZERO
	power_remain = 0.0
	reset_remain = GOAL_RESET_SEC

	return {
		"kind": "polo_goal",
		"scoring_team": scoring_team,
		"scorer_label": scorer_label,
		"own_goal": own_goal,
		"power_shot": power_shot,
		"pos": goal_pos,
		"red_goals": red_goals,
		"blue_goals": blue_goals,
	}


func step(dt: float, riders: Array[KnightBody], fields: ArenaFields) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var step_dt := maxf(0.0, dt)
	for k in _shot_cds.keys():
		var rem: float = float(_shot_cds[k]) - step_dt
		if rem <= 0.0:
			_shot_cds.erase(k)
		else:
			_shot_cds[k] = rem

	if reset_remain > 0.0:
		reset_remain = maxf(0.0, reset_remain - step_dt)
		if reset_remain <= 0.0:
			place_kickoff()
			for r in riders:
				if not r.in_play:
					continue
				var d := r.pos - pos
				var min_d := r.radius + BALL_RADIUS + 0.35
				if d.length() < min_d:
					var n := d.normalized() if d.length() > PinballConstants.EPS else Vector2(-1.0 if r.team == "red" else 1.0, 0.0)
					r.pos = pos + n * min_d
		return events

	if not in_play:
		place_kickoff()

	var sub_steps := 2
	var sub_dt := step_dt / float(sub_steps)
	for _s in range(sub_steps):
		pos += vel * sub_dt
		if _resolve_rider_contacts(riders):
			events.append({"kind": "polo_shot", "pos": pos, "team": last_touch_team})
		_resolve_field_interactions(fields, sub_dt)
		_resolve_pitch_walls()
		var goal := _check_goal()
		if not goal.is_empty():
			events.append(goal)
			return events

	vel *= exp(-BALL_FRICTION * step_dt)
	var spd := vel.length()
	if spd < 0.06:
		vel = Vector2.ZERO
		spd = 0.0
	elif spd > BALL_SPEED_CAP:
		vel = (vel / spd) * BALL_SPEED_CAP
		spd = BALL_SPEED_CAP

	spin += spd * step_dt * 1.45
	if power_remain > 0.0:
		power_remain = maxf(0.0, power_remain - step_dt)
		if power_remain <= 0.0:
			power_team = ""

	return events


func get_snapshot() -> Dictionary:
	return {
		"in_play": in_play,
		"pos": pos,
		"vel": vel,
		"radius": BALL_RADIUS,
		"spin": spin,
		"power_remain": power_remain,
		"power_team": power_team,
	}
