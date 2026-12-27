class_name MetaProgression
extends RefCounted

## Full out-of-battle progression & persistence manager (user://save.json):
## - Glory Road Trophy Rank System (7 tiers from Bronze to Glory King)
## - Daily Bounties (3 auto-tracked missions with gold claims)
## - Hero Dual-Branch Tech Tree (all 10 heroes x 2 branches x 3 tiers)
## - Royal Mount Stable (6 collectible medieval steeds, 1★..3★ synthesis, 3D horse coat dye)
## - Blacksmith Gear Forge (3 equipment slots x 5 quality tiers)
## - PvE Campaign chapter completion tracking & post-match reward distribution

const DEFAULT_SAVE_PATH: String = "user://save.json"

const RANK_TIERS: Array[Dictionary] = [
	{"name": "青铜骑士", "min": 0, "color": Color(0.76, 0.50, 0.28)},
	{"name": "白银卫士", "min": 200, "color": Color(0.78, 0.84, 0.90)},
	{"name": "黄金枪骑", "min": 500, "color": Color(0.95, 0.78, 0.22)},
	{"name": "铂金统领", "min": 900, "color": Color(0.30, 0.88, 0.92)},
	{"name": "钻石战神", "min": 1400, "color": Color(0.45, 0.62, 1.0)},
	{"name": "传奇宗师", "min": 2000, "color": Color(0.86, 0.42, 1.0)},
	{"name": "荣耀王者", "min": 2800, "color": Color(1.0, 0.36, 0.20)},
]

const TECH_COSTS: Array[int] = [120, 240, 420]

const MOUNT_CATALOG: Array[Dictionary] = [
	{"id": "brown_steed", "name": "英雄原生坐骑", "cost": 0, "hp": 0.0, "speed": 0.0, "dmg": 0.0, "coat": Color(0.0, 0.0, 0.0, 0.0), "desc": "保留各英雄专属传说坐骑原色外观"},
	{"id": "wind_dapple", "name": "轻风雪骢", "cost": 220, "hp": 10.0, "speed": 0.55, "dmg": 0.0, "coat": Color(0.86, 0.88, 0.92), "desc": "极速 +0.55，雪白毛色染色"},
	{"id": "iron_destrier", "name": "铁甲挽马", "cost": 280, "hp": 45.0, "speed": 0.10, "dmg": 0.03, "coat": Color(0.34, 0.36, 0.42), "desc": "生命 +45，玄铁毛色染色"},
	{"id": "crimson_hare", "name": "烈焰赤兔", "cost": 450, "hp": 25.0, "speed": 0.75, "dmg": 0.06, "coat": Color(0.72, 0.16, 0.12), "desc": "极速 +0.75 · 伤害 +6% · 赤焰毛色"},
	{"id": "holy_unicorn", "name": "圣光独角兽", "cost": 620, "hp": 55.0, "speed": 0.60, "dmg": 0.08, "coat": Color(0.98, 0.96, 0.84), "desc": "生命 +55 · 极速 +0.60 · 伤害 +8%"},
	{"id": "shadow_charger", "name": "暗影魔驹", "cost": 780, "hp": 40.0, "speed": 0.75, "dmg": 0.12, "coat": Color(0.18, 0.14, 0.26), "desc": "伤害 +12% · 极速 +0.75 · 暗影毛色"},
]

const GEAR_SLOTS: Array[Dictionary] = [
	{"id": "lance", "name": "骑士长枪", "stat_label": "伤害", "per_tier": 0.045},
	{"id": "armor", "name": "板甲胸铠", "stat_label": "生命", "per_tier": 22.0},
	{"id": "horseshoe", "name": "精钢马蹄", "stat_label": "极速", "per_tier": 0.22},
]

const GEAR_QUALITY_NAMES: Array[String] = ["普通", "精良", "史诗", "传说", "神话"]
const GEAR_COSTS: Array[int] = [140, 280, 480, 750]

var gold: int = 360
var trophies: int = 120
var total_matches: int = 0
var total_wins: int = 0
var total_kills: int = 0

var pve_cleared: Dictionary = {} # chapter_id -> true
var pve_grades: Dictionary = {} # chapter_id -> "S" | "A" | "B"
var hero_tech: Dictionary = {} # hero_id -> {"offense": int, "vanguard": int}
var mount_stars: Dictionary = {"brown_steed": 1} # mount_id -> 1..3
var equipped_mount: String = "brown_steed"
var gear_tiers: Dictionary = {"lance": 0, "armor": 0, "horseshoe": 0} # slot -> 0..4
var bounties: Array[Dictionary] = []
var settings: Dictionary = {}

var _save_path: String = DEFAULT_SAVE_PATH
var _autosave_enabled: bool = true


static func default_settings() -> Dictionary:
	return {
		"quality_level": -1, # -1: auto (medium on Web, high on Desktop), 0..2: explicit
		"camera_mode": 0, # 0: 2.5D全景, 1: 2.5D跟随, 2: 俯视
		"muted": false,
		"bgm_enabled": true,
		"sfx_volume": 0.85,
		"bgm_volume": 0.55,
		"screen_shake": true,
		"hitstop": true,
		"quick_cast": false,
		"last_hero_id": "hook",
		"last_mode_id": ModeCatalog.MODE_EIGHT_KILL,
	}


func _init(save_path: String = DEFAULT_SAVE_PATH, autosave: bool = true) -> void:
	_save_path = save_path
	_autosave_enabled = autosave
	_init_defaults()


func _init_defaults() -> void:
	gold = 360
	trophies = 120
	total_matches = 0
	total_wins = 0
	total_kills = 0
	pve_cleared = {}
	pve_grades = {}
	hero_tech = {}
	for hid in HeroCatalog.HERO_IDS:
		hero_tech[hid] = {"offense": 0, "vanguard": 0}
	mount_stars = {"brown_steed": 1}
	equipped_mount = "brown_steed"
	gear_tiers = {"lance": 0, "armor": 0, "horseshoe": 0}
	bounties = [
		{"id": "play_3", "title": "身经百战：完成 3 场对局", "goal": 3, "progress": 0, "reward": 180, "claimed": false},
		{"id": "win_2", "title": "常胜将军：赢下 2 场胜利", "goal": 2, "progress": 0, "reward": 260, "claimed": false},
		{"id": "kills_10", "title": "破阵先锋：累计击破 10 骑", "goal": 10, "progress": 0, "reward": 220, "claimed": false},
	]
	settings = default_settings()


func get_setting(key: String, fallback: Variant = null) -> Variant:
	if settings.has(key):
		return settings[key]
	var defs := default_settings()
	if defs.has(key):
		return defs[key]
	return fallback


func set_setting(key: String, value: Variant, save_now: bool = true) -> void:
	settings[key] = value
	if save_now:
		_maybe_save()


func reset_settings() -> void:
	var keep_hero := str(get_setting("last_hero_id", "hook"))
	var keep_mode := str(get_setting("last_mode_id", ModeCatalog.MODE_EIGHT_KILL))
	settings = default_settings()
	settings["last_hero_id"] = keep_hero
	settings["last_mode_id"] = keep_mode
	_maybe_save()


func get_rank_info() -> Dictionary:
	var cur: Dictionary = RANK_TIERS[0]
	for t in RANK_TIERS:
		if trophies >= int(t["min"]):
			cur = t
	return cur


func get_mount_def(mount_id: String) -> Dictionary:
	for m in MOUNT_CATALOG:
		if m["id"] == mount_id:
			return m
	return MOUNT_CATALOG[0]


func get_tech_level(hero_id: String, branch: String) -> int:
	if not hero_tech.has(hero_id):
		hero_tech[hero_id] = {"offense": 0, "vanguard": 0}
	return int(hero_tech[hero_id].get(branch, 0))


func upgrade_hero_tech(hero_id: String, branch: String) -> Dictionary:
	if not HeroCatalog.HERO_IDS.has(hero_id):
		return {"ok": false, "msg": "无效英雄"}
	var lv := get_tech_level(hero_id, branch)
	if lv >= 3:
		return {"ok": false, "msg": "该科技已达满级 (Lv.3)"}
	var cost: int = TECH_COSTS[lv]
	if gold < cost:
		return {"ok": false, "msg": "金币不足（需要 %d 金）" % cost}
	gold -= cost
	hero_tech[hero_id][branch] = lv + 1
	_maybe_save()
	return {"ok": true, "level": lv + 1, "msg": "科技升级成功！当前 Lv.%d" % (lv + 1)}


func buy_or_upgrade_mount(mount_id: String) -> Dictionary:
	var mdef := get_mount_def(mount_id)
	var cur_stars := int(mount_stars.get(mount_id, 0))
	if cur_stars >= 3:
		equipped_mount = mount_id
		_maybe_save()
		return {"ok": true, "stars": 3, "msg": "已换乘满星【%s】" % mdef["name"]}
	var base_cost := maxi(160, int(mdef["cost"]))
	var cost := int(mdef["cost"]) if cur_stars == 0 else int(round(float(base_cost) * (1.2 if cur_stars == 1 else 1.7)))
	if gold < cost:
		return {"ok": false, "msg": "金币不足（需要 %d 金）" % cost}
	gold -= cost
	mount_stars[mount_id] = cur_stars + 1
	equipped_mount = mount_id
	_maybe_save()
	var action := "招募并上阵" if cur_stars == 0 else "合成升至 %d★" % (cur_stars + 1)
	return {"ok": true, "stars": cur_stars + 1, "msg": "【%s】%s！" % [mdef["name"], action]}


func equip_mount(mount_id: String) -> bool:
	if int(mount_stars.get(mount_id, 0)) <= 0:
		return false
	equipped_mount = mount_id
	_maybe_save()
	return true


func forge_gear(slot_id: String) -> Dictionary:
	if not gear_tiers.has(slot_id):
		return {"ok": false, "msg": "无效装备槽"}
	var tier := int(gear_tiers[slot_id])
	if tier >= GEAR_QUALITY_NAMES.size() - 1:
		return {"ok": false, "msg": "已锻造至神话满阶！"}
	var cost: int = GEAR_COSTS[tier]
	if gold < cost:
		return {"ok": false, "msg": "金币不足（需要 %d 金）" % cost}
	gold -= cost
	gear_tiers[slot_id] = tier + 1
	_maybe_save()
	return {"ok": true, "tier": tier + 1, "msg": "锻造成功！晋升为【%s】品质" % GEAR_QUALITY_NAMES[tier + 1]}


func claim_bounty(bounty_id: String) -> Dictionary:
	for b in bounties:
		if b["id"] == bounty_id:
			if bool(b["claimed"]):
				return {"ok": false, "msg": "该悬赏已领取"}
			if int(b["progress"]) < int(b["goal"]):
				return {"ok": false, "msg": "尚未达成悬赏目标"}
			b["claimed"] = true
			var rew := int(b["reward"])
			gold += rew
			_maybe_save()
			return {"ok": true, "reward": rew, "msg": "领取每日悬赏成功！+%d 金币" % rew}
	return {"ok": false, "msg": "未找到该悬赏"}


## Computes aggregate permanent bonuses for a given hero_id.
func compute_bonuses(hero_id: String) -> Dictionary:
	var off_lv := get_tech_level(hero_id, "offense")
	var van_lv := get_tech_level(hero_id, "vanguard")

	var mdef := get_mount_def(equipped_mount)
	var m_stars := maxi(1, int(mount_stars.get(equipped_mount, 1)))
	var star_mul := 1.0 + float(m_stars - 1) * 0.35

	var lance_t := int(gear_tiers.get("lance", 0))
	var armor_t := int(gear_tiers.get("armor", 0))
	var shoe_t := int(gear_tiers.get("horseshoe", 0))

	var bonus_hp := float(van_lv) * 28.0 + float(mdef["hp"]) * star_mul + float(armor_t) * 22.0
	var bonus_speed := minf(1.8, float(van_lv) * 0.30 + float(mdef["speed"]) * star_mul + float(shoe_t) * 0.22)
	var dmg_mul := 1.0 + float(off_lv) * 0.08 + float(mdef["dmg"]) * star_mul + float(lance_t) * 0.045
	var coat_col: Color = mdef["coat"]
	return {
		"bonus_hp": bonus_hp,
		"bonus_speed": bonus_speed,
		"dmg_mul": dmg_mul,
		"coat_color": coat_col,
		"mount_name": mdef["name"],
		"mount_stars": m_stars,
	}


func apply_to_player_body(body: KnightBody) -> void:
	if body == null:
		return
	var bon := compute_bonuses(body.hero_id)
	var add_hp: float = float(bon["bonus_hp"])
	body.max_hp += add_hp
	body.hp = body.max_hp
	body.royale_speed_bonus += float(bon["bonus_speed"])
	body.royale_dmg_mul *= float(bon["dmg_mul"])
	body.mount_coat_color = bon["coat_color"]


static func _grade_rank(g: String) -> int:
	match g:
		"S":
			return 3
		"A":
			return 2
		"B":
			return 1
		_:
			return 0


func record_match_result(mode_id: String, won: bool, kills_earned: int, pve_grade: String = "") -> Dictionary:
	total_matches += 1
	total_kills += maxi(0, kills_earned)
	if won:
		total_wins += 1

	var gold_gain := 0
	var trophy_delta := 0
	var first_clear := false

	if ModeCatalog.is_pve_mode(mode_id):
		var cfg := PveCampaignMode.get_chapter_config(mode_id)
		if won:
			var base_rew := int(cfg.get("reward_gold", 200))
			if not bool(pve_cleared.get(mode_id, false)):
				pve_cleared[mode_id] = true
				first_clear = true
				gold_gain = base_rew
			else:
				gold_gain = int(round(float(base_rew) * 0.45))
			if not pve_grade.is_empty():
				var prev := str(pve_grades.get(mode_id, ""))
				if _grade_rank(pve_grade) > _grade_rank(prev):
					pve_grades[mode_id] = pve_grade
		else:
			gold_gain = 40
	else:
		gold_gain = (140 if won else 65) + mini(80, kills_earned * 12)
		var is_casual := (
			mode_id == ModeCatalog.MODE_BOMB_TAG
			or mode_id == ModeCatalog.MODE_RING_TILT
			or mode_id == ModeCatalog.MODE_IRON_RALLY
			or mode_id == ModeCatalog.MODE_ROYAL_PINBALL
		)
		if not is_casual:
			trophy_delta = 35 if won else -15
			trophies = maxi(0, trophies + trophy_delta)

	gold += gold_gain
	for b in bounties:
		if bool(b["claimed"]):
			continue
		if b["id"] == "play_3":
			b["progress"] = mini(int(b["goal"]), int(b["progress"]) + 1)
		elif b["id"] == "win_2" and won:
			b["progress"] = mini(int(b["goal"]), int(b["progress"]) + 1)
		elif b["id"] == "kills_10":
			b["progress"] = mini(int(b["goal"]), int(b["progress"]) + maxi(0, kills_earned))

	_maybe_save()
	return {
		"gold_gain": gold_gain,
		"trophy_delta": trophy_delta,
		"first_clear": first_clear,
	}


func to_dict() -> Dictionary:
	return {
		"version": 3,
		"gold": gold,
		"trophies": trophies,
		"total_matches": total_matches,
		"total_wins": total_wins,
		"total_kills": total_kills,
		"pve_cleared": pve_cleared,
		"pve_grades": pve_grades,
		"hero_tech": hero_tech,
		"mount_stars": mount_stars,
		"equipped_mount": equipped_mount,
		"gear_tiers": gear_tiers,
		"bounties": bounties,
		"settings": settings,
	}


func from_dict(d: Dictionary) -> void:
	_init_defaults()
	if d.is_empty():
		return
	gold = int(d.get("gold", gold))
	trophies = int(d.get("trophies", trophies))
	total_matches = int(d.get("total_matches", 0))
	total_wins = int(d.get("total_wins", 0))
	total_kills = int(d.get("total_kills", 0))
	if d.get("pve_cleared") is Dictionary:
		pve_cleared = d["pve_cleared"].duplicate()
	if d.get("pve_grades") is Dictionary:
		pve_grades = d["pve_grades"].duplicate()
	if d.get("hero_tech") is Dictionary:
		var ht: Dictionary = d["hero_tech"]
		for hid in ht.keys():
			if ht[hid] is Dictionary:
				hero_tech[hid] = {
					"offense": int(ht[hid].get("offense", 0)),
					"vanguard": int(ht[hid].get("vanguard", 0)),
				}
	if d.get("mount_stars") is Dictionary:
		mount_stars = {}
		var ms: Dictionary = d["mount_stars"]
		for k in ms.keys():
			mount_stars[k] = int(ms[k])
		if not mount_stars.has("brown_steed"):
			mount_stars["brown_steed"] = 1
	equipped_mount = str(d.get("equipped_mount", "brown_steed"))
	if d.get("gear_tiers") is Dictionary:
		var gt: Dictionary = d["gear_tiers"]
		for slot in ["lance", "armor", "horseshoe"]:
			gear_tiers[slot] = clampi(int(gt.get(slot, 0)), 0, GEAR_QUALITY_NAMES.size() - 1)
	if d.get("bounties") is Array:
		var loaded_b: Array = d["bounties"]
		for lb in loaded_b:
			if lb is Dictionary:
				for b in bounties:
					if b["id"] == lb.get("id", ""):
						b["progress"] = int(lb.get("progress", 0))
						b["claimed"] = bool(lb.get("claimed", false))
	if d.get("settings") is Dictionary:
		var st: Dictionary = d["settings"]
		settings["quality_level"] = clampi(int(st.get("quality_level", -1)), -1, 2)
		settings["camera_mode"] = clampi(int(st.get("camera_mode", 0)), 0, 2)
		settings["muted"] = bool(st.get("muted", false))
		settings["bgm_enabled"] = bool(st.get("bgm_enabled", true))
		settings["sfx_volume"] = clampf(float(st.get("sfx_volume", 0.85)), 0.0, 1.0)
		settings["bgm_volume"] = clampf(float(st.get("bgm_volume", 0.55)), 0.0, 1.0)
		settings["screen_shake"] = bool(st.get("screen_shake", true))
		settings["hitstop"] = bool(st.get("hitstop", true))
		settings["quick_cast"] = bool(st.get("quick_cast", false))
		var lh := str(st.get("last_hero_id", "hook"))
		settings["last_hero_id"] = lh if HeroCatalog.HERO_IDS.has(lh) else "hook"
		var lm := str(st.get("last_mode_id", ModeCatalog.MODE_EIGHT_KILL))
		settings["last_mode_id"] = lm if (ModeCatalog.is_valid_mode(lm) and not ModeCatalog.is_pve_mode(lm)) else ModeCatalog.MODE_EIGHT_KILL


func save_to_disk(path: String = "") -> bool:
	var target := _save_path if path.is_empty() else path
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()
	return true


func load_from_disk(path: String = "") -> bool:
	var target := _save_path if path.is_empty() else path
	if not FileAccess.file_exists(target):
		return false
	var f := FileAccess.open(target, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		from_dict(parsed)
		return true
	return false


func _maybe_save() -> void:
	if _autosave_enabled:
		save_to_disk()
