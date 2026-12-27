extends SceneTree

## Automated headless verification entry point for Pinball Godot (Godot 4.8).
## Runs modular domain test suites under tests/suites/ and full live 3D BattleController integration.
## Run with: godot --headless --path . -s tests/run_tests.gd

const TestContext := preload("res://tests/suites/test_context.gd")
const CorePhysicsSuite := preload("res://tests/suites/test_core_physics.gd")
const HeroesSuite := preload("res://tests/suites/test_heroes.gd")
const ModesSuite := preload("res://tests/suites/test_modes.gd")
const MetaAndNetSuite := preload("res://tests/suites/test_meta_and_net.gd")
const View3DSuite := preload("res://tests/suites/test_view_3d.gd")

var _t = null
var _boot_ctrl: BattleController = null
var _boot_frames: int = 0


func _assert(cond: bool, msg: String) -> void:
	_t.check(cond, msg)


func _initialize() -> void:
	print("=== Pinball Godot 4.8 Headless Verification Suite (Modular v1.1) ===")
	_t = TestContext.new()
	CorePhysicsSuite.run(_t)
	HeroesSuite.run(_t)
	ModesSuite.run(_t)
	MetaAndNetSuite.run(_t)
	View3DSuite.run(_t)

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
			and _boot_ctrl.hud.hud_modals != null
			and _boot_ctrl.hud.main_lobby != null
			and _boot_ctrl.sfx != null
			and _boot_ctrl.camera != null
			and _boot_ctrl.meta != null
			and _boot_ctrl.net_sync != null,
			"All scene subsystems ready (including BattleHudModals, MainLobby, MetaProgression, and NetSync)"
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
		# Verify SoundSynth procedural BGM loop & hoofbeat SFX bank
		var bgm := _boot_ctrl.sfx.get_bgm_stream()
		_assert(bgm != null and bgm.loop_mode == AudioStreamWAV.LOOP_FORWARD and bgm.data.size() > 80000, "SoundSynth synthesizes seamless looping medieval tournament BGM")
		_assert(_boot_ctrl.sfx._streams.has("hoof_step") and _boot_ctrl.sfx._streams.has("ui_click"), "SoundSynth includes hoof_step and ui_click SFX streams")
		# Verify extracted BattleHudModals toggles cleanly (Hero Picker, Mode Picker, Help, Settings/Pause)
		_boot_ctrl.hud.toggle_hero_picker()
		_assert(_boot_ctrl.hud.is_modal_open(), "BattleHudModals opens Hero Roster picker cleanly")
		_boot_ctrl.hud.toggle_mode_picker()
		_assert(_boot_ctrl.hud.is_modal_open(), "BattleHudModals switches to Mode Hall picker cleanly")
		_boot_ctrl.hud.toggle_help()
		_assert(_boot_ctrl.hud.is_modal_open(), "BattleHudModals opens Help sheet cleanly")
		_assert(_boot_ctrl.toggle_settings_modal() and _boot_ctrl.is_battle_paused(), "Settings modal opens and pauses solo battle")
		_boot_ctrl.apply_setting("quick_cast", true, false)
		_boot_ctrl.apply_setting("bgm_enabled", false, false)
		_assert(_boot_ctrl._quick_cast_enabled and not _boot_ctrl.sfx.bgm_enabled, "Settings modal updates Quick-Cast and BGM state live")
		_boot_ctrl._on_settings_reset()
		_assert(not _boot_ctrl._quick_cast_enabled and _boot_ctrl.sfx.bgm_enabled, "Reset settings restores default Quick-Cast and BGM state")
		_boot_ctrl.hud.close_modals()
		_assert(not _boot_ctrl.hud.is_modal_open() and not _boot_ctrl.is_battle_paused(), "BattleHudModals closes all in-battle modals and resumes battle cleanly")
		# Verify Hitstop triggers in solo play and is bypassed when NetSync lockstep is active
		_boot_ctrl._trigger_hitstop(0.045)
		_assert(_boot_ctrl._hitstop_remain >= 0.04, "Micro-hitstop activates in solo play")
		_boot_ctrl._hitstop_remain = 0.0
		_boot_ctrl.net_sync.is_active = true
		_boot_ctrl._trigger_hitstop(0.045)
		_assert(_boot_ctrl._hitstop_remain == 0.0, "Micro-hitstop is cleanly bypassed during active NetSync lockstep")
		_boot_ctrl.net_sync.is_active = false

		_boot_ctrl.hud.show_pve_dialogue("校场总教官", "hook", "测试对白", "intro")
		_boot_ctrl.hud.show_ult_cutin("hook", "无畏冲锋")
		_assert(_boot_ctrl.hud._dialogue_panel.visible and _boot_ctrl.hud._cutin_panel.visible, "PvE Story Dialogue and Ult Cut-In banners display cleanly")
		_assert(_boot_ctrl.hud.toggle_perf_overlay() and not _boot_ctrl.hud.toggle_perf_overlay(), "F3 performance telemetry overlay toggles cleanly")
		_boot_ctrl.session.skip_countdown()
	elif _boot_frames == 6 and _boot_ctrl != null:
		_assert(_boot_ctrl.session.phase == PinballConstants.PHASE_PLAYING, "Live scene enters playing phase")
		# Verify Quick-Cast fires a skill immediately on single skill_press without second click
		_boot_ctrl.session.opening_charge_remain = 0.0
		_boot_ctrl.apply_setting("quick_cast", true, false)
		_boot_ctrl._pointer_valid = true
		_boot_ctrl._pointer_logic = _boot_ctrl.session.player_body.pos + Vector2(5.0, 0.0)
		_boot_ctrl._pending_skill_press = 1
		_boot_ctrl._physics_process(1.0 / 60.0)
		_assert(_boot_ctrl.session.player_caster.cds[0] > 0.1 or _boot_ctrl.session.player_caster.is_hard_busy(), "Quick-Cast releases Skill 1 immediately on single press")
		_boot_ctrl.apply_setting("quick_cast", false, false)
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
		print("Passed: %d | Failed: %d" % [_t.passed, _t.failures.size()])
		if not _t.failures.is_empty():
			for f in _t.failures:
				print("  [X] " + f)
			quit(1)
		else:
			print("ALL TESTS PASSED!")
			quit(0)
		return true
	return false
