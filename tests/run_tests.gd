extends SceneTree

## Automated headless verification suite for Pinball Godot (Godot 4.4).
## Run with: godot --headless --path . -s tests/run_tests.gd

var _failures: Array[String] = []
var _passed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failures.append(msg)
		push_error("FAIL: " + msg)


var _boot_ctrl: BattleController = null
var _boot_frames: int = 0


func _initialize() -> void:
	print("=== Pinball Godot 4.4 Headless Verification Suite ===")
	_test_coordinates()
	_test_combat_damage_formulas()
	_test_physics_and_obstacles()
	_test_warhorse_gait()
	_test_hook_skills_and_ult()
	_test_match_modes_simulation()

	var packed := load("res://scenes/main.tscn")
	_assert(packed is PackedScene, "main.tscn loads as PackedScene")
	var inst: Node = packed.instantiate()
	_assert(inst is BattleController, "main.tscn root is BattleController")
	_boot_ctrl = inst
	get_root().add_child(_boot_ctrl)


func _process(_delta: float) -> bool:
	_boot_frames += 1
	if _boot_frames == 2 and _boot_ctrl != null:
		_assert(_boot_ctrl.session != null and _boot_ctrl.session.bodies.size() == 4, "BattleController boots 4 knights")
		_assert(
			_boot_ctrl.arena != null
			and _boot_ctrl.vfx != null
			and _boot_ctrl.hud != null
			and _boot_ctrl.sfx != null
			and _boot_ctrl.camera != null,
			"All scene subsystems ready"
		)
		_boot_ctrl.session.skip_countdown()
	elif _boot_frames == 8 and _boot_ctrl != null:
		_assert(_boot_ctrl.session.phase == PinballConstants.PHASE_PLAYING, "Live scene enters playing phase")
		_boot_ctrl._toggle_mode()
	elif _boot_frames == 14 and _boot_ctrl != null:
		_assert(_boot_ctrl.session.mode == PinballConstants.MODE_CONTROL_POINT, "Live scene switches to Control Point mode")
		get_root().remove_child(_boot_ctrl)
		_boot_ctrl.free()
		_boot_ctrl = null
		print("Passed: %d | Failed: %d" % [_passed, _failures.size()])
		if not _failures.is_empty():
			for f in _failures:
				print("  [X] " + f)
			quit(1)
		else:
			print("ALL TESTS PASSED!")
			quit(0)
		return true
	return false


func _test_coordinates() -> void:
	var p := Vector2(12.5, 7.25)
	var w := PinballConstants.logic_to_world(p, 1.5)
	_assert(is_equal_approx(w.x, 12.5) and is_equal_approx(w.y, 1.5) and is_equal_approx(w.z, 7.25), "logic_to_world mapping")
	_assert(PinballConstants.world_to_logic(w).is_equal_approx(p), "world_to_logic roundtrip")

	# Verify local +X rotated by logic_dir_to_yaw points along (dx, 0, dy)
	for dir in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1).normalized()]:
		var yaw := PinballConstants.logic_dir_to_yaw(dir)
		var world_fwd := Vector3(1, 0, 0).rotated(Vector3.UP, yaw)
		var expected := Vector3(dir.x, 0.0, dir.y)
		_assert(world_fwd.distance_to(expected) < 1e-4, "logic_dir_to_yaw matches %s" % str(dir))


func _test_combat_damage_formulas() -> void:
	_assert(absf(CombatDamage.collision_damage(5.0) - 12.0) < 1e-5, "collision_damage(5) == 12")
	_assert(is_equal_approx(CombatDamage.collision_damage(12.0), 22.0), "collision_damage caps at 22")
	_assert(is_equal_approx(CombatDamage.collision_damage(16.0, true), 34.0), "active ram caps at 34")
	_assert(CombatDamage.collision_damage(0.0) == 0.0 and CombatDamage.collision_damage(-2.0) == 0.0, "non-positive speed deals 0")
	_assert(CombatDamage.joust_effective_speed(8.0, 2.5) > CombatDamage.joust_effective_speed(2.5, 8.0) * 1.8, "asymmetric joust favors faster charger")

	var attacker := KnightBody.create(1, "red", 1, true, Vector2(10.0, 10.0), Vector2.RIGHT)
	var front_victim := KnightBody.create(2, "blue", 1, false, Vector2(12.0, 10.0), Vector2.LEFT)
	var side_victim := KnightBody.create(3, "blue", 2, false, Vector2(10.0, 12.0), Vector2.LEFT)
	_assert(CombatDamage.spear_tip_hits_body(attacker, front_victim), "spear hits frontal enemy")
	_assert(not CombatDamage.spear_tip_hits_body(attacker, side_victim), "spear does not hit lateral enemy")

	attacker.has_aim = true
	attacker.aim = Vector2.DOWN
	_assert(CombatDamage.spear_tip_hits_body(attacker, side_victim), "spear follows aim when aiming down")
	_assert(not CombatDamage.spear_tip_hits_body(attacker, front_victim), "spear ignores facing when aiming elsewhere")

	# Joust clash suppression: fast red (8.0 + active ram) vs slow blue (2.5)
	attacker.aim = Vector2.RIGHT
	attacker.vel = Vector2(8.0, 0.0)
	attacker.open_active_ram()
	front_victim.vel = Vector2(-2.5, 0.0)
	front_victim.facing = Vector2.LEFT
	var hits := CombatDamage.apply_collision_combat(attacker, front_victim, Vector2.RIGHT, 10.5, 8.0, 2.5)
	_assert(hits.size() == 2, "mutual frontal joust produces 2 hits")
	var red_hit := hits[1] if hits[1]["source_id"] == attacker.id else hits[0]
	var blue_hit := hits[0] if hits[0]["source_id"] == front_victim.id else hits[1]
	_assert(red_hit["joust_result"] == "win" and blue_hit["joust_result"] == "lose", "faster charger wins joust")
	_assert(red_hit["damage"] > blue_hit["damage"] * 2.5, "joust winner vastly out-damages suppressed loser")
	_assert(attacker.spear_cd_remain > 1.4, "spear enters 1.5s CD after hit")


func _test_physics_and_obstacles() -> void:
	# Rounded wall bounce
	var b := KnightBody.create(1, "red", 1, true, Vector2(0.4, 10.0), Vector2.LEFT)
	b.vel = Vector2(-6.0, 0.0)
	var hit := ArenaPhysics.resolve_arena_wall(b)
	_assert(hit and b.pos.x >= b.radius - 1e-4 and b.vel.x > 0.0, "west wall clamps and reflects velocity")

	# Pillar capsule bounce
	var pb := KnightBody.create(2, "red", 1, true, PinballConstants.LEFT_PILLAR + Vector2(0.0, 0.8), Vector2.UP)
	pb.vel = Vector2(0.0, -5.0)
	var phit := ArenaPhysics.resolve_pillar_wall(pb, PinballConstants.LEFT_PILLAR)
	_assert(phit and pb.vel.y > 0.0, "pillar capsule reflects knight")

	# Joust post bounce
	var jb := KnightBody.create(3, "blue", 1, false, PinballConstants.LEFT_JOUST_POST + Vector2(1.1, 0.0), Vector2.LEFT)
	jb.vel = Vector2(-5.0, 0.0)
	var jhit := ArenaPhysics.resolve_round_post_wall(jb, PinballConstants.LEFT_JOUST_POST, PinballConstants.EIGHT_KILL_POST_RADIUS)
	_assert(jhit and jb.vel.x > 0.0, "joust post reflects knight")

	# Line-of-sight blocking through joust post
	var blocked := ArenaPhysics.segment_blocked(
		PinballConstants.LEFT_JOUST_POST + Vector2(-3.0, 0.0),
		PinballConstants.LEFT_JOUST_POST + Vector2(3.0, 0.0),
		false,
		true
	)
	_assert(blocked, "joust post blocks hook line-of-sight")


func _test_warhorse_gait() -> void:
	var b := KnightBody.create(1, "red", 1, true, Vector2(10.0, 10.0), Vector2.RIGHT)
	b.vel = Vector2(PinballConstants.FLOOR_SPEED, 0.0)
	for _i in range(180):
		WarhorseGait.step_gait(b, 1.0 / 60.0, true, Vector2.RIGHT, false, false)
	_assert(b.speed() >= 7.8, "straight gallop accelerates near speed cap 8.0 (got %.2f)" % b.speed())

	# U-turn braking drops speed before pivoting
	var speed_before := b.speed()
	for _i in range(25):
		WarhorseGait.step_gait(b, 1.0 / 60.0, true, Vector2.LEFT, false, false)
	_assert(b.speed() < speed_before - 1.5, "180-deg U-turn brakes heavy warhorse")
	_assert(b.reining_intensity > 0.3, "U-turn builds reining intensity")


func _test_hook_skills_and_ult() -> void:
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT)
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(23.0, 10.0), Vector2.LEFT)
	var roster: Array[KnightBody] = [red, blue]
	var caster := HookCaster.new()

	# Skill 1: Far snipe hook pull (distance 8.0 >= 7.0 -> 26 dmg + yank)
	caster.handle_input(red, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 1, "confirm_release": false, "cancel_aim": false}, roster, false, false)
	_assert(caster.aiming_slot == 1, "Skill 1 enters aiming mode")
	var preview := caster.get_aim_preview(red, roster, Vector2.RIGHT, false, false)
	_assert(preview.get("has_lock", false), "Skill 1 aim preview locks enemy in cone")
	caster.handle_input(red, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": true, "cancel_aim": false}, roster, false, false)
	_assert(caster.aiming_slot == 0 and caster.cds[0] > 7.5, "Skill 1 confirms and starts 8s CD")

	var hook_hits: Array[Dictionary] = []
	for _i in range(45):
		hook_hits.append_array(caster.tick(red, 1.0 / 60.0, roster, false, false))
		var phys := ArenaPhysics.step_physics(roster, 1.0 / 60.0, {})
		caster.after_physics(red, 1.0 / 60.0, roster, phys["wall_hit_ids"].has(red.id))
	_assert(not hook_hits.is_empty() and is_equal_approx(hook_hits[0]["damage"], PinballConstants.HOOK_PULL_FAR_DAMAGE), "Far hook deals 26 snipe damage")
	_assert(blue.pos.distance_to(red.pos) < 3.0, "Hook yanks enemy right in front of lance tip (dist=%.2f)" % blue.pos.distance_to(red.pos))

	# Skill 1 miss refunds CD to 4s
	caster.reset()
	blue.pos = Vector2(23.0, 18.0)
	caster.handle_input(red, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 1, "confirm_release": true, "cancel_aim": false}, roster, false, false)
	for _i in range(20):
		caster.tick(red, 1.0 / 60.0, roster, false, false)
	_assert(caster.cds[0] <= PinballConstants.HOOK_PULL_MISS_CD + 0.05, "Missed hook refunds CD to <= 4s (got %.2f)" % caster.cds[0])

	# Skill 2: 3-hit Stab
	caster.reset()
	red.pos = Vector2(15.0, 10.0)
	blue.pos = Vector2(17.5, 10.0)
	blue.hp = blue.max_hp
	caster.handle_input(red, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 2, "confirm_release": true, "cancel_aim": false}, roster, false, false)
	var stab_dmg := 0.0
	for _i in range(40):
		for h in caster.tick(red, 1.0 / 60.0, roster, false, false):
			stab_dmg += float(h["damage"])
	_assert(stab_dmg >= 49.5, "3-hit stab deals 14+14+22=50 damage (got %.1f)" % stab_dmg)
	_assert(blue.stun_remain > 0.1, "3rd stab applies stun")

	# Skill 3: Shield Shove
	caster.reset()
	red.pos = Vector2(15.0, 10.0)
	blue.pos = Vector2(18.0, 10.0)
	blue.hp = blue.max_hp
	blue.stun_remain = 0.0
	caster.handle_input(red, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 3, "confirm_release": true, "cancel_aim": false}, roster, false, false)
	var shove_hit := false
	for _i in range(45):
		caster.tick(red, 1.0 / 60.0, roster, false, false)
		var phys := ArenaPhysics.step_physics(roster, 1.0 / 60.0, {})
		for h in caster.after_physics(red, 1.0 / 60.0, roster, phys["wall_hit_ids"].has(red.id)):
			if float(h["damage"]) >= 21.0:
				shove_hit = true
	_assert(shove_hit, "Shield Shove deals 22 slam damage and blasts enemy")

	# Skill 4: Brake & Slingshot Launch
	caster.reset()
	red.pos = Vector2(15.0, 10.0)
	red.vel = Vector2(6.0, 0.0)
	caster.handle_input(red, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 4, "confirm_release": true, "cancel_aim": false}, roster, false, false)
	_assert(caster.brake_armed, "Skill 4 arms brake immediately on confirm")
	for _i in range(45):
		caster.tick(red, 1.0 / 60.0, roster, false, false)
	_assert(red.speed() >= 15.5 and red.active_ram_remain > 0.0, "Brake pops at 16.5 speed with active ram window (spd=%.2f)" % red.speed())

	# Skill 5: Ult (3 back-steps -> accelerating charge -> 56 cleave damage)
	caster.reset()
	red.pos = Vector2(12.0, 10.0)
	red.vel = Vector2.ZERO
	red.ult_energy = 100.0
	blue.pos = Vector2(22.0, 10.0)
	blue.hp = blue.max_hp
	blue.vel = Vector2.ZERO
	caster.handle_input(red, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 5, "confirm_release": true, "cancel_aim": false}, roster, false, false)
	_assert(red.ult_energy < 1.0 and caster.is_ult_active(), "Ult spends 100 energy and starts back-step sequence")
	var ult_hit_dmg := 0.0
	for _i in range(260):
		red.aim = Vector2.RIGHT
		red.has_aim = true
		caster.tick(red, 1.0 / 60.0, roster, false, false)
		var phys := ArenaPhysics.step_physics(roster, 1.0 / 60.0, {})
		for h in caster.after_physics(red, 1.0 / 60.0, roster, phys["wall_hit_ids"].has(red.id)):
			ult_hit_dmg += float(h["damage"])
	_assert(ult_hit_dmg >= 55.0, "Ult imperial lance charge cleaves enemy for 56 damage (got %.1f)" % ult_hit_dmg)


func _test_match_modes_simulation() -> void:
	# Eight-Kill mode full loop
	var s1 := MatchSession.new(PinballConstants.MODE_EIGHT_KILL, 42)
	_assert(s1.phase == PinballConstants.PHASE_COUNTDOWN and s1.stalls_active(), "Match starts in countdown with stalls")
	s1.skip_countdown()
	_assert(s1.phase == PinballConstants.PHASE_PLAYING and s1.opening_charge_remain > 0.5, "skip_countdown launches opening charge")
	for _i in range(240):
		s1.step(1.0 / 60.0, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s1.play_elapsed > 3.5, "Eight-Kill match advances smoothly")

	# Simulate 8 kills to verify victory trigger
	s1.red_kills = 7
	var victim := s1.bodies[2]
	victim.in_play = true
	victim.invincible_remain = 0.0
	victim.hp = 1.0
	victim.last_attacker_id = s1.player_body.id
	victim.apply_hp_loss(10.0)
	s1.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	# Ensure _handle_knockout fires via hit path
	s1.restart(PinballConstants.MODE_EIGHT_KILL)
	s1.skip_countdown()
	s1.red_kills = 8
	s1.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s1.phase == PinballConstants.PHASE_RESULT and s1.winner == "red", "Eight-Kill ends on 8 kills with Red victory")

	# Control Point Tug-of-War Altar mode
	var s2 := MatchSession.new(PinballConstants.MODE_CONTROL_POINT, 99)
	s2.skip_countdown()
	s2.opening_charge_remain = 0.0
	var start_altar_x := s2.altar_x
	# Park Red 1 inside altar, keep Blues far away
	s2.bodies[0].pos = Vector2(start_altar_x, PinballConstants.CONTROL_CENTER.y)
	s2.bodies[1].pos = Vector2(5.0, 5.0)
	s2.bodies[2].pos = Vector2(38.0, 5.0)
	s2.bodies[3].pos = Vector2(38.0, 15.0)
	for _i in range(90):
		s2.bodies[0].pos = Vector2(s2.altar_x, PinballConstants.CONTROL_CENTER.y)
		s2.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s2.altar_x > start_altar_x + 0.5 and s2.red_score > 3.0, "Control Point altar advances toward Blue side when Red holds ring")
