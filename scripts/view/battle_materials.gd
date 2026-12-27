class_name BattleMaterials
extends RefCounted

## Centralized PBR micro-detail + cel-shaded toon + comic ink-outline material library
## for Blender-authored .glb heroes, weapons, arena props, and stadium surfaces.
##
## Uses seamless procedural FastNoiseLite NormalMaps (zero external texture bloat) so
## hammered steel, woven barding cloth, beast fur/leather, chiseled limestone, oak timber,
## and tournament turf all catch directional sunlight with crisp tactile detail.

const QUALITY_LOW: int = 0
const QUALITY_MEDIUM: int = 1
const QUALITY_HIGH: int = 2

static var _quality_level: int = -1 # -1 = auto (MEDIUM on Web, HIGH on Desktop)
static var _ink_outline_mat: ShaderMaterial = null
static var _prop_outline_mat: ShaderMaterial = null
static var _normal_cache: Dictionary = {} # kind -> NoiseTexture2D
static var _shared_hero_mats: Dictionary = {} # key -> StandardMaterial3D
static var _shared_prop_mats: Dictionary = {} # key -> StandardMaterial3D
static var _stats_shared_hits: int = 0
static var _stats_unique_allocs: int = 0
static var _stats_outlines_applied: int = 0
static var _stats_outlines_skipped: int = 0


static func get_cache_stats() -> Dictionary:
	var total := _stats_shared_hits + _stats_unique_allocs
	return {
		"shared_hero_mats": _shared_hero_mats.size(),
		"shared_prop_mats": _shared_prop_mats.size(),
		"shared_hits": _stats_shared_hits,
		"unique_allocs": _stats_unique_allocs,
		"hit_ratio": float(_stats_shared_hits) / float(maxi(1, total)),
		"outlines_applied": _stats_outlines_applied,
		"outlines_skipped": _stats_outlines_skipped,
	}


static func get_quality_level() -> int:
	if _quality_level < 0:
		_quality_level = QUALITY_MEDIUM if OS.has_feature("web") else QUALITY_HIGH
	return _quality_level


static func set_quality_level(level: int) -> void:
	_quality_level = clampi(level, QUALITY_LOW, QUALITY_HIGH)


static func get_quality_label(level: int = -1) -> String:
	var lv := get_quality_level() if level < 0 else level
	match lv:
		QUALITY_LOW:
			return "低"
		QUALITY_MEDIUM:
			return "中"
		_:
			return "高"


static func get_ink_outline_mat() -> ShaderMaterial:
	if _ink_outline_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled, fog_disabled;
uniform vec4 outline_color : source_color = vec4(0.10, 0.07, 0.06, 1.0);
uniform float outline_width = 0.019;
void vertex() {
	VERTEX += NORMAL * outline_width;
}
void fragment() {
	ALBEDO = outline_color.rgb;
}
"""
		_ink_outline_mat = ShaderMaterial.new()
		_ink_outline_mat.shader = sh
	return _ink_outline_mat


static func get_prop_outline_mat() -> ShaderMaterial:
	if _prop_outline_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled, fog_disabled;
uniform vec4 outline_color : source_color = vec4(0.12, 0.09, 0.07, 1.0);
uniform float outline_width = 0.024;
void vertex() {
	VERTEX += NORMAL * outline_width;
}
void fragment() {
	ALBEDO = outline_color.rgb;
}
"""
		_prop_outline_mat = ShaderMaterial.new()
		_prop_outline_mat.shader = sh
	return _prop_outline_mat


static func get_detail_normal(kind: String) -> NoiseTexture2D:
	if _normal_cache.has(kind):
		return _normal_cache[kind]

	var tex := NoiseTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.as_normal_map = true

	var n := FastNoiseLite.new()
	match kind:
		"metal":
			n.noise_type = FastNoiseLite.TYPE_PERLIN
			n.frequency = 0.14
			n.fractal_octaves = 3
			tex.bump_strength = 2.6
		"cloth":
			n.noise_type = FastNoiseLite.TYPE_CELLULAR
			n.frequency = 0.24
			n.fractal_octaves = 2
			tex.bump_strength = 3.4
		"organic":
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			n.frequency = 0.16
			n.fractal_octaves = 4
			tex.bump_strength = 4.0
		"wood":
			n.noise_type = FastNoiseLite.TYPE_PERLIN
			n.frequency = 0.08
			n.fractal_octaves = 4
			tex.bump_strength = 4.8
		"stone":
			n.noise_type = FastNoiseLite.TYPE_CELLULAR
			n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
			n.frequency = 0.09
			n.fractal_octaves = 3
			tex.bump_strength = 6.2
		"turf":
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX
			n.frequency = 0.22
			n.fractal_octaves = 4
			tex.bump_strength = 4.5
		_:
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			n.frequency = 0.12
			tex.bump_strength = 3.0

	tex.noise = n
	_normal_cache[kind] = tex
	return tex


static func make_arena_mat(color: Color, surface_kind: String = "", roughness: float = 0.72, metallic: float = 0.0, emission_col: Color = Color.BLACK, emission_energy: float = 0.0, transparent: bool = false, uv_scale: float = 2.5) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	var qlv := get_quality_level()
	if not transparent:
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
		mat.rim_enabled = true
		mat.rim = 0.18
		mat.rim_tint = 0.35
	if not surface_kind.is_empty():
		mat.normal_texture = get_detail_normal(surface_kind)
		mat.normal_enabled = (qlv >= QUALITY_MEDIUM)
		mat.normal_scale = 0.42 if surface_kind == "turf" else (0.55 if surface_kind == "stone" else 0.36)
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission_col
		mat.emission_energy_multiplier = emission_energy
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


static func _classify_surface_kind(mat_name: String, metallic: float) -> String:
	var low := mat_name.to_lower()
	if low.contains("barding") or low.contains("cape") or low.contains("cloth") or low.contains("robe") or low.contains("scarf"):
		return "cloth"
	if low.contains("wood") or low.contains("shaft") or low.contains("oak"):
		return "wood"
	if low.contains("stone") or low.contains("rock") or low.contains("pillar"):
		return "stone"
	if low.contains("armor") or low.contains("steel") or low.contains("iron") or low.contains("bronze") or low.contains("gold") or low.contains("metal") or low.contains("blade") or low.contains("crystal") or metallic >= 0.55:
		return "metal"
	if low.contains("coat") or low.contains("fur") or low.contains("feather") or low.contains("leather") or low.contains("mane") or low.contains("hair") or low.contains("beard") or low.contains("horn"):
		return "organic"
	return ""


## Selective outline filter: keeps crisp comic ink silhouettes on major body/armor/weapon surfaces
## while skipping tiny internal accents (eyes, gems, rivets, hooves, hair, belts) to cut outline draw calls.
static func _should_outline_hero_mat(low: String, transparency: int) -> bool:
	if transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return false
	for skip_tok in ["eye", "aura", "gem", "glow", "rivet", "stud", "buckle", "strap", "belt", "hoof", "claw", "tusk", "ring", "orb"]:
		if low.contains(skip_tok):
			return false
	return true


static func _upgrade_standard_mat(src_mat: Material, mname: String, is_glow: bool, qlv: int, outline: ShaderMaterial, allow_outline: bool, outline_kind: String, uv_scale: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D
	if src_mat is StandardMaterial3D:
		mat = src_mat.duplicate()
	else:
		mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.85, 0.85, 0.85)
		mat.resource_name = mname

	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.rim_enabled = true
	mat.rim = 0.42 if is_glow else (0.28 if outline_kind == "prop" else 0.34)
	mat.rim_tint = 0.42 if outline_kind == "prop" else 0.48

	var skind := _classify_surface_kind(mname, mat.metallic)
	if not skind.is_empty() and not is_glow:
		mat.normal_texture = get_detail_normal(skind)
		mat.normal_enabled = (qlv >= QUALITY_MEDIUM)
		if outline_kind == "prop":
			mat.normal_scale = 0.45 if skind == "stone" else 0.32
		else:
			mat.normal_scale = 0.26 if skind == "metal" else 0.34
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)

	if allow_outline and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		mat.set_meta("outline_kind", outline_kind)
		mat.next_pass = outline if qlv >= QUALITY_MEDIUM else null
		_stats_outlines_applied += 1
	else:
		_stats_outlines_skipped += 1
	return mat


## Walks an instantiated Blender hero .glb and assigns GPU-batchable shared materials for all
## static surfaces, allocating at most 1 dynamic barding material + 1 dynamic weapon-tip material
## per knight for real-time hit flashes and spear charge glow.
static func enhance_hero_glb(root: Node3D, body: KnightBody, hero_accent: Color, team_color: Color) -> Dictionary:
	var barding_mats: Array[StandardMaterial3D] = []
	var weapon_tip_mats: Array[StandardMaterial3D] = []
	var knight_barding_mat: StandardMaterial3D = null
	var knight_tip_mat: StandardMaterial3D = null
	var has_custom_dye := body.mount_coat_color.a > 0.1
	var qlv := get_quality_level()
	var outline := get_ink_outline_mat()
	var seen_meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, seen_meshes)

	for mi in seen_meshes:
		if mi.mesh == null:
			continue
		var surf_cnt := mi.mesh.get_surface_count()
		for si in range(surf_cnt):
			var src_mat: Material = mi.get_active_material(si)
			var mname: String = src_mat.resource_name if src_mat != null else ""
			var low := mname.to_lower()
			var is_barding := low.contains("barding") or low.contains("team")
			var is_tip := low.contains("weapontip") or low.contains("tip")
			var is_glow := low.contains("glow") or low.contains("eye") or low.contains("gem") or is_tip

			if is_barding:
				if knight_barding_mat == null:
					knight_barding_mat = _upgrade_standard_mat(src_mat, mname, false, qlv, outline, true, "hero", 4.5)
					knight_barding_mat.albedo_color = Color(0.34, 0.10, 0.42) if body.is_boss else team_color
					knight_barding_mat.roughness = 0.52
					knight_barding_mat.metallic = 0.14
					barding_mats.append(knight_barding_mat)
					_stats_unique_allocs += 1
				else:
					_stats_shared_hits += 1
				mi.set_surface_override_material(si, knight_barding_mat)
				continue

			if is_tip:
				if knight_tip_mat == null:
					knight_tip_mat = _upgrade_standard_mat(src_mat, mname, true, qlv, outline, true, "hero", 4.5)
					knight_tip_mat.albedo_color = hero_accent.lightened(0.22)
					knight_tip_mat.emission_enabled = true
					knight_tip_mat.emission = hero_accent
					knight_tip_mat.emission_energy_multiplier = 1.35
					weapon_tip_mats.append(knight_tip_mat)
					_stats_unique_allocs += 1
				else:
					_stats_shared_hits += 1
				mi.set_surface_override_material(si, knight_tip_mat)
				continue

			# Static hero surface -> share globally across all knights & respawns!
			var src_std := src_mat as StandardMaterial3D
			var src_col_hex := src_std.albedo_color.to_html(true) if src_std != null else "dcdcdcff"
			var src_metal_q := int(round((src_std.metallic if src_std != null else 0.0) * 100.0))
			var src_rough_q := int(round((src_std.roughness if src_std != null else 0.5) * 100.0))
			var src_transp := src_std.transparency if src_std != null else BaseMaterial3D.TRANSPARENCY_DISABLED
			var dye_tag := body.mount_coat_color.to_html(true) if (low.contains("coat") and has_custom_dye) else ""
			var boss_tag := 1 if (body.is_boss and (low.contains("coat") or low.contains("armor"))) else 0
			var cache_key := "%s|%s|%d|%d|%d|%d|%s" % [mname, src_col_hex, src_metal_q, src_rough_q, src_transp, boss_tag, dye_tag]

			var shared_mat: StandardMaterial3D = _shared_hero_mats.get(cache_key)
			if shared_mat != null:
				_stats_shared_hits += 1
				mi.set_surface_override_material(si, shared_mat)
				continue

			var allow_out := _should_outline_hero_mat(low, src_transp)
			var mat := _upgrade_standard_mat(src_mat, mname, is_glow, qlv, outline, allow_out, "hero", 4.5)
			if low.contains("coat") and (has_custom_dye or body.is_boss):
				mat.albedo_color = body.mount_coat_color if has_custom_dye else mat.albedo_color.darkened(0.42)
			elif low.contains("armor") and body.is_boss:
				mat.albedo_color = Color(0.24, 0.20, 0.30)
				mat.metallic = 0.88
				mat.roughness = 0.24

			_shared_hero_mats[cache_key] = mat
			_stats_unique_allocs += 1
			mi.set_surface_override_material(si, mat)

	return {
		"barding_mats": barding_mats,
		"weapon_tip_mats": weapon_tip_mats,
	}


## Enhances any Blender arena prop .glb (bell, pillar, joust post, crown, pinball bumper, chalice).
## Static props (mutable=false) share cached StandardMaterial3D instances across all duplicates.
static func enhance_prop_glb(root: Node3D, with_outline: bool = true, mutable: bool = false) -> Array[StandardMaterial3D]:
	var out_mats: Array[StandardMaterial3D] = []
	var qlv := get_quality_level()
	var outline := get_prop_outline_mat()
	var seen_meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, seen_meshes)

	for mi in seen_meshes:
		if mi.mesh == null:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var src_mat: Material = mi.get_active_material(si)
			var mname: String = src_mat.resource_name if src_mat != null else ""
			var low := mname.to_lower()
			var src_std := src_mat as StandardMaterial3D
			var src_col_hex := src_std.albedo_color.to_html(true) if src_std != null else "dcdcdcff"
			var src_metal_q := int(round((src_std.metallic if src_std != null else 0.0) * 100.0))
			var src_transp := src_std.transparency if src_std != null else BaseMaterial3D.TRANSPARENCY_DISABLED

			if not mutable:
				var pkey := "%s|%s|%d|%d|%d" % [mname, src_col_hex, src_metal_q, src_transp, 1 if with_outline else 0]
				var cached: StandardMaterial3D = _shared_prop_mats.get(pkey)
				if cached != null:
					_stats_shared_hits += 1
					mi.set_surface_override_material(si, cached)
					out_mats.append(cached)
					continue
				var allow_out := with_outline and not low.contains("glow") and src_transp == BaseMaterial3D.TRANSPARENCY_DISABLED
				var smat := _upgrade_standard_mat(src_mat, mname, low.contains("glow"), qlv, outline, allow_out, "prop", 3.2)
				_shared_prop_mats[pkey] = smat
				_stats_unique_allocs += 1
				mi.set_surface_override_material(si, smat)
				out_mats.append(smat)
			else:
				var allow_out := with_outline and not low.contains("glow") and src_transp == BaseMaterial3D.TRANSPARENCY_DISABLED
				var mmat := _upgrade_standard_mat(src_mat, mname, low.contains("glow"), qlv, outline, allow_out, "prop", 3.2)
				_stats_unique_allocs += 1
				mi.set_surface_override_material(si, mmat)
				out_mats.append(mmat)
	return out_mats


## Live-updates normal maps & inverted-hull ink outlines on cached & active 3D materials.
static func apply_quality_to_subtree(root: Node, level: int) -> void:
	var enable_detail := level >= QUALITY_MEDIUM
	var hero_outline := get_ink_outline_mat() if enable_detail else null
	var prop_outline := get_prop_outline_mat() if enable_detail else null
	var visited: Dictionary = {}

	for sm in _shared_hero_mats.values():
		var m := sm as StandardMaterial3D
		if m != null and not visited.has(m):
			visited[m] = true
			_apply_quality_to_mat(m, enable_detail, hero_outline, prop_outline)
	for sm in _shared_prop_mats.values():
		var m := sm as StandardMaterial3D
		if m != null and not visited.has(m):
			visited[m] = true
			_apply_quality_to_mat(m, enable_detail, hero_outline, prop_outline)

	if root == null:
		return
	var seen_meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, seen_meshes)
	for mi in seen_meshes:
		if mi.material_override is StandardMaterial3D:
			var mo := mi.material_override as StandardMaterial3D
			if not visited.has(mo):
				visited[mo] = true
				_apply_quality_to_mat(mo, enable_detail, hero_outline, prop_outline)
		if mi.mesh != null:
			for si in range(mi.mesh.get_surface_count()):
				var sm := mi.get_surface_override_material(si) as StandardMaterial3D
				if sm != null and not visited.has(sm):
					visited[sm] = true
					_apply_quality_to_mat(sm, enable_detail, hero_outline, prop_outline)


static func _apply_quality_to_mat(mat: StandardMaterial3D, enable_detail: bool, hero_outline: ShaderMaterial, prop_outline: ShaderMaterial) -> void:
	if mat.normal_texture != null:
		mat.normal_enabled = enable_detail
	if mat.has_meta("outline_kind"):
		var okind: String = str(mat.get_meta("outline_kind"))
		mat.next_pass = prop_outline if okind == "prop" else hero_outline


static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for ch in node.get_children():
		_collect_meshes(ch, out)
