class_name BattleController
extends Node3D

## Main battle scene orchestrator:
## Bridges PC mouse/keyboard input, Camera3D, MatchSession, Arena3D, Knight3D rigs,
## BattleVfx3D, BattleHud, and procedural SoundSynth.

const KNIGHT_SCENE := preload("res://scenes/world/knight_3d.tscn")

@onready var camera: Camera3D = $Camera3D
@onready var arena: Arena3D = $Arena3D
@onready var vfx: BattleVfx3D = $BattleVfx3D
@onready var knights_root: Node3D = $KnightsRoot
@onready var hud: BattleHud = $BattleHud
@onready var sfx: SoundSynth = $SoundSynth

var session: MatchSession
var _knight_views: Dictionary = {} # body_id -> Knight3D

var _angled_camera: bool = true
var _shake_remain: float = 0.0
var _shake_intensity: float = 0.0

# Queued one-shot player inputs consumed on next physics tick
var _pending_skill_press: int = 0
var _pending_confirm: bool = false
var _pending_cancel: bool = false

var _pointer_valid: bool = false
var _pointer_logic: Vector2 = PinballConstants.CONTROL_CENTER


func _ready() -> void:
	session = MatchSession.new(PinballConstants.MODE_EIGHT_KILL)
	_spawn_knight_views()
	_connect_hud()
	_apply_camera_transform(Vector3.ZERO)
	hud.set_camera_label(_angled_camera)
	hud.set_mute_label(sfx.muted)
	hud.push_toast("欢迎来到骑士冲杀 2.5D！鼠标引导冲锋，1-4 技能 / 5(空格) 必杀", BattleHud.GOLD)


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
	hud.mode_toggle_requested.connect(_toggle_mode)
	hud.camera_toggle_requested.connect(_toggle_camera)
	hud.restart_requested.connect(_restart_match)
	hud.mute_toggled.connect(func() -> void:
		sfx.muted = not sfx.muted
		hud.set_mute_label(sfx.muted)
	)
	hud.skip_countdown_requested.connect(func() -> void:
		session.skip_countdown()
	)


func _restart_match() -> void:
	vfx.clear_all()
	session.restart()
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
	vfx.clear_all()
	session.restart(next_mode)
	hud.push_toast(
		"已切换玩法：圣坛（占点拔河）" if next_mode == PinballConstants.MODE_CONTROL_POINT else "已切换玩法：八杀（先达8杀）",
		BattleHud.GOLD
	)


func _toggle_camera() -> void:
	_angled_camera = not _angled_camera
	hud.set_camera_label(_angled_camera)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev: InputEventKey = event
		if key_ev.is_action_pressed("restart_match"):
			_restart_match()
			return
		if key_ev.keycode == KEY_M:
			_toggle_mode()
			return
		if key_ev.keycode == KEY_V:
			_toggle_camera()
			return
		if key_ev.keycode == KEY_H or key_ev.keycode == KEY_F1:
			hud.toggle_help()
			return
		if key_ev.is_action_pressed("cancel_action"):
			if hud.is_modal_open():
				hud.toggle_help()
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
	_update_pointer_from_mouse()
	var aim_vec := Vector2.ZERO
	var has_aim := false
	if _pointer_valid and session.player_body.in_play:
		var delta_vec := _pointer_logic - session.player_body.pos
		if delta_vec.length_squared() > 0.04:
			aim_vec = delta_vec.normalized()
			has_aim = true

	var sample := {
		"has_aim": has_aim,
		"aim": aim_vec,
		"skill_press": _pending_skill_press,
		"confirm_release": _pending_confirm,
		"cancel_aim": _pending_cancel,
	}
	_pending_skill_press = 0
	_pending_confirm = false
	_pending_cancel = false

	session.step(delta, sample)
	_process_session_events(session.drain_events())


func _process(delta: float) -> void:
	arena.sync_state(session, delta)
	for body in session.bodies:
		var view: Knight3D = _knight_views.get(body.id)
		if view != null:
			view.sync_from_body(body, delta)

	var aim_dir := (_pointer_logic - session.player_body.pos).normalized() if (_pointer_valid and _pointer_logic.distance_squared_to(session.player_body.pos) > 0.04) else CombatDamage.spear_aim_dir(session.player_body)
	var preview := session.get_player_aim_preview(aim_dir)
	vfx.update_aim_telegraph(session.player_body, preview, _pointer_valid, _pointer_logic)
	vfx.update_active_chains(session)
	vfx.tick(session, delta)

	_update_camera_shake(delta)
	hud.sync_state(session, camera, delta)


func _add_shake(intensity: float, duration: float) -> void:
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_remain = maxf(_shake_remain, duration)


func _update_camera_shake(dt: float) -> void:
	var offset := Vector3.ZERO
	if _shake_remain > 0.0:
		_shake_remain = maxf(0.0, _shake_remain - dt)
		var mag := _shake_intensity * clampf(_shake_remain / 0.25, 0.0, 1.0)
		offset = Vector3(randf_range(-mag, mag), randf_range(-mag * 0.5, mag * 0.5), randf_range(-mag, mag))
		if _shake_remain <= 0.0:
			_shake_intensity = 0.0
	_apply_camera_transform(offset)


func _apply_camera_transform(shake_offset: Vector3) -> void:
	if camera == null:
		return
	var cx := PinballConstants.MAP_WIDTH * 0.5
	var cz := PinballConstants.MAP_HEIGHT * 0.5
	if _angled_camera:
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
					hud.spawn_float_text(wp, "破势! -%d" % int(round(dmg)), Color(1.0, 0.90, 0.24), true)
				elif dmg > 0.5:
					sfx.play("lance_hit", -7.0)
					if crit:
						_add_shake(0.24, 0.16)
					var txt := "%s -%d" % [tag, int(round(dmg))] if not tag.is_empty() else "-%d" % int(round(dmg))
					var col := Color(1.0, 0.85, 0.22) if (crit or not tag.is_empty()) else Color(1.0, 0.42, 0.24)
					hud.spawn_float_text(wp, txt, col, crit or dmg >= 30.0)
				elif absorbed > 0.5:
					sfx.play("lance_hit", -9.0)
					hud.spawn_float_text(wp, "护盾 -%d" % int(round(absorbed)), Color(0.36, 0.90, 1.0), false)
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
			"ult_wall_slam":
				sfx.play("shove_slam", -3.0)
				_add_shake(0.42, 0.24)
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
				var accent := BattleHud.RED_COL if ev["killer_team"] == "red" else BattleHud.BLUE_COL
				var extra := "（终结金冠赏金!）" if ev.get("shutdown", false) else ""
				hud.push_toast("%s 击破了 %s！%s" % [ev["killer_label"], ev["victim_label"], extra], accent)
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
