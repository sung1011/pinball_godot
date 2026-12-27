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
			return "低(省电)"
		QUALITY_MEDIUM:
			return "中(Web推荐)" if OS.has_feature("web") else "中(流畅)"
		_:
			return "高(全开)"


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


## Walks an instantiated Blender hero .glb, clones & upgrades every surface material with
## micro-detail normal maps, cel-shaded toon PBR, warm rim light, comic ink outline,
## team barding color, Boss armor theme, and Royal Stable mount coat dye.
static func enhance_hero_glb(root: Node3D, body: KnightBody, hero_accent: Color, team_color: Color) -> Dictionary:
	var barding_mats: Array[StandardMaterial3D] = []
	var weapon_tip_mats: Array[StandardMaterial3D] = []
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
			var mat: StandardMaterial3D
			if src_mat is StandardMaterial3D:
				mat = src_mat.duplicate()
			else:
				mat = StandardMaterial3D.new()
				mat.albedo_color = Color(0.85, 0.85, 0.85)

			var mname: String = mat.resource_name
			var low := mname.to_lower()
			var is_glow := low.contains("glow") or low.contains("eye") or low.contains("gem") or low.contains("weapontip") or low.contains("tip")

			# Apply team color to Barding / Cape / Team Cloth slots
			if low.contains("barding") or low.contains("team"):
				mat.albedo_color = Color(0.34, 0.10, 0.42) if body.is_boss else team_color
				mat.roughness = 0.52
				mat.metallic = 0.14
				barding_mats.append(mat)
			elif low.contains("coat") and (has_custom_dye or body.is_boss):
				mat.albedo_color = body.mount_coat_color if has_custom_dye else mat.albedo_color.darkened(0.42)
			elif low.contains("armor") and body.is_boss:
				mat.albedo_color = Color(0.24, 0.20, 0.30)
				mat.metallic = 0.88
				mat.roughness = 0.24
			elif low.contains("weapontip") or low.contains("tip"):
				mat.albedo_color = hero_accent.lightened(0.22)
				mat.emission_enabled = true
				mat.emission = hero_accent
				mat.emission_energy_multiplier = 1.35
				weapon_tip_mats.append(mat)

			# Upgrade shading & procedural micro-detail normal maps
			mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
			mat.rim_enabled = true
			mat.rim = 0.42 if is_glow else 0.34
			mat.rim_tint = 0.48

			var skind := _classify_surface_kind(mname, mat.metallic)
			if not skind.is_empty() and not is_glow:
				mat.normal_texture = get_detail_normal(skind)
				mat.normal_enabled = (qlv >= QUALITY_MEDIUM)
				mat.normal_scale = 0.26 if skind == "metal" else 0.34
				mat.uv1_triplanar = true
				mat.uv1_scale = Vector3(4.5, 4.5, 4.5)

			# Crisp comic ink outline on solid sculpted parts (skip small eyes / glowing aura cores)
			if not low.contains("eye") and not low.contains("aura") and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				mat.set_meta("outline_kind", "hero")
				mat.next_pass = outline if qlv >= QUALITY_MEDIUM else null

			mi.set_surface_override_material(si, mat)

	return {
		"barding_mats": barding_mats,
		"weapon_tip_mats": weapon_tip_mats,
	}


## Enhances any Blender arena prop .glb (bell, pillar, joust post, crown, pinball bumper, chalice)
## with micro-detail normal maps, cel-shaded PBR, and optional crisp outline.
static func enhance_prop_glb(root: Node3D, with_outline: bool = true) -> Array[StandardMaterial3D]:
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
			var mat: StandardMaterial3D
			if src_mat is StandardMaterial3D:
				mat = src_mat.duplicate()
			else:
				mat = StandardMaterial3D.new()
			var mname := mat.resource_name
			var skind := _classify_surface_kind(mname, mat.metallic)
			mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
			mat.rim_enabled = true
			mat.rim = 0.28
			mat.rim_tint = 0.42
			if not skind.is_empty():
				mat.normal_texture = get_detail_normal(skind)
				mat.normal_enabled = (qlv >= QUALITY_MEDIUM)
				mat.normal_scale = 0.45 if skind == "stone" else 0.32
				mat.uv1_triplanar = true
				mat.uv1_scale = Vector3(3.2, 3.2, 3.2)
			if with_outline and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				mat.set_meta("outline_kind", "prop")
				mat.next_pass = outline if qlv >= QUALITY_MEDIUM else null
			mi.set_surface_override_material(si, mat)
			out_mats.append(mat)
	return out_mats


## Live-updates normal maps & inverted-hull ink outlines on any already-instantiated 3D subtree.
static func apply_quality_to_subtree(root: Node, level: int) -> void:
	if root == null:
		return
	var enable_detail := level >= QUALITY_MEDIUM
	var hero_outline := get_ink_outline_mat() if enable_detail else null
	var prop_outline := get_prop_outline_mat() if enable_detail else null
	var seen_meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, seen_meshes)
	for mi in seen_meshes:
		if mi.material_override is StandardMaterial3D:
			_apply_quality_to_mat(mi.material_override as StandardMaterial3D, enable_detail, hero_outline, prop_outline)
		if mi.mesh != null:
			for si in range(mi.mesh.get_surface_count()):
				var sm := mi.get_surface_override_material(si) as StandardMaterial3D
				if sm != null:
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
