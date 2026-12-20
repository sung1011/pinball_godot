class_name PveCampaignMode
extends RefCounted

## PvE Campaign Mode (新手引导 + 第 1–10 章 Boss 战):
## - Tutorial (pve_tutorial): 3-stage interactive training (Destroy wooden targets -> Cast skill -> Defeat Drill Instructor)
## - Chapters 1-10 (pve_ch1..pve_ch10): 10 themed Boss encounters mapped to all 10 heroes,
##   each with a scaled-up Boss knight, escort minions, Phase 2 Enrage (<50% HP),
##   destructible chapter pylons/targets, and telegraphed 3D AoE hazard strikes.

const PVE_IDS: Array[String] = [
	"pve_tutorial",
	"pve_ch1",
	"pve_ch2",
	"pve_ch3",
	"pve_ch4",
	"pve_ch5",
	"pve_ch6",
	"pve_ch7",
	"pve_ch8",
	"pve_ch9",
	"pve_ch10",
]

var chapter_id: String = "pve_ch1"
var chapter_cfg: Dictionary = {}
var boss_id: int = -1
var boss_phase: int = 1
var boss_name: String = ""
var objective_text: String = ""
var tutorial_step: int = 0 # 0: smash targets, 1: cast skill, 2: defeat instructor

var targets: Array[Dictionary] = [] # {id, label, pos, radius, hp, max_hp, hit_flash, kind}
var telegraphs: Array[Dictionary] = [] # {id, pos, radius, remain, total, damage, color}

var _attack_timer: float = 3.2
var _next_id: int = 1
var _target_hit_icds: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func is_pve_id(mode_id: String) -> bool:
	return PVE_IDS.has(mode_id)


static func get_chapter_config(cid: String) -> Dictionary:
	match cid:
		"pve_tutorial":
			return {
				"id": "pve_tutorial",
				"chapter_num": 0,
				"name": "新手引导 · 骑士校场",
				"boss_name": "校场总教官",
				"boss_hero": "hook",
				"rec_hero": "hook",
				"boss_hp": 340.0,
				"boss_scale": 1.25,
				"minion_count": 0,
				"hazard_cd": 5.5,
				"hazard_dmg": 18.0,
				"hazard_radius": 2.4,
				"reward_gold": 150,
				"duration": 180.0,
				"desc": "三步掌握冲锋撞击、技能瞄准与拼枪破势，击破陪练教官即可毕业！",
			}
		"pve_ch1":
			return {
				"id": "pve_ch1",
				"chapter_num": 1,
				"name": "第一章 · 铁血帅旗营",
				"boss_name": "铁血帅旗统领",
				"boss_hero": "hook",
				"rec_hero": "hook",
				"boss_hp": 680.0,
				"boss_scale": 1.38,
				"minion_count": 1,
				"minion_hero": "hook",
				"pylon_label": "战鼓帅旗",
				"hazard_cd": 4.4,
				"hazard_dmg": 26.0,
				"hazard_radius": 2.8,
				"reward_gold": 220,
				"duration": 150.0,
				"desc": "击毁帅旗削弱敌军士气，躲避爆炎火油轰击，正面击败铁血统领！",
			}
		"pve_ch2":
			return {
				"id": "pve_ch2",
				"chapter_num": 2,
				"name": "第二章 · 磁暴星盘阵",
				"boss_name": "逆磁星盘重骑",
				"boss_hero": "ring",
				"rec_hero": "ring",
				"boss_hp": 760.0,
				"boss_scale": 1.40,
				"minion_count": 1,
				"minion_hero": "ring",
				"pylon_label": "逆磁塔",
				"hazard_cd": 4.1,
				"hazard_dmg": 28.0,
				"hazard_radius": 3.0,
				"reward_gold": 260,
				"duration": 150.0,
				"desc": "摧毁逆磁塔断绝星盘充能，突破磁暴震荡击败重骑！",
			}
		"pve_ch3":
			return {
				"id": "pve_ch3",
				"chapter_num": 3,
				"name": "第三章 · 熔铁破城壕",
				"boss_name": "熔铁破城狼王",
				"boss_hero": "nail",
				"rec_hero": "nail",
				"boss_hp": 860.0,
				"boss_scale": 1.44,
				"minion_count": 1,
				"minion_hero": "nail",
				"pylon_label": "熔铁火炉",
				"hazard_cd": 3.9,
				"hazard_dmg": 30.0,
				"hazard_radius": 3.1,
				"reward_gold": 300,
				"duration": 150.0,
				"desc": "直面重装破城狼王与熔铁火壕轰击，善用蓄势反制！",
			}
		"pve_ch4":
			return {
				"id": "pve_ch4",
				"chapter_num": 4,
				"name": "第四章 · 暗蚀禁咒坛",
				"boss_name": "暗蚀禁咒大祭司",
				"boss_hero": "chain",
				"rec_hero": "chain",
				"boss_hp": 900.0,
				"boss_scale": 1.42,
				"minion_count": 1,
				"minion_hero": "chain",
				"pylon_label": "禁咒祭坛",
				"hazard_cd": 3.8,
				"hazard_dmg": 32.0,
				"hazard_radius": 3.2,
				"reward_gold": 340,
				"duration": 150.0,
				"desc": "拔除禁咒祭坛防其回血，冲散暗蚀死域斩杀大祭司！",
			}
		"pve_ch5":
			return {
				"id": "pve_ch5",
				"chapter_num": 5,
				"name": "第五章 · 雷烽连弩苑",
				"boss_name": "雷烽玄盾弩帅",
				"boss_hero": "arc",
				"rec_hero": "arc",
				"boss_hp": 960.0,
				"boss_scale": 1.42,
				"minion_count": 1,
				"minion_hero": "arc",
				"pylon_label": "暗哨雷烽台",
				"hazard_cd": 3.5,
				"hazard_dmg": 34.0,
				"hazard_radius": 2.9,
				"reward_gold": 380,
				"duration": 150.0,
				"desc": "高频雷烽落雷覆盖全场，趁闪现间隙一击破防！",
			}
		"pve_ch6":
			return {
				"id": "pve_ch6",
				"chapter_num": 6,
				"name": "第六章 · 巨角猎兽场",
				"boss_name": "巨角兽王·饕鬃",
				"boss_hero": "well",
				"rec_hero": "well",
				"boss_hp": 1060.0,
				"boss_scale": 1.50,
				"minion_count": 1,
				"minion_hero": "well",
				"pylon_label": "缚兽铁夹",
				"hazard_cd": 3.6,
				"hazard_dmg": 36.0,
				"hazard_radius": 3.3,
				"reward_gold": 420,
				"duration": 160.0,
				"desc": "粉碎缚兽铁夹，迎战狂暴巨角兽王·饕鬃的野性冲锋！",
			}
		"pve_ch7":
			return {
				"id": "pve_ch7",
				"chapter_num": 7,
				"name": "第七章 · 圣辉魔晶殿",
				"boss_name": "圣辉魔晶裁决者",
				"boss_hero": "mirror",
				"rec_hero": "mirror",
				"boss_hp": 1140.0,
				"boss_scale": 1.46,
				"minion_count": 1,
				"minion_hero": "mirror",
				"pylon_label": "魔能棱晶塔",
				"hazard_cd": 3.4,
				"hazard_dmg": 36.0,
				"hazard_radius": 3.2,
				"reward_gold": 460,
				"duration": 160.0,
				"desc": "击碎魔能棱晶塔破除裁决者圣盾，以高速拼枪击溃镜阵！",
			}
		"pve_ch8":
			return {
				"id": "pve_ch8",
				"chapter_num": 8,
				"name": "第八章 · 玄铁拒马关",
				"boss_name": "玄铁投石巨将",
				"boss_hero": "quake",
				"rec_hero": "quake",
				"boss_hp": 1240.0,
				"boss_scale": 1.54,
				"minion_count": 1,
				"minion_hero": "quake",
				"pylon_label": "重型投石台",
				"hazard_cd": 3.3,
				"hazard_dmg": 40.0,
				"hazard_radius": 3.5,
				"reward_gold": 520,
				"duration": 165.0,
				"desc": "重型投石轰鸣不断，避开大范围陨石砸地正面撼翻巨将！",
			}
		"pve_ch9":
			return {
				"id": "pve_ch9",
				"chapter_num": 9,
				"name": "第九章 · 苍岚风暴峡",
				"boss_name": "苍岚风暴圣骑",
				"boss_hero": "gale",
				"rec_hero": "gale",
				"boss_hp": 1320.0,
				"boss_scale": 1.48,
				"minion_count": 2,
				"minion_hero": "gale",
				"pylon_label": "风暴风眼塔",
				"hazard_cd": 3.0,
				"hazard_dmg": 38.0,
				"hazard_radius": 3.3,
				"reward_gold": 580,
				"duration": 170.0,
				"desc": "风暴护塔双骑与狂风风眼齐发，极速截击苍岚圣骑！",
			}
		"pve_ch10":
			return {
				"id": "pve_ch10",
				"chapter_num": 10,
				"name": "第十章 · 星穹折光圣殿",
				"boss_name": "星穹至高裁决王",
				"boss_hero": "prism",
				"rec_hero": "prism",
				"boss_hp": 1480.0,
				"boss_scale": 1.58,
				"minion_count": 2,
				"minion_hero": "prism",
				"pylon_label": "星棱光塔",
				"hazard_cd": 2.7,
				"hazard_dmg": 42.0,
				"hazard_radius": 3.5,
				"reward_gold": 800,
				"duration": 180.0,
				"desc": "终极战役！直面星穹至高裁决王与星棱光塔群，问鼎骑士之巅！",
			}
		_:
			return get_chapter_config("pve_ch1")


func _init(seed_val: int = 909) -> void:
	_rng.seed = seed_val


func reset(cid: String, roster: Array[KnightBody]) -> void:
	chapter_id = cid if is_pve_id(cid) else "pve_ch1"
	chapter_cfg = get_chapter_config(chapter_id)
	boss_name = chapter_cfg["boss_name"]
	boss_phase = 1
	tutorial_step = 0
	targets.clear()
	telegraphs.clear()
	_target_hit_icds.clear()
	_attack_timer = 2.8
	_next_id = 1
	boss_id = -1

	for b in roster:
		if b.is_boss:
			boss_id = b.id
			break

	var w := PinballConstants.MAP_WIDTH
	var h := PinballConstants.MAP_HEIGHT
	if chapter_id == "pve_tutorial":
		objective_text = "步骤 1/3：鼠标引导战马加速撞毁 2 座训练木靶！"
		_spawn_target("训练木靶", Vector2(w * 0.42, h * 0.36), 45.0, "dummy")
		_spawn_target("训练木靶", Vector2(w * 0.42, h * 0.64), 45.0, "dummy")
	else:
		objective_text = "击破【%s】（摧毁场边%s可获得回血与充能）" % [boss_name, chapter_cfg.get("pylon_label", "机关")]
		var plabel: String = chapter_cfg.get("pylon_label", "能量塔")
		_spawn_target(plabel, Vector2(w * 0.50, 3.2), 95.0, "pylon")
		_spawn_target(plabel, Vector2(w * 0.50, h - 3.2), 95.0, "pylon")


func _spawn_target(lbl: String, pos: Vector2, hp: float, kind: String) -> void:
	targets.append({
		"id": _next_id,
		"label": lbl,
		"pos": pos,
		"radius": 0.95,
		"hp": hp,
		"max_hp": hp,
		"hit_flash": 0.0,
		"kind": kind,
	})
	_next_id += 1


func get_boss(roster: Array[KnightBody]) -> KnightBody:
	for b in roster:
		if b.id == boss_id:
			return b
	return null


func notify_player_skill_cast() -> void:
	if chapter_id == "pve_tutorial" and tutorial_step == 1:
		tutorial_step = 2
		objective_text = "步骤 3/3：干得好！现在击败【校场总教官】完成毕业试炼！"


func step(dt: float, roster: Array[KnightBody], player: KnightBody) -> Dictionary:
	var step_dt := maxf(0.0, dt)
	var events: Array[Dictionary] = []
	var hits: Array[Dictionary] = []

	for k in _target_hit_icds.keys():
		var rem: float = float(_target_hit_icds[k]) - step_dt
		if rem <= 0.0:
			_target_hit_icds.erase(k)
		else:
			_target_hit_icds[k] = rem

	var boss := get_boss(roster)

	# 1. Tutorial progression gating
	if chapter_id == "pve_tutorial":
		if tutorial_step == 0 and targets.is_empty():
			tutorial_step = 1
			objective_text = "步骤 2/3：按 1-4 选择技能，再按左键释放任意技能！"
			events.append({"kind": "pve_banner", "text": "训练木靶已全破！按 1-4 施放任意技能！", "pos": player.pos})

	# 2. Boss Phase 2 Enrage at <= 50% HP
	if boss != null and boss.in_play and boss_phase == 1 and boss.hp <= boss.max_hp * 0.5:
		boss_phase = 2
		boss.royale_speed_bonus += 1.15
		boss.royale_dmg_mul *= 1.18
		boss.grant_shield(90.0, 10.0)
		objective_text = "🔥【%s】进入二阶段狂暴！小心高频范围轰击！" % boss_name
		events.append({
			"kind": "boss_enrage",
			"boss_name": boss_name,
			"pos": boss.pos,
		})

	# 3. Destructible pylons / training targets
	var keep_targets: Array[Dictionary] = []
	for tgt in targets:
		tgt["hit_flash"] = maxf(0.0, float(tgt["hit_flash"]) - step_dt)
		var tpos: Vector2 = tgt["pos"]
		var trad: float = float(tgt["radius"])
		var broken := false
		if player != null and player.in_play:
			var tip := CombatDamage.spear_tip_pos(player)
			var hit_tip := tip.distance_to(tpos) <= trad + PinballConstants.SPEAR_TIP_RADIUS
			var hit_body := player.pos.distance_to(tpos) <= trad + player.radius + 0.12
			if hit_tip or hit_body:
				if hit_body:
					var d := player.pos - tpos
					var dist := d.length()
					var min_d := player.radius + trad
					if dist < min_d:
						var n := d / dist if dist > PinballConstants.EPS else Vector2.RIGHT
						player.pos = tpos + n * min_d
						var vn := player.vel.dot(n)
						if vn < 0.0:
							player.vel -= n * (1.5 * vn)
				var key := "t_%d" % int(tgt["id"])
				if not _target_hit_icds.has(key):
					_target_hit_icds[key] = 0.30
					var dmg := (30.0 + player.speed() * 4.0) * player.outgoing_damage_mul()
					tgt["hp"] = float(tgt["hp"]) - dmg
					tgt["hit_flash"] = 0.18
					if float(tgt["hp"]) <= 0.0:
						broken = true
						player.heal_hp(55.0)
						player.ult_energy = minf(PinballConstants.ULT_ENERGY_MAX, player.ult_energy + 30.0)
						if boss != null and boss.in_play and tgt["kind"] == "pylon":
							boss.apply_hp_loss(60.0)
						events.append({
							"kind": "pve_target_break",
							"label": tgt["label"],
							"pos": tpos,
						})
		if not broken:
			keep_targets.append(tgt)
	targets = keep_targets

	# 4. Boss Telegraphed AoE Hazard Strikes
	if boss != null and boss.in_play and player != null and player.in_play:
		var skip_hazards := (chapter_id == "pve_tutorial" and tutorial_step < 2)
		if not skip_hazards:
			_attack_timer -= step_dt
			if _attack_timer <= 0.0:
				var base_cd := float(chapter_cfg.get("hazard_cd", 4.0))
				_attack_timer = base_cd * (0.72 if boss_phase >= 2 else 1.0)
				var count := 2 if boss_phase >= 2 else 1
				var hrad := float(chapter_cfg.get("hazard_radius", 2.9))
				var hdmg := float(chapter_cfg.get("hazard_dmg", 28.0))
				for i in range(count):
					var offset := Vector2.ZERO if i == 0 else Vector2(_rng.randf_range(-4.5, 4.5), _rng.randf_range(-3.0, 3.0))
					var tp := player.pos + player.vel * 0.35 + offset
					tp.x = clampf(tp.x, 2.5, PinballConstants.MAP_WIDTH - 2.5)
					tp.y = clampf(tp.y, 2.5, PinballConstants.MAP_HEIGHT - 2.5)
					telegraphs.append({
						"id": _next_id,
						"pos": tp,
						"radius": hrad,
						"remain": 1.15,
						"total": 1.15,
						"damage": hdmg,
						"color": Color(1.0, 0.24, 0.14),
					})
					_next_id += 1

	var keep_tele: Array[Dictionary] = []
	for tel in telegraphs:
		tel["remain"] = float(tel["remain"]) - step_dt
		if float(tel["remain"]) <= 0.0:
			var tpos: Vector2 = tel["pos"]
			var trad: float = float(tel["radius"])
			events.append({"kind": "boss_strike", "pos": tpos, "radius": trad})
			if player != null and player.in_play and player.invincible_remain <= 0.0 and player.airborne_height <= 0.25:
				if player.pos.distance_to(tpos) <= trad + player.radius * 0.6:
					var loss := player.apply_hp_loss(float(tel["damage"]))
					var push := (player.pos - tpos).normalized() if player.pos.distance_to(tpos) > PinballConstants.EPS else Vector2.LEFT
					player.vel = push * 7.5
					if float(loss["hp_lost"]) > 0.0 or float(loss["shield_absorbed"]) > 0.0:
						hits.append({
							"victim_id": player.id,
							"source_id": boss_id,
							"damage": float(loss["hp_lost"]),
							"shield_absorbed": float(loss["shield_absorbed"]),
							"hit_kind": "skill",
							"tag": "首领重击!",
							"pos": player.pos,
						})
		else:
			keep_tele.append(tel)
	telegraphs = keep_tele

	# 5. Victory / Defeat checks
	if boss != null and not boss.in_play:
		var gold_rew: int = int(chapter_cfg.get("reward_gold", 200))
		return {
			"ended": true,
			"winner": "red",
			"reason": "成功斩落【%s】！通关奖励 +%d 金币！" % [boss_name, gold_rew],
			"hits": hits,
			"events": events,
		}
	if player != null and not player.in_play:
		return {
			"ended": true,
			"winner": "blue",
			"reason": "挑战【%s】失利，强化科技/装备后再战！" % boss_name,
			"hits": hits,
			"events": events,
		}

	return {"ended": false, "winner": "", "reason": "", "hits": hits, "events": events}
