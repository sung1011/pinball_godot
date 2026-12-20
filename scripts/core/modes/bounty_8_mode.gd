class_name Bounty8Mode
extends RefCounted

## Bounty 8 (八骑赏金) 8-knight FFA bounty hunter mode:
## - 8 independent lone-wolf knights spawn in an elliptical ring around the arena
## - Each rider starts with 2★ bounty (200 gold head-price)
## - Knocking out a target awards their head-price (+100g..+500g) to the killer,
##   escalates killer's bounty star (+1★, max 5★ Gold Crown!), heals +55 HP & +20 Ult,
##   and resets victim's bounty star to 1★ (minimum 100g)
## - First to 1200 gold (or highest gold at 150s) wins; late match activates shrinking flame zone

const PLAY_SEC: float = 150.0
const GOLD_LIMIT: int = 1200
const RESPAWN_SEC: float = 4.0
const START_STARS: int = 2
const MAX_STARS: int = 5
const KILL_HEAL: float = 55.0
const KILL_ULT: float = 20.0

var leader_id: int = -1


static func bounty_value_for_stars(stars: int) -> int:
	return clampi(stars, 1, MAX_STARS) * 100


static func spawn_ring() -> Array[Dictionary]:
	return BombTagMode.spawn_ring()


func reset(roster: Array[KnightBody]) -> void:
	leader_id = -1
	for b in roster:
		b.bounty_gold = 0
		b.bounty_stars = START_STARS


func handle_knockout(victim: KnightBody, killer: KnightBody, roster: Array[KnightBody]) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var reward := bounty_value_for_stars(victim.bounty_stars)
	var was_crown := victim.bounty_stars >= 4
	victim.bounty_stars = 1
	if killer != null and killer.id != victim.id:
		killer.bounty_gold += reward
		killer.bounty_stars = mini(MAX_STARS, killer.bounty_stars + 1)
		killer.heal_hp(KILL_HEAL)
		killer.ult_energy = minf(PinballConstants.ULT_ENERGY_MAX, killer.ult_energy + KILL_ULT)
		if was_crown:
			killer.bounty_speed_remain = maxf(killer.bounty_speed_remain, 3.0)
		events.append({
			"kind": "bounty_claim",
			"killer_id": killer.id,
			"killer_label": killer.label,
			"killer_team": killer.team,
			"victim_label": victim.label,
			"gold": reward,
			"stars": killer.bounty_stars,
			"crown_slay": was_crown,
			"pos": victim.pos,
		})
	_refresh_leader(roster)
	return events


func _refresh_leader(roster: Array[KnightBody]) -> void:
	var best_id := -1
	var best_gold := -1
	for b in roster:
		if b.bounty_gold > best_gold:
			best_gold = b.bounty_gold
			best_id = b.id
	leader_id = best_id


func get_leader(roster: Array[KnightBody]) -> KnightBody:
	var best: KnightBody = null
	var best_g := -1
	for b in roster:
		if b.bounty_gold > best_g:
			best_g = b.bounty_gold
			best = b
	return best


func get_high_value_target(self_body: KnightBody, roster: Array[KnightBody]) -> KnightBody:
	var best: KnightBody = null
	var best_score := -INF
	for b in roster:
		if b.id == self_body.id or not b.in_play:
			continue
		var d := maxf(1.0, self_body.pos.distance_to(b.pos))
		var sc := float(b.bounty_stars) * 4.5 + (1.0 - b.hp / maxf(1.0, b.max_hp)) * 5.0 - d * 0.45
		if sc > best_score:
			best_score = sc
			best = b
	return best


func safe_rect(play_elapsed: float) -> Dictionary:
	var t := clampf((play_elapsed - 55.0) / 80.0, 0.0, 1.0)
	if t <= 0.01:
		return {"min_x": 0.0, "max_x": PinballConstants.MAP_WIDTH, "min_y": 0.0, "max_y": PinballConstants.MAP_HEIGHT, "active": false}
	var mx := lerpf(0.0, 12.0, t)
	var my := lerpf(0.0, 5.0, t)
	return {
		"min_x": mx,
		"max_x": PinballConstants.MAP_WIDTH - mx,
		"min_y": my,
		"max_y": PinballConstants.MAP_HEIGHT - my,
		"active": true,
	}
