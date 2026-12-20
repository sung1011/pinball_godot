class_name ModeCatalog
extends RefCounted

## Central registry for all 12 playable 2.5D/3D game modes in Pinball Godot.

const MODE_EIGHT_KILL: String = "eight_kill"
const MODE_CONTROL_POINT: String = "control_point"
const MODE_ARENA_BRAWL: String = "arena_brawl"
const MODE_ROYAL_POLO: String = "royal_polo"
const MODE_KOF_DUEL: String = "kof_duel"
const MODE_FOUR_TEAMS: String = "four_teams"
const MODE_BOUNTY_8: String = "bounty_8"
const MODE_IRON_ROYALE: String = "iron_royale"
const MODE_BOMB_TAG: String = "bomb_tag"
const MODE_RING_TILT: String = "ring_tilt"
const MODE_IRON_RALLY: String = "iron_rally"
const MODE_ROYAL_PINBALL: String = "royal_pinball"

const MODE_IDS: Array[String] = [
	MODE_EIGHT_KILL,
	MODE_CONTROL_POINT,
	MODE_ARENA_BRAWL,
	MODE_ROYAL_POLO,
	MODE_KOF_DUEL,
	MODE_FOUR_TEAMS,
	MODE_BOUNTY_8,
	MODE_IRON_ROYALE,
	MODE_BOMB_TAG,
	MODE_RING_TILT,
	MODE_IRON_RALLY,
	MODE_ROYAL_PINBALL,
]

const TEAM_COLORS: Dictionary = {
	"red": Color(0.84, 0.18, 0.16),
	"blue": Color(0.18, 0.42, 0.88),
	"gold": Color(0.90, 0.68, 0.14),
	"jade": Color(0.16, 0.74, 0.46),
	"purple": Color(0.62, 0.28, 0.88),
	"orange": Color(0.94, 0.46, 0.14),
	"teal": Color(0.14, 0.72, 0.78),
	"rose": Color(0.90, 0.28, 0.56),
}

const TEAM_ZH: Dictionary = {
	"red": "红",
	"blue": "蓝",
	"gold": "金",
	"jade": "翠",
	"purple": "紫",
	"orange": "橙",
	"teal": "青",
	"rose": "玫",
}


static func team_color(team_id: String) -> Color:
	return TEAM_COLORS.get(team_id, TEAM_COLORS["red"])


static func team_zh(team_id: String) -> String:
	return TEAM_ZH.get(team_id, team_id)


static func is_pve_mode(mode_id: String) -> bool:
	return PveCampaignMode.is_pve_id(mode_id)


static func is_valid_mode(mode_id: String) -> bool:
	return MODE_IDS.has(mode_id) or PveCampaignMode.is_pve_id(mode_id)


static func is_follow_cam_recommended(mode_id: String) -> bool:
	return (
		mode_id == MODE_FOUR_TEAMS
		or mode_id == MODE_BOUNTY_8
		or mode_id == MODE_IRON_ROYALE
		or mode_id == MODE_IRON_RALLY
		or is_pve_mode(mode_id)
	)


static func get_mode_info(mode_id: String) -> Dictionary:
	if PveCampaignMode.is_pve_id(mode_id):
		var cfg := PveCampaignMode.get_chapter_config(mode_id)
		return {
			"id": mode_id,
			"name": cfg["name"],
			"category": "PvE 战役",
			"players": "1vBoss",
			"duration": float(cfg.get("duration", 150.0)),
			"short_rule": "击败【%s】" % cfg["boss_name"],
			"desc": cfg["desc"],
		}
	match mode_id:
		MODE_EIGHT_KILL:
			return {
				"id": MODE_EIGHT_KILL,
				"name": "八杀",
				"category": "经典竞技",
				"players": "2v2",
				"duration": 240.0,
				"short_rule": "先达 8 杀获胜",
				"desc": "经典 2v2 骑士团战：折返圆桩、定时圣杯神符与连杀金冠终结赏金，先达 8 杀获胜。",
			}
		MODE_CONTROL_POINT:
			return {
				"id": MODE_CONTROL_POINT,
				"name": "圣坛",
				"category": "经典竞技",
				"players": "2v2",
				"duration": 240.0,
				"short_rule": "拔河推坛至 100%",
				"desc": "2v2 占点拔河：占领移动圣坛推抵敌方终线，或高速撞击中央铜钟触发「撞钟寸进」！",
			}
		MODE_ARENA_BRAWL:
			return {
				"id": MODE_ARENA_BRAWL,
				"name": "破阵擂台",
				"category": "经典竞技",
				"players": "2v2",
				"duration": 105.0,
				"short_rule": "先达 6 杀 · 熔坑地形绝杀",
				"desc": "快节奏 2v2 乱斗：3 秒极速复活、四边烈焰熔坑推入即地形绝杀、拾取战意金球回血减冷快充必杀！",
			}
		MODE_ROYAL_POLO:
			return {
				"id": MODE_ROYAL_POLO,
				"name": "皇家马球",
				"category": "经典竞技",
				"players": "2v2",
				"duration": 180.0,
				"short_rule": "先入 3 球获胜",
				"desc": "2v2 3D 物理马球：用长枪枪尖轰出火焰重炮抽射，巧用技能与场地镜壁/斜板破门得分！",
			}
		MODE_KOF_DUEL:
			return {
				"id": MODE_KOF_DUEL,
				"name": "三骑车轮擂",
				"category": "经典竞技",
				"players": "1v1 × 3 骑",
				"duration": 120.0,
				"short_rule": "击破敌方全部 3 骑获胜",
				"desc": "1v1 车轮接力单挑：双方各派先锋/中坚/主将 3 位不同英雄轮番上阵，胜者回血充能守擂！",
			}
		MODE_FOUR_TEAMS:
			return {
				"id": MODE_FOUR_TEAMS,
				"name": "四军争霸",
				"category": "大混战",
				"players": "2v2v2v2 (8骑)",
				"duration": 150.0,
				"short_rule": "四阵营混战 · 先达 8 杀胜",
				"desc": "红/蓝/金/翠四军共 8 骑同台混战，中后期触发烈焰缩圈逼近中央决胜！",
			}
		MODE_BOUNTY_8:
			return {
				"id": MODE_BOUNTY_8,
				"name": "八骑赏金",
				"category": "大混战",
				"players": "8 骑独狼",
				"duration": 150.0,
				"short_rule": "猎杀金冠 · 先达 1200 金胜",
				"desc": "8 名独狼骑士同场猎金：击破目标夺取悬赏金并升星金冠，猎杀高星霸主一波逆转！",
			}
		MODE_IRON_ROYALE:
			return {
				"id": MODE_IRON_ROYALE,
				"name": "铁骑吃鸡",
				"category": "大混战",
				"players": "8 骑吃鸡",
				"duration": 150.0,
				"short_rule": "破箱构筑 · 活到最后吃鸡",
				"desc": "8 骑烈焰毒圈大逃杀：撞碎木箱/铁箱与空投补给拾取强力词条构筑，前 35 秒享 1 次紧急返场！",
			}
		MODE_BOMB_TAG:
			return {
				"id": MODE_BOMB_TAG,
				"name": "炙弹传劫",
				"category": "趣味娱乐",
				"players": "8 骑生存",
				"duration": 120.0,
				"short_rule": "甩锅传弹 · 活到最后获胜",
				"desc": "8 骑同屏热山芋淘汰赛：持弹提速追击撞人甩锅，引信归零原地爆炸淘汰，安全焰环步步紧逼！",
			}
		MODE_RING_TILT:
			return {
				"id": MODE_RING_TILT,
				"name": "疾驰挑金环",
				"category": "趣味娱乐",
				"players": "4 骑竞速",
				"duration": 90.0,
				"short_rule": "90 秒穿环连击夺高分",
				"desc": "4 骑积分竞速：高速挑穿悬浮金环/御环/疾风环触发正中红心与 ×2.5 连击倍率，可互坑抢分！",
			}
		MODE_IRON_RALLY:
			return {
				"id": MODE_IRON_RALLY,
				"name": "铁蹄狂飙",
				"category": "趣味娱乐",
				"players": "8 骑赛道",
				"duration": 150.0,
				"short_rule": "顺时针 3 圈竞速先冲线胜",
				"desc": "8 骑中世纪荒原赛道狂飙：6 道检查点、青岚加速带、尾流吸扯与熔岩险径，率先冲过 3 圈终点夺冠！",
			}
		MODE_ROYAL_PINBALL:
			return {
				"id": MODE_ROYAL_PINBALL,
				"name": "圣殿弹珠台",
				"category": "趣味娱乐",
				"players": "4 骑街机",
				"duration": 90.0,
				"short_rule": "撞钟清靶引爆 Fever 夺高分",
				"desc": "4 骑 3D 弹珠台街机刷分：撞击金钟弹射、清扫 3 组圣徽翻牌加时、冲坡开启 10 秒 Fever 狂热抢圣箱！",
			}
		_:
			return get_mode_info(MODE_EIGHT_KILL)
