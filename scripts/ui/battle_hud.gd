class_name BattleHud
extends CanvasLayer

## Medieval parchment & timber HUD for Pinball Godot (骑士冲杀 2.5D):
## - Top-center scoreboard & gold timer + Control Point tug-of-war gauge
## - Top-right utility buttons (Hero Roster Picker, Mode toggle, Camera angle, Restart, Mute, Help)
## - Bottom-left dynamic player knight card with avatar, archetype tag, HP/Shield/Gallop bars & buffs
## - Bottom-right dynamic 5 skill buttons for all 10 heroes with icons, CD masks, ult bar, tooltips & cancel button
## - Center overlays: countdown, respawn timer, toast feed, 3D-projected floating combat numbers,
##   10-hero selection roster modal (with portraits, standees, archetype stats & skill descriptions), help & result screen

signal skill_clicked(slot: int)
signal cancel_clicked()
signal hero_selected(hero_id: String)
signal mode_selected(mode_id: String)
signal mode_toggle_requested()
signal camera_toggle_requested()
signal restart_requested()
signal mute_toggled()
signal skip_countdown_requested()
signal lobby_requested()
signal quality_cycle_requested()

const PARCHMENT := Color(0.95, 0.90, 0.78, 0.95)
const WOOD_BORDER := Color(0.32, 0.20, 0.10, 1.0)
const INK_DARK := Color(0.18, 0.12, 0.07, 1.0)
const GOLD := Color(0.86, 0.66, 0.16, 1.0)
const RED_COL := Color(0.82, 0.20, 0.18, 1.0)
const BLUE_COL := Color(0.18, 0.40, 0.85, 1.0)

var _current_hero_id: String = "hook"
var _preview_hero_id: String = "hook"
var _current_mode_id: String = ModeCatalog.MODE_EIGHT_KILL

var _red_score_lbl: Label
var _blue_score_lbl: Label
var _timer_lbl: Label
var _mode_lbl: Label
var _tug_panel: PanelContainer
var _tug_red_fill: ColorRect
var _tug_blue_fill: ColorRect
var _tug_marker: ColorRect

var _hero_btn: Button
var _mode_btn: Button
var _cam_btn: Button
var _quality_btn: Button
var _mute_btn: Button

var _avatar_rect: TextureRect
var _hero_title_lbl: Label
var _hp_bar: ProgressBar
var _hp_lbl: Label
var _speed_bar: ProgressBar
var _buff_lbl: Label

var _skill_buttons: Array[Button] = []
var _skill_icons: Array[TextureRect] = []
var _skill_key_labels: Array[Label] = []
var _skill_cd_overlays: Array[ColorRect] = []
var _skill_cd_labels: Array[Label] = []
var _skill_borders: Array[StyleBoxFlat] = []
var _skill_metas: Array[Dictionary] = []
var _ult_fill_bar: ProgressBar
var _cancel_btn: Button
var _tooltip_panel: PanelContainer
var _tooltip_lbl: Label

var _countdown_panel: PanelContainer
var _countdown_lbl: Label
var _respawn_panel: PanelContainer
var _respawn_lbl: Label
var _toast_box: VBoxContainer
var _float_layer: Control

var _hero_overlay: ColorRect
var _hero_card_styles: Dictionary = {} # hero_id -> StyleBoxFlat
var _picker_standee: TextureRect
var _picker_title_lbl: Label
var _picker_arch_lbl: Label
var _picker_bars_lbl: Label
var _picker_skills_lbl: Label

var _mode_overlay: ColorRect
var _mode_card_styles: Dictionary = {} # mode_id -> StyleBoxFlat

var _boss_panel: PanelContainer
var _boss_lbl: Label
var _boss_hp_bar: ProgressBar

var _dialogue_panel: PanelContainer
var _dialogue_avatar: TextureRect
var _dialogue_speaker_lbl: Label
var _dialogue_line_lbl: Label
var _dialogue_remain: float = 0.0

var _cutin_panel: PanelContainer
var _cutin_avatar: TextureRect
var _cutin_title_lbl: Label
var _cutin_remain: float = 0.0

var _help_overlay: ColorRect
var _result_overlay: ColorRect
var _result_standee: TextureRect
var _result_title_lbl: Label
var _result_reason_lbl: Label
var _result_stats_lbl: Label
var meta_modals: MetaModals
var main_lobby: MainLobby
var _perf_panel: PanelContainer
var _perf_lbl: Label
var _perf_accum: float = 0.0

var _toasts: Array[Dictionary] = []
var _floats: Array[Dictionary] = []
var _texture_cache: Dictionary = {}


func _ready() -> void:
	layer = 10
	_build_ui()
	refresh_hero_ui("hook")


func _load_tex(res_path: String) -> Texture2D:
	if _texture_cache.has(res_path):
		return _texture_cache[res_path]
	if ResourceLoader.exists(res_path):
		var res := load(res_path)
		if res is Texture2D:
			_texture_cache[res_path] = res
			return res
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var tex := ImageTexture.create_from_image(img)
			_texture_cache[res_path] = tex
			return tex
	return null


func _make_box_style(bg: Color, border: Color = WOOD_BORDER, border_w: int = 2, radius: int = 10) -> StyleBoxFlat:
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


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_float_layer = Control.new()
	_float_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_float_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_float_layer)

	_build_top_bar(root)
	_build_hero_card(root)
	_build_skill_bar(root)
	_build_center_overlays(root)
	_build_story_and_cutin(root)
	_build_hero_picker_modal(root)
	_build_mode_picker_modal(root)
	_build_help_modal(root)
	_build_result_modal(root)
	meta_modals = MetaModals.new()
	root.add_child(meta_modals)
	main_lobby = MainLobby.new()
	main_lobby.visible = false
	root.add_child(main_lobby)

	_perf_panel = PanelContainer.new()
	_perf_panel.anchor_left = 0.0
	_perf_panel.anchor_top = 0.0
	_perf_panel.offset_left = 12
	_perf_panel.offset_top = 10
	_perf_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perf_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.08, 0.07, 0.06, 0.82), GOLD, 1, 8))
	_perf_panel.visible = false
	root.add_child(_perf_panel)

	_perf_lbl = Label.new()
	_perf_lbl.text = "FPS -- | DC --"
	_perf_lbl.add_theme_font_size_override("font_size", 12)
	_perf_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 0.78))
	_perf_panel.add_child(_perf_lbl)


func _build_top_bar(root: Control) -> void:
	var top_center := VBoxContainer.new()
	top_center.anchor_left = 0.5
	top_center.anchor_right = 0.5
	top_center.anchor_top = 0.0
	top_center.offset_left = -240
	top_center.offset_right = 240
	top_center.offset_top = 10
	top_center.offset_bottom = 128
	top_center.add_theme_constant_override("separation", 4)
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_center)

	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", _make_box_style(PARCHMENT, WOOD_BORDER, 2, 18))
	top_center.add_child(pill)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 18)
	pill.add_child(hbox)

	_red_score_lbl = Label.new()
	_red_score_lbl.text = "红 0"
	_red_score_lbl.add_theme_font_size_override("font_size", 20)
	_red_score_lbl.add_theme_color_override("font_color", RED_COL)
	hbox.add_child(_red_score_lbl)

	var mid_box := VBoxContainer.new()
	mid_box.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_box.add_theme_constant_override("separation", 0)
	hbox.add_child(mid_box)

	_timer_lbl = Label.new()
	_timer_lbl.text = "04:00"
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_lbl.add_theme_font_size_override("font_size", 22)
	_timer_lbl.add_theme_color_override("font_color", Color(0.68, 0.46, 0.04))
	mid_box.add_child(_timer_lbl)

	_mode_lbl = Label.new()
	_mode_lbl.text = "八杀 · 先达8杀胜"
	_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_lbl.add_theme_font_size_override("font_size", 11)
	_mode_lbl.add_theme_color_override("font_color", INK_DARK)
	mid_box.add_child(_mode_lbl)

	_blue_score_lbl = Label.new()
	_blue_score_lbl.text = "0 蓝"
	_blue_score_lbl.add_theme_font_size_override("font_size", 20)
	_blue_score_lbl.add_theme_color_override("font_color", BLUE_COL)
	hbox.add_child(_blue_score_lbl)

	_tug_panel = PanelContainer.new()
	_tug_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.20, 0.14, 0.08, 0.88), WOOD_BORDER, 2, 8))
	_tug_panel.custom_minimum_size = Vector2(320, 18)
	_tug_panel.visible = false
	top_center.add_child(_tug_panel)

	var tug_track := Control.new()
	tug_track.custom_minimum_size = Vector2(300, 8)
	_tug_panel.add_child(tug_track)

	_tug_red_fill = ColorRect.new()
	_tug_red_fill.color = RED_COL
	_tug_red_fill.anchor_left = 0.5
	_tug_red_fill.anchor_right = 0.5
	_tug_red_fill.anchor_top = 0.0
	_tug_red_fill.anchor_bottom = 1.0
	tug_track.add_child(_tug_red_fill)

	_tug_blue_fill = ColorRect.new()
	_tug_blue_fill.color = BLUE_COL
	_tug_blue_fill.anchor_left = 0.5
	_tug_blue_fill.anchor_right = 0.5
	_tug_blue_fill.anchor_top = 0.0
	_tug_blue_fill.anchor_bottom = 1.0
	tug_track.add_child(_tug_blue_fill)

	_tug_marker = ColorRect.new()
	_tug_marker.color = Color(1.0, 0.90, 0.35)
	_tug_marker.anchor_left = 0.5
	_tug_marker.anchor_right = 0.5
	_tug_marker.anchor_top = 0.0
	_tug_marker.anchor_bottom = 1.0
	_tug_marker.offset_left = -3
	_tug_marker.offset_right = 3
	tug_track.add_child(_tug_marker)

	# PvE Boss Health Bar
	_boss_panel = PanelContainer.new()
	_boss_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.18, 0.08, 0.10, 0.90), GOLD, 2, 10))
	_boss_panel.visible = false
	top_center.add_child(_boss_panel)
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 2)
	_boss_panel.add_child(bvb)
	_boss_lbl = Label.new()
	_boss_lbl.text = "👑 首领"
	_boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_lbl.add_theme_font_size_override("font_size", 12)
	_boss_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.45))
	bvb.add_child(_boss_lbl)
	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.min_value = 0.0
	_boss_hp_bar.max_value = 1000.0
	_boss_hp_bar.value = 1000.0
	_boss_hp_bar.show_percentage = false
	_boss_hp_bar.custom_minimum_size = Vector2(360, 12)
	_boss_hp_bar.add_theme_stylebox_override("background", _make_box_style(Color(0.12, 0.06, 0.06), WOOD_BORDER, 1, 4))
	_boss_hp_bar.add_theme_stylebox_override("fill", _make_box_style(Color(0.88, 0.18, 0.24), Color.TRANSPARENT, 0, 3))
	bvb.add_child(_boss_hp_bar)

	# Top-Right Utility Toolbar (2 compact rows, grows leftward so it never clips off right edge)
	var tool_wrap := VBoxContainer.new()
	tool_wrap.anchor_left = 1.0
	tool_wrap.anchor_right = 1.0
	tool_wrap.anchor_top = 0.0
	tool_wrap.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tool_wrap.offset_left = -640
	tool_wrap.offset_right = -12
	tool_wrap.offset_top = 10
	tool_wrap.offset_bottom = 86
	tool_wrap.add_theme_constant_override("separation", 4)
	tool_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tool_wrap)

	var toolbar := HBoxContainer.new()
	toolbar.alignment = BoxContainer.ALIGNMENT_END
	toolbar.add_theme_constant_override("separation", 6)
	tool_wrap.add_child(toolbar)

	_hero_btn = _make_hud_btn("英雄: 钩刺 (C)")
	_hero_btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.98, 0.91, 0.70, 0.96), GOLD, 2, 10))
	_hero_btn.pressed.connect(func() -> void: toggle_hero_picker())
	toolbar.add_child(_hero_btn)

	_mode_btn = _make_hud_btn("玩法: 八杀 (M)")
	_mode_btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.98, 0.91, 0.70, 0.96), GOLD, 2, 10))
	_mode_btn.pressed.connect(func() -> void: toggle_mode_picker())
	toolbar.add_child(_mode_btn)

	var pve_btn := _make_hud_btn("战役 (P)")
	pve_btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.98, 0.84, 0.72, 0.96), RED_COL, 2, 10))
	pve_btn.pressed.connect(func() -> void: toggle_pve_modal())
	toolbar.add_child(pve_btn)

	var meta_btn := _make_hud_btn("养成 (U)")
	meta_btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.86, 0.96, 0.84, 0.96), Color(0.20, 0.65, 0.30), 2, 10))
	meta_btn.pressed.connect(func() -> void: toggle_meta_modal())
	toolbar.add_child(meta_btn)

	var toolbar2 := HBoxContainer.new()
	toolbar2.alignment = BoxContainer.ALIGNMENT_END
	toolbar2.add_theme_constant_override("separation", 6)
	tool_wrap.add_child(toolbar2)

	var lobby_btn := _make_hud_btn("大厅 (L)")
	lobby_btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.99, 0.88, 0.48, 0.96), GOLD, 2, 10))
	lobby_btn.pressed.connect(func() -> void: lobby_requested.emit())
	toolbar2.add_child(lobby_btn)

	_cam_btn = _make_hud_btn("视角: 2.5D全景")
	_cam_btn.pressed.connect(func() -> void: camera_toggle_requested.emit())
	toolbar2.add_child(_cam_btn)

	_quality_btn = _make_hud_btn("画质: 中 (Q)")
	_quality_btn.pressed.connect(func() -> void: quality_cycle_requested.emit())
	toolbar2.add_child(_quality_btn)

	var touch_btn := _make_hud_btn("触控 (T)")
	touch_btn.pressed.connect(func() -> void:
		if meta_modals != null:
			var on := meta_modals.toggle_touch_joystick()
			push_toast("虚拟触控摇杆：%s" % ("已开启（左下拖拽瞄准）" if on else "已关闭"), GOLD)
	)
	toolbar2.add_child(touch_btn)

	var restart_btn := _make_hud_btn("重开 R")
	restart_btn.pressed.connect(func() -> void: restart_requested.emit())
	toolbar2.add_child(restart_btn)

	_mute_btn = _make_hud_btn("音效: 开")
	_mute_btn.pressed.connect(func() -> void: mute_toggled.emit())
	toolbar2.add_child(_mute_btn)

	var help_btn := _make_hud_btn("?")
	help_btn.custom_minimum_size = Vector2(36, 32)
	help_btn.pressed.connect(func() -> void: toggle_help())
	toolbar2.add_child(help_btn)


func _make_hud_btn(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", INK_DARK)
	btn.add_theme_color_override("font_hover_color", INK_DARK)
	btn.add_theme_color_override("font_pressed_color", INK_DARK)
	btn.add_theme_stylebox_override("normal", _make_box_style(PARCHMENT, WOOD_BORDER, 2, 10))
	btn.add_theme_stylebox_override("hover", _make_box_style(PARCHMENT.lightened(0.06), GOLD, 2, 10))
	btn.add_theme_stylebox_override("pressed", _make_box_style(PARCHMENT.darkened(0.08), WOOD_BORDER, 2, 10))
	return btn


func _build_hero_card(root: Control) -> void:
	var card := PanelContainer.new()
	card.anchor_left = 0.0
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.offset_left = 14
	card.offset_top = -108
	card.offset_right = 318
	card.offset_bottom = -14
	card.add_theme_stylebox_override("panel", _make_box_style(PARCHMENT, WOOD_BORDER, 2, 12))
	root.add_child(card)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)

	var avatar_btn := Button.new()
	avatar_btn.custom_minimum_size = Vector2(70, 70)
	avatar_btn.flat = true
	avatar_btn.focus_mode = Control.FOCUS_NONE
	avatar_btn.tooltip_text = "点击打开 10 英雄花名册 (C)"
	avatar_btn.pressed.connect(func() -> void: toggle_hero_picker())
	hb.add_child(avatar_btn)

	_avatar_rect = TextureRect.new()
	_avatar_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_avatar_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_avatar_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar_btn.add_child(_avatar_rect)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	hb.add_child(info)

	_hero_title_lbl = Label.new()
	_hero_title_lbl.text = "钩刺 [均衡] · 红1 (你)"
	_hero_title_lbl.add_theme_font_size_override("font_size", 14)
	_hero_title_lbl.add_theme_color_override("font_color", INK_DARK)
	info.add_child(_hero_title_lbl)

	_hp_bar = ProgressBar.new()
	_hp_bar.min_value = 0.0
	_hp_bar.max_value = PinballConstants.MAX_HP
	_hp_bar.value = PinballConstants.MAX_HP
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(0, 16)
	_hp_bar.add_theme_stylebox_override("background", _make_box_style(Color(0.24, 0.16, 0.10), WOOD_BORDER, 1, 5))
	_hp_bar.add_theme_stylebox_override("fill", _make_box_style(Color(0.22, 0.72, 0.34), Color.TRANSPARENT, 0, 4))
	info.add_child(_hp_bar)

	_hp_lbl = Label.new()
	_hp_lbl.text = "HP 300 / 300"
	_hp_lbl.add_theme_font_size_override("font_size", 11)
	_hp_lbl.add_theme_color_override("font_color", INK_DARK)
	info.add_child(_hp_lbl)

	_speed_bar = ProgressBar.new()
	_speed_bar.min_value = 0.0
	_speed_bar.max_value = 100.0
	_speed_bar.value = 0.0
	_speed_bar.show_percentage = false
	_speed_bar.custom_minimum_size = Vector2(0, 8)
	_speed_bar.add_theme_stylebox_override("background", _make_box_style(Color(0.24, 0.16, 0.10), WOOD_BORDER, 1, 4))
	_speed_bar.add_theme_stylebox_override("fill", _make_box_style(GOLD, Color.TRANSPARENT, 0, 3))
	info.add_child(_speed_bar)

	_buff_lbl = Label.new()
	_buff_lbl.text = "按 C 切换 10 位英雄 · 1-4技能 · 5/空格必杀"
	_buff_lbl.add_theme_font_size_override("font_size", 10)
	_buff_lbl.add_theme_color_override("font_color", Color(0.45, 0.30, 0.15))
	info.add_child(_buff_lbl)


func _build_skill_bar(root: Control) -> void:
	var wrap := VBoxContainer.new()
	wrap.anchor_left = 1.0
	wrap.anchor_right = 1.0
	wrap.anchor_top = 1.0
	wrap.anchor_bottom = 1.0
	wrap.offset_left = -450
	wrap.offset_right = -14
	wrap.offset_top = -156
	wrap.offset_bottom = -14
	wrap.alignment = BoxContainer.ALIGNMENT_END
	wrap.add_theme_constant_override("separation", 6)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wrap)

	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.16, 0.11, 0.07, 0.94), GOLD, 2, 8))
	_tooltip_panel.visible = false
	wrap.add_child(_tooltip_panel)

	_tooltip_lbl = Label.new()
	_tooltip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_lbl.add_theme_font_size_override("font_size", 12)
	_tooltip_lbl.add_theme_color_override("font_color", PARCHMENT)
	_tooltip_panel.add_child(_tooltip_lbl)

	var cancel_row := HBoxContainer.new()
	cancel_row.alignment = BoxContainer.ALIGNMENT_END
	cancel_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(cancel_row)

	_cancel_btn = _make_hud_btn("取消瞄准 (右键 / Esc)")
	_cancel_btn.visible = false
	_cancel_btn.pressed.connect(func() -> void: cancel_clicked.emit())
	cancel_row.add_child(_cancel_btn)

	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation", 8)
	wrap.add_child(bar)

	# Order: [5 (Ult), 1, 2, 3, 4]
	var slot_order: Array[int] = [5, 1, 2, 3, 4]
	_skill_buttons.resize(5)
	_skill_icons.resize(5)
	_skill_key_labels.resize(5)
	_skill_cd_overlays.resize(5)
	_skill_cd_labels.resize(5)
	_skill_borders.resize(5)
	_skill_metas.resize(5)

	for slot in slot_order:
		var idx := slot - 1
		var holder := VBoxContainer.new()
		holder.alignment = BoxContainer.ALIGNMENT_CENTER
		holder.add_theme_constant_override("separation", 2)
		bar.add_child(holder)

		var btn := Button.new()
		var sz := 74 if slot == 5 else 68
		btn.custom_minimum_size = Vector2(sz, sz)
		btn.focus_mode = Control.FOCUS_NONE
		var style := _make_box_style(Color(0.18, 0.12, 0.08), GOLD if slot == 5 else WOOD_BORDER, 3, 14)
		style.set_content_margin_all(3)
		btn.add_theme_stylebox_override("normal", style)
		btn.add_theme_stylebox_override("hover", style)
		btn.add_theme_stylebox_override("pressed", style)
		btn.pressed.connect(func() -> void: skill_clicked.emit(slot))
		btn.mouse_entered.connect(func() -> void:
			if idx < _skill_metas.size() and not _skill_metas[idx].is_empty():
				var m: Dictionary = _skill_metas[idx]
				_tooltip_lbl.text = "%s [%s]: %s" % [m["name"], m["key"], m["desc"]]
				_tooltip_panel.visible = true
		)
		btn.mouse_exited.connect(func() -> void:
			_tooltip_panel.visible = false
		)
		holder.add_child(btn)

		var icon := TextureRect.new()
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 4
		icon.offset_top = 4
		icon.offset_right = -4
		icon.offset_bottom = -4
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(icon)

		var cd_overlay := ColorRect.new()
		cd_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cd_overlay.color = Color(0.06, 0.05, 0.04, 0.68)
		cd_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_overlay.visible = false
		btn.add_child(cd_overlay)

		var cd_lbl := Label.new()
		cd_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cd_lbl.add_theme_font_size_override("font_size", 20)
		cd_lbl.add_theme_color_override("font_color", Color.WHITE)
		cd_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		cd_lbl.add_theme_constant_override("outline_size", 4)
		cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(cd_lbl)

		var key_lbl := Label.new()
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_lbl.add_theme_font_size_override("font_size", 11)
		key_lbl.add_theme_color_override("font_color", PARCHMENT)
		key_lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.03))
		key_lbl.add_theme_constant_override("outline_size", 3)
		holder.add_child(key_lbl)

		if slot == 5:
			_ult_fill_bar = ProgressBar.new()
			_ult_fill_bar.min_value = 0.0
			_ult_fill_bar.max_value = 100.0
			_ult_fill_bar.value = 0.0
			_ult_fill_bar.show_percentage = false
			_ult_fill_bar.custom_minimum_size = Vector2(74, 8)
			_ult_fill_bar.add_theme_stylebox_override("background", _make_box_style(Color(0.18, 0.12, 0.08), WOOD_BORDER, 1, 3))
			_ult_fill_bar.add_theme_stylebox_override("fill", _make_box_style(GOLD, Color.TRANSPARENT, 0, 2))
			holder.add_child(_ult_fill_bar)

		_skill_buttons[idx] = btn
		_skill_icons[idx] = icon
		_skill_key_labels[idx] = key_lbl
		_skill_cd_overlays[idx] = cd_overlay
		_skill_cd_labels[idx] = cd_lbl
		_skill_borders[idx] = style


func refresh_hero_ui(hero_id: String) -> void:
	_current_hero_id = hero_id
	var info := HeroCatalog.get_hero_info(hero_id)
	var arch := HeroCatalog.get_archetype(hero_id)
	_hero_btn.text = "英雄: %s (C)" % info["name"]
	_avatar_rect.texture = _load_tex(info["avatar"])
	_hero_title_lbl.text = "%s [%s] · 红1 (你)" % [info["name"], arch["short_label"]]
	if _result_standee != null:
		_result_standee.texture = _load_tex(info["standee"])

	var skills: Array = info["skills"]
	for i in range(mini(5, skills.size())):
		var m: Dictionary = skills[i]
		_skill_metas[i] = m
		_skill_icons[i].texture = _load_tex(m["icon"])
		_skill_key_labels[i].text = "%s·%s" % [m["key"], m["name"]]

	_update_hero_picker_preview(hero_id)


func _build_hero_picker_modal(root: Control) -> void:
	_hero_overlay = ColorRect.new()
	_hero_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hero_overlay.color = Color(0.05, 0.04, 0.03, 0.72)
	_hero_overlay.visible = false
	root.add_child(_hero_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -460
	panel.offset_right = 460
	panel.offset_top = -275
	panel.offset_bottom = 275
	panel.add_theme_stylebox_override("panel", _make_box_style(PARCHMENT, GOLD, 3, 16))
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

	var close_x := _make_hud_btn("关闭 (Esc)")
	close_x.pressed.connect(func() -> void: _hero_overlay.visible = false)
	top_row.add_child(close_x)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	main_vb.add_child(split)

	# Left: 2x5 grid of all 10 hero cards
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
		var st := _make_box_style(Color(0.98, 0.94, 0.84), WOOD_BORDER, 2, 10)
		card_btn.add_theme_stylebox_override("normal", st)
		card_btn.add_theme_stylebox_override("hover", _make_box_style(Color(1.0, 0.96, 0.86), GOLD, 2, 10))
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

	# Right: Detailed standee + archetype stats + 5 skills + confirm button
	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.98, 0.94, 0.86), WOOD_BORDER, 2, 12))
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

	var deploy_btn := _make_hud_btn("选择此英雄立即出战")
	deploy_btn.custom_minimum_size = Vector2(0, 42)
	deploy_btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.96, 0.80, 0.28), WOOD_BORDER, 2, 10))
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


func _build_center_overlays(root: Control) -> void:
	_countdown_panel = PanelContainer.new()
	_countdown_panel.anchor_left = 0.5
	_countdown_panel.anchor_right = 0.5
	_countdown_panel.anchor_top = 0.24
	_countdown_panel.offset_left = -165
	_countdown_panel.offset_right = 165
	_countdown_panel.offset_top = 0
	_countdown_panel.offset_bottom = 96
	_countdown_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.18, 0.12, 0.07, 0.88), GOLD, 2, 14))
	root.add_child(_countdown_panel)

	var cv := VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	_countdown_panel.add_child(cv)

	_countdown_lbl = Label.new()
	_countdown_lbl.text = "5"
	_countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_lbl.add_theme_font_size_override("font_size", 38)
	_countdown_lbl.add_theme_color_override("font_color", GOLD)
	cv.add_child(_countdown_lbl)

	var skip_btn := Button.new()
	skip_btn.text = "点击或按 Esc 立即开战"
	skip_btn.flat = true
	skip_btn.focus_mode = Control.FOCUS_NONE
	skip_btn.add_theme_font_size_override("font_size", 12)
	skip_btn.add_theme_color_override("font_color", PARCHMENT)
	skip_btn.pressed.connect(func() -> void: skip_countdown_requested.emit())
	cv.add_child(skip_btn)

	_respawn_panel = PanelContainer.new()
	_respawn_panel.anchor_left = 0.5
	_respawn_panel.anchor_right = 0.5
	_respawn_panel.anchor_top = 0.18
	_respawn_panel.offset_left = -130
	_respawn_panel.offset_right = 130
	_respawn_panel.offset_top = 0
	_respawn_panel.offset_bottom = 44
	_respawn_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.20, 0.10, 0.08, 0.86), RED_COL, 2, 10))
	_respawn_panel.visible = false
	_respawn_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_respawn_panel)

	_respawn_lbl = Label.new()
	_respawn_lbl.text = "复活还需 5.0 秒"
	_respawn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_respawn_lbl.add_theme_font_size_override("font_size", 17)
	_respawn_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.72))
	_respawn_panel.add_child(_respawn_lbl)

	_toast_box = VBoxContainer.new()
	_toast_box.anchor_left = 0.0
	_toast_box.anchor_top = 0.0
	_toast_box.offset_left = 14
	_toast_box.offset_top = 14
	_toast_box.offset_right = 360
	_toast_box.offset_bottom = 220
	_toast_box.add_theme_constant_override("separation", 5)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast_box)


func _build_mode_picker_modal(root: Control) -> void:
	_mode_overlay = ColorRect.new()
	_mode_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mode_overlay.color = Color(0.05, 0.04, 0.03, 0.72)
	_mode_overlay.visible = false
	root.add_child(_mode_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -520
	panel.offset_right = 520
	panel.offset_top = -290
	panel.offset_bottom = 290
	panel.add_theme_stylebox_override("panel", _make_box_style(PARCHMENT, GOLD, 3, 16))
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

	var close_x := _make_hud_btn("关闭 (Esc)")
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
		var st := _make_box_style(Color(0.98, 0.94, 0.84), WOOD_BORDER, 2, 12)
		card_btn.add_theme_stylebox_override("normal", st)
		card_btn.add_theme_stylebox_override("hover", _make_box_style(Color(1.0, 0.96, 0.86), GOLD, 3, 12))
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


func _build_help_modal(root: Control) -> void:
	_help_overlay = ColorRect.new()
	_help_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_help_overlay.color = Color(0.05, 0.04, 0.03, 0.62)
	_help_overlay.visible = false
	root.add_child(_help_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -330
	panel.offset_right = 330
	panel.offset_top = -245
	panel.offset_bottom = 245
	panel.add_theme_stylebox_override("panel", _make_box_style(PARCHMENT, WOOD_BORDER, 3, 14))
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
【快捷键】C / Tab 选英雄 · M 选玩法 · [ / ] 切英雄 · R 重开 · V 切镜头(2.5D全景/跟随/俯视) · ? 说明"""
	vb.add_child(body)

	var close_btn := _make_hud_btn("知道了")
	close_btn.custom_minimum_size = Vector2(120, 36)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func() -> void: _help_overlay.visible = false)
	vb.add_child(close_btn)


func _build_result_modal(root: Control) -> void:
	_result_overlay = ColorRect.new()
	_result_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_overlay.color = Color(0.05, 0.04, 0.03, 0.68)
	_result_overlay.visible = false
	root.add_child(_result_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -355
	panel.offset_right = 355
	panel.offset_top = -225
	panel.offset_bottom = 225
	panel.add_theme_stylebox_override("panel", _make_box_style(PARCHMENT, GOLD, 3, 16))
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

	var again_btn := _make_hud_btn("再来一局 (R)")
	again_btn.custom_minimum_size = Vector2(128, 40)
	again_btn.pressed.connect(func() -> void: restart_requested.emit())
	btn_row.add_child(again_btn)

	var hero_sw_btn := _make_hud_btn("更换英雄 (C)")
	hero_sw_btn.custom_minimum_size = Vector2(128, 40)
	hero_sw_btn.pressed.connect(func() -> void:
		_result_overlay.visible = false
		toggle_hero_picker()
	)
	btn_row.add_child(hero_sw_btn)

	var sw_btn := _make_hud_btn("切换玩法 (M)")
	sw_btn.custom_minimum_size = Vector2(118, 40)
	sw_btn.pressed.connect(func() -> void:
		_result_overlay.visible = false
		toggle_mode_picker()
	)
	btn_row.add_child(sw_btn)

	var lob_btn := _make_hud_btn("返回大厅 (L)")
	lob_btn.custom_minimum_size = Vector2(118, 40)
	lob_btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.99, 0.88, 0.48), GOLD, 2, 10))
	lob_btn.pressed.connect(func() -> void:
		_result_overlay.visible = false
		lobby_requested.emit()
	)
	btn_row.add_child(lob_btn)


func _build_story_and_cutin(root: Control) -> void:
	# 1. PvE Boss Comic Story Dialogue Box (top-lower center, non-blocking)
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.anchor_left = 0.5
	_dialogue_panel.anchor_right = 0.5
	_dialogue_panel.anchor_top = 0.0
	_dialogue_panel.offset_left = -290
	_dialogue_panel.offset_right = 290
	_dialogue_panel.offset_top = 134
	_dialogue_panel.offset_bottom = 204
	_dialogue_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.96, 0.91, 0.78, 0.94), GOLD, 3, 14))
	_dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_panel.visible = false
	root.add_child(_dialogue_panel)

	var dhb := HBoxContainer.new()
	dhb.add_theme_constant_override("separation", 10)
	dhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_panel.add_child(dhb)

	_dialogue_avatar = TextureRect.new()
	_dialogue_avatar.custom_minimum_size = Vector2(54, 54)
	_dialogue_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dialogue_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_dialogue_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dhb.add_child(_dialogue_avatar)

	var dvb := VBoxContainer.new()
	dvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dhb.add_child(dvb)

	_dialogue_speaker_lbl = Label.new()
	_dialogue_speaker_lbl.add_theme_font_size_override("font_size", 13)
	_dialogue_speaker_lbl.add_theme_color_override("font_color", RED_COL)
	_dialogue_speaker_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dvb.add_child(_dialogue_speaker_lbl)

	_dialogue_line_lbl = Label.new()
	_dialogue_line_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_line_lbl.add_theme_font_size_override("font_size", 13)
	_dialogue_line_lbl.add_theme_color_override("font_color", INK_DARK)
	_dialogue_line_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dvb.add_child(_dialogue_line_lbl)

	# 2. Hero Ultimate Cut-In Banner (matching idea9_pinball's ultCutinBanner.ts!)
	_cutin_panel = PanelContainer.new()
	_cutin_panel.anchor_left = 0.5
	_cutin_panel.anchor_right = 0.5
	_cutin_panel.anchor_top = 0.28
	_cutin_panel.offset_left = -240
	_cutin_panel.offset_right = 240
	_cutin_panel.offset_top = 0
	_cutin_panel.offset_bottom = 86
	_cutin_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.14, 0.08, 0.05, 0.90), Color(1.0, 0.84, 0.22), 3, 16))
	_cutin_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_panel.visible = false
	root.add_child(_cutin_panel)

	var chb := HBoxContainer.new()
	chb.alignment = BoxContainer.ALIGNMENT_CENTER
	chb.add_theme_constant_override("separation", 12)
	chb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_panel.add_child(chb)

	_cutin_avatar = TextureRect.new()
	_cutin_avatar.custom_minimum_size = Vector2(64, 64)
	_cutin_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cutin_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cutin_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chb.add_child(_cutin_avatar)

	_cutin_title_lbl = Label.new()
	_cutin_title_lbl.add_theme_font_size_override("font_size", 24)
	_cutin_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
	_cutin_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chb.add_child(_cutin_title_lbl)


func show_pve_dialogue(speaker: String, hero_id: String, line: String, mood: String = "intro") -> void:
	if _dialogue_panel == null:
		return
	var hi := HeroCatalog.get_hero_info(hero_id)
	_dialogue_avatar.texture = _load_tex(hi["avatar"])
	var prefix := "🔥 " if mood == "enrage" else ("🏆 " if mood == "victory" else "💬 ")
	_dialogue_speaker_lbl.text = "%s%s" % [prefix, speaker]
	_dialogue_line_lbl.text = "“%s”" % line
	_dialogue_panel.visible = true
	_dialogue_panel.modulate.a = 1.0
	_dialogue_remain = 5.0


func show_ult_cutin(hero_id: String, skill_name: String) -> void:
	if _cutin_panel == null:
		return
	var hi := HeroCatalog.get_hero_info(hero_id)
	_cutin_avatar.texture = _load_tex(hi["avatar"])
	_cutin_title_lbl.text = "⚡ %s · 必杀【%s】!" % [hi["title"], skill_name]
	_cutin_panel.visible = true
	_cutin_panel.modulate.a = 1.0
	_cutin_remain = 1.45


func toggle_hero_picker() -> void:
	_hero_overlay.visible = not _hero_overlay.visible
	if _hero_overlay.visible:
		_mode_overlay.visible = false
		_help_overlay.visible = false
		if meta_modals != null:
			meta_modals.close_all()
		_update_hero_picker_preview(_current_hero_id)


func toggle_mode_picker() -> void:
	_mode_overlay.visible = not _mode_overlay.visible
	if _mode_overlay.visible:
		_hero_overlay.visible = false
		_help_overlay.visible = false
		if meta_modals != null:
			meta_modals.close_all()
		_highlight_mode_cards(_current_mode_id)


func toggle_pve_modal() -> void:
	if meta_modals == null:
		return
	_hero_overlay.visible = false
	_mode_overlay.visible = false
	_help_overlay.visible = false
	meta_modals.toggle_pve_modal()


func toggle_meta_modal() -> void:
	if meta_modals == null:
		return
	_hero_overlay.visible = false
	_mode_overlay.visible = false
	_help_overlay.visible = false
	meta_modals.toggle_meta_modal(_current_hero_id)


func close_modals() -> void:
	_hero_overlay.visible = false
	_mode_overlay.visible = false
	_help_overlay.visible = false
	if meta_modals != null:
		meta_modals.close_all()


func toggle_help() -> void:
	_help_overlay.visible = not _help_overlay.visible
	if _help_overlay.visible:
		_hero_overlay.visible = false
		_mode_overlay.visible = false
		if meta_modals != null:
			meta_modals.close_all()


func is_modal_open() -> bool:
	return (
		_help_overlay.visible
		or _result_overlay.visible
		or _hero_overlay.visible
		or _mode_overlay.visible
		or (meta_modals != null and meta_modals.is_any_open())
		or (main_lobby != null and main_lobby.visible)
	)


func set_camera_label(is_angled: bool) -> void:
	_cam_btn.text = "视角: 2.5D" if is_angled else "视角: 俯视"


func set_camera_mode_label(mode_label: String) -> void:
	_cam_btn.text = "视角: %s" % mode_label


func set_mute_label(muted: bool) -> void:
	_mute_btn.text = "音效: 关" if muted else "音效: 开"


func set_quality_label(quality_label: String) -> void:
	if _quality_btn != null:
		_quality_btn.text = "画质: %s (Q)" % quality_label
	if main_lobby != null:
		main_lobby.set_quality_label(quality_label)
	if _perf_panel != null and _perf_panel.visible:
		_refresh_perf_text()


func toggle_perf_overlay() -> bool:
	if _perf_panel == null:
		return false
	_perf_panel.visible = not _perf_panel.visible
	if _perf_panel.visible:
		_perf_accum = 0.0
		_refresh_perf_text()
	return _perf_panel.visible


func _refresh_perf_text() -> void:
	if _perf_lbl == null:
		return
	var fps := Engine.get_frames_per_second()
	var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var cs := BattleMaterials.get_cache_stats()
	var hit_pct := int(round(float(cs.get("hit_ratio", 0.0)) * 100.0))
	_perf_lbl.text = "FPS %d | DC %d | 面 %d | 画质:%s | 材质共享 %d%%" % [
		fps, dc, prims, BattleMaterials.get_quality_label(), hit_pct
	]


func push_toast(text: String, accent: Color = GOLD) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.16, 0.11, 0.07, 0.86), accent, 2, 8))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", PARCHMENT)
	panel.add_child(lbl)
	_toast_box.add_child(panel)
	_toasts.append({"node": panel, "remain": 3.4})
	while _toasts.size() > 5:
		var oldest: Dictionary = _toasts.pop_front()
		if is_instance_valid(oldest["node"]):
			oldest["node"].queue_free()


func spawn_float_text(world_pos: Vector3, text: String, color: Color, big: bool = false) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 22 if big else 16)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_layer.add_child(lbl)
	_floats.append({
		"node": lbl,
		"world_pos": world_pos,
		"remain": 0.95 if big else 0.72,
		"life": 0.95 if big else 0.72,
	})


func sync_state(session: MatchSession, camera: Camera3D, dt: float) -> void:
	if _perf_panel != null and _perf_panel.visible:
		_perf_accum += dt
		if _perf_accum >= 0.25:
			_perf_accum = 0.0
			_refresh_perf_text()
	if session.player_hero_id != _current_hero_id:
		refresh_hero_ui(session.player_hero_id)
	_current_mode_id = session.mode

	var is_pve := ModeCatalog.is_pve_mode(session.mode)
	var minfo := ModeCatalog.get_mode_info(session.mode)
	_mode_btn.text = "玩法: %s (M)" % (minfo["name"] if not is_pve else "战役中")
	_tug_panel.visible = session.mode == ModeCatalog.MODE_CONTROL_POINT
	_boss_panel.visible = is_pve

	if is_pve:
		var boss := session.pve_campaign.get_boss(session.bodies)
		_red_score_lbl.text = "PvE"
		_blue_score_lbl.text = "阶段%d" % session.pve_campaign.boss_phase
		_mode_lbl.text = session.pve_campaign.objective_text
		if boss != null:
			_boss_hp_bar.max_value = boss.max_hp
			_boss_hp_bar.value = boss.hp
			_boss_lbl.text = "👑 %s  HP %d / %d%s" % [
				session.pve_campaign.boss_name,
				int(round(boss.hp)),
				int(round(boss.max_hp)),
				"  [🔥狂暴二阶段]" if session.pve_campaign.boss_phase >= 2 else "",
			]
	else:
		match session.mode:
			ModeCatalog.MODE_CONTROL_POINT:
				_red_score_lbl.text = "红 %d%%" % int(round(session.red_score))
				_blue_score_lbl.text = "%d%% 蓝" % int(round(session.blue_score))
				_mode_lbl.text = "圣坛拔河 · 推至100%绝杀"
				var span := 150.0
				_tug_red_fill.offset_left = 0.0
				_tug_red_fill.offset_right = (session.red_score / 100.0) * span
				_tug_blue_fill.offset_left = -(session.blue_score / 100.0) * span
				_tug_blue_fill.offset_right = 0.0
				var shift := ((session.red_score - session.blue_score) / 100.0) * span
				_tug_marker.offset_left = shift - 3.0
				_tug_marker.offset_right = shift + 3.0
			ModeCatalog.MODE_ARENA_BRAWL:
				_red_score_lbl.text = "红 %d/%d" % [session.red_kills, ArenaBrawlMode.KILL_LIMIT]
				_blue_score_lbl.text = "%d/%d 蓝" % [session.blue_kills, ArenaBrawlMode.KILL_LIMIT]
				_mode_lbl.text = "破阵擂台 · 熔坑绝杀/战意球"
			ModeCatalog.MODE_ROYAL_POLO:
				_red_score_lbl.text = "红 %d球" % session.royal_polo.red_goals
				_blue_score_lbl.text = "%d球 蓝" % session.royal_polo.blue_goals
				_mode_lbl.text = "皇家马球 · 先入3球夺魁"
			ModeCatalog.MODE_KOF_DUEL:
				var r_left := maxi(0, KofDuelMode.LINEUP_SIZE - session.kof_duel.red_defeated)
				var b_left := maxi(0, KofDuelMode.LINEUP_SIZE - session.kof_duel.blue_defeated)
				_red_score_lbl.text = "红剩 %d骑" % r_left
				_blue_score_lbl.text = "%d骑 蓝剩" % b_left
				_mode_lbl.text = "三骑车轮擂 · 第 %d 回合" % session.kof_duel.round_num
			ModeCatalog.MODE_FOUR_TEAMS:
				_red_score_lbl.text = "红%d 蓝%d" % [int(session.team_kills.get("red", 0)), int(session.team_kills.get("blue", 0))]
				_blue_score_lbl.text = "金%d 翠%d" % [int(session.team_kills.get("gold", 0)), int(session.team_kills.get("jade", 0))]
				_mode_lbl.text = "四军争霸 · 先达8杀胜"
			ModeCatalog.MODE_BOUNTY_8:
				var my_g := session.player_body.bounty_gold
				var leader := session.bounty_8.get_leader(session.bodies)
				var top_g := leader.bounty_gold if leader != null else 0
				_red_score_lbl.text = "我 %d金" % my_g
				_blue_score_lbl.text = "榜首 %d金" % top_g
				_mode_lbl.text = "八骑赏金 · 我 %d★ (先达1200金胜)" % session.player_body.bounty_stars
			ModeCatalog.MODE_IRON_ROYALE:
				var alive := session.iron_royale.alive_count(session.bodies)
				var p_cnt := session.iron_royale.perk_count_of(session.player_body.id)
				_red_score_lbl.text = "存活 %d/8" % alive
				_blue_score_lbl.text = "词条 %d/%d" % [p_cnt, IronRoyaleMode.MAX_PERK_SLOTS]
				if session.play_elapsed <= IronRoyaleMode.REVIVE_WINDOW_SEC:
					_mode_lbl.text = "铁骑吃鸡 · 破箱发育 (前35秒可返场)"
				else:
					_mode_lbl.text = "铁骑吃鸡 · 烈焰缩圈淘汰赛！"
			ModeCatalog.MODE_BOMB_TAG:
				var alive := session.bomb_tag.alive_count(session.bodies)
				_red_score_lbl.text = "存活 %d/8" % alive
				_blue_score_lbl.text = "第%d轮" % session.bomb_tag.round_num
				if session.player_body.bomb_carrier_active:
					_mode_lbl.text = "🔥 你持有炙弹！撞人甩锅！"
				else:
					_mode_lbl.text = "炙弹传劫 · 远离持弹者"
			ModeCatalog.MODE_RING_TILT:
				var my_pts := session.ring_tilt.score_of(session.player_body.id)
				var leader := session.ring_tilt.get_leader(session.bodies)
				var top_pts := session.ring_tilt.score_of(leader.id) if leader != null else 0
				var st := session.ring_tilt.streak_of(session.player_body.id)
				_red_score_lbl.text = "我 %d分" % my_pts
				_blue_score_lbl.text = "榜首 %d" % top_pts
				if session.ring_tilt.finale_active:
					_mode_lbl.text = "冲刺金环狂潮！连击 ×%.1f" % RingTiltMode.streak_multiplier(st)
				else:
					_mode_lbl.text = "疾驰挑金环 · 连击 %d (×%.1f)" % [st, RingTiltMode.streak_multiplier(st)]
			ModeCatalog.MODE_IRON_RALLY:
				var rk := session.iron_rally.rank_of(session.player_body, session.bodies)
				var lp := session.iron_rally.lap_of(session.player_body.id)
				_red_score_lbl.text = "第 %d/8 名" % rk
				_blue_score_lbl.text = "第 %d/%d 圈" % [lp, IronRallyMode.TARGET_LAPS]
				var next_cp := session.iron_rally.next_checkpoint_for(session.player_body.id)
				_mode_lbl.text = "铁蹄狂飙 · 下一个：%s" % next_cp["name"]
			ModeCatalog.MODE_ROYAL_PINBALL:
				var my_pts := session.royal_pinball.score_of(session.player_body.id)
				var leader := session.royal_pinball.get_leader(session.bodies)
				var top_pts := session.royal_pinball.score_of(leader.id) if leader != null else 0
				var cb := session.royal_pinball.combo_of(session.player_body.id)
				_red_score_lbl.text = "我 %d分" % my_pts
				_blue_score_lbl.text = "榜首 %d" % top_pts
				if session.royal_pinball.fever_remain > 0.0:
					_mode_lbl.text = "🔥 FEVER 狂热×2！速撞中央圣箱！"
				else:
					_mode_lbl.text = "%s · 连击%d(×%d) Fever %d%%" % [
						session.royal_pinball.layout_name, cb, RoyalPinballMode.combo_multiplier(cb), int(round(session.royal_pinball.fever_energy))
					]
			_:
				_red_score_lbl.text = "红 %d" % session.red_kills
				_blue_score_lbl.text = "%d 蓝" % session.blue_kills
				_mode_lbl.text = "八杀 · 先达8杀胜"

	var total_sec := int(ceil(session.time_remain))
	var mins := total_sec / 60
	var secs := total_sec % 60
	if session.phase == PinballConstants.PHASE_OVERTIME:
		_timer_lbl.text = "加时 %02d" % secs
	else:
		_timer_lbl.text = "%02d:%02d" % [mins, secs]

	var p := session.player_body
	_hp_bar.max_value = p.max_hp
	_hp_bar.value = p.hp
	var sh_str := " (+%d盾)" % int(round(p.shield_hp)) if p.shield_hp > 0.5 else ""
	_hp_lbl.text = "HP %d / %d%s" % [int(round(p.hp)), int(round(p.max_hp)), sh_str]
	_speed_bar.value = clampf((p.speed() / maxf(1.0, p.effective_speed_cap())) * 100.0, 0.0, 100.0)

	var buffs: PackedStringArray = []
	if p.bomb_carrier_active:
		buffs.append("🔥持弹加速!")
	if p.ring_tilt_boost_remain > 0.0:
		buffs.append("挑环疾驰!")
	if p.rally_boost_remain > 0.0:
		buffs.append("弹射提速!")
	if p.royale_dmg_mul > 1.05:
		buffs.append("伤害×%.1f" % p.royale_dmg_mul)
	if p.royale_speed_bonus > 0.1:
		buffs.append("极速+%.1f" % p.royale_speed_bonus)
	if p.hero_id == "mirror" and p.mirror_ledger > 0.5:
		buffs.append("账本 %d" % int(round(p.mirror_ledger)))
	if p.hero_id == "prism" and p.prism_stacks > 0:
		buffs.append("星棱 ×%d" % p.prism_stacks)
	if p.arc_graze_remain > 0.0:
		buffs.append("掠刃+22")
	if p.quake_crush_remain > 0.0:
		buffs.append("贯甲+18")
	if p.potion_damage_remain > 0.0:
		buffs.append("伤害×1.5")
	if p.active_ram_remain > 0.0:
		buffs.append("重击窗!")
	if session.player_caster.brake_armed:
		buffs.append("蓄势中·左键弹射")
	_buff_lbl.text = " · ".join(buffs) if not buffs.is_empty() else ("速 %.1f · 枪尖%s" % [p.speed(), "就绪" if p.spear_cd_remain <= 0.0 else "CD %.1fs" % p.spear_cd_remain])

	var caster := session.player_caster
	var aiming := caster.aiming_slot
	_cancel_btn.visible = aiming != 0 and session.phase != PinballConstants.PHASE_RESULT
	for slot in range(1, 6):
		var idx := slot - 1
		var overlay := _skill_cd_overlays[idx]
		var cd_lbl := _skill_cd_labels[idx]
		var border := _skill_borders[idx]
		if slot == 5:
			var ready := p.ult_energy + PinballConstants.EPS >= PinballConstants.ULT_ENERGY_MAX
			_ult_fill_bar.value = p.ult_energy
			overlay.visible = not ready
			cd_lbl.text = "" if ready else "%d%%" % int(floor(p.ult_energy))
			border.border_color = Color(1.0, 0.94, 0.35) if (aiming == 5 or ready) else WOOD_BORDER
		else:
			var cd := caster.cds[idx]
			overlay.visible = cd > 0.05
			cd_lbl.text = "%.1f" % cd if cd > 0.05 else ""
			border.border_color = Color(1.0, 0.90, 0.28) if (aiming == slot or (slot == 4 and caster.brake_armed)) else WOOD_BORDER

	var in_lobby := main_lobby != null and main_lobby.visible
	_countdown_panel.visible = (not in_lobby) and session.phase == PinballConstants.PHASE_COUNTDOWN
	if _countdown_panel.visible:
		_countdown_lbl.text = "%d" % maxi(1, int(ceil(session.countdown_remain)))

	_respawn_panel.visible = (not in_lobby) and (not p.in_play) and session.phase != PinballConstants.PHASE_RESULT
	if _respawn_panel.visible:
		if session.mode == ModeCatalog.MODE_BOMB_TAG:
			_respawn_lbl.text = "已被炙弹淘汰 · 观战中"
		elif session.mode == ModeCatalog.MODE_IRON_ROYALE and bool(session.iron_royale.rider_states.get(p.id, {}).get("eliminated", false)):
			_respawn_lbl.text = "已被淘汰 · 观战中"
		elif session.mode == ModeCatalog.MODE_KOF_DUEL:
			_respawn_lbl.text = "下一位车轮骑士即将登场..."
		else:
			_respawn_lbl.text = "阵亡 · 复活还需 %.1f 秒" % p.respawn_remain

	if session.phase == PinballConstants.PHASE_RESULT and not in_lobby:
		if not _result_overlay.visible:
			_populate_result(session)
			_result_overlay.visible = true
	else:
		_result_overlay.visible = false

	if _dialogue_remain > 0.0 and _dialogue_panel != null:
		_dialogue_remain = maxf(0.0, _dialogue_remain - dt)
		_dialogue_panel.modulate.a = clampf(_dialogue_remain / 0.65, 0.0, 1.0)
		if _dialogue_remain <= 0.0 or in_lobby:
			_dialogue_panel.visible = false

	if _cutin_remain > 0.0 and _cutin_panel != null:
		_cutin_remain = maxf(0.0, _cutin_remain - dt)
		_cutin_panel.modulate.a = clampf(_cutin_remain / 0.35, 0.0, 1.0)
		if _cutin_remain <= 0.0 or in_lobby:
			_cutin_panel.visible = false

	if in_lobby:
		main_lobby.tick_lan_status()

	var keep_toasts: Array[Dictionary] = []
	for t in _toasts:
		t["remain"] = float(t["remain"]) - dt
		var n: Control = t["node"]
		if float(t["remain"]) <= 0.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			continue
		n.modulate.a = clampf(float(t["remain"]) / 0.5, 0.0, 1.0)
		keep_toasts.append(t)
	_toasts = keep_toasts

	var keep_floats: Array[Dictionary] = []
	for fl in _floats:
		fl["remain"] = float(fl["remain"]) - dt
		var lbl: Label = fl["node"]
		if float(fl["remain"]) <= 0.0 or not is_instance_valid(lbl):
			if is_instance_valid(lbl):
				lbl.queue_free()
			continue
		var prog := 1.0 - float(fl["remain"]) / maxf(0.01, float(fl["life"]))
		var wp: Vector3 = fl["world_pos"] + Vector3(0.0, prog * 1.6, 0.0)
		if camera != null and not camera.is_position_behind(wp):
			var sp := camera.unproject_position(wp)
			lbl.position = sp - lbl.size * 0.5
			lbl.visible = true
		else:
			lbl.visible = false
		lbl.modulate.a = clampf((1.0 - prog) * 1.4, 0.0, 1.0)
		keep_floats.append(fl)
	_floats = keep_floats


func _populate_result(session: MatchSession) -> void:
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
