class_name MatchSession
extends RefCounted

## Full 2v2 match session controller:
## - Fixed 2v2: Red 1 (Player) + Red 2 (AI Bot) vs Blue 1 (AI Bot) + Blue 2 (AI Bot)
## - Two complete modes: Eight-Kill (八杀) and Control Point Tug-of-War Altar (圣坛占点)
## - Countdown stalls -> Opening Charge -> Playing -> Overtime -> Result -> Instant Restart

var mode: String = PinballConstants.MODE_EIGHT_KILL
var phase: String = PinballConstants.PHASE_COUNTDOWN
var winner: String = "" # "red" | "blue" | "draw" | ""
var win_reason: String = ""

var countdown_remain: float = PinballConstants.MATCH_COUNTDOWN_SEC
var opening_charge_remain: float = 0.0
var time_remain: float = PinballConstants.MATCH_PLAY_SEC
var play_elapsed: float = 0.0

var red_kills: int = 0
var blue_kills: int = 0
var red_score: float = 0.0 # Control Point progress 0..100
var blue_score: float = 0.0 # Control Point progress 0..100

# Control Point tug-of-war altar state
var altar_x: float = PinballConstants.CONTROL_CENTER.x
var altar_pushing: String = "none" # "red" | "blue" | "none"
var altar_contested: bool = false
var altar_bell_icd: float = 0.0
var _afterglow_team: String = "none"
var _afterglow_remain: float = 0.0

var bodies: Array[KnightBody] = []
var player_body: KnightBody
var player_caster: HookCaster
var bots: Dictionary = {} # body_id -> SimpleBot
var potion_field: PotionField

var _events: Array[Dictionary] = []
var _match_point_announced: bool = false
var _seed_counter: int = 1000


func _init(initial_mode: String = PinballConstants.MODE_EIGHT_KILL, seed_val: int = 0) -> void:
	mode = initial_mode
	_seed_counter = seed_val if seed_val != 0 else int(Time.get_ticks_usec() % 100000)
	player_caster = HookCaster.new()
	potion_field = PotionField.new(_seed_counter + 7)
	_build_roster()
	restart(mode)


func _build_roster() -> void:
	bodies.clear()
	bots.clear()
	var red_spawns := PinballConstants.red_spawns()
	var blue_spawns := PinballConstants.blue_spawns()

	player_body = KnightBody.create(1, "red", 1, true, red_spawns[0]["pos"], red_spawns[0]["facing"], "hook")
	var red2 := KnightBody.create(2, "red", 2, false, red_spawns[1]["pos"], red_spawns[1]["facing"], "hook")
	var blue1 := KnightBody.create(3, "blue", 1, false, blue_spawns[0]["pos"], blue_spawns[0]["facing"], "hook")
	var blue2 := KnightBody.create(4, "blue", 2, false, blue_spawns[1]["pos"], blue_spawns[1]["facing"], "hook")

	bodies = [player_body, red2, blue1, blue2]
	bots[2] = SimpleBot.new(red2, _seed_counter + 21)
	bots[3] = SimpleBot.new(blue1, _seed_counter + 31)
	bots[4] = SimpleBot.new(blue2, _seed_counter + 41)


func restart(new_mode: String = "") -> void:
	if not new_mode.is_empty():
		mode = new_mode
	phase = PinballConstants.PHASE_COUNTDOWN
	winner = ""
	win_reason = ""
	countdown_remain = PinballConstants.MATCH_COUNTDOWN_SEC
	opening_charge_remain = 0.0
	time_remain = PinballConstants.MATCH_PLAY_SEC
	play_elapsed = 0.0
	red_kills = 0
	blue_kills = 0
	red_score = 0.0
	blue_score = 0.0
	altar_x = PinballConstants.CONTROL_CENTER.x
	altar_pushing = "none"
	altar_contested = false
	altar_bell_icd = 0.0
	_afterglow_team = "none"
	_afterglow_remain = 0.0
	_match_point_announced = false
	_events.clear()

	player_caster.reset()
	potion_field.reset()
	for body in bodies:
		body.reset_for_match()
	for bot in bots.values():
		bot.reset()
	_events.append({"kind": "match_reset", "mode": mode})


func skip_countdown() -> void:
	if phase != PinballConstants.PHASE_COUNTDOWN:
		return
	countdown_remain = 0.0
	_begin_playing()


func _begin_playing() -> void:
	phase = PinballConstants.PHASE_PLAYING
	opening_charge_remain = PinballConstants.OPENING_CHARGE_SEC
	for body in bodies:
		WarhorseGait.snap_charge_facing(body)
		body.invincible_remain = PinballConstants.OPENING_CHARGE_SEC
	_events.append({"kind": "gates_open"})


func pillars_enabled() -> bool:
	return mode == PinballConstants.MODE_CONTROL_POINT


func posts_enabled() -> bool:
	return mode == PinballConstants.MODE_EIGHT_KILL


func stalls_active() -> bool:
	return phase == PinballConstants.PHASE_COUNTDOWN


func drain_events() -> Array[Dictionary]:
	var out := _events.duplicate()
	_events.clear()
	return out


func get_altar_snapshot() -> Dictionary:
	if mode != PinballConstants.MODE_CONTROL_POINT:
		return {}
	return {
		"pos": Vector2(altar_x, PinballConstants.CONTROL_CENTER.y),
		"radius": PinballConstants.CONTROL_POINT_RADIUS,
		"bell_radius": PinballConstants.ALTAR_BELL_RADIUS,
		"pushing": altar_pushing,
		"contested": altar_contested,
		"red_pct": red_score,
		"blue_pct": blue_score,
	}


func get_player_aim_preview(aim_dir: Vector2) -> Dictionary:
	return player_caster.get_aim_preview(player_body, bodies, aim_dir, pillars_enabled(), posts_enabled())


func get_caster_for(body_id: int) -> HookCaster:
	if body_id == player_body.id:
		return player_caster
	if bots.has(body_id):
		return bots[body_id].caster
	return null


func step(dt: float, player_sample: Dictionary) -> void:
	var step_dt := clampf(dt, 0.0, ArenaPhysics.MAX_DT)
	if step_dt <= 0.0:
		return

	if phase == PinballConstants.PHASE_COUNTDOWN:
		countdown_remain = maxf(0.0, countdown_remain - step_dt)
		if countdown_remain <= 0.0:
			_begin_playing()

	var is_charging := opening_charge_remain > 0.0
	if is_charging:
		opening_charge_remain = maxf(0.0, opening_charge_remain - step_dt)

	if phase == PinballConstants.PHASE_PLAYING or phase == PinballConstants.PHASE_OVERTIME:
		play_elapsed += step_dt
		time_remain = maxf(0.0, time_remain - step_dt)

	# 1. Tick respawn timers for fallen knights.
	for body in bodies:
		if not body.in_play and phase != PinballConstants.PHASE_RESULT:
			body.respawn_remain = maxf(0.0, body.respawn_remain - step_dt)
			if body.respawn_remain <= 0.0:
				body.respawn_now()
				_events.append({
					"kind": "respawn",
					"unit_id": body.id,
					"label": body.label,
					"team": body.team,
					"pos": body.pos,
				})

	# 2. Tick player & bot controls / skills before physics.
	var skill_hits: Array[Dictionary] = []
	skill_hits.append_array(_tick_player(step_dt, player_sample, is_charging))

	var bot_ctx := {
		"pillars_enabled": pillars_enabled(),
		"posts_enabled": posts_enabled(),
		"potion": potion_field.get_pickup(),
		"altar": get_altar_snapshot(),
	}
	for bot in bots.values():
		skill_hits.append_array(bot.tick(step_dt, bodies, phase, opening_charge_remain, bot_ctx))

	# 3. Step deterministic arena physics.
	var phys_opts := {
		"pillars_enabled": pillars_enabled(),
		"posts_enabled": posts_enabled(),
		"stalls": ArenaPhysics.default_stalls() if stalls_active() else [],
		"altar_bell": {"pos": Vector2(altar_x, PinballConstants.CONTROL_CENTER.y), "radius": PinballConstants.ALTAR_BELL_RADIUS} if mode == PinballConstants.MODE_CONTROL_POINT else {},
	}
	var phys := ArenaPhysics.step_physics(bodies, step_dt, phys_opts)
	var wall_hits: Dictionary = phys["wall_hit_ids"]
	var phys_hits: Array[Dictionary] = phys["hits"]
	var bell_rams: Array[int] = phys["bell_ram_ids"]

	for bid in wall_hits.keys():
		var b := _find_body(int(bid))
		if b != null:
			_events.append({"kind": "wall_hit", "unit_id": b.id, "pos": b.pos, "speed": b.speed()})

	# 4. After-physics skill sweep (Shield Shove dash, Ult charge sweep, Hook yank settle).
	var after_hits: Array[Dictionary] = []
	after_hits.append_array(player_caster.after_physics(player_body, step_dt, bodies, wall_hits.has(player_body.id)))
	for bot_id in bots.keys():
		var bot: SimpleBot = bots[bot_id]
		after_hits.append_array(bot.after_physics(step_dt, bodies, wall_hits.has(bot_id)))

	# Collect Hook VFX events from all casters.
	_collect_caster_fx(player_caster)
	for bot in bots.values():
		_collect_caster_fx(bot.caster)

	# 5. Process all combat hits (damage stats, ult energy, knockouts, floating text events).
	var all_hits: Array[Dictionary] = []
	all_hits.append_array(skill_hits)
	all_hits.append_array(phys_hits)
	all_hits.append_array(after_hits)
	_process_hits(all_hits)

	# 6. Mode-specific mechanics (Potions / Tug-of-War Altar).
	if phase == PinballConstants.PHASE_PLAYING or phase == PinballConstants.PHASE_OVERTIME:
		if mode == PinballConstants.MODE_EIGHT_KILL:
			var grabs := potion_field.tick(bodies, play_elapsed, true)
			for grab in grabs:
				_events.append({
					"kind": "potion_grab",
					"potion_kind": grab["kind"],
					"label": grab["label"],
					"unit_id": grab["unit_id"],
					"unit_label": grab["unit_label"],
					"team": grab["team"],
					"pos": grab["pos"],
					"healed": grab["healed"],
				})
		elif mode == PinballConstants.MODE_CONTROL_POINT:
			_tick_control_altar(step_dt, bell_rams)

	# 7. Check match end conditions & overtime transitions.
	_check_match_end()


func _tick_player(dt: float, sample: Dictionary, is_charging: bool) -> Array[Dictionary]:
	CombatDamage.tick_ult_energy(player_body, dt)
	var pillars_on := pillars_enabled()
	var posts_on := posts_enabled()

	if not player_body.in_play:
		player_body.has_aim = false
		player_body.horse_drive_remain = 0.0
		return player_caster.tick(player_body, dt, bodies, pillars_on, posts_on)

	var has_aim: bool = sample.get("has_aim", false)
	var aim_vec: Vector2 = sample.get("aim", player_body.facing)

	if phase == PinballConstants.PHASE_COUNTDOWN:
		player_body.has_aim = has_aim
		if has_aim and aim_vec.length_squared() > PinballConstants.EPS:
			player_body.aim = aim_vec.normalized()
		WarhorseGait.step_gait(player_body, dt, has_aim, aim_vec, true, false)
		return player_caster.tick(player_body, dt, bodies, pillars_on, posts_on)

	if is_charging:
		WarhorseGait.apply_opening_charge(player_body, dt, opening_charge_remain)
		return player_caster.tick(player_body, dt, bodies, pillars_on, posts_on)

	if phase == PinballConstants.PHASE_RESULT:
		WarhorseGait.step_gait(player_body, dt, false, Vector2.ZERO, false, false)
		return player_caster.tick(player_body, dt, bodies, pillars_on, posts_on)

	player_caster.handle_input(player_body, sample, bodies, pillars_on, posts_on)
	if has_aim and aim_vec.length_squared() > PinballConstants.EPS:
		player_body.aim = aim_vec.normalized()
		player_body.has_aim = true
	else:
		player_body.has_aim = false

	var hits := player_caster.tick(player_body, dt, bodies, pillars_on, posts_on)
	if (
		player_body.in_play
		and not player_caster.is_displacing()
		and is_equal_approx(player_body.friction_mul, 1.0)
	):
		WarhorseGait.step_gait(
			player_body,
			dt,
			has_aim,
			aim_vec,
			false,
			player_caster.aiming_slot != 0 or not player_caster.get_windup_info().is_empty()
		)
		if has_aim:
			WarhorseGait.try_wall_rebound_boost(player_body, aim_vec)
	else:
		player_body.horse_drive_remain = 0.0
	return hits


func _collect_caster_fx(caster: HookCaster) -> void:
	for ev in caster.drain_fx_events():
		_events.append(ev)


func _find_body(unit_id: int) -> KnightBody:
	for b in bodies:
		if b.id == unit_id:
			return b
	return null


func _process_hits(hits: Array[Dictionary]) -> void:
	if hits.is_empty():
		return
	CombatDamage.credit_ult_combat(bodies, hits)
	for hit in hits:
		var victim := _find_body(int(hit.get("victim_id", -1)))
		var source := _find_body(int(hit.get("source_id", -1)))
		var dmg: float = float(hit.get("damage", 0.0))
		var absorbed: float = float(hit.get("shield_absorbed", 0.0))
		if source != null and dmg > 0.0:
			source.damage_dealt += dmg
		if victim != null and source != null and source.id != victim.id and (dmg > 0.0 or absorbed > 0.0):
			victim.last_attacker_id = source.id
			victim.recent_damage_by[source.id] = play_elapsed

		_events.append({
			"kind": "hit",
			"victim_id": hit.get("victim_id", -1),
			"source_id": hit.get("source_id", -1),
			"damage": dmg,
			"shield_absorbed": absorbed,
			"hit_kind": hit.get("hit_kind", "basic"),
			"joust_result": hit.get("joust_result", ""),
			"active_ram_crit": hit.get("active_ram_crit", false),
			"tag": hit.get("tag", ""),
			"pos": hit.get("pos", victim.pos if victim != null else Vector2.ZERO),
		})

	# Check knockouts for any live knight dropped to <= 0 HP.
	for body in bodies:
		if body.in_play and body.hp <= PinballConstants.EPS:
			_handle_knockout(body)


func _handle_knockout(victim: KnightBody) -> void:
	victim.in_play = false
	victim.hp = 0.0
	victim.vel = Vector2.ZERO
	victim.deaths += 1
	var old_streak := victim.kill_streak
	victim.kill_streak = 0
	victim.respawn_remain = (
		PinballConstants.RESPAWN_SEC_EIGHT_KILL
		if mode == PinballConstants.MODE_EIGHT_KILL
		else PinballConstants.RESPAWN_SEC_CONTROL
	)

	var killer := _find_body(victim.last_attacker_id)
	var killer_team := killer.team if killer != null else ("blue" if victim.team == "red" else "red")
	if killer_team == "red":
		red_kills += 1
	else:
		blue_kills += 1

	var shutdown := false
	if killer != null and killer.team != victim.team:
		killer.kills += 1
		killer.kill_streak += 1
		if mode == PinballConstants.MODE_EIGHT_KILL and old_streak >= PinballConstants.BOUNTY_STREAK_MIN:
			shutdown = true
			killer.ult_energy = minf(PinballConstants.ULT_ENERGY_MAX, killer.ult_energy + PinballConstants.BOUNTY_SHUTDOWN_ULT)
			killer.bounty_speed_remain = PinballConstants.BOUNTY_SHUTDOWN_SPEED_SEC

	# Credit assists within 3s window.
	var assist_labels: Array[String] = []
	for att_id in victim.recent_damage_by.keys():
		var t_hit: float = float(victim.recent_damage_by[att_id])
		if play_elapsed - t_hit > PinballConstants.ASSIST_WINDOW_SEC:
			continue
		if killer != null and int(att_id) == killer.id:
			continue
		var ally := _find_body(int(att_id))
		if ally != null and ally.team == killer_team:
			ally.assists += 1
			assist_labels.append(ally.label)

	_events.append({
		"kind": "knockout",
		"victim_id": victim.id,
		"victim_label": victim.label,
		"victim_team": victim.team,
		"killer_id": killer.id if killer != null else -1,
		"killer_label": killer.label if killer != null else ("红队" if killer_team == "red" else "蓝队"),
		"killer_team": killer_team,
		"assists": assist_labels,
		"shutdown": shutdown,
		"killer_streak": killer.kill_streak if killer != null else 0,
		"pos": victim.pos,
	})

	if mode == PinballConstants.MODE_EIGHT_KILL and not _match_point_announced:
		if red_kills >= PinballConstants.EIGHT_KILL_MATCH_POINT or blue_kills >= PinballConstants.EIGHT_KILL_MATCH_POINT:
			_match_point_announced = true
			_events.append({"kind": "match_point", "team": "red" if red_kills >= PinballConstants.EIGHT_KILL_MATCH_POINT else "blue"})


func _tick_control_altar(dt: float, bell_rams: Array[int]) -> void:
	if altar_bell_icd > 0.0:
		altar_bell_icd = maxf(0.0, altar_bell_icd - dt)
	if _afterglow_remain > 0.0:
		_afterglow_remain = maxf(0.0, _afterglow_remain - dt)
		if _afterglow_remain <= 0.0:
			_afterglow_team = "none"

	var altar_pos := Vector2(altar_x, PinballConstants.CONTROL_CENTER.y)
	var red_in := 0
	var blue_in := 0
	for body in bodies:
		if not body.in_play:
			continue
		if body.pos.distance_to(altar_pos) <= PinballConstants.CONTROL_POINT_RADIUS:
			if body.team == "red":
				red_in += 1
			else:
				blue_in += 1

	# High-speed copper bell ram gives an instant tug-of-war surge!
	if altar_bell_icd <= 0.0 and not bell_rams.is_empty():
		var rammer := _find_body(bell_rams[0])
		if rammer != null:
			altar_bell_icd = PinballConstants.ALTAR_BELL_RAM_ICD
			var shift := PinballConstants.ALTAR_BELL_RAM_SHIFT if rammer.team == "red" else -PinballConstants.ALTAR_BELL_RAM_SHIFT
			altar_x = clampf(altar_x + shift, PinballConstants.ALTAR_MIN_X, PinballConstants.ALTAR_MAX_X)
			_afterglow_team = rammer.team
			_afterglow_remain = PinballConstants.CONTROL_AFTERGLOW_SEC
			_events.append({
				"kind": "bell_ram",
				"unit_id": rammer.id,
				"label": rammer.label,
				"team": rammer.team,
				"pos": Vector2(altar_x, PinballConstants.CONTROL_CENTER.y),
			})

	altar_contested = red_in > 0 and blue_in > 0
	var push_dir := 0.0
	var push_speed := 0.0
	if altar_contested:
		altar_pushing = "none"
	elif red_in > 0:
		altar_pushing = "red"
		_afterglow_team = "red"
		_afterglow_remain = PinballConstants.CONTROL_AFTERGLOW_SEC
		push_dir = 1.0
		push_speed = PinballConstants.ALTAR_PUSH_SPEED_DUO if red_in >= 2 else PinballConstants.ALTAR_PUSH_SPEED_SOLO
	elif blue_in > 0:
		altar_pushing = "blue"
		_afterglow_team = "blue"
		_afterglow_remain = PinballConstants.CONTROL_AFTERGLOW_SEC
		push_dir = -1.0
		push_speed = PinballConstants.ALTAR_PUSH_SPEED_DUO if blue_in >= 2 else PinballConstants.ALTAR_PUSH_SPEED_SOLO
	elif _afterglow_remain > 0.0 and _afterglow_team != "none":
		altar_pushing = _afterglow_team
		push_dir = 1.0 if _afterglow_team == "red" else -1.0
		push_speed = PinballConstants.ALTAR_PUSH_SPEED_SOLO * 0.65
	else:
		altar_pushing = "none"

	if push_dir != 0.0:
		altar_x = clampf(altar_x + push_dir * push_speed * dt, PinballConstants.ALTAR_MIN_X, PinballConstants.ALTAR_MAX_X)

	var delta_x := altar_x - PinballConstants.CONTROL_CENTER.x
	red_score = clampf((delta_x / PinballConstants.ALTAR_RAIL_HALF_SPAN) * 100.0, 0.0, 100.0)
	blue_score = clampf((-delta_x / PinballConstants.ALTAR_RAIL_HALF_SPAN) * 100.0, 0.0, 100.0)


func _finish_match(win_team: String, reason: String) -> void:
	phase = PinballConstants.PHASE_RESULT
	winner = win_team
	win_reason = reason
	_events.append({"kind": "match_end", "winner": winner, "reason": win_reason})


func _team_hp_sum(team_id: String) -> float:
	var total := 0.0
	for b in bodies:
		if b.team == team_id and b.in_play:
			total += b.hp
	return total


func _check_match_end() -> void:
	if phase != PinballConstants.PHASE_PLAYING and phase != PinballConstants.PHASE_OVERTIME:
		return

	if mode == PinballConstants.MODE_EIGHT_KILL:
		if phase == PinballConstants.PHASE_PLAYING:
			if red_kills >= PinballConstants.EIGHT_KILL_LIMIT:
				_finish_match("red", "率先达成 8 杀！")
				return
			if blue_kills >= PinballConstants.EIGHT_KILL_LIMIT:
				_finish_match("blue", "敌方率先达成 8 杀")
				return
			if time_remain <= 0.0:
				if red_kills != blue_kills:
					_finish_match("red" if red_kills > blue_kills else "blue", "时间到，击杀领先获胜")
				else:
					phase = PinballConstants.PHASE_OVERTIME
					time_remain = PinballConstants.MATCH_OVERTIME_SEC
					_events.append({"kind": "overtime_start"})
		else:
			if red_kills != blue_kills:
				_finish_match("red" if red_kills > blue_kills else "blue", "加时赛率先超前击杀！")
			elif time_remain <= 0.0:
				var r_hp := _team_hp_sum("red")
				var b_hp := _team_hp_sum("blue")
				if absf(r_hp - b_hp) < 1.0:
					_finish_match("draw", "加时赛双方势均力敌")
				else:
					_finish_match("red" if r_hp > b_hp else "blue", "加时结束，比较存活总血量")
	else:
		if red_score >= PinballConstants.MATCH_SCORE_LIMIT - 0.05:
			_finish_match("red", "圣坛推抵终线，绝杀获胜！")
			return
		if blue_score >= PinballConstants.MATCH_SCORE_LIMIT - 0.05:
			_finish_match("blue", "蓝方圣坛推抵终线")
			return
		if time_remain <= 0.0:
			if phase == PinballConstants.PHASE_PLAYING:
				if absf(red_score - blue_score) >= 0.5:
					_finish_match("red" if red_score > blue_score else "blue", "时间到，圣坛推进领先获胜")
				else:
					phase = PinballConstants.PHASE_OVERTIME
					time_remain = PinballConstants.MATCH_OVERTIME_SEC
					_events.append({"kind": "overtime_start"})
			else:
				if absf(red_score - blue_score) >= 0.5:
					_finish_match("red" if red_score > blue_score else "blue", "加时圣坛推进领先")
				elif red_kills != blue_kills:
					_finish_match("red" if red_kills > blue_kills else "blue", "加时圣坛平分，比较总击破数")
				else:
					_finish_match("draw", "加时赛平局")
