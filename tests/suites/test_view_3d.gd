extends RefCounted

## Domain test suite: 3D cel-shaded materials, procedural normal maps, all 10 hero Blender GLB rigs,
## GPU material sharing cache stats, and lean procedural fallback builder verification.


static func run(t) -> void:
	_test_battle_materials_and_10_hero_rigs(t)
	_test_fallback_procedural_builders(t)
	_test_web_font_glyph_coverage(t)


static func _test_battle_materials_and_10_hero_rigs(t) -> void:
	# Verify BattleMaterials procedural normal maps & cel-shaded ink outline shader
	for kind in ["metal", "cloth", "organic", "wood", "stone", "turf"]:
		var ntex := BattleMaterials.get_detail_normal(kind)
		t.check(ntex != null and ntex.as_normal_map, "BattleMaterials generates seamless procedural normal map '%s'" % kind)
	var outline_m := BattleMaterials.get_ink_outline_mat()
	t.check(outline_m != null and outline_m.shader != null, "3D cel-shaded ink outline ShaderMaterial compiles cleanly")
	var sample_mat := KnightMountBuilder.make_mat(Color(0.8, 0.2, 0.2))
	t.check(sample_mat.next_pass == outline_m and sample_mat.diffuse_mode == BaseMaterial3D.DIFFUSE_TOON, "Hero PBR materials apply DIFFUSE_TOON + inverted-hull ink outline")

	for hid in HeroCatalog.HERO_IDS:
		var b := KnightBody.create(10, "red", 1, true, Vector2(15.0, 10.0), Vector2.RIGHT, hid)
		b.vel = Vector2(7.5, 0.0)
		b.turn_lean = 0.35
		var rig := Knight3D.new()
		rig.setup(b)
		for _i in range(10):
			rig.sync_from_body(b, 1.0 / 60.0)
		var mesh_cnt: int = t.count_meshes(rig)
		t.check(rig.uses_blender_glb, "Hero '%s' loads sculpted Blender 4.0 GLB model" % hid)
		var enh_mat: StandardMaterial3D = t.find_enhanced_glb_mat(rig._horse_root)
		t.check(
			enh_mat != null
			and enh_mat.diffuse_mode == BaseMaterial3D.DIFFUSE_TOON
			and enh_mat.next_pass == outline_m
			and rig._barding_mats.size() == 1
			and rig._weapon_tip_mats.size() == 1,
			"Hero '%s' GLB applies BattleMaterials micro-detail normal map, toon shading, ink outline, and single-slot barding/weapon hooks" % hid
		)
		t.check(
			mesh_cnt >= 20
			and rig._leg_fl != null
			and rig._neck_pivot != null
			and rig._tail_pivot != null
			and rig._lance_pivot != null,
			"Hero 3D rig '%s' builds detailed articulated mount+rider+weapon (%d batched meshes)" % [hid, mesh_cnt]
		)
		if hid == "chain" or hid == "gale":
			t.check(rig._wing_l != null and rig._wing_r != null and absf(rig._wing_l.rotation.x) > 0.01, "Winged hero '%s' animates articulated wings" % hid)
		if hid == "prism" or hid == "gale" or hid == "ring":
			t.check(rig._ornament_spin != null, "Hero '%s' includes spinning 3D signature ornament" % hid)
		if hid != "nail" and hid != "well":
			t.check(rig._cape_pivot != null and rig._cape_pivot.rotation.z < -0.1, "Hero '%s' animates fluttering cape/scarf" % hid)
		rig.free()

	# Verify P1 GPU material sharing across two knights of the same hero (static armor shared, dynamic barding unique)
	var b_a := KnightBody.create(11, "red", 1, true, Vector2(12.0, 10.0), Vector2.RIGHT, "hook")
	var b_b := KnightBody.create(12, "blue", 1, false, Vector2(22.0, 10.0), Vector2.LEFT, "hook")
	var rig_a := Knight3D.new()
	var rig_b := Knight3D.new()
	rig_a.setup(b_a)
	rig_b.setup(b_b)
	var mat_a: StandardMaterial3D = t.find_enhanced_glb_mat(rig_a._horse_root)
	var mat_b: StandardMaterial3D = t.find_enhanced_glb_mat(rig_b._horse_root)
	t.check(
		mat_a != null and mat_a == mat_b and rig_a._barding_mats[0] != rig_b._barding_mats[0],
		"BattleMaterials shares static hero materials across knights while keeping per-knight barding independent"
	)
	var cstats := BattleMaterials.get_cache_stats()
	t.check(
		int(cstats["shared_hits"]) >= 80 and float(cstats["hit_ratio"]) >= 0.35 and int(cstats["outlines_skipped"]) > 0,
		"BattleMaterials cache hits >=80 (ratio %.0f%%) and selective outlines skip tiny detail passes" % (float(cstats["hit_ratio"]) * 100.0)
	)
	rig_a.free()
	rig_b.free()


static func _test_fallback_procedural_builders(t) -> void:
	# Verify slimmed emergency fallback builders still construct articulated mount, rider, wings, ornament, and weapon
	var root := Node3D.new()
	var body := KnightBody.create(99, "red", 1, true, Vector2(10.0, 10.0), Vector2.RIGHT, "gale")
	var barding := KnightMountBuilder.make_mat(Color(0.85, 0.22, 0.20))
	var armor := KnightMountBuilder.make_mat(Color(0.76, 0.80, 0.86), 0.3, 0.8)
	var accent := KnightMountBuilder.make_mat(Color(0.30, 0.90, 0.82), 0.25, 0.4)

	var mount_info := KnightMountBuilder.build_mount(root, "gale", body, barding, armor, accent)
	var rider_root := Node3D.new()
	rider_root.position.y = float(mount_info["rider_seat_y"])
	root.add_child(rider_root)
	var rider_info := KnightRiderBuilder.build_rider(rider_root, "gale", barding, armor, accent, false)
	var weapon_pivot := Node3D.new()
	root.add_child(weapon_pivot)
	var tip_mat := KnightRiderBuilder.build_weapon(weapon_pivot, "gale", Color(0.30, 0.90, 0.82), 2.0)

	t.check(
		mount_info["neck_pivot"] != null
		and mount_info["tail_pivot"] != null
		and mount_info["legs"].size() == 4
		and mount_info["wing_l"] != null
		and mount_info["wing_r"] != null
		and rider_info["cape_pivot"] != null
		and rider_info["ornament_spin"] != null
		and tip_mat != null
		and t.count_meshes(root) >= 18,
		"Lean procedural fallback builders produce full articulated mount+rider+weapon rig"
	)
	root.free()


static func _test_web_font_glyph_coverage(t) -> void:
	var font := load("res://assets/fonts/game_font.tres") as Font
	t.check(font != null, "Bundled Web game_font.tres loads cleanly")
	if font == null:
		return
	var sample_chars := "骑士冲杀智能施法暂停界面精细静音反馈战乐设置画质⚔👑●★"
	var missing: PackedStringArray = []
	for i in range(sample_chars.length()):
		var cp := sample_chars.unicode_at(i)
		if not font.has_char(cp):
			missing.append(sample_chars.substr(i, 1))
	t.check(missing.is_empty(), "Bundled game_font.tres covers all sampled CJK/P3/Symbola glyphs (missing: %s)" % "".join(missing))
