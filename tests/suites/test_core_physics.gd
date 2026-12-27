extends RefCounted

## Domain test suite: coordinate transforms, hero archetypes/catalog, combat damage,
## arena physics/obstacles, warhorse gait, and extracted MatchRosterFactory/MatchWinRules.


static func run(t) -> void:
	_test_coordinates(t)
	_test_archetypes_and_catalog(t)
	_test_combat_damage_formulas(t)
	_test_physics_and_obstacles(t)
	_test_warhorse_gait(t)


static func _test_coordinates(t) -> void:
	var p := Vector2(12.5, 7.25)
	var w := PinballConstants.logic_to_world(p, 1.5)
	t.check(is_equal_approx(w.x, 12.5) and is_equal_approx(w.y, 1.5) and is_equal_approx(w.z, 7.25), "logic_to_world mapping")
	t.check(PinballConstants.world_to_logic(w).is_equal_approx(p), "world_to_logic roundtrip")
	for dir in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1).normalized()]:
		var yaw := PinballConstants.logic_dir_to_yaw(dir)
		var world_fwd := Vector3(1, 0, 0).rotated(Vector3.UP, yaw)
		var expected := Vector3(dir.x, 0.0, dir.y)
		t.check(world_fwd.distance_to(expected) < 1e-4, "logic_dir_to_yaw matches %s" % str(dir))


static func _test_archetypes_and_catalog(t) -> void:
	t.check(HeroCatalog.HERO_IDS.size() == 10, "HeroCatalog defines all 10 heroes")
	for hid in HeroCatalog.HERO_IDS:
		var info := HeroCatalog.get_hero_info(hid)
		var caster := HeroCatalog.create_caster(hid)
		t.check(caster != null and caster.hero_id == hid, "Caster factory creates %s" % hid)
		t.check(info["skills"].size() == 5, "%s defines 5 skill metas" % hid)
	var heavy := KnightBody.create(1, "red", 1, true, Vector2(10, 10), Vector2.RIGHT, "nail")
	var light := KnightBody.create(2, "blue", 1, false, Vector2(20, 10), Vector2.LEFT, "arc")
	var arcane := KnightBody.create(3, "blue", 2, false, Vector2(20, 15), Vector2.LEFT, "ring")
	t.check(is_equal_approx(heavy.max_hp, 355.0) and heavy.mass > 1.3 and heavy.speed_cap < 7.5, "Heavy archetype stats applied")
	t.check(is_equal_approx(light.max_hp, 260.0) and light.speed_cap > 8.5 and light.spear_cd < 1.2, "Light archetype stats applied")
	t.check(is_equal_approx(arcane.max_hp, 280.0) and arcane.skill_ult_gain_mul > 1.2, "Arcane archetype stats applied")

	# Verify MatchRosterFactory produces deterministic distinct hero picks from seed
	var picks_a := MatchRosterFactory.pick_distinct_heroes(7, "hook", 777)
	var picks_b := MatchRosterFactory.pick_distinct_heroes(7, "hook", 777)
	t.check(picks_a.size() == 7 and picks_a == picks_b and not picks_a.has("hook"), "MatchRosterFactory deterministically picks distinct bot heroes")


static func _test_combat_damage_formulas(t) -> void:
	t.check(absf(CombatDamage.collision_damage(5.0) - 12.0) < 1e-5, "collision_damage(5) == 12")
	t.check(is_equal_approx(CombatDamage.collision_damage(12.0), 22.0), "collision_damage caps at 22")
	t.check(is_equal_approx(CombatDamage.collision_damage(16.0, true), 34.0), "active ram caps at 34")
	t.check(CombatDamage.collision_damage(0.0) == 0.0 and CombatDamage.collision_damage(-2.0) == 0.0, "non-positive speed deals 0")
	t.check(CombatDamage.joust_effective_speed(8.0, 2.5) > CombatDamage.joust_effective_speed(2.5, 8.0) * 1.8, "asymmetric joust favors faster charger")

	var attacker := KnightBody.create(1, "red", 1, true, Vector2(10.0, 10.0), Vector2.RIGHT)
	var front_victim := KnightBody.create(2, "blue", 1, false, Vector2(12.0, 10.0), Vector2.LEFT)
	var side_victim := KnightBody.create(3, "blue", 2, false, Vector2(10.0, 12.0), Vector2.LEFT)
	t.check(CombatDamage.spear_tip_hits_body(attacker, front_victim), "spear hits frontal enemy")
	t.check(not CombatDamage.spear_tip_hits_body(attacker, side_victim), "spear does not hit lateral enemy")

	attacker.has_aim = true
	attacker.aim = Vector2.DOWN
	t.check(CombatDamage.spear_tip_hits_body(attacker, side_victim), "spear follows aim when aiming down")
	t.check(not CombatDamage.spear_tip_hits_body(attacker, front_victim), "spear ignores facing when aiming elsewhere")

	attacker.aim = Vector2.RIGHT
	attacker.vel = Vector2(8.0, 0.0)
	attacker.open_active_ram()
	front_victim.vel = Vector2(-2.5, 0.0)
	front_victim.facing = Vector2.LEFT
	var hits := CombatDamage.apply_collision_combat(attacker, front_victim, Vector2.RIGHT, 10.5, 8.0, 2.5)
	t.check(hits.size() == 2, "mutual frontal joust produces 2 hits")
	var red_hit := hits[1] if hits[1]["source_id"] == attacker.id else hits[0]
	var blue_hit := hits[0] if hits[0]["source_id"] == front_victim.id else hits[1]
	t.check(red_hit["joust_result"] == "win" and blue_hit["joust_result"] == "lose", "faster charger wins joust")
	t.check(red_hit["damage"] > blue_hit["damage"] * 2.5, "joust winner vastly out-damages suppressed loser")
	t.check(attacker.spear_cd_remain > 1.4, "spear enters CD after hit")


static func _test_physics_and_obstacles(t) -> void:
	var b := KnightBody.create(1, "red", 1, true, Vector2(0.4, 10.0), Vector2.LEFT)
	b.vel = Vector2(-6.0, 0.0)
	var hit := ArenaPhysics.resolve_arena_wall(b)
	t.check(hit and b.pos.x >= b.radius - 1e-4 and b.vel.x > 0.0, "west wall clamps and reflects velocity")

	var pb := KnightBody.create(2, "red", 1, true, PinballConstants.LEFT_PILLAR + Vector2(0.0, 0.8), Vector2.UP)
	pb.vel = Vector2(0.0, -5.0)
	var phit := ArenaPhysics.resolve_pillar_wall(pb, PinballConstants.LEFT_PILLAR)
	t.check(phit and pb.vel.y > 0.0, "pillar capsule reflects knight")

	var jb := KnightBody.create(3, "blue", 1, false, PinballConstants.LEFT_JOUST_POST + Vector2(1.1, 0.0), Vector2.LEFT)
	jb.vel = Vector2(-5.0, 0.0)
	var jhit := ArenaPhysics.resolve_round_post_wall(jb, PinballConstants.LEFT_JOUST_POST, PinballConstants.EIGHT_KILL_POST_RADIUS)
	t.check(jhit and jb.vel.x > 0.0, "joust post reflects knight")

	var blocked := ArenaPhysics.segment_blocked(
		PinballConstants.LEFT_JOUST_POST + Vector2(-3.0, 0.0),
		PinballConstants.LEFT_JOUST_POST + Vector2(3.0, 0.0),
		false,
		true
	)
	t.check(blocked, "joust post blocks hook line-of-sight")


static func _test_warhorse_gait(t) -> void:
	var b := KnightBody.create(1, "red", 1, true, Vector2(10.0, 10.0), Vector2.RIGHT)
	b.vel = Vector2(PinballConstants.FLOOR_SPEED, 0.0)
	for _i in range(180):
		WarhorseGait.step_gait(b, 1.0 / 60.0, true, Vector2.RIGHT, false, false)
	t.check(b.speed() >= 7.8, "straight gallop accelerates near speed cap 8.0")

	var speed_before := b.speed()
	for _i in range(25):
		WarhorseGait.step_gait(b, 1.0 / 60.0, true, Vector2.LEFT, false, false)
	t.check(b.speed() < speed_before - 1.5, "180-deg U-turn brakes heavy warhorse")
	t.check(b.reining_intensity > 0.3, "U-turn builds reining intensity")
