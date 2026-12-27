extends RefCounted

## Domain test suite: all 12 PvP/party game modes plus all 11 PvE campaign stages
## (Tutorial, Ch1-Ch10 stories, mechanics, Boss phases, S-grade, and win conditions).


static func run(t) -> void:
	_test_match_modes_simulation(t)
	_test_arena_brawl_mode(t)
	_test_royal_polo_mode(t)
	_test_kof_duel_mode(t)
	_test_four_teams_mode(t)
	_test_bomb_tag_mode(t)
	_test_ring_tilt_mode(t)
	_test_bounty_8_mode(t)
	_test_iron_royale_mode(t)
	_test_iron_rally_mode(t)
	_test_royal_pinball_mode(t)
	_test_pve_campaign(t)


static func _test_match_modes_simulation(t) -> void:
	var s1 := MatchSession.new(PinballConstants.MODE_EIGHT_KILL, 42, "ring")
	t.check(s1.phase == PinballConstants.PHASE_COUNTDOWN and s1.stalls_active(), "Match starts in countdown with stalls")
	t.check(s1.player_hero_id == "ring", "MatchSession respects initial hero selection")
	s1.skip_countdown()
	t.check(s1.phase == PinballConstants.PHASE_PLAYING and s1.opening_charge_remain > 0.5, "skip_countdown launches opening charge")
	for _i in range(240):
		s1.step(1.0 / 60.0, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s1.play_elapsed > 3.5, "Eight-Kill match advances smoothly with multi-hero bots")

	s1.restart(PinballConstants.MODE_EIGHT_KILL)
	s1.skip_countdown()
	s1.red_kills = 8
	s1.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s1.phase == PinballConstants.PHASE_RESULT and s1.winner == "red", "Eight-Kill ends on 8 kills with Red victory")

	var s2 := MatchSession.new(PinballConstants.MODE_CONTROL_POINT, 99, "gale")
	s2.skip_countdown()
	s2.opening_charge_remain = 0.0
	var start_altar_x := s2.altar_x
	s2.bodies[0].pos = Vector2(start_altar_x, PinballConstants.CONTROL_CENTER.y)
	s2.bodies[1].pos = Vector2(5.0, 5.0)
	s2.bodies[2].pos = Vector2(38.0, 5.0)
	s2.bodies[3].pos = Vector2(38.0, 15.0)
	for _i in range(90):
		s2.bodies[0].pos = Vector2(s2.altar_x, PinballConstants.CONTROL_CENTER.y)
		s2.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s2.altar_x > start_altar_x + 0.5 and s2.red_score > 3.0, "Control Point altar advances toward Blue side when Red holds ring")


static func _test_arena_brawl_mode(t) -> void:
	t.check(ModeCatalog.MODE_IDS.size() == 12, "ModeCatalog defines all 12 playable modes")
	var s := MatchSession.new(ModeCatalog.MODE_ARENA_BRAWL, 123, "hook")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	for b in s.bodies:
		b.invincible_remain = 0.0

	# 1. Mega orb pickup grants ult, heal, and CD refund
	s.player_body.hp = 200.0
	s.player_body.ult_energy = 10.0
	s.player_caster.cds[0] = 5.0
	s.arena_brawl.spawn_orb("mega", s.player_body.pos + Vector2(0.1, 0.0))
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.player_body.ult_energy >= 45.0 and s.player_body.hp > 220.0, "Arena Brawl mega orb heals & charges ult")
	t.check(s.player_caster.cds[0] <= 2.2, "Arena Brawl mega orb refunds skill CDs")

	# 2. Lava pit self-touch bounces safely (non-lethal), forced pit entry triggers Ring-Out KO
	var pit: Dictionary = ArenaBrawlMode.get_pits()[0]
	var pit_pos: Vector2 = pit["pos"]
	var self_b := s.player_body
	self_b.pos = pit_pos
	self_b.recent_damage_by.clear()
	self_b.stun_remain = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(self_b.in_play and self_b.pos.y > pit_pos.y + 1.0, "Arena Brawl self-touch pit bounces safely inward")

	var enemy := s.bodies[2]
	enemy.pos = pit_pos
	enemy.vel = Vector2.ZERO
	enemy.last_attacker_id = self_b.id
	enemy.recent_damage_by[self_b.id] = s.play_elapsed
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(not enemy.in_play and s.red_kills >= 1, "Arena Brawl pushed enemy into lava pit suffers instant Ring-Out KO")

	# 3. 6-kill victory
	s.red_kills = 6
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.phase == PinballConstants.PHASE_RESULT and s.winner == "red", "Arena Brawl ends at 6 kills")


static func _test_royal_polo_mode(t) -> void:
	var s := MatchSession.new(ModeCatalog.MODE_ROYAL_POLO, 202, "gale")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	t.check(s.polo_obstacles_enabled(), "Royal Polo enables goalpost & wing post physics")

	# Place ball at player's weapon tip and strike rightward
	var p := s.player_body
	p.pos = Vector2(20.0, PinballConstants.MAP_HEIGHT * 0.5)
	p.facing = Vector2.RIGHT
	p.aim = Vector2.RIGHT
	p.has_aim = true
	p.vel = Vector2(7.0, 0.0)
	s.royal_polo.pos = CombatDamage.spear_tip_pos(p)
	s.royal_polo.vel = Vector2.ZERO
	s.step(1.0 / 60.0, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.royal_polo.vel.x >= 9.5 and s.royal_polo.power_remain > 0.5, "Royal Polo lance power shot launches ball at high speed")

	# Goal line crossing awards goal to Red and schedules kickoff reset
	s.royal_polo.pos = Vector2(PinballConstants.MAP_WIDTH - 0.5, PinballConstants.MAP_HEIGHT * 0.5)
	s.royal_polo.vel = Vector2(12.0, 0.0)
	for _i in range(3):
		s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.royal_polo.red_goals == 1 and s.royal_polo.reset_remain > 0.5, "Royal Polo crossing east goal line scores for Red")

	# 3 goals wins match
	s.royal_polo.red_goals = 3
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.phase == PinballConstants.PHASE_RESULT and s.winner == "red", "Royal Polo ends on 3 goals")


static func _test_kof_duel_mode(t) -> void:
	var s := MatchSession.new(ModeCatalog.MODE_KOF_DUEL, 303, "hook")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	t.check(s.bodies.size() == 2, "KOF Duel spawns 1v1 (2 knights)")
	var red := s.bodies[0]
	var blue := s.bodies[1]
	var first_blue_hero := blue.hero_id
	red.hp = 180.0
	blue.last_attacker_id = red.id
	blue.hp = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.kof_duel.blue_defeated == 1 and red.hp >= 220.0, "KOF KO heals victor +48 HP and increments defeated count")

	# Advance past 1.15s relay delay so Blue's 2nd hero spawns
	for _i in range(85):
		s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(blue.in_play and blue.hero_id != first_blue_hero, "KOF relay spawns next distinct hero in Blue lineup")
	t.check(blue.ult_energy >= 24.0, "KOF challenger enters with >=25 starting ult energy")

	# Defeat 2nd and 3rd Blue knights to end match
	blue.hp = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	for _i in range(85):
		s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	blue.hp = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.phase == PinballConstants.PHASE_RESULT and s.winner == "red", "KOF Duel ends after defeating all 3 enemy knights")


static func _test_four_teams_mode(t) -> void:
	var s := MatchSession.new(ModeCatalog.MODE_FOUR_TEAMS, 404, "nail")
	s.skip_countdown()
	t.check(s.bodies.size() == 8, "Four Teams spawns 8 knights (2v2v2v2)")
	var teams_seen: Dictionary = {}
	for b in s.bodies:
		teams_seen[b.team] = true
	t.check(teams_seen.size() == 4 and teams_seen.has("gold") and teams_seen.has("jade"), "Four Teams populates red, blue, gold, jade")

	s.play_elapsed = 90.0
	var sr := s.get_safe_rect()
	t.check(bool(sr.get("active", false)) and float(sr["min_x"]) > 2.0, "Four Teams activates shrinking flame zone in late match")

	s.team_kills["gold"] = 8
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.phase == PinballConstants.PHASE_RESULT and s.winner == "gold", "Four Teams awards victory to non-red/blue team reaching 8 kills")


static func _test_bomb_tag_mode(t) -> void:
	var s := MatchSession.new(ModeCatalog.MODE_BOMB_TAG, 505, "arc")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	t.check(s.bodies.size() == 8, "Bomb Tag spawns 8 FFA knights")

	# Step past 1.6s grace to ignite bombs
	for _i in range(110):
		s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.bomb_tag.bombs.size() >= 1, "Bomb Tag ignites hot-potato bombs after grace period")

	# Proximity pass test: move holder next to a non-holder
	var bm0: Dictionary = s.bomb_tag.bombs[0]
	var holder_id: int = int(bm0["holder_id"])
	var holder: KnightBody = null
	var target: KnightBody = null
	for b in s.bodies:
		if b.id == holder_id:
			holder = b
		elif target == null and not b.bomb_carrier_active:
			target = b
	t.check(holder != null and target != null, "Bomb Tag finds bomb holder and non-holder")
	holder.pos = Vector2(20.0, 10.0)
	target.pos = Vector2(20.6, 10.0)
	s.bomb_tag.rider_states[target.id]["pass_immune"] = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(int(s.bomb_tag.bombs[0]["holder_id"]) == target.id and target.bomb_carrier_active, "Bomb Tag transfers bomb on proximity contact")

	# Detonate bomb -> eliminates carrier & activates shrinking safe zone
	s.bomb_tag.bombs[0]["fuse_remain"] = 0.01
	s.step(1.0 / 30.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.bomb_tag.eliminated_count >= 1 and not target.in_play, "Bomb Tag detonation eliminates carrier")
	t.check(bool(s.get_safe_rect().get("active", false)), "Bomb Tag activates shrinking flame zone after elimination")


static func _test_ring_tilt_mode(t) -> void:
	var s := MatchSession.new(ModeCatalog.MODE_RING_TILT, 606, "gale")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	t.check(s.bodies.size() == 4 and s.ring_tilt.rings.size() == RingTiltMode.TARGET_RINGS, "Ring Tilt spawns 4 knights and 5 levitating rings")

	# Gallop player directly through the first ring along its axis
	var ring: Dictionary = s.ring_tilt.rings[0]
	var rpos: Vector2 = ring["pos"]
	var rdir: Vector2 = ring["dir"]
	s.player_body.pos = rpos
	s.player_body.vel = rdir * 7.5
	s.player_body.facing = rdir
	s.step(1.0 / 60.0, {"has_aim": true, "aim": rdir, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.ring_tilt.score_of(s.player_body.id) >= 100 and s.ring_tilt.streak_of(s.player_body.id) == 1, "Ring Tilt awards points & combo streak on piercing ring")

	# KO point steal
	var vic := s.bodies[1]
	s.ring_tilt.scores[vic.id] = 200
	var pre_pts := s.ring_tilt.score_of(s.player_body.id)
	vic.last_attacker_id = s.player_body.id
	vic.hp = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.ring_tilt.score_of(s.player_body.id) == pre_pts + RingTiltMode.KILL_BONUS_SCORE, "Ring Tilt KO grants +150 steal points to killer")
	t.check(s.ring_tilt.score_of(vic.id) == 200 - RingTiltMode.VICTIM_LOSE_SCORE, "Ring Tilt KO deducts -80 points from victim")


static func _test_bounty_8_mode(t) -> void:
	var s := MatchSession.new(ModeCatalog.MODE_BOUNTY_8, 701, "hook")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	t.check(s.bodies.size() == 8 and s.player_body.bounty_stars == 2, "Bounty 8 spawns 8 knights with 2-star starting bounty")

	var vic := s.bodies[1]
	vic.bounty_stars = 4 # 400g Gold Crown target
	vic.last_attacker_id = s.player_body.id
	vic.hp = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.player_body.bounty_gold == 400 and s.player_body.bounty_stars == 3, "Bounty 8 KO steals victim bounty gold and escalates killer stars")
	t.check(vic.bounty_stars == 1 and s.bounty_8.leader_id == s.player_body.id, "Bounty 8 resets victim star to 1 and crowns leader")

	s.player_body.bounty_gold = Bounty8Mode.GOLD_LIMIT
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.phase == PinballConstants.PHASE_RESULT and s.winner == "red", "Bounty 8 ends upon reaching 1200 gold")


static func _test_iron_royale_mode(t) -> void:
	var s := MatchSession.new(ModeCatalog.MODE_IRON_ROYALE, 707, "quake")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	t.check(s.bodies.size() == 8 and s.iron_royale.crates.size() >= 6, "Iron Royale spawns 8 knights and supply crates")

	# Smash a wood crate by charging into it, then pick up the dropped loot orb
	var cr0: Dictionary = s.iron_royale.crates[0]
	var cpos: Vector2 = cr0["pos"]
	cr0["hp"] = 20.0
	s.player_body.pos = cpos - Vector2(0.8, 0.0)
	s.player_body.vel = Vector2(7.0, 0.0)
	s.step(1.0 / 60.0, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(not s.iron_royale.orbs.is_empty(), "Iron Royale smashing crate drops a loot orb")

	s.player_body.pos = s.iron_royale.orbs[0]["pos"]
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.iron_royale.perk_count_of(s.player_body.id) >= 1, "Iron Royale picking up loot orb grants a Royale Perk")

	# Late-game (after 35s) KO permanently eliminates rider & activates circular fire ring
	s.play_elapsed = 45.0
	var vic := s.bodies[2]
	vic.last_attacker_id = s.player_body.id
	vic.hp = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(bool(s.iron_royale.rider_states[vic.id]["eliminated"]) and s.iron_royale.fire_active, "Iron Royale eliminates late-game KO and shrinks circular Fire Ring")


static func _test_iron_rally_mode(t) -> void:
	var s := MatchSession.new(ModeCatalog.MODE_IRON_RALLY, 801, "gale")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	t.check(s.bodies.size() == 8 and s.rally_obstacles_enabled(), "Iron Rally spawns 8 racers with central stone island physics")

	# Driving onto Boost Pad triggers speed surge
	var pad0: Dictionary = IronRallyMode.get_boost_pads()[0]
	var pad_mid: Vector2 = (pad0["p0"] + pad0["p1"]) * 0.5
	s.player_body.pos = pad_mid
	s.step(1.0 / 60.0, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.player_body.rally_boost_remain > 0.5 and s.player_body.speed() >= 9.0, "Iron Rally boost pad grants high-speed surge")

	# Sequential checkpoint progression completes a full lap & finishes race on lap 3
	var cps := IronRallyMode.get_checkpoints()
	for _lap_i in range(IronRallyMode.TARGET_LAPS):
		for step_cp in [1, 2, 3, 4, 5, 0]:
			if s.phase == PinballConstants.PHASE_RESULT:
				break
			var cp: Dictionary = cps[step_cp]
			s.player_body.pos = cp["pos"]
			s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.phase == PinballConstants.PHASE_RESULT and s.winner == "red", "Iron Rally completes 3 clockwise laps and awards victory")


static func _test_royal_pinball_mode(t) -> void:
	var s := MatchSession.new(ModeCatalog.MODE_ROYAL_PINBALL, 808, "prism")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	t.check(s.bodies.size() == 4 and s.royal_pinball.bumpers.size() == 5 and s.royal_pinball.banks.size() == 3, "Royal Pinball spawns 4 knights, 5 bumpers, and 3 target banks")

	# Colliding with a Golden Bell Bumper bounces knight at high speed & scores points
	var bmp0: Dictionary = s.royal_pinball.bumpers[0]
	var bpos: Vector2 = bmp0["pos"]
	s.player_body.pos = bpos + Vector2(-1.4, 0.0)
	s.player_body.vel = Vector2(5.0, 0.0)
	s.step(1.0 / 60.0, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.royal_pinball.score_of(s.player_body.id) >= 150 and s.player_body.speed() >= 6.5, "Royal Pinball bumper launches knight and awards score")

	# Clearing all 3 targets in Bank 0 awards Bank Clear +4s time bonus!
	var t_before := s.time_remain
	var bank0: Dictionary = s.royal_pinball.banks[0]
	for tgt in bank0["targets"]:
		s.player_body.pos = tgt["pos"]
		s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.royal_pinball.total_time_bonus >= RoyalPinballMode.BANK_CLEAR_TIME_BONUS and s.time_remain > t_before + 3.0, "Royal Pinball Bank Clear awards +4s time bonus")

	# Triggering Fever unlocks central Golden Shrine Jackpot + Multiball Orbs
	s.royal_pinball.fever_remain = 8.0
	s.royal_pinball.shrine_cd = 0.0
	var score_pre := s.royal_pinball.score_of(s.player_body.id)
	s.player_body.pos = s.royal_pinball.shrine_pos
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(s.royal_pinball.score_of(s.player_body.id) >= score_pre + 800 and s.royal_pinball.multiball_orbs.size() >= 4, "Royal Pinball Fever Shrine awards Jackpot and spawns Multiball Orbs")


static func _test_pve_campaign(t) -> void:
	t.check(PveCampaignMode.PVE_IDS.size() == 11, "PveCampaignMode defines Tutorial + 10 Boss chapters (11 stages)")
	for cid in PveCampaignMode.PVE_IDS:
		var cfg := PveCampaignMode.get_chapter_config(cid)
		t.check(not str(cfg.get("boss_name", "")).is_empty() and float(cfg.get("boss_hp", 0.0)) >= 300.0, "PvE config valid for %s" % cid)
		var st := PveCampaignMode.get_chapter_story(cid)
		t.check(not str(st.get("intro_line", "")).is_empty() and not str(st.get("mechanic_id", "")).is_empty(), "PvE story & mechanic defined for %s" % cid)

	# 1. Tutorial interactive 3-step progression
	var tut := MatchSession.new("pve_tutorial", 901, "hook")
	tut.skip_countdown()
	tut.opening_charge_remain = 0.0
	t.check(tut.pve_campaign.targets.size() == 2 and tut.pve_campaign.tutorial_step == 0, "PvE Tutorial spawns 2 training dummies")
	while not tut.pve_campaign.targets.is_empty():
		var t0: Dictionary = tut.pve_campaign.targets[0]
		t0["hp"] = 10.0
		tut.player_body.pos = t0["pos"]
		tut.player_body.vel = Vector2(7.0, 0.0)
		tut.step(1.0 / 60.0, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	tut.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(tut.pve_campaign.tutorial_step == 1, "PvE Tutorial advances to Step 2 after smashing dummies")
	tut.pve_campaign.notify_player_skill_cast()
	t.check(tut.pve_campaign.tutorial_step == 2, "PvE Tutorial advances to Step 3 after skill cast")

	# 2. Chapter 10 Final Boss: scaled Boss + escort minions + Phase 2 Enrage + Boss AoE Telegraph + Victory
	var ch10 := MatchSession.new("pve_ch10", 910, "prism")
	ch10.skip_countdown()
	ch10.opening_charge_remain = 0.0
	var boss := ch10.pve_campaign.get_boss(ch10.bodies)
	t.check(boss != null and boss.is_boss and boss.max_hp >= 1400.0 and ch10.bodies.size() == 4, "PvE Ch10 spawns Final Boss (1480 HP) + 2 escorts + player")
	t.check(ch10.player_body.max_hp >= 350.0, "Player receives PvE +80 HP campaign bonus")

	boss.hp = boss.max_hp * 0.45
	ch10.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(ch10.pve_campaign.boss_phase == 2 and boss.shield_hp >= 80.0, "PvE Boss enters Phase 2 Enrage at <=50% HP with shield")

	for _i in range(180):
		if not ch10.pve_campaign.telegraphs.is_empty():
			break
		ch10.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(not ch10.pve_campaign.telegraphs.is_empty(), "PvE Boss spawns telegraphed 3D AoE hazard circles")

	boss.shield_hp = 0.0
	boss.hp = 0.0
	ch10.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(ch10.phase == PinballConstants.PHASE_RESULT and ch10.winner == "red", "Defeating PvE Boss awards victory")

	# 3. Chapter 1 Flag Rally + Dialogue + S-grade & Chapter 3 Heal Font
	var ch1 := MatchSession.new("pve_ch1", 911, "hook")
	ch1.skip_countdown()
	ch1.opening_charge_remain = 0.0
	t.check(ch1.pve_campaign.targets.size() == 3, "PvE Ch1 spawns 3 Battle Flags for flag_rally mechanic")
	ch1.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	var evs := ch1.drain_events()
	var saw_dlg := false
	for ev in evs:
		if ev.get("kind", "") == "pve_dialogue":
			saw_dlg = true
	t.check(saw_dlg, "PvE Ch1 emits opening Boss pve_dialogue event")
	t.check(PveCampaignMode.compute_grade(ch1.player_body, 30.0) == "S", "PvE S-grade awarded for fast high-HP clear")

	var ch3 := MatchSession.new("pve_ch3", 913, "chain")
	ch3.skip_countdown()
	var ch3_boss := ch3.pve_campaign.get_boss(ch3.bodies)
	ch3_boss.hp = ch3_boss.max_hp - 100.0
	var hp_pre := ch3_boss.hp
	for _i in range(30):
		ch3.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	t.check(ch3_boss.hp > hp_pre + 5.0, "PvE Ch3 heal_font regenerates Boss HP while fonts stand")
