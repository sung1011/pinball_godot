class_name MatchSession
extends RefCounted

## Unified match session controller supporting all 10 heroes, 4 archetypes,
## persistent ArenaFields, and all 8 playable 2.5D/3D game modes:
## eight_kill, control_point, arena_brawl, royal_polo, kof_duel, four_teams, bomb_tag, ring_tilt.

var mode: String = ModeCatalog.MODE_EIGHT_KILL
var phase: String = PinballConstants.PHASE_COUNTDOWN
var winner: String = "" # "red" | "blue" | "gold" | "jade" | ... | "draw" | ""
var win_reason: String = ""

var countdown_remain: float = PinballConstants.MATCH_COUNTDOWN_SEC
var opening_charge_remain: float = 0.0
var time_remain: float = PinballConstants.MATCH_PLAY_SEC
var play_elapsed: float = 0.0

var red_kills: int = 0
var blue_kills: int = 0
var team_kills: Dictionary = {"red": 0, "blue": 0, "gold": 0, "jade": 0}
var red_score: float = 0.0
var blue_score: float = 0.0

# Control Point tug-of-war altar state
var altar_x: float = PinballConstants.CONTROL_CENTER.x
var altar_pushing: String = "none"
var altar_contested: bool = false
var altar_bell_icd: float = 0.0
var _afterglow_team: String = "none"
var _afterglow_remain: float = 0.0

var player_hero_id: String = "hook"
var bodies: Array[KnightBody] = []
var player_body: KnightBody
var player_caster: HeroCaster
var bots: Dictionary = {} # body_id -> SimpleBot
var potion_field: PotionField
var fields: ArenaFields

# Mode controllers
var arena_brawl: ArenaBrawlMode
var royal_polo: RoyalPoloMode
var kof_duel: KofDuelMode
var bomb_tag: BombTagMode
var ring_tilt: RingTiltMode
var bounty_8: Bounty8Mode
var iron_royale: IronRoyaleMode
var iron_rally: IronRallyMode
var royal_pinball: RoyalPinballMode
var pve_campaign: PveCampaignMode
var meta: MetaProgression = null

var _kof_pending_relays: Dictionary = {} # body_id -> {hero_id, remain}
var _events: Array[Dictionary] = []
var _match_point_announced: bool = false
var _seed_counter: int = 1000


func _init(
	initial_mode: String = ModeCatalog.MODE_EIGHT_KILL,
	seed_val: int = 0,
	initial_hero: String = "hook",
	meta_ref: MetaProgression = null
) -> void:
	meta = meta_ref
	mode = initial_mode if ModeCatalog.is_valid_mode(initial_mode) else ModeCatalog.MODE_EIGHT_KILL
	player_hero_id = initial_hero if HeroCatalog.HERO_IDS.has(initial_hero) else "hook"
	_seed_counter = seed_val if seed_val != 0 else int(Time.get_ticks_usec() % 100000)
	potion_field = PotionField.new(_seed_counter + 7)
	fields = ArenaFields.new()
	arena_brawl = ArenaBrawlMode.new(_seed_counter + 11)
	royal_polo = RoyalPoloMode.new()
	kof_duel = KofDuelMode.new(_seed_counter + 13)
	bomb_tag = BombTagMode.new(_seed_counter + 17)
	ring_tilt = RingTiltMode.new(_seed_counter + 19)
	bounty_8 = Bounty8Mode.new()
	iron_royale = IronRoyaleMode.new(_seed_counter + 23)
	iron_rally = IronRallyMode.new()
	royal_pinball = RoyalPinballMode.new(_seed_counter + 29)
	pve_campaign = PveCampaignMode.new(_seed_counter + 37)
	restart(mode)


func _build_roster() -> void:
	_kof_pending_relays.clear()
	MatchRosterFactory.build_roster(self, _seed_counter)


func set_player_hero(new_hero_id: String, reshuffle_bots: bool = false) -> void:
	player_hero_id = new_hero_id if HeroCatalog.HERO_IDS.has(new_hero_id) else "hook"
	if reshuffle_bots:
		_seed_counter += 17
	restart(mode)


func cycle_player_hero(step_dir: int = 1) -> String:
	var idx := HeroCatalog.HERO_IDS.find(player_hero_id)
	if idx < 0:
		idx = 0
	var next_idx := (idx + step_dir + HeroCatalog.HERO_IDS.size()) % HeroCatalog.HERO_IDS.size()
	set_player_hero(HeroCatalog.HERO_IDS[next_idx], true)
	return player_hero_id


func set_mode(new_mode: String) -> void:
	var target := new_mode if ModeCatalog.is_valid_mode(new_mode) else ModeCatalog.MODE_EIGHT_KILL
	restart(target)


func restart(new_mode: String = "") -> void:
	if not new_mode.is_empty() and ModeCatalog.is_valid_mode(new_mode):
		mode = new_mode
	_build_roster()

	var minfo := ModeCatalog.get_mode_info(mode)
	phase = PinballConstants.PHASE_COUNTDOWN
	winner = ""
	win_reason = ""
	countdown_remain = PinballConstants.MATCH_COUNTDOWN_SEC
	opening_charge_remain = 0.0
	time_remain = float(minfo["duration"])
	play_elapsed = 0.0
	red_kills = 0
	blue_kills = 0
	team_kills = {"red": 0, "blue": 0, "gold": 0, "jade": 0}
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
	fields.reset()
	arena_brawl.reset()
	royal_polo.reset()
	bomb_tag.reset(bodies)
	ring_tilt.reset(bodies)
	bounty_8.reset(bodies)
	iron_royale.reset(bodies)
	iron_rally.reset(bodies)
	royal_pinball.reset(bodies)
	if ModeCatalog.is_pve_mode(mode):
		pve_campaign.reset(mode, bodies)

	for body in bodies:
		body.reset_for_match()
	if ModeCatalog.is_pve_mode(mode):
		player_body.max_hp += 80.0
		player_body.hp = player_body.max_hp
	if meta != null:
		meta.apply_to_player_body(player_body)
	for bot in bots.values():
		bot.reset()
	_events.append({"kind": "match_reset", "mode": mode, "hero_id": player_hero_id})
	_events.append({"kind": "roster_rebuilt"})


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
	return mode == ModeCatalog.MODE_CONTROL_POINT or mode == ModeCatalog.MODE_BOMB_TAG


func posts_enabled() -> bool:
	return mode == ModeCatalog.MODE_EIGHT_KILL or mode == ModeCatalog.MODE_KOF_DUEL


func polo_obstacles_enabled() -> bool:
	return mode == ModeCatalog.MODE_ROYAL_POLO


func rally_obstacles_enabled() -> bool:
	return mode == ModeCatalog.MODE_IRON_RALLY


func stalls_active() -> bool:
	if (
		mode == ModeCatalog.MODE_BOMB_TAG
		or mode == ModeCatalog.MODE_RING_TILT
		or mode == ModeCatalog.MODE_FOUR_TEAMS
		or mode == ModeCatalog.MODE_BOUNTY_8
		or mode == ModeCatalog.MODE_IRON_ROYALE
		or mode == ModeCatalog.MODE_IRON_RALLY
		or mode == ModeCatalog.MODE_ROYAL_PINBALL
		or ModeCatalog.is_pve_mode(mode)
	):
		return false
	return phase == PinballConstants.PHASE_COUNTDOWN


func get_safe_rect() -> Dictionary:
	if mode == ModeCatalog.MODE_BOMB_TAG:
		return bomb_tag.safe_rect()
	if mode == ModeCatalog.MODE_BOUNTY_8:
		return bounty_8.safe_rect(play_elapsed)
	if mode == ModeCatalog.MODE_FOUR_TEAMS:
		var t := clampf((play_elapsed - 45.0) / 85.0, 0.0, 1.0)
		if t <= 0.01:
			return {"min_x": 0.0, "max_x": PinballConstants.MAP_WIDTH, "min_y": 0.0, "max_y": PinballConstants.MAP_HEIGHT, "active": false}
		var mx := lerpf(0.0, 12.5, t)
		var my := lerpf(0.0, 5.2, t)
		return {
			"min_x": mx,
			"max_x": PinballConstants.MAP_WIDTH - mx,
			"min_y": my,
			"max_y": PinballConstants.MAP_HEIGHT - my,
			"active": true,
		}
	return {}


func get_fire_ring() -> Dictionary:
	if mode == ModeCatalog.MODE_IRON_ROYALE:
		return iron_royale.get_fire_ring()
	return {}


func drain_events() -> Array[Dictionary]:
	var out := _events.duplicate()
	_events.clear()
	return out


func get_altar_snapshot() -> Dictionary:
	if mode != ModeCatalog.MODE_CONTROL_POINT:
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


func get_player_aim_preview(aim_dir: Vector2, pointer_pos: Vector2 = Vector2.ZERO, has_pointer: bool = false) -> Dictionary:
	return player_caster.get_aim_preview(player_body, bodies, aim_dir, pillars_enabled(), posts_enabled(), pointer_pos, has_pointer, fields)


func get_caster_for(body_id: int) -> HeroCaster:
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

	# 1. Tick respawn / KOF relay timers
	_tick_respawns_and_relays(step_dt)

	# 2. Tick player & bot controls / skills before physics
	var skill_hits: Array[Dictionary] = []
	skill_hits.append_array(_tick_player(step_dt, player_sample, is_charging))

	var sr := get_safe_rect()
	var fr := get_fire_ring()
	for bot in bots.values():
		var b_ctx := {
			"pillars_enabled": pillars_enabled(),
			"posts_enabled": posts_enabled(),
			"potion": potion_field.get_pickup() if mode == ModeCatalog.MODE_EIGHT_KILL else {},
			"altar": get_altar_snapshot(),
			"fields": fields,
			"safe_rect": sr,
			"fire_ring": fr,
			"brawl_orb": arena_brawl.get_nearest_orb(bot.body.pos) if mode == ModeCatalog.MODE_ARENA_BRAWL else {},
			"polo": royal_polo.get_snapshot() if mode == ModeCatalog.MODE_ROYAL_POLO else {},
			"bomb_tag": {"bombs": bomb_tag.bombs} if mode == ModeCatalog.MODE_BOMB_TAG else {},
			"ring_target": ring_tilt.get_best_ring_for(bot.body.pos) if mode == ModeCatalog.MODE_RING_TILT else {},
			"royale_loot": iron_royale.get_nearest_loot_or_crate(bot.body.pos) if mode == ModeCatalog.MODE_IRON_ROYALE else {},
			"bounty_target": bounty_8.get_high_value_target(bot.body, bodies) if mode == ModeCatalog.MODE_BOUNTY_8 else null,
			"rally_cp": iron_rally.next_checkpoint_for(bot.body.id) if mode == ModeCatalog.MODE_IRON_RALLY else {},
			"pinball_target": royal_pinball.get_best_target_for(bot.body.pos) if mode == ModeCatalog.MODE_ROYAL_PINBALL else null,
		}
		skill_hits.append_array(bot.tick(step_dt, bodies, phase, opening_charge_remain, b_ctx))

	# 3. Step deterministic arena physics
	var phys_opts := {
		"pillars_enabled": pillars_enabled(),
		"posts_enabled": posts_enabled(),
		"polo_obstacles": polo_obstacles_enabled(),
		"rally_obstacles": rally_obstacles_enabled(),
		"stalls": ArenaPhysics.default_stalls() if stalls_active() else [],
		"altar_bell": {"pos": Vector2(altar_x, PinballConstants.CONTROL_CENTER.y), "radius": PinballConstants.ALTAR_BELL_RADIUS} if mode == ModeCatalog.MODE_CONTROL_POINT else {},
		"fields": fields,
	}
	var phys := ArenaPhysics.step_physics(bodies, step_dt, phys_opts)
	var wall_hits: Dictionary = phys["wall_hit_ids"]
	var phys_hits: Array[Dictionary] = phys["hits"]
	var bell_rams: Array[int] = phys["bell_ram_ids"]

	for bid in wall_hits.keys():
		var b := _find_body(int(bid))
		if b != null:
			_events.append({"kind": "wall_hit", "unit_id": b.id, "pos": b.pos, "speed": b.speed()})

	# 4. After-physics skill sweep & ArenaFields tick
	var after_hits: Array[Dictionary] = []
	after_hits.append_array(player_caster.after_physics(player_body, step_dt, bodies, wall_hits.has(player_body.id), fields))
	for bot_id in bots.keys():
		var bot: SimpleBot = bots[bot_id]
		after_hits.append_array(bot.after_physics(step_dt, bodies, wall_hits.has(bot_id), fields))

	var field_hits := fields.tick_fields(step_dt, bodies, pillars_enabled(), posts_enabled())
	for fev in fields.drain_fx_events():
		if fev.get("kind", "") == "gale_catch":
			var c := get_caster_for(int(fev.get("owner_id", -1)))
			if c is GaleCaster:
				c.on_boomerang_caught()
		_events.append(fev)

	_collect_caster_fx(player_caster)
	for bot in bots.values():
		_collect_caster_fx(bot.caster)

	# 5. Collect all combat hits
	var all_hits: Array[Dictionary] = []
	all_hits.append_array(skill_hits)
	all_hits.append_array(phys_hits)
	all_hits.append_array(after_hits)
	all_hits.append_array(field_hits)

	# 6. Mode-specific mechanics during active play
	if phase == PinballConstants.PHASE_PLAYING or phase == PinballConstants.PHASE_OVERTIME:
		if mode == ModeCatalog.MODE_EIGHT_KILL:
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
		elif mode == ModeCatalog.MODE_CONTROL_POINT:
			_tick_control_altar(step_dt, bell_rams)
		elif mode == ModeCatalog.MODE_ARENA_BRAWL:
			arena_brawl.on_combat_hits(all_hits, bodies)
			var br := arena_brawl.step(step_dt, bodies, play_elapsed)
			all_hits.append_array(br["hits"])
			for bev in br["events"]:
				_events.append(bev)
			for ref in br["cd_refunds"]:
				var c := get_caster_for(int(ref["unit_id"]))
				if c != null:
					var sec := float(ref["seconds"])
					for idx in range(4):
						c.cds[idx] = maxf(0.0, c.cds[idx] - sec)
		elif mode == ModeCatalog.MODE_ROYAL_POLO:
			for pev in royal_polo.step(step_dt, bodies, fields):
				_events.append(pev)
		elif mode == ModeCatalog.MODE_BOMB_TAG:
			var bt := bomb_tag.step(step_dt, bodies, all_hits)
			for btev in bt["events"]:
				_events.append(btev)
			if bool(bt["ended"]):
				_finish_match(bt["winner"], bt["reason"])
		elif mode == ModeCatalog.MODE_RING_TILT:
			for rev in ring_tilt.step(step_dt, time_remain, bodies):
				_events.append(rev)
		elif mode == ModeCatalog.MODE_FOUR_TEAMS or mode == ModeCatalog.MODE_BOUNTY_8:
			_tick_four_teams_zone(step_dt, sr, all_hits)
		elif mode == ModeCatalog.MODE_IRON_ROYALE:
			var ir := iron_royale.step(step_dt, play_elapsed, bodies)
			all_hits.append_array(ir["hits"])
			for irev in ir["events"]:
				_events.append(irev)
			if bool(ir["ended"]):
				_finish_match(ir["winner"], ir["reason"])
		elif mode == ModeCatalog.MODE_IRON_RALLY:
			var rl := iron_rally.step(step_dt, play_elapsed, bodies)
			all_hits.append_array(rl["hits"])
			for rlev in rl["events"]:
				_events.append(rlev)
			if bool(rl["ended"]):
				_finish_match(rl["winner"], rl["reason"])
		elif mode == ModeCatalog.MODE_ROYAL_PINBALL:
			var pb := royal_pinball.step(step_dt, bodies)
			var t_add := float(pb["time_bonus"])
			if t_add > 0.0:
				time_remain = minf(RoyalPinballMode.MAX_TIME_SEC, time_remain + t_add)
			for pbev in pb["events"]:
				_events.append(pbev)
		elif ModeCatalog.is_pve_mode(mode):
			for cd_v in player_caster.cds:
				if cd_v > 0.1:
					pve_campaign.notify_player_skill_cast()
					break
			var pv := pve_campaign.step(step_dt, bodies, player_body)
			all_hits.append_array(pv["hits"])
			for pvev in pv["events"]:
				_events.append(pvev)
			if bool(pv["ended"]):
				_finish_match(pv["winner"], pv["reason"])

	_process_hits(all_hits)
	if ModeCatalog.is_pve_mode(mode) and phase != PinballConstants.PHASE_RESULT:
		var boss := pve_campaign.get_boss(bodies)
		if boss != null and not boss.in_play:
			var rew: int = int(pve_campaign.chapter_cfg.get("reward_gold", 200))
			_finish_match("red", "成功斩落【%s】！通关奖励 +%d 金币！" % [pve_campaign.boss_name, rew])
		elif not player_body.in_play:
			_finish_match("blue", "挑战【%s】失利，强化科技/装备后再战！" % pve_campaign.boss_name)
	_check_match_end()


func _tick_respawns_and_relays(step_dt: float) -> void:
	if mode == ModeCatalog.MODE_BOMB_TAG or ModeCatalog.is_pve_mode(mode) or phase == PinballConstants.PHASE_RESULT:
		return
	if mode == ModeCatalog.MODE_KOF_DUEL:
		for bid in _kof_pending_relays.keys():
			var info: Dictionary = _kof_pending_relays[bid]
			info["remain"] = float(info["remain"]) - step_dt
			if float(info["remain"]) <= 0.0:
				_kof_pending_relays.erase(bid)
				var b := _find_body(int(bid))
				if b != null:
					var nh: String = info["hero_id"]
					b.set_hero(nh)
					b.respawn_now()
					b.ult_energy = KofDuelMode.CHALLENGER_START_ULT
					if b.is_player:
						player_hero_id = nh
						player_caster = HeroCatalog.create_caster(nh)
					elif bots.has(b.id):
						bots[b.id].caster = HeroCatalog.create_caster(nh)
					_events.append({"kind": "roster_rebuilt"})
					_events.append({"kind": "kof_relay", "banner": info["banner"], "hero_id": nh, "is_player": b.is_player})
		return

	for body in bodies:
		if not body.in_play:
			if mode == ModeCatalog.MODE_IRON_ROYALE and bool(iron_royale.rider_states.get(body.id, {}).get("eliminated", false)):
				continue
			body.respawn_remain = maxf(0.0, body.respawn_remain - step_dt)
			if body.respawn_remain <= 0.0:
				body.respawn_now()
				if mode == ModeCatalog.MODE_ARENA_BRAWL:
					body.ult_energy = maxf(body.ult_energy, ArenaBrawlMode.RESPAWN_MIN_ULT)
				_events.append({
					"kind": "respawn",
					"unit_id": body.id,
					"label": body.label,
					"team": body.team,
					"pos": body.pos,
				})


func _tick_four_teams_zone(step_dt: float, sr: Dictionary, hits: Array[Dictionary]) -> void:
	if sr.is_empty() or not bool(sr.get("active", false)):
		return
	for b in bodies:
		if not b.in_play or b.invincible_remain > 0.0:
			continue
		if (
			b.pos.x < float(sr["min_x"]) or b.pos.x > float(sr["max_x"])
			or b.pos.y < float(sr["min_y"]) or b.pos.y > float(sr["max_y"])
		):
			var loss := b.apply_hp_loss(22.0 * step_dt, 1.0)
			if float(loss["hp_lost"]) > 0.0 and b.hp <= PinballConstants.EPS:
				hits.append({
					"victim_id": b.id,
					"source_id": b.last_attacker_id,
					"damage": float(loss["hp_lost"]),
					"shield_absorbed": 0.0,
					"hit_kind": "skill",
					"tag": "烈焰灼烧",
					"no_ult_credit": true,
					"pos": b.pos,
				})


func _tick_player(dt: float, sample: Dictionary, is_charging: bool) -> Array[Dictionary]:
	CombatDamage.tick_ult_energy(player_body, dt)
	var pillars_on := pillars_enabled()
	var posts_on := posts_enabled()

	if not player_body.in_play:
		player_body.has_aim = false
		player_body.horse_drive_remain = 0.0
		return player_caster.tick(player_body, dt, bodies, pillars_on, posts_on, fields)

	var has_aim: bool = sample.get("has_aim", false)
	var aim_vec: Vector2 = sample.get("aim", player_body.facing)

	if phase == PinballConstants.PHASE_COUNTDOWN:
		player_body.has_aim = has_aim
		if has_aim and aim_vec.length_squared() > PinballConstants.EPS:
			player_body.aim = aim_vec.normalized()
		WarhorseGait.step_gait(player_body, dt, has_aim, aim_vec, true, false)
		return player_caster.tick(player_body, dt, bodies, pillars_on, posts_on, fields)

	if is_charging:
		WarhorseGait.apply_opening_charge(player_body, dt, opening_charge_remain)
		return player_caster.tick(player_body, dt, bodies, pillars_on, posts_on, fields)

	if phase == PinballConstants.PHASE_RESULT:
		WarhorseGait.step_gait(player_body, dt, false, Vector2.ZERO, false, false)
		return player_caster.tick(player_body, dt, bodies, pillars_on, posts_on, fields)

	player_caster.handle_input(player_body, sample, bodies, pillars_on, posts_on, fields)
	if has_aim and aim_vec.length_squared() > PinballConstants.EPS:
		player_body.aim = aim_vec.normalized()
		player_body.has_aim = true
	else:
		player_body.has_aim = false

	var hits := player_caster.tick(player_body, dt, bodies, pillars_on, posts_on, fields)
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


func _collect_caster_fx(caster: HeroCaster) -> void:
	for ev in caster.drain_fx_events():
		_events.append(ev)


func _find_body(unit_id: int) -> KnightBody:
	for b in bodies:
		if b.id == unit_id:
			return b
	return null


func _process_hits(hits: Array[Dictionary]) -> void:
	if not hits.is_empty():
		CombatDamage.credit_ult_combat(bodies, hits)
		for hit in hits:
			var victim := _find_body(int(hit.get("victim_id", -1)))
			var source := _find_body(int(hit.get("source_id", -1)))
			var dmg: float = float(hit.get("damage", 0.0))
			var absorbed: float = float(hit.get("shield_absorbed", 0.0))
			if source != null and dmg > 0.0:
				source.damage_dealt += dmg
				if source.royale_lifesteal > 0.0 and source.in_play:
					source.heal_hp(dmg * source.royale_lifesteal)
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

	if mode == ModeCatalog.MODE_BOMB_TAG:
		return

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

	var killer := _find_body(victim.last_attacker_id)
	var killer_team := killer.team if killer != null else ("blue" if victim.team == "red" else "red")
	if killer_team == "red":
		red_kills += 1
	elif killer_team == "blue":
		blue_kills += 1
	team_kills[killer_team] = int(team_kills.get(killer_team, 0)) + 1

	var shutdown := false
	if killer != null and killer.team != victim.team:
		killer.kills += 1
		killer.kill_streak += 1
		if mode == ModeCatalog.MODE_EIGHT_KILL and old_streak >= PinballConstants.BOUNTY_STREAK_MIN:
			shutdown = true
			killer.ult_energy = minf(PinballConstants.ULT_ENERGY_MAX, killer.ult_energy + PinballConstants.BOUNTY_SHUTDOWN_ULT)
			killer.bounty_speed_remain = PinballConstants.BOUNTY_SHUTDOWN_SPEED_SEC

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

	# Mode-specific KO hooks
	if mode == ModeCatalog.MODE_ARENA_BRAWL:
		victim.respawn_remain = ArenaBrawlMode.RESPAWN_SEC
		arena_brawl.on_knockout_drop(victim.pos, victim.id)
	elif mode == ModeCatalog.MODE_RING_TILT:
		victim.respawn_remain = RingTiltMode.REVIVE_DELAY_SEC
		for rev in ring_tilt.handle_knockout(victim, killer):
			_events.append(rev)
	elif mode == ModeCatalog.MODE_BOUNTY_8:
		victim.respawn_remain = Bounty8Mode.RESPAWN_SEC
		for bev in bounty_8.handle_knockout(victim, killer, bodies):
			_events.append(bev)
	elif mode == ModeCatalog.MODE_IRON_ROYALE:
		var ko_res := iron_royale.handle_knockout(victim, killer, bodies, play_elapsed)
		if bool(ko_res["eliminated"]):
			victim.respawn_remain = 0.0
			_events.append({
				"kind": "royale_elim",
				"victim_label": victim.label,
				"rank": int(ko_res["rank"]),
				"pos": victim.pos,
			})
		else:
			victim.respawn_remain = float(ko_res["delay"])
	elif mode == ModeCatalog.MODE_IRON_RALLY:
		victim.respawn_remain = IronRallyMode.REVIVE_DELAY_SEC
		iron_rally.handle_knockout(victim, killer)
	elif mode == ModeCatalog.MODE_ROYAL_PINBALL:
		victim.respawn_remain = RoyalPinballMode.REVIVE_DELAY_SEC
		for pbev in royal_pinball.handle_knockout(victim, killer):
			_events.append(pbev)
	elif mode == ModeCatalog.MODE_KOF_DUEL:
		var victor: KnightBody = null
		for b in bodies:
			if b.id != victim.id:
				victor = b
				break
		var kof := kof_duel.on_knockout(victim, victor)
		if bool(kof["match_over"]):
			_finish_match(kof["winner"], kof["reason"])
		else:
			victim.respawn_remain = KofDuelMode.RELAY_DELAY_SEC
			_kof_pending_relays[victim.id] = {
				"hero_id": kof["next_hero"],
				"remain": KofDuelMode.RELAY_DELAY_SEC,
				"banner": kof["banner"],
			}
	elif mode == ModeCatalog.MODE_CONTROL_POINT:
		victim.respawn_remain = PinballConstants.RESPAWN_SEC_CONTROL
	else:
		victim.respawn_remain = PinballConstants.RESPAWN_SEC_EIGHT_KILL

	_events.append({
		"kind": "knockout",
		"victim_id": victim.id,
		"victim_label": victim.label,
		"victim_team": victim.team,
		"killer_id": killer.id if killer != null else -1,
		"killer_label": killer.label if killer != null else ("%s队" % ModeCatalog.team_zh(killer_team)),
		"killer_team": killer_team,
		"assists": assist_labels,
		"shutdown": shutdown,
		"killer_streak": killer.kill_streak if killer != null else 0,
		"pos": victim.pos,
	})

	if mode == ModeCatalog.MODE_EIGHT_KILL and not _match_point_announced:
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


func _enter_overtime() -> void:
	phase = PinballConstants.PHASE_OVERTIME
	time_remain = PinballConstants.MATCH_OVERTIME_SEC
	_events.append({"kind": "overtime_start"})


func _finish_match(win_team: String, reason: String) -> void:
	if phase == PinballConstants.PHASE_RESULT:
		return
	phase = PinballConstants.PHASE_RESULT
	winner = win_team
	win_reason = reason
	_events.append({"kind": "match_end", "winner": winner, "reason": win_reason})


func _check_match_end() -> void:
	MatchWinRules.evaluate(self)
