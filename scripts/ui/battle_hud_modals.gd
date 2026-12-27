class_name BattleHudModals
extends Control

## In-battle modal overlays extracted from BattleHud:
## - 10-Hero Roster Picker (hotkey C / Tab)
## - 12-Mode Arena Hall Picker (hotkey M)
## - Controls & Rules Help Sheet (hotkey H / F1)
## - End-of-Match Result & Scoreboard Modal

signal hero_selected(hero_id: String)
signal mode_selected(mode_id: String)
signal restart_requested()
signal lobby_requested()

const PARCHMENT := Color(0.95, 0.90, 0.78, 0.95)
const WOOD_BORDER := Color(0.32, 0.20, 0.10, 1.0)
const INK_DARK := Color(0.18, 0.12, 0.07, 1.0)
const GOLD := Color(0.86, 0.66, 0.16, 1.0)
const RED_COL := Color(0.82, 0.20, 0.18, 1.0)

var _current_hero_id: String = "hook"
var _preview_hero_id: String = "hook"
var _active_mode_id: String = PinballConstants.MODE_EIGHT_KILL
var _tex_loader: Callable

var _hero_overlay: ColorRect
var _hero_card_styles: Dictionary = {} # hero_id -> StyleBoxFlat
var _picker_standee: TextureRect
var _picker_title_lbl: Label
var _picker_arch_lbl: Label
var _picker_bars_lbl: Label
var _picker_skills_lbl: Label

var _mode_overlay: ColorRect
var _mode_card_styles: Dictionary = {} # mode_id -> StyleBoxFlat

var _help_overlay: ColorRect
var _result_overlay: ColorRect
var _result_standee: TextureRect
var _result_title_lbl: Label
var _result_reason_lbl: Label
var _result_stats_lbl: Label


func setup(tex_loader: Callable) -> void:
	_tex_loader = tex_loader


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hero_picker_modal()
	_build_mode_picker_modal()
	_build_help_modal()
	_build_result_modal()


func _load_tex(res_path: String) -> Texture2D:
	if _tex_loader.is_valid():
		return _tex_loader.call(res_path)
	if ResourceLoader.exists(res_path):
		var res := load(res_path)
		if res is Texture2D:
			return res
	return null


func _box(bg: Color, border: Color = WOOD_BORDER, border_w: int = 2, radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _btn(label_text: String) -> Button:
	var b := Button.new()
	b.text = label_text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", INK_DARK)
	b.add_theme_color_override("font_hover_color", INK_DARK)
	b.add_theme_color_override("font_pressed_color", INK_DARK)
	b.add_theme_stylebox_override("normal", _box(PARCHMENT, WOOD_BORDER, 2, 10))
	b.add_theme_stylebox_override("hover", _box(Color(0.99, 0.95, 0.84), GOLD, 2, 10))
	b.add_theme_stylebox_override("pressed", _box(Color(0.86, 0.80, 0.66), WOOD_BORDER, 2, 10))
	return b


func set_current_hero(hero_id: String) -> void:
	_current_hero_id = hero_id
	var info := HeroCatalog.get_hero_info(hero_id)
	if _result_standee != null:
		_result_standee.texture = _load_tex(info["standee"])
	if _picker_standee != null:
		_update_hero_picker_preview(hero_id)


func toggle_hero_picker() -> bool:
	_hero_overlay.visible = not _hero_overlay.visible
	if _hero_overlay.visible:
		_mode_overlay.visible = false
		_help_overlay.visible = false
		_update_hero_picker_preview(_current_hero_id)
	return _hero_overlay.visible


func toggle_mode_picker(active_mode: String) -> bool:
	_mode_overlay.visible = not _mode_overlay.visible
	if _mode_overlay.visible:
		_hero_overlay.visible = false
		_help_overlay.visible = false
		_highlight_mode_cards(active_mode)
	return _mode_overlay.visible


func toggle_help() -> bool:
	_help_overlay.visible = not _help_overlay.visible
	if _help_overlay.visible:
		_hero_overlay.visible = false
		_mode_overlay.visible = false
	return _help_overlay.visible


func close_non_result() -> void:
	_hero_overlay.visible = false
	_mode_overlay.visible = false
	_help_overlay.visible = false


func is_any_open() -> bool:
	return _help_overlay.visible or _result_overlay.visible or _hero_overlay.visible or _mode_overlay.visible


func sync_result(session: MatchSession, in_lobby: bool) -> void:
	if session.phase == PinballConstants.PHASE_RESULT and not in_lobby:
		if not _result_overlay.visible:
			_populate_result(session)
			_result_overlay.visible = true
	else:
		_result_overlay.visible = false


func _build_hero_picker_modal() -> void:
	_hero_overlay = ColorRect.new()
	_hero_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hero_overlay.color = Color(0.05, 0.04, 0.03, 0.72)
	_hero_overlay.visible = false
	add_child(_hero_overlay)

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
	_hero_overlay.add_child(panel)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 10)
	panel.add_child(main_vb)

	var top_row := HBoxContainer.new()
	main_vb.add_child(top_row)

	var hdr := Label.new()
	hdr.text = "骑士花名册 · 全 10 英雄与四大底盘体系"
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", INK_DARK)
	top_row.add_child(hdr)

	var close_x := _btn("关闭 (Esc)")
	close_x.pressed.connect(func() -> void: _hero_overlay.visible = false)
	top_row.add_child(close_x)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	main_vb.add_child(split)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.custom_minimum_size = Vector2(360, 0)
	split.add_child(grid)

	for hid in HeroCatalog.HERO_IDS:
		var hinfo := HeroCatalog.get_hero_info(hid)
		var arch := HeroCatalog.get_archetype(hid)
		var card_btn := Button.new()
		card_btn.custom_minimum_size = Vector2(174, 82)
		card_btn.focus_mode = Control.FOCUS_NONE
		var st := _box(Color(0.98, 0.94, 0.84), WOOD_BORDER, 2, 10)
		card_btn.add_theme_stylebox_override("normal", st)
		card_btn.add_theme_stylebox_override("hover", _box(Color(1.0, 0.96, 0.86), GOLD, 2, 10))
		card_btn.add_theme_stylebox_override("pressed", st)
		_hero_card_styles[hid] = st

		var chb := HBoxContainer.new()
		chb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		chb.offset_left = 8
		chb.offset_top = 6
		chb.offset_right = -8
		chb.offset_bottom = -6
		chb.add_theme_constant_override("separation", 8)
		chb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_btn.add_child(chb)

		var av := TextureRect.new()
		av.custom_minimum_size = Vector2(58, 58)
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av.texture = _load_tex(hinfo["avatar"])
		av.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.add_child(av)

		var cvb := VBoxContainer.new()
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.add_child(cvb)

		var nlbl := Label.new()
		nlbl.text = hinfo["name"]
		nlbl.add_theme_font_size_override("font_size", 16)
		nlbl.add_theme_color_override("font_color", INK_DARK)
		nlbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(nlbl)

		var albl := Label.new()
		albl.text = "%s · HP%d" % [arch["short_label"], int(arch["max_hp"])]
		albl.add_theme_font_size_override("font_size", 11)
		albl.add_theme_color_override("font_color", Color(0.42, 0.28, 0.14))
		albl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(albl)

		var hero_key := hid
		card_btn.pressed.connect(func() -> void:
			_update_hero_picker_preview(hero_key)
		)
		grid.add_child(card_btn)

	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", _box(Color(0.98, 0.94, 0.86), WOOD_BORDER, 2, 12))
	split.add_child(detail_panel)

	var dhb := HBoxContainer.new()
	dhb.add_theme_constant_override("separation", 12)
	detail_panel.add_child(dhb)

	_picker_standee = TextureRect.new()
	_picker_standee.custom_minimum_size = Vector2(150, 340)
	_picker_standee.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picker_standee.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dhb.add_child(_picker_standee)

	var dvb := VBoxContainer.new()
	dvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dvb.add_theme_constant_override("separation", 6)
	dhb.add_child(dvb)

	_picker_title_lbl = Label.new()
	_picker_title_lbl.add_theme_font_size_override("font_size", 22)
	_picker_title_lbl.add_theme_color_override("font_color", INK_DARK)
	dvb.add_child(_picker_title_lbl)

	_picker_arch_lbl = Label.new()
	_picker_arch_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_picker_arch_lbl.add_theme_font_size_override("font_size", 12)
	_picker_arch_lbl.add_theme_color_override("font_color", Color(0.55, 0.34, 0.08))
	dvb.add_child(_picker_arch_lbl)

	_picker_bars_lbl = Label.new()
	_picker_bars_lbl.add_theme_font_size_override("font_size", 12)
	_picker_bars_lbl.add_theme_color_override("font_color", INK_DARK)
	dvb.add_child(_picker_bars_lbl)

	_picker_skills_lbl = Label.new()
	_picker_skills_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_picker_skills_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_picker_skills_lbl.add_theme_font_size_override("font_size", 11)
	_picker_skills_lbl.add_theme_color_override("font_color", INK_DARK)
	dvb.add_child(_picker_skills_lbl)

	var deploy_btn := _btn("选择此英雄立即出战")
	deploy_btn.custom_minimum_size = Vector2(0, 42)
	deploy_btn.add_theme_stylebox_override("normal", _box(Color(0.96, 0.80, 0.28), WOOD_BORDER, 2, 10))
	deploy_btn.pressed.connect(func() -> void:
		_hero_overlay.visible = false
		hero_selected.emit(_preview_hero_id)
	)
	dvb.add_child(deploy_btn)


func _update_hero_picker_preview(hero_id: String) -> void:
	_preview_hero_id = hero_id
	var info := HeroCatalog.get_hero_info(hero_id)
	var arch := HeroCatalog.get_archetype(hero_id)
	_picker_standee.texture = _load_tex(info["standee"])
	_picker_title_lbl.text = "%s · %s" % [info["title"], arch["label"]]
	_picker_arch_lbl.text = "%s\n%s" % [info["tagline"], arch["tagline"]]
	_picker_bars_lbl.text = "血量 %d  ·  极速 %.1f  ·  质量 %.2f  ·  枪CD %.2fs" % [
		int(arch["max_hp"]), float(arch["speed_cap"]), float(arch["mass"]), float(arch["spear_cd"])
	]
	var lines: PackedStringArray = []
	for s in info["skills"]:
		lines.append("[%s] %s：%s" % [s["key"], s["name"], s["desc"]])
	_picker_skills_lbl.text = "\n".join(lines)

	for hid in _hero_card_styles.keys():
		var st: StyleBoxFlat = _hero_card_styles[hid]
		if hid == hero_id:
			st.border_color = GOLD
			st.set_border_width_all(3)
			st.bg_color = Color(1.0, 0.94, 0.72)
		elif hid == _current_hero_id:
			st.border_color = RED_COL
			st.set_border_width_all(2)
			st.bg_color = Color(0.98, 0.92, 0.84)
		else:
			st.border_color = WOOD_BORDER
			st.set_border_width_all(2)
			st.bg_color = Color(0.98, 0.94, 0.84)


func _build_mode_picker_modal() -> void:
	_mode_overlay = ColorRect.new()
	_mode_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mode_overlay.color = Color(0.05, 0.04, 0.03, 0.72)
	_mode_overlay.visible = false
	add_child(_mode_overlay)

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
	_mode_overlay.add_child(panel)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 8)
	panel.add_child(main_vb)

	var top_row := HBoxContainer.new()
	main_vb.add_child(top_row)

	var hdr := Label.new()
	hdr.text = "玩法大厅 · 全 12 种 2.5D/3D 竞技与娱乐模式"
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", INK_DARK)
	top_row.add_child(hdr)

	var close_x := _btn("关闭 (Esc)")
	close_x.pressed.connect(func() -> void: _mode_overlay.visible = false)
	top_row.add_child(close_x)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	main_vb.add_child(grid)

	for mid in ModeCatalog.MODE_IDS:
		var info := ModeCatalog.get_mode_info(mid)
		var card_btn := Button.new()
		card_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card_btn.custom_minimum_size = Vector2(310, 114)
		card_btn.focus_mode = Control.FOCUS_NONE
		var st := _box(Color(0.98, 0.94, 0.84), WOOD_BORDER, 2, 12)
		card_btn.add_theme_stylebox_override("normal", st)
		card_btn.add_theme_stylebox_override("hover", _box(Color(1.0, 0.96, 0.86), GOLD, 3, 12))
		card_btn.add_theme_stylebox_override("pressed", st)
		_mode_card_styles[mid] = st

		var cvb := VBoxContainer.new()
		cvb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cvb.offset_left = 10
		cvb.offset_top = 6
		cvb.offset_right = -10
		cvb.offset_bottom = -6
		cvb.add_theme_constant_override("separation", 3)
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_btn.add_child(cvb)

		var title_row := HBoxContainer.new()
		title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(title_row)

		var nlbl := Label.new()
		nlbl.text = "%s" % info["name"]
		nlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nlbl.add_theme_font_size_override("font_size", 16)
		nlbl.add_theme_color_override("font_color", INK_DARK)
		nlbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_row.add_child(nlbl)

		var tag_lbl := Label.new()
		tag_lbl.text = "%s · %s" % [info["category"], info["players"]]
		tag_lbl.add_theme_font_size_override("font_size", 11)
		tag_lbl.add_theme_color_override("font_color", Color(0.58, 0.34, 0.06))
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_row.add_child(tag_lbl)

		var rule_lbl := Label.new()
		rule_lbl.text = info["short_rule"]
		rule_lbl.add_theme_font_size_override("font_size", 12)
		rule_lbl.add_theme_color_override("font_color", RED_COL)
		rule_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(rule_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = info["desc"]
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 11)
		desc_lbl.add_theme_color_override("font_color", Color(0.32, 0.22, 0.12))
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(desc_lbl)

		var mode_key := mid
		card_btn.pressed.connect(func() -> void:
			_mode_overlay.visible = false
			mode_selected.emit(mode_key)
		)
		grid.add_child(card_btn)


func _highlight_mode_cards(active_mode: String) -> void:
	for mid in _mode_card_styles.keys():
		var st: StyleBoxFlat = _mode_card_styles[mid]
		if mid == active_mode:
			st.border_color = GOLD
			st.set_border_width_all(3)
			st.bg_color = Color(1.0, 0.94, 0.72)
		else:
			st.border_color = WOOD_BORDER
			st.set_border_width_all(2)
			st.bg_color = Color(0.98, 0.94, 0.84)


func _build_help_modal() -> void:
	_help_overlay = ColorRect.new()
	_help_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_help_overlay.color = Color(0.05, 0.04, 0.03, 0.62)
	_help_overlay.visible = false
	add_child(_help_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -330
	panel.offset_right = 330
	panel.offset_top = -245
	panel.offset_bottom = 245
	panel.add_theme_stylebox_override("panel", _box(PARCHMENT, WOOD_BORDER, 3, 14))
	_help_overlay.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "骑士冲杀 2.5D · 全 10 英雄与 12 大玩法说明"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", INK_DARK)
	vb.add_child(hdr)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", INK_DARK)
	body.text = """【骑乘与拼枪】
• 鼠标指向场地即引导战马转向与加速（直道冲锋可达极速，急转压弯会卸力掉头，撞墙后 0.3s 强拧可借力折返）。
• 只有武器尖端戳中敌方身体才触发普攻伤害；高速对冲触发「拼枪破势」，压制败方反戳伤害 ×0.5！

【全 10 位骑士与四大底盘（按 C 打开英雄花名册，或按 [ / ] 快速切换）】
• 均衡：钩刺、井绳  |  重装：钉壳、震锤  |  轻骑：闪弧、风镰  |  异能：磁环、链生、镜卫、折星

【全 12 种玩法模式（按 M 打开玩法大厅）】
• 经典竞技：八杀(2v2) · 圣坛拔河(2v2) · 破阵擂台(熔坑+战意球) · 皇家马球(3D抽射) · 三骑车轮擂(1v1×3)
• 大混战：四军争霸(2v2v2v2) · 八骑赏金(猎金金冠) · 铁骑吃鸡(破箱构筑+圆焰缩圈)
• 趣味娱乐：炙弹传劫(8骑热山芋) · 疾驰挑金环(4骑穿环) · 铁蹄狂飙(8骑3圈赛道) · 圣殿弹珠台(4骑街机Fever)

【释放方式】1-4 技能 / 5(空格) 必杀：按一次进瞄准预览，再按同键或左键确认释放，右键/Esc 取消。
【快捷键】C/Tab 选英雄 · M 选玩法 · [ / ] 切英雄 · R 重开 · V 切镜头 · Q 切画质 · F3 性能 · ? 说明"""
	vb.add_child(body)

	var close_btn := _btn("知道了")
	close_btn.custom_minimum_size = Vector2(120, 36)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func() -> void: _help_overlay.visible = false)
	vb.add_child(close_btn)


func _build_result_modal() -> void:
	_result_overlay = ColorRect.new()
	_result_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_overlay.color = Color(0.05, 0.04, 0.03, 0.68)
	_result_overlay.visible = false
	add_child(_result_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -355
	panel.offset_right = 355
	panel.offset_top = -225
	panel.offset_bottom = 225
	panel.add_theme_stylebox_override("panel", _box(PARCHMENT, GOLD, 3, 16))
	_result_overlay.add_child(panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	panel.add_child(hb)

	_result_standee = TextureRect.new()
	_result_standee.custom_minimum_size = Vector2(185, 340)
	_result_standee.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_result_standee.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hb.add_child(_result_standee)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	hb.add_child(vb)

	_result_title_lbl = Label.new()
	_result_title_lbl.text = "红方胜利!"
	_result_title_lbl.add_theme_font_size_override("font_size", 32)
	_result_title_lbl.add_theme_color_override("font_color", RED_COL)
	vb.add_child(_result_title_lbl)

	_result_reason_lbl = Label.new()
	_result_reason_lbl.text = ""
	_result_reason_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_reason_lbl.add_theme_font_size_override("font_size", 14)
	_result_reason_lbl.add_theme_color_override("font_color", INK_DARK)
	vb.add_child(_result_reason_lbl)

	_result_stats_lbl = Label.new()
	_result_stats_lbl.text = ""
	_result_stats_lbl.add_theme_font_size_override("font_size", 12)
	_result_stats_lbl.add_theme_color_override("font_color", INK_DARK)
	vb.add_child(_result_stats_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	vb.add_child(btn_row)

	var again_btn := _btn("再来一局 (R)")
	again_btn.custom_minimum_size = Vector2(128, 40)
	again_btn.pressed.connect(func() -> void: restart_requested.emit())
	btn_row.add_child(again_btn)

	var hero_sw_btn := _btn("更换英雄 (C)")
	hero_sw_btn.custom_minimum_size = Vector2(128, 40)
	hero_sw_btn.pressed.connect(func() -> void:
		_result_overlay.visible = false
		toggle_hero_picker()
	)
	btn_row.add_child(hero_sw_btn)

	var sw_btn := _btn("切换玩法 (M)")
	sw_btn.custom_minimum_size = Vector2(118, 40)
	sw_btn.pressed.connect(func() -> void:
		_result_overlay.visible = false
		toggle_mode_picker(_active_mode_id)
	)
	btn_row.add_child(sw_btn)

	var lob_btn := _btn("返回大厅 (L)")
	lob_btn.custom_minimum_size = Vector2(118, 40)
	lob_btn.add_theme_stylebox_override("normal", _box(Color(0.99, 0.88, 0.48), GOLD, 2, 10))
	lob_btn.pressed.connect(func() -> void:
		_result_overlay.visible = false
		lobby_requested.emit()
	)
	btn_row.add_child(lob_btn)


func _populate_result(session: MatchSession) -> void:
	_active_mode_id = session.mode
	if session.winner == "draw" or session.winner.is_empty():
		_result_title_lbl.text = "势均力敌 · 平局"
		_result_title_lbl.add_theme_color_override("font_color", GOLD)
	else:
		var tzh := ModeCatalog.team_zh(session.winner)
		_result_title_lbl.text = "%s方凯旋!" % tzh if session.winner == "red" else "%s方获胜" % tzh
		_result_title_lbl.add_theme_color_override("font_color", ModeCatalog.team_color(session.winner))

	_result_reason_lbl.text = session.win_reason
	var lines: PackedStringArray = []
	if session.mode == ModeCatalog.MODE_RING_TILT:
		lines.append("单位         挑环积分    穿环数    击破")
		for b in session.bodies:
			var me := "(你)" if b.is_player else "    "
			lines.append("%s%s   %d分        %d环       %d" % [
				b.label, me, session.ring_tilt.score_of(b.id), int(session.ring_tilt.ring_counts.get(b.id, 0)), b.kills
			])
	elif session.mode == ModeCatalog.MODE_ROYAL_PINBALL:
		lines.append("单位         弹珠积分    最高连击  击破")
		for b in session.bodies:
			var me := "(你)" if b.is_player else "    "
			lines.append("%s%s   %d分        %d连击     %d" % [
				b.label, me, session.royal_pinball.score_of(b.id), session.royal_pinball.combo_of(b.id), b.kills
			])
	elif session.mode == ModeCatalog.MODE_BOUNTY_8:
		lines.append("单位         赏金总额    当前星级  击破")
		for b in session.bodies:
			var me := "(你)" if b.is_player else "    "
			lines.append("%s%s   %d金        %d★        %d" % [
				b.label, me, b.bounty_gold, b.bounty_stars, b.kills
			])
	elif session.mode == ModeCatalog.MODE_IRON_ROYALE:
		lines.append("单位         名次/状态   词条数    击破")
		for b in session.bodies:
			var me := "(你)" if b.is_player else "    "
			var st: Dictionary = session.iron_royale.rider_states.get(b.id, {})
			var stat_s := "存活" if not bool(st.get("eliminated", false)) else "第%d名" % int(st.get("rank", 8))
			lines.append("%s%s   %s        %d词条     %d" % [
				b.label, me, stat_s, session.iron_royale.perk_count_of(b.id), b.kills
			])
	elif session.mode == ModeCatalog.MODE_IRON_RALLY:
		lines.append("单位         排名        当前圈数  击破")
		for b in session.bodies:
			var me := "(你)" if b.is_player else "    "
			lines.append("%s%s   第%d名      第%d圈     %d" % [
				b.label, me, session.iron_rally.rank_of(b, session.bodies), session.iron_rally.lap_of(b.id), b.kills
			])
	elif session.mode == ModeCatalog.MODE_BOMB_TAG:
		lines.append("单位         状态/名次   传弹次数  绝杀传弹")
		for b in session.bodies:
			var me := "(你)" if b.is_player else "    "
			var st: Dictionary = session.bomb_tag.rider_states.get(b.id, {})
			var stat_s := "存活" if not bool(st.get("eliminated", false)) else "第%d名" % int(st.get("rank", 8))
			lines.append("%s%s   %s        %d次       %d次" % [
				b.label, me, stat_s, int(st.get("pass_count", 0)), int(st.get("clutch_count", 0))
			])
	else:
		lines.append("单位         击破/阵亡/助攻   造成伤害")
		for b in session.bodies:
			var me := "(你)" if b.is_player else "    "
			lines.append("%s%s   %d / %d / %d         %d" % [b.label, me, b.kills, b.deaths, b.assists, int(round(b.damage_dealt))])
	_result_stats_lbl.text = "\n".join(lines)
