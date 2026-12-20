class_name HeroCaster
extends RefCounted

## Base class for all 10 knight hero skill casters.
## Provides common cooldown management, 0.14s input buffering, aim/confirm flow,
## FX event queue, and shared geometry/targeting helpers.

const TIME_EPS: float = 1e-6
const TOUCH_PAD: float = 0.12

var hero_id: String = "hook"
var aiming_slot: int = 0 # 0 = none, 1..5
var cds: Array[float] = [0.0, 0.0, 0.0, 0.0]

var effect: Dictionary = {}
var yank: Dictionary = {}

# Hook-compatible brake status fields (safe defaults for other heroes)
var brake_armed: bool = false
var brake_remain: float = 0.0
var brake_elapsed: float = 0.0
var brake_max: float = PinballConstants.HOOK_BRAKE_TIME

var _pending_hits: Array[Dictionary] = []
var _fx_events: Array[Dictionary] = []

var _buffered_slot: int = 0
var _buffer_remain: float = 0.0


func reset() -> void:
	aiming_slot = 0
	cds = [0.0, 0.0, 0.0, 0.0]
	effect.clear()
	yank.clear()
	brake_armed = false
	brake_remain = 0.0
	brake_elapsed = 0.0
	_pending_hits.clear()
	_fx_events.clear()
	_buffered_slot = 0
	_buffer_remain = 0.0


func drain_fx_events() -> Array[Dictionary]:
	var out := _fx_events.duplicate()
	_fx_events.clear()
	return out


func is_hard_busy() -> bool:
	if effect.is_empty():
		return false
	var k: String = effect.get("kind", "")
	return k == "windup" or k == "stab" or k == "dash" or k == "leap" or k == "ult_back" or k == "ult_charge" or k == "ult_strikes" or k == "ult_meteor"


func is_displacing() -> bool:
	if effect.is_empty():
		return false
	var k: String = effect.get("kind", "")
	return k == "dash" or k == "leap" or k == "ult_back" or k == "ult_charge" or k == "ult_meteor" or k == "ult_orbit" or k == "ult_comet" or k == "tow_fly"


func is_ult_active() -> bool:
	if effect.is_empty():
		return false
	var k: String = effect.get("kind", "")
	return k.begins_with("ult_")


func get_windup_info() -> Dictionary:
	if effect.is_empty():
		return {}
	var k: String = effect.get("kind", "")
	if k == "windup":
		return {"slot": effect.get("slot", 0), "remain": effect.get("remain", 0.0), "total": effect.get("total", 0.2)}
	if k.begins_with("ult_"):
		return {"slot": 5, "remain": effect.get("remain", 0.0)}
	return {}


func _skill_cd(slot: int) -> float:
	var info := HeroCatalog.get_hero_info(hero_id)
	var skills: Array = info.get("skills", [])
	if slot >= 1 and slot <= skills.size():
		return float(skills[slot - 1].get("cd", 8.0))
	return 8.0


func _can_buffer_accept(body: KnightBody, slot: int) -> bool:
	if not body.in_play or body.skills_blocked() or is_hard_busy():
		return false
	if slot == 5:
		return body.ult_energy + PinballConstants.EPS >= PinballConstants.ULT_ENERGY_MAX
	if slot >= 1 and slot <= 4:
		return cds[slot - 1] <= PinballConstants.EPS
	return false


func get_aim_preview(
	_body: KnightBody,
	_roster: Array[KnightBody],
	_aim_dir: Vector2,
	_pillars_on: bool,
	_posts_on: bool,
	_pointer_pos: Vector2 = Vector2.ZERO,
	_has_pointer: bool = false,
	_fields: ArenaFields = null
) -> Dictionary:
	return {}


func handle_input(
	body: KnightBody,
	sample: Dictionary,
	roster: Array[KnightBody],
	pillars_on: bool,
	posts_on: bool,
	fields: ArenaFields = null
) -> void:
	if not body.in_play or body.skills_blocked():
		aiming_slot = 0
		var raw_p: int = int(sample.get("skill_press", 0))
		if raw_p > 0:
			_buffered_slot = raw_p
			_buffer_remain = PinballConstants.SKILL_INPUT_BUFFER_SEC
		return

	if sample.get("cancel_aim", false):
		aiming_slot = 0
		_buffered_slot = 0
		_buffer_remain = 0.0
		return

	var skill_press: int = int(sample.get("skill_press", 0))
	if skill_press == 0 and _buffered_slot > 0 and _can_buffer_accept(body, _buffered_slot):
		skill_press = _buffered_slot
		_buffered_slot = 0
		_buffer_remain = 0.0

	var confirm: bool = sample.get("confirm_release", false)
	var has_aim: bool = sample.get("has_aim", false)
	var aim_vec: Vector2 = sample.get("aim", body.facing)
	var has_ptr: bool = sample.get("has_pointer", false)
	var ptr_pos: Vector2 = sample.get("pointer_pos", body.pos + aim_vec * 4.0)

	if skill_press > 0:
		var aim_before := aiming_slot
		var busy_before := is_hard_busy()
		if _handle_active_repress(body, skill_press, has_aim, aim_vec, roster, pillars_on, posts_on, fields):
			_buffered_slot = 0
			_buffer_remain = 0.0
		elif aiming_slot == skill_press:
			_release_slot(body, aiming_slot, has_aim, aim_vec, has_ptr, ptr_pos, roster, pillars_on, posts_on, fields)
		elif skill_press == 5:
			if body.ult_energy + PinballConstants.EPS >= PinballConstants.ULT_ENERGY_MAX and not is_hard_busy():
				aiming_slot = 5
		elif skill_press >= 1 and skill_press <= 4:
			if cds[skill_press - 1] <= PinballConstants.EPS and not is_hard_busy():
				aiming_slot = skill_press

		var consumed := (aiming_slot != aim_before) or (is_hard_busy() != busy_before)
		if not consumed and busy_before:
			_buffered_slot = skill_press
			_buffer_remain = PinballConstants.SKILL_INPUT_BUFFER_SEC
		else:
			_buffered_slot = 0
			_buffer_remain = 0.0

	if confirm:
		if aiming_slot != 0:
			_release_slot(body, aiming_slot, has_aim, aim_vec, has_ptr, ptr_pos, roster, pillars_on, posts_on, fields)
		else:
			_handle_active_confirm(body, has_aim, aim_vec, roster, pillars_on, posts_on, fields)


func _handle_active_repress(
	_body: KnightBody,
	_slot: int,
	_has_aim: bool,
	_aim_vec: Vector2,
	_roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields
) -> bool:
	return false


func _handle_active_confirm(
	_body: KnightBody,
	_has_aim: bool,
	_aim_vec: Vector2,
	_roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields
) -> void:
	pass


func _release_slot(
	_body: KnightBody,
	_slot: int,
	_has_aim: bool,
	_aim_vec: Vector2,
	_has_ptr: bool,
	_ptr_pos: Vector2,
	_roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields
) -> void:
	aiming_slot = 0


func tick(
	body: KnightBody,
	dt: float,
	_roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields = null
) -> Array[Dictionary]:
	_tick_common_cds(body, dt)
	return _drain_pending_hits()


func after_physics(
	_body: KnightBody,
	_dt: float,
	_roster: Array[KnightBody],
	_wall_hit: bool,
	_fields: ArenaFields = null
) -> Array[Dictionary]:
	return []


func bot_choose_skill(
	_body: KnightBody,
	_enemy: KnightBody,
	_ally: KnightBody,
	_roster: Array[KnightBody],
	_pillars_on: bool,
	_posts_on: bool,
	_fields: ArenaFields,
	_rng: RandomNumberGenerator
) -> Dictionary:
	return {}


func _tick_common_cds(body: KnightBody, dt: float) -> float:
	var step := maxf(0.0, dt)
	if _buffer_remain > 0.0:
		_buffer_remain = maxf(0.0, _buffer_remain - step)
		if _buffer_remain <= 0.0:
			_buffered_slot = 0
	for i in range(4):
		cds[i] = maxf(0.0, cds[i] - step)
	body.friction_mul = 1.0
	body.suppress_combat = false
	return step


func _drain_pending_hits() -> Array[Dictionary]:
	var hits := _pending_hits.duplicate()
	_pending_hits.clear()
	return hits


# --- Shared targeting & geometry helpers ---

static func resolve_aim_dir(body: KnightBody, has_aim: bool, aim_vec: Vector2) -> Vector2:
	if has_aim and aim_vec.length_squared() >= PinballConstants.EPS:
		return aim_vec.normalized()
	return CombatDamage.spear_aim_dir(body)


static func clamp_place_point(body: KnightBody, max_range: float, dir: Vector2, has_ptr: bool, ptr_pos: Vector2) -> Vector2:
	var target := body.pos + dir * (max_range * 0.78)
	if has_ptr:
		var d := ptr_pos - body.pos
		var dist := d.length()
		if dist > PinballConstants.EPS:
			target = body.pos + d.normalized() * minf(max_range, dist)
		else:
			target = body.pos
	return Vector2(
		clampf(target.x, 1.4, PinballConstants.MAP_WIDTH - 1.4),
		clampf(target.y, 1.4, PinballConstants.MAP_HEIGHT - 1.4)
	)


static func pick_enemies_in_cone(
	body: KnightBody,
	roster: Array[KnightBody],
	dir: Vector2,
	half_rad: float,
	reach: float,
	body_pad: float = 0.0
) -> Array[KnightBody]:
	var out: Array[KnightBody] = []
	for other in roster:
		if not other.in_play or other.id == body.id or other.team == body.team or other.invincible_remain > 0.0:
			continue
		var delta := other.pos - body.pos
		var dist := delta.length()
		if dist > reach + other.radius * 0.65 + body_pad:
			continue
		if dist > PinballConstants.EPS:
			var ang := absf(dir.angle_to(delta))
			var body_ang := asin(clampf((other.radius * 0.72) / maxf(dist, other.radius * 0.72), 0.0, 1.0))
			if ang > half_rad + body_ang:
				continue
		out.append(other)
	out.sort_custom(func(a: KnightBody, b: KnightBody) -> bool:
		return a.pos.distance_squared_to(body.pos) < b.pos.distance_squared_to(body.pos)
	)
	return out


static func pick_enemies_in_radius(body: KnightBody, roster: Array[KnightBody], center: Vector2, radius: float) -> Array[KnightBody]:
	var out: Array[KnightBody] = []
	for other in roster:
		if not other.in_play or other.id == body.id or other.team == body.team or other.invincible_remain > 0.0:
			continue
		if other.pos.distance_to(center) <= radius + other.radius * 0.5:
			out.append(other)
	out.sort_custom(func(a: KnightBody, b: KnightBody) -> bool:
		return a.pos.distance_squared_to(center) < b.pos.distance_squared_to(center)
	)
	return out


static func pick_enemies_in_band(body: KnightBody, roster: Array[KnightBody], p0: Vector2, p1: Vector2, half_width: float) -> Array[KnightBody]:
	var out: Array[KnightBody] = []
	for other in roster:
		if not other.in_play or other.id == body.id or other.team == body.team or other.invincible_remain > 0.0:
			continue
		if ArenaPhysics._dist_point_to_segment(other.pos, p0, p1) <= half_width + other.radius * 0.55:
			out.append(other)
	out.sort_custom(func(a: KnightBody, b: KnightBody) -> bool:
		return a.pos.distance_squared_to(p0) < b.pos.distance_squared_to(p0)
	)
	return out


static func pick_nearest_enemy(body: KnightBody, roster: Array[KnightBody], max_range: float) -> KnightBody:
	var best: KnightBody = null
	var best_d := max_range
	for other in roster:
		if not other.in_play or other.id == body.id or other.team == body.team or other.invincible_remain > 0.0:
			continue
		var d := body.pos.distance_to(other.pos)
		if d <= best_d:
			best_d = d
			best = other
	return best


static func pick_weakest_ally(body: KnightBody, roster: Array[KnightBody], max_range: float) -> KnightBody:
	var best: KnightBody = null
	var best_ratio := 2.0
	for other in roster:
		if not other.in_play or other.id == body.id or other.team != body.team:
			continue
		if body.pos.distance_to(other.pos) > max_range:
			continue
		var ratio := other.hp / maxf(1.0, other.max_hp)
		if ratio < best_ratio:
			best_ratio = ratio
			best = other
	return best
