class_name BattleHud
extends CanvasLayer

## Medieval parchment & timber HUD for Pinball Godot (骑士冲杀 2.5D):
## - Top-center scoreboard & gold timer + Control Point tug-of-war gauge
## - Top-right utility buttons (Mode toggle, Camera angle, Restart, Mute, Help)
## - Bottom-left player knight card with migrated avatar, HP/Shield/Gallop bars & buffs
## - Bottom-right 5 Hook skill buttons with migrated icons, CD masks, ult ring, tooltips & cancel button
## - Center overlays: countdown, respawn timer, toast feed, 3D-projected floating combat numbers, help & result screen

signal skill_clicked(slot: int)
signal cancel_clicked()
signal mode_toggle_requested()
signal camera_toggle_requested()
signal restart_requested()
signal mute_toggled()
signal skip_countdown_requested()

const PARCHMENT := Color(0.95, 0.90, 0.78, 0.95)
const WOOD_BORDER := Color(0.32, 0.20, 0.10, 1.0)
const INK_DARK := Color(0.18, 0.12, 0.07, 1.0)
const GOLD := Color(0.86, 0.66, 0.16, 1.0)
const RED_COL := Color(0.82, 0.20, 0.18, 1.0)
const BLUE_COL := Color(0.18, 0.40, 0.85, 1.0)

var _red_score_lbl: Label
var _blue_score_lbl: Label
var _timer_lbl: Label
var _mode_lbl: Label
var _tug_panel: PanelContainer
var _tug_red_fill: ColorRect
var _tug_blue_fill: ColorRect
var _tug_marker: ColorRect

var _mode_btn: Button
var _cam_btn: Button
var _mute_btn: Button

var _hp_bar: ProgressBar
var _hp_lbl: Label
var _speed_bar: ProgressBar
var _buff_lbl: Label

var _skill_buttons: Array[Button] = []
var _skill_cd_overlays: Array[ColorRect] = []
var _skill_cd_labels: Array[Label] = []
var _skill_borders: Array[StyleBoxFlat] = []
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

var _help_overlay: ColorRect
var _result_overlay: ColorRect
var _result_title_lbl: Label
var _result_reason_lbl: Label
var _result_stats_lbl: Label

var _toasts: Array[Dictionary] = []
var _floats: Array[Dictionary] = []
var _texture_cache: Dictionary = {}


func _ready() -> void:
	layer = 10
	_build_ui()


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
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Floating combat numbers layer (behind panels, non-interactive)
	_float_layer = Control.new()
	_float_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_float_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_float_layer)

	_build_top_bar(root)
	_build_hero_card(root)
	_build_skill_bar(root)
	_build_center_overlays(root)
	_build_help_modal(root)
	_build_result_modal(root)


func _build_top_bar(root: Control) -> void:
	# Top-Center Score Capsule
	var top_center := VBoxContainer.new()
	top_center.anchor_left = 0.5
	top_center.anchor_right = 0.5
	top_center.anchor_top = 0.0
	top_center.offset_left = -195
	top_center.offset_right = 195
	top_center.offset_top = 10
	top_center.offset_bottom = 96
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
	_red_score_lbl.add_theme_font_size_override("font_size", 22)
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
	_blue_score_lbl.add_theme_font_size_override("font_size", 22)
	_blue_score_lbl.add_theme_color_override("font_color", BLUE_COL)
	hbox.add_child(_blue_score_lbl)

	# Control Point Tug-of-War Progress Bar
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

	# Top-Right Utility Toolbar
	var toolbar := HBoxContainer.new()
	toolbar.anchor_left = 1.0
	toolbar.anchor_right = 1.0
	toolbar.anchor_top = 0.0
	toolbar.offset_left = -390
	toolbar.offset_right = -14
	toolbar.offset_top = 12
	toolbar.offset_bottom = 48
	toolbar.alignment = BoxContainer.ALIGNMENT_END
	toolbar.add_theme_constant_override("separation", 6)
	root.add_child(toolbar)

	_mode_btn = _make_hud_btn("玩法: 八杀")
	_mode_btn.pressed.connect(func() -> void: mode_toggle_requested.emit())
	toolbar.add_child(_mode_btn)

	_cam_btn = _make_hud_btn("视角: 2.5D")
	_cam_btn.pressed.connect(func() -> void: camera_toggle_requested.emit())
	toolbar.add_child(_cam_btn)

	var restart_btn := _make_hud_btn("重开 R")
	restart_btn.pressed.connect(func() -> void: restart_requested.emit())
	toolbar.add_child(restart_btn)

	_mute_btn = _make_hud_btn("音效: 开")
	_mute_btn.pressed.connect(func() -> void: mute_toggled.emit())
	toolbar.add_child(_mute_btn)

	var help_btn := _make_hud_btn("?")
	help_btn.custom_minimum_size = Vector2(36, 34)
	help_btn.pressed.connect(func() -> void: toggle_help())
	toolbar.add_child(help_btn)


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
	card.offset_top = -106
	card.offset_right = 296
	card.offset_bottom = -14
	card.add_theme_stylebox_override("panel", _make_box_style(PARCHMENT, WOOD_BORDER, 2, 12))
	root.add_child(card)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)

	var avatar_rect := TextureRect.new()
	avatar_rect.custom_minimum_size = Vector2(68, 68)
	avatar_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar_rect.texture = _load_tex("res://assets/textures/hero_avatars/avatar-hook.webp")
	hb.add_child(avatar_rect)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	hb.add_child(info)

	var title := Label.new()
	title.text = "钩刺 · 红1 (你)"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", INK_DARK)
	info.add_child(title)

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
	_buff_lbl.text = "鼠标瞄准 · 1-4技能 · 5/空格必杀"
	_buff_lbl.add_theme_font_size_override("font_size", 10)
	_buff_lbl.add_theme_color_override("font_color", Color(0.45, 0.30, 0.15))
	info.add_child(_buff_lbl)


func _build_skill_bar(root: Control) -> void:
	var wrap := VBoxContainer.new()
	wrap.anchor_left = 1.0
	wrap.anchor_right = 1.0
	wrap.anchor_top = 1.0
	wrap.anchor_bottom = 1.0
	wrap.offset_left = -432
	wrap.offset_right = -14
	wrap.offset_top = -152
	wrap.offset_bottom = -14
	wrap.alignment = BoxContainer.ALIGNMENT_END
	wrap.add_theme_constant_override("separation", 6)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wrap)

	# Hover tooltip
	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.16, 0.11, 0.07, 0.94), GOLD, 2, 8))
	_tooltip_panel.visible = false
	wrap.add_child(_tooltip_panel)

	_tooltip_lbl = Label.new()
	_tooltip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_lbl.add_theme_font_size_override("font_size", 12)
	_tooltip_lbl.add_theme_color_override("font_color", PARCHMENT)
	_tooltip_panel.add_child(_tooltip_lbl)

	# Cancel button row (shown while aiming a skill)
	var cancel_row := HBoxContainer.new()
	cancel_row.alignment = BoxContainer.ALIGNMENT_END
	cancel_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(cancel_row)

	_cancel_btn = _make_hud_btn("取消瞄准 (右键 / Esc)")
	_cancel_btn.visible = false
	_cancel_btn.pressed.connect(func() -> void: cancel_clicked.emit())
	cancel_row.add_child(_cancel_btn)

	# 5 Skill buttons: Ult (5) on left, Skills 1-4 on right (matching idea9_pinball HUD layout!)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation", 8)
	wrap.add_child(bar)

	var metas := HookCaster.skill_meta()
	# Order: [5 (Ult), 1, 2, 3, 4]
	var ordered := [metas[4], metas[0], metas[1], metas[2], metas[3]]
	_skill_buttons.resize(5)
	_skill_cd_overlays.resize(5)
	_skill_cd_labels.resize(5)
	_skill_borders.resize(5)

	for meta in ordered:
		var slot: int = int(meta["slot"])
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
			_tooltip_lbl.text = "%s [%s]: %s" % [meta["name"], meta["key"], meta["desc"]]
			_tooltip_panel.visible = true
		)
		btn.mouse_exited.connect(func() -> void:
			_tooltip_panel.visible = false
		)
		holder.add_child(btn)

		var icon := TextureRect.new()
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 4
		icon.offset_top = 4
		icon.offset_right = -4
		icon.offset_bottom = -4
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = _load_tex(meta["icon"])
		btn.add_child(icon)

		var cd_overlay := ColorRect.new()
		cd_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		cd_overlay.color = Color(0.06, 0.05, 0.04, 0.68)
		cd_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_overlay.visible = false
		btn.add_child(cd_overlay)

		var cd_lbl := Label.new()
		cd_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cd_lbl.add_theme_font_size_override("font_size", 20)
		cd_lbl.add_theme_color_override("font_color", Color.WHITE)
		cd_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		cd_lbl.add_theme_constant_override("outline_size", 4)
		cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(cd_lbl)

		var key_lbl := Label.new()
		key_lbl.text = "%s·%s" % [meta["key"], meta["name"]]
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
		_skill_cd_overlays[idx] = cd_overlay
		_skill_cd_labels[idx] = cd_lbl
		_skill_borders[idx] = style


func _build_center_overlays(root: Control) -> void:
	# Countdown panel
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

	# Non-blocking respawn banner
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

	# Toast feed (top-left)
	_toast_box = VBoxContainer.new()
	_toast_box.anchor_left = 0.0
	_toast_box.anchor_top = 0.0
	_toast_box.offset_left = 14
	_toast_box.offset_top = 14
	_toast_box.offset_right = 340
	_toast_box.offset_bottom = 220
	_toast_box.add_theme_constant_override("separation", 5)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast_box)


func _build_help_modal(root: Control) -> void:
	_help_overlay = ColorRect.new()
	_help_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_help_overlay.color = Color(0.05, 0.04, 0.03, 0.62)
	_help_overlay.visible = false
	root.add_child(_help_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -310
	panel.offset_right = 310
	panel.offset_top = -220
	panel.offset_bottom = 220
	panel.add_theme_stylebox_override("panel", _make_box_style(PARCHMENT, WOOD_BORDER, 3, 14))
	_help_overlay.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "骑士冲杀 2.5D · 操作与玩法说明"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", INK_DARK)
	vb.add_child(hdr)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", INK_DARK)
	body.text = """【骑乘与拼枪】
• 鼠标指向场地即引导战马转向与加速（直道冲锋可达 8.0 极速，急转压弯会卸力掉头，撞墙后 0.3s 强拧可借力折返）。
• 只有金色枪尖戳中敌方身体才造成普攻伤害（冷却 1.5s）；高速对冲触发「拼枪破势」，压制败方反戳伤害 ×0.5！

【钩刺英雄技能（按一次进瞄准，再按同键或左键释放；右键/Esc 取消）】
• 1 钩矛：扇形锁敌生擒拽至枪尖前并重置普攻冷却（≥7 格远距神钩 26 伤；未中 CD 减半）。
• 2 连刺：向前踏步三连穿刺（14/14/22 伤），前两刺减速、终结刺眩晕 0.4s。
• 3 盾冲：高速突进 4.5 格撞飞敌骑，自身保留速度并开启主动撞重击窗。
• 4 蓄势：急刹蓄力后沿活枪尖暴射（最高 16.5 速），0.2s 后可提前左键弹出。
• 5 / 空格 无畏冲锋（必杀）：满 100 能量，后退三步蓄威后沿活枪尖持续加速横扫穿刺！

【两种 2v2 玩法（右上角或按 M 切换）】
• 八杀：先达 8 杀获胜；场内设折返圆桩与定时圣杯神符（伤害/疾速/回血/护盾）。
• 圣坛（占点拔河）：占领并推动移动圣坛至敌方终线，或高速撞击中央铜钟触发寸进！

【快捷键】R 重开本局 · M 切换玩法 · V 切换 2.5D/俯视镜头 · ? 开关本说明"""
	vb.add_child(body)

	var close_btn := _make_hud_btn("知道了")
	close_btn.custom_minimum_size = Vector2(120, 36)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func() -> void: _help_overlay.visible = false)
	vb.add_child(close_btn)


func _build_result_modal(root: Control) -> void:
	_result_overlay = ColorRect.new()
	_result_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.color = Color(0.05, 0.04, 0.03, 0.68)
	_result_overlay.visible = false
	root.add_child(_result_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -320
	panel.offset_right = 320
	panel.offset_top = -205
	panel.offset_bottom = 205
	panel.add_theme_stylebox_override("panel", _make_box_style(PARCHMENT, GOLD, 3, 16))
	_result_overlay.add_child(panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	panel.add_child(hb)

	var standee := TextureRect.new()
	standee.custom_minimum_size = Vector2(185, 340)
	standee.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	standee.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	standee.texture = _load_tex("res://assets/textures/hero_standees/standee-hook.webp")
	hb.add_child(standee)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	hb.add_child(vb)

	_result_title_lbl = Label.new()
	_result_title_lbl.text = "红方胜利!"
	_result_title_lbl.add_theme_font_size_override("font_size", 32)
	_result_title_lbl.add_theme_color_override("font_color", RED_COL)
	vb.add_child(_result_title_lbl)

	_result_reason_lbl = Label.new()
	_result_reason_lbl.text = ""
	_result_reason_lbl.add_theme_font_size_override("font_size", 14)
	_result_reason_lbl.add_theme_color_override("font_color", INK_DARK)
	vb.add_child(_result_reason_lbl)

	_result_stats_lbl = Label.new()
	_result_stats_lbl.text = ""
	_result_stats_lbl.add_theme_font_size_override("font_size", 13)
	_result_stats_lbl.add_theme_color_override("font_color", INK_DARK)
	vb.add_child(_result_stats_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	vb.add_child(btn_row)

	var again_btn := _make_hud_btn("再来一局 (R)")
	again_btn.custom_minimum_size = Vector2(140, 40)
	again_btn.pressed.connect(func() -> void: restart_requested.emit())
	btn_row.add_child(again_btn)

	var sw_btn := _make_hud_btn("切换玩法 (M)")
	sw_btn.custom_minimum_size = Vector2(140, 40)
	sw_btn.pressed.connect(func() -> void: mode_toggle_requested.emit())
	btn_row.add_child(sw_btn)


func toggle_help() -> void:
	_help_overlay.visible = not _help_overlay.visible


func is_modal_open() -> bool:
	return _help_overlay.visible or _result_overlay.visible


func set_camera_label(is_angled: bool) -> void:
	_cam_btn.text = "视角: 2.5D" if is_angled else "视角: 俯视"


func set_mute_label(muted: bool) -> void:
	_mute_btn.text = "音效: 关" if muted else "音效: 开"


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
	var is_control := session.mode == PinballConstants.MODE_CONTROL_POINT
	_mode_btn.text = "玩法: 圣坛" if is_control else "玩法: 八杀"
	_tug_panel.visible = is_control

	if is_control:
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
	else:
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

	# Player hero card
	var p := session.player_body
	_hp_bar.max_value = p.max_hp
	_hp_bar.value = p.hp
	var sh_str := " (+%d盾)" % int(round(p.shield_hp)) if p.shield_hp > 0.5 else ""
	_hp_lbl.text = "HP %d / %d%s" % [int(round(p.hp)), int(round(p.max_hp)), sh_str]
	_speed_bar.value = clampf((p.speed() / p.effective_speed_cap()) * 100.0, 0.0, 100.0)

	var buffs: PackedStringArray = []
	if p.potion_damage_remain > 0.0:
		buffs.append("伤害×1.5 (%.0fs)" % p.potion_damage_remain)
	if p.potion_speed_remain > 0.0 or p.bounty_speed_remain > 0.0:
		buffs.append("疾速")
	if p.active_ram_remain > 0.0:
		buffs.append("重击窗!")
	if session.player_caster.brake_armed:
		buffs.append("蓄势中·左键可提前弹射")
	_buff_lbl.text = " · ".join(buffs) if not buffs.is_empty() else ("速 %.1f · 枪尖%s" % [p.speed(), "就绪" if p.spear_cd_remain <= 0.0 else "CD %.1fs" % p.spear_cd_remain])

	# Skill buttons CD / aiming / ult energy
	var caster := session.player_caster
	var aiming := caster.aiming_slot
	_cancel_btn.visible = aiming != 0 and session.phase != PinballConstants.PHASE_RESULT
	for slot in range(1, 6):
		var idx := slot - 1
		var overlay := _skill_cd_overlays[idx]
		var cd_lbl := _skill_cd_labels[idx]
		var border := _skill_borders[idx]
		if slot == 5:
			var ready := p.ult_energy + PinballConstants.EPS >= PinballConstants.HOOK_ULT_COST
			_ult_fill_bar.value = p.ult_energy
			overlay.visible = not ready
			cd_lbl.text = "" if ready else "%d%%" % int(floor(p.ult_energy))
			border.border_color = Color(1.0, 0.94, 0.35) if (aiming == 5 or ready) else WOOD_BORDER
		else:
			var cd := caster.cds[idx]
			overlay.visible = cd > 0.05
			cd_lbl.text = "%.1f" % cd if cd > 0.05 else ""
			border.border_color = Color(1.0, 0.90, 0.28) if (aiming == slot or (slot == 4 and caster.brake_armed)) else WOOD_BORDER

	# Countdown & Respawn panels
	_countdown_panel.visible = session.phase == PinballConstants.PHASE_COUNTDOWN
	if _countdown_panel.visible:
		_countdown_lbl.text = "%d" % maxi(1, int(ceil(session.countdown_remain)))

	_respawn_panel.visible = (not p.in_play) and session.phase != PinballConstants.PHASE_RESULT
	if _respawn_panel.visible:
		_respawn_lbl.text = "阵亡 · 复活还需 %.1f 秒" % p.respawn_remain

	# Result panel
	if session.phase == PinballConstants.PHASE_RESULT:
		if not _result_overlay.visible:
			_populate_result(session)
			_result_overlay.visible = true
	else:
		_result_overlay.visible = false

	# Update toasts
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

	# Update 3D-projected floating combat numbers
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
	if session.winner == "red":
		_result_title_lbl.text = "红方凯旋!"
		_result_title_lbl.add_theme_color_override("font_color", RED_COL)
	elif session.winner == "blue":
		_result_title_lbl.text = "蓝方获胜"
		_result_title_lbl.add_theme_color_override("font_color", BLUE_COL)
	else:
		_result_title_lbl.text = "势均力敌 · 平局"
		_result_title_lbl.add_theme_color_override("font_color", GOLD)

	_result_reason_lbl.text = session.win_reason
	var lines: PackedStringArray = ["单位     击破/阵亡/助攻   造成伤害"]
	for b in session.bodies:
		var me := "(你)" if b.is_player else "    "
		lines.append("%s%s   %d / %d / %d         %d" % [b.label, me, b.kills, b.deaths, b.assists, int(round(b.damage_dealt))])
	_result_stats_lbl.text = "\n".join(lines)
