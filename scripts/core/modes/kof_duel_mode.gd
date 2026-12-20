class_name KofDuelMode
extends RefCounted

## KOF 3-Knight Relay Duel (三骑车轮擂):
## - 1v1 duel where Red (Player) and Blue (Bot) each field a 3-hero lineup (先锋 / 中坚 / 主将)
## - Defeating an opponent heals the victor +48 HP and grants +20 Ult energy
## - The next challenger enters after 1.15s with 25 starting Ult energy
## - First side to defeat all 3 enemy knights wins (120s match)

const LINEUP_SIZE: int = 3
const SLOT_LABELS: Array[String] = ["先锋", "中坚", "主将"]
const PLAY_SEC: float = 120.0
const RELAY_DELAY_SEC: float = 1.15
const VICTOR_HEAL: float = 48.0
const VICTOR_ULT_BONUS: float = 20.0
const CHALLENGER_START_ULT: float = 25.0

var red_lineup: Array[String] = ["hook", "arc", "quake"]
var blue_lineup: Array[String] = ["ring", "nail", "gale"]
var red_index: int = 0
var blue_index: int = 0
var red_defeated: int = 0
var blue_defeated: int = 0
var round_num: int = 1

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(seed_val: int = 303) -> void:
	_rng.seed = seed_val


func build_lineups(player_hero: String) -> void:
	red_lineup.clear()
	blue_lineup.clear()
	red_lineup.append(player_hero)
	var pool: Array[String] = []
	for hid in HeroCatalog.HERO_IDS:
		if hid != player_hero:
			pool.append(hid)
	while red_lineup.size() < LINEUP_SIZE and not pool.is_empty():
		var idx := _rng.randi_range(0, pool.size() - 1)
		red_lineup.append(pool[idx])
		pool.remove_at(idx)

	var bpool: Array[String] = HeroCatalog.HERO_IDS.duplicate()
	while blue_lineup.size() < LINEUP_SIZE and not bpool.is_empty():
		var idx := _rng.randi_range(0, bpool.size() - 1)
		blue_lineup.append(bpool[idx])
		bpool.remove_at(idx)

	red_index = 0
	blue_index = 0
	red_defeated = 0
	blue_defeated = 0
	round_num = 1


func current_hero(team: String) -> String:
	if team == "red":
		return red_lineup[clampi(red_index, 0, LINEUP_SIZE - 1)]
	return blue_lineup[clampi(blue_index, 0, LINEUP_SIZE - 1)]


func slot_label(idx: int) -> String:
	return SLOT_LABELS[clampi(idx, 0, SLOT_LABELS.size() - 1)]


## Called on a KOF knockout; returns relay info dictionary:
## {match_over: bool, winner: String, next_hero: String, slot_label: String, banner: String}
func on_knockout(victim: KnightBody, victor: KnightBody) -> Dictionary:
	if victor != null and victor.in_play:
		victor.heal_hp(VICTOR_HEAL)
		victor.ult_energy = minf(PinballConstants.ULT_ENERGY_MAX, victor.ult_energy + VICTOR_ULT_BONUS)

	if victim.team == "red":
		red_defeated += 1
		if red_defeated >= LINEUP_SIZE:
			return {"match_over": true, "winner": "blue", "reason": "我方三骑全部阵亡"}
		red_index = mini(LINEUP_SIZE - 1, red_defeated)
		round_num += 1
		var nh := current_hero("red")
		var hname: String = HeroCatalog.get_hero_info(nh)["name"]
		return {
			"match_over": false,
			"team": "red",
			"next_hero": nh,
			"slot_label": slot_label(red_index),
			"banner": "我方%s【%s】披挂登场！" % [slot_label(red_index), hname],
		}
	else:
		blue_defeated += 1
		if blue_defeated >= LINEUP_SIZE:
			return {"match_over": true, "winner": "red", "reason": "连斩敌方全部三骑，车轮称王！"}
		blue_index = mini(LINEUP_SIZE - 1, blue_defeated)
		round_num += 1
		var nh := current_hero("blue")
		var hname: String = HeroCatalog.get_hero_info(nh)["name"]
		return {
			"match_over": false,
			"team": "blue",
			"next_hero": nh,
			"slot_label": slot_label(blue_index),
			"banner": "敌方%s【%s】披挂登场！" % [slot_label(blue_index), hname],
		}
