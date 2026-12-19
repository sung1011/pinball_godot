class_name Knight3D
extends Node3D

## Articulated 3D mounted warhorse & armored knight rig:
## - Driven directly by KnightBody physics state (gallop stride, turn banking, reining pitch, lance aim swivel)
## - Lance tip sits at exact logical SPEAR_TIP_DIST (2.24)
## - Overhead billboard HP/Shield bar, kill-streak crown, active-ram & shield auras, and local player golden pointer

var unit_id: int = 0
var _team: String = "red"
var _is_player: bool = false

var _tilt_pivot: Node3D
var _horse_root: Node3D
var _neck_pivot: Node3D
var _tail_pivot: Node3D
var _leg_fl: Node3D
var _leg_fr: Node3D
var _leg_hl: Node3D
var _leg_hr: Node3D
var _lance_pivot: Node3D
var _lance_tip_mat: StandardMaterial3D
var _armor_mat: StandardMaterial3D
var _barding_mat: StandardMaterial3D

var _ram_aura: MeshInstance3D
var _shield_bubble: MeshInstance3D
var _damage_aura: MeshInstance3D
var _player_pointer: MeshInstance3D
var _streak_crown: MeshInstance3D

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


func setup(body: KnightBody) -> void:
	unit_id = body.id
	_team = body.team
	_is_player = body.is_player
	_base_barding_color = Color(0.84, 0.18, 0.16) if _team == "red" else Color(0.18, 0.42, 0.88)
	_base_armor_color = Color(0.86, 0.84, 0.82) if _team == "red" else Color(0.78, 0.84, 0.92)
	_build_rig(body)


func _mat(col: Color, rough: float = 0.55, metal: float = 0.1, em_col: Color = Color.BLACK, em_e: float = 0.0, alpha: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if em_e > 0.0:
		m.emission_enabled = true
		m.emission = em_col
		m.emission_energy_multiplier = em_e
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _build_rig(body: KnightBody) -> void:
	# Soft ground contact ring/shadow
	var shadow := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = body.radius * 0.95
	sm.bottom_radius = body.radius * 0.95
	sm.height = 0.02
	shadow.mesh = sm
	shadow.position.y = 0.015
	shadow.material_override = _mat(Color(0.05, 0.07, 0.05, 0.36), 1.0, 0.0, Color.BLACK, 0.0, true)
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
	team_ring.material_override = _mat(
		Color(_base_barding_color.r, _base_barding_color.g, _base_barding_color.b, 0.72),
		0.4,
		0.2,
		_base_barding_color,
		0.35,
		true
	)
	add_child(team_ring)

	_tilt_pivot = Node3D.new()
	add_child(_tilt_pivot)

	_horse_root = Node3D.new()
	_tilt_pivot.add_child(_horse_root)

	var horse_coat := _mat(Color(0.95, 0.94, 0.90), 0.74, 0.02)
	var mane_mat := _mat(Color(0.32, 0.25, 0.18), 0.85, 0.0)
	var hoof_mat := _mat(Color(0.20, 0.16, 0.13), 0.65, 0.1)
	var leather_mat := _mat(Color(0.36, 0.20, 0.10), 0.75, 0.05)
	_barding_mat = _mat(_base_barding_color, 0.50, 0.12)
	_armor_mat = _mat(_base_armor_color, 0.28, 0.82)
	var gold_mat := _mat(Color(0.94, 0.76, 0.24), 0.25, 0.88)

	# Horse torso
	var barrel := MeshInstance3D.new()
	var bm := CapsuleMesh.new()
	bm.radius = 0.36
	bm.height = 1.48
	barrel.mesh = bm
	barrel.rotation_degrees.z = 90.0
	barrel.position = Vector3(0.0, 0.82, 0.0)
	barrel.material_override = horse_coat
	_horse_root.add_child(barrel)

	# Heraldic caparison cloth draped across flanks
	var barding := MeshInstance3D.new()
	var bdm := BoxMesh.new()
	bdm.size = Vector3(1.16, 0.44, 0.78)
	barding.mesh = bdm
	barding.position = Vector3(-0.04, 0.78, 0.0)
	barding.material_override = _barding_mat
	_horse_root.add_child(barding)

	# Saddle
	var saddle := MeshInstance3D.new()
	var sadm := BoxMesh.new()
	sadm.size = Vector3(0.48, 0.16, 0.56)
	saddle.mesh = sadm
	saddle.position = Vector3(-0.06, 1.15, 0.0)
	saddle.material_override = leather_mat
	_horse_root.add_child(saddle)

	# Articulated horse neck & head
	_neck_pivot = Node3D.new()
	_neck_pivot.position = Vector3(0.55, 0.96, 0.0)
	_horse_root.add_child(_neck_pivot)

	var neck := MeshInstance3D.new()
	var nm := CapsuleMesh.new()
	nm.radius = 0.20
	nm.height = 0.66
	neck.mesh = nm
	neck.rotation_degrees.z = -32.0
	neck.position = Vector3(0.18, 0.24, 0.0)
	neck.material_override = horse_coat
	_neck_pivot.add_child(neck)

	var head := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.50, 0.25, 0.24)
	head.mesh = hm
	head.rotation_degrees.z = -18.0
	head.position = Vector3(0.44, 0.45, 0.0)
	head.material_override = horse_coat
	_neck_pivot.add_child(head)

	# Steel chanfron (horse forehead armor)
	var chanfron := MeshInstance3D.new()
	var chm := BoxMesh.new()
	chm.size = Vector3(0.32, 0.10, 0.26)
	chanfron.mesh = chm
	chanfron.rotation_degrees.z = -18.0
	chanfron.position = Vector3(0.48, 0.54, 0.0)
	chanfron.material_override = _armor_mat
	_neck_pivot.add_child(chanfron)

	var mane := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(0.16, 0.52, 0.10)
	mane.mesh = mm
	mane.rotation_degrees.z = -32.0
	mane.position = Vector3(0.06, 0.30, 0.0)
	mane.material_override = mane_mat
	_neck_pivot.add_child(mane)

	# Tail
	_tail_pivot = Node3D.new()
	_tail_pivot.position = Vector3(-0.74, 0.90, 0.0)
	_horse_root.add_child(_tail_pivot)
	var tail := MeshInstance3D.new()
	var tlm := CapsuleMesh.new()
	tlm.radius = 0.09
	tlm.height = 0.62
	tail.mesh = tlm
	tail.rotation_degrees.z = 38.0
	tail.position = Vector3(-0.18, -0.22, 0.0)
	tail.material_override = mane_mat
	_tail_pivot.add_child(tail)

	# Four articulated legs
	_leg_fl = _make_leg(Vector3(0.45, 0.62, -0.23), horse_coat, hoof_mat)
	_leg_fr = _make_leg(Vector3(0.45, 0.62, 0.23), horse_coat, hoof_mat)
	_leg_hl = _make_leg(Vector3(-0.48, 0.62, -0.23), horse_coat, hoof_mat)
	_leg_hr = _make_leg(Vector3(-0.48, 0.62, 0.23), horse_coat, hoof_mat)

	# Armored Knight Rider
	var rider := Node3D.new()
	rider.position = Vector3(-0.04, 1.22, 0.0)
	_horse_root.add_child(rider)

	var cuirass := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.24
	cm.bottom_radius = 0.20
	cm.height = 0.58
	cuirass.mesh = cm
	cuirass.position.y = 0.28
	cuirass.material_override = _armor_mat
	rider.add_child(cuirass)

	# Heraldic surcoat tabard
	var tabard := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3(0.32, 0.44, 0.40)
	tabard.mesh = tbm
	tabard.position.y = 0.24
	tabard.material_override = _barding_mat
	rider.add_child(tabard)

	# Pauldrons
	for sz in [-0.28, 0.28]:
		var pauldron := MeshInstance3D.new()
		var pm := SphereMesh.new()
		pm.radius = 0.14
		pauldron.mesh = pm
		pauldron.position = Vector3(0.0, 0.48, sz)
		pauldron.material_override = _armor_mat
		rider.add_child(pauldron)

	# Great Helm + Plume Crest
	var helm := MeshInstance3D.new()
	var hlm := CylinderMesh.new()
	hlm.top_radius = 0.17
	hlm.bottom_radius = 0.18
	hlm.height = 0.30
	helm.mesh = hlm
	helm.position.y = 0.72
	helm.material_override = _armor_mat
	rider.add_child(helm)

	var visor := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(0.10, 0.05, 0.24)
	visor.mesh = vm
	visor.position = Vector3(0.14, 0.73, 0.0)
	visor.material_override = gold_mat
	rider.add_child(visor)

	var plume := MeshInstance3D.new()
	var plm := CapsuleMesh.new()
	plm.radius = 0.08
	plm.height = 0.42
	plume.mesh = plm
	plume.rotation_degrees.z = 55.0
	plume.position = Vector3(-0.12, 0.95, 0.0)
	plume.material_override = _barding_mat
	rider.add_child(plume)

	# Left-side Heraldic Kite Shield
	var shield := MeshInstance3D.new()
	var shm := BoxMesh.new()
	shm.size = Vector3(0.36, 0.48, 0.08)
	shield.mesh = shm
	shield.position = Vector3(0.16, 0.36, -0.34)
	shield.rotation_degrees.y = -18.0
	shield.material_override = _barding_mat
	rider.add_child(shield)

	var shield_rim := MeshInstance3D.new()
	var srm := BoxMesh.new()
	srm.size = Vector3(0.20, 0.28, 0.10)
	shield_rim.mesh = srm
	shield_rim.position = Vector3(0.16, 0.36, -0.34)
	shield_rim.rotation_degrees.y = -18.0
	shield_rim.material_override = gold_mat
	rider.add_child(shield_rim)

	# Independent Lance Aim Pivot (points along body's live spear_aim_dir, tip at exact 2.24m!)
	_lance_pivot = Node3D.new()
	_lance_pivot.position = Vector3(0.0, 1.46, 0.0)
	add_child(_lance_pivot)

	var lance_guard := MeshInstance3D.new()
	var lgm := CylinderMesh.new()
	lgm.top_radius = 0.07
	lgm.bottom_radius = 0.16
	lgm.height = 0.24
	lance_guard.mesh = lgm
	lance_guard.rotation_degrees.z = -90.0
	lance_guard.position = Vector3(0.42, 0.0, 0.30)
	lance_guard.material_override = gold_mat
	_lance_pivot.add_child(lance_guard)

	# Tapered jousting lance shaft extending out to tip at x = SPEAR_TIP_DIST (2.24)
	var lance_shaft := MeshInstance3D.new()
	var lsm := CylinderMesh.new()
	lsm.top_radius = 0.03
	lsm.bottom_radius = 0.11
	lsm.height = 1.92
	lance_shaft.mesh = lsm
	lance_shaft.rotation_degrees.z = -90.0
	lance_shaft.position = Vector3(1.22, 0.0, 0.16)
	lance_shaft.rotation_degrees.y = 7.0
	lance_shaft.material_override = gold_mat
	_lance_pivot.add_child(lance_shaft)

	# Glowing lance tip marker at exact SPEAR_TIP_DIST = 2.24
	_lance_tip_mat = _mat(Color(1.0, 0.90, 0.42), 0.18, 0.9, Color(1.0, 0.82, 0.25), 1.4)
	var lance_tip := MeshInstance3D.new()
	var ltm := CylinderMesh.new()
	ltm.top_radius = 0.0
	ltm.bottom_radius = 0.085
	ltm.height = 0.36
	lance_tip.mesh = ltm
	lance_tip.rotation_degrees.z = -90.0
	lance_tip.position = Vector3(PinballConstants.SPEAR_TIP_DIST - 0.14, 0.0, 0.02)
	lance_tip.material_override = _lance_tip_mat
	_lance_pivot.add_child(lance_tip)

	# Active Ram / Ult flame ring
	_ram_aura = MeshInstance3D.new()
	var ram_mesh := TorusMesh.new()
	ram_mesh.inner_radius = 0.95
	ram_mesh.outer_radius = 1.24
	_ram_aura.mesh = ram_mesh
	_ram_aura.scale = Vector3(1.0, 0.20, 1.0)
	_ram_aura.position.y = 0.10
	_ram_aura.material_override = _mat(Color(1.0, 0.72, 0.18, 0.82), 0.3, 0.0, Color(1.0, 0.68, 0.12), 1.8, true)
	_ram_aura.visible = false
	add_child(_ram_aura)

	# Shield bubble
	_shield_bubble = MeshInstance3D.new()
	var sbm := SphereMesh.new()
	sbm.radius = 1.18
	_shield_bubble.mesh = sbm
	_shield_bubble.position.y = 1.05
	_shield_bubble.material_override = _mat(Color(0.24, 0.82, 0.96, 0.24), 0.2, 0.0, Color(0.24, 0.85, 1.0), 0.9, true)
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
	_damage_aura.material_override = _mat(Color(0.98, 0.32, 0.14, 0.75), 0.3, 0.0, Color(1.0, 0.32, 0.12), 1.5, true)
	_damage_aura.visible = false
	add_child(_damage_aura)

	# Overhead Billboard HUD anchor (does NOT rotate with horse yaw)
	_hud_anchor = Node3D.new()
	_hud_anchor.position = Vector3(0.0, 2.72, 0.0)
	add_child(_hud_anchor)

	var bar_bg := MeshInstance3D.new()
	var bgm := QuadMesh.new()
	bgm.size = Vector2(1.66, 0.22)
	bar_bg.mesh = bgm
	var bg_mat := _mat(Color(0.10, 0.08, 0.06, 0.85), 1.0, 0.0, Color.BLACK, 0.0, true)
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.no_depth_test = true
	bar_bg.material_override = bg_mat
	_hud_anchor.add_child(bar_bg)

	_hp_fill = MeshInstance3D.new()
	var hfm := QuadMesh.new()
	hfm.size = Vector2(1.56, 0.14)
	_hp_fill.mesh = hfm
	var hp_col := Color(0.24, 0.86, 0.42) if _is_player else (_base_barding_color.lightened(0.15))
	_hp_fill_mat = _mat(hp_col, 1.0, 0.0, hp_col, 0.45, false)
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
	var sf_mat := _mat(Color(0.32, 0.90, 1.0), 1.0, 0.0, Color(0.32, 0.90, 1.0), 0.6, false)
	sf_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sf_mat.no_depth_test = true
	sf_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shield_fill.material_override = sf_mat
	_shield_fill.position.y = 0.12
	_shield_fill.visible = false
	_hud_anchor.add_child(_shield_fill)

	_name_label = Label3D.new()
	_name_label.text = body.label
	_name_label.font_size = 44
	_name_label.pixel_size = 0.0085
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

	# Local player golden inverted triangle pointer above HP bar
	if _is_player:
		_player_pointer = MeshInstance3D.new()
		var p_cone := CylinderMesh.new()
		p_cone.top_radius = 0.0
		p_cone.bottom_radius = 0.22
		p_cone.height = 0.38
		p_cone.radial_segments = 4
		_player_pointer.mesh = p_cone
		_player_pointer.rotation_degrees.x = 180.0
		_player_pointer.position = Vector3(0.0, 0.78, 0.0)
		_player_pointer.material_override = _mat(Color(1.0, 0.86, 0.18), 0.25, 0.6, Color(1.0, 0.82, 0.14), 0.9)
		_hud_anchor.add_child(_player_pointer)

	# Bounty kill-streak golden crown
	_streak_crown = MeshInstance3D.new()
	var crown_m := TorusMesh.new()
	crown_m.inner_radius = 0.18
	crown_m.outer_radius = 0.28
	_streak_crown.mesh = crown_m
	_streak_crown.position = Vector3(0.0, 0.66, 0.0)
	_streak_crown.material_override = _mat(Color(1.0, 0.84, 0.15), 0.2, 0.9, Color(1.0, 0.78, 0.12), 1.2)
	_streak_crown.visible = false
	_hud_anchor.add_child(_streak_crown)


func _make_leg(offset: Vector3, coat_mat: StandardMaterial3D, hoof_mat: StandardMaterial3D) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = offset
	_horse_root.add_child(pivot)

	var leg := MeshInstance3D.new()
	var lm := CapsuleMesh.new()
	lm.radius = 0.085
	lm.height = 0.56
	leg.mesh = lm
	leg.position.y = -0.26
	leg.material_override = coat_mat
	pivot.add_child(leg)

	var hoof := MeshInstance3D.new()
	var hfm := CylinderMesh.new()
	hfm.top_radius = 0.085
	hfm.bottom_radius = 0.10
	hfm.height = 0.10
	hoof.mesh = hfm
	hoof.position.y = -0.56
	hoof.material_override = hoof_mat
	pivot.add_child(hoof)
	return pivot


func sync_from_body(body: KnightBody, dt: float) -> void:
	_anim_time += dt
	visible = body.in_play
	if not body.in_play:
		return

	position = PinballConstants.logic_to_world(body.pos, 0.0)
	var body_yaw := PinballConstants.logic_dir_to_yaw(body.facing)
	_tilt_pivot.rotation.y = body_yaw

	# Bank into turns + pitch during braking/reining + gallop bounce
	var spd := body.speed()
	_gait_phase += dt * clampf(spd * 2.1, 2.2, 18.0)
	var stride_amp := clampf(spd / PinballConstants.SPEED_CAP, 0.15, 1.0)
	_horse_root.position.y = absf(sin(_gait_phase)) * 0.11 * stride_amp
	_horse_root.rotation.x = -body.turn_lean * 0.26
	var pitch_up := body.reining_intensity * 0.20 + (0.28 if body.active_skill_state == "brake" else 0.0)
	_horse_root.rotation.z = pitch_up

	# 4-beat warhorse gallop leg swing
	var swing := 0.62 * stride_amp
	_leg_fl.rotation.z = sin(_gait_phase) * swing
	_leg_fr.rotation.z = sin(_gait_phase + 0.55) * swing
	_leg_hl.rotation.z = sin(_gait_phase + PI) * swing
	_leg_hr.rotation.z = sin(_gait_phase + PI + 0.55) * swing
	_tail_pivot.rotation.y = sin(_gait_phase * 0.7) * 0.28
	_neck_pivot.rotation.z = sin(_gait_phase) * 0.08 * stride_amp

	# Swivel lance independently to live spear_aim_dir
	var spear_dir := CombatDamage.spear_aim_dir(body)
	_lance_pivot.rotation.y = PinballConstants.logic_dir_to_yaw(spear_dir)
	var thrust_offset := 0.0
	if body.active_skill_state == "stab":
		thrust_offset = 0.45 * absf(sin(_anim_time * 28.0))
	elif body.active_skill_state == "ult_charge":
		thrust_offset = 0.28
	_lance_pivot.position.y = 1.46 + _horse_root.position.y * 0.6
	_lance_pivot.position.x = spear_dir.x * thrust_offset
	_lance_pivot.position.z = spear_dir.y * thrust_offset

	# Spear tip CD readiness / active ram / ult visual gleam
	var cd_ready := body.spear_cd_remain <= 0.0
	if body.active_skill_state == "ult_charge" or body.active_ram_remain > 0.0:
		_lance_tip_mat.albedo_color = Color(1.0, 0.94, 0.55)
		_lance_tip_mat.emission = Color(1.0, 0.75, 0.15)
		_lance_tip_mat.emission_energy_multiplier = 3.2
	elif cd_ready:
		_lance_tip_mat.albedo_color = Color(1.0, 0.88, 0.36)
		_lance_tip_mat.emission = Color(1.0, 0.80, 0.22)
		_lance_tip_mat.emission_energy_multiplier = 1.2
	else:
		_lance_tip_mat.albedo_color = Color(0.55, 0.52, 0.46)
		_lance_tip_mat.emission_energy_multiplier = 0.0

	# Hit flash / invincibility shimmer
	if body.hit_flash_remain > 0.0:
		_barding_mat.emission_enabled = true
		_barding_mat.emission = Color(1.0, 0.85, 0.75)
		_barding_mat.emission_energy_multiplier = 1.6
	elif body.invincible_remain > 0.0:
		_barding_mat.emission_enabled = true
		_barding_mat.emission = Color(1.0, 0.96, 0.78)
		_barding_mat.emission_energy_multiplier = 0.4 + 0.5 * absf(sin(_anim_time * 16.0))
	else:
		_barding_mat.emission_enabled = false

	# Auras
	_ram_aura.visible = body.active_ram_remain > 0.0 or body.active_skill_state == "ult_charge" or body.active_skill_state == "brake"
	if _ram_aura.visible:
		var pulse := 1.0 + 0.08 * sin(_anim_time * 18.0)
		_ram_aura.scale = Vector3(pulse, 0.22, pulse)
	_shield_bubble.visible = body.shield_hp > 0.0 and body.shield_remain > 0.0
	_damage_aura.visible = body.potion_damage_remain > 0.0

	# Overhead HP bar & status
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
		_player_pointer.position.y = 0.78 + sin(_anim_time * 5.0) * 0.08
		_player_pointer.rotation.y += dt * 1.6

	_streak_crown.visible = body.kill_streak >= PinballConstants.BOUNTY_STREAK_MIN
	if _streak_crown.visible:
		_streak_crown.rotation.y += dt * 2.4

	if body.stun_remain > 0.0:
		_status_label.text = "眩晕"
	elif body.pin_remain > 0.0:
		_status_label.text = "定身"
	elif body.active_skill_state == "brake":
		_status_label.text = "蓄势!"
	elif body.active_skill_state == "ult_back":
		_status_label.text = "无畏蓄威!"
	elif body.active_skill_state == "ult_charge":
		_status_label.text = "无畏冲锋!"
	elif body.invincible_remain > 0.0:
		_status_label.text = "无敌"
	else:
		_status_label.text = ""
