extends SceneTree

## Automated headless verification suite for Pinball Godot (Godot 4.8).
## Verifies core physics, combat, all 4 archetypes, all 10 hero kits, field entities,
## both 2v2 match modes, and live 3D BattleController hero switching.
## Run with: godot --headless --path . -s tests/run_tests.gd

var _failures: Array[String] = []
var _passed: int = 0

var _boot_ctrl: BattleController = null
var _boot_frames: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failures.append(msg)
		push_error("FAIL: " + msg)


func _initialize() -> void:
	print("=== Pinball Godot 4.8 Headless Verification Suite (v1.0.0 Full Stack) ===")
	_test_coordinates()
	_test_archetypes_and_catalog()
	_test_combat_damage_formulas()
	_test_physics_and_obstacles()
	_test_warhorse_gait()
	_test_hook_skills_and_ult()
	_test_ring_hero()
	_test_chain_hero()
	_test_nail_hero()
	_test_arc_hero()
	_test_well_hero()
	_test_mirror_hero()
	_test_quake_hero()
	_test_gale_hero()
	_test_prism_hero()
	_test_match_modes_simulation()
	_test_arena_brawl_mode()
	_test_royal_polo_mode()
	_test_kof_duel_mode()
	_test_four_teams_mode()
	_test_bomb_tag_mode()
	_test_ring_tilt_mode()
	_test_bounty_8_mode()
	_test_iron_royale_mode()
	_test_iron_rally_mode()
	_test_royal_pinball_mode()
	_test_pve_campaign()
	_test_meta_progression_and_save()
	_test_net_sync_determinism()
	_test_all_10_hero_3d_rigs()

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
			and _boot_ctrl.hud.main_lobby != null
			and _boot_ctrl.sfx != null
			and _boot_ctrl.camera != null
			and _boot_ctrl.meta != null
			and _boot_ctrl.net_sync != null,
			"All scene subsystems ready (including MainLobby, MetaProgression, and NetSync)"
		)
		_assert(_boot_ctrl.arena.loaded_prop_glbs >= 10, "Arena3D loads sculpted Blender prop GLBs (%d instances)" % _boot_ctrl.arena.loaded_prop_glbs)
		_assert(_boot_ctrl.in_lobby and _boot_ctrl.hud.main_lobby.visible, "BattleController launches directly into MainLobby")
		_assert(_boot_ctrl.hud.main_lobby.size.x >= 600.0 and _boot_ctrl.hud.main_lobby.size.y >= 400.0, "MainLobby expands to full viewport (%s) without collapsing" % str(_boot_ctrl.hud.main_lobby.size))
		for tab_id in ["play", "campaign", "knights", "stable", "forge", "road", "lan"]:
			_boot_ctrl.hud.main_lobby.show_lobby(tab_id)
			_assert(_boot_ctrl.hud.main_lobby.current_tab == tab_id, "MainLobby renders tab '%s' cleanly" % tab_id)
		# Verify Web-mode LAN tab renders WebSocket client view cleanly without ENet crash
		_boot_ctrl.net_sync.force_web_mode = true
		_boot_ctrl.hud.main_lobby.show_lobby("lan")
		_assert(_boot_ctrl.hud.main_lobby._tab_buttons["lan"].text.contains("Web"), "MainLobby switches LAN tab to WebSocket online mode on Web runtime")
		_boot_ctrl.net_sync.force_web_mode = false
		_boot_ctrl.hud.main_lobby.show_lobby("play")
		# Verify live WebGL2/Desktop Graphics Quality presets toggle shadows, glow, grass, and outlines
		_boot_ctrl.apply_quality_level(BattleMaterials.QUALITY_LOW, false)
		_assert(
			not _boot_ctrl.arena._sun.shadow_enabled
			and not _boot_ctrl.arena._env.glow_enabled
			and _boot_ctrl.arena._grass_mmi.multimesh.visible_instance_count == 40,
			"LOW quality preset disables shadows/glow and reduces grass tufts to 40"
		)
		_boot_ctrl.apply_quality_level(BattleMaterials.QUALITY_HIGH, false)
		_assert(
			_boot_ctrl.arena._sun.shadow_enabled
			and _boot_ctrl.arena._env.glow_enabled
			and _boot_ctrl.arena._grass_mmi.multimesh.visible_instance_count == 160,
			"HIGH quality preset restores shadows, glow, and full 160 grass tufts"
		)
		_boot_ctrl.start_match_from_lobby(ModeCatalog.MODE_EIGHT_KILL, "hook")
		_assert(not _boot_ctrl.in_lobby and not _boot_ctrl.hud.main_lobby.visible, "start_match_from_lobby transitions smoothly into battle")
		_boot_ctrl.hud.show_pve_dialogue("校场总教官", "hook", "测试对白", "intro")
		_boot_ctrl.hud.show_ult_cutin("hook", "无畏冲锋")
		_assert(_boot_ctrl.hud._dialogue_panel.visible and _boot_ctrl.hud._cutin_panel.visible, "PvE Story Dialogue and Ult Cut-In banners display cleanly")
		_assert(_boot_ctrl.hud.toggle_perf_overlay() and not _boot_ctrl.hud.toggle_perf_overlay(), "F3 performance telemetry overlay toggles cleanly")
		_boot_ctrl.session.skip_countdown()
	elif _boot_frames == 6 and _boot_ctrl != null:
		_assert(_boot_ctrl.session.phase == PinballConstants.PHASE_PLAYING, "Live scene enters playing phase")
		_boot_ctrl._select_hero("prism")
		_boot_ctrl.session.skip_countdown()
		_assert(_boot_ctrl.session.player_hero_id == "prism", "Live scene switches player hero to Prism")
	elif _boot_frames == 10 and _boot_ctrl != null:
		_boot_ctrl._select_mode(ModeCatalog.MODE_BOMB_TAG)
		_boot_ctrl.session.skip_countdown()
		_assert(_boot_ctrl.session.bodies.size() == 8 and _boot_ctrl._knight_views.size() == 8, "Live scene spawns 8 knights in Bomb Tag")
	elif _boot_frames == 14 and _boot_ctrl != null:
		_boot_ctrl._select_mode(ModeCatalog.MODE_KOF_DUEL)
		_boot_ctrl.session.skip_countdown()
		_assert(_boot_ctrl.session.bodies.size() == 2 and _boot_ctrl._knight_views.size() == 2, "Live scene spawns 2 knights in KOF Duel")
	elif _boot_frames == 18 and _boot_ctrl != null:
		_boot_ctrl._select_mode(ModeCatalog.MODE_IRON_ROYALE)
		_boot_ctrl.session.skip_countdown()
		_boot_ctrl._toggle_camera()
		_assert(_boot_ctrl._camera_mode == 1 and _boot_ctrl.session.bodies.size() == 8, "Live scene runs Iron Royale with 2.5D Follow Camera")
	elif _boot_frames == 22 and _boot_ctrl != null:
		_boot_ctrl._select_mode(ModeCatalog.MODE_IRON_RALLY)
		_boot_ctrl.session.skip_countdown()
		_assert(_boot_ctrl.session.rally_obstacles_enabled() and _boot_ctrl.session.bodies.size() == 8, "Live scene runs Iron Rally with 8 racers & central island")
	elif _boot_frames == 26 and _boot_ctrl != null:
		_boot_ctrl._select_mode(ModeCatalog.MODE_ROYAL_PINBALL)
		_boot_ctrl.session.skip_countdown()
		_assert(_boot_ctrl.session.bodies.size() == 4 and _boot_ctrl.session.royal_pinball.bumpers.size() == 5, "Live scene runs Royal Pinball with 5 3D bumpers")
	elif _boot_frames == 30 and _boot_ctrl != null:
		_boot_ctrl._select_mode("pve_ch6")
		_boot_ctrl.session.skip_countdown()
		var boss := _boot_ctrl.session.pve_campaign.get_boss(_boot_ctrl.session.bodies)
		_assert(boss != null and boss.is_boss and _boot_ctrl.hud._boss_panel != null, "Live scene launches PvE Chapter 6 Boss battle")
		_boot_ctrl.hud.toggle_meta_modal()
		_assert(_boot_ctrl.hud.is_modal_open(), "Live scene opens Meta Progression Hub modal")
		var touch_on := _boot_ctrl.hud.meta_modals.toggle_touch_joystick()
		_assert(touch_on and _boot_ctrl.hud.meta_modals.touch_enabled, "Live scene toggles Virtual Touch Joystick")
		_boot_ctrl.hud.close_modals()
		_assert(not _boot_ctrl.hud.is_modal_open(), "Live scene closes all modals cleanly")
	elif _boot_frames == 34 and _boot_ctrl != null:
		_boot_ctrl._select_mode(ModeCatalog.MODE_EIGHT_KILL)
		_boot_ctrl._toggle_mode()
	elif _boot_frames == 38 and _boot_ctrl != null:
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


func _cast_skill(caster: HeroCaster, body: KnightBody, slot: int, dir: Vector2, roster: Array[KnightBody], fields: ArenaFields = null, ptr: Vector2 = Vector2.ZERO) -> void:
	var has_ptr := ptr != Vector2.ZERO
	var p := ptr if has_ptr else (body.pos + dir * 4.0)
	caster.handle_input(body, {"has_aim": true, "aim": dir, "has_pointer": has_ptr, "pointer_pos": p, "skill_press": slot, "confirm_release": false, "cancel_aim": false}, roster, false, false, fields)
	caster.handle_input(body, {"has_aim": true, "aim": dir, "has_pointer": has_ptr, "pointer_pos": p, "skill_press": 0, "confirm_release": true, "cancel_aim": false}, roster, false, false, fields)


func _step_pair(caster: HeroCaster, body: KnightBody, roster: Array[KnightBody], fields: ArenaFields, frames: int) -> Array[Dictionary]:
	var all_hits: Array[Dictionary] = []
	for _i in range(frames):
		all_hits.append_array(caster.tick(body, 1.0 / 60.0, roster, false, false, fields))
		var phys := ArenaPhysics.step_physics(roster, 1.0 / 60.0, {"fields": fields})
		all_hits.append_array(phys["hits"])
		all_hits.append_array(caster.after_physics(body, 1.0 / 60.0, roster, phys["wall_hit_ids"].has(body.id), fields))
		if fields != null:
			all_hits.append_array(fields.tick_fields(1.0 / 60.0, roster, false, false))
	return all_hits


func _test_coordinates() -> void:
	var p := Vector2(12.5, 7.25)
	var w := PinballConstants.logic_to_world(p, 1.5)
	_assert(is_equal_approx(w.x, 12.5) and is_equal_approx(w.y, 1.5) and is_equal_approx(w.z, 7.25), "logic_to_world mapping")
	_assert(PinballConstants.world_to_logic(w).is_equal_approx(p), "world_to_logic roundtrip")
	for dir in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1).normalized()]:
		var yaw := PinballConstants.logic_dir_to_yaw(dir)
		var world_fwd := Vector3(1, 0, 0).rotated(Vector3.UP, yaw)
		var expected := Vector3(dir.x, 0.0, dir.y)
		_assert(world_fwd.distance_to(expected) < 1e-4, "logic_dir_to_yaw matches %s" % str(dir))


func _test_archetypes_and_catalog() -> void:
	_assert(HeroCatalog.HERO_IDS.size() == 10, "HeroCatalog defines all 10 heroes")
	for hid in HeroCatalog.HERO_IDS:
		var info := HeroCatalog.get_hero_info(hid)
		var caster := HeroCatalog.create_caster(hid)
		_assert(caster != null and caster.hero_id == hid, "Caster factory creates %s" % hid)
		_assert(info["skills"].size() == 5, "%s defines 5 skill metas" % hid)
	var heavy := KnightBody.create(1, "red", 1, true, Vector2(10, 10), Vector2.RIGHT, "nail")
	var light := KnightBody.create(2, "blue", 1, false, Vector2(20, 10), Vector2.LEFT, "arc")
	var arcane := KnightBody.create(3, "blue", 2, false, Vector2(20, 15), Vector2.LEFT, "ring")
	_assert(is_equal_approx(heavy.max_hp, 355.0) and heavy.mass > 1.3 and heavy.speed_cap < 7.5, "Heavy archetype stats applied")
	_assert(is_equal_approx(light.max_hp, 260.0) and light.speed_cap > 8.5 and light.spear_cd < 1.2, "Light archetype stats applied")
	_assert(is_equal_approx(arcane.max_hp, 280.0) and arcane.skill_ult_gain_mul > 1.2, "Arcane archetype stats applied")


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
	_assert(attacker.spear_cd_remain > 1.4, "spear enters CD after hit")


func _test_physics_and_obstacles() -> void:
	var b := KnightBody.create(1, "red", 1, true, Vector2(0.4, 10.0), Vector2.LEFT)
	b.vel = Vector2(-6.0, 0.0)
	var hit := ArenaPhysics.resolve_arena_wall(b)
	_assert(hit and b.pos.x >= b.radius - 1e-4 and b.vel.x > 0.0, "west wall clamps and reflects velocity")

	var pb := KnightBody.create(2, "red", 1, true, PinballConstants.LEFT_PILLAR + Vector2(0.0, 0.8), Vector2.UP)
	pb.vel = Vector2(0.0, -5.0)
	var phit := ArenaPhysics.resolve_pillar_wall(pb, PinballConstants.LEFT_PILLAR)
	_assert(phit and pb.vel.y > 0.0, "pillar capsule reflects knight")

	var jb := KnightBody.create(3, "blue", 1, false, PinballConstants.LEFT_JOUST_POST + Vector2(1.1, 0.0), Vector2.LEFT)
	jb.vel = Vector2(-5.0, 0.0)
	var jhit := ArenaPhysics.resolve_round_post_wall(jb, PinballConstants.LEFT_JOUST_POST, PinballConstants.EIGHT_KILL_POST_RADIUS)
	_assert(jhit and jb.vel.x > 0.0, "joust post reflects knight")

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
	_assert(b.speed() >= 7.8, "straight gallop accelerates near speed cap 8.0")

	var speed_before := b.speed()
	for _i in range(25):
		WarhorseGait.step_gait(b, 1.0 / 60.0, true, Vector2.LEFT, false, false)
	_assert(b.speed() < speed_before - 1.5, "180-deg U-turn brakes heavy warhorse")
	_assert(b.reining_intensity > 0.3, "U-turn builds reining intensity")


func _test_hook_skills_and_ult() -> void:
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "hook")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(23.0, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := HookCaster.new()

	_cast_skill(caster, red, 1, Vector2.RIGHT, roster)
	var hits := _step_pair(caster, red, roster, null, 45)
	_assert(not hits.is_empty() and is_equal_approx(hits[0]["damage"], PinballConstants.HOOK_PULL_FAR_DAMAGE), "Hook 1 far snipe deals 26")
	_assert(blue.pos.distance_to(red.pos) < 3.0, "Hook 1 yanks enemy in front")

	caster.reset()
	red.pos = Vector2(15.0, 10.0)
	blue.pos = Vector2(17.5, 10.0)
	blue.hp = blue.max_hp
	_cast_skill(caster, red, 2, Vector2.RIGHT, roster)
	var stab_dmg := 0.0
	for _i in range(40):
		for h in caster.tick(red, 1.0 / 60.0, roster, false, false):
			stab_dmg += float(h["damage"])
	_assert(stab_dmg >= 49.5 and blue.stun_remain > 0.1, "Hook 2 deals 50 stab damage + stun")

	caster.reset()
	red.pos = Vector2(12.0, 10.0)
	red.vel = Vector2.ZERO
	red.ult_energy = 100.0
	blue.pos = Vector2(22.0, 10.0)
	blue.hp = blue.max_hp
	blue.vel = Vector2.ZERO
	_cast_skill(caster, red, 5, Vector2.RIGHT, roster)
	var ult_hits := _step_pair(caster, red, roster, null, 250)
	var ult_dmg := 0.0
	for h in ult_hits:
		if int(h["source_id"]) == red.id:
			ult_dmg += float(h["damage"])
	_assert(ult_dmg >= 55.0, "Hook 5 ult cleaves enemy for 56 damage")


func _test_ring_hero() -> void:
	var fields := ArenaFields.new()
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "ring")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(17.8, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := RingCaster.new()

	# Skill 1: Glow Field
	_cast_skill(caster, red, 1, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 10)
	_assert(red.ring_glow_remain > 4.0 and blue.hp < blue.max_hp, "Ring 1 Glow Field activates and damages enemy")

	# Skill 2: Repulse Cone
	blue.pos = Vector2(17.5, 10.0)
	var hp_before := blue.hp
	_cast_skill(caster, red, 2, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 5)
	_assert(blue.hp <= hp_before - 23.0 and blue.vel.x > 4.0, "Ring 2 Repulse deals 24 damage and knocks enemy back")

	# Skill 4: Trap Cage
	blue.pos = Vector2(18.0, 10.0)
	_cast_skill(caster, red, 4, Vector2.RIGHT, roster, fields, Vector2(18.0, 10.0))
	_step_pair(caster, red, roster, fields, 28)
	_assert(fields.trap_cages.size() == 1, "Ring 4 spawns physical Trap Cage")

	# Skill 5: Magnet Well Ult
	fields.reset()
	red.pos = Vector2(15.0, 10.0)
	red.vel = Vector2.ZERO
	red.ult_energy = 100.0
	blue.pos = Vector2(19.0, 10.0)
	blue.vel = Vector2.ZERO
	blue.facing = Vector2.RIGHT
	blue.hp = blue.max_hp
	_cast_skill(caster, red, 5, Vector2.RIGHT, roster, fields, Vector2(19.5, 10.0))
	_assert(fields.magnet_wells.size() == 1, "Ring 5 spawns Magnet Well")
	_step_pair(caster, red, roster, fields, 195)
	_assert(blue.hp <= blue.max_hp - 40.0, "Ring 5 Magnet Well blasts enemy on expiry")


func _test_chain_hero() -> void:
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "chain")
	var ally := KnightBody.create(2, "red", 2, false, Vector2(18.0, 10.0), Vector2.RIGHT, "hook")
	var blue := KnightBody.create(3, "blue", 1, false, Vector2(18.0, 11.5), Vector2.LEFT, "hook")
	ally.hp = 150.0
	var roster: Array[KnightBody] = [red, ally, blue]
	var caster := ChainCaster.new()

	# Skill 1: Heal Chain
	_cast_skill(caster, red, 1, Vector2.RIGHT, roster)
	_step_pair(caster, red, roster, null, 60)
	_assert(ally.hp > 158.0, "Chain 1 heals wounded ally over time")

	# Skill 4: Silence AoE
	blue.pos = Vector2(18.0, 10.0)
	_cast_skill(caster, red, 4, Vector2.RIGHT, roster)
	_step_pair(caster, red, roster, null, 20)
	_assert(blue.silence_remain > 1.5 and blue.skills_blocked(), "Chain 4 silences enemy for 2.5s")

	# Skill 5: HP Equalize Ult
	red.ult_energy = 100.0
	blue.pos = Vector2(17.5, 10.0)
	blue.hp = blue.max_hp
	var ally_hp_pre := ally.hp
	_cast_skill(caster, red, 5, Vector2.RIGHT, roster)
	_step_pair(caster, red, roster, null, 5)
	_assert(ally.hp > ally_hp_pre and blue.hp <= blue.max_hp - 41.0, "Chain 5 Equalize heals ally and deals >=42 judgment damage")


func _test_nail_hero() -> void:
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "nail")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(22.0, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := NailCaster.new()

	# Skill 1: Armor + Heal
	red.hp = 200.0
	_cast_skill(caster, red, 1, Vector2.RIGHT, roster)
	_step_pair(caster, red, roster, null, 5)
	_assert(red.hp >= 227.0 and red.damage_taken_mul < 0.5, "Nail 1 heals 28 HP and grants 60% damage reduction")

	# Skill 2: Thorn Counter-Reflect
	red.pos = Vector2(15.0, 10.0)
	blue.pos = Vector2(17.4, 10.0)
	blue.spear_cd_remain = 0.0
	_cast_skill(caster, red, 2, Vector2.RIGHT, roster)
	_step_pair(caster, red, roster, null, 2)
	_assert(red.thorn_remain > 2.5, "Nail 2 arms Thorn Shield")
	red.pos = Vector2(15.0, 10.0)
	blue.pos = Vector2(17.2, 10.0)
	blue.spear_cd_remain = 0.0
	var blue_hp_pre := blue.hp
	blue.vel = Vector2(-8.0, 0.0)
	blue.aim = Vector2.LEFT
	blue.has_aim = true
	CombatDamage.apply_collision_combat(blue, red, Vector2.LEFT, 8.0, 8.0, 0.0, false, roster)
	_assert(blue.hp <= blue_hp_pre - 35.0, "Nail 2 Thorn Shield counter-shocks attacker for 36")

	# Skill 4: Iron Anchor Pin
	red.pos = Vector2(15.0, 10.0)
	red.vel = Vector2.ZERO
	blue.pos = Vector2(18.5, 10.0)
	blue.vel = Vector2.ZERO
	_cast_skill(caster, red, 4, Vector2.RIGHT, roster)
	_step_pair(caster, red, roster, null, 25)
	_assert(blue.pin_remain > 0.8, "Nail 4 pins enemy in place")

	# Skill 5: Earthshaker Ult
	red.pos = Vector2(15.0, 10.0)
	red.vel = Vector2.ZERO
	red.ult_energy = 100.0
	blue.pos = Vector2(17.8, 10.0)
	blue.vel = Vector2.ZERO
	var bhp := blue.hp
	_cast_skill(caster, red, 5, Vector2.RIGHT, roster)
	_step_pair(caster, red, roster, null, 25)
	_assert(blue.hp <= bhp - 41.0, "Nail 5 Earthshaker deals 42 AoE damage")


func _test_arc_hero() -> void:
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "arc")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(19.0, 10.0), Vector2.RIGHT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := ArcCaster.new()

	# Skill 3: Mark + Skill 2 Graze + Spear Detonation
	_cast_skill(caster, red, 3, Vector2.RIGHT, roster)
	_step_pair(caster, red, roster, null, 20)
	_assert(blue.arc_mark_remain > 4.0, "Arc 3 stamps Echo Mark on enemy")

	_cast_skill(caster, red, 2, Vector2.RIGHT, roster)
	_step_pair(caster, red, roster, null, 5)
	_assert(red.arc_graze_remain > 6.0, "Arc 2 empowers spear with +22 lightning graze")

	# Skill 5: 3-Strike Thunder Ult
	red.ult_energy = 100.0
	blue.hp = blue.max_hp
	_cast_skill(caster, red, 5, Vector2.RIGHT, roster)
	_step_pair(caster, red, roster, null, 45)
	_assert(blue.hp <= blue.max_hp - 70.0, "Arc 5 3-strike blink ult deals >=72 damage")


func _test_well_hero() -> void:
	var fields := ArenaFields.new()
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "well")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(18.0, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := WellCaster.new()

	# Skill 3: Place Stake
	_cast_skill(caster, red, 3, Vector2.RIGHT, roster, fields, Vector2(20.5, 10.0))
	_step_pair(caster, red, roster, fields, 25)
	_assert(fields.rope_stakes.size() == 1, "Well 3 places physical Rope Stake")

	# Skill 4: Tripwire Reel Pin
	blue.pos = Vector2(17.8, 10.0)
	_cast_skill(caster, red, 4, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 5)
	_assert(blue.pin_remain > 1.5, "Well 4 Tripwire Reel pins enemy between Well and Stake")

	# Skill 5: Spider Web Ult
	red.ult_energy = 100.0
	_cast_skill(caster, red, 5, Vector2.RIGHT, roster, fields, Vector2(18.0, 10.0))
	_step_pair(caster, red, roster, fields, 22)
	_assert(fields.well_webs.size() == 1, "Well 5 deploys Spider Web field")


func _test_mirror_hero() -> void:
	var fields := ArenaFields.new()
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "mirror")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(17.8, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := MirrorCaster.new()

	# Skill 1: Refract + Ledger Credit
	_cast_skill(caster, red, 1, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 3)
	_assert(red.mirror_ledger >= 15.0 and red.refract_remain > 1.5, "Mirror 1 activates Refract and seeds ledger")
	CombatDamage.apply_skill_damage(red, blue, 40.0, false, roster)
	_assert(red.mirror_ledger >= 35.0, "Mirror 1 records mitigated incoming damage into ledger")

	# Skill 2: Reflect Beam consumes ledger
	var bhp := blue.hp
	_cast_skill(caster, red, 2, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 3)
	_assert(red.mirror_ledger < 1.0 and blue.hp <= bhp - 55.0, "Mirror 2 Reflect Beam consumes ledger for heavy damage")

	# Skill 4: Mirror Wall
	_cast_skill(caster, red, 4, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 3)
	_assert(fields.mirror_walls.size() == 1, "Mirror 4 spawns physical Mirror Wall")

	# Skill 5: Prism Volley Ult (non-consuming)
	red.ult_energy = 100.0
	red.mirror_ledger = 30.0
	var bhp2 := blue.hp
	_cast_skill(caster, red, 5, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 3)
	_assert(red.mirror_ledger >= 59.0 and blue.hp <= bhp2 - 55.0, "Mirror 5 Ult boosts ledger and blasts enemies without consuming ledger")


func _test_quake_hero() -> void:
	var fields := ArenaFields.new()
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "quake")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(18.0, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := QuakeCaster.new()

	# Skill 1: Momentum Swing
	red.vel = Vector2(7.0, 0.0)
	_cast_skill(caster, red, 1, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 15)
	_assert(blue.hp <= blue.max_hp - 36.0, "Quake 1 momentum warhammer swing deals high speed-scaled damage")

	# Skill 2: Rock Fissure
	blue.pos = Vector2(19.0, 10.0)
	_cast_skill(caster, red, 2, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 18)
	_assert(fields.quake_fissures.size() == 1, "Quake 2 spawns slowing Rock Fissure")

	# Skill 3: Airborne Leap + Slam Stun
	red.pos = Vector2(15.0, 10.0)
	blue.pos = Vector2(19.5, 10.0)
	_cast_skill(caster, red, 3, Vector2.RIGHT, roster, fields)
	var peaked := false
	for _i in range(36):
		caster.tick(red, 1.0 / 60.0, roster, false, false, fields)
		if red.airborne_height > 1.5:
			peaked = true
		ArenaPhysics.step_physics(roster, 1.0 / 60.0, {"fields": fields})
	_assert(peaked and blue.stun_remain > 0.2, "Quake 3 leaps airborne and stuns on landing")


func _test_gale_hero() -> void:
	var fields := ArenaFields.new()
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "gale")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(19.0, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := GaleCaster.new()

	# Skill 1: Boomerang Scythe
	_cast_skill(caster, red, 1, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 20)
	_assert(fields.gale_boomerangs.size() == 1, "Gale 1 launches Boomerang Scythe")
	_step_pair(caster, red, roster, fields, 12)
	_assert(blue.hp <= blue.max_hp - 21.0, "Gale 1 Boomerang slashes enemy on outbound flight")

	# Skill 2: Slipstream Lane
	_cast_skill(caster, red, 2, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 5)
	_assert(fields.gale_slipstreams.size() == 1, "Gale 2 creates Slipstream Wind Lane")

	# Skill 4: Cyclone
	_cast_skill(caster, red, 4, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 15)
	_assert(fields.gale_cyclones.size() == 1, "Gale 4 spawns wandering Cyclone")

	# Skill 5: Tempest Orbit Ult
	red.ult_energy = 100.0
	blue.pos = Vector2(17.8, 10.0)
	var bhp := blue.hp
	_cast_skill(caster, red, 5, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 210)
	_assert(blue.hp <= bhp - 45.0, "Gale 5 Tempest Orbit cuts and bursts enemy")


func _test_prism_hero() -> void:
	var fields := ArenaFields.new()
	var red := KnightBody.create(1, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, "prism")
	var blue := KnightBody.create(2, "blue", 1, false, Vector2(20.0, 10.0), Vector2.LEFT, "hook")
	var roster: Array[KnightBody] = [red, blue]
	var caster := PrismCaster.new()

	# Skill 3: Bounce Board
	_cast_skill(caster, red, 3, Vector2.RIGHT, roster, fields, Vector2(17.5, 10.0))
	_step_pair(caster, red, roster, fields, 14)
	_assert(fields.prism_boards.size() == 1, "Prism 3 deploys elastic Bounce Board")

	# Skill 2: Rudder-Lock Dart
	_cast_skill(caster, red, 2, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 12)
	_assert(blue.steer_lock_remain > 1.0, "Prism 2 locks enemy steering for 1.5s")

	# Skill 1: Bouncing Crystal Shuttle
	fields.prism_boards.clear()
	var bhp := blue.hp
	_cast_skill(caster, red, 1, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 30)
	_assert(blue.hp <= bhp - 20.0, "Prism 1 Crystal Shuttle pierces enemy")

	# Skill 5: Star Comet Ult
	red.ult_energy = 100.0
	red.pos = Vector2(14.0, 10.0)
	blue.pos = Vector2(19.0, 10.0)
	var bhp2 := blue.hp
	_cast_skill(caster, red, 5, Vector2.RIGHT, roster, fields)
	_step_pair(caster, red, roster, fields, 45)
	_assert(blue.hp <= bhp2 - 31.0, "Prism 5 Star Comet pierces enemy for 32")


func _test_match_modes_simulation() -> void:
	var s1 := MatchSession.new(PinballConstants.MODE_EIGHT_KILL, 42, "ring")
	_assert(s1.phase == PinballConstants.PHASE_COUNTDOWN and s1.stalls_active(), "Match starts in countdown with stalls")
	_assert(s1.player_hero_id == "ring", "MatchSession respects initial hero selection")
	s1.skip_countdown()
	_assert(s1.phase == PinballConstants.PHASE_PLAYING and s1.opening_charge_remain > 0.5, "skip_countdown launches opening charge")
	for _i in range(240):
		s1.step(1.0 / 60.0, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s1.play_elapsed > 3.5, "Eight-Kill match advances smoothly with multi-hero bots")

	s1.restart(PinballConstants.MODE_EIGHT_KILL)
	s1.skip_countdown()
	s1.red_kills = 8
	s1.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s1.phase == PinballConstants.PHASE_RESULT and s1.winner == "red", "Eight-Kill ends on 8 kills with Red victory")

	var s2 := MatchSession.new(PinballConstants.MODE_CONTROL_POINT, 99, "gale")
	s2.skip_countdown()
	s2.opening_charge_remain = 0.0
	var start_altar_x := s2.altar_x
	s2.bodies[0].pos = Vector2(start_altar_x, PinballConstants.CONTROL_CENTER.y)
	s2.bodies[1].pos = Vector2(5.0, 5.0)
	s2.bodies[2].pos = Vector2(38.0, 5.0)
	s2.bodies[3].pos = Vector2(38.0, 15.0)
	for _i in range(90):
		s2.bodies[0].pos = Vector2(s2.altar_x, PinballConstants.CONTROL_CENTER.y)
		s2.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s2.altar_x > start_altar_x + 0.5 and s2.red_score > 3.0, "Control Point altar advances toward Blue side when Red holds ring")


func _test_arena_brawl_mode() -> void:
	_assert(ModeCatalog.MODE_IDS.size() == 12, "ModeCatalog defines all 12 playable modes")
	var s := MatchSession.new(ModeCatalog.MODE_ARENA_BRAWL, 123, "hook")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	for b in s.bodies:
		b.invincible_remain = 0.0

	# 1. Mega orb pickup grants ult, heal, and CD refund
	s.player_body.hp = 200.0
	s.player_body.ult_energy = 10.0
	s.player_caster.cds[0] = 5.0
	s.arena_brawl.spawn_orb("mega", s.player_body.pos + Vector2(0.1, 0.0))
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.player_body.ult_energy >= 45.0 and s.player_body.hp > 220.0, "Arena Brawl mega orb heals & charges ult")
	_assert(s.player_caster.cds[0] <= 2.2, "Arena Brawl mega orb refunds skill CDs")

	# 2. Lava pit self-touch bounces safely (non-lethal), forced pit entry triggers Ring-Out KO
	var pit: Dictionary = ArenaBrawlMode.get_pits()[0]
	var pit_pos: Vector2 = pit["pos"]
	var self_b := s.player_body
	self_b.pos = pit_pos
	self_b.recent_damage_by.clear()
	self_b.stun_remain = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(self_b.in_play and self_b.pos.y > pit_pos.y + 1.0, "Arena Brawl self-touch pit bounces safely inward")

	var enemy := s.bodies[2]
	enemy.pos = pit_pos
	enemy.vel = Vector2.ZERO
	enemy.last_attacker_id = self_b.id
	enemy.recent_damage_by[self_b.id] = s.play_elapsed
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(not enemy.in_play and s.red_kills >= 1, "Arena Brawl pushed enemy into lava pit suffers instant Ring-Out KO")

	# 3. 6-kill victory
	s.red_kills = 6
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.phase == PinballConstants.PHASE_RESULT and s.winner == "red", "Arena Brawl ends at 6 kills")


func _test_royal_polo_mode() -> void:
	var s := MatchSession.new(ModeCatalog.MODE_ROYAL_POLO, 202, "gale")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	_assert(s.polo_obstacles_enabled(), "Royal Polo enables goalpost & wing post physics")

	# Place ball at player's weapon tip and strike rightward
	var p := s.player_body
	p.pos = Vector2(20.0, PinballConstants.MAP_HEIGHT * 0.5)
	p.facing = Vector2.RIGHT
	p.aim = Vector2.RIGHT
	p.has_aim = true
	p.vel = Vector2(7.0, 0.0)
	s.royal_polo.pos = CombatDamage.spear_tip_pos(p)
	s.royal_polo.vel = Vector2.ZERO
	s.step(1.0 / 60.0, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.royal_polo.vel.x >= 9.5 and s.royal_polo.power_remain > 0.5, "Royal Polo lance power shot launches ball at high speed")

	# Goal line crossing awards goal to Red and schedules kickoff reset
	s.royal_polo.pos = Vector2(PinballConstants.MAP_WIDTH - 0.5, PinballConstants.MAP_HEIGHT * 0.5)
	s.royal_polo.vel = Vector2(12.0, 0.0)
	for _i in range(3):
		s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.royal_polo.red_goals == 1 and s.royal_polo.reset_remain > 0.5, "Royal Polo crossing east goal line scores for Red")

	# 3 goals wins match
	s.royal_polo.red_goals = 3
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.phase == PinballConstants.PHASE_RESULT and s.winner == "red", "Royal Polo ends on 3 goals")


func _test_kof_duel_mode() -> void:
	var s := MatchSession.new(ModeCatalog.MODE_KOF_DUEL, 303, "hook")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	_assert(s.bodies.size() == 2, "KOF Duel spawns 1v1 (2 knights)")
	var red := s.bodies[0]
	var blue := s.bodies[1]
	var first_blue_hero := blue.hero_id
	red.hp = 180.0
	blue.last_attacker_id = red.id
	blue.hp = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.kof_duel.blue_defeated == 1 and red.hp >= 220.0, "KOF KO heals victor +48 HP and increments defeated count")

	# Advance past 1.15s relay delay so Blue's 2nd hero spawns
	for _i in range(85):
		s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(blue.in_play and blue.hero_id != first_blue_hero, "KOF relay spawns next distinct hero in Blue lineup")
	_assert(blue.ult_energy >= 24.0, "KOF challenger enters with >=25 starting ult energy")

	# Defeat 2nd and 3rd Blue knights to end match
	blue.hp = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	for _i in range(85):
		s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	blue.hp = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.phase == PinballConstants.PHASE_RESULT and s.winner == "red", "KOF Duel ends after defeating all 3 enemy knights")


func _test_four_teams_mode() -> void:
	var s := MatchSession.new(ModeCatalog.MODE_FOUR_TEAMS, 404, "nail")
	s.skip_countdown()
	_assert(s.bodies.size() == 8, "Four Teams spawns 8 knights (2v2v2v2)")
	var teams_seen: Dictionary = {}
	for b in s.bodies:
		teams_seen[b.team] = true
	_assert(teams_seen.size() == 4 and teams_seen.has("gold") and teams_seen.has("jade"), "Four Teams populates red, blue, gold, jade")

	s.play_elapsed = 90.0
	var sr := s.get_safe_rect()
	_assert(bool(sr.get("active", false)) and float(sr["min_x"]) > 2.0, "Four Teams activates shrinking flame zone in late match")

	s.team_kills["gold"] = 8
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.phase == PinballConstants.PHASE_RESULT and s.winner == "gold", "Four Teams awards victory to non-red/blue team reaching 8 kills")


func _test_bomb_tag_mode() -> void:
	var s := MatchSession.new(ModeCatalog.MODE_BOMB_TAG, 505, "arc")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	_assert(s.bodies.size() == 8, "Bomb Tag spawns 8 FFA knights")

	# Step past 1.6s grace to ignite bombs
	for _i in range(110):
		s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.bomb_tag.bombs.size() >= 1, "Bomb Tag ignites hot-potato bombs after grace period")

	# Proximity pass test: move holder next to a non-holder
	var bm0: Dictionary = s.bomb_tag.bombs[0]
	var holder_id: int = int(bm0["holder_id"])
	var holder: KnightBody = null
	var target: KnightBody = null
	for b in s.bodies:
		if b.id == holder_id:
			holder = b
		elif target == null and not b.bomb_carrier_active:
			target = b
	_assert(holder != null and target != null, "Bomb Tag finds bomb holder and non-holder")
	holder.pos = Vector2(20.0, 10.0)
	target.pos = Vector2(20.6, 10.0)
	s.bomb_tag.rider_states[target.id]["pass_immune"] = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(int(s.bomb_tag.bombs[0]["holder_id"]) == target.id and target.bomb_carrier_active, "Bomb Tag transfers bomb on proximity contact")

	# Detonate bomb -> eliminates carrier & activates shrinking safe zone
	s.bomb_tag.bombs[0]["fuse_remain"] = 0.01
	s.step(1.0 / 30.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.bomb_tag.eliminated_count >= 1 and not target.in_play, "Bomb Tag detonation eliminates carrier")
	_assert(bool(s.get_safe_rect().get("active", false)), "Bomb Tag activates shrinking flame zone after elimination")


func _test_ring_tilt_mode() -> void:
	var s := MatchSession.new(ModeCatalog.MODE_RING_TILT, 606, "gale")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	_assert(s.bodies.size() == 4 and s.ring_tilt.rings.size() == RingTiltMode.TARGET_RINGS, "Ring Tilt spawns 4 knights and 5 levitating rings")

	# Gallop player directly through the first ring along its axis
	var ring: Dictionary = s.ring_tilt.rings[0]
	var rpos: Vector2 = ring["pos"]
	var rdir: Vector2 = ring["dir"]
	s.player_body.pos = rpos
	s.player_body.vel = rdir * 7.5
	s.player_body.facing = rdir
	s.step(1.0 / 60.0, {"has_aim": true, "aim": rdir, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.ring_tilt.score_of(s.player_body.id) >= 100 and s.ring_tilt.streak_of(s.player_body.id) == 1, "Ring Tilt awards points & combo streak on piercing ring")

	# KO point steal
	var vic := s.bodies[1]
	s.ring_tilt.scores[vic.id] = 200
	var pre_pts := s.ring_tilt.score_of(s.player_body.id)
	vic.last_attacker_id = s.player_body.id
	vic.hp = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.ring_tilt.score_of(s.player_body.id) == pre_pts + RingTiltMode.KILL_BONUS_SCORE, "Ring Tilt KO grants +150 steal points to killer")
	_assert(s.ring_tilt.score_of(vic.id) == 200 - RingTiltMode.VICTIM_LOSE_SCORE, "Ring Tilt KO deducts -80 points from victim")


func _test_bounty_8_mode() -> void:
	var s := MatchSession.new(ModeCatalog.MODE_BOUNTY_8, 701, "hook")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	_assert(s.bodies.size() == 8 and s.player_body.bounty_stars == 2, "Bounty 8 spawns 8 knights with 2-star starting bounty")

	var vic := s.bodies[1]
	vic.bounty_stars = 4 # 400g Gold Crown target
	vic.last_attacker_id = s.player_body.id
	vic.hp = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.player_body.bounty_gold == 400 and s.player_body.bounty_stars == 3, "Bounty 8 KO steals victim bounty gold and escalates killer stars")
	_assert(vic.bounty_stars == 1 and s.bounty_8.leader_id == s.player_body.id, "Bounty 8 resets victim star to 1 and crowns leader")

	s.player_body.bounty_gold = Bounty8Mode.GOLD_LIMIT
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.phase == PinballConstants.PHASE_RESULT and s.winner == "red", "Bounty 8 ends upon reaching 1200 gold")


func _test_iron_royale_mode() -> void:
	var s := MatchSession.new(ModeCatalog.MODE_IRON_ROYALE, 707, "quake")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	_assert(s.bodies.size() == 8 and s.iron_royale.crates.size() >= 6, "Iron Royale spawns 8 knights and supply crates")

	# Smash a wood crate by charging into it, then pick up the dropped loot orb
	var cr0: Dictionary = s.iron_royale.crates[0]
	var cpos: Vector2 = cr0["pos"]
	cr0["hp"] = 20.0
	s.player_body.pos = cpos - Vector2(0.8, 0.0)
	s.player_body.vel = Vector2(7.0, 0.0)
	s.step(1.0 / 60.0, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(not s.iron_royale.orbs.is_empty(), "Iron Royale smashing crate drops a loot orb")

	s.player_body.pos = s.iron_royale.orbs[0]["pos"]
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.iron_royale.perk_count_of(s.player_body.id) >= 1, "Iron Royale picking up loot orb grants a Royale Perk")

	# Late-game (after 35s) KO permanently eliminates rider & activates circular fire ring
	s.play_elapsed = 45.0
	var vic := s.bodies[2]
	vic.last_attacker_id = s.player_body.id
	vic.hp = 0.0
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(bool(s.iron_royale.rider_states[vic.id]["eliminated"]) and s.iron_royale.fire_active, "Iron Royale eliminates late-game KO and shrinks circular Fire Ring")


func _test_iron_rally_mode() -> void:
	var s := MatchSession.new(ModeCatalog.MODE_IRON_RALLY, 801, "gale")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	_assert(s.bodies.size() == 8 and s.rally_obstacles_enabled(), "Iron Rally spawns 8 racers with central stone island physics")

	# Driving onto Boost Pad triggers speed surge
	var pad0: Dictionary = IronRallyMode.get_boost_pads()[0]
	var pad_mid: Vector2 = (pad0["p0"] + pad0["p1"]) * 0.5
	s.player_body.pos = pad_mid
	s.step(1.0 / 60.0, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.player_body.rally_boost_remain > 0.5 and s.player_body.speed() >= 9.0, "Iron Rally boost pad grants high-speed surge")

	# Sequential checkpoint progression completes a full lap & finishes race on lap 3
	var cps := IronRallyMode.get_checkpoints()
	for lap_i in range(IronRallyMode.TARGET_LAPS):
		for step_cp in [1, 2, 3, 4, 5, 0]:
			if s.phase == PinballConstants.PHASE_RESULT:
				break
			var cp: Dictionary = cps[step_cp]
			s.player_body.pos = cp["pos"]
			s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.phase == PinballConstants.PHASE_RESULT and s.winner == "red", "Iron Rally completes 3 clockwise laps and awards victory")


func _test_royal_pinball_mode() -> void:
	var s := MatchSession.new(ModeCatalog.MODE_ROYAL_PINBALL, 808, "prism")
	s.skip_countdown()
	s.opening_charge_remain = 0.0
	_assert(s.bodies.size() == 4 and s.royal_pinball.bumpers.size() == 5 and s.royal_pinball.banks.size() == 3, "Royal Pinball spawns 4 knights, 5 bumpers, and 3 target banks")

	# Colliding with a Golden Bell Bumper bounces knight at high speed & scores points
	var bmp0: Dictionary = s.royal_pinball.bumpers[0]
	var bpos: Vector2 = bmp0["pos"]
	s.player_body.pos = bpos + Vector2(-1.4, 0.0)
	s.player_body.vel = Vector2(5.0, 0.0)
	s.step(1.0 / 60.0, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.royal_pinball.score_of(s.player_body.id) >= 150 and s.player_body.speed() >= 6.5, "Royal Pinball bumper launches knight and awards score")

	# Clearing all 3 targets in Bank 0 awards Bank Clear +4s time bonus!
	var t_before := s.time_remain
	var bank0: Dictionary = s.royal_pinball.banks[0]
	for tgt in bank0["targets"]:
		s.player_body.pos = tgt["pos"]
		s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.royal_pinball.total_time_bonus >= RoyalPinballMode.BANK_CLEAR_TIME_BONUS and s.time_remain > t_before + 3.0, "Royal Pinball Bank Clear awards +4s time bonus")

	# Triggering Fever unlocks central Golden Shrine Jackpot + Multiball Orbs
	s.royal_pinball.fever_remain = 8.0
	s.royal_pinball.shrine_cd = 0.0
	var score_pre := s.royal_pinball.score_of(s.player_body.id)
	s.player_body.pos = s.royal_pinball.shrine_pos
	s.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(s.royal_pinball.score_of(s.player_body.id) >= score_pre + 800 and s.royal_pinball.multiball_orbs.size() >= 4, "Royal Pinball Fever Shrine awards Jackpot and spawns Multiball Orbs")


func _test_pve_campaign() -> void:
	_assert(PveCampaignMode.PVE_IDS.size() == 11, "PveCampaignMode defines Tutorial + 10 Boss chapters (11 stages)")
	for cid in PveCampaignMode.PVE_IDS:
		var cfg := PveCampaignMode.get_chapter_config(cid)
		_assert(not str(cfg.get("boss_name", "")).is_empty() and float(cfg.get("boss_hp", 0.0)) >= 300.0, "PvE config valid for %s" % cid)

	# 1. Tutorial interactive 3-step progression
	var tut := MatchSession.new("pve_tutorial", 901, "hook")
	tut.skip_countdown()
	tut.opening_charge_remain = 0.0
	_assert(tut.pve_campaign.targets.size() == 2 and tut.pve_campaign.tutorial_step == 0, "PvE Tutorial spawns 2 training dummies")
	# Smash both training dummies
	while not tut.pve_campaign.targets.is_empty():
		var t0: Dictionary = tut.pve_campaign.targets[0]
		t0["hp"] = 10.0
		tut.player_body.pos = t0["pos"]
		tut.player_body.vel = Vector2(7.0, 0.0)
		tut.step(1.0 / 60.0, {"has_aim": true, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	tut.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(tut.pve_campaign.tutorial_step == 1, "PvE Tutorial advances to Step 2 after smashing dummies")
	tut.pve_campaign.notify_player_skill_cast()
	_assert(tut.pve_campaign.tutorial_step == 2, "PvE Tutorial advances to Step 3 after skill cast")

	# 2. Chapter 10 Final Boss: scaled Boss + escort minions + Phase 2 Enrage + Boss AoE Telegraph + Victory
	var ch10 := MatchSession.new("pve_ch10", 910, "prism")
	ch10.skip_countdown()
	ch10.opening_charge_remain = 0.0
	var boss := ch10.pve_campaign.get_boss(ch10.bodies)
	_assert(boss != null and boss.is_boss and boss.max_hp >= 1400.0 and ch10.bodies.size() == 4, "PvE Ch10 spawns Final Boss (1480 HP) + 2 escorts + player")
	_assert(ch10.player_body.max_hp >= 350.0, "Player receives PvE +80 HP campaign bonus")

	# Drop Boss below 50% HP -> triggers Phase 2 Enrage with shield & speed boost
	boss.hp = boss.max_hp * 0.45
	ch10.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(ch10.pve_campaign.boss_phase == 2 and boss.shield_hp >= 80.0, "PvE Boss enters Phase 2 Enrage at <=50% HP with shield")

	# Advance time to trigger Boss AoE telegraph strike
	for _i in range(180):
		if not ch10.pve_campaign.telegraphs.is_empty():
			break
		ch10.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(not ch10.pve_campaign.telegraphs.is_empty(), "PvE Boss spawns telegraphed 3D AoE hazard circles")

	# Defeating Boss ends campaign stage in Red victory
	boss.shield_hp = 0.0
	boss.hp = 0.0
	ch10.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(ch10.phase == PinballConstants.PHASE_RESULT and ch10.winner == "red", "Defeating PvE Boss awards victory")


func _test_meta_progression_and_save() -> void:
	var test_path := "user://test_meta_v1_save.json"
	var m := MetaProgression.new(test_path, false)
	m.gold = 2000
	_assert(m.get_rank_info()["name"] == "青铜骑士", "Default 120 trophies starts at Bronze Knight")
	m.trophies = 2900
	_assert(m.get_rank_info()["name"] == "荣耀王者", "2900 trophies reaches Glory King rank")

	# Tech Tree upgrade
	var up := m.upgrade_hero_tech("hook", "offense")
	_assert(bool(up["ok"]) and m.get_tech_level("hook", "offense") == 1, "Hero tech tree upgrades Hook Offense to Lv.1")

	# Royal Mount Stable purchase + 2-star synthesis + coat dye
	var m_res := m.buy_or_upgrade_mount("crimson_hare")
	_assert(bool(m_res["ok"]) and m.equipped_mount == "crimson_hare" and int(m.mount_stars["crimson_hare"]) == 1, "Royal Stable recruits and equips Crimson Hare")

	# Blacksmith Gear Forge
	var g_res := m.forge_gear("armor")
	_assert(bool(g_res["ok"]) and int(m.gear_tiers["armor"]) == 1, "Blacksmith forges Armor to Fine tier")

	# Apply bonuses to KnightBody
	var body := KnightBody.create(1, "red", 1, true, Vector2(10, 10), Vector2.RIGHT, "hook")
	var base_hp := body.max_hp
	m.apply_to_player_body(body)
	_assert(body.max_hp > base_hp + 40.0 and body.royale_dmg_mul > 1.10 and body.royale_speed_bonus > 0.5, "MetaProgression applies HP, Damage, and Speed bonuses to player body")
	_assert(body.mount_coat_color.r > 0.65 and body.mount_coat_color.b < 0.2, "MetaProgression applies Crimson Hare 3D coat dye color")

	# Post-match reward, PvE first-clear, and Daily Bounty claim
	var rew := m.record_match_result("pve_ch1", true, 10)
	_assert(bool(rew["first_clear"]) and int(rew["gold_gain"]) == 220 and bool(m.pve_cleared.get("pve_ch1", false)), "PvE Ch1 win grants first-clear 220g and marks chapter cleared")
	var b_claim := m.claim_bounty("kills_10")
	_assert(bool(b_claim["ok"]) and int(b_claim["reward"]) == 220, "Daily Bounty kills_10 auto-completes and pays 220g")

	# Persistent JSON save/load roundtrip
	_assert(m.save_to_disk(test_path), "MetaProgression writes save JSON to disk")
	var m2 := MetaProgression.new(test_path, false)
	_assert(m2.load_from_disk(test_path), "MetaProgression loads save JSON from disk")
	_assert(
		m2.gold == m.gold
		and m2.trophies == m.trophies
		and m2.equipped_mount == "crimson_hare"
		and m2.get_tech_level("hook", "offense") == 1
		and int(m2.gear_tiers["armor"]) == 1
		and bool(m2.pve_cleared.get("pve_ch1", false)),
		"Save/load roundtrip preserves gold, trophies, tech, mounts, gear, and PvE clears"
	)
	var abs_save := ProjectSettings.globalize_path(test_path)
	if FileAccess.file_exists(abs_save):
		DirAccess.remove_absolute(abs_save)


func _test_net_sync_determinism() -> void:
	# 1. Binary input pack/unpack roundtrip
	var sample := {
		"has_aim": true,
		"aim": Vector2(0.6, -0.8),
		"has_pointer": true,
		"pointer_pos": Vector2(21.5, 11.25),
		"skill_press": 3,
		"confirm_release": true,
		"cancel_aim": false,
	}
	var bytes := NetSync.pack_input(42, 7, sample)
	var unpacked := NetSync.unpack_input(bytes)
	var us: Dictionary = unpacked.get("sample", {})
	_assert(
		int(unpacked.get("frame", -1)) == 42
		and int(unpacked.get("unit_id", -1)) == 7
		and bool(us.get("has_aim", false))
		and bool(us.get("confirm_release", false))
		and int(us.get("skill_press", 0)) == 3
		and Vector2(us.get("aim", Vector2.ZERO)).distance_to(Vector2(0.6, -0.8)) < 1e-4,
		"NetSync binary pack_input/unpack_input roundtrip is exact"
	)

	# 2. Deterministic lockstep simulation checksum match across two independent sessions
	var s_a := MatchSession.new(ModeCatalog.MODE_EIGHT_KILL, 2026, "arc")
	var s_b := MatchSession.new(ModeCatalog.MODE_EIGHT_KILL, 2026, "arc")
	s_a.skip_countdown()
	s_b.skip_countdown()
	for i in range(60):
		var inp := {
			"has_aim": true,
			"aim": Vector2(cos(float(i) * 0.08), sin(float(i) * 0.08)).normalized(),
			"skill_press": 2 if i == 15 else 0,
			"confirm_release": i == 16,
			"cancel_aim": false,
		}
		s_a.step(1.0 / 60.0, inp)
		s_b.step(1.0 / 60.0, inp)
	var chk_a := NetSync.compute_state_checksum(s_a)
	var chk_b := NetSync.compute_state_checksum(s_b)
	_assert(chk_a != 0 and chk_a == chk_b, "NetSync deterministic state checksum matches identically across two seeded runs")


func _count_meshes(node: Node) -> int:
	var c := 1 if node is MeshInstance3D else 0
	for ch in node.get_children():
		c += _count_meshes(ch)
	return c


func _find_enhanced_glb_mat(node: Node) -> StandardMaterial3D:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var sm := mi.get_surface_override_material(0) as StandardMaterial3D
			if sm != null and sm.normal_enabled and sm.normal_texture != null and sm.next_pass != null:
				return sm
	for ch in node.get_children():
		var found := _find_enhanced_glb_mat(ch)
		if found != null:
			return found
	return null


func _test_all_10_hero_3d_rigs() -> void:
	# Verify BattleMaterials procedural normal maps & cel-shaded ink outline shader
	for kind in ["metal", "cloth", "organic", "wood", "stone", "turf"]:
		var ntex := BattleMaterials.get_detail_normal(kind)
		_assert(ntex != null and ntex.as_normal_map, "BattleMaterials generates seamless procedural normal map '%s'" % kind)
	var outline_m := BattleMaterials.get_ink_outline_mat()
	_assert(outline_m != null and outline_m.shader != null, "3D cel-shaded ink outline ShaderMaterial compiles cleanly")
	var sample_mat := KnightMountBuilder.make_mat(Color(0.8, 0.2, 0.2))
	_assert(sample_mat.next_pass == outline_m and sample_mat.diffuse_mode == BaseMaterial3D.DIFFUSE_TOON, "Hero PBR materials apply DIFFUSE_TOON + inverted-hull ink outline")

	for hid in HeroCatalog.HERO_IDS:
		var b := KnightBody.create(10, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, hid)
		b.vel = Vector2(7.5, 0.0)
		b.turn_lean = 0.35
		var rig := Knight3D.new()
		rig.setup(b)
		for _i in range(10):
			rig.sync_from_body(b, 1.0 / 60.0)
		var mesh_cnt := _count_meshes(rig)
		_assert(rig.uses_blender_glb, "Hero '%s' loads sculpted Blender 4.0 GLB model" % hid)
		var enh_mat := _find_enhanced_glb_mat(rig._horse_root)
		_assert(
			enh_mat != null
			and enh_mat.diffuse_mode == BaseMaterial3D.DIFFUSE_TOON
			and enh_mat.next_pass == outline_m
			and rig._barding_mats.size() == 1
			and rig._weapon_tip_mats.size() == 1,
			"Hero '%s' GLB applies BattleMaterials micro-detail normal map, toon shading, ink outline, and single-slot barding/weapon hooks" % hid
		)
		_assert(
			mesh_cnt >= 20
			and rig._leg_fl != null
			and rig._neck_pivot != null
			and rig._tail_pivot != null
			and rig._lance_pivot != null,
			"Hero 3D rig '%s' builds detailed articulated mount+rider+weapon (%d batched meshes)" % [hid, mesh_cnt]
		)
		if hid == "chain" or hid == "gale":
			_assert(rig._wing_l != null and rig._wing_r != null and absf(rig._wing_l.rotation.x) > 0.01, "Winged hero '%s' animates articulated wings" % hid)
		if hid == "prism" or hid == "gale" or hid == "ring":
			_assert(rig._ornament_spin != null, "Hero '%s' includes spinning 3D signature ornament" % hid)
		if hid != "nail" and hid != "well":
			_assert(rig._cape_pivot != null and rig._cape_pivot.rotation.z < -0.1, "Hero '%s' animates fluttering cape/scarf" % hid)
		rig.free()

	# Verify P1 GPU material sharing across two knights of the same hero (static armor shared, dynamic barding unique)
	var b_a := KnightBody.create(11, "red", 1, true, Vector2(12.0, 10.0), Vector2.RIGHT, "hook")
	var b_b := KnightBody.create(12, "blue", 1, false, Vector2(22.0, 10.0), Vector2.LEFT, "hook")
	var rig_a := Knight3D.new()
	var rig_b := Knight3D.new()
	rig_a.setup(b_a)
	rig_b.setup(b_b)
	var mat_a := _find_enhanced_glb_mat(rig_a._horse_root)
	var mat_b := _find_enhanced_glb_mat(rig_b._horse_root)
	_assert(
		mat_a != null and mat_a == mat_b and rig_a._barding_mats[0] != rig_b._barding_mats[0],
		"BattleMaterials shares static hero materials across knights while keeping per-knight barding independent"
	)
	var cstats := BattleMaterials.get_cache_stats()
	_assert(
		int(cstats["shared_hits"]) >= 80 and float(cstats["hit_ratio"]) >= 0.35 and int(cstats["outlines_skipped"]) > 0,
		"BattleMaterials cache hits >=80 (ratio %.0f%%) and selective outlines skip tiny detail passes" % (float(cstats["hit_ratio"]) * 100.0)
	)
	rig_a.free()
	rig_b.free()

	# Verify all 11 PvE chapter stories, unique Ch1 flag mechanic, Ch3 heal font, and S-grade rating
	for cid in PveCampaignMode.PVE_IDS:
		var st := PveCampaignMode.get_chapter_story(cid)
		_assert(not str(st.get("intro_line", "")).is_empty() and not str(st.get("mechanic_id", "")).is_empty(), "PvE story & mechanic defined for %s" % cid)
	var ch1 := MatchSession.new("pve_ch1", 911, "hook")
	ch1.skip_countdown()
	ch1.opening_charge_remain = 0.0
	_assert(ch1.pve_campaign.targets.size() == 3, "PvE Ch1 spawns 3 Battle Flags for flag_rally mechanic")
	ch1.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	var evs := ch1.drain_events()
	var saw_dlg := false
	for ev in evs:
		if ev.get("kind", "") == "pve_dialogue":
			saw_dlg = true
	_assert(saw_dlg, "PvE Ch1 emits opening Boss pve_dialogue event")
	_assert(PveCampaignMode.compute_grade(ch1.player_body, 30.0) == "S", "PvE S-grade awarded for fast high-HP clear")

	var ch3 := MatchSession.new("pve_ch3", 913, "chain")
	ch3.skip_countdown()
	var ch3_boss := ch3.pve_campaign.get_boss(ch3.bodies)
	ch3_boss.hp = ch3_boss.max_hp - 100.0
	var hp_pre := ch3_boss.hp
	for _i in range(30):
		ch3.step(1.0 / 60.0, {"has_aim": false, "aim": Vector2.RIGHT, "skill_press": 0, "confirm_release": false, "cancel_aim": false})
	_assert(ch3_boss.hp > hp_pre + 5.0, "PvE Ch3 heal_font regenerates Boss HP while fonts stand")

	# Verify NetSync Desktop ENet LAN host, WebSocket host/validation, and Web-runtime ENet guard
	var ns := NetSync.new()
	var err := ns.host_lan_server(24689)
	_assert(err == OK and ns.is_active and ns.is_host and ns.get_status_text().contains("24689"), "NetSync LAN host starts cleanly on port 24689")
	ns.close()
	_assert(not ns.is_active, "NetSync LAN host closes cleanly")

	var ws_err := ns.host_ws_server(24691)
	_assert(ws_err == OK and ns.is_active and ns.transport == "websocket", "NetSync WebSocket host starts cleanly on port 24691")
	ns.close()

	ns.force_web_mode = true
	_assert(ns.host_lan_server(24689) == ERR_UNAVAILABLE and ns.join_lan_server("127.0.0.1", 24689) == ERR_UNAVAILABLE, "NetSync cleanly blocks ENet UDP calls on Web runtime")
	_assert(ns.join_ws_server("http://invalid") == ERR_INVALID_PARAMETER, "NetSync validates WebSocket URL scheme (ws:// or wss://)")
	_assert(ns.get_status_text().contains("WebSocket"), "NetSync Web status text guides players to WebSocket / desktop")
	ns.close()




