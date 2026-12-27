class_name MetaModals
extends Control

## Modular UI overlay hosting:
## 1. PvE Campaign Chapter Select Modal (Tutorial + Chapters 1-10 Boss Battles, hotkey P)
## 2. Out-of-Battle Meta Progression Hub Modal (Glory Rank & Daily Bounties, Hero Tech Tree,
##    Royal Mount Stable, Blacksmith Gear Forge, hotkey U)
## 3. Mobile / Touch Virtual Aim Joystick overlay (hotkey T)

signal pve_chapter_selected(chapter_id: String)
signal meta_updated(toast_msg: String)

const PARCHMENT := Color(0.95, 0.90, 0.78, 0.96)
const WOOD_BORDER := Color(0.32, 0.20, 0.10, 1.0)
const INK_DARK := Color(0.18, 0.12, 0.07, 1.0)
const GOLD := Color(0.86, 0.66, 0.16, 1.0)
const RED_COL := Color(0.82, 0.20, 0.18, 1.0)

var meta: MetaProgression = null
var active_hero_id: String = "hook"

var _pve_overlay: ColorRect
var _pve_grid: GridContainer

var _meta_overlay: ColorRect
var _meta_header_lbl: Label
var _meta_content: VBoxContainer
var _meta_tab: String = "glory" # "glory" | "tech" | "stable" | "forge"

# Virtual Touch Joystick state
var touch_enabled: bool = false
var touch_aim_active: bool = false
var touch_aim_dir: Vector2 = Vector2.RIGHT
var _joy_base: PanelContainer
var _joy_knob: ColorRect
var _joy_dragging: bool = false
var _joy_center: Vector2 = Vector2(72.0, 72.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_touch_joystick()
	_build_pve_modal()
	_build_meta_modal()


func bind_meta(m: MetaProgression, hero_id: String) -> void:
	meta = m
	active_hero_id = hero_id
	_rebuild_pve_cards()
	_rebuild_meta_content()


func _box(bg: Color, border: Color = WOOD_BORDER, bw: int = 2, r: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(r)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _btn(txt: String, accent: bool = false) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", INK_DARK)
	b.add_theme_color_override("font_hover_color", INK_DARK)
	b.add_theme_color_override("font_pressed_color", INK_DARK)
	var bg := Color(0.98, 0.86, 0.44) if accent else PARCHMENT
	b.add_theme_stylebox_override("normal", _box(bg, GOLD if accent else WOOD_BORDER, 2, 10))
	b.add_theme_stylebox_override("hover", _box(bg.lightened(0.06), GOLD, 2, 10))
	b.add_theme_stylebox_override("pressed", _box(bg.darkened(0.08), WOOD_BORDER, 2, 10))
	return b


func _build_pve_modal() -> void:
	_pve_overlay = ColorRect.new()
	_pve_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pve_overlay.color = Color(0.05, 0.04, 0.03, 0.74)
	_pve_overlay.visible = false
	add_child(_pve_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -520
	panel.offset_right = 520
	panel.offset_top = -290
	panel.offset_bottom = 290
	panel.add_theme_stylebox_override("panel", _box(PARCHMENT, GOLD, 3, 16))
	_pve_overlay.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	var hdr := Label.new()
	hdr.text = "PvE 骑士战役 · 新手引导 + 全 10 章 Boss 征途"
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", INK_DARK)
	top.add_child(hdr)

	var close_b := _btn("关闭 (Esc)")
	close_b.pressed.connect(func() -> void: _pve_overlay.visible = false)
	top.add_child(close_b)

	_pve_grid = GridContainer.new()
	_pve_grid.columns = 3
	_pve_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pve_grid.add_theme_constant_override("h_separation", 8)
	_pve_grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(_pve_grid)


func _rebuild_pve_cards() -> void:
	if _pve_grid == null:
		return
	for ch in _pve_grid.get_children():
		ch.queue_free()
	for cid in PveCampaignMode.PVE_IDS:
		var cfg := PveCampaignMode.get_chapter_config(cid)
		var cleared := meta != null and bool(meta.pve_cleared.get(cid, false))
		var card := Button.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(308, 114)
		card.focus_mode = Control.FOCUS_NONE
		var bg := Color(0.92, 0.98, 0.88) if cleared else Color(0.98, 0.94, 0.84)
		card.add_theme_stylebox_override("normal", _box(bg, Color(0.20, 0.72, 0.34) if cleared else WOOD_BORDER, 2, 10))
		card.add_theme_stylebox_override("hover", _box(bg.lightened(0.05), GOLD, 3, 10))
		card.add_theme_stylebox_override("pressed", _box(bg.darkened(0.06), WOOD_BORDER, 2, 10))

		var cvb := VBoxContainer.new()
		cvb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cvb.offset_left = 10
		cvb.offset_top = 6
		cvb.offset_right = -10
		cvb.offset_bottom = -6
		cvb.add_theme_constant_override("separation", 3)
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(cvb)

		var t_lbl := Label.new()
		t_lbl.text = "%s%s" % [cfg["name"], "  ✓已通关" if cleared else ""]
		t_lbl.add_theme_font_size_override("font_size", 15)
		t_lbl.add_theme_color_override("font_color", Color(0.14, 0.52, 0.22) if cleared else INK_DARK)
		t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(t_lbl)

		var sub := Label.new()
		sub.text = "Boss：%s (%d HP) · 奖 %d 金" % [cfg["boss_name"], int(cfg["boss_hp"]), int(cfg["reward_gold"])]
		sub.add_theme_font_size_override("font_size", 11)
		sub.add_theme_color_override("font_color", RED_COL)
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(sub)

		var d_lbl := Label.new()
		d_lbl.text = cfg["desc"]
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.add_theme_font_size_override("font_size", 11)
		d_lbl.add_theme_color_override("font_color", Color(0.32, 0.22, 0.12))
		d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(d_lbl)

		var key := cid
		card.pressed.connect(func() -> void:
			_pve_overlay.visible = false
			pve_chapter_selected.emit(key)
		)
		_pve_grid.add_child(card)


func _build_meta_modal() -> void:
	_meta_overlay = ColorRect.new()
	_meta_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_meta_overlay.color = Color(0.05, 0.04, 0.03, 0.74)
	_meta_overlay.visible = false
	add_child(_meta_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -460
	panel.offset_right = 460
	panel.offset_top = -275
	panel.offset_bottom = 275
	panel.add_theme_stylebox_override("panel", _box(PARCHMENT, GOLD, 3, 16))
	_meta_overlay.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	_meta_header_lbl = Label.new()
	_meta_header_lbl.text = "骑士养成大厅"
	_meta_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meta_header_lbl.add_theme_font_size_override("font_size", 19)
	_meta_header_lbl.add_theme_color_override("font_color", INK_DARK)
	top.add_child(_meta_header_lbl)

	var close_b := _btn("关闭 (Esc)")
	close_b.pressed.connect(func() -> void: _meta_overlay.visible = false)
	top.add_child(close_b)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	vb.add_child(tabs)
	for pair in [
		{"id": "glory", "name": "荣耀大道 & 悬赏"},
		{"id": "tech", "name": "英雄科技树"},
		{"id": "stable", "name": "皇家马厩 (坐骑)"},
		{"id": "forge", "name": "铁匠铺 (锻造)"},
	]:
		var tb := _btn(pair["name"], true)
		var tid: String = pair["id"]
		tb.pressed.connect(func() -> void:
			_meta_tab = tid
			_rebuild_meta_content()
		)
		tabs.add_child(tb)

	_meta_content = VBoxContainer.new()
	_meta_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_meta_content.add_theme_constant_override("separation", 8)
	vb.add_child(_meta_content)


func _rebuild_meta_content() -> void:
	if meta == null or _meta_content == null:
		return
	var rinfo := meta.get_rank_info()
	var cleared_cnt := meta.pve_cleared.size()
	_meta_header_lbl.text = "养成大厅 · 💰 %d 金币 · 🏆 %d 杯 [%s] · PvE通关 %d/11" % [
		meta.gold, meta.trophies, rinfo["name"], cleared_cnt
	]
	for ch in _meta_content.get_children():
		ch.queue_free()

	match _meta_tab:
		"glory":
			var stat_lbl := Label.new()
			stat_lbl.text = "累计对局：%d 场  ·  总胜场：%d 场  ·  累计击破：%d 骑  ·  存档自动保存至 user://save.json" % [
				meta.total_matches, meta.total_wins, meta.total_kills
			]
			stat_lbl.add_theme_font_size_override("font_size", 14)
			stat_lbl.add_theme_color_override("font_color", INK_DARK)
			_meta_content.add_child(stat_lbl)

			var b_hdr := Label.new()
			b_hdr.text = "【每日悬赏任务】"
			b_hdr.add_theme_font_size_override("font_size", 16)
			b_hdr.add_theme_color_override("font_color", RED_COL)
			_meta_content.add_child(b_hdr)

			for b in meta.bounties:
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 10)
				_meta_content.add_child(row)
				var lbl := Label.new()
				lbl.text = "%s  (%d / %d)  ·  奖励 %d 金" % [b["title"], int(b["progress"]), int(b["goal"]), int(b["reward"])]
				lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				lbl.add_theme_font_size_override("font_size", 14)
				lbl.add_theme_color_override("font_color", INK_DARK)
				row.add_child(lbl)
				var can_claim := (not bool(b["claimed"])) and int(b["progress"]) >= int(b["goal"])
				var cbtn := _btn("已领取" if bool(b["claimed"]) else ("领取 +%d金" % int(b["reward"])), can_claim)
				cbtn.disabled = not can_claim
				var bid: String = b["id"]
				cbtn.pressed.connect(func() -> void:
					var res := meta.claim_bounty(bid)
					_rebuild_meta_content()
					meta_updated.emit(res["msg"])
				)
				row.add_child(cbtn)

		"tech":
			var hinfo := HeroCatalog.get_hero_info(active_hero_id)
			var thdr := Label.new()
			thdr.text = "当前英雄【%s】双分支科技树（全部 10 位英雄各自独立养成，开战自动生效）" % hinfo["title"]
			thdr.add_theme_font_size_override("font_size", 15)
			thdr.add_theme_color_override("font_color", INK_DARK)
			_meta_content.add_child(thdr)

			for br in [
				{"id": "offense", "name": "锋芒破阵线", "desc": "每级：全技能与普攻伤害 +8%（满级 +24%）"},
				{"id": "vanguard", "name": "铁壁御马线", "desc": "每级：最大生命 +28 · 战马极速 +0.30（满级 +84HP / +0.90极速）"},
			]:
				var lv := meta.get_tech_level(active_hero_id, br["id"])
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 12)
				_meta_content.add_child(row)
				var lbl := Label.new()
				lbl.text = "%s [Lv.%d / 3]\n%s" % [br["name"], lv, br["desc"]]
				lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				lbl.add_theme_font_size_override("font_size", 14)
				lbl.add_theme_color_override("font_color", INK_DARK)
				row.add_child(lbl)
				var cost_s := "已满级" if lv >= 3 else "升级 (%d 金)" % MetaProgression.TECH_COSTS[lv]
				var ubtn := _btn(cost_s, lv < 3)
				ubtn.disabled = lv >= 3
				var br_key: String = br["id"]
				ubtn.pressed.connect(func() -> void:
					var res := meta.upgrade_hero_tech(active_hero_id, br_key)
					_rebuild_meta_content()
					meta_updated.emit(res["msg"])
				)
				row.add_child(ubtn)

		"stable":
			var shdr := Label.new()
			shdr.text = "皇家马厩 · 招募并合成 1★~3★ 名驹（换乘后 3D 战马毛色与属性立即可见！）"
			shdr.add_theme_font_size_override("font_size", 14)
			shdr.add_theme_color_override("font_color", INK_DARK)
			_meta_content.add_child(shdr)

			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 10)
			grid.add_theme_constant_override("v_separation", 8)
			_meta_content.add_child(grid)
			for m in MetaProgression.MOUNT_CATALOG:
				var mid: String = m["id"]
				var stars := int(meta.mount_stars.get(mid, 0))
				var equipped := meta.equipped_mount == mid
				var card := PanelContainer.new()
				card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				card.add_theme_stylebox_override("panel", _box(Color(1.0, 0.95, 0.78) if equipped else Color(0.98, 0.94, 0.86), GOLD if equipped else WOOD_BORDER, 2, 10))
				grid.add_child(card)
				var hb := HBoxContainer.new()
				hb.add_theme_constant_override("separation", 8)
				card.add_child(hb)
				var swatch := ColorRect.new()
				swatch.custom_minimum_size = Vector2(22, 46)
				swatch.color = m["coat"]
				hb.add_child(swatch)
				var info_l := Label.new()
				var star_s := "未拥有" if stars <= 0 else ("%d★%s" % [stars, " · 出战中" if equipped else ""])
				info_l.text = "%s [%s]\n%s" % [m["name"], star_s, m["desc"]]
				info_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				info_l.add_theme_font_size_override("font_size", 12)
				info_l.add_theme_color_override("font_color", INK_DARK)
				hb.add_child(info_l)

				var act_txt := "招募" if stars == 0 else ("升星" if stars < 3 else "出战")
				var mbtn := _btn(act_txt, not equipped)
				mbtn.pressed.connect(func() -> void:
					var res := meta.buy_or_upgrade_mount(mid)
					_rebuild_meta_content()
					meta_updated.emit(res["msg"])
				)
				hb.add_child(mbtn)

		"forge":
			var fhdr := Label.new()
			fhdr.text = "皇家铁匠铺 · 锻造三件套装备（普通 → 精良 → 史诗 → 传说 → 神话）"
			fhdr.add_theme_font_size_override("font_size", 14)
			fhdr.add_theme_color_override("font_color", INK_DARK)
			_meta_content.add_child(fhdr)

			for g in MetaProgression.GEAR_SLOTS:
				var sid: String = g["id"]
				var tier := int(meta.gear_tiers.get(sid, 0))
				var qname: String = MetaProgression.GEAR_QUALITY_NAMES[tier]
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 12)
				_meta_content.add_child(row)
				var lbl := Label.new()
				var val := float(tier) * float(g["per_tier"])
				var bonus_s := "+%d%%" % int(round(val * 100.0)) if sid == "lance" else ("+%.0f" % val if sid == "armor" else "+%.2f" % val)
				lbl.text = "%s【%s】  当前%s加成：%s" % [g["name"], qname, g["stat_label"], bonus_s]
				lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				lbl.add_theme_font_size_override("font_size", 14)
				lbl.add_theme_color_override("font_color", INK_DARK)
				row.add_child(lbl)
				var max_t := tier >= MetaProgression.GEAR_QUALITY_NAMES.size() - 1
				var fbtn := _btn("神话满阶" if max_t else "锻造 (%d 金)" % MetaProgression.GEAR_COSTS[tier], not max_t)
				fbtn.disabled = max_t
				fbtn.pressed.connect(func() -> void:
					var res := meta.forge_gear(sid)
					_rebuild_meta_content()
					meta_updated.emit(res["msg"])
				)
				row.add_child(fbtn)


func _build_touch_joystick() -> void:
	_joy_base = PanelContainer.new()
	_joy_base.anchor_left = 0.0
	_joy_base.anchor_top = 1.0
	_joy_base.anchor_bottom = 1.0
	_joy_base.offset_left = 24
	_joy_base.offset_top = -268
	_joy_base.offset_right = 168
	_joy_base.offset_bottom = -124
	_joy_base.add_theme_stylebox_override("panel", _box(Color(0.14, 0.10, 0.07, 0.56), GOLD, 2, 72))
	_joy_base.visible = false
	_joy_base.gui_input.connect(_on_joy_input)
	add_child(_joy_base)

	var inner := Control.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base.add_child(inner)

	_joy_knob = ColorRect.new()
	_joy_knob.color = Color(1.0, 0.86, 0.28, 0.88)
	_joy_knob.size = Vector2(36, 36)
	_joy_knob.position = Vector2(44, 44)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_joy_knob)


func _on_joy_input(event: InputEvent) -> void:
	if not touch_enabled:
		return
	var local_center := _joy_base.size * 0.5
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_joy_dragging = mb.pressed
			if not _joy_dragging:
				touch_aim_active = false
				_joy_knob.position = local_center - Vector2(28, 24)
			else:
				_update_joy_vec(mb.position - local_center)
	elif event is InputEventMouseMotion and _joy_dragging:
		var mm: InputEventMouseMotion = event
		_update_joy_vec(mm.position - local_center)
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		_joy_dragging = st.pressed
		if not _joy_dragging:
			touch_aim_active = false
			_joy_knob.position = local_center - Vector2(28, 24)
		else:
			_update_joy_vec(st.position - local_center)
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		_update_joy_vec(sd.position - local_center)


func _update_joy_vec(delta: Vector2) -> void:
	var max_r := 48.0
	var clamped := delta.limit_length(max_r)
	var local_center := _joy_base.size * 0.5
	_joy_knob.position = local_center + clamped - Vector2(28, 24)
	if delta.length() > 8.0:
		touch_aim_active = true
		touch_aim_dir = delta.normalized()
	else:
		touch_aim_active = false


func toggle_pve_modal() -> void:
	_pve_overlay.visible = not _pve_overlay.visible
	if _pve_overlay.visible:
		_meta_overlay.visible = false
		_rebuild_pve_cards()


func toggle_meta_modal(hero_id: String = "") -> void:
	if not hero_id.is_empty():
		active_hero_id = hero_id
	_meta_overlay.visible = not _meta_overlay.visible
	if _meta_overlay.visible:
		_pve_overlay.visible = false
		_rebuild_meta_content()


func set_touch_enabled(enabled: bool) -> void:
	touch_enabled = enabled
	if _joy_base != null:
		_joy_base.visible = touch_enabled
	if not touch_enabled:
		touch_aim_active = false
		_joy_dragging = false


func toggle_touch_joystick() -> bool:
	set_touch_enabled(not touch_enabled)
	return touch_enabled


func close_all() -> void:
	_pve_overlay.visible = false
	_meta_overlay.visible = false


func is_any_open() -> bool:
	return _pve_overlay.visible or _meta_overlay.visible
