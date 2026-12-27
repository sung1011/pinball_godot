class_name MatchRosterFactory
extends RefCounted

## Pure deterministic roster & bot factory for all 12 PvP/entertainment modes and 11 PvE chapters.


static func pick_distinct_heroes(count: int, exclude: String, seed_val: int, seed_offset: int = 0) -> Array[String]:
	var pool: Array[String] = []
	for hid in HeroCatalog.HERO_IDS:
		if hid != exclude:
			pool.append(hid)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + seed_offset + exclude.hash()
	var picks: Array[String] = []
	for _i in range(count):
		if pool.is_empty():
			picks.append(HeroCatalog.HERO_IDS[rng.randi_range(0, HeroCatalog.HERO_IDS.size() - 1)])
		else:
			var idx := rng.randi_range(0, pool.size() - 1)
			picks.append(pool[idx])
			pool.remove_at(idx)
	return picks


static func build_roster(session: MatchSession, seed_counter: int) -> void:
	session.bodies.clear()
	session.bots.clear()
	var w := PinballConstants.MAP_WIDTH
	var h := PinballConstants.MAP_HEIGHT
	var mode := session.mode
	var player_hero_id := session.player_hero_id

	if ModeCatalog.is_pve_mode(mode):
		var cfg := PveCampaignMode.get_chapter_config(mode)
		session.player_body = KnightBody.create(1, "red", 1, true, Vector2(6.8, h * 0.5), Vector2.RIGHT, player_hero_id)
		var boss_hero: String = cfg.get("boss_hero", "hook")
		var boss := KnightBody.create(2, "blue", 1, false, Vector2(w - 7.5, h * 0.5), Vector2.LEFT, boss_hero)
		boss.is_boss = true
		boss.boss_scale = float(cfg.get("boss_scale", 1.4))
		boss.radius = PinballConstants.BALL_RADIUS * 1.18
		boss.max_hp = float(cfg.get("boss_hp", 700.0))
		boss.hp = boss.max_hp
		boss.label = "👑%s" % cfg["boss_name"]
		session.bodies = [session.player_body, boss]
		session.player_caster = HeroCatalog.create_caster(player_hero_id)
		session.bots[2] = SimpleBot.new(boss, seed_counter + 71)
		var m_count: int = int(cfg.get("minion_count", 0))
		var m_hero: String = cfg.get("minion_hero", boss_hero)
		var m_offsets: Array[Vector2] = [Vector2(w - 11.5, 4.5), Vector2(w - 11.5, h - 4.5)]
		for mi in range(mini(m_count, m_offsets.size())):
			var m_body := KnightBody.create(3 + mi, "blue", 2 + mi, false, m_offsets[mi], Vector2.LEFT, m_hero)
			m_body.max_hp = 165.0
			m_body.hp = 165.0
			m_body.label = "护卫骑%d" % (mi + 1)
			session.bodies.append(m_body)
			session.bots[m_body.id] = SimpleBot.new(m_body, seed_counter + 83 + mi * 11)
	elif mode == ModeCatalog.MODE_KOF_DUEL:
		session.kof_duel.build_lineups(player_hero_id)
		var r_hero := session.kof_duel.current_hero("red")
		var b_hero := session.kof_duel.current_hero("blue")
		session.player_body = KnightBody.create(1, "red", 1, true, Vector2(PinballConstants.SPAWN_X_INSET, h * 0.5), Vector2.RIGHT, r_hero)
		var blue1 := KnightBody.create(2, "blue", 1, false, Vector2(w - PinballConstants.SPAWN_X_INSET, h * 0.5), Vector2.LEFT, b_hero)
		session.bodies = [session.player_body, blue1]
		session.player_caster = HeroCatalog.create_caster(r_hero)
		session.bots[2] = SimpleBot.new(blue1, seed_counter + 31)
	elif mode == ModeCatalog.MODE_BOMB_TAG or mode == ModeCatalog.MODE_BOUNTY_8 or mode == ModeCatalog.MODE_IRON_ROYALE:
		_spawn_from_list(session, BombTagMode.spawn_ring(), 7, seed_counter, 55, 20, 7, false)
	elif mode == ModeCatalog.MODE_IRON_RALLY:
		_spawn_from_list(session, IronRallyMode.get_spawns(), 7, seed_counter, 88, 25, 7, false)
	elif mode == ModeCatalog.MODE_RING_TILT or mode == ModeCatalog.MODE_ROYAL_PINBALL:
		var spawns := RingTiltMode.get_spawns() if mode == ModeCatalog.MODE_RING_TILT else RoyalPinballMode.get_spawns()
		_spawn_from_list(session, spawns, 3, seed_counter, 66, 30, 9, false)
	elif mode == ModeCatalog.MODE_FOUR_TEAMS:
		var ft_spawns: Array = [
			{"team": "red", "slot": 1, "pos": Vector2(4.2, 4.2), "facing": Vector2(1.0, 0.5).normalized()},
			{"team": "red", "slot": 2, "pos": Vector2(7.0, 2.8), "facing": Vector2(1.0, 0.6).normalized()},
			{"team": "blue", "slot": 1, "pos": Vector2(w - 4.2, 4.2), "facing": Vector2(-1.0, 0.5).normalized()},
			{"team": "blue", "slot": 2, "pos": Vector2(w - 7.0, 2.8), "facing": Vector2(-1.0, 0.6).normalized()},
			{"team": "gold", "slot": 1, "pos": Vector2(4.2, h - 4.2), "facing": Vector2(1.0, -0.5).normalized()},
			{"team": "gold", "slot": 2, "pos": Vector2(7.0, h - 2.8), "facing": Vector2(1.0, -0.6).normalized()},
			{"team": "jade", "slot": 1, "pos": Vector2(w - 4.2, h - 4.2), "facing": Vector2(-1.0, -0.5).normalized()},
			{"team": "jade", "slot": 2, "pos": Vector2(w - 7.0, h - 2.8), "facing": Vector2(-1.0, -0.6).normalized()},
		]
		_spawn_from_list(session, ft_spawns, 7, seed_counter, 77, 40, 11, true)
	else:
		# Classic 2v2: eight_kill, control_point, arena_brawl, royal_polo
		var red_spawns := PinballConstants.red_spawns()
		var blue_spawns := PinballConstants.blue_spawns()
		var bot_heroes := pick_distinct_heroes(3, player_hero_id, seed_counter, 0)
		session.player_body = KnightBody.create(1, "red", 1, true, red_spawns[0]["pos"], red_spawns[0]["facing"], player_hero_id)
		var red2 := KnightBody.create(2, "red", 2, false, red_spawns[1]["pos"], red_spawns[1]["facing"], bot_heroes[0])
		var blue1 := KnightBody.create(3, "blue", 1, false, blue_spawns[0]["pos"], blue_spawns[0]["facing"], bot_heroes[1])
		var blue2 := KnightBody.create(4, "blue", 2, false, blue_spawns[1]["pos"], blue_spawns[1]["facing"], bot_heroes[2])
		session.bodies = [session.player_body, red2, blue1, blue2]
		session.player_caster = HeroCatalog.create_caster(player_hero_id)
		session.bots[2] = SimpleBot.new(red2, seed_counter + 21)
		session.bots[3] = SimpleBot.new(blue1, seed_counter + 31)
		session.bots[4] = SimpleBot.new(blue2, seed_counter + 41)


static func _spawn_from_list(session: MatchSession, spawns: Array, bot_count: int, seed_counter: int, pick_off: int, bot_base: int, bot_step: int, use_slot: bool) -> void:
	var bot_heroes := pick_distinct_heroes(bot_count, session.player_hero_id, seed_counter, pick_off)
	for i in range(spawns.size()):
		var sp: Dictionary = spawns[i]
		var is_p := (i == 0)
		var hid := session.player_hero_id if is_p else bot_heroes[i - 1]
		var slot_num: int = int(sp["slot"]) if use_slot else 1
		var b := KnightBody.create(i + 1, sp["team"], slot_num, is_p, sp["pos"], sp["facing"], hid)
		session.bodies.append(b)
		if is_p:
			session.player_body = b
			session.player_caster = HeroCatalog.create_caster(hid)
		else:
			session.bots[b.id] = SimpleBot.new(b, seed_counter + bot_base + i * bot_step)
