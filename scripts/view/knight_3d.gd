class_name Knight3D
extends Node3D

## Articulated 3D mounted creature & armored knight rig:
## - Loads sculpted Blender 4.0 .glb hero models (assets/models/heroes/hero_<id>.glb)
##   and enhances every surface with BattleMaterials PBR micro-detail normal maps,
##   cel-shaded toon lighting, warm rim light, and crisp inverted-hull comic ink outlines.
## - Binds Blender hierarchy pivots (NeckPivot, TailPivot, LegFL..HR, WingL/R, CapePivot,
##   OrnamentSpin, WeaponRoot) for 60Hz procedural animation & independent weapon aiming.
## - Uses sculpted Blender golden_crown.glb for Bosses, Kill-Streak Kings & Bounty Leaders.

static var _hero_glb_cache: Dictionary = {} # hero_id -> PackedScene
static var _crown_glb_cache: PackedScene = null

var unit_id: int = 0
var uses_blender_glb: bool = false
var _team: String = "red"
var _is_player: bool = false
var _hero_id: String = "hook"
var _chassis_scale: float = 1.0
var _rider_seat_y: float = 1.18

var _tilt_pivot: Node3D
var _horse_root: Node3D
var _neck_pivot: Node3D
var _tail_pivot: Node3D
var _leg_fl: Node3D
var _leg_fr: Node3D
var _leg_hl: Node3D
var _leg_hr: Node3D
var _wing_l: Node3D = null
var _wing_r: Node3D = null
var _cape_pivot: Node3D = null
var _ornament_spin: Node3D = null
var _lance_pivot: Node3D

var _barding_mats: Array[StandardMaterial3D] = []
var _weapon_tip_mats: Array[StandardMaterial3D] = []
var _armor_mat: StandardMaterial3D
var _barding_mat: StandardMaterial3D
var _accent_mat: StandardMaterial3D

var _ram_aura: MeshInstance3D
var _shield_bubble: MeshInstance3D
var _damage_aura: MeshInstance3D
var _ring_aura: MeshInstance3D
var _orbit_pivot: Node3D
var _player_pointer: MeshInstance3D
var _streak_crown: Node3D

# Overhead 3D status bar
var _hud_anchor: Node3D
var _hp_fill: MeshInstance3D
var _hp_fill_mat: StandardMaterial3D
var _shield_fill: MeshInstance3D
var _name_label: Label3D
var _status_label: Label3D

var _gait_phase: float = 0.0
var _anim_time: float = 0.0
var _base_barding_color: Color = Color(0.84, 0.18, 0.16)
var _base_armor_color: Color = Color(0.82, 0.84, 0.88)
var _hero_accent: Color = Color(0.95, 0.72, 0.22)


static func _load_hero_glb(hero_id: String) -> PackedScene:
	if _hero_glb_cache.has(hero_id):
		return _hero_glb_cache[hero_id]
	var path := "res://assets/models/heroes/hero_%s.glb" % hero_id
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is PackedScene:
			_hero_glb_cache[hero_id] = res
			return res
	return null


static func _load_crown_glb() -> PackedScene:
	if _crown_glb_cache != null:
		return _crown_glb_cache
	var path := "res://assets/models/props/golden_crown.glb"
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is PackedScene:
			_crown_glb_cache = res
			return res
	return null


static func _clear_owner_recursive(node: Node) -> void:
	node.owner = null
	for ch in node.get_children():
		_clear_owner_recursive(ch)


func setup(body: KnightBody) -> void:
	unit_id = body.id
	_team = body.team
	_is_player = body.is_player
	_hero_id = body.hero_id
	var info := HeroCatalog.get_hero_info(_hero_id)
	_hero_accent = info.get("accent", Color(0.95, 0.72, 0.22))
	_base_barding_color = ModeCatalog.team_color(_team)
	_base_armor_color = Color(0.86, 0.84, 0.82) if _team == "red" else Color(0.80, 0.84, 0.90)
	_build_rig(body, info)


func _mat(col: Color, rough: float = 0.55, metal: float = 0.1, em_col: Color = Color.BLACK, em_e: float = 0.0, alpha: bool = false, use_outline: bool = true) -> StandardMaterial3D:
	return KnightMountBuilder.make_mat(col, rough, metal, em_col, em_e, alpha, use_outline)


func _build_rig(body: KnightBody, _info: Dictionary) -> void:
	_chassis_scale = body.boss_scale if body.is_boss else clampf(body.radius / PinballConstants.BALL_RADIUS, 0.90, 1.12)
	_barding_mats.clear()
	_weapon_tip_mats.clear()

	# Soft ground contact shadow
	var shadow := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = body.radius * 0.98
	sm.bottom_radius = body.radius * 0.98
	sm.height = 0.02
	shadow.mesh = sm
	shadow.position.y = 0.015
	shadow.material_override = _mat(Color(0.05, 0.07, 0.05, 0.36), 1.0, 0.0, Color.BLACK, 0.0, true, false)
	add_child(shadow)

	# Team base ring
	var team_ring := MeshInstance3D.new()
	var trm := TorusMesh.new()
	trm.inner_radius = body.radius * 0.88
	trm.outer_radius = body.radius * 1.00
	trm.rings = 28
	trm.ring_segments = 6
	team_ring.mesh = trm
	team_ring.scale = Vector3(1.0, 0.14, 1.0)
	team_ring.position.y = 0.035
	var ring_col := Color(0.96, 0.24, 0.18) if body.is_boss else _base_barding_color
	team_ring.material_override = _mat(
		Color(ring_col.r, ring_col.g, ring_col.b, 0.78),
		0.4,
		0.2,
		ring_col,
		0.65 if body.is_boss else 0.35,
		true,
		false
	)
	add_child(team_ring)

	_tilt_pivot = Node3D.new()
	add_child(_tilt_pivot)

	_horse_root = Node3D.new()
	_horse_root.scale = Vector3.ONE * _chassis_scale
	_tilt_pivot.add_child(_horse_root)

	_lance_pivot = Node3D.new()
	add_child(_lance_pivot)

	# 1. Try loading sculpted Blender 4.0 GLB model first
	var glb_scene := _load_hero_glb(_hero_id)
	if glb_scene != null:
		var inst := glb_scene.instantiate() as Node3D
		if inst != null:
			var m_node := inst.find_child("MountRoot", true, false) as Node3D
			var w_node := inst.find_child("WeaponRoot", true, false) as Node3D
			if m_node != null and w_node != null:
				uses_blender_glb = true
				_clear_owner_recursive(m_node)
				m_node.get_parent().remove_child(m_node)
				_horse_root.add_child(m_node)

				_clear_owner_recursive(w_node)
				w_node.get_parent().remove_child(w_node)
				w_node.position = Vector3.ZERO
				w_node.scale = Vector3.ONE * _chassis_scale
				_lance_pivot.add_child(w_node)
				inst.free()

				_neck_pivot = m_node.find_child("NeckPivot", true, false) as Node3D
				_tail_pivot = m_node.find_child("TailPivot", true, false) as Node3D
				_leg_fl = m_node.find_child("LegFL", true, false) as Node3D
				_leg_fr = m_node.find_child("LegFR", true, false) as Node3D
				_leg_hl = m_node.find_child("LegHL", true, false) as Node3D
				_leg_hr = m_node.find_child("LegHR", true, false) as Node3D
				_wing_l = m_node.find_child("WingL", true, false) as Node3D
				_wing_r = m_node.find_child("WingR", true, false) as Node3D
				_cape_pivot = m_node.find_child("CapePivot", true, false) as Node3D
				_ornament_spin = m_node.find_child("OrnamentSpin", true, false) as Node3D

				var rider_n := m_node.find_child("RiderRoot", true, false) as Node3D
				_rider_seat_y = rider_n.position.y if rider_n != null else 1.18

				var enh_m := BattleMaterials.enhance_hero_glb(_horse_root, body, _hero_accent, _base_barding_color)
				var enh_w := BattleMaterials.enhance_hero_glb(_lance_pivot, body, _hero_accent, _base_barding_color)
				_barding_mats.append_array(enh_m["barding_mats"])
				_barding_mats.append_array(enh_w["barding_mats"])
				_weapon_tip_mats.append_array(enh_m["weapon_tip_mats"])
				_weapon_tip_mats.append_array(enh_w["weapon_tip_mats"])
			else:
				inst.free()

	# 2. Procedural fallback if GLB was not present
	if not uses_blender_glb:
		_barding_mat = _mat(Color(0.34, 0.10, 0.42) if body.is_boss else _base_barding_color, 0.45, 0.20)
		_armor_mat = _mat(Color(0.26, 0.24, 0.30) if body.is_boss else _base_armor_color, 0.26, 0.86)
		_accent_mat = _mat(Color(1.0, 0.78, 0.18) if body.is_boss else _hero_accent, 0.22, 0.82, _hero_accent, 0.65 if body.is_boss else 0.45)
		_barding_mats.append(_barding_mat)

		var m_res := KnightMountBuilder.build_mount(_horse_root, _hero_id, body, _barding_mat, _armor_mat, _accent_mat)
		_neck_pivot = m_res["neck_pivot"]
		_tail_pivot = m_res["tail_pivot"]
		_wing_l = m_res.get("wing_l", null)
		_wing_r = m_res.get("wing_r", null)
		_rider_seat_y = float(m_res.get("rider_seat_y", 1.20))
		var legs: Array = m_res["legs"]
		_leg_fl = legs[0]
		_leg_fr = legs[1]
		_leg_hl = legs[2]
		_leg_hr = legs[3]

		var rider := Node3D.new()
		rider.position = Vector3(-0.04, _rider_seat_y, 0.0)
		_horse_root.add_child(rider)
		var r_res := KnightRiderBuilder.build_rider(rider, _hero_id, _barding_mat, _armor_mat, _accent_mat, body.is_boss)
		_cape_pivot = r_res.get("cape_pivot", null)
		_ornament_spin = r_res.get("ornament_spin", null)

		var tip_dist := CombatDamage.spear_tip_dist(body)
		var tip_mat := KnightRiderBuilder.build_weapon(_lance_pivot, _hero_id, _hero_accent, tip_dist)
		_weapon_tip_mats.append(tip_mat)

	_lance_pivot.position = Vector3(0.0, (_rider_seat_y + 0.28) * _chassis_scale, 0.0)

	# Active Ram / Ult flame ring
	_ram_aura = MeshInstance3D.new()
	var ram_mesh := TorusMesh.new()
	ram_mesh.inner_radius = 0.95 * _chassis_scale
	ram_mesh.outer_radius = 1.24 * _chassis_scale
	_ram_aura.mesh = ram_mesh
	_ram_aura.scale = Vector3(1.0, 0.20, 1.0)
	_ram_aura.position.y = 0.10
	_ram_aura.material_override = _mat(Color(1.0, 0.72, 0.18, 0.82), 0.3, 0.0, Color(1.0, 0.68, 0.12), 1.8, true, false)
	_ram_aura.visible = false
	add_child(_ram_aura)

	# Shield bubble
	_shield_bubble = MeshInstance3D.new()
	var sbm := SphereMesh.new()
	sbm.radius = 1.18 * _chassis_scale
	_shield_bubble.mesh = sbm
	_shield_bubble.position.y = 1.05 * _chassis_scale
	_shield_bubble.material_override = _mat(Color(0.24, 0.82, 0.96, 0.24), 0.2, 0.0, Color(0.24, 0.85, 1.0), 0.9, true, false)
	_shield_bubble.visible = false
	add_child(_shield_bubble)

	# Damage potion aura
	_damage_aura = MeshInstance3D.new()
	var dam := TorusMesh.new()
	dam.inner_radius = 0.70
	dam.outer_radius = 0.85
	_damage_aura.mesh = dam
	_damage_aura.scale = Vector3(1.0, 0.2, 1.0)
	_damage_aura.position.y = 0.14
	_damage_aura.material_override = _mat(Color(0.98, 0.32, 0.14, 0.75), 0.3, 0.0, Color(1.0, 0.32, 0.12), 1.5, true, false)
	_damage_aura.visible = false
	add_child(_damage_aura)

	# Ring 1 (辉环) 3.4m magnetic aura
	_ring_aura = MeshInstance3D.new()
	var rga := TorusMesh.new()
	rga.inner_radius = 3.25
	rga.outer_radius = 3.45
	_ring_aura.mesh = rga
	_ring_aura.scale = Vector3(1.0, 0.18, 1.0)
	_ring_aura.position.y = 0.12
	_ring_aura.material_override = _mat(Color(0.24, 0.88, 1.0, 0.65), 0.2, 0.0, Color(0.24, 0.90, 1.0), 1.8, true, false)
	_ring_aura.visible = false
	add_child(_ring_aura)

	# Gale 5 (暴风骑阵) 3 orbiting scythe blades
	_orbit_pivot = Node3D.new()
	_orbit_pivot.position.y = 0.95
	_orbit_pivot.visible = false
	add_child(_orbit_pivot)
	var orb_mat := _mat(Color(0.28, 0.98, 0.84), 0.2, 0.6, Color(0.28, 0.98, 0.84), 2.0)
	for i in range(3):
		var ang := TAU * float(i) / 3.0
		var blade := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(0.95, 0.12, 0.32)
		blade.mesh = bm2
		blade.position = Vector3(cos(ang) * 2.85, 0.0, sin(ang) * 2.85)
		blade.rotation.y = -ang
		blade.material_override = orb_mat
		_orbit_pivot.add_child(blade)

	# Overhead Billboard HUD anchor
	_hud_anchor = Node3D.new()
	_hud_anchor.position = Vector3(0.0, 2.88 * _chassis_scale, 0.0)
	add_child(_hud_anchor)

	var bar_bg := MeshInstance3D.new()
	var bgm := QuadMesh.new()
	bgm.size = Vector2(1.66, 0.22)
	bar_bg.mesh = bgm
	var bg_mat := _mat(Color(0.10, 0.08, 0.06, 0.85), 1.0, 0.0, Color.BLACK, 0.0, true, false)
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.no_depth_test = true
	bar_bg.material_override = bg_mat
	_hud_anchor.add_child(bar_bg)

	_hp_fill = MeshInstance3D.new()
	var hfm := QuadMesh.new()
	hfm.size = Vector2(1.56, 0.14)
	_hp_fill.mesh = hfm
	var hp_col := Color(0.24, 0.86, 0.42) if _is_player else (_base_barding_color.lightened(0.15))
	_hp_fill_mat = _mat(hp_col, 1.0, 0.0, hp_col, 0.45, false, false)
	_hp_fill_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_fill_mat.no_depth_test = true
	_hp_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hp_fill.material_override = _hp_fill_mat
	_hp_fill.position.z = 0.01
	_hud_anchor.add_child(_hp_fill)

	_shield_fill = MeshInstance3D.new()
	var sfm := QuadMesh.new()
	sfm.size = Vector2(1.56, 0.07)
	_shield_fill.mesh = sfm
	var sf_mat := _mat(Color(0.32, 0.90, 1.0), 1.0, 0.0, Color(0.32, 0.90, 1.0), 0.6, false, false)
	sf_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sf_mat.no_depth_test = true
	sf_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shield_fill.material_override = sf_mat
	_shield_fill.position.y = 0.12
	_shield_fill.visible = false
	_hud_anchor.add_child(_shield_fill)

	_name_label = Label3D.new()
	_name_label.text = body.label
	_name_label.font_size = 42
	_name_label.pixel_size = 0.0082
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.no_depth_test = true
	_name_label.outline_size = 8
	_name_label.outline_modulate = Color(0.08, 0.06, 0.04)
	_name_label.modulate = Color(1.0, 0.92, 0.62) if _is_player else Color(0.98, 0.96, 0.92)
	_name_label.position = Vector3(0.0, 0.34, 0.0)
	_hud_anchor.add_child(_name_label)

	_status_label = Label3D.new()
	_status_label.text = ""
	_status_label.font_size = 38
	_status_label.pixel_size = 0.0075
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.no_depth_test = true
	_status_label.outline_size = 6
	_status_label.outline_modulate = Color(0.1, 0.06, 0.04)
	_status_label.modulate = Color(1.0, 0.85, 0.25)
	_status_label.position = Vector3(0.0, 0.64, 0.0)
	_hud_anchor.add_child(_status_label)

	if _is_player:
		_player_pointer = MeshInstance3D.new()
		var p_cone := CylinderMesh.new()
		p_cone.top_radius = 0.0
		p_cone.bottom_radius = 0.22
		p_cone.height = 0.38
		p_cone.radial_segments = 4
		_player_pointer.mesh = p_cone
		_player_pointer.rotation_degrees.x = 180.0
		_player_pointer.position = Vector3(0.0, 0.84, 0.0)
		_player_pointer.material_override = _mat(Color(1.0, 0.86, 0.18), 0.25, 0.6, Color(1.0, 0.82, 0.14), 0.9)
		_hud_anchor.add_child(_player_pointer)

	# Sculpted Blender 5-Point Golden Crown for Bosses / Kill-Streak / Bounty Kings!
	var crown_glb := _load_crown_glb()
	if crown_glb != null:
		_streak_crown = crown_glb.instantiate() as Node3D
		BattleMaterials.enhance_prop_glb(_streak_crown, true)
		_streak_crown.scale = Vector3.ONE * 1.15
	else:
		var cm_inst := MeshInstance3D.new()
		var crown_m := TorusMesh.new()
		crown_m.inner_radius = 0.18
		crown_m.outer_radius = 0.28
		cm_inst.mesh = crown_m
		cm_inst.material_override = _mat(Color(1.0, 0.84, 0.15), 0.2, 0.9, Color(1.0, 0.78, 0.12), 1.2)
		_streak_crown = cm_inst
	_streak_crown.position = Vector3(0.0, 0.68, 0.0)
	_streak_crown.visible = false
	_hud_anchor.add_child(_streak_crown)


func sync_from_body(body: KnightBody, dt: float) -> void:
	_anim_time += dt
	visible = body.in_play
	if not body.in_play:
		return

	position = PinballConstants.logic_to_world(body.pos, 0.0)
	var body_yaw := PinballConstants.logic_dir_to_yaw(body.facing)
	_tilt_pivot.rotation.y = body_yaw

	var spd := body.speed()
	_gait_phase += dt * clampf(spd * 2.1, 2.2, 18.0)
	var stride_amp := clampf(spd / maxf(1.0, body.speed_cap), 0.15, 1.0)
	_horse_root.position.y = body.airborne_height + absf(sin(_gait_phase)) * 0.11 * stride_amp
	_horse_root.rotation.x = -body.turn_lean * 0.26
	var pitch_up := body.reining_intensity * 0.20 + (0.28 if body.active_skill_state == "brake" else 0.0)
	_horse_root.rotation.z = pitch_up

	var swing := 0.62 * stride_amp
	if _leg_fl != null:
		_leg_fl.rotation.z = sin(_gait_phase) * swing
	if _leg_fr != null:
		_leg_fr.rotation.z = sin(_gait_phase + 0.55) * swing
	if _leg_hl != null:
		_leg_hl.rotation.z = sin(_gait_phase + PI) * swing
	if _leg_hr != null:
		_leg_hr.rotation.z = sin(_gait_phase + PI + 0.55) * swing
	var tail_amp := 0.42 if (_hero_id == "arc" or _hero_id == "prism") else 0.28
	if _tail_pivot != null:
		_tail_pivot.rotation.y = sin(_gait_phase * 0.75) * tail_amp
	if _neck_pivot != null:
		_neck_pivot.rotation.z = sin(_gait_phase) * 0.08 * stride_amp

	# Articulated Wing Flapping (Griffin & Winged Wind Steed)
	if _wing_l != null and _wing_r != null:
		var flap_speed := 6.5 if body.airborne_height > 0.1 else (4.2 + stride_amp * 4.5)
		var flap_amp := 0.42 if _hero_id == "chain" else 0.26
		var flap := sin(_anim_time * flap_speed) * flap_amp
		_wing_l.rotation.x = flap
		_wing_r.rotation.x = -flap

	# Dynamic Cape / Scarf Billow & Turn Sway
	if _cape_pivot != null:
		var speed_lift := clampf(spd / 9.0, 0.0, 1.0) * 0.65
		var flutter := sin(_anim_time * (8.0 + spd * 1.4)) * (0.06 + 0.10 * stride_amp)
		_cape_pivot.rotation.z = -(speed_lift + flutter)
		_cape_pivot.rotation.y = -body.turn_lean * 0.35

	# Hero Signature Spinning Ornament (Prism Armillary Sphere / Gale Wind Chakram / Ring Halo)
	if _ornament_spin != null:
		if _hero_id == "prism":
			_ornament_spin.rotation.y += dt * 2.8
			_ornament_spin.rotation.x += dt * 1.6
		elif _hero_id == "gale":
			_ornament_spin.rotation.z += dt * 7.5
		else:
			_ornament_spin.rotation.x += dt * 1.8

	var spear_dir := CombatDamage.spear_aim_dir(body)
	_lance_pivot.rotation.y = PinballConstants.logic_dir_to_yaw(spear_dir)
	var thrust_offset := 0.0
	if body.active_skill_state == "stab":
		thrust_offset = 0.45 * absf(sin(_anim_time * 28.0))
	elif body.active_skill_state == "ult_charge" or body.active_skill_state == "ult_meteor":
		thrust_offset = 0.28
	_lance_pivot.position.y = (_rider_seat_y + 0.28) * _chassis_scale + _horse_root.position.y * 0.6
	_lance_pivot.position.x = spear_dir.x * thrust_offset
	_lance_pivot.position.z = spear_dir.y * thrust_offset

	var cd_ready := body.spear_cd_remain <= 0.0
	var is_powered := (
		body.active_skill_state.begins_with("ult_")
		or body.active_ram_remain > 0.0
		or body.arc_graze_remain > 0.0
		or body.quake_crush_remain > 0.0
		or body.prism_stacks > 0
	)
	for tip_mat in _weapon_tip_mats:
		if is_powered:
			tip_mat.albedo_color = Color(1.0, 0.94, 0.55)
			tip_mat.emission_enabled = true
			tip_mat.emission = _hero_accent.lightened(0.25)
			tip_mat.emission_energy_multiplier = 3.2
		elif cd_ready:
			tip_mat.albedo_color = _hero_accent.lightened(0.25)
			tip_mat.emission_enabled = true
			tip_mat.emission = _hero_accent
			tip_mat.emission_energy_multiplier = 1.2
		else:
			tip_mat.albedo_color = Color(0.55, 0.52, 0.46)
			tip_mat.emission_energy_multiplier = 0.0

	var flash_on := false
	var flash_col := Color.BLACK
	var flash_e := 0.0
	if body.hit_flash_remain > 0.0:
		flash_on = true
		flash_col = Color(1.0, 0.85, 0.75)
		flash_e = 1.6
	elif body.heal_flash_remain > 0.0:
		flash_on = true
		flash_col = Color(0.32, 0.96, 0.52)
		flash_e = 1.4
	elif body.phasing_remain > 0.0:
		flash_on = true
		flash_col = Color(0.76, 0.48, 1.0)
		flash_e = 1.8
	elif body.invincible_remain > 0.0 or body.refract_remain > 0.0:
		flash_on = true
		flash_col = Color(1.0, 0.96, 0.78)
		flash_e = 0.5 + 0.5 * absf(sin(_anim_time * 16.0))
	for bm in _barding_mats:
		bm.emission_enabled = flash_on
		if flash_on:
			bm.emission = flash_col
			bm.emission_energy_multiplier = flash_e

	_ram_aura.visible = body.active_ram_remain > 0.0 or body.active_skill_state.begins_with("ult_") or body.active_skill_state == "brake" or body.thorn_remain > 0.0
	if _ram_aura.visible:
		var pulse := 1.0 + 0.08 * sin(_anim_time * 18.0)
		_ram_aura.scale = Vector3(pulse, 0.22, pulse)
	_shield_bubble.visible = (body.shield_hp > 0.0 and body.shield_remain > 0.0) or body.damage_taken_mul_remain > 0.0
	_damage_aura.visible = body.potion_damage_remain > 0.0
	_ring_aura.visible = body.ring_glow_remain > 0.0
	if _ring_aura.visible:
		_ring_aura.rotation.y += dt * 3.0

	_orbit_pivot.visible = body.active_skill_state == "ult_orbit"
	if _orbit_pivot.visible:
		_orbit_pivot.rotation.y = -body.active_skill_progress

	var hp_ratio := clampf(body.hp / maxf(1.0, body.max_hp), 0.0, 1.0)
	_hp_fill.scale.x = maxf(0.001, hp_ratio)
	_hp_fill.position.x = -(1.0 - hp_ratio) * 0.78
	if _is_player:
		_hp_fill_mat.albedo_color = Color(0.24, 0.86, 0.42) if hp_ratio > 0.35 else Color(0.96, 0.36, 0.20)
		_hp_fill_mat.emission = _hp_fill_mat.albedo_color

	var has_shield := body.shield_hp > 0.0 and body.shield_remain > 0.0
	_shield_fill.visible = has_shield
	if has_shield:
		var sr := clampf(body.shield_hp / PinballConstants.POTION_SHIELD, 0.0, 1.0)
		_shield_fill.scale.x = maxf(0.001, sr)
		_shield_fill.position.x = -(1.0 - sr) * 0.78

	if _player_pointer != null:
		_player_pointer.position.y = 0.84 + sin(_anim_time * 5.0) * 0.08
		_player_pointer.rotation.y += dt * 1.6

	_streak_crown.visible = body.is_boss or body.kill_streak >= PinballConstants.BOUNTY_STREAK_MIN or body.bounty_stars >= 4
	if _streak_crown.visible:
		_streak_crown.rotation.y += dt * 2.4

	if body.bomb_carrier_active:
		_status_label.text = "🔥炙弹!"
	elif body.stun_remain > 0.0:
		_status_label.text = "眩晕"
	elif body.pin_remain > 0.0:
		_status_label.text = "定身"
	elif body.silence_remain > 0.0:
		_status_label.text = "沉默"
	elif body.steer_lock_remain > 0.0:
		_status_label.text = "锁舵"
	elif body.arc_mark_remain > 0.0:
		_status_label.text = "雷印!"
	elif body.phasing_remain > 0.0:
		_status_label.text = "雷影"
	elif body.refract_remain > 0.0:
		_status_label.text = "折光"
	elif body.thorn_remain > 0.0:
		_status_label.text = "刺盾"
	elif body.active_skill_state == "brake":
		_status_label.text = "蓄势!"
	elif body.active_skill_state == "ring_slide_charged":
		_status_label.text = "超导就绪!"
	elif body.active_skill_state == "ult_back":
		_status_label.text = "无畏蓄威!"
	elif body.active_skill_state == "ult_charge":
		_status_label.text = "无畏冲锋!"
	elif body.active_skill_state == "ult_meteor":
		_status_label.text = "陨星贯阵!"
	elif body.active_skill_state == "ult_orbit":
		_status_label.text = "暴风骑阵!"
	elif body.active_skill_state == "ult_comet":
		_status_label.text = "星轨狂飙!"
	elif body.invincible_remain > 0.0:
		_status_label.text = "无敌"
	else:
		_status_label.text = ""
