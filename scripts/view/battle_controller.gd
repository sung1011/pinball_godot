class_name BattleController
extends Node3D

## Main battle scene orchestrator:
## Bridges PC mouse/keyboard input, Camera3D, MatchSession (all 10 heroes), Arena3D,
## Knight3D rigs, BattleVfx3D, BattleHud (with 10-hero roster picker), and SoundSynth.

const KNIGHT_SCENE := preload("res://scenes/world/knight_3d.tscn")

@onready var camera: Camera3D = $Camera3D
@onready var arena: Arena3D = $Arena3D
@onready var vfx: BattleVfx3D = $BattleVfx3D
@onready var knights_root: Node3D = $KnightsRoot
@onready var hud: BattleHud = $BattleHud
@onready var sfx: SoundSynth = $SoundSynth

var session: MatchSession
var meta: MetaProgression
var net_sync: NetSync
var _knight_views: Dictionary = {} # body_id -> Knight3D

var in_lobby: bool = true
var _lobby_orbit_angle: float = 0.0
var _last_player_ult: float = 0.0

var _camera_mode: int = 0 # 0: 2.5D全景, 1: 2.5D跟随, 2: 俯视
var _angled_camera: bool = true
var _cam_follow_pos: Vector2 = PinballConstants.CONTROL_CENTER
var _shake_remain: float = 0.0
var _shake_intensity: float = 0.0
var _screen_shake_enabled: bool = true
var _hitstop_enabled: bool = true
var _quick_cast_enabled: bool = false
var _hitstop_remain: float = 0.0

var _pending_skill_press: int = 0
var _pending_confirm: bool = false
var _pending_cancel: bool = false

var _pointer_valid: bool = false
var _pointer_logic: Vector2 = PinballConstants.CONTROL_CENTER


func _ready() -> void:
	var is_headless := DisplayServer.get_name() == "headless"
	meta = MetaProgression.new(MetaProgression.DEFAULT_SAVE_PATH, not is_headless)
	if not is_headless:
		meta.load_from_disk()
	net_sync = NetSync.new()
	var init_hero := str(meta.get_setting("last_hero_id", "hook"))
	if not HeroCatalog.HERO_IDS.has(init_hero):
		init_hero = "hook"
	var init_mode := str(meta.get_setting("last_mode_id", PinballConstants.MODE_EIGHT_KILL))
	if not ModeCatalog.is_valid_mode(init_mode) or ModeCatalog.is_pve_mode(init_mode):
		init_mode = PinballConstants.MODE_EIGHT_KILL
	session = MatchSession.new(init_mode, 0, init_hero, meta)
	_cam_follow_pos = session.player_body.pos
	_spawn_knight_views()
	_connect_hud()
	if hud.meta_modals != null:
		hud.meta_modals.bind_meta(meta, session.player_hero_id)
	if hud.main_lobby != null:
		hud.main_lobby.bind_context(meta, net_sync, session.player_hero_id, session.mode)
		hud.main_lobby.show_lobby("play")
	_apply_saved_settings()
	_apply_camera_transform(Vector3.ZERO, 0.0)
	hud.refresh_hero_ui(session.player_hero_id)
	if DisplayServer.is_touchscreen_available() and hud.meta_modals != null:
		hud.meta_modals.set_touch_enabled(true)


func _spawn_knight_views() -> void:
	for child in knights_root.get_children():
		child.queue_free()
	_knight_views.clear()
	for body in session.bodies:
		var view: Knight3D = KNIGHT_SCENE.instantiate()
		knights_root.add_child(view)
		view.setup(body)
		view.sync_from_body(body, 0.0)
		_knight_views[body.id] = view


func _connect_hud() -> void:
	hud.skill_clicked.connect(func(slot: int) -> void:
		_pending_skill_press = slot
	)
	hud.cancel_clicked.connect(func() -> void:
		_pending_cancel = true
	)
	hud.hero_selected.connect(_select_hero)
	hud.mode_selected.connect(_select_mode)
	hud.mode_toggle_requested.connect(func() -> void: hud.toggle_mode_picker())
	hud.camera_toggle_requested.connect(_toggle_camera)
	hud.quality_cycle_requested.connect(cycle_quality_level)
	hud.settings_toggle_requested.connect(func() -> void: toggle_settings_modal())
	hud.setting_changed.connect(func(k: String, v: Variant) -> void: apply_setting(k, v, false))
	hud.settings_reset_requested.connect(_on_settings_reset)
	hud.restart_requested.connect(_restart_match)
	hud.lobby_requested.connect(func() -> void: open_lobby("play"))
	hud.mute_toggled.connect(func() -> void:
		apply_setting("muted", not sfx.muted, false)
	)
	hud.skip_countdown_requested.connect(func() -> void:
		session.skip_countdown()
	)
	if hud.meta_modals != null:
		hud.meta_modals.pve_chapter_selected.connect(_select_pve_chapter)
		hud.meta_modals.meta_updated.connect(_on_meta_updated)
	if hud.main_lobby != null:
		hud.main_lobby.start_match_requested.connect(start_match_from_lobby)
		hud.main_lobby.hero_preview_changed.connect(_on_lobby_hero_preview)
		hud.main_lobby.meta_changed.connect(_on_meta_updated)
		hud.main_lobby.lan_host_requested.connect(_on_lan_host)
		hud.main_lobby.lan_join_requested.connect(_on_lan_join)
		hud.main_lobby.ws_join_requested.connect(_on_ws_join)
		hud.main_lobby.lan_close_requested.connect(_on_lan_close)
		hud.main_lobby.lan_start_requested.connect(start_match_from_lobby)
		hud.main_lobby.quality_cycle_requested.connect(cycle_quality_level)
		hud.main_lobby.settings_requested.connect(func() -> void: toggle_settings_modal())


func _apply_saved_settings() -> void:
	var saved_q := int(meta.get_setting("quality_level", -1))
	var eff_q := saved_q if saved_q >= 0 else BattleMaterials.get_quality_level()
	apply_quality_level(eff_q, false, false)

	_camera_mode = clampi(int(meta.get_setting("camera_mode", 0)), 0, 2)
	_angled_camera = _camera_mode != 2
	_sync_camera_label()

	_screen_shake_enabled = bool(meta.get_setting("screen_shake", true))
	_hitstop_enabled = bool(meta.get_setting("hitstop", true))
	_quick_cast_enabled = bool(meta.get_setting("quick_cast", false))

	var is_muted := bool(meta.get_setting("muted", false))
	var bgm_on := bool(meta.get_setting("bgm_enabled", true))
	var sfx_vol := float(meta.get_setting("sfx_volume", 0.85))
	var bgm_vol := float(meta.get_setting("bgm_volume", 0.55))
	sfx.apply_audio_settings(is_muted, bgm_on, sfx_vol, bgm_vol)
	hud.set_mute_label(is_muted)


func is_battle_paused() -> bool:
	return (not in_lobby) and hud != null and hud.is_settings_open() and (net_sync == null or not net_sync.is_active)


func toggle_settings_modal() -> bool:
	if hud == null:
		return false
	sfx.play("ui_click", -8.0, 0.04)
	var net_on := net_sync != null and net_sync.is_active
	return hud.toggle_settings(meta.settings, in_lobby, net_on)


func apply_setting(key: String, value: Variant, notify: bool = true) -> void:
	meta.set_setting(key, value, true)
	match key:
		"quality_level":
			apply_quality_level(int(value), notify, false)
		"camera_mode":
			_camera_mode = clampi(int(value), 0, 2)
			_angled_camera = _camera_mode != 2
			_sync_camera_label()
		"muted", "bgm_enabled", "sfx_volume", "bgm_volume":
			sfx.apply_audio_settings(
				bool(meta.get_setting("muted", false)),
				bool(meta.get_setting("bgm_enabled", true)),
				float(meta.get_setting("sfx_volume", 0.85)),
				float(meta.get_setting("bgm_volume", 0.55))
			)
			hud.set_mute_label(sfx.muted)
		"screen_shake":
			_screen_shake_enabled = bool(value)
			if not _screen_shake_enabled:
				_shake_remain = 0.0
				_shake_intensity = 0.0
		"hitstop":
			_hitstop_enabled = bool(value)
			if not _hitstop_enabled:
				_hitstop_remain = 0.0
		"quick_cast":
			_quick_cast_enabled = bool(value)
	sfx.play("ui_click", -8.0, 0.04)
	if hud != null and hud.is_settings_open():
		hud.refresh_settings(meta.settings, in_lobby, net_sync != null and net_sync.is_active)


func _on_settings_reset() -> void:
	meta.reset_settings()
	_apply_saved_settings()
	sfx.play("ui_click", -8.0, 0.04)
	if hud != null:
		hud.refresh_settings(meta.settings, in_lobby, net_sync != null and net_sync.is_active)
		hud.push_toast("已恢复默认系统设置", BattleHud.GOLD)


func apply_quality_level(level: int, notify: bool = true, persist: bool = true) -> void:
	var lv := clampi(level, BattleMaterials.QUALITY_LOW, BattleMaterials.QUALITY_HIGH)
	BattleMaterials.set_quality_level(lv)
	if persist and meta != null:
		meta.set_setting("quality_level", lv, true)
	if arena != null:
		arena.apply_quality(lv)
	if knights_root != null:
		BattleMaterials.apply_quality_to_subtree(knights_root, lv)
	var lbl := BattleMaterials.get_quality_label(lv)
	if hud != null:
		hud.set_quality_label(lbl)
		if hud.is_settings_open():
			hud.refresh_settings(meta.settings, in_lobby, net_sync != null and net_sync.is_active)
		if notify:
			hud.push_toast("画质档位已切换为：%s" % lbl, BattleHud.GOLD)


func cycle_quality_level() -> void:
	var cur := BattleMaterials.get_quality_level()
	var nxt := (cur + 1) % 3
	apply_quality_level(nxt, true, true)


func open_lobby(tab: String = "play") -> void:
	in_lobby = true
	_hitstop_remain = 0.0
	hud.close_modals()
	if hud.main_lobby != null:
		hud.main_lobby.bind_context(meta, net_sync, session.player_hero_id, session.mode)
		hud.main_lobby.show_lobby(tab)


func start_match_from_lobby(mode_id: String, hero_id: String) -> void:
	in_lobby = false
	_hitstop_remain = 0.0
	if hud.main_lobby != null:
		hud.main_lobby.hide_lobby()
	vfx.clear_all()
	session.set_player_hero(hero_id, false)
	session.set_mode(mode_id)
	if meta != null:
		meta.set_setting("last_hero_id", session.player_hero_id, false)
		if not ModeCatalog.is_pve_mode(session.mode):
			meta.set_setting("last_mode_id", session.mode, false)
		meta._maybe_save()
	_cam_follow_pos = session.player_body.pos
	_last_player_ult = 0.0
	_spawn_knight_views()
	hud.refresh_hero_ui(session.player_hero_id)
	if hud.meta_modals != null:
		hud.meta_modals.bind_meta(meta, session.player_hero_id)
	var minfo := ModeCatalog.get_mode_info(session.mode)
	var hinfo := HeroCatalog.get_hero_info(session.player_hero_id)
	hud.push_toast("⚔ %s 出征【%s】！" % [hinfo["title"], minfo["name"]], BattleHud.GOLD)


func _on_lobby_hero_preview(hero_id: String) -> void:
	session.set_player_hero(hero_id, true)
	if meta != null:
		meta.set_setting("last_hero_id", session.player_hero_id, true)
	_spawn_knight_views()
	hud.refresh_hero_ui(session.player_hero_id)
	if hud.meta_modals != null:
		hud.meta_modals.bind_meta(meta, session.player_hero_id)


func _on_lan_host(port: int) -> void:
	var err := net_sync.host_lan_server(port)
	if err == OK:
		hud.push_toast("🌐 局域网房间已创建（端口 %d）！" % port, BattleHud.GOLD)
	elif err == ERR_UNAVAILABLE:
		hud.push_toast("浏览器环境不支持 UDP 局域网建房，请改用 WebSocket 或桌面版", BattleHud.RED_COL)
	else:
		hud.push_toast("创建局域网房间失败（错误码 %d）" % int(err), BattleHud.RED_COL)


func _on_lan_join(host_ip: String, port: int) -> void:
	var target_ip := "127.0.0.1" if host_ip.is_empty() else host_ip
	var err := net_sync.join_lan_server(target_ip, port)
	if err == OK:
		hud.push_toast("🔗 正在连接局域网房主 %s:%d ..." % [target_ip, port], BattleHud.GOLD)
	elif err == ERR_UNAVAILABLE:
		hud.push_toast("浏览器环境不支持 UDP 局域网直连，请改用 WebSocket (wss://)", BattleHud.RED_COL)
	else:
		hud.push_toast("连接房主失败（错误码 %d）" % int(err), BattleHud.RED_COL)


func _on_ws_join(ws_url: String) -> void:
	var err := net_sync.join_ws_server(ws_url)
	if err == OK:
		hud.push_toast("🔗 正在连接 WebSocket 房主 %s ..." % ws_url, BattleHud.GOLD)
	elif err == ERR_INVALID_PARAMETER:
		hud.push_toast("WebSocket 地址需以 ws:// 或 wss:// 开头", BattleHud.RED_COL)
	else:
		hud.push_toast("WebSocket 连接失败（错误码 %d）" % int(err), BattleHud.RED_COL)


func _on_lan_close() -> void:
	net_sync.close()
	hud.push_toast("已关闭联机连接，切回单机模式", BattleHud.PARCHMENT)


func _select_hero(hero_id: String) -> void:
	vfx.clear_all()
	session.set_player_hero(hero_id, true)
	if meta != null:
		meta.set_setting("last_hero_id", session.player_hero_id, true)
	_spawn_knight_views()
	hud.refresh_hero_ui(session.player_hero_id)
	if hud.meta_modals != null:
		hud.meta_modals.bind_meta(meta, session.player_hero_id)
	_pending_skill_press = 0
	_pending_confirm = false
	_pending_cancel = false
	var info := HeroCatalog.get_hero_info(session.player_hero_id)
	var arch := HeroCatalog.get_archetype(session.player_hero_id)
	hud.push_toast("已切换英雄：%s [%s]" % [info["title"], arch["label"]], BattleHud.GOLD)


func _select_mode(mode_id: String) -> void:
	in_lobby = false
	_hitstop_remain = 0.0
	if hud.main_lobby != null:
		hud.main_lobby.hide_lobby()
	vfx.clear_all()
	session.set_mode(mode_id)
	if meta != null and not ModeCatalog.is_pve_mode(session.mode):
		meta.set_setting("last_mode_id", session.mode, true)
	_cam_follow_pos = session.player_body.pos
	_last_player_ult = 0.0
	_spawn_knight_views()
	hud.refresh_hero_ui(session.player_hero_id)
	_pending_skill_press = 0
	_pending_confirm = false
	_pending_cancel = false
	var minfo := ModeCatalog.get_mode_info(session.mode)
	hud.push_toast("已切换玩法：%s（%s）" % [minfo["name"], minfo["short_rule"]], BattleHud.GOLD)


func _select_pve_chapter(chapter_id: String) -> void:
	_select_mode(chapter_id)


func _on_meta_updated(toast_msg: String) -> void:
	sfx.play("potion", -6.0, 0.05)
	if in_lobby or session.phase == PinballConstants.PHASE_COUNTDOWN:
		vfx.clear_all()
		session.restart()
		_spawn_knight_views()
		hud.push_toast(toast_msg + "（属性与外观已实时生效！）", BattleHud.GOLD)
	else:
		hud.push_toast(toast_msg + "（重开或下局即刻生效）", BattleHud.GOLD)


func _cycle_hero(dir: int) -> void:
	var next_id := session.cycle_player_hero(dir)
	if meta != null:
		meta.set_setting("last_hero_id", next_id, true)
	vfx.clear_all()
	_spawn_knight_views()
	hud.refresh_hero_ui(next_id)
	if hud.meta_modals != null:
		hud.meta_modals.bind_meta(meta, next_id)
	_pending_skill_press = 0
	_pending_confirm = false
	_pending_cancel = false
	var info := HeroCatalog.get_hero_info(next_id)
	var arch := HeroCatalog.get_archetype(next_id)
	hud.push_toast("快速换将：%s [%s]" % [info["title"], arch["label"]], BattleHud.GOLD)


func _restart_match() -> void:
	in_lobby = false
	_hitstop_remain = 0.0
	if hud.main_lobby != null:
		hud.main_lobby.hide_lobby()
	vfx.clear_all()
	session.restart()
	_cam_follow_pos = session.player_body.pos
	_last_player_ult = 0.0
	_spawn_knight_views()
	hud.refresh_hero_ui(session.player_hero_id)
	_pending_skill_press = 0
	_pending_confirm = false
	_pending_cancel = false
	hud.push_toast("对局重新开始！", BattleHud.GOLD)


func _toggle_mode() -> void:
	var next_mode := (
		PinballConstants.MODE_CONTROL_POINT
		if session.mode == PinballConstants.MODE_EIGHT_KILL
		else PinballConstants.MODE_EIGHT_KILL
	)
	_select_mode(next_mode)


func _sync_camera_label() -> void:
	var labels: Array[String] = ["2.5D全景", "2.5D跟随", "俯视"]
	hud.set_camera_mode_label(labels[_camera_mode % labels.size()])


func _toggle_camera() -> void:
	_camera_mode = (_camera_mode + 1) % 3
	_angled_camera = _camera_mode != 2
	_sync_camera_label()
	if meta != null:
		meta.set_setting("camera_mode", _camera_mode, true)
	if hud != null and hud.is_settings_open():
		hud.refresh_settings(meta.settings, in_lobby, net_sync != null and net_sync.is_active)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if sfx != null:
			sfx.ensure_bgm_playing()
		var key_ev: InputEventKey = event
		if key_ev.keycode == KEY_O or key_ev.keycode == KEY_F2:
			toggle_settings_modal()
			return
		if key_ev.keycode == KEY_C or key_ev.keycode == KEY_TAB:
			hud.toggle_hero_picker()
			return
		if key_ev.keycode == KEY_BRACKETLEFT:
			_cycle_hero(-1)
			return
		if key_ev.keycode == KEY_BRACKETRIGHT:
			_cycle_hero(1)
			return
		if key_ev.is_action_pressed("restart_match"):
			_restart_match()
			return
		if key_ev.keycode == KEY_M:
			hud.toggle_mode_picker()
			return
		if key_ev.keycode == KEY_P:
			hud.toggle_pve_modal()
			return
		if key_ev.keycode == KEY_U:
			hud.toggle_meta_modal()
			return
		if key_ev.keycode == KEY_L:
			if in_lobby:
				start_match_from_lobby(session.mode, session.player_hero_id)
			else:
				open_lobby("play")
			return
		if key_ev.keycode == KEY_T:
			if hud.meta_modals != null:
				var on := hud.meta_modals.toggle_touch_joystick()
				hud.push_toast("虚拟触控摇杆：%s" % ("已开启（左下拖拽瞄准）" if on else "已关闭"), BattleHud.GOLD)
			return
		if key_ev.keycode == KEY_V:
			_toggle_camera()
			return
		if key_ev.keycode == KEY_Q:
			cycle_quality_level()
			return
		if key_ev.keycode == KEY_F3:
			hud.toggle_perf_overlay()
			return
		if key_ev.keycode == KEY_H or key_ev.keycode == KEY_F1:
			hud.toggle_help()
			return
		if key_ev.is_action_pressed("cancel_action"):
			if hud.is_settings_open():
				hud.close_modals()
			elif in_lobby:
				start_match_from_lobby(session.mode, session.player_hero_id)
			elif hud.is_modal_open():
				hud.close_modals()
			elif session.phase == PinballConstants.PHASE_COUNTDOWN:
				session.skip_countdown()
			else:
				_pending_cancel = true
			return

		if hud.is_modal_open():
			return
		if key_ev.is_action_pressed("skill_1"):
			_pending_skill_press = 1
		elif key_ev.is_action_pressed("skill_2"):
			_pending_skill_press = 2
		elif key_ev.is_action_pressed("skill_3"):
			_pending_skill_press = 3
		elif key_ev.is_action_pressed("skill_4"):
			_pending_skill_press = 4
		elif key_ev.is_action_pressed("skill_5"):
			_pending_skill_press = 5

	elif event is InputEventMouseButton and event.pressed:
		if sfx != null:
			sfx.ensure_bgm_playing()
		if hud.is_modal_open():
			return
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if session.phase == PinballConstants.PHASE_COUNTDOWN:
				session.skip_countdown()
			else:
				_pending_confirm = true
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_pending_cancel = true


func _update_pointer_from_mouse() -> void:
	var vp := get_viewport()
	if vp == null or camera == null:
		return
	var mouse_pos := vp.get_mouse_position()
	var ray_orig := camera.project_ray_origin(mouse_pos)
	var ray_dir := camera.project_ray_normal(mouse_pos)
	var ground := Plane(Vector3.UP, 0.0)
	var hit = ground.intersects_ray(ray_orig, ray_dir)
	if hit is Vector3:
		var wp: Vector3 = hit
		_pointer_logic = Vector2(
			clampf(wp.x, -4.0, PinballConstants.MAP_WIDTH + 4.0),
			clampf(wp.z, -4.0, PinballConstants.MAP_HEIGHT + 4.0)
		)
		_pointer_valid = true


func _physics_process(delta: float) -> void:
	if in_lobby:
		if net_sync != null and net_sync.is_active:
			net_sync.poll_and_exchange(session.player_body.id, {}, session)
		return

	if is_battle_paused():
		return

	var net_active := net_sync != null and net_sync.is_active
	if not net_active and _hitstop_remain > 0.0:
		_hitstop_remain = maxf(0.0, _hitstop_remain - delta)
		return

	_update_pointer_from_mouse()
	var aim_vec := Vector2.ZERO
	var has_aim := false
	if hud.meta_modals != null and hud.meta_modals.touch_enabled and hud.meta_modals.touch_aim_active and session.player_body.in_play:
		aim_vec = hud.meta_modals.touch_aim_dir
		has_aim = true
		_pointer_logic = session.player_body.pos + aim_vec * 6.0
		_pointer_valid = true
	elif _pointer_valid and session.player_body.in_play:
		var delta_vec := _pointer_logic - session.player_body.pos
		if delta_vec.length_squared() > 0.04:
			aim_vec = delta_vec.normalized()
			has_aim = true

	var eff_confirm := _pending_confirm or (_quick_cast_enabled and _pending_skill_press > 0 and session.player_caster != null and not session.player_caster.brake_armed)
	var sample := {
		"has_aim": has_aim,
		"aim": aim_vec,
		"has_pointer": _pointer_valid,
		"pointer_pos": _pointer_logic,
		"skill_press": _pending_skill_press,
		"confirm_release": eff_confirm,
		"cancel_aim": _pending_cancel,
	}
	_pending_skill_press = 0
	_pending_confirm = false
	_pending_cancel = false

	if net_active:
		net_sync.poll_and_exchange(session.player_body.id, sample, session)

	session.step(delta, sample)
	if session.player_body != null:
		sfx.tick_hoofbeats(
			session.player_body.speed(),
			session.player_body.in_play and session.phase == PinballConstants.PHASE_PLAYING,
			session.player_body.airborne_height > 0.05,
			delta
		)
		if _last_player_ult >= 99.0 and session.player_body.ult_energy < 15.0:
			var hi := HeroCatalog.get_hero_info(session.player_hero_id)
			var sks: Array = hi.get("skills", [])
			var ult_name := str(sks[4].get("name", "必杀技")) if sks.size() >= 5 else "必杀技"
			hud.show_ult_cutin(session.player_hero_id, ult_name)
			sfx.play("bell_gong", -4.0, 0.03)
		_last_player_ult = session.player_body.ult_energy
	_process_session_events(session.drain_events())


func _process(delta: float) -> void:
	arena.sync_state(session, delta)
	for body in session.bodies:
		var view: Knight3D = _knight_views.get(body.id)
		if view != null:
			view.sync_from_body(body, delta)

	var aim_dir := (_pointer_logic - session.player_body.pos).normalized() if (_pointer_valid and _pointer_logic.distance_squared_to(session.player_body.pos) > 0.04) else CombatDamage.spear_aim_dir(session.player_body)
	var preview := session.get_player_aim_preview(aim_dir, _pointer_logic, _pointer_valid)
	vfx.update_aim_telegraph(session.player_body, preview, _pointer_valid and not in_lobby, _pointer_logic)
	vfx.update_active_chains(session)
	vfx.tick(session, delta)

	_update_camera_shake(delta)
	hud.sync_state(session, camera, delta)


func _add_shake(intensity: float, duration: float) -> void:
	if not _screen_shake_enabled:
		return
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_remain = maxf(_shake_remain, duration)


func _trigger_hitstop(duration: float) -> void:
	if not _hitstop_enabled or (net_sync != null and net_sync.is_active):
		return
	_hitstop_remain = maxf(_hitstop_remain, duration)


func _update_camera_shake(dt: float) -> void:
	var offset := Vector3.ZERO
	if _shake_remain > 0.0:
		_shake_remain = maxf(0.0, _shake_remain - dt)
		var mag := _shake_intensity * clampf(_shake_remain / 0.25, 0.0, 1.0)
		offset = Vector3(randf_range(-mag, mag), randf_range(-mag * 0.5, mag * 0.5), randf_range(-mag, mag))
		if _shake_remain <= 0.0:
			_shake_intensity = 0.0
	_apply_camera_transform(offset, dt)


func _apply_camera_transform(shake_offset: Vector3, dt: float = 0.0) -> void:
	if camera == null:
		return
	var cx := PinballConstants.MAP_WIDTH * 0.5
	var cz := PinballConstants.MAP_HEIGHT * 0.5
	if in_lobby:
		_lobby_orbit_angle += dt * 0.14
		var ox := cx + sin(_lobby_orbit_angle) * 5.2
		var oz := cz + 18.6 + cos(_lobby_orbit_angle) * 2.0
		camera.fov = 38.0
		camera.position = Vector3(ox, 20.5, oz)
		camera.look_at(Vector3(cx, 0.8, cz), Vector3.UP)
		return
	if _camera_mode == 1 and session != null and session.player_body != null:
		var target := session.player_body.pos
		if dt > 0.0:
			_cam_follow_pos = _cam_follow_pos.lerp(target, clampf(dt * 7.5, 0.0, 1.0))
		else:
			_cam_follow_pos = target
		var fx := clampf(_cam_follow_pos.x, 12.0, PinballConstants.MAP_WIDTH - 12.0)
		var fz := clampf(_cam_follow_pos.y, 5.5, PinballConstants.MAP_HEIGHT - 5.5)
		camera.fov = 39.0
		camera.position = Vector3(fx, 18.2, fz + 13.0) + shake_offset
		camera.look_at(Vector3(fx, 0.0, fz + 0.4), Vector3.UP)
	elif _camera_mode == 0:
		camera.fov = 39.0
		camera.position = Vector3(cx, 25.0, cz + 17.8) + shake_offset
		camera.look_at(Vector3(cx, 0.0, cz + 0.6), Vector3.UP)
	else:
		camera.fov = 39.0
		camera.position = Vector3(cx, 31.2, cz + 4.4) + shake_offset
		camera.look_at(Vector3(cx, 0.0, cz), Vector3.UP)


func _process_session_events(events: Array[Dictionary]) -> void:
	for ev in events:
		vfx.handle_event(ev)
		var kind: String = ev.get("kind", "")
		match kind:
			"gates_open":
				sfx.play("gates_open", -4.0, 0.02)
				hud.push_toast("战闸开启，全军冲锋！", BattleHud.GOLD)
			"hit":
				var dmg: float = float(ev.get("damage", 0.0))
				var absorbed: float = float(ev.get("shield_absorbed", 0.0))
				var joust: String = ev.get("joust_result", "")
				var crit: bool = ev.get("active_ram_crit", false)
				var tag: String = ev.get("tag", "")
				var wp := PinballConstants.logic_to_world(ev["pos"], 2.0)
				if joust == "win":
					sfx.play("joust_win", -4.0)
					_add_shake(0.32, 0.20)
					_trigger_hitstop(0.042)
					hud.spawn_float_text(wp, "破势! -%d" % int(round(dmg)), Color(1.0, 0.90, 0.24), true)
				elif dmg > 0.5:
					sfx.play("lance_hit", -7.0)
					if crit or dmg >= 35.0:
						_add_shake(0.24, 0.16)
					var txt := "%s -%d" % [tag, int(round(dmg))] if not tag.is_empty() else "-%d" % int(round(dmg))
					var col := Color(1.0, 0.85, 0.22) if (crit or not tag.is_empty()) else Color(1.0, 0.42, 0.24)
					hud.spawn_float_text(wp, txt, col, crit or dmg >= 30.0)
				elif absorbed > 0.5:
					sfx.play("lance_hit", -9.0)
					hud.spawn_float_text(wp, "护盾 -%d" % int(round(absorbed)), Color(0.36, 0.90, 1.0), false)
			"heal_pulse":
				sfx.play("potion", -8.0, 0.05)
				var amt: float = float(ev.get("amount", 0.0))
				if amt > 0.5:
					hud.spawn_float_text(PinballConstants.logic_to_world(ev["pos"], 2.1), "+%d" % int(round(amt)), Color(0.30, 0.96, 0.50), false)
			"ring_pulse":
				sfx.play("shove_slam", -9.0, 0.08)
			"skill_beam", "skill_cone":
				sfx.play("stab", -8.0, 0.08)
			"gale_catch":
				sfx.play("potion", -7.0, 0.05)
			"wall_hit":
				if float(ev.get("speed", 0.0)) > 4.2:
					sfx.play("wall_hit", -11.0)
			"hook_latch":
				sfx.play("hook_latch", -5.0)
				if ev.get("far_snipe", false):
					hud.push_toast("★ 远距神钩命中！", BattleHud.GOLD)
			"stab_thrust":
				sfx.play("stab", -7.0)
			"shove_slam":
				sfx.play("shove_slam", -4.0)
				_add_shake(0.35, 0.22)
			"brake_brand":
				sfx.play("brake_launch", -5.0)
			"ult_stomp":
				sfx.play("ult_stomp", -4.0, 0.03)
				_add_shake(0.22, 0.15)
			"ult_launch":
				sfx.play("gates_open", -3.0, 0.03)
				_add_shake(0.38, 0.25)
			"ult_cleave":
				sfx.play("joust_win", -3.0)
				_add_shake(0.45, 0.26)
				_trigger_hitstop(0.052)
			"ult_wall_slam":
				sfx.play("shove_slam", -3.0)
				_add_shake(0.42, 0.24)
				_trigger_hitstop(0.050)
			"bell_ram":
				arena.trigger_bell_ram()
				sfx.play("bell_gong", -3.0, 0.02)
				_add_shake(0.40, 0.25)
				hud.spawn_float_text(PinballConstants.logic_to_world(ev["pos"], 2.3), "撞钟寸进!", Color(1.0, 0.90, 0.25), true)
				hud.push_toast("%s 高速撞响圣坛铜钟！" % ev["label"], BattleHud.GOLD)
			"potion_grab":
				sfx.play("potion", -5.0, 0.03)
				var healed: float = float(ev.get("healed", 0.0))
				var wp := PinballConstants.logic_to_world(ev["pos"], 2.1)
				if healed > 0.5:
					hud.spawn_float_text(wp, "+%d" % int(round(healed)), Color(0.30, 0.94, 0.48), true)
				else:
					hud.spawn_float_text(wp, ev["label"], Color(1.0, 0.88, 0.30), true)
				hud.push_toast("%s 拾取【%s】" % [ev["unit_label"], ev["label"]], BattleHud.GOLD)
			"knockout":
				sfx.play("knockout", -4.0, 0.03)
				_add_shake(0.38, 0.24)
				var accent := ModeCatalog.team_color(ev.get("killer_team", "red"))
				var extra := "（终结金冠赏金!）" if ev.get("shutdown", false) else ""
				hud.push_toast("%s 击破了 %s！%s" % [ev["killer_label"], ev["victim_label"], extra], accent)
			"roster_rebuilt":
				_spawn_knight_views()
				hud.refresh_hero_ui(session.player_hero_id)
			"kof_relay":
				sfx.play("gates_open", -4.0, 0.04)
				hud.push_toast(ev.get("banner", "下一位骑士登场！"), BattleHud.GOLD)
			"pit_ko":
				sfx.play("knockout", -3.0, 0.04)
				_add_shake(0.42, 0.26)
				_trigger_hitstop(0.048)
				hud.spawn_float_text(PinballConstants.logic_to_world(ev["pos"], 2.3), "熔坑绝杀!", Color(1.0, 0.42, 0.14), true)
				hud.push_toast("🔥 %s 跌入烈焰熔坑，地形绝杀！" % ev.get("victim_label", ""), Color(1.0, 0.42, 0.14))
			"brawl_orb":
				sfx.play("potion", -6.0, 0.05)
				var is_mega: bool = ev.get("orb_kind", "spark") == "mega"
				var wp := PinballConstants.logic_to_world(ev["pos"], 2.1)
				hud.spawn_float_text(wp, "战意金球 +%d%%必杀" % int(round(float(ev.get("ult_add", 0.0)))), Color(1.0, 0.88, 0.24), is_mega)
			"polo_shot":
				sfx.play("shove_slam", -6.0, 0.06)
				_add_shake(0.22, 0.14)
				hud.spawn_float_text(PinballConstants.logic_to_world(ev["pos"], 2.0), "重炮抽射!", Color(1.0, 0.78, 0.20), false)
			"polo_goal":
				sfx.play("bell_gong", -2.0, 0.02)
				_add_shake(0.48, 0.30)
				_trigger_hitstop(0.052)
				var gteam: String = ev.get("scoring_team", "red")
				var gcol := ModeCatalog.team_color(gteam)
				var og := "（乌龙球）" if ev.get("own_goal", false) else ""
				hud.spawn_float_text(PinballConstants.logic_to_world(ev["pos"], 2.5), "GOAL! 破门!", Color(1.0, 0.92, 0.28), true)
				hud.push_toast("⚽ %s 破门得分%s！当前 %d : %d" % [
					ev.get("scorer_label", ""), og, int(ev.get("red_goals", 0)), int(ev.get("blue_goals", 0))
				], gcol)
			"bomb_ignite":
				sfx.play("ult_stomp", -5.0, 0.04)
				hud.push_toast("🔥 炙弹引燃！%s 持有炸弹！" % ev.get("label", ""), Color(1.0, 0.45, 0.12))
			"bomb_pass":
				sfx.play("brake_launch", -5.0, 0.05)
				var clutch: bool = ev.get("clutch", false)
				if clutch:
					hud.spawn_float_text(PinballConstants.logic_to_world(ev["p1"], 2.3), "绝杀传弹!", Color(1.0, 0.92, 0.24), true)
					hud.push_toast("⚡ %s 压哨甩锅给 %s！(+15必杀)" % [ev.get("from_label", ""), ev.get("to_label", "")], BattleHud.GOLD)
				else:
					hud.spawn_float_text(PinballConstants.logic_to_world(ev["p1"], 2.1), "传弹!", Color(1.0, 0.52, 0.14), false)
			"bomb_explode":
				sfx.play("knockout", -2.0, 0.02)
				_add_shake(0.50, 0.32)
				_trigger_hitstop(0.052)
				hud.spawn_float_text(PinballConstants.logic_to_world(ev["pos"], 2.4), "BOOM! 淘汰!", Color(1.0, 0.24, 0.10), true)
				hud.push_toast("💥 %s 炙弹引爆出局（第 %d 名）！" % [ev.get("victim_label", ""), int(ev.get("rank", 8))], Color(1.0, 0.32, 0.12))
			"ring_score":
				sfx.play("potion", -5.0, 0.06)
				var bull: bool = ev.get("bullseye", false)
				hud.spawn_float_text(
					PinballConstants.logic_to_world(ev["pos"], 2.2),
					ev.get("tag", "+100"),
					Color(1.0, 0.92, 0.26) if bull else Color(0.32, 0.96, 0.84),
					bull
				)
			"ring_finale":
				sfx.play("bell_gong", -3.0, 0.02)
				hud.push_toast("★ 最后 25 秒金环狂潮！场上同时刷新 6 枚金环！", BattleHud.GOLD)
			"bounty_claim":
				sfx.play("potion", -4.0, 0.04)
				var g: int = int(ev.get("gold", 100))
				var crown: bool = ev.get("crown_slay", false)
				hud.spawn_float_text(PinballConstants.logic_to_world(ev["pos"], 2.3), "+%d金!" % g, Color(1.0, 0.90, 0.24), crown)
				if crown:
					hud.push_toast("👑 %s 斩落金冠霸主 %s，独揽 +%d 赏金！" % [ev.get("killer_label", ""), ev.get("victim_label", ""), g], BattleHud.GOLD)
			"royale_crate_break":
				sfx.play("shove_slam", -7.0, 0.06)
			"royale_perk":
				sfx.play("potion", -5.0, 0.05)
				if int(ev.get("unit_id", -1)) == session.player_body.id:
					hud.spawn_float_text(PinballConstants.logic_to_world(ev["pos"], 2.2), "词条：%s" % ev.get("perk_name", ""), Color(0.32, 0.94, 1.0), true)
					hud.push_toast("✨ 获得吃鸡词条【%s】(%s)" % [ev.get("perk_name", ""), ev.get("perk_desc", "")], Color(0.32, 0.94, 1.0))
			"royale_airdrop":
				sfx.play("bell_gong", -3.0, 0.02)
				hud.push_toast("📦 传说空投补给已落入安全区中央！", BattleHud.GOLD)
			"royale_elim":
				sfx.play("knockout", -4.0, 0.03)
				hud.push_toast("☠ %s 已被淘汰（第 %d 名）！" % [ev.get("victim_label", ""), int(ev.get("rank", 8))], Color(1.0, 0.36, 0.16))
			"rally_pad":
				if int(ev.get("unit_id", -1)) == session.player_body.id:
					sfx.play("brake_launch", -6.0, 0.05)
					hud.spawn_float_text(PinballConstants.logic_to_world(ev["pos"], 2.0), "顺风提速!", Color(0.24, 0.96, 0.88), false)
			"rally_lava":
				sfx.play("ult_stomp", -6.0, 0.04)
			"rally_lap":
				if int(ev.get("unit_id", -1)) == session.player_body.id:
					sfx.play("bell_gong", -4.0, 0.02)
					hud.push_toast("🏁 进入第 %d / %d 圈！" % [int(ev.get("lap", 2)), IronRallyMode.TARGET_LAPS], BattleHud.GOLD)
			"rally_finish":
				sfx.play("bell_gong", -2.0, 0.02)
				hud.push_toast("🏆 %s 冲过终点线夺得铁蹄狂飙冠军！" % ev.get("label", ""), BattleHud.GOLD)
			"pinball_score":
				var big: bool = ev.get("big", false)
				if int(ev.get("unit_id", -1)) == session.player_body.id or big:
					sfx.play("bell_gong" if big else "potion", -5.0 if big else -9.0, 0.08)
					hud.spawn_float_text(PinballConstants.logic_to_world(ev["pos"], 2.1), ev.get("tag", "+150"), Color(1.0, 0.92, 0.26) if big else Color(0.36, 0.92, 1.0), big)
			"pinball_fever":
				sfx.play("bell_gong", -2.0, 0.02)
				_add_shake(0.35, 0.22)
				hud.push_toast("🔥 FEVER 狂热模式开启（10 秒双倍积分 + 圣箱解锁）！", BattleHud.GOLD)
			"boss_enrage":
				sfx.play("bell_gong", -2.0, 0.02)
				_add_shake(0.50, 0.34)
				_trigger_hitstop(0.055)
				hud.push_toast("🔥 首领【%s】进入狂暴二阶段！护盾+高频范围轰击！" % ev.get("boss_name", "首领"), Color(1.0, 0.30, 0.14))
			"boss_strike":
				sfx.play("shove_slam", -3.0, 0.04)
				_add_shake(0.36, 0.22)
			"pve_target_break":
				sfx.play("potion", -4.0, 0.04)
				_add_shake(0.24, 0.16)
				hud.spawn_float_text(PinballConstants.logic_to_world(ev["pos"], 2.3), "+55HP +30%必杀", Color(0.32, 0.96, 0.56), true)
				hud.push_toast("✨ 摧毁【%s】！恢复生命并充能必杀！" % ev.get("label", "目标"), BattleHud.GOLD)
			"pve_banner":
				sfx.play("bell_gong", -4.0, 0.02)
				hud.push_toast(str(ev.get("text", "")), BattleHud.GOLD)
			"pve_dialogue":
				hud.show_pve_dialogue(
					str(ev.get("speaker", "首领")),
					str(ev.get("hero_id", "hook")),
					str(ev.get("line", "")),
					str(ev.get("mood", "intro"))
				)
			"respawn":
				hud.push_toast("%s 重返战场" % ev["label"], BattleHud.PARCHMENT)
			"match_point":
				var t_name := "红方" if ev["team"] == "red" else "蓝方"
				hud.push_toast("赛点警示：%s 已达 7 杀！" % t_name, BattleHud.GOLD)
			"overtime_start":
				sfx.play("bell_gong", -3.0, 0.02)
				hud.push_toast("进入 30 秒加时赛！", BattleHud.GOLD)
			"match_end":
				sfx.play("knockout", -2.0, 0.0)
				if meta != null and session != null and session.player_body != null:
					var won := session.winner == session.player_body.team
					var pve_g := session.pve_campaign.last_grade if ModeCatalog.is_pve_mode(session.mode) and won else ""
					var rew := meta.record_match_result(session.mode, won, session.player_body.kills, pve_g)
					if hud.meta_modals != null:
						hud.meta_modals.bind_meta(meta, session.player_hero_id)
					if hud.main_lobby != null:
						hud.main_lobby.bind_context(meta, net_sync, session.player_hero_id, session.mode)
					var g_gain: int = int(rew.get("gold_gain", 0))
					var t_delta: int = int(rew.get("trophy_delta", 0))
					var first_str := " [首通赏金!]" if bool(rew.get("first_clear", false)) else ""
					var grade_str := " [%s级]" % pve_g if not pve_g.is_empty() else ""
					var t_str := ""
					if t_delta > 0:
						t_str = " · 奖杯 +%d" % t_delta
					elif t_delta < 0:
						t_str = " · 奖杯 %d" % t_delta
					hud.push_toast("🏆 结算奖励：+%d 金币%s%s%s" % [g_gain, t_str, grade_str, first_str], BattleHud.GOLD)
