class_name HeroCatalog
extends RefCounted

## Central registry for all 10 knights and 4 chassis archetypes ported from idea9_pinball.

const HERO_IDS: Array[String] = [
	"hook",
	"ring",
	"chain",
	"nail",
	"arc",
	"well",
	"mirror",
	"quake",
	"gale",
	"prism",
]

const ARCHETYPES: Dictionary = {
	"heavy": {
		"id": "heavy",
		"label": "重装战犀",
		"short_label": "重装",
		"tagline": "高血量重甲大质量，正面撞飞轻骑且天然抗击退",
		"max_hp": 355.0,
		"mass": 1.35,
		"radius": 1.08,
		"speed_cap": 7.4,
		"turn_scale": 0.85,
		"low_speed_turn_scale": 0.90,
		"uturn_brake_scale": 0.90,
		"spear_cd": 1.70,
		"spear_damage_cap": 27.0,
		"active_ram_cap": 38.0,
		"knockback_taken_mul": 0.75,
		"joust_power_bonus": 0.85,
		"spear_range_mul": 1.0,
		"skill_ult_gain_mul": 1.0,
		"bars": {"armor": 94, "speed": 56, "agility": 52},
	},
	"light": {
		"id": "light",
		"label": "疾速轻骑",
		"short_label": "轻骑",
		"tagline": "高极速快掉头与高频轻刺，绕背游击拉扯拉满",
		"max_hp": 260.0,
		"mass": 0.78,
		"radius": 0.94,
		"speed_cap": 8.7,
		"turn_scale": 1.35,
		"low_speed_turn_scale": 1.35,
		"uturn_brake_scale": 1.25,
		"spear_cd": 1.15,
		"spear_damage_cap": 18.0,
		"active_ram_cap": 29.0,
		"knockback_taken_mul": 1.12,
		"joust_power_bonus": -0.25,
		"spear_range_mul": 1.0,
		"skill_ult_gain_mul": 1.0,
		"bars": {"armor": 48, "speed": 95, "agility": 94},
	},
	"balanced": {
		"id": "balanced",
		"label": "均衡枪骑",
		"short_label": "均衡",
		"tagline": "经典骑士标杆身板与标准冲锋节奏，拼枪全能稳健",
		"max_hp": 300.0,
		"mass": 1.0,
		"radius": 1.0,
		"speed_cap": 8.0,
		"turn_scale": 1.0,
		"low_speed_turn_scale": 1.0,
		"uturn_brake_scale": 1.0,
		"spear_cd": 1.45,
		"spear_damage_cap": 22.0,
		"active_ram_cap": 34.0,
		"knockback_taken_mul": 1.0,
		"joust_power_bonus": 0.40,
		"spear_range_mul": 1.0,
		"skill_ult_gain_mul": 1.0,
		"bars": {"armor": 72, "speed": 76, "agility": 72},
	},
	"arcane": {
		"id": "arcane",
		"label": "异能控场",
		"short_label": "异能",
		"tagline": "急转极灵 + 技能回能 +25%，靠技能连招主导战场",
		"max_hp": 280.0,
		"mass": 0.90,
		"radius": 0.96,
		"speed_cap": 7.7,
		"turn_scale": 1.18,
		"low_speed_turn_scale": 1.32,
		"uturn_brake_scale": 1.20,
		"spear_cd": 1.55,
		"spear_damage_cap": 18.0,
		"active_ram_cap": 27.0,
		"knockback_taken_mul": 1.04,
		"joust_power_bonus": -0.10,
		"spear_range_mul": 0.90,
		"skill_ult_gain_mul": 1.25,
		"bars": {"armor": 58, "speed": 68, "agility": 92},
	},
}


static func get_hero_info(hero_id: String) -> Dictionary:
	var id := hero_id if HERO_IDS.has(hero_id) else "hook"
	match id:
		"hook":
			return {
				"id": "hook",
				"name": "钩刺",
				"title": "骑士钩刺",
				"archetype": "balanced",
				"accent": Color(0.95, 0.72, 0.22),
				"weapon": "lance",
				"avatar": "res://assets/textures/hero_avatars/avatar-hook.webp",
				"standee": "res://assets/textures/hero_standees/standee-hook.webp",
				"tagline": "长枪钩矛先手开团，生擒连刺与无畏冲锋贯阵",
				"skills": HookCaster.skill_meta(),
			}
		"ring":
			return {
				"id": "ring",
				"name": "磁环",
				"title": "骑士磁环",
				"archetype": "arcane",
				"accent": Color(0.24, 0.84, 1.0),
				"weapon": "ring_halo",
				"avatar": "res://assets/textures/hero_avatars/avatar-ring.webp",
				"standee": "res://assets/textures/hero_standees/standee-ring.webp",
				"tagline": "电磁斥波、电笼囚环与沉磁井聚敌引爆",
				"skills": [
					{"slot": 1, "key": "1", "name": "辉环", "short": "辉", "cd": 11.0, "icon": "res://assets/textures/skill_icons/skill-ring-1-glow.webp", "desc": "展开 3.4 格随身磁环 5s：开启 14 伤，持续 12 DPS 磁灼并减速敌骑"},
					{"slot": 2, "key": "2", "name": "斥波", "short": "斥", "cd": 9.0, "icon": "res://assets/textures/skill_icons/skill-ring-2-repulse.webp", "desc": "70° 扇形 4 格轰出磁波（24 伤 + 强力击退），0.45s 内撞墙追加 16 伤"},
					{"slot": 3, "key": "3", "name": "壁行", "short": "壁", "cd": 12.0, "icon": "res://assets/textures/skill_icons/skill-ring-3-wallrun.webp", "desc": "进入磁滑蓄能 4s（可提前再按/左键弹出）：贴壁超导以 14.2 极速弹射重撞"},
					{"slot": 4, "key": "4", "name": "囚环", "short": "囚", "cd": 12.0, "icon": "res://assets/textures/skill_icons/skill-ring-4-cage.webp", "desc": "前方 4 格布下 2.5 格物理电笼 3s（开阵 16 伤），敌触壁电震 14 伤"},
					{"slot": 5, "key": "5/空格", "name": "沉磁井", "short": "沉", "cd": 0.0, "icon": "res://assets/textures/skill_icons/skill-ring-5-ult.webp", "desc": "前方 6 格召出半径 4 格沉磁井强吸 3s 后引爆（30 + 14×人数 伤）"},
				],
			}
		"chain":
			return {
				"id": "chain",
				"name": "链生",
				"title": "骑士链生",
				"archetype": "arcane",
				"accent": Color(0.36, 0.94, 0.56),
				"weapon": "holy_chain",
				"avatar": "res://assets/textures/hero_avatars/avatar-chain.webp",
				"standee": "res://assets/textures/hero_standees/standee-chain.webp",
				"tagline": "圣链治疗、吸血粘附、拉友救场、沉默与裁决均血",
				"skills": [
					{"slot": 1, "key": "1", "name": "愈链", "short": "愈", "cd": 10.0, "icon": "res://assets/textures/skill_icons/skill-chain-1-heal.webp", "desc": "连接 6 格内友军持续治疗 4s（14 HPS）并加速，无友则连接敌骑灼烧吸取"},
					{"slot": 2, "key": "2", "name": "盾脉", "short": "盾", "cd": 12.0, "icon": "res://assets/textures/skill_icons/skill-chain-2-leech.webp", "desc": "粘附 5 格内敌骑吸血 3s（18 DPS + 45% 减伤），结束或再按爆裂 24 伤"},
					{"slot": 3, "key": "3", "name": "援勾", "short": "援", "cd": 8.0, "icon": "res://assets/textures/skill_icons/skill-chain-3-yank.webp", "desc": "8 格圣链：中友拉近并赋圣盾；中敌造成 26 伤并拉拽减速"},
					{"slot": 4, "key": "4", "name": "扰锋", "short": "扰", "cd": 12.0, "icon": "res://assets/textures/skill_icons/skill-chain-4-silence.webp", "desc": "半径 5 格破魔脉冲：28 伤、清空冲势、沉默 2.5s 并减速"},
					{"slot": 5, "key": "5/空格", "name": "均血", "short": "均", "cd": 0.0, "icon": "res://assets/textures/skill_icons/skill-chain-5-ult.webp", "desc": "半径 4 格圣庭均血：平衡血线、我方回 10%、对敌保底 42 点裁决直伤"},
				],
			}
		"nail":
			return {
				"id": "nail",
				"name": "钉壳",
				"title": "骑士钉壳",
				"archetype": "heavy",
				"accent": Color(0.82, 0.56, 0.30),
				"weapon": "spiked_shield",
				"avatar": "res://assets/textures/hero_avatars/avatar-nail.webp",
				"standee": "res://assets/textures/hero_standees/standee-nail.webp",
				"tagline": "重甲减伤、刺盾反击、霸体顶冲与铁壁撼地定锚",
				"skills": [
					{"slot": 1, "key": "1", "name": "甲垒", "short": "甲", "cd": 10.0, "icon": "res://assets/textures/skill_icons/skill-nail-1-armor.webp", "desc": "披挂玄甲 3.5s（60% 减伤），震退近身敌骑并立即回复 28 生命"},
					{"slot": 2, "key": "2", "name": "刺盾", "short": "刺", "cd": 9.0, "icon": "res://assets/textures/skill_icons/skill-nail-2-thorn.webp", "desc": "架起反击刺盾 3s：遭敌冲撞自动震退并反刺 36 伤开撞窗"},
					{"slot": 3, "key": "3", "name": "顶冲", "short": "顶", "cd": 8.0, "icon": "res://assets/textures/skill_icons/skill-nail-3-ram.webp", "desc": "霸体短冲 3 格（披甲 3.75 格）：重创 26 伤、顿停定身 0.55s 并开撞窗"},
					{"slot": 4, "key": "4", "name": "钉锚", "short": "钉", "cd": 13.0, "icon": "res://assets/textures/skill_icons/skill-nail-4-anchor.webp", "desc": "45° 扇形 5 格投掷铁锚：24 伤并定身 1.25s（空锚 CD 减至 6s）"},
					{"slot": 5, "key": "5/空格", "name": "铁壁撼地", "short": "撼", "cd": 0.0, "icon": "res://assets/textures/skill_icons/skill-nail-5-ult.webp", "desc": "重锤震荡 4.2 格：42 伤 + 定锚 1.1s + 自身获 3s 铁壁减伤"},
				],
			}
		"arc":
			return {
				"id": "arc",
				"name": "闪弧",
				"title": "骑士闪弧",
				"archetype": "light",
				"accent": Color(0.68, 0.44, 1.0),
				"weapon": "twin_blades",
				"avatar": "res://assets/textures/hero_avatars/avatar-arc.webp",
				"standee": "res://assets/textures/hero_standees/standee-arc.webp",
				"tagline": "雷霆瞬移绕背、淬毒掠刃、回印引爆与千雷穿影",
				"skills": [
					{"slot": 1, "key": "1", "name": "侧闪", "short": "闪", "cd": 7.0, "icon": "res://assets/textures/skill_icons/skill-arc-1-blink.webp", "desc": "40° 扇形 6 格锁敌瞬移绕背（14 背刺伤 + 开撞窗），无敌时短程疾闪"},
					{"slot": 2, "key": "2", "name": "掠刃", "short": "掠", "cd": 9.0, "icon": "res://assets/textures/skill_icons/skill-arc-2-blade.webp", "desc": "立即重置枪尖冷却并淬雷 8s：下次枪尖命中额外 +22 爆发伤并微突"},
					{"slot": 3, "key": "3", "name": "回印", "short": "印", "cd": 11.0, "icon": "res://assets/textures/skill_icons/skill-arc-3-mark.webp", "desc": "对 5 格内敌骑降雷 14 伤并挂 6s 回印，枪尖戳中引爆追加 +28 伤"},
					{"slot": 4, "key": "4", "name": "虚影", "short": "虚", "cd": 14.0, "icon": "res://assets/textures/skill_icons/skill-arc-4-phase.webp", "desc": "化作无碰撞雷影高速穿行 2.4s，穿身掠斩敌骑 18 伤并开撞窗"},
					{"slot": 5, "key": "5/空格", "name": "千雷穿影", "short": "雷", "cd": 0.0, "icon": "res://assets/textures/skill_icons/skill-arc-5-ult.webp", "desc": "6.5 格内发动 3 段瞬移雷穿斩击（每段 24 伤），末段引爆或补挂回印"},
				],
			}
		"well":
			return {
				"id": "well",
				"name": "井绳",
				"title": "骑士井绳",
				"archetype": "balanced",
				"accent": Color(0.88, 0.72, 0.34),
				"weapon": "rope_stake",
				"avatar": "res://assets/textures/hero_avatars/avatar-well.webp",
				"standee": "res://assets/textures/hero_standees/standee-well.webp",
				"tagline": "砸桩卡位、易位换人、双心索爆、绊马回索与天罗蛛网",
				"skills": [
					{"slot": 1, "key": "1", "name": "索爆", "short": "爆", "cd": 11.0, "icon": "res://assets/textures/skill_icons/skill-well-1-burst.webp", "desc": "在自身与己方索桩处连续引爆 4 次 3.1 格绳阵脉冲（每次 14 伤）"},
					{"slot": 2, "key": "2", "name": "易位", "short": "易", "cd": 12.0, "icon": "res://assets/textures/skill_icons/skill-well-2-swap.webp", "desc": "与 5.8 格内敌骑瞬间互换位置并造成 24 伤（无敌时可与索桩换位）"},
					{"slot": 3, "key": "3", "name": "索桩", "short": "桩", "cd": 12.0, "icon": "res://assets/textures/skill_icons/skill-well-3-stake.webp", "desc": "向 6 格内砸下物理木桩 7s（落桩 20 伤震退，敌撞桩受 12 伤反震）"},
					{"slot": 4, "key": "4", "name": "回索", "short": "回", "cd": 9.0, "icon": "res://assets/textures/skill_icons/skill-well-4-bind.webp", "desc": "有桩时绷紧绊马索对线上敌 22 伤并定身 2s；无桩时甩出 4.8 格套索"},
					{"slot": 5, "key": "5/空格", "name": "天罗蛛网", "short": "网", "cd": 0.0, "icon": "res://assets/textures/skill_icons/skill-well-5-ult.webp", "desc": "6 格内立主桩张开 5 道金麻蛛网 3.6s：触线 34 伤定身 0.9s + 终结爆震"},
				],
			}
		"mirror":
			return {
				"id": "mirror",
				"name": "镜卫",
				"title": "骑士镜卫",
				"archetype": "arcane",
				"accent": Color(0.68, 0.92, 1.0),
				"weapon": "mirror_shield",
				"avatar": "res://assets/textures/hero_avatars/avatar-mirror.webp",
				"standee": "res://assets/textures/hero_standees/standee-mirror.webp",
				"tagline": "折光减伤记账、圣镜壁格挡与倾泻账本的反照棱光",
				"skills": [
					{"slot": 1, "key": "1", "name": "折光", "short": "折", "cd": 9.0, "icon": "res://assets/textures/skill_icons/skill-mirror-1-refract.webp", "desc": "开启 2.2s 圣镜折光（承伤减半并全额记入账本，保底 +16 账本）"},
					{"slot": 2, "key": "2", "name": "反照", "short": "反", "cd": 8.0, "icon": "res://assets/textures/skill_icons/skill-mirror-2-reflect.webp", "desc": "消耗全部账本朝 50° 扇形 5.5 格轰出光束（基础 24 + 账本，上限 78 伤）"},
					{"slot": 3, "key": "3", "name": "裂镜", "short": "裂", "cd": 10.0, "icon": "res://assets/textures/skill_icons/skill-mirror-3-crack.webp", "desc": "自损 16 血注账 28 点并向周身 3.3 格溅射 34 伤（低血安全保护）"},
					{"slot": 4, "key": "4", "name": "镜壁", "short": "壁", "cd": 12.0, "icon": "res://assets/textures/skill_icons/skill-mirror-4-wall.webp", "desc": "身前立起 3.5 格圣镜壁 3.4s：敌撞壁 22 伤并 +14 账本，友过壁加速"},
					{"slot": 5, "key": "5/空格", "name": "圣镜棱光", "short": "棱", "cd": 0.0, "icon": "res://assets/textures/skill_icons/skill-mirror-5-ult.webp", "desc": "友军获 2.2s 折光，并按账本增幅（不耗账本）向 6.2 格全体敌骑齐射棱光"},
				],
			}
		"quake":
			return {
				"id": "quake",
				"name": "震锤",
				"title": "骑士震锤",
				"archetype": "heavy",
				"accent": Color(0.96, 0.44, 0.16),
				"weapon": "warhammer",
				"avatar": "res://assets/textures/hero_avatars/avatar-quake.webp",
				"standee": "res://assets/textures/hero_standees/standee-quake.webp",
				"tagline": "高速动量重锤横扫、裂地岩震、腾空跳劈与陨星贯阵",
				"skills": [
					{"slot": 1, "key": "1", "name": "摆锤", "short": "摆", "cd": 7.0, "icon": "res://assets/textures/skill_icons/skill-quake-1-swing.webp", "desc": "不减速横扫 120° 宽扇重锤（24~44 动量伤 + 强力击飞）"},
					{"slot": 2, "key": "2", "name": "裂地", "short": "裂", "cd": 10.0, "icon": "res://assets/textures/skill_icons/skill-quake-2-fissure.webp", "desc": "砸出 6.5 格岩裂震波（28 伤）并留 2.2s 减速裂隙"},
					{"slot": 3, "key": "3", "name": "踏岳", "short": "跃", "cd": 11.0, "icon": "res://assets/textures/skill_icons/skill-quake-3-leap.webp", "desc": "策犀腾空越障跳劈 4.5 格，落地 2.8 格 30 伤并震晕 0.6s"},
					{"slot": 4, "key": "4", "name": "怒铠", "short": "吼", "cd": 12.0, "icon": "res://assets/textures/skill_icons/skill-quake-4-roar.webp", "desc": "战吼震推周身（16 伤），获 40 点战意护盾并强化下次枪尖 +18 贯甲伤"},
					{"slot": 5, "key": "5/空格", "name": "陨星贯阵", "short": "陨", "cd": 0.0, "icon": "res://assets/textures/skill_icons/skill-quake-5-ult.webp", "desc": "化身重锤陨星狂飙 7.5 格顶推敌骑，终点 4 格 54 伤巨震（撞墙再+26伤晕1.1s）"},
				],
			}
		"gale":
			return {
				"id": "gale",
				"name": "风镰",
				"title": "骑士风镰",
				"archetype": "light",
				"accent": Color(0.28, 0.92, 0.78),
				"weapon": "wind_scythe",
				"avatar": "res://assets/textures/hero_avatars/avatar-gale.webp",
				"standee": "res://assets/textures/hero_standees/standee-gale.webp",
				"tagline": "回旋双斩风镰、顺风加速轨、燕返折跃与暴风骑阵",
				"skills": [
					{"slot": 1, "key": "1", "name": "旋镰", "short": "镰", "cd": 7.5, "icon": "res://assets/textures/skill_icons/skill-gale-1-boomerang.webp", "desc": "投出回旋巨镰去回双斩（去 22 / 回 28 伤），接刀返还 25% 冷却并提速"},
					{"slot": 2, "key": "2", "name": "风轨", "short": "轨", "cd": 10.0, "icon": "res://assets/textures/skill_icons/skill-gale-2-slipstream.webp", "desc": "铺开 7 格顺风滑轨 4s：我方顺风飙至 9.6 速转向翻倍，敌逆风割裂 18 伤"},
					{"slot": 3, "key": "3", "name": "燕返", "short": "燕", "cd": 9.0, "icon": "res://assets/textures/skill_icons/skill-gale-3-swallow.webp", "desc": "有飞行旋镰时瞬跃至镰位挥出 2.6 格 26 伤环斩；无镰时疾步滑闪射风刃"},
					{"slot": 4, "key": "4", "name": "龙卷", "short": "卷", "cd": 12.0, "icon": "res://assets/textures/skill_icons/skill-gale-4-cyclone.webp", "desc": "放出一道游走龙卷 2.8s（16 DPS + 牵引并偏转敌骑朝向）"},
					{"slot": 5, "key": "5/空格", "name": "暴风骑阵", "short": "暴", "cd": 0.0, "icon": "res://assets/textures/skill_icons/skill-gale-5-ult.webp", "desc": "3.2s 飓风眼高速巡航，三柄巨镰公转切割（18 伤/次），终结 36 伤风爆"},
				],
			}
		"prism":
			return {
				"id": "prism",
				"name": "折星",
				"title": "骑士折星",
				"archetype": "arcane",
				"accent": Color(0.84, 0.42, 0.98),
				"weapon": "prism_blade",
				"avatar": "res://assets/textures/hero_avatars/avatar-prism.webp",
				"standee": "res://assets/textures/hero_standees/standee-prism.webp",
				"tagline": "镜面折射星梭、锁舵撞墙、弹力斜板与星轨台球连弹",
				"skills": [
					{"slot": 1, "key": "1", "name": "飞梭", "short": "梭", "cd": 7.0, "icon": "res://assets/textures/skill_icons/skill-prism-1-shuttle.webp", "desc": "射出贯穿水晶星梭（22 伤），遇墙/柱/斜板按镜面反射最多折返 2 次"},
					{"slot": 2, "key": "2", "name": "锁舵", "short": "锁", "cd": 8.5, "icon": "res://assets/textures/skill_icons/skill-prism-2-lock.webp", "desc": "7 格锁舵镖造成 16 伤并锁死敌骑转向 1.5s，迫使其直冲边墙或陷阱"},
					{"slot": 3, "key": "3", "name": "斜板", "short": "板", "cd": 10.5, "icon": "res://assets/textures/skill_icons/skill-prism-3-board.webp", "desc": "架设 3.6 格物理弹力斜板 4.5s：触板按镜面法线 ×1.25 极速弹射"},
					{"slot": 4, "key": "4", "name": "弹壁", "short": "弹", "cd": 6.0, "icon": "res://assets/textures/skill_icons/skill-prism-4-wall.webp", "desc": "立刻凝结 2 层「星棱」（下击 +60% 伤）并获 30 点晶盾（撞墙也自动叠层）"},
					{"slot": 5, "key": "5/空格", "name": "星轨狂飙", "short": "星", "cd": 0.0, "icon": "res://assets/textures/skill_icons/skill-prism-5-ult.webp", "desc": "化身 10.8 速星轨彗星穿敌 3.5s（每段 32 伤），撞壁自动折射瞄准最近敌骑"},
				],
			}
		_:
			return get_hero_info("hook")


static func get_archetype(hero_id: String) -> Dictionary:
	var info := get_hero_info(hero_id)
	var arch_id: String = info.get("archetype", "balanced")
	return ARCHETYPES.get(arch_id, ARCHETYPES["balanced"])


static func apply_archetype(body: KnightBody, hero_id: String) -> void:
	var arch := get_archetype(hero_id)
	body.hero_id = hero_id if HERO_IDS.has(hero_id) else "hook"
	body.archetype_id = arch["id"]
	body.max_hp = float(arch["max_hp"])
	body.hp = body.max_hp
	body.mass = float(arch["mass"])
	body.radius = float(arch["radius"])
	body.speed_cap = float(arch["speed_cap"])
	body.turn_scale = float(arch["turn_scale"])
	body.low_speed_turn_scale = float(arch["low_speed_turn_scale"])
	body.uturn_brake_scale = float(arch["uturn_brake_scale"])
	body.spear_cd = float(arch["spear_cd"])
	body.spear_damage_cap = float(arch["spear_damage_cap"])
	body.active_ram_cap = float(arch["active_ram_cap"])
	body.knockback_taken_mul = float(arch["knockback_taken_mul"])
	body.joust_power_bonus = float(arch["joust_power_bonus"])
	body.spear_range_mul = float(arch["spear_range_mul"])
	body.skill_ult_gain_mul = float(arch["skill_ult_gain_mul"])


static func create_caster(hero_id: String) -> HeroCaster:
	match hero_id:
		"hook":
			return HookCaster.new()
		"ring":
			return RingCaster.new()
		"chain":
			return ChainCaster.new()
		"nail":
			return NailCaster.new()
		"arc":
			return ArcCaster.new()
		"well":
			return WellCaster.new()
		"mirror":
			return MirrorCaster.new()
		"quake":
			return QuakeCaster.new()
		"gale":
			return GaleCaster.new()
		"prism":
			return PrismCaster.new()
		_:
			return HookCaster.new()
