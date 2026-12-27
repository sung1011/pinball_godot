class_name Arena3D
extends Node3D

## 2.5D / 3D Medieval Tournament Arena:
## Sunlit striped turf, beveled stone/timber rounded perimeter walls, corner banners,
## animated wooden starting stall gates, Control Point pillars & moving Tug-of-War Altar + Bronze Bell,
## and Eight-Kill jousting posts + levitating 3D Chalice/Rune pickups.

static var _prop_glb_cache: Dictionary = {}

var _stalls_root: Node3D
var _pillars_root: Node3D
var _posts_root: Node3D
var _altar_root: Node3D
var _altar_ring_node: Node3D
var _altar_ring_mat: StandardMaterial3D
var _altar_disc_mat: StandardMaterial3D
var _altar_bell_pivot: Node3D
var _altar_bell_mats: Array[StandardMaterial3D] = []
var _potion_root: Node3D
var _potion_crystal: Node3D
var _potion_crystal_mats: Array[StandardMaterial3D] = []
var _potion_ring_mat: StandardMaterial3D
var _warn_root: Node3D
var _warn_ring: MeshInstance3D
var _warn_ring_mat: StandardMaterial3D

var _brawl_pits_root: Node3D
var _polo_root: Node3D
var _polo_ball_node: Node3D
var _polo_ball_mesh: MeshInstance3D
var _polo_ball_mat: StandardMaterial3D
var _polo_fire_ring: MeshInstance3D
var _rally_root: Node3D
var _pinball_root: Node3D
var _pinball_bumper_nodes: Array[Node3D] = []
var _pinball_shrine_mat: StandardMaterial3D
var _env: Environment
var _sun: DirectionalLight3D
var _grass_mmi: MultiMeshInstance3D
var loaded_prop_glbs: int = 0

var _stall_open_t: float = 0.0
var _bell_wobble: float = 0.0
var _anim_time: float = 0.0


func _ready() -> void:
	_build_environment()
	_build_ground_and_markings()
	_build_grass_multimesh()
	_build_perimeter_walls()
	_build_stall_gates()
	_build_control_props()
	_build_eight_kill_props()
	_build_brawl_props()
	_build_polo_props()
	_build_rally_props()
	_build_pinball_props()
	_build_potion_nodes()
	apply_quality(BattleMaterials.get_quality_level())


func apply_quality(level: int) -> void:
	var lv := clampi(level, BattleMaterials.QUALITY_LOW, BattleMaterials.QUALITY_HIGH)
	if _env != null:
		_env.glow_enabled = (lv >= BattleMaterials.QUALITY_HIGH)
	if _sun != null:
		_sun.shadow_enabled = (lv >= BattleMaterials.QUALITY_MEDIUM)
	if _grass_mmi != null and _grass_mmi.multimesh != null:
		var target_cnt := 160 if lv >= BattleMaterials.QUALITY_HIGH else (96 if lv == BattleMaterials.QUALITY_MEDIUM else 40)
		_grass_mmi.multimesh.visible_instance_count = mini(target_cnt, _grass_mmi.multimesh.instance_count)
	var vp := get_viewport()
	if vp != null:
		if lv == BattleMaterials.QUALITY_LOW:
			vp.msaa_3d = Viewport.MSAA_DISABLED
		elif lv == BattleMaterials.QUALITY_MEDIUM:
			vp.msaa_3d = Viewport.MSAA_DISABLED if DisplayServer.is_touchscreen_available() else Viewport.MSAA_2X
		else:
			vp.msaa_3d = Viewport.MSAA_2X
	BattleMaterials.apply_quality_to_subtree(self, lv)


func _instantiate_prop_glb(prop_name: String, with_outline: bool = true, mutable: bool = false) -> Dictionary:
	var scene: PackedScene = _prop_glb_cache.get(prop_name)
	if scene == null:
		var path := "res://assets/models/props/%s.glb" % prop_name
		if ResourceLoader.exists(path):
			var res := ResourceLoader.load(path)
			if res is PackedScene:
				scene = res
				_prop_glb_cache[prop_name] = scene
	if scene != null:
		var inst := scene.instantiate() as Node3D
		if inst != null:
			loaded_prop_glbs += 1
			var mats := BattleMaterials.enhance_prop_glb(inst, with_outline, mutable)
			return {"node": inst, "mats": mats}
	return {}


func _make_mat(color: Color, roughness: float = 0.72, metallic: float = 0.0, emission_col: Color = Color.BLACK, emission_energy: float = 0.0, transparent: bool = false, surface_kind: String = "", uv_scale: float = 2.5) -> StandardMaterial3D:
	return BattleMaterials.make_arena_mat(color, surface_kind, roughness, metallic, emission_col, emission_energy, transparent, uv_scale)


func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.27, 0.47, 0.73)
	sky_mat.sky_horizon_color = Color(0.76, 0.80, 0.76)
	sky_mat.ground_bottom_color = Color(0.20, 0.25, 0.18)
	sky_mat.ground_horizon_color = Color(0.54, 0.58, 0.48)
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = BattleMaterials.get_quality_level() >= BattleMaterials.QUALITY_HIGH
	env.glow_intensity = 0.35
	env.glow_bloom = 0.15
	_env = env
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.45
	sun.shadow_enabled = BattleMaterials.get_quality_level() >= BattleMaterials.QUALITY_MEDIUM
	sun.shadow_bias = 0.04
	sun.directional_shadow_max_distance = 90.0
	sun.rotation_degrees = Vector3(-54.0, -28.0, 0.0)
	_sun = sun
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.68, 0.80, 1.0)
	fill.light_energy = 0.38
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-35.0, 145.0, 0.0)
	add_child(fill)


func _build_ground_and_markings() -> void:
	var w := PinballConstants.MAP_WIDTH
	var h := PinballConstants.MAP_HEIGHT
	var cx := w * 0.5
	var cz := h * 0.5

	# Outer meadow apron surrounding the tournament enclosure.
	var outer := MeshInstance3D.new()
	var outer_mesh := BoxMesh.new()
	outer_mesh.size = Vector3(w + 56.0, 0.6, h + 44.0)
	outer.mesh = outer_mesh
	outer.material_override = _make_mat(Color(0.24, 0.36, 0.21), 0.92, 0.0, Color.BLACK, 0.0, false, "turf", 0.35)
	outer.position = Vector3(cx, -0.36, cz)
	add_child(outer)

	# Raised stone plinth framing the arena border.
	var plinth := MeshInstance3D.new()
	var plinth_mesh := BoxMesh.new()
	plinth_mesh.size = Vector3(w + 2.4, 0.24, h + 2.4)
	plinth.mesh = plinth_mesh
	plinth.material_override = _make_mat(Color(0.50, 0.46, 0.39), 0.82, 0.04, Color.BLACK, 0.0, false, "stone", 0.65)
	plinth.position = Vector3(cx, -0.14, cz)
	add_child(plinth)

	# Alternating mowed medieval tournament turf stripes with subtle normal grain.
	var stripe_count := 12
	var stripe_w := w / float(stripe_count)
	var grass_a := _make_mat(Color(0.32, 0.52, 0.24), 0.86, 0.0, Color.BLACK, 0.0, false, "turf", 0.55)
	var grass_b := _make_mat(Color(0.28, 0.47, 0.21), 0.86, 0.0, Color.BLACK, 0.0, false, "turf", 0.55)
	for i in range(stripe_count):
		var strip := MeshInstance3D.new()
		var sm := PlaneMesh.new()
		sm.size = Vector2(stripe_w + 0.01, h)
		strip.mesh = sm
		strip.material_override = grass_a if (i % 2 == 0) else grass_b
		strip.position = Vector3(stripe_w * (float(i) + 0.5), 0.0, cz)
		add_child(strip)

	# Subtle red & blue home turf tints near baselines.
	var red_zone := MeshInstance3D.new()
	var rzm := PlaneMesh.new()
	rzm.size = Vector2(3.4, h - 1.2)
	red_zone.mesh = rzm
	red_zone.material_override = _make_mat(Color(0.75, 0.20, 0.16, 0.16), 0.9, 0.0, Color.BLACK, 0.0, true)
	red_zone.position = Vector3(1.7, 0.01, cz)
	add_child(red_zone)

	var blue_zone := MeshInstance3D.new()
	var bzm := PlaneMesh.new()
	bzm.size = Vector2(3.4, h - 1.2)
	blue_zone.mesh = bzm
	blue_zone.material_override = _make_mat(Color(0.18, 0.36, 0.82, 0.16), 0.9, 0.0, Color.BLACK, 0.0, true)
	blue_zone.position = Vector3(w - 1.7, 0.01, cz)
	add_child(blue_zone)

	# Chalk center line & center crest ring.
	var chalk_mat := _make_mat(Color(0.95, 0.92, 0.82, 0.42), 0.95, 0.0, Color.BLACK, 0.0, true)
	var mid_line := MeshInstance3D.new()
	var mlm := PlaneMesh.new()
	mlm.size = Vector2(0.14, h - 0.8)
	mid_line.mesh = mlm
	mid_line.material_override = chalk_mat
	mid_line.position = Vector3(cx, 0.015, cz)
	add_child(mid_line)

	var center_ring := MeshInstance3D.new()
	var crm := TorusMesh.new()
	crm.inner_radius = 2.45
	crm.outer_radius = 2.60
	crm.rings = 32
	crm.ring_segments = 8
	center_ring.mesh = crm
	center_ring.scale = Vector3(1.0, 0.15, 1.0)
	center_ring.material_override = chalk_mat
	center_ring.position = Vector3(cx, 0.02, cz)
	add_child(center_ring)


func _build_grass_multimesh() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260101
	var tuft_count := 160
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = tuft_count
	var blade := PrismMesh.new()
	blade.size = Vector3(0.28, 0.42, 0.28)
	mm.mesh = blade

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _make_mat(Color(0.26, 0.56, 0.24), 0.88)
	_grass_mmi = mmi
	var w := PinballConstants.MAP_WIDTH
	var h := PinballConstants.MAP_HEIGHT
	for i in range(tuft_count):
		var side := i % 4
		var gx := 0.0
		var gz := 0.0
		if side == 0:
			gx = rng.randf_range(-4.0, w + 4.0)
			gz = rng.randf_range(-4.5, -1.2)
		elif side == 1:
			gx = rng.randf_range(-4.0, w + 4.0)
			gz = rng.randf_range(h + 1.2, h + 4.5)
		elif side == 2:
			gx = rng.randf_range(-5.5, -1.3)
			gz = rng.randf_range(-2.0, h + 2.0)
		else:
			gx = rng.randf_range(w + 1.3, w + 5.5)
			gz = rng.randf_range(-2.0, h + 2.0)
		var sc := rng.randf_range(0.75, 1.45)
		var basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(sc, sc, sc))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(gx, 0.16 * sc, gz)))
	add_child(mmi)


func _build_perimeter_walls() -> void:
	var w := PinballConstants.MAP_WIDTH
	var h := PinballConstants.MAP_HEIGHT
	var cr := PinballConstants.ARENA_CORNER_RADIUS
	var wall_h := 1.15
	var wall_t := 0.55

	var stone_mat := _make_mat(Color(0.56, 0.52, 0.45), 0.78, 0.04, Color.BLACK, 0.0, false, "stone", 1.2)
	var timber_mat := _make_mat(Color(0.42, 0.26, 0.14), 0.72, 0.04, Color.BLACK, 0.0, false, "wood", 1.5)
	var gold_mat := _make_mat(Color(0.86, 0.69, 0.25), 0.30, 0.80, Color.BLACK, 0.0, false, "metal", 2.0)
	var red_cloth := _make_mat(Color(0.82, 0.19, 0.16), 0.65, 0.04, Color.BLACK, 0.0, false, "cloth", 2.5)
	var blue_cloth := _make_mat(Color(0.18, 0.40, 0.84), 0.65, 0.04, Color.BLACK, 0.0, false, "cloth", 2.5)

	# Straight North & South walls
	var h_len := w - cr * 2.0
	for z_pos in [-wall_t * 0.5, h + wall_t * 0.5]:
		_add_wall_segment(Vector3(w * 0.5, wall_h * 0.5, z_pos), Vector3(h_len, wall_h, wall_t), stone_mat, timber_mat)

	# Straight West (Red) & East (Blue) walls
	var v_len := h - cr * 2.0
	for x_pos in [-wall_t * 0.5, w + wall_t * 0.5]:
		_add_wall_segment(Vector3(x_pos, wall_h * 0.5, h * 0.5), Vector3(wall_t, wall_h, v_len), stone_mat, timber_mat)

	# Rounded corner arcs + corner stone turrets
	var corners := [
		{"center": Vector2(cr, cr), "a0": PI, "a1": PI * 1.5, "turret": Vector2(0.1, 0.1), "mat": red_cloth},
		{"center": Vector2(w - cr, cr), "a0": PI * 1.5, "a1": TAU, "turret": Vector2(w - 0.1, 0.1), "mat": blue_cloth},
		{"center": Vector2(w - cr, h - cr), "a0": 0.0, "a1": PI * 0.5, "turret": Vector2(w - 0.1, h - 0.1), "mat": blue_cloth},
		{"center": Vector2(cr, h - cr), "a0": PI * 0.5, "a1": PI, "turret": Vector2(0.1, h - 0.1), "mat": red_cloth},
	]
	var segs := 6
	for c in corners:
		var center: Vector2 = c["center"]
		var a0: float = c["a0"]
		var a1: float = c["a1"]
		for s in range(segs):
			var t0 := lerpf(a0, a1, float(s) / float(segs))
			var t1 := lerpf(a0, a1, float(s + 1) / float(segs))
			var tm := (t0 + t1) * 0.5
			var arc_r := cr + wall_t * 0.5
			var p := center + Vector2(cos(tm), sin(tm)) * arc_r
			var seg_len := arc_r * absf(t1 - t0) + 0.12
			var seg := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(seg_len, wall_h, wall_t)
			seg.mesh = bm
			seg.material_override = stone_mat
			seg.position = Vector3(p.x, wall_h * 0.5, p.y)
			seg.rotation.y = atan2(-sin(tm), cos(tm)) + PI * 0.5
			add_child(seg)

		# Corner stone turret + heraldic banner post
		var tp: Vector2 = c["turret"]
		var turret := MeshInstance3D.new()
		var tm_mesh := CylinderMesh.new()
		tm_mesh.top_radius = 0.65
		tm_mesh.bottom_radius = 0.78
		tm_mesh.height = 1.95
		turret.mesh = tm_mesh
		turret.material_override = stone_mat
		turret.position = Vector3(tp.x, 0.95, tp.y)
		add_child(turret)

		var cap := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = 0.28
		cap.mesh = cm
		cap.material_override = gold_mat
		cap.position = Vector3(tp.x, 2.08, tp.y)
		add_child(cap)

		var banner := MeshInstance3D.new()
		var b_mesh := BoxMesh.new()
		b_mesh.size = Vector3(0.08, 1.05, 0.55)
		banner.mesh = b_mesh
		banner.material_override = c["mat"]
		banner.position = Vector3(tp.x + (0.45 if tp.x < w * 0.5 else -0.45), 1.45, tp.y)
		add_child(banner)

	# Decorative medieval heraldic posts along north/south walls
	for i in range(1, 6):
		var px := w * (float(i) / 6.0)
		var b_mat := red_cloth if px < w * 0.5 else blue_cloth
		for pz in [-0.75, h + 0.75]:
			var pole := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.08
			pm.bottom_radius = 0.10
			pm.height = 2.6
			pole.mesh = pm
			pole.material_override = timber_mat
			pole.position = Vector3(px, 1.3, pz)
			add_child(pole)

			var flag := MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(0.55, 0.85, 0.06)
			flag.mesh = fm
			flag.material_override = b_mat
			flag.position = Vector3(px + 0.28, 2.1, pz)
			add_child(flag)


func _add_wall_segment(pos: Vector3, sz: Vector3, stone_mat: StandardMaterial3D, cap_mat: StandardMaterial3D) -> void:
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	base.mesh = bm
	base.material_override = stone_mat
	base.position = pos
	add_child(base)

	var rail := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(sz.x + 0.06, 0.18, sz.z + 0.06)
	rail.mesh = rm
	rail.material_override = cap_mat
	rail.position = Vector3(pos.x, sz.y + 0.08, pos.z)
	add_child(rail)


func _build_stall_gates() -> void:
	_stalls_root = Node3D.new()
	add_child(_stalls_root)

	var wood_mat := _make_mat(Color(0.52, 0.33, 0.16), 0.72)
	var red_trim := _make_mat(Color(0.84, 0.22, 0.18), 0.55)
	var blue_trim := _make_mat(Color(0.20, 0.42, 0.88), 0.55)

	var gate_len := PinballConstants.MAP_HEIGHT - PinballConstants.STALL_Y_PAD * 2.0
	var cz := PinballConstants.MAP_HEIGHT * 0.5

	for side in [
		{"x": PinballConstants.STALL_DEPTH, "trim": red_trim},
		{"x": PinballConstants.MAP_WIDTH - PinballConstants.STALL_DEPTH, "trim": blue_trim},
	]:
		var gx: float = side["x"]
		for bar_y in [0.42, 0.92]:
			var bar := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.18, 0.16, gate_len)
			bar.mesh = bm
			bar.material_override = wood_mat
			bar.position = Vector3(gx, bar_y, cz)
			_stalls_root.add_child(bar)

		for pz in [PinballConstants.STALL_Y_PAD, cz, PinballConstants.MAP_HEIGHT - PinballConstants.STALL_Y_PAD]:
			var post := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.16
			pm.bottom_radius = 0.18
			pm.height = 1.35
			post.mesh = pm
			post.material_override = side["trim"]
			post.position = Vector3(gx, 0.675, pz)
			_stalls_root.add_child(post)


func _build_control_props() -> void:
	_pillars_root = Node3D.new()
	add_child(_pillars_root)

	var pillar_stone := _make_mat(Color(0.60, 0.56, 0.49), 0.74)
	var iron_band := _make_mat(Color(0.26, 0.28, 0.32), 0.38, 0.78)
	var gold_cap := _make_mat(Color(0.88, 0.72, 0.28), 0.30, 0.80)

	for p in [PinballConstants.LEFT_PILLAR, PinballConstants.RIGHT_PILLAR]:
		var group := Node3D.new()
		group.position = PinballConstants.logic_to_world(p, 0.0)
		_pillars_root.add_child(group)

		var glb_p := _instantiate_prop_glb("stone_pillar", true)
		if not glb_p.is_empty():
			group.add_child(glb_p["node"])
		else:
			var body := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(PinballConstants.PILLAR_WIDTH - PinballConstants.PILLAR_HEIGHT, 1.35, PinballConstants.PILLAR_HEIGHT)
			body.mesh = bm
			body.material_override = pillar_stone
			body.position.y = 0.675
			group.add_child(body)

			for end_x in [-0.5, 0.5]:
				var cyl := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = PinballConstants.PILLAR_HEIGHT * 0.5
				cm.bottom_radius = PinballConstants.PILLAR_HEIGHT * 0.5
				cm.height = 1.35
				cyl.mesh = cm
				cyl.material_override = pillar_stone
				cyl.position = Vector3(end_x, 0.675, 0.0)
				group.add_child(cyl)

			var band := MeshInstance3D.new()
			var bnd := BoxMesh.new()
			bnd.size = Vector3(PinballConstants.PILLAR_WIDTH + 0.06, 0.16, PinballConstants.PILLAR_HEIGHT + 0.06)
			band.mesh = bnd
			band.material_override = iron_band
			band.position.y = 1.32
			group.add_child(band)

			var orb := MeshInstance3D.new()
			var om := SphereMesh.new()
			om.radius = 0.22
			orb.mesh = om
			orb.material_override = gold_cap
			orb.position.y = 1.56
			group.add_child(orb)

	# Tug-of-war Altar rail & moving ring + bronze bell
	_altar_root = Node3D.new()
	add_child(_altar_root)

	var rail_len := PinballConstants.ALTAR_RAIL_HALF_SPAN * 2.0
	var rail_mat := _make_mat(Color(0.32, 0.34, 0.38), 0.42, 0.72, Color.BLACK, 0.0, false, "metal", 2.0)
	for dz in [-0.45, 0.45]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(rail_len, 0.08, 0.12)
		rail.mesh = rm
		rail.material_override = rail_mat
		rail.position = Vector3(PinballConstants.CONTROL_CENTER.x, 0.04, PinballConstants.CONTROL_CENTER.y + dz)
		_altar_root.add_child(rail)

	# Endzone marker arches
	var red_goal := _make_mat(Color(0.90, 0.25, 0.20), 0.45, 0.2, Color(0.90, 0.25, 0.20), 0.45)
	var blue_goal := _make_mat(Color(0.22, 0.48, 0.94), 0.45, 0.2, Color(0.22, 0.48, 0.94), 0.45)
	for end_info in [
		{"x": PinballConstants.ALTAR_MAX_X, "mat": red_goal}, # Red pushes right to win
		{"x": PinballConstants.ALTAR_MIN_X, "mat": blue_goal}, # Blue pushes left to win
	]:
		var marker := MeshInstance3D.new()
		var mm := BoxMesh.new()
		mm.size = Vector3(0.24, 0.14, 4.6)
		marker.mesh = mm
		marker.material_override = end_info["mat"]
		marker.position = Vector3(end_info["x"], 0.07, PinballConstants.CONTROL_CENTER.y)
		_altar_root.add_child(marker)

	# Moving Altar Ring & Sculpted Blender Bronze Bell
	_altar_ring_node = Node3D.new()
	_altar_ring_node.position = PinballConstants.logic_to_world(PinballConstants.CONTROL_CENTER, 0.0)
	_altar_root.add_child(_altar_ring_node)

	_altar_ring_mat = _make_mat(Color(0.95, 0.82, 0.38), 0.35, 0.4, Color(0.95, 0.80, 0.30), 0.75)
	var ring_mesh := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = PinballConstants.CONTROL_POINT_RADIUS - 0.16
	torus.outer_radius = PinballConstants.CONTROL_POINT_RADIUS + 0.12
	torus.rings = 48
	torus.ring_segments = 10
	ring_mesh.mesh = torus
	ring_mesh.scale = Vector3(1.0, 0.22, 1.0)
	ring_mesh.position.y = 0.06
	ring_mesh.material_override = _altar_ring_mat
	_altar_ring_node.add_child(ring_mesh)

	_altar_disc_mat = _make_mat(Color(0.95, 0.82, 0.38, 0.15), 0.8, 0.0, Color(0.95, 0.82, 0.38), 0.25, true)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = PinballConstants.CONTROL_POINT_RADIUS - 0.15
	dm.bottom_radius = PinballConstants.CONTROL_POINT_RADIUS - 0.15
	dm.height = 0.03
	disc.mesh = dm
	disc.position.y = 0.02
	disc.material_override = _altar_disc_mat
	_altar_ring_node.add_child(disc)

	_altar_bell_pivot = Node3D.new()
	_altar_ring_node.add_child(_altar_bell_pivot)
	_altar_bell_mats.clear()

	var glb_bell := _instantiate_prop_glb("holy_bell", true, true)
	if not glb_bell.is_empty():
		var b_node: Node3D = glb_bell["node"]
		var scale_f := PinballConstants.ALTAR_BELL_RADIUS / 1.05
		b_node.scale = Vector3.ONE * scale_f
		_altar_bell_pivot.add_child(b_node)
		for bm in glb_bell["mats"]:
			_altar_bell_mats.append(bm)
	else:
		var fb_mat := _make_mat(Color(0.86, 0.64, 0.24), 0.26, 0.85, Color(1.0, 0.82, 0.30), 0.25, false, "metal")
		_altar_bell_mats.append(fb_mat)
		var bell_base := MeshInstance3D.new()
		var bbm := CylinderMesh.new()
		bbm.top_radius = PinballConstants.ALTAR_BELL_RADIUS * 0.72
		bbm.bottom_radius = PinballConstants.ALTAR_BELL_RADIUS
		bbm.height = 1.45
		bell_base.mesh = bbm
		bell_base.position.y = 0.725
		bell_base.material_override = fb_mat
		_altar_bell_pivot.add_child(bell_base)


func _build_eight_kill_props() -> void:
	_posts_root = Node3D.new()
	add_child(_posts_root)

	var wood := _make_mat(Color(0.45, 0.28, 0.14), 0.72, 0.04, Color.BLACK, 0.0, false, "wood")
	var iron := _make_mat(Color(0.32, 0.34, 0.38), 0.36, 0.82, Color.BLACK, 0.0, false, "metal")
	var gold := _make_mat(Color(0.92, 0.76, 0.26), 0.28, 0.85, Color.BLACK, 0.0, false, "metal")

	for p in [PinballConstants.LEFT_JOUST_POST, PinballConstants.RIGHT_JOUST_POST]:
		var node := Node3D.new()
		node.position = PinballConstants.logic_to_world(p, 0.0)
		_posts_root.add_child(node)

		var glb_post := _instantiate_prop_glb("joust_post", true)
		if not glb_post.is_empty():
			var p_node: Node3D = glb_post["node"]
			var sc := PinballConstants.EIGHT_KILL_POST_RADIUS / 0.94
			p_node.scale = Vector3(sc, 1.0, sc)
			node.add_child(p_node)
		else:
			var post := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = PinballConstants.EIGHT_KILL_POST_RADIUS * 0.92
			pm.bottom_radius = PinballConstants.EIGHT_KILL_POST_RADIUS
			pm.height = 1.65
			post.mesh = pm
			post.material_override = wood
			post.position.y = 0.825
			node.add_child(post)

			for ring_y in [0.45, 1.25]:
				var hoop := MeshInstance3D.new()
				var hm := CylinderMesh.new()
				hm.top_radius = PinballConstants.EIGHT_KILL_POST_RADIUS + 0.04
				hm.bottom_radius = PinballConstants.EIGHT_KILL_POST_RADIUS + 0.04
				hm.height = 0.14
				hoop.mesh = hm
				hoop.material_override = iron
				hoop.position.y = ring_y
				node.add_child(hoop)

			var finial := MeshInstance3D.new()
			var fm := SphereMesh.new()
			fm.radius = 0.26
			finial.mesh = fm
			finial.material_override = gold
			finial.position.y = 1.82
			node.add_child(finial)


func _build_potion_nodes() -> void:
	_potion_root = Node3D.new()
	_potion_root.visible = false
	add_child(_potion_root)

	_potion_crystal_mats.clear()
	var glb_ch := _instantiate_prop_glb("royal_chalice", true, true)
	if not glb_ch.is_empty():
		_potion_crystal = glb_ch["node"]
		_potion_crystal.position.y = 0.55
		_potion_crystal.scale = Vector3.ONE * 1.15
		_potion_root.add_child(_potion_crystal)
		for cm_mat in glb_ch["mats"]:
			if cm_mat.resource_name.to_lower().contains("glow"):
				_potion_crystal_mats.append(cm_mat)
		if _potion_crystal_mats.is_empty():
			_potion_crystal_mats.append_array(glb_ch["mats"])
	else:
		var fb_c := _make_mat(Color(0.24, 0.80, 0.45), 0.20, 0.25, Color(0.24, 0.80, 0.45), 1.4)
		_potion_crystal_mats.append(fb_c)
		var c_inst := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.55, 0.55, 0.55)
		c_inst.mesh = cm
		c_inst.material_override = fb_c
		c_inst.position.y = 0.95
		c_inst.rotation_degrees = Vector3(35.0, 45.0, 35.0)
		_potion_crystal = c_inst
		_potion_root.add_child(_potion_crystal)

	_potion_ring_mat = _make_mat(Color(0.24, 0.80, 0.45, 0.65), 0.4, 0.0, Color(0.24, 0.80, 0.45), 1.0, true)
	var p_ring := MeshInstance3D.new()
	var prm := TorusMesh.new()
	prm.inner_radius = 0.55
	prm.outer_radius = 0.72
	p_ring.mesh = prm
	p_ring.scale = Vector3(1.0, 0.20, 1.0)
	p_ring.position.y = 0.06
	p_ring.material_override = _potion_ring_mat
	_potion_root.add_child(p_ring)

	_warn_root = Node3D.new()
	_warn_root.visible = false
	add_child(_warn_root)

	_warn_ring_mat = _make_mat(Color(1.0, 0.85, 0.25, 0.55), 0.5, 0.0, Color(1.0, 0.85, 0.25), 0.9, true)
	_warn_ring = MeshInstance3D.new()
	var wm := TorusMesh.new()
	wm.inner_radius = 0.80
	wm.outer_radius = 1.00
	_warn_ring.mesh = wm
	_warn_ring.scale = Vector3(1.0, 0.15, 1.0)
	_warn_ring.position.y = 0.05
	_warn_ring.material_override = _warn_ring_mat
	_warn_root.add_child(_warn_ring)


func _build_brawl_props() -> void:
	_brawl_pits_root = Node3D.new()
	_brawl_pits_root.visible = false
	add_child(_brawl_pits_root)

	var magma_mat := _make_mat(Color(1.0, 0.34, 0.08), 0.35, 0.0, Color(1.0, 0.38, 0.06), 2.0)
	var rim_mat := _make_mat(Color(0.24, 0.16, 0.12), 0.85, 0.1)
	for pit in ArenaBrawlMode.get_pits():
		var p: Vector2 = pit["pos"]
		var r: float = float(pit["radius"])
		var pool := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = r * 0.94
		pm.bottom_radius = r * 0.94
		pm.height = 0.06
		pool.mesh = pm
		pool.position = PinballConstants.logic_to_world(p, 0.03)
		pool.material_override = magma_mat
		_brawl_pits_root.add_child(pool)

		var rim := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = r * 0.90
		rm.outer_radius = r * 1.12
		rim.mesh = rm
		rim.scale = Vector3(1.0, 0.30, 1.0)
		rim.position = PinballConstants.logic_to_world(p, 0.08)
		rim.material_override = rim_mat
		_brawl_pits_root.add_child(rim)


func _build_polo_props() -> void:
	_polo_root = Node3D.new()
	_polo_root.visible = false
	add_child(_polo_root)

	var iron := _make_mat(Color(0.32, 0.34, 0.38), 0.36, 0.82)
	var wood := _make_mat(Color(0.45, 0.28, 0.14), 0.72)
	var red_goal_mat := _make_mat(Color(0.88, 0.22, 0.18, 0.42), 0.5, 0.0, Color(0.88, 0.22, 0.18), 0.5, true)
	var blue_goal_mat := _make_mat(Color(0.20, 0.46, 0.92, 0.42), 0.5, 0.0, Color(0.20, 0.46, 0.92), 0.5, true)

	# 4 Goalposts + crossbars + goal mouth floor carpets
	for gp in RoyalPoloMode.get_goal_posts():
		var post := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = RoyalPoloMode.POST_RADIUS
		pm.bottom_radius = RoyalPoloMode.POST_RADIUS
		pm.height = 2.4
		post.mesh = pm
		post.position = PinballConstants.logic_to_world(gp, 1.2)
		post.material_override = iron
		_polo_root.add_child(post)

	var cz := PinballConstants.MAP_HEIGHT * 0.5
	var mouth_h := RoyalPoloMode.GOAL_HALF_HEIGHT * 2.0
	for side in [
		{"x": 0.32, "mat": red_goal_mat},
		{"x": PinballConstants.MAP_WIDTH - 0.32, "mat": blue_goal_mat},
	]:
		var crossbar := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.32, 0.28, mouth_h)
		crossbar.mesh = cbm
		crossbar.position = Vector3(side["x"], 2.35, cz)
		crossbar.material_override = iron
		_polo_root.add_child(crossbar)

		var net := MeshInstance3D.new()
		var nm := BoxMesh.new()
		nm.size = Vector3(0.9, 2.2, mouth_h - 0.4)
		net.mesh = nm
		net.position = Vector3(side["x"] + (-0.45 if side["x"] < 5.0 else 0.45), 1.1, cz)
		net.material_override = side["mat"]
		_polo_root.add_child(net)

	# Midfield wing & shield posts
	for obs in RoyalPoloMode.get_field_obstacles():
		var op: Vector2 = obs["pos"]
		var orad: float = float(obs["radius"])
		var post := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = orad * 0.94
		pm.bottom_radius = orad
		pm.height = 1.5
		post.mesh = pm
		post.position = PinballConstants.logic_to_world(op, 0.75)
		post.material_override = wood if obs["kind"] == "wing" else iron
		_polo_root.add_child(post)

	# 3D Rolling Golden-Bronze Polo Ball
	_polo_ball_node = Node3D.new()
	_polo_root.add_child(_polo_ball_node)

	_polo_ball_mat = _make_mat(Color(0.96, 0.82, 0.28), 0.24, 0.75, Color(1.0, 0.78, 0.22), 0.45)
	_polo_ball_mesh = MeshInstance3D.new()
	var sbm := SphereMesh.new()
	sbm.radius = RoyalPoloMode.BALL_RADIUS
	_polo_ball_mesh.mesh = sbm
	_polo_ball_mesh.position.y = RoyalPoloMode.BALL_RADIUS
	_polo_ball_mesh.material_override = _polo_ball_mat
	_polo_ball_node.add_child(_polo_ball_mesh)

	_polo_fire_ring = MeshInstance3D.new()
	var frm := TorusMesh.new()
	frm.inner_radius = RoyalPoloMode.BALL_RADIUS * 1.05
	frm.outer_radius = RoyalPoloMode.BALL_RADIUS * 1.35
	_polo_fire_ring.mesh = frm
	_polo_fire_ring.scale = Vector3(1.0, 0.22, 1.0)
	_polo_fire_ring.position.y = 0.14
	_polo_fire_ring.material_override = _make_mat(Color(1.0, 0.56, 0.12, 0.85), 0.2, 0.0, Color(1.0, 0.52, 0.10), 2.2, true)
	_polo_fire_ring.visible = false
	_polo_ball_node.add_child(_polo_fire_ring)


func _build_rally_props() -> void:
	_rally_root = Node3D.new()
	_rally_root.visible = false
	add_child(_rally_root)

	var rock := _make_mat(Color(0.46, 0.42, 0.36), 0.86)
	var trim := _make_mat(Color(0.76, 0.62, 0.30), 0.42, 0.55)
	var cx := (IronRallyMode.ISLAND_MIN_X + IronRallyMode.ISLAND_MAX_X) * 0.5
	var cz := (IronRallyMode.ISLAND_MIN_Y + IronRallyMode.ISLAND_MAX_Y) * 0.5
	var iw := IronRallyMode.ISLAND_MAX_X - IronRallyMode.ISLAND_MIN_X
	var ih := IronRallyMode.ISLAND_MAX_Y - IronRallyMode.ISLAND_MIN_Y

	var island := MeshInstance3D.new()
	var ibm := BoxMesh.new()
	ibm.size = Vector3(iw - 1.2, 1.4, ih - 1.2)
	island.mesh = ibm
	island.position = Vector3(cx, 0.7, cz)
	island.material_override = rock
	_rally_root.add_child(island)

	var cap := MeshInstance3D.new()
	var icm := BoxMesh.new()
	icm.size = Vector3(iw - 2.0, 0.25, ih - 2.0)
	cap.mesh = icm
	cap.position = Vector3(cx, 1.52, cz)
	cap.material_override = trim
	_rally_root.add_child(cap)

	# Start / Finish Arch at CP0 (bottom straight)
	var arch_x := PinballConstants.MAP_WIDTH * 0.5
	for z_off in [13.9, 19.5]:
		var col := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.28
		cm.bottom_radius = 0.32
		cm.height = 3.2
		col.mesh = cm
		col.position = Vector3(arch_x, 1.6, z_off)
		col.material_override = trim
		_rally_root.add_child(col)
	var banner := MeshInstance3D.new()
	var bnm := BoxMesh.new()
	bnm.size = Vector3(0.45, 0.55, 6.0)
	banner.mesh = bnm
	banner.position = Vector3(arch_x, 3.1, 16.7)
	banner.material_override = _make_mat(Color(0.95, 0.85, 0.22), 0.35, 0.4, Color(1.0, 0.82, 0.22), 0.55)
	_rally_root.add_child(banner)


func _build_pinball_props() -> void:
	_pinball_root = Node3D.new()
	_pinball_root.visible = false
	add_child(_pinball_root)

	_pinball_bumper_nodes.clear()
	for _i in range(5):
		var glb_b := _instantiate_prop_glb("pinball_bumper", true)
		if not glb_b.is_empty():
			var b_node: Node3D = glb_b["node"]
			var sc := RoyalPinballMode.BUMPER_RADIUS / 1.15
			b_node.scale = Vector3(sc, 1.0, sc)
			_pinball_root.add_child(b_node)
			_pinball_bumper_nodes.append(b_node)
		else:
			var bmp := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = RoyalPinballMode.BUMPER_RADIUS * 0.92
			cm.bottom_radius = RoyalPinballMode.BUMPER_RADIUS
			cm.height = 1.45
			bmp.mesh = cm
			bmp.material_override = _make_mat(Color(0.96, 0.78, 0.20), 0.25, 0.75, Color(1.0, 0.74, 0.14), 0.55)
			_pinball_root.add_child(bmp)
			_pinball_bumper_nodes.append(bmp)

	# Central Golden Shrine Chest
	_pinball_shrine_mat = _make_mat(Color(0.98, 0.84, 0.22), 0.22, 0.82, Color(1.0, 0.86, 0.24), 0.6, false, "metal")
	var shrine := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(1.8, 1.35, 1.4)
	shrine.mesh = sm
	shrine.position = PinballConstants.logic_to_world(PinballConstants.CONTROL_CENTER, 0.68)
	shrine.material_override = _pinball_shrine_mat
	_pinball_root.add_child(shrine)


func trigger_bell_ram() -> void:
	_bell_wobble = 1.0


func sync_state(session: MatchSession, dt: float) -> void:
	_anim_time += dt
	var is_control := session.mode == ModeCatalog.MODE_CONTROL_POINT
	var is_brawl := session.mode == ModeCatalog.MODE_ARENA_BRAWL
	var is_polo := session.mode == ModeCatalog.MODE_ROYAL_POLO
	var is_rally := session.mode == ModeCatalog.MODE_IRON_RALLY
	var is_pinball := session.mode == ModeCatalog.MODE_ROYAL_PINBALL

	_pillars_root.visible = session.pillars_enabled()
	_altar_root.visible = is_control
	_posts_root.visible = session.posts_enabled()
	_brawl_pits_root.visible = is_brawl
	_polo_root.visible = is_polo
	_rally_root.visible = is_rally
	_pinball_root.visible = is_pinball

	# Animate stall gates lowering when match leaves countdown.
	var want_open := 0.0 if session.stalls_active() else 1.0
	_stall_open_t = move_toward(_stall_open_t, want_open, dt * 4.2)
	_stalls_root.position.y = -_stall_open_t * 1.45
	_stalls_root.visible = _stall_open_t < 0.99

	# Sync Royal Pinball Bumpers & Fever Shrine
	if is_pinball:
		var bmps := session.royal_pinball.bumpers
		for i in range(mini(bmps.size(), _pinball_bumper_nodes.size())):
			var bd: Dictionary = bmps[i]
			var node := _pinball_bumper_nodes[i]
			node.position = PinballConstants.logic_to_world(bd["pos"], 0.0)
			var fl: float = float(bd["flash"])
			var base_sc := RoyalPinballMode.BUMPER_RADIUS / 1.15
			var sc := base_sc * (1.0 + fl * 0.45)
			node.scale = Vector3(sc, 1.0 + fl * 0.25, sc)
		var is_fever := session.royal_pinball.fever_remain > 0.0
		_pinball_shrine_mat.emission_energy_multiplier = (1.8 + 0.8 * sin(_anim_time * 12.0)) if is_fever else 0.35

	# Sync Royal Polo 3D Ball
	if is_polo:
		var ps := session.royal_polo.get_snapshot()
		_polo_ball_node.visible = bool(ps["in_play"])
		if _polo_ball_node.visible:
			_polo_ball_node.position = PinballConstants.logic_to_world(ps["pos"], 0.0)
			_polo_ball_mesh.rotation.z = -float(ps["spin"])
			var is_pow: bool = float(ps["power_remain"]) > 0.05
			_polo_fire_ring.visible = is_pow
			_polo_ball_mat.emission_energy_multiplier = 2.0 if is_pow else 0.45

	# Sync Control Point Altar position & color
	if is_control:
		_altar_ring_node.position = Vector3(session.altar_x, 0.0, PinballConstants.CONTROL_CENTER.y)
		var ring_col := Color(0.95, 0.82, 0.38)
		if session.altar_contested:
			var pulse := 0.5 + 0.5 * sin(_anim_time * 12.0)
			ring_col = Color(1.0, 0.65, 0.18).lerp(Color(1.0, 0.95, 0.55), pulse)
		elif session.altar_pushing == "red":
			ring_col = Color(0.95, 0.28, 0.22)
		elif session.altar_pushing == "blue":
			ring_col = Color(0.24, 0.52, 0.96)
		_altar_ring_mat.albedo_color = ring_col
		_altar_ring_mat.emission = ring_col
		_altar_disc_mat.albedo_color = Color(ring_col.r, ring_col.g, ring_col.b, 0.18)
		_altar_disc_mat.emission = ring_col

		if _bell_wobble > 0.0:
			_bell_wobble = maxf(0.0, _bell_wobble - dt * 2.2)
			_altar_bell_pivot.rotation.z = sin(_anim_time * 34.0) * 0.26 * _bell_wobble
			for bm in _altar_bell_mats:
				bm.emission_enabled = true
				bm.emission = Color(1.0, 0.82, 0.30)
				bm.emission_energy_multiplier = 0.25 + _bell_wobble * 2.2
		else:
			_altar_bell_pivot.rotation.z = 0.0
			for bm in _altar_bell_mats:
				bm.emission_energy_multiplier = 0.22

	# Sync Eight-Kill Chalice pickup & warning sigil
	var pickup := session.potion_field.get_pickup() if session.mode == ModeCatalog.MODE_EIGHT_KILL else {}
	if not pickup.is_empty():
		_potion_root.visible = true
		_potion_root.position = PinballConstants.logic_to_world(pickup["pos"], 0.0)
		var col: Color = PotionField.KIND_COLORS.get(pickup["kind"], Color.GOLD)
		for pm in _potion_crystal_mats:
			pm.albedo_color = col
			pm.emission_enabled = true
			pm.emission = col
			pm.emission_energy_multiplier = 1.6
		_potion_ring_mat.albedo_color = Color(col.r, col.g, col.b, 0.65)
		_potion_ring_mat.emission = col
		_potion_crystal.position.y = 0.55 + sin(_anim_time * 4.2) * 0.18
		_potion_crystal.rotation.y += dt * 2.2
	else:
		_potion_root.visible = false

	var warn := session.potion_field.get_warning() if session.mode == ModeCatalog.MODE_EIGHT_KILL else {}
	if not warn.is_empty() and pickup.is_empty():
		_warn_root.visible = true
		_warn_root.position = PinballConstants.logic_to_world(warn["pos"], 0.0)
		var col: Color = PotionField.KIND_COLORS.get(warn["kind"], Color.GOLD)
		var ratio := clampf(float(warn["remain"]) / PinballConstants.POTION_WARN_SEC, 0.0, 1.0)
		var s := 0.55 + ratio * 0.85
		_warn_ring.scale = Vector3(s, 0.15, s)
		_warn_ring_mat.albedo_color = Color(col.r, col.g, col.b, 0.55)
		_warn_ring_mat.emission = col
	else:
		_warn_root.visible = false
