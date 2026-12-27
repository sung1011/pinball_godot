extends RefCounted

## Domain test suite: all 10 hero casters (skills, field entities, and ultimates).


static func run(t) -> void:
	_test_hook_hero(t)
	_test_ring_hero(t)
	_test_chain_hero(t)
	_test_nail_hero(t)
	_test_arc_hero(t)
	_test_well_hero(t)
	_test_mirror_hero(t)
	_test_quake_hero(t)
	_test_gale_hero(t)
	_test_prism_hero(t)


static func _test_hook_hero(t) -> void:
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "hook")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(23.0, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := HookCaster.new()

	t.cast_skill(caster, red, 1, Vector2.RIGHT, roster)
	var hits: Array[Dictionary] = t.step_pair(caster, red, roster, null, 45)
	t.check(not hits.is_empty() and is_equal_approx(hits[0]["damage"], PinballConstants.HOOK_PULL_FAR_DAMAGE), "Hook 1 far snipe deals 26")
	t.check(blue.pos.distance_to(red.pos) < 3.0, "Hook 1 yanks enemy in front")

	caster.reset()
	red.pos = Vector2(15.0, 10.0)
	blue.pos = Vector2(17.5, 10.0)
	blue.hp = blue.max_hp
	t.cast_skill(caster, red, 2, Vector2.RIGHT, roster)
	var stab_dmg := 0.0
	for _i in range(40):
		for h in caster.tick(red, 1.0 / 60.0, roster, false, false):
			stab_dmg += float(h["damage"])
	t.check(stab_dmg >= 49.5 and blue.stun_remain > 0.1, "Hook 2 deals 50 stab damage + stun")

	caster.reset()
	red.pos = Vector2(12.0, 10.0)
	red.vel = Vector2.ZERO
	red.ult_energy = 100.0
	blue.pos = Vector2(22.0, 10.0)
	blue.hp = blue.max_hp
	blue.vel = Vector2.ZERO
	t.cast_skill(caster, red, 5, Vector2.RIGHT, roster)
	var ult_hits: Array[Dictionary] = t.step_pair(caster, red, roster, null, 250)
	var ult_dmg := 0.0
	for h in ult_hits:
		if int(h["source_id"]) == red.id:
			ult_dmg += float(h["damage"])
	t.check(ult_dmg >= 55.0, "Hook 5 ult cleaves enemy for 56 damage")


static func _test_ring_hero(t) -> void:
	var fields := ArenaFields.new()
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "ring")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(17.8, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := RingCaster.new()

	# Skill 1: Glow Field
	t.cast_skill(caster, red, 1, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 10)
	t.check(red.ring_glow_remain > 4.0 and blue.hp < blue.max_hp, "Ring 1 Glow Field activates and damages enemy")

	# Skill 2: Repulse Cone
	blue.pos = Vector2(17.5, 10.0)
	var hp_before := blue.hp
	t.cast_skill(caster, red, 2, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 5)
	t.check(blue.hp <= hp_before - 23.0 and blue.vel.x > 4.0, "Ring 2 Repulse deals 24 damage and knocks enemy back")

	# Skill 4: Trap Cage
	blue.pos = Vector2(18.0, 10.0)
	t.cast_skill(caster, red, 4, Vector2.RIGHT, roster, fields, Vector2(18.0, 10.0))
	t.step_pair(caster, red, roster, fields, 28)
	t.check(fields.trap_cages.size() == 1, "Ring 4 spawns physical Trap Cage")

	# Skill 5: Magnet Well Ult
	fields.reset()
	red.pos = Vector2(15.0, 10.0)
	red.vel = Vector2.ZERO
	red.ult_energy = 100.0
	blue.pos = Vector2(19.0, 10.0)
	blue.vel = Vector2.ZERO
	blue.facing = Vector2.RIGHT
	blue.hp = blue.max_hp
	t.cast_skill(caster, red, 5, Vector2.RIGHT, roster, fields, Vector2(19.5, 10.0))
	t.check(fields.magnet_wells.size() == 1, "Ring 5 spawns Magnet Well")
	t.step_pair(caster, red, roster, fields, 195)
	t.check(blue.hp <= blue.max_hp - 40.0, "Ring 5 Magnet Well blasts enemy on expiry")


static func _test_chain_hero(t) -> void:
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "chain")
	var ally := KnightBody.create(2, "red", 2, false, Vector2(18.0, 10.0), Vector2.RIGHT, "hook")
	var blue := KnightBody.create(3, "blue", 1, false, Vector2(18.0, 11.5), Vector2.LEFT, "hook")
	ally.hp = 150.0
	var roster: Array[KnightBody] = [red, ally, blue]
	var caster := ChainCaster.new()

	# Skill 1: Heal Chain
	t.cast_skill(caster, red, 1, Vector2.RIGHT, roster)
	t.step_pair(caster, red, roster, null, 60)
	t.check(ally.hp > 158.0, "Chain 1 heals wounded ally over time")

	# Skill 4: Silence AoE
	blue.pos = Vector2(18.0, 10.0)
	t.cast_skill(caster, red, 4, Vector2.RIGHT, roster)
	t.step_pair(caster, red, roster, null, 20)
	t.check(blue.silence_remain > 1.5 and blue.skills_blocked(), "Chain 4 silences enemy for 2.5s")

	# Skill 5: HP Equalize Ult
	red.ult_energy = 100.0
	blue.pos = Vector2(17.5, 10.0)
	blue.hp = blue.max_hp
	var ally_hp_pre := ally.hp
	t.cast_skill(caster, red, 5, Vector2.RIGHT, roster)
	t.step_pair(caster, red, roster, null, 5)
	t.check(ally.hp > ally_hp_pre and blue.hp <= blue.max_hp - 41.0, "Chain 5 Equalize heals ally and deals >=42 judgment damage")


static func _test_nail_hero(t) -> void:
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "nail")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(22.0, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := NailCaster.new()

	# Skill 1: Armor + Heal
	red.hp = 200.0
	t.cast_skill(caster, red, 1, Vector2.RIGHT, roster)
	t.step_pair(caster, red, roster, null, 5)
	t.check(red.hp >= 227.0 and red.damage_taken_mul < 0.5, "Nail 1 heals 28 HP and grants 60% damage reduction")

	# Skill 2: Thorn Counter-Reflect
	red.pos = Vector2(15.0, 10.0)
	blue.pos = Vector2(17.4, 10.0)
	blue.spear_cd_remain = 0.0
	t.cast_skill(caster, red, 2, Vector2.RIGHT, roster)
	t.step_pair(caster, red, roster, null, 2)
	t.check(red.thorn_remain > 2.5, "Nail 2 arms Thorn Shield")
	red.pos = Vector2(15.0, 10.0)
	blue.pos = Vector2(17.2, 10.0)
	blue.spear_cd_remain = 0.0
	var blue_hp_pre := blue.hp
	blue.vel = Vector2(-8.0, 0.0)
	blue.aim = Vector2.LEFT
	blue.has_aim = true
	CombatDamage.apply_collision_combat(blue, red, Vector2.LEFT, 8.0, 8.0, 0.0, false, roster)
	t.check(blue.hp <= blue_hp_pre - 35.0, "Nail 2 Thorn Shield counter-shocks attacker for 36")

	# Skill 4: Iron Anchor Pin
	red.pos = Vector2(15.0, 10.0)
	red.vel = Vector2.ZERO
	blue.pos = Vector2(18.5, 10.0)
	blue.vel = Vector2.ZERO
	t.cast_skill(caster, red, 4, Vector2.RIGHT, roster)
	t.step_pair(caster, red, roster, null, 25)
	t.check(blue.pin_remain > 0.8, "Nail 4 pins enemy in place")

	# Skill 5: Earthshaker Ult
	red.pos = Vector2(15.0, 10.0)
	red.vel = Vector2.ZERO
	red.ult_energy = 100.0
	blue.pos = Vector2(17.8, 10.0)
	blue.vel = Vector2.ZERO
	var bhp := blue.hp
	t.cast_skill(caster, red, 5, Vector2.RIGHT, roster)
	t.step_pair(caster, red, roster, null, 25)
	t.check(blue.hp <= bhp - 41.0, "Nail 5 Earthshaker deals 42 AoE damage")


static func _test_arc_hero(t) -> void:
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "arc")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(19.0, 10.0), Vector2.RIGHT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := ArcCaster.new()

	# Skill 3: Mark + Skill 2 Graze + Spear Detonation
	t.cast_skill(caster, red, 3, Vector2.RIGHT, roster)
	t.step_pair(caster, red, roster, null, 20)
	t.check(blue.arc_mark_remain > 4.0, "Arc 3 stamps Echo Mark on enemy")

	t.cast_skill(caster, red, 2, Vector2.RIGHT, roster)
	t.step_pair(caster, red, roster, null, 5)
	t.check(red.arc_graze_remain > 6.0, "Arc 2 empowers spear with +22 lightning graze")

	# Skill 5: 3-Strike Thunder Ult
	red.ult_energy = 100.0
	blue.hp = blue.max_hp
	t.cast_skill(caster, red, 5, Vector2.RIGHT, roster)
	t.step_pair(caster, red, roster, null, 45)
	t.check(blue.hp <= blue.max_hp - 70.0, "Arc 5 3-strike blink ult deals >=72 damage")


static func _test_well_hero(t) -> void:
	var fields := ArenaFields.new()
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "well")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(18.0, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := WellCaster.new()

	# Skill 3: Place Stake
	t.cast_skill(caster, red, 3, Vector2.RIGHT, roster, fields, Vector2(20.5, 10.0))
	t.step_pair(caster, red, roster, fields, 25)
	t.check(fields.rope_stakes.size() == 1, "Well 3 places physical Rope Stake")

	# Skill 4: Tripwire Reel Pin
	blue.pos = Vector2(17.8, 10.0)
	t.cast_skill(caster, red, 4, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 5)
	t.check(blue.pin_remain > 1.5, "Well 4 Tripwire Reel pins enemy between Well and Stake")

	# Skill 5: Spider Web Ult
	red.ult_energy = 100.0
	t.cast_skill(caster, red, 5, Vector2.RIGHT, roster, fields, Vector2(18.0, 10.0))
	t.step_pair(caster, red, roster, fields, 22)
	t.check(fields.well_webs.size() == 1, "Well 5 deploys Spider Web field")


static func _test_mirror_hero(t) -> void:
	var fields := ArenaFields.new()
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "mirror")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(17.8, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := MirrorCaster.new()

	# Skill 1: Refract + Ledger Credit
	t.cast_skill(caster, red, 1, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 3)
	t.check(red.mirror_ledger >= 15.0 and red.refract_remain > 1.5, "Mirror 1 activates Refract and seeds ledger")
	CombatDamage.apply_skill_damage(red, blue, 40.0, false, roster)
	t.check(red.mirror_ledger >= 35.0, "Mirror 1 records mitigated incoming damage into ledger")

	# Skill 2: Reflect Beam consumes ledger
	var bhp := blue.hp
	t.cast_skill(caster, red, 2, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 3)
	t.check(red.mirror_ledger < 1.0 and blue.hp <= bhp - 55.0, "Mirror 2 Reflect Beam consumes ledger for heavy damage")

	# Skill 4: Mirror Wall
	t.cast_skill(caster, red, 4, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 3)
	t.check(fields.mirror_walls.size() == 1, "Mirror 4 spawns physical Mirror Wall")

	# Skill 5: Prism Volley Ult (non-consuming)
	red.ult_energy = 100.0
	red.mirror_ledger = 30.0
	var bhp2 := blue.hp
	t.cast_skill(caster, red, 5, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 3)
	t.check(red.mirror_ledger >= 59.0 and blue.hp <= bhp2 - 55.0, "Mirror 5 Ult boosts ledger and blasts enemies without consuming ledger")


static func _test_quake_hero(t) -> void:
	var fields := ArenaFields.new()
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "quake")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(18.0, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := QuakeCaster.new()

	# Skill 1: Momentum Swing
	red.vel = Vector2(7.0, 0.0)
	t.cast_skill(caster, red, 1, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 15)
	t.check(blue.hp <= blue.max_hp - 36.0, "Quake 1 momentum warhammer swing deals high speed-scaled damage")

	# Skill 2: Rock Fissure
	blue.pos = Vector2(19.0, 10.0)
	t.cast_skill(caster, red, 2, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 18)
	t.check(fields.quake_fissures.size() == 1, "Quake 2 spawns slowing Rock Fissure")

	# Skill 3: Airborne Leap + Slam Stun
	red.pos = Vector2(15.0, 10.0)
	blue.pos = Vector2(19.5, 10.0)
	t.cast_skill(caster, red, 3, Vector2.RIGHT, roster, fields)
	var peaked := false
	for _i in range(36):
		caster.tick(red, 1.0 / 60.0, roster, false, false, fields)
		if red.airborne_height > 1.5:
			peaked = true
		ArenaPhysics.step_physics(roster, 1.0 / 60.0, {"fields": fields})
	t.check(peaked and blue.stun_remain > 0.2, "Quake 3 leaps airborne and stuns on landing")


static func _test_gale_hero(t) -> void:
	var fields := ArenaFields.new()
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "gale")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(19.0, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := GaleCaster.new()

	# Skill 1: Boomerang Scythe
	t.cast_skill(caster, red, 1, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 20)
	t.check(fields.gale_boomerangs.size() == 1, "Gale 1 launches Boomerang Scythe")
	t.step_pair(caster, red, roster, fields, 12)
	t.check(blue.hp <= blue.max_hp - 21.0, "Gale 1 Boomerang slashes enemy on outbound flight")

	# Skill 2: Slipstream Lane
	t.cast_skill(caster, red, 2, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 5)
	t.check(fields.gale_slipstreams.size() == 1, "Gale 2 creates Slipstream Wind Lane")

	# Skill 4: Cyclone
	t.cast_skill(caster, red, 4, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 15)
	t.check(fields.gale_cyclones.size() == 1, "Gale 4 spawns wandering Cyclone")

	# Skill 5: Tempest Orbit Ult
	red.ult_energy = 100.0
	blue.pos = Vector2(17.8, 10.0)
	var bhp := blue.hp
	t.cast_skill(caster, red, 5, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 210)
	t.check(blue.hp <= bhp - 45.0, "Gale 5 Tempest Orbit cuts and bursts enemy")


static func _test_prism_hero(t) -> void:
	var fields := ArenaFields.new()
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "prism")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(20.0, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := PrismCaster.new()

	# Skill 3: Bounce Board
	t.cast_skill(caster, red, 3, Vector2.RIGHT, roster, fields, Vector2(17.5, 10.0))
	t.step_pair(caster, red, roster, fields, 14)
	t.check(fields.prism_boards.size() == 1, "Prism 3 deploys elastic Bounce Board")

	# Skill 2: Rudder-Lock Dart
	t.cast_skill(caster, red, 2, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 12)
	t.check(blue.steer_lock_remain > 1.0, "Prism 2 locks enemy steering for 1.5s")

	# Skill 1: Bouncing Crystal Shuttle
	fields.prism_boards.clear()
	var bhp := blue.hp
	t.cast_skill(caster, red, 1, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 30)
	t.check(blue.hp <= bhp - 20.0, "Prism 1 Crystal Shuttle pierces enemy")

	# Skill 5: Star Comet Ult
	red.ult_energy = 100.0
	red.pos = Vector2(14.0, 10.0)
	blue.pos = Vector2(19.0, 10.0)
	var bhp2 := blue.hp
	t.cast_skill(caster, red, 5, Vector2.RIGHT, roster, fields)
	t.step_pair(caster, red, roster, fields, 45)
	t.check(blue.hp <= bhp2 - 31.0, "Prism 5 Star Comet pierces enemy for 32")
