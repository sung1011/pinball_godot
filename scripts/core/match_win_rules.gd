class_name MatchWinRules
extends RefCounted

## Pure deterministic win-condition, overtime, and tie-breaker evaluator for all 12 PvP modes & PvE.


static func team_hp_sum(bodies: Array[KnightBody], team_id: String) -> float:
	var total := 0.0
	for b in bodies:
		if b.team == team_id and b.in_play:
			total += b.hp
	return total


static func evaluate(session: MatchSession) -> void:
	if session.phase != PinballConstants.PHASE_PLAYING and session.phase != PinballConstants.PHASE_OVERTIME:
		return

	match session.mode:
		ModeCatalog.MODE_EIGHT_KILL:
			_check_kill_mode_end(session, PinballConstants.EIGHT_KILL_LIMIT)
		ModeCatalog.MODE_ARENA_BRAWL:
			_check_kill_mode_end(session, ArenaBrawlMode.KILL_LIMIT)
		ModeCatalog.MODE_ROYAL_POLO:
			if session.royal_polo.red_goals >= RoyalPoloMode.GOAL_LIMIT:
				session._finish_match("red", "率先攻入 3 球，皇家马球夺魁！")
				return
			if session.royal_polo.blue_goals >= RoyalPoloMode.GOAL_LIMIT:
				session._finish_match("blue", "蓝方率先攻入 3 球")
				return
			if session.time_remain <= 0.0:
				if session.royal_polo.red_goals != session.royal_polo.blue_goals:
					session._finish_match("red" if session.royal_polo.red_goals > session.royal_polo.blue_goals else "blue", "时间到，进球领先获胜")
				elif session.phase == PinballConstants.PHASE_PLAYING:
					session._enter_overtime()
				else:
					session._finish_match("draw", "加时赛双方进球平分")
		ModeCatalog.MODE_KOF_DUEL:
			if session.time_remain <= 0.0:
				if session.kof_duel.blue_defeated != session.kof_duel.red_defeated:
					session._finish_match("red" if session.kof_duel.blue_defeated > session.kof_duel.red_defeated else "blue", "时间到，淘汰更多敌骑获胜")
				else:
					var r_hp := team_hp_sum(session.bodies, "red")
					var b_hp := team_hp_sum(session.bodies, "blue")
					session._finish_match("red" if r_hp >= b_hp else "blue", "时间到，比较剩余生命值")
		ModeCatalog.MODE_FOUR_TEAMS:
			for t in ["red", "blue", "gold", "jade"]:
				if int(session.team_kills.get(t, 0)) >= 8:
					session._finish_match(t, "%s队率先达成 8 杀称霸四军！" % ModeCatalog.team_zh(t))
					return
			if session.time_remain <= 0.0:
				var best_t := "red"
				var best_k := -1
				for t in ["red", "blue", "gold", "jade"]:
					var k: int = int(session.team_kills.get(t, 0))
					if k > best_k:
						best_k = k
						best_t = t
				session._finish_match(best_t, "时间到，%s队击破数最高称霸四军！" % ModeCatalog.team_zh(best_t))
		ModeCatalog.MODE_RING_TILT:
			if session.time_remain <= 0.0:
				var leader := session.ring_tilt.get_leader(session.bodies)
				var win_t := leader.team if leader != null else "red"
				var pts := session.ring_tilt.score_of(leader.id) if leader != null else 0
				session._finish_match(win_t, "%s 以 %d 分勇夺挑金环冠军！" % [leader.label if leader != null else "红队", pts])
		ModeCatalog.MODE_BOUNTY_8:
			for b in session.bodies:
				if b.bounty_gold >= Bounty8Mode.GOLD_LIMIT:
					session._finish_match(b.team, "%s 率先攒满 %d 赏金称霸全场！" % [b.label, Bounty8Mode.GOLD_LIMIT])
					return
			if session.time_remain <= 0.0:
				var leader := session.bounty_8.get_leader(session.bodies)
				var win_t := leader.team if leader != null else "red"
				var g := leader.bounty_gold if leader != null else 0
				session._finish_match(win_t, "时间到，%s 以 %d 赏金加冕赏金王！" % [leader.label if leader != null else "红队", g])
		ModeCatalog.MODE_IRON_ROYALE:
			if session.time_remain <= 0.0:
				var best: KnightBody = null
				for b in session.bodies:
					if not bool(session.iron_royale.rider_states.get(b.id, {}).get("eliminated", false)):
						if best == null or b.kills > best.kills or (b.kills == best.kills and b.hp > best.hp):
							best = b
				var win_t := best.team if best != null else "red"
				session._finish_match(win_t, "时间到，%s 以战绩领先铁骑吃鸡！" % (best.label if best != null else "红队"))
		ModeCatalog.MODE_IRON_RALLY:
			if session.time_remain <= 0.0:
				var leader := session.iron_rally.get_leader(session.bodies)
				var win_t := leader.team if leader != null else "red"
				session._finish_match(win_t, "时间到，%s 领跑赛道夺冠！" % (leader.label if leader != null else "红队"))
		ModeCatalog.MODE_ROYAL_PINBALL:
			if session.time_remain <= 0.0:
				var leader := session.royal_pinball.get_leader(session.bodies)
				var win_t := leader.team if leader != null else "red"
				var pts := session.royal_pinball.score_of(leader.id) if leader != null else 0
				session._finish_match(win_t, "%s 以 %d 分登顶圣殿弹珠台！" % [leader.label if leader != null else "红队", pts])
		ModeCatalog.MODE_BOMB_TAG:
			if session.time_remain <= 0.0:
				var alive := session.bomb_tag.alive_count(session.bodies)
				if session.player_body.in_play:
					session._finish_match("red", "存活至倒计时结束（剩余 %d 骑）" % alive)
				else:
					session._finish_match("blue", "时间到，未能存活到最后")
		ModeCatalog.MODE_CONTROL_POINT:
			if session.red_score >= PinballConstants.MATCH_SCORE_LIMIT - 0.05:
				session._finish_match("red", "圣坛推抵终线，绝杀获胜！")
				return
			if session.blue_score >= PinballConstants.MATCH_SCORE_LIMIT - 0.05:
				session._finish_match("blue", "蓝方圣坛推抵终线")
				return
			if session.time_remain <= 0.0:
				if session.phase == PinballConstants.PHASE_PLAYING:
					if absf(session.red_score - session.blue_score) >= 0.5:
						session._finish_match("red" if session.red_score > session.blue_score else "blue", "时间到，圣坛推进领先获胜")
					else:
						session._enter_overtime()
				else:
					if absf(session.red_score - session.blue_score) >= 0.5:
						session._finish_match("red" if session.red_score > session.blue_score else "blue", "加时圣坛推进领先")
					elif session.red_kills != session.blue_kills:
						session._finish_match("red" if session.red_kills > session.blue_kills else "blue", "加时圣坛平分，比较总击破数")
					else:
						session._finish_match("draw", "加时赛平局")
		_:
			if ModeCatalog.is_pve_mode(session.mode) and session.time_remain <= 0.0:
				session._finish_match("blue", "挑战超时，未能击败【%s】" % session.pve_campaign.boss_name)


static func _check_kill_mode_end(session: MatchSession, limit: int) -> void:
	if session.phase == PinballConstants.PHASE_PLAYING:
		if session.red_kills >= limit:
			session._finish_match("red", "率先达成 %d 杀！" % limit)
			return
		if session.blue_kills >= limit:
			session._finish_match("blue", "敌方率先达成 %d 杀" % limit)
			return
		if session.time_remain <= 0.0:
			if session.red_kills != session.blue_kills:
				session._finish_match("red" if session.red_kills > session.blue_kills else "blue", "时间到，击杀领先获胜")
			else:
				session._enter_overtime()
	else:
		if session.red_kills != session.blue_kills:
			session._finish_match("red" if session.red_kills > session.blue_kills else "blue", "加时赛率先超前击杀！")
		elif session.time_remain <= 0.0:
			var r_hp := team_hp_sum(session.bodies, "red")
			var b_hp := team_hp_sum(session.bodies, "blue")
			if absf(r_hp - b_hp) < 1.0:
				session._finish_match("draw", "加时赛双方势均力敌")
			else:
				session._finish_match("red" if r_hp > b_hp else "blue", "加时结束，比较存活总血量")
