class_name MainLobby
extends Control

## Full Medieval Tournament Main Lobby mirroring idea9_pinball's lobbyView.ts + Godot LAN Lobby:
##   7 Tabs: 出战 (Play) | 战役 (Campaign) | 骑士团 (Knights & Tech) | 皇家马厩 (Stable) |
##           铁匠铺 (Forge) | 荣耀之路 (Glory Road & Bounties) | 局域网联机 (LAN)
## Sits over the live rotating 3D jousting arena so players see their bespoke 3D knight & mount live!

signal start_match_requested(mode_id: String, hero_id: String)
signal hero_preview_changed(hero_id: String)
signal meta_changed(toast_msg: String)
signal lan_host_requested(port: int)
signal lan_join_requested(host_ip: String, port: int)
signal ws_join_requested(ws_url: String)
signal lan_close_requested()
signal lan_start_requested(mode_id: String, hero_id: String)
signal quality_cycle_requested()
signal settings_requested()

const PARCHMENT := Color(0.95, 0.90, 0.78, 0.95)
const PARCHMENT_SOFT := Color(0.98, 0.94, 0.85, 0.96)
const WOOD_BORDER := Color(0.32, 0.20, 0.10, 1.0)
const INK_DARK := Color(0.18, 0.12, 0.07, 1.0)
const GOLD := Color(0.86, 0.66, 0.16, 1.0)
const RED_COL := Color(0.82, 0.20, 0.18, 1.0)

var meta: MetaProgression = null
var net_sync: NetSync = null
var selected_hero_id: String = "hook"
var selected_mode_id: String = ModeCatalog.MODE_EIGHT_KILL
var current_tab: String = "play"

var _rank_lbl: Label
var _gold_lbl: Label
var _quality_btn: Button
var _tab_buttons: Dictionary = {} # tab_id -> Button
var _body_host: VBoxContainer
var _lan_status_lbl: Label = null
var _tex_cache: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_shell()


func bind_context(m: MetaProgression, ns: NetSync, hero_id: String, mode_id: String) -> void:
	meta = m
	net_sync = ns
	selected_hero_id = hero_id
	if ModeCatalog.is_valid_mode(mode_id) and not ModeCatalog.is_pve_mode(mode_id):
		selected_mode_id = mode_id
	refresh()


func show_lobby(tab: String = "play") -> void:
	current_tab = tab
	visible = true
	refresh()


func hide_lobby() -> void:
	visible = false


func set_quality_label(txt: String) -> void:
	if _quality_btn != null:
		_quality_btn.text = "画质: " + txt


func _is_web_env() -> bool:
	return (net_sync != null and net_sync.is_web_mode()) or OS.has_feature("web")


func refresh() -> void:
	if _rank_lbl == null:
		return
	if meta != null:
		var rk := meta.get_rank_info()
		_rank_lbl.text = "🏆 %s (%d 奖杯)  ·  胜 %d / 场 %d" % [rk["name"], meta.trophies, meta.total_wins, meta.total_matches]
		_gold_lbl.text = "💰 %d 金币" % meta.gold
	if _tab_buttons.has("lan"):
		var lan_btn: Button = _tab_buttons["lan"]
		lan_btn.text = "🌐 在线联机 (Web)" if _is_web_env() else "🌐 局域网联机"
	for tid in _tab_buttons.keys():
		var b: Button = _tab_buttons[tid]
		var active: bool = (tid == current_tab)
		b.add_theme_stylebox_override("normal", _box(Color(0.98, 0.84, 0.36) if active else PARCHMENT, GOLD if active else WOOD_BORDER, 3 if active else 2, 10))
	_rebuild_tab_body()


func tick_lan_status() -> void:
	if visible and _lan_status_lbl != null and is_instance_valid(_lan_status_lbl) and net_sync != null:
		_lan_status_lbl.text = net_sync.get_status_text()


func _load_tex(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path]
	if ResourceLoader.exists(res_path):
		var res := load(res_path)
		if res is Texture2D:
			_tex_cache[res_path] = res
			return res
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var tex := ImageTexture.create_from_image(img)
			_tex_cache[res_path] = tex
			return tex
	return null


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


func _btn(txt: String, accent: bool = false, font_sz: int = 13) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", INK_DARK)
	b.add_theme_color_override("font_hover_color", INK_DARK)
	b.add_theme_color_override("font_pressed_color", INK_DARK)
	var bg := Color(0.98, 0.84, 0.36) if accent else PARCHMENT
	b.add_theme_stylebox_override("normal", _box(bg, GOLD if accent else WOOD_BORDER, 2, 10))
	b.add_theme_stylebox_override("hover", _box(bg.lightened(0.06), GOLD, 2, 10))
	b.add_theme_stylebox_override("pressed", _box(bg.darkened(0.08), WOOD_BORDER, 2, 10))
	return b


func _build_shell() -> void:
	# Semi-transparent warm vignette so the live rotating 3D arena shines behind the lobby!
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.07, 0.05, 0.03, 0.48)
	add_child(bg)

	var frame := PanelContainer.new()
	frame.anchor_left = 0.04
	frame.anchor_right = 0.96
	frame.anchor_top = 0.03
	frame.anchor_bottom = 0.97
	frame.offset_left = 0
	frame.offset_right = 0
	frame.offset_top = 0
	frame.offset_bottom = 0
	frame.add_theme_stylebox_override("panel", _box(Color(0.94, 0.88, 0.75, 0.90), GOLD, 3, 18))
	add_child(frame)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 8)
	frame.add_child(root_vb)

	# 1. Top Header Bar
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	root_vb.add_child(top_bar)

	var brand := Label.new()
	brand.text = "⚔ 骑士冲杀 · 2.5D/3D 皇家锦标赛"
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.add_theme_font_size_override("font_size", 21)
	brand.add_theme_color_override("font_color", Color(0.42, 0.22, 0.06))
	top_bar.add_child(brand)

	_rank_lbl = Label.new()
	_rank_lbl.text = "🏆 青铜骑士"
	_rank_lbl.add_theme_font_size_override("font_size", 14)
	_rank_lbl.add_theme_color_override("font_color", INK_DARK)
	top_bar.add_child(_rank_lbl)

	var gold_pill := PanelContainer.new()
	gold_pill.add_theme_stylebox_override("panel", _box(Color(0.99, 0.92, 0.64), GOLD, 2, 12))
	top_bar.add_child(gold_pill)
	_gold_lbl = Label.new()
	_gold_lbl.text = "💰 360 金币"
	_gold_lbl.add_theme_font_size_override("font_size", 14)
	_gold_lbl.add_theme_color_override("font_color", Color(0.50, 0.30, 0.02))
	gold_pill.add_child(_gold_lbl)

	_quality_btn = _btn("画质: 中", false, 12)
	_quality_btn.pressed.connect(func() -> void: quality_cycle_requested.emit())
	top_bar.add_child(_quality_btn)

	var settings_btn := _btn("设置 (O)", false, 12)
	settings_btn.pressed.connect(func() -> void: settings_requested.emit())
	top_bar.add_child(settings_btn)

	# 2. Navigation Tab Bar (7 Tabs matching original idea9_pinball + LAN/Web)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 6)
	root_vb.add_child(nav)
	var tabs: Array[Array] = [
		["play", "⚔ 出战大厅"],
		["campaign", "🏰 骑士战役 (11关)"],
		["knights", "🛡 骑士团 & 科技树"],
		["stable", "🐎 皇家马厩"],
		["forge", "⚒ 铁匠铺"],
		["road", "🏆 荣耀与悬赏"],
		["lan", "🌐 在线联机 (Web)" if _is_web_env() else "🌐 局域网联机"],
	]
	for t in tabs:
		var tid: String = t[0]
		var tb := _btn(t[1], tid == "play", 13)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(func() -> void:
			current_tab = tid
			refresh()
		)
		nav.add_child(tb)
		_tab_buttons[tid] = tb

	# 3. Scrollable Main Tab Content Host
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vb.add_child(scroll)

	_body_host = VBoxContainer.new()
	_body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_host.add_theme_constant_override("separation", 10)
	scroll.add_child(_body_host)


func _rebuild_tab_body() -> void:
	for ch in _body_host.get_children():
		ch.queue_free()
	_lan_status_lbl = null

	match current_tab:
		"play":
			_build_play_tab()
		"campaign":
			_build_campaign_tab()
		"knights":
			_build_knights_tab()
		"stable":
			_build_stable_tab()
		"forge":
			_build_forge_tab()
		"road":
			_build_road_tab()
		"lan":
			_build_lan_tab()


func _build_play_tab() -> void:
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 12)
	_body_host.add_child(split)

	# Left: Active Hero Standee Showcase + 10-Hero Quick Strip
	var hero_card := PanelContainer.new()
	hero_card.custom_minimum_size = Vector2(410, 505)
	hero_card.add_theme_stylebox_override("panel", _box(PARCHMENT_SOFT, GOLD, 2, 14))
	split.add_child(hero_card)

	var hvb := VBoxContainer.new()
	hvb.add_theme_constant_override("separation", 6)
	hero_card.add_child(hvb)

	var hinfo := HeroCatalog.get_hero_info(selected_hero_id)
	var arch := HeroCatalog.get_archetype(selected_hero_id)

	var title := Label.new()
	title.text = "%s  ·  [%s]" % [hinfo["title"], arch["label"]]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", INK_DARK)
	hvb.add_child(title)

	var standee := TextureRect.new()
	standee.custom_minimum_size = Vector2(360, 210)
	standee.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	standee.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	standee.texture = _load_tex(hinfo["standee"])
	hvb.add_child(standee)

	var tag_lbl := Label.new()
	tag_lbl.text = str(hinfo["tagline"])
	tag_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_lbl.add_theme_font_size_override("font_size", 12)
	tag_lbl.add_theme_color_override("font_color", Color(0.45, 0.28, 0.08))
	hvb.add_child(tag_lbl)

	if meta != null:
		var bon := meta.compute_bonuses(selected_hero_id)
		var bon_lbl := Label.new()
		bon_lbl.text = "当前加成：HP +%d · 伤害 +%d%% · 极速 +%.2f · 坐骑【%s %d★】" % [
			int(round(float(bon["bonus_hp"]))),
			int(round((float(bon["dmg_mul"]) - 1.0) * 100.0)),
			float(bon["bonus_speed"]),
			str(bon["mount_name"]),
			int(bon["mount_stars"]),
		]
		bon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bon_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bon_lbl.add_theme_font_size_override("font_size", 11)
		bon_lbl.add_theme_color_override("font_color", Color(0.14, 0.44, 0.22))
		hvb.add_child(bon_lbl)

	# 10-Hero quick avatar grid (5x2)
	var strip := GridContainer.new()
	strip.columns = 5
	strip.add_theme_constant_override("h_separation", 4)
	strip.add_theme_constant_override("v_separation", 4)
	hvb.add_child(strip)
	for hid in HeroCatalog.HERO_IDS:
		var hi := HeroCatalog.get_hero_info(hid)
		var sel := (hid == selected_hero_id)
		var hb := Button.new()
		hb.focus_mode = Control.FOCUS_NONE
		hb.custom_minimum_size = Vector2(72, 62)
		hb.add_theme_stylebox_override("normal", _box(Color(1.0, 0.93, 0.66) if sel else PARCHMENT, GOLD if sel else WOOD_BORDER, 3 if sel else 1, 8))
		var iv := VBoxContainer.new()
		iv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		iv.alignment = BoxContainer.ALIGNMENT_CENTER
		iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(iv)
		var av := TextureRect.new()
		av.custom_minimum_size = Vector2(36, 36)
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av.texture = _load_tex(hi["avatar"])
		av.mouse_filter = Control.MOUSE_FILTER_IGNORE
		iv.add_child(av)
		var nl := Label.new()
		nl.text = hi["name"]
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_font_size_override("font_size", 11)
		nl.add_theme_color_override("font_color", INK_DARK)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		iv.add_child(nl)
		var pick_h := hid
		hb.pressed.connect(func() -> void:
			selected_hero_id = pick_h
			hero_preview_changed.emit(pick_h)
			refresh()
		)
		strip.add_child(hb)

	# Right: 12-Mode Selector + Big Launch CTA
	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 8)
	split.add_child(right_vb)

	var mode_panel := PanelContainer.new()
	mode_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mode_panel.add_theme_stylebox_override("panel", _box(PARCHMENT_SOFT, WOOD_BORDER, 2, 14))
	right_vb.add_child(mode_panel)

	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 6)
	mode_panel.add_child(mvb)

	var mhdr := Label.new()
	mhdr.text = "选择竞技场玩法（全 12 大模式）"
	mhdr.add_theme_font_size_override("font_size", 16)
	mhdr.add_theme_color_override("font_color", INK_DARK)
	mvb.add_child(mhdr)

	var mgrid := GridContainer.new()
	mgrid.columns = 3
	mgrid.add_theme_constant_override("h_separation", 6)
	mgrid.add_theme_constant_override("v_separation", 6)
	mvb.add_child(mgrid)

	for mid in ModeCatalog.MODE_IDS:
		var mi := ModeCatalog.get_mode_info(mid)
		var is_sel := (mid == selected_mode_id)
		var mb := _btn("%s\n%s" % [mi["name"], mi["short_rule"]], is_sel, 12)
		mb.custom_minimum_size = Vector2(215, 58)
		var pick_m := mid
		mb.pressed.connect(func() -> void:
			selected_mode_id = pick_m
			refresh()
		)
		mgrid.add_child(mb)

	var sel_mi := ModeCatalog.get_mode_info(selected_mode_id)
	var mdesc := Label.new()
	mdesc.text = "【%s · %s】%s" % [sel_mi["name"], sel_mi.get("category", "竞技"), sel_mi.get("desc", "")]
	mdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mdesc.add_theme_font_size_override("font_size", 12)
	mdesc.add_theme_color_override("font_color", Color(0.42, 0.24, 0.08))
	mvb.add_child(mdesc)

	# Bottom Big Launch Row
	var cta_row := HBoxContainer.new()
	cta_row.add_theme_constant_override("separation", 10)
	right_vb.add_child(cta_row)

	var launch_btn := _btn("⚔ 立即策马出战！（%s · %s）" % [hinfo["name"], sel_mi["name"]], true, 18)
	launch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	launch_btn.custom_minimum_size = Vector2(0, 58)
	launch_btn.add_theme_stylebox_override("normal", _box(Color(0.98, 0.78, 0.22), Color(0.55, 0.26, 0.04), 3, 14))
	launch_btn.pressed.connect(func() -> void:
		hide_lobby()
		start_match_requested.emit(selected_mode_id, selected_hero_id)
	)
	cta_row.add_child(launch_btn)

	var tut_btn := _btn("🎓 新手引导", false, 14)
	tut_btn.custom_minimum_size = Vector2(130, 58)
	tut_btn.pressed.connect(func() -> void:
		hide_lobby()
		start_match_requested.emit("pve_tutorial", selected_hero_id)
	)
	cta_row.add_child(tut_btn)


func _build_campaign_tab() -> void:
	var intro := Label.new()
	intro.text = "PvE 骑士列传战役 · 新手引导 + 全 10 章主题 Boss（每章含专属剧情对白、独特场地机制与 S/A/B 战绩评级）"
	intro.add_theme_font_size_override("font_size", 13)
	intro.add_theme_color_override("font_color", Color(0.42, 0.24, 0.08))
	_body_host.add_child(intro)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_body_host.add_child(grid)

	for cid in PveCampaignMode.PVE_IDS:
		var cfg := PveCampaignMode.get_chapter_config(cid)
		var story := PveCampaignMode.get_chapter_story(cid)
		var cleared := meta != null and bool(meta.pve_cleared.get(cid, false))
		var grade := str(meta.pve_grades.get(cid, "")) if meta != null else ""
		var boss_hinfo := HeroCatalog.get_hero_info(str(cfg.get("boss_hero", "hook")))

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _box(Color(0.92, 0.98, 0.88) if cleared else PARCHMENT_SOFT, GOLD if cleared else WOOD_BORDER, 2, 12))
		grid.add_child(card)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 4)
		card.add_child(cvb)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 8)
		cvb.add_child(top_r)

		var av := TextureRect.new()
		av.custom_minimum_size = Vector2(44, 44)
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av.texture = _load_tex(boss_hinfo["avatar"])
		top_r.add_child(av)

		var tvb := VBoxContainer.new()
		tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_r.add_child(tvb)

		var badge := ("  [★ %s级]" % grade) if not grade.is_empty() else ("  [✓ 已通关]" if cleared else "")
		var t_lbl := Label.new()
		t_lbl.text = "%s%s" % [cfg["name"], badge]
		t_lbl.add_theme_font_size_override("font_size", 13)
		t_lbl.add_theme_color_override("font_color", Color(0.14, 0.45, 0.18) if cleared else INK_DARK)
		tvb.add_child(t_lbl)

		var b_lbl := Label.new()
		b_lbl.text = "首领：%s (HP %d) · 赏金 %d金" % [cfg["boss_name"], int(cfg["boss_hp"]), int(cfg["reward_gold"])]
		b_lbl.add_theme_font_size_override("font_size", 11)
		b_lbl.add_theme_color_override("font_color", RED_COL)
		tvb.add_child(b_lbl)

		var mech_lbl := Label.new()
		mech_lbl.text = "⚡ 机制：%s" % str(story["mechanic_tag"])
		mech_lbl.add_theme_font_size_override("font_size", 11)
		mech_lbl.add_theme_color_override("font_color", Color(0.54, 0.30, 0.06))
		cvb.add_child(mech_lbl)

		var quote_lbl := Label.new()
		quote_lbl.text = "“%s”" % str(story["intro_line"])
		quote_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		quote_lbl.add_theme_font_size_override("font_size", 11)
		quote_lbl.add_theme_color_override("font_color", INK_DARK)
		cvb.add_child(quote_lbl)

		var go_btn := _btn("⚔ 出征挑战", not cleared, 12)
		var pick_c := cid
		go_btn.pressed.connect(func() -> void:
			hide_lobby()
			start_match_requested.emit(pick_c, selected_hero_id)
		)
		cvb.add_child(go_btn)


func _build_knights_tab() -> void:
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 12)
	_body_host.add_child(split)

	# Left: 10-Hero Roster Selector
	var grid := GridContainer.new()
	grid.columns = 2
	grid.custom_minimum_size = Vector2(270, 0)
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	split.add_child(grid)

	for hid in HeroCatalog.HERO_IDS:
		var hi := HeroCatalog.get_hero_info(hid)
		var arch := HeroCatalog.get_archetype(hid)
		var sel := (hid == selected_hero_id)
		var b := _btn("%s [%s]" % [hi["name"], arch["short_label"]], sel, 12)
		b.custom_minimum_size = Vector2(128, 48)
		var pick_h := hid
		b.pressed.connect(func() -> void:
			selected_hero_id = pick_h
			hero_preview_changed.emit(pick_h)
			refresh()
		)
		grid.add_child(b)

	# Right: Hero Codex (Standee + Archetype Stats + 5 Skills + Dual-Branch Tech Tree)
	var detail := PanelContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_stylebox_override("panel", _box(PARCHMENT_SOFT, GOLD, 2, 14))
	split.add_child(detail)

	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 8)
	detail.add_child(dvb)

	var hi := HeroCatalog.get_hero_info(selected_hero_id)
	var arch := HeroCatalog.get_archetype(selected_hero_id)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	dvb.add_child(top)

	var standee := TextureRect.new()
	standee.custom_minimum_size = Vector2(230, 155)
	standee.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	standee.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	standee.texture = _load_tex(hi["standee"])
	top.add_child(standee)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 4)
	top.add_child(info_vb)

	var hdr := Label.new()
	hdr.text = "%s  ·  %s" % [hi["title"], arch["label"]]
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", INK_DARK)
	info_vb.add_child(hdr)

	var lore := Label.new()
	lore.text = "%s\n底盘特性：%s" % [hi["tagline"], arch["tagline"]]
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore.add_theme_font_size_override("font_size", 12)
	lore.add_theme_color_override("font_color", Color(0.48, 0.28, 0.08))
	info_vb.add_child(lore)

	var stats := Label.new()
	stats.text = "基础生命 %d  ·  极速 %.1f  ·  质量 %.2f  ·  拼枪 CD %.2fs" % [
		int(arch["max_hp"]), float(arch["speed_cap"]), float(arch["mass"]), float(arch["spear_cd"])
	]
	stats.add_theme_font_size_override("font_size", 12)
	stats.add_theme_color_override("font_color", INK_DARK)
	info_vb.add_child(stats)

	# Dual-Branch Tech Tree Upgrades
	if meta != null:
		var tech_row := HBoxContainer.new()
		tech_row.add_theme_constant_override("separation", 8)
		info_vb.add_child(tech_row)
		for br in [
			["offense", "⚔ 锋锐科技 (+8%伤害/级)"],
			["vanguard", "🛡 铁骑科技 (+28HP/+0.3速/级)"],
		]:
			var bid: String = br[0]
			var lv := meta.get_tech_level(selected_hero_id, bid)
			var cost := MetaProgression.TECH_COSTS[lv] if lv < 3 else 0
			var txt := "%s Lv.%d/3" % [br[1], lv] + (" · 升级 %d金" % cost if lv < 3 else " [满级]")
			var tb := _btn(txt, lv < 3, 12)
			tb.disabled = lv >= 3
			tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var cap_b := bid
			tb.pressed.connect(func() -> void:
				var res := meta.upgrade_hero_tech(selected_hero_id, cap_b)
				meta_changed.emit(str(res["msg"]))
				refresh()
			)
			tech_row.add_child(tb)

	# 5-Skill Codex List with Icons
	for sk in hi["skills"]:
		var srow := HBoxContainer.new()
		srow.add_theme_constant_override("separation", 8)
		dvb.add_child(srow)
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(36, 36)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture = _load_tex(str(sk["icon"]))
		srow.add_child(ic)
		var sl := Label.new()
		sl.text = "[%s] %s：%s" % [sk["key"], sk["name"], sk["desc"]]
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.add_theme_font_size_override("font_size", 12)
		sl.add_theme_color_override("font_color", INK_DARK)
		srow.add_child(sl)


func _build_stable_tab() -> void:
	if meta == null:
		return
	var hdr := Label.new()
	hdr.text = "皇家马厩 · 招募并合成 1★~3★ 传说战马（装备非默认名驹后将实时染色局内 3D 坐骑毛色与属性）"
	hdr.add_theme_font_size_override("font_size", 13)
	hdr.add_theme_color_override("font_color", Color(0.45, 0.25, 0.08))
	_body_host.add_child(hdr)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_body_host.add_child(grid)

	for mdef in MetaProgression.MOUNT_CATALOG:
		var mid: String = mdef["id"]
		var stars := int(meta.mount_stars.get(mid, 0))
		var is_eq := meta.equipped_mount == mid
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _box(Color(1.0, 0.94, 0.72) if is_eq else PARCHMENT_SOFT, GOLD if is_eq else WOOD_BORDER, 3 if is_eq else 2, 12))
		grid.add_child(card)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 5)
		card.add_child(cvb)

		var r1 := HBoxContainer.new()
		r1.add_theme_constant_override("separation", 8)
		cvb.add_child(r1)
		var sw := ColorRect.new()
		sw.custom_minimum_size = Vector2(24, 24)
		var coat_c: Color = mdef["coat"]
		sw.color = coat_c if coat_c.a > 0.1 else Color(0.86, 0.76, 0.56)
		r1.add_child(sw)
		var nm := Label.new()
		nm.text = "%s  %s" % [mdef["name"], ("★".repeat(stars) if stars > 0 else "未拥有")]
		nm.add_theme_font_size_override("font_size", 14)
		nm.add_theme_color_override("font_color", INK_DARK)
		r1.add_child(nm)

		var ds := Label.new()
		ds.text = str(mdef["desc"])
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds.add_theme_font_size_override("font_size", 12)
		ds.add_theme_color_override("font_color", Color(0.45, 0.28, 0.10))
		cvb.add_child(ds)

		var brow := HBoxContainer.new()
		brow.add_theme_constant_override("separation", 6)
		cvb.add_child(brow)
		if stars > 0 and not is_eq:
			var eq_b := _btn("上阵", false, 12)
			var cap_m := mid
			eq_b.pressed.connect(func() -> void:
				meta.equip_mount(cap_m)
				meta_changed.emit("已换乘【%s】！" % mdef["name"])
				refresh()
			)
			brow.add_child(eq_b)
		if stars < 3:
			var base_cost := maxi(160, int(mdef["cost"]))
			var cost := int(mdef["cost"]) if stars == 0 else int(round(float(base_cost) * (1.2 if stars == 1 else 1.7)))
			var up_b := _btn(("招募 %d金" if stars == 0 else "升星 %d金") % cost, true, 12)
			up_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var cap_m2 := mid
			up_b.pressed.connect(func() -> void:
				var res := meta.buy_or_upgrade_mount(cap_m2)
				meta_changed.emit(str(res["msg"]))
				refresh()
			)
			brow.add_child(up_b)
		else:
			var mx := Label.new()
			mx.text = "✨ 3★ 满星已出战" if is_eq else "✨ 3★ 满星"
			mx.add_theme_font_size_override("font_size", 12)
			mx.add_theme_color_override("font_color", Color(0.16, 0.52, 0.20))
			brow.add_child(mx)


func _build_forge_tab() -> void:
	if meta == null:
		return
	var hdr := Label.new()
	hdr.text = "铁匠铺 · 锻造 3 件骑士神兵（普通 → 精良 → 史诗 → 传说 → 神话，永久强化所有出战英雄）"
	hdr.add_theme_font_size_override("font_size", 13)
	hdr.add_theme_color_override("font_color", Color(0.45, 0.25, 0.08))
	_body_host.add_child(hdr)

	var tier_colors: Array[Color] = [
		Color(0.62, 0.58, 0.52),
		Color(0.24, 0.72, 0.34),
		Color(0.62, 0.32, 0.90),
		Color(0.95, 0.62, 0.12),
		Color(0.96, 0.24, 0.24),
	]

	for g in MetaProgression.GEAR_SLOTS:
		var sid: String = g["id"]
		var tier := int(meta.gear_tiers.get(sid, 0))
		var qname := MetaProgression.GEAR_QUALITY_NAMES[tier]
		var qcol := tier_colors[clampi(tier, 0, tier_colors.size() - 1)]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _box(PARCHMENT_SOFT, qcol, 3, 12))
		_body_host.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var stat_str := ""
		if sid == "lance":
			stat_str = "伤害 +%d%%" % int(round(float(tier) * float(g["per_tier"]) * 100.0))
		elif sid == "armor":
			stat_str = "最大生命 +%d" % int(round(float(tier) * float(g["per_tier"])))
		else:
			stat_str = "极速 +%.2f" % (float(tier) * float(g["per_tier"]))

		var lbl := Label.new()
		lbl.text = "⚒ %s  【%s 阶】\n当前属性：%s" % [g["name"], qname, stat_str]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", INK_DARK)
		row.add_child(lbl)

		var maxed := tier >= MetaProgression.GEAR_QUALITY_NAMES.size() - 1
		var fbtn := _btn("神话满阶" if maxed else "🔥 锻造升阶 (%d金)" % MetaProgression.GEAR_COSTS[tier], not maxed, 13)
		fbtn.disabled = maxed
		fbtn.custom_minimum_size = Vector2(180, 44)
		var cap_s := sid
		fbtn.pressed.connect(func() -> void:
			var res := meta.forge_gear(cap_s)
			meta_changed.emit(str(res["msg"]))
			refresh()
		)
		row.add_child(fbtn)


func _build_road_tab() -> void:
	if meta == null:
		return
	var ladder_row := HBoxContainer.new()
	ladder_row.add_theme_constant_override("separation", 6)
	_body_host.add_child(ladder_row)

	for t in MetaProgression.RANK_TIERS:
		var reached := meta.trophies >= int(t["min"])
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_stylebox_override("panel", _box(Color(1.0, 0.94, 0.72) if reached else PARCHMENT, Color(t["color"]) if reached else WOOD_BORDER, 2, 10))
		ladder_row.add_child(box)
		var lb := Label.new()
		lb.text = "%s\n%d+ 奖杯" % [t["name"], int(t["min"])]
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.add_theme_font_size_override("font_size", 12)
		lb.add_theme_color_override("font_color", INK_DARK)
		box.add_child(lb)

	var bhdr := Label.new()
	bhdr.text = "📜 每日悬赏任务（完成任意对局自动累积进度）"
	bhdr.add_theme_font_size_override("font_size", 15)
	bhdr.add_theme_color_override("font_color", INK_DARK)
	_body_host.add_child(bhdr)

	for b in meta.bounties:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _box(PARCHMENT_SOFT, WOOD_BORDER, 2, 10))
		_body_host.add_child(card)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 10)
		card.add_child(r)

		var prog: int = int(b["progress"])
		var goal: int = int(b["goal"])
		var claimed: bool = bool(b["claimed"])
		var l := Label.new()
		l.text = "%s  （进度 %d / %d · 奖励 %d 金币）" % [b["title"], prog, goal, int(b["reward"])]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", INK_DARK)
		r.add_child(l)

		var cb := _btn("已领取" if claimed else ("🎁 领取 +%d金" % int(b["reward"]) if prog >= goal else "进行中"), prog >= goal and not claimed, 12)
		cb.disabled = claimed or prog < goal
		var bid: String = b["id"]
		cb.pressed.connect(func() -> void:
			var res := meta.claim_bounty(bid)
			meta_changed.emit(str(res["msg"]))
			refresh()
		)
		r.add_child(cb)


func _build_lan_tab() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(PARCHMENT_SOFT, GOLD, 2, 14))
	_body_host.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var is_web := _is_web_env()

	var hdr := Label.new()
	if is_web:
		hdr.text = "🌐 浏览器在线联机（WebSocket 客户端 + 24字节输入帧 + FNV-1a 确定性校验）"
	else:
		hdr.text = "🌐 局域网联机大厅（Godot ENetMultiplayerPeer + 24字节输入帧 + FNV-1a 确定性校验同步）"
	hdr.add_theme_font_size_override("font_size", 15)
	hdr.add_theme_color_override("font_color", INK_DARK)
	vb.add_child(hdr)

	_lan_status_lbl = Label.new()
	_lan_status_lbl.text = net_sync.get_status_text() if net_sync != null else "联机模块初始化中..."
	_lan_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lan_status_lbl.add_theme_font_size_override("font_size", 14)
	_lan_status_lbl.add_theme_color_override("font_color", Color(0.14, 0.44, 0.22))
	vb.add_child(_lan_status_lbl)

	if is_web:
		var notice_box := PanelContainer.new()
		notice_box.add_theme_stylebox_override("panel", _box(Color(0.99, 0.94, 0.80, 0.96), Color(0.76, 0.48, 0.14), 2, 10))
		vb.add_child(notice_box)
		var notice_lbl := Label.new()
		notice_lbl.text = "ℹ️ 浏览器沙盒安全策略不允许打开 UDP 套接字，因此「局域网 UDP 建房」仅桌面端可用。\n• 浏览器端可直接连接支持 WebSocket（wss://）的联机中继或桌面端房主。\n• 所有 12 种 PvP 人机模式、11 关 PvE 骑士战役与局外养成存档均在浏览器完整可用！"
		notice_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		notice_lbl.add_theme_font_size_override("font_size", 13)
		notice_lbl.add_theme_color_override("font_color", Color(0.36, 0.20, 0.06))
		notice_box.add_child(notice_lbl)

		var ws_row := HBoxContainer.new()
		ws_row.add_theme_constant_override("separation", 10)
		vb.add_child(ws_row)

		var ws_lbl := Label.new()
		ws_lbl.text = "WebSocket 房主地址："
		ws_lbl.add_theme_color_override("font_color", INK_DARK)
		ws_row.add_child(ws_lbl)

		var ws_edit := LineEdit.new()
		ws_edit.text = net_sync.remote_ws_url if net_sync != null else "wss://localhost:24681"
		ws_edit.placeholder_text = "wss://your-relay.example.com:24681"
		ws_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ws_edit.custom_minimum_size = Vector2(280, 36)
		ws_row.add_child(ws_edit)

		var web_btns := HBoxContainer.new()
		web_btns.add_theme_constant_override("separation", 10)
		vb.add_child(web_btns)

		var ws_join_b := _btn("🔗 连接 WebSocket 房间", true, 14)
		ws_join_b.custom_minimum_size = Vector2(220, 44)
		ws_join_b.pressed.connect(func() -> void:
			ws_join_requested.emit(ws_edit.text.strip_edges())
			tick_lan_status()
		)
		web_btns.add_child(ws_join_b)

		var ws_close_b := _btn("断开连接", false, 13)
		ws_close_b.custom_minimum_size = Vector2(120, 44)
		ws_close_b.pressed.connect(func() -> void:
			lan_close_requested.emit()
			tick_lan_status()
		)
		web_btns.add_child(ws_close_b)

		var solo_b := _btn("⚔ 返回出战大厅（单机开战）", false, 13)
		solo_b.custom_minimum_size = Vector2(220, 44)
		solo_b.pressed.connect(func() -> void:
			current_tab = "play"
			refresh()
		)
		web_btns.add_child(solo_b)
		return

	var cfg_row := HBoxContainer.new()
	cfg_row.add_theme_constant_override("separation", 10)
	vb.add_child(cfg_row)

	var ip_lbl := Label.new()
	ip_lbl.text = "房主 IP："
	ip_lbl.add_theme_color_override("font_color", INK_DARK)
	cfg_row.add_child(ip_lbl)

	var ip_edit := LineEdit.new()
	ip_edit.text = net_sync.remote_host_ip if net_sync != null else "127.0.0.1"
	ip_edit.custom_minimum_size = Vector2(180, 36)
	cfg_row.add_child(ip_edit)

	var port_lbl := Label.new()
	port_lbl.text = "端口："
	port_lbl.add_theme_color_override("font_color", INK_DARK)
	cfg_row.add_child(port_lbl)

	var port_edit := LineEdit.new()
	port_edit.text = str(net_sync.bound_port if net_sync != null else NetSync.DEFAULT_PORT)
	port_edit.custom_minimum_size = Vector2(96, 36)
	cfg_row.add_child(port_edit)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	vb.add_child(btn_row)

	var host_b := _btn("🏰 创建局域网房间 (Host)", true, 14)
	host_b.custom_minimum_size = Vector2(220, 46)
	host_b.pressed.connect(func() -> void:
		var p := int(port_edit.text.to_int())
		if p <= 0:
			p = NetSync.DEFAULT_PORT
		lan_host_requested.emit(p)
		tick_lan_status()
	)
	btn_row.add_child(host_b)

	var join_b := _btn("🔗 加入房主房间 (Join)", false, 14)
	join_b.custom_minimum_size = Vector2(210, 46)
	join_b.pressed.connect(func() -> void:
		var p := int(port_edit.text.to_int())
		if p <= 0:
			p = NetSync.DEFAULT_PORT
		lan_join_requested.emit(ip_edit.text.strip_edges(), p)
		tick_lan_status()
	)
	btn_row.add_child(join_b)

	var start_b := _btn("⚔ 开始联机对局", true, 14)
	start_b.custom_minimum_size = Vector2(170, 46)
	start_b.pressed.connect(func() -> void:
		hide_lobby()
		lan_start_requested.emit(selected_mode_id, selected_hero_id)
	)
	btn_row.add_child(start_b)

	var close_b := _btn("断开/关闭房间", false, 13)
	close_b.custom_minimum_size = Vector2(140, 46)
	close_b.pressed.connect(func() -> void:
		lan_close_requested.emit()
		tick_lan_status()
	)
	btn_row.add_child(close_b)

	var tip := Label.new()
	tip.text = "使用说明：同一局域网内一台设备点击「创建局域网房间」，另一台输入房主局域网 IP 与端口点击「加入房主房间」，双方即可通过 ENet 实时同步 24 字节确定性输入帧并校验全场 FNV-1a 状态。"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 12)
	tip.add_theme_color_override("font_color", Color(0.42, 0.26, 0.10))
	vb.add_child(tip)
