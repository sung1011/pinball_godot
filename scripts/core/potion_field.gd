class_name PotionField
extends RefCounted

## Eight-Kill focal chalice/rune pickup spawner with 4s ground warning ring.

const KINDS: Array[String] = ["damage", "speed", "heal", "shield"]

const KIND_LABELS: Dictionary = {
	"damage": "伤害加成",
	"speed": "疾速圣符",
	"heal": "生命圣杯",
	"shield": "圣盾庇护",
}

const KIND_COLORS: Dictionary = {
	"damage": Color(0.91, 0.35, 0.16),
	"speed": Color(0.85, 0.65, 0.10),
	"heal": Color(0.24, 0.72, 0.45),
	"shield": Color(0.24, 0.72, 0.80),
}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _pickup: Dictionary = {}
var _planned: Dictionary = {}
var _next_at: float = PinballConstants.POTION_FIRST_SEC
var _last_elapsed: float = 0.0


func _init(seed_val: int = 0) -> void:
	if seed_val != 0:
		_rng.seed = seed_val
	else:
		_rng.randomize()


static func focal_spots() -> Array[Vector2]:
	return [
		Vector2(PinballConstants.MAP_WIDTH * 0.5, 3.8),
		Vector2(PinballConstants.MAP_WIDTH * 0.5, PinballConstants.MAP_HEIGHT - 3.8),
		Vector2(PinballConstants.MAP_WIDTH * 0.35, PinballConstants.MAP_HEIGHT * 0.5),
		Vector2(PinballConstants.MAP_WIDTH * 0.65, PinballConstants.MAP_HEIGHT * 0.5),
	]


func reset() -> void:
	_pickup.clear()
	_planned.clear()
	_next_at = PinballConstants.POTION_FIRST_SEC
	_last_elapsed = 0.0


func _roll_pickup() -> Dictionary:
	var spots := focal_spots()
	var spot := spots[_rng.randi() % spots.size()]
	var kind := KINDS[_rng.randi() % KINDS.size()]
	return {"kind": kind, "pos": spot}


static func apply_potion(body: KnightBody, kind: String) -> float:
	match kind:
		"heal":
			var before := body.hp
			body.hp = minf(body.max_hp, body.hp + PinballConstants.POTION_HEAL)
			return body.hp - before
		"damage":
			body.potion_damage_remain = PinballConstants.POTION_DAMAGE_SEC
			return 0.0
		"speed":
			var fresh := body.potion_speed_remain <= 0.0
			body.potion_speed_remain = PinballConstants.POTION_SPEED_SEC
			if fresh:
				body.vel *= (PinballConstants.POTION_SPEED_CAP / PinballConstants.SPEED_CAP)
			return 0.0
		"shield":
			body.shield_remain = PinballConstants.POTION_SHIELD_SEC
			body.shield_hp = PinballConstants.POTION_SHIELD
			return 0.0
	return 0.0


func tick(bodies: Array[KnightBody], elapsed_sec: float, enabled: bool) -> Array[Dictionary]:
	_last_elapsed = maxf(0.0, elapsed_sec)
	if not enabled:
		_pickup.clear()
		_planned.clear()
		return []

	while elapsed_sec + PinballConstants.EPS >= _next_at:
		_pickup = _planned.duplicate() if not _planned.is_empty() else _roll_pickup()
		_planned.clear()
		_next_at += PinballConstants.POTION_INTERVAL_SEC

	if _planned.is_empty() and elapsed_sec + PinballConstants.EPS >= _next_at - PinballConstants.POTION_WARN_SEC:
		_planned = _roll_pickup()

	if _pickup.is_empty():
		return []

	var p_pos: Vector2 = _pickup["pos"]
	var p_kind: String = _pickup["kind"]
	for body in bodies:
		if not body.in_play:
			continue
		if body.pos.distance_to(p_pos) <= body.radius + PinballConstants.POTION_RADIUS:
			var healed := apply_potion(body, p_kind)
			_pickup.clear()
			return [{
				"kind": p_kind,
				"label": KIND_LABELS.get(p_kind, p_kind),
				"unit_id": body.id,
				"unit_label": body.label,
				"team": body.team,
				"pos": p_pos,
				"healed": healed,
			}]
	return []


func get_pickup() -> Dictionary:
	return _pickup.duplicate()


func get_warning() -> Dictionary:
	if _planned.is_empty():
		return {}
	var remain := maxf(0.0, _next_at - _last_elapsed)
	if remain <= 0.0 or remain > PinballConstants.POTION_WARN_SEC + 1e-4:
		return {}
	var out := _planned.duplicate()
	out["remain"] = remain
	return out
