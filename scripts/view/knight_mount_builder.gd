class_name KnightMountBuilder
extends RefCounted

## Builds bespoke 3D articulated mounts matching all 10 heroes' official standee designs:
##   hook   -> Armored White Warhorse      well   -> Giant Bighorn Ram
##   ring   -> Silver Frost Stag           mirror -> Crystal Unicorn
##   chain  -> Winged Golden Griffin       quake  -> Bronze Armored War Rhino
##   nail   -> Armored Iron War Boar       gale   -> Winged Turquoise Wind Steed
##   arc    -> Shadow Black Panther        prism  -> Cosmic Violet Lynx
##
## Local coordinate convention: +X forward, +Y up, -Z left (shield), +Z right (weapon).


static var _ink_outline_mat: ShaderMaterial = null


static func get_ink_outline_mat() -> ShaderMaterial:
	if _ink_outline_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled, fog_disabled;
uniform vec4 outline_color : source_color = vec4(0.11, 0.08, 0.07, 1.0);
uniform float outline_width = 0.022;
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


static func make_mat(col: Color, rough: float = 0.55, metal: float = 0.08, em_col: Color = Color.BLACK, em_e: float = 0.0, alpha: bool = false, use_outline: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if not alpha:
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_TOON
		m.rim_enabled = true
		m.rim = 0.36
		m.rim_tint = 0.45
		if use_outline:
			m.next_pass = get_ink_outline_mat()
	if em_e > 0.0:
		m.emission_enabled = true
		m.emission = em_col
		m.emission_energy_multiplier = em_e
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, rot_deg: Vector3, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _cap(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 14
	m.rings = 6
	return m


static func _sph(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 14
	m.rings = 8
	return m


static func _box(sz: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = sz
	return m


static func _cyl(rt: float, rb: float, h: float, segs: int = 12) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = segs
	return m


static func _make_leg(parent: Node3D, offset: Vector3, upper_mat: Material, foot_mat: Material, r_top: float, length: float, foot_kind: String = "hoof", armor_mat: Material = null, fetlock_mat: Material = null) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = offset
	parent.add_child(pivot)

	# Upper muscular thigh/shoulder
	_add_mesh(pivot, _cap(r_top * 1.12, length * 0.54), Vector3(0.0, -length * 0.24, 0.0), Vector3.ZERO, upper_mat)
	# Lower shin
	_add_mesh(pivot, _cap(r_top * 0.82, length * 0.56), Vector3(0.0, -length * 0.62, 0.0), Vector3.ZERO, upper_mat)

	if armor_mat != null:
		_add_mesh(pivot, _cyl(r_top * 1.02, r_top * 0.94, length * 0.34, 10), Vector3(0.02, -length * 0.62, 0.0), Vector3.ZERO, armor_mat)

	if fetlock_mat != null:
		_add_mesh(pivot, _cyl(r_top * 0.92, r_top * 1.28, 0.14, 10), Vector3(-0.02, -length * 0.82, 0.0), Vector3.ZERO, fetlock_mat)

	if foot_kind == "paw":
		_add_mesh(pivot, _sph(r_top * 1.18), Vector3(0.04, -length * 0.92, 0.0), Vector3.ZERO, foot_mat, Vector3(1.25, 0.65, 1.05))
	elif foot_kind == "talon":
		_add_mesh(pivot, _cyl(r_top * 0.72, r_top * 0.68, length * 0.45, 10), Vector3(0.0, -length * 0.68, 0.0), Vector3.ZERO, foot_mat)
		for ang in [-24.0, 0.0, 24.0]:
			var rad := deg_to_rad(ang)
			_add_mesh(pivot, _cyl(0.012, 0.036, 0.18, 6), Vector3(0.09 * cos(rad), -length * 0.94, 0.09 * sin(rad)), Vector3(0.0, -ang, -72.0), foot_mat)
	elif foot_kind == "rhino":
		_add_mesh(pivot, _cyl(r_top * 1.02, r_top * 1.18, 0.14, 10), Vector3(0.0, -length * 0.92, 0.0), Vector3.ZERO, foot_mat)
		for dz in [-0.07, 0.0, 0.07]:
			_add_mesh(pivot, _sph(0.045), Vector3(r_top * 0.92, -length * 0.96, dz), Vector3.ZERO, make_mat(Color(0.80, 0.76, 0.66), 0.5, 0.1))
	else:
		_add_mesh(pivot, _cyl(r_top * 0.86, r_top * 1.06, 0.11, 10), Vector3(0.0, -length * 0.94, 0.0), Vector3.ZERO, foot_mat)
	return pivot


static func _add_eyes(parent: Node3D, pos_front: Vector3, z_spread: float, r: float, eye_mat: Material) -> void:
	for s in [-1.0, 1.0]:
		_add_mesh(parent, _sph(r), Vector3(pos_front.x, pos_front.y, s * z_spread), Vector3.ZERO, eye_mat)


static func _build_saddle_and_blanket(horse_root: Node3D, seat_y: float, width: float, barding_mat: Material, leather_mat: Material, gold_mat: Material, full_caparison: bool = true) -> void:
	if full_caparison:
		_add_mesh(horse_root, _box(Vector3(1.06, 0.42, width)), Vector3(-0.04, seat_y - 0.34, 0.0), Vector3.ZERO, barding_mat)
		# Gold hem trim along both sides of blanket
		_add_mesh(horse_root, _box(Vector3(1.10, 0.055, width + 0.03)), Vector3(-0.04, seat_y - 0.53, 0.0), Vector3.ZERO, gold_mat)
	else:
		_add_mesh(horse_root, _box(Vector3(0.68, 0.24, width)), Vector3(-0.04, seat_y - 0.19, 0.0), Vector3.ZERO, barding_mat)
		_add_mesh(horse_root, _box(Vector3(0.71, 0.04, width + 0.025)), Vector3(-0.04, seat_y - 0.30, 0.0), Vector3.ZERO, gold_mat)

	# Contoured leather saddle (pommel + seat + cantle)
	_add_mesh(horse_root, _box(Vector3(0.50, 0.12, width * 0.72)), Vector3(-0.05, seat_y - 0.04, 0.0), Vector3.ZERO, leather_mat)
	_add_mesh(horse_root, _box(Vector3(0.12, 0.18, width * 0.68)), Vector3(0.18, seat_y + 0.03, 0.0), Vector3(0.0, 0.0, -14.0), leather_mat)
	_add_mesh(horse_root, _box(Vector3(0.13, 0.21, width * 0.70)), Vector3(-0.28, seat_y + 0.05, 0.0), Vector3(0.0, 0.0, 16.0), leather_mat)
	# Stirrup straps
	for s in [-1.0, 1.0]:
		_add_mesh(horse_root, _box(Vector3(0.05, 0.30, 0.03)), Vector3(-0.02, seat_y - 0.22, s * (width * 0.52)), Vector3.ZERO, leather_mat)
		_add_mesh(horse_root, _box(Vector3(0.09, 0.06, 0.04)), Vector3(-0.02, seat_y - 0.38, s * (width * 0.52)), Vector3.ZERO, gold_mat)


static func build_mount(horse_root: Node3D, hero_id: String, body: KnightBody, barding_mat: Material, armor_mat: Material, accent_mat: Material) -> Dictionary:
	var has_custom_dye := body.mount_coat_color.a > 0.1
	var dye := body.mount_coat_color
	var leather_mat := make_mat(Color(0.42, 0.24, 0.12), 0.74, 0.06)
	var gold_mat := make_mat(Color(0.92, 0.74, 0.26), 0.28, 0.85)
	var dark_eye := make_mat(Color(0.08, 0.07, 0.07), 0.15, 0.2)

	var neck_pivot := Node3D.new()
	var tail_pivot := Node3D.new()
	var wing_l: Node3D = null
	var wing_r: Node3D = null
	var legs: Array[Node3D] = []
	var rider_seat_y: float = 1.18

	match hero_id:
		"ring":
			# === SILVER FROST STAG (with branching Golden Antlers) ===
			var coat_c := dye if has_custom_dye else Color(0.68, 0.76, 0.85)
			if body.is_boss:
				coat_c = Color(0.28, 0.34, 0.46)
			var coat := make_mat(coat_c, 0.70, 0.04)
			var ruff := make_mat(Color(0.90, 0.95, 0.99), 0.78, 0.0)
			var antler_mat := make_mat(Color(0.86, 0.68, 0.28), 0.30, 0.72, Color(0.75, 0.58, 0.20), 0.22)
			var hoof := make_mat(Color(0.22, 0.20, 0.22), 0.55, 0.12)
			var cyan_eye := make_mat(Color(0.55, 0.94, 1.0), 0.12, 0.1, Color(0.45, 0.92, 1.0), 1.4)

			# Slender deer torso + chest ruff + dappled frost spots
			_add_mesh(horse_root, _cap(0.31, 1.38), Vector3(0.0, 0.86, 0.0), Vector3(0.0, 0.0, 90.0), coat)
			_add_mesh(horse_root, _sph(0.35), Vector3(0.38, 0.88, 0.0), Vector3.ZERO, ruff, Vector3(0.95, 1.05, 0.92))
			_add_mesh(horse_root, _sph(0.32), Vector3(-0.42, 0.88, 0.0), Vector3.ZERO, coat, Vector3(1.0, 0.98, 0.94))
			for sp in [Vector3(-0.28, 1.05, 0.24), Vector3(-0.44, 0.98, 0.26), Vector3(-0.28, 1.05, -0.24), Vector3(-0.44, 0.98, -0.26)]:
				_add_mesh(horse_root, _sph(0.055), sp, Vector3.ZERO, ruff)
			_build_saddle_and_blanket(horse_root, 1.15, 0.68, barding_mat, leather_mat, gold_mat, false)

			# Proud slender stag neck & head
			neck_pivot.position = Vector3(0.46, 0.96, 0.0)
			horse_root.add_child(neck_pivot)
			_add_mesh(neck_pivot, _cap(0.17, 0.72), Vector3(0.14, 0.28, 0.0), Vector3(0.0, 0.0, -24.0), coat)
			_add_mesh(neck_pivot, _sph(0.22), Vector3(0.08, 0.16, 0.0), Vector3.ZERO, ruff, Vector3(1.1, 1.25, 0.95))
			_add_mesh(neck_pivot, _box(Vector3(0.44, 0.21, 0.21)), Vector3(0.38, 0.56, 0.0), Vector3(0.0, 0.0, -14.0), coat)
			_add_mesh(neck_pivot, _sph(0.075), Vector3(0.60, 0.51, 0.0), Vector3.ZERO, hoof, Vector3(0.85, 0.75, 1.0))
			_add_eyes(neck_pivot, Vector3(0.44, 0.61, 0.0), 0.105, 0.036, cyan_eye)
			# Pointed deer ears
			for s in [-1.0, 1.0]:
				_add_mesh(neck_pivot, _cyl(0.015, 0.06, 0.22, 8), Vector3(0.22, 0.70, s * 0.14), Vector3(s * 42.0, 0.0, 26.0), coat)
				# Branching Golden Antlers!
				_add_mesh(neck_pivot, _cyl(0.025, 0.042, 0.58, 8), Vector3(0.24, 0.92, s * 0.16), Vector3(s * -24.0, 0.0, 14.0), antler_mat)
				_add_mesh(neck_pivot, _cyl(0.014, 0.028, 0.34, 8), Vector3(0.34, 0.96, s * 0.24), Vector3(s * -14.0, 0.0, -32.0), antler_mat)
				_add_mesh(neck_pivot, _cyl(0.014, 0.026, 0.38, 8), Vector3(0.16, 1.22, s * 0.30), Vector3(s * -35.0, 0.0, 18.0), antler_mat)
				_add_mesh(neck_pivot, _cyl(0.012, 0.022, 0.28, 8), Vector3(0.30, 1.24, s * 0.28), Vector3(s * -20.0, 0.0, -24.0), antler_mat)

			# Short fluffy white stag tail
			tail_pivot.position = Vector3(-0.70, 0.94, 0.0)
			horse_root.add_child(tail_pivot)
			_add_mesh(tail_pivot, _cap(0.07, 0.24), Vector3(-0.08, -0.05, 0.0), Vector3(0.0, 0.0, 48.0), ruff)

			legs.append(_make_leg(horse_root, Vector3(0.42, 0.68, -0.20), coat, hoof, 0.072, 0.68))
			legs.append(_make_leg(horse_root, Vector3(0.42, 0.68, 0.20), coat, hoof, 0.072, 0.68))
			legs.append(_make_leg(horse_root, Vector3(-0.44, 0.68, -0.20), coat, hoof, 0.075, 0.68))
			legs.append(_make_leg(horse_root, Vector3(-0.44, 0.68, 0.20), coat, hoof, 0.075, 0.68))
			rider_seat_y = 1.18

		"chain":
			# === WINGED GOLDEN GRIFFIN ===
			var lion_c := dye if has_custom_dye else Color(0.86, 0.66, 0.28)
			if body.is_boss:
				lion_c = Color(0.42, 0.28, 0.14)
			var lion_mat := make_mat(lion_c, 0.68, 0.05)
			var feather_mat := make_mat(Color(0.96, 0.94, 0.87), 0.72, 0.02)
			var gold_feather := make_mat(Color(0.92, 0.74, 0.30), 0.45, 0.25)
			var beak_mat := make_mat(Color(0.98, 0.74, 0.16), 0.30, 0.30)
			var talon_mat := make_mat(Color(0.92, 0.68, 0.18), 0.35, 0.25)

			# Lion hindquarters + feathered eagle chest
			_add_mesh(horse_root, _cap(0.35, 1.38), Vector3(-0.06, 0.82, 0.0), Vector3(0.0, 0.0, 90.0), lion_mat)
			_add_mesh(horse_root, _sph(0.40), Vector3(0.34, 0.86, 0.0), Vector3.ZERO, feather_mat, Vector3(1.05, 1.05, 0.95))
			_build_saddle_and_blanket(horse_root, 1.16, 0.74, barding_mat, leather_mat, gold_mat, false)

			# Eagle head, neck plume & hooked golden beak
			neck_pivot.position = Vector3(0.46, 0.94, 0.0)
			horse_root.add_child(neck_pivot)
			_add_mesh(neck_pivot, _cap(0.22, 0.56), Vector3(0.14, 0.24, 0.0), Vector3(0.0, 0.0, -24.0), feather_mat)
			_add_mesh(neck_pivot, _sph(0.23), Vector3(0.30, 0.48, 0.0), Vector3.ZERO, feather_mat, Vector3(1.15, 1.0, 0.95))
			# Hooked golden beak
			_add_mesh(neck_pivot, _cyl(0.02, 0.10, 0.28, 8), Vector3(0.54, 0.46, 0.0), Vector3(0.0, 0.0, -82.0), beak_mat)
			_add_mesh(neck_pivot, _cyl(0.01, 0.055, 0.14, 6), Vector3(0.65, 0.39, 0.0), Vector3(0.0, 0.0, -145.0), beak_mat)
			# Swept ear tufts & fierce golden eyes
			for s in [-1.0, 1.0]:
				_add_mesh(neck_pivot, _cyl(0.015, 0.065, 0.26, 6), Vector3(0.14, 0.62, s * 0.14), Vector3(s * 24.0, 0.0, 48.0), feather_mat)
			_add_eyes(neck_pivot, Vector3(0.42, 0.52, 0.0), 0.13, 0.04, beak_mat)

			# Articulated Left & Right Feathered Wings!
			wing_l = Node3D.new()
			wing_l.position = Vector3(0.16, 1.06, -0.30)
			horse_root.add_child(wing_l)
			wing_r = Node3D.new()
			wing_r.position = Vector3(0.16, 1.06, 0.30)
			horse_root.add_child(wing_r)
			for idx in range(2):
				var wp := wing_l if idx == 0 else wing_r
				var s := -1.0 if idx == 0 else 1.0
				_add_mesh(wp, _box(Vector3(0.62, 0.10, 0.66)), Vector3(-0.18, 0.16, s * 0.32), Vector3(s * -26.0, s * 18.0, 14.0), feather_mat)
				for fi in range(4):
					var f_off := -0.05 - float(fi) * 0.17
					var f_len := 0.72 - float(fi) * 0.08
					_add_mesh(wp, _box(Vector3(0.15, 0.045, f_len)), Vector3(f_off - 0.18, 0.18 - float(fi) * 0.04, s * (0.48 + f_len * 0.35)), Vector3(s * -24.0, s * (22.0 + float(fi) * 6.0), 10.0), gold_feather if fi >= 2 else feather_mat)

			# Tufted lion tail
			tail_pivot.position = Vector3(-0.74, 0.84, 0.0)
			horse_root.add_child(tail_pivot)
			_add_mesh(tail_pivot, _cap(0.055, 0.60), Vector3(-0.22, -0.18, 0.0), Vector3(0.0, 0.0, 52.0), lion_mat)
			_add_mesh(tail_pivot, _sph(0.11), Vector3(-0.46, -0.32, 0.0), Vector3.ZERO, gold_feather, Vector3(1.3, 0.9, 0.9))

			legs.append(_make_leg(horse_root, Vector3(0.42, 0.64, -0.24), feather_mat, talon_mat, 0.088, 0.64, "talon"))
			legs.append(_make_leg(horse_root, Vector3(0.42, 0.64, 0.24), feather_mat, talon_mat, 0.088, 0.64, "talon"))
			legs.append(_make_leg(horse_root, Vector3(-0.46, 0.64, -0.24), lion_mat, lion_mat, 0.092, 0.64, "paw"))
			legs.append(_make_leg(horse_root, Vector3(-0.46, 0.64, 0.24), lion_mat, lion_mat, 0.092, 0.64, "paw"))
			rider_seat_y = 1.18

		"nail":
			# === ARMORED IRON WAR BOAR (Tusks + Riveted Dark Iron Plates) ===
			var boar_c := dye if has_custom_dye else Color(0.24, 0.22, 0.23)
			if body.is_boss:
				boar_c = Color(0.16, 0.14, 0.18)
			var boar_mat := make_mat(boar_c, 0.80, 0.05)
			var dark_iron := make_mat(Color(0.32, 0.34, 0.38), 0.36, 0.82)
			var snout_mat := make_mat(Color(0.84, 0.56, 0.56), 0.60, 0.04)
			var tusk_mat := make_mat(Color(0.96, 0.93, 0.84), 0.28, 0.15)
			var amber_eye := make_mat(Color(1.0, 0.68, 0.18), 0.15, 0.1, Color(1.0, 0.52, 0.10), 1.1)

			# Wide, low, barrel-chested boar torso + bristled dorsal ridge
			_add_mesh(horse_root, _cap(0.44, 1.38), Vector3(0.0, 0.66, 0.0), Vector3(0.0, 0.0, 90.0), boar_mat, Vector3(1.0, 1.0, 1.08))
			_add_mesh(horse_root, _box(Vector3(0.98, 0.22, 0.14)), Vector3(0.14, 1.08, 0.0), Vector3(0.0, 0.0, -8.0), make_mat(Color(0.14, 0.13, 0.15), 0.9, 0.0))
			# Heavy dark-iron back & shoulder armor plates
			_add_mesh(horse_root, _box(Vector3(0.92, 0.34, 0.98)), Vector3(-0.06, 0.78, 0.0), Vector3.ZERO, dark_iron)
			for s in [-1.0, 1.0]:
				_add_mesh(horse_root, _sph(0.28), Vector3(0.40, 0.72, s * 0.36), Vector3.ZERO, dark_iron, Vector3(1.0, 1.05, 0.55))
			_build_saddle_and_blanket(horse_root, 1.05, 0.84, barding_mat, leather_mat, dark_iron, false)

			# Low charging boar head, pink pig snout & upward-curved ivory tusks!
			neck_pivot.position = Vector3(0.56, 0.72, 0.0)
			horse_root.add_child(neck_pivot)
			_add_mesh(neck_pivot, _sph(0.32), Vector3(0.16, 0.04, 0.0), Vector3.ZERO, boar_mat, Vector3(1.18, 0.98, 0.96))
			_add_mesh(neck_pivot, _box(Vector3(0.34, 0.24, 0.42)), Vector3(0.16, 0.14, 0.0), Vector3(0.0, 0.0, -18.0), dark_iron)
			# Snout + pink nose disc
			_add_mesh(neck_pivot, _cyl(0.14, 0.22, 0.32, 10), Vector3(0.46, -0.06, 0.0), Vector3(0.0, 0.0, -76.0), boar_mat)
			_add_mesh(neck_pivot, _cyl(0.13, 0.13, 0.06, 10), Vector3(0.62, -0.09, 0.0), Vector3(0.0, 0.0, -76.0), snout_mat)
			# Pair of curved white tusks!
			for s in [-1.0, 1.0]:
				_add_mesh(neck_pivot, _cyl(0.042, 0.068, 0.28, 8), Vector3(0.44, -0.08, s * 0.22), Vector3(s * -24.0, 0.0, -34.0), tusk_mat)
				_add_mesh(neck_pivot, _cyl(0.010, 0.042, 0.26, 8), Vector3(0.54, 0.10, s * 0.28), Vector3(s * -12.0, 0.0, 10.0), tusk_mat)
				_add_mesh(neck_pivot, _cyl(0.018, 0.075, 0.20, 6), Vector3(0.08, 0.30, s * 0.22), Vector3(s * 24.0, 0.0, 14.0), boar_mat)
			_add_eyes(neck_pivot, Vector3(0.30, 0.14, 0.0), 0.21, 0.045, amber_eye)

			tail_pivot.position = Vector3(-0.74, 0.72, 0.0)
			horse_root.add_child(tail_pivot)
			_add_mesh(tail_pivot, _cap(0.045, 0.36), Vector3(-0.12, -0.14, 0.0), Vector3(0.0, 0.0, 36.0), boar_mat)

			legs.append(_make_leg(horse_root, Vector3(0.44, 0.48, -0.28), boar_mat, dark_iron, 0.095, 0.48, "hoof", dark_iron))
			legs.append(_make_leg(horse_root, Vector3(0.44, 0.48, 0.28), boar_mat, dark_iron, 0.095, 0.48, "hoof", dark_iron))
			legs.append(_make_leg(horse_root, Vector3(-0.46, 0.48, -0.28), boar_mat, dark_iron, 0.098, 0.48, "hoof", dark_iron))
			legs.append(_make_leg(horse_root, Vector3(-0.46, 0.48, 0.28), boar_mat, dark_iron, 0.098, 0.48, "hoof", dark_iron))
			rider_seat_y = 1.07

		"arc":
			# === SHADOW BLACK PANTHER ===
			var p_c := dye if has_custom_dye else Color(0.15, 0.16, 0.22)
			var panther_mat := make_mat(p_c, 0.42, 0.12)
			var gold_eye := make_mat(Color(1.0, 0.84, 0.20), 0.10, 0.1, Color(1.0, 0.80, 0.14), 1.6)
			var harness_mat := barding_mat

			# Sleek athletic feline body
			_add_mesh(horse_root, _cap(0.30, 1.48), Vector3(0.0, 0.72, 0.0), Vector3(0.0, 0.0, 90.0), panther_mat)
			_add_mesh(horse_root, _sph(0.33), Vector3(0.44, 0.76, 0.0), Vector3.ZERO, panther_mat, Vector3(1.05, 1.0, 0.90))
			_add_mesh(horse_root, _sph(0.31), Vector3(-0.46, 0.76, 0.0), Vector3.ZERO, panther_mat, Vector3(1.08, 0.98, 0.88))
			# Crimson/team harness straps + gold chest ring
			_add_mesh(horse_root, _cyl(0.33, 0.33, 0.08, 16), Vector3(0.42, 0.78, 0.0), Vector3(0.0, 0.0, 74.0), harness_mat)
			_add_mesh(horse_root, _sph(0.075), Vector3(0.70, 0.72, 0.0), Vector3.ZERO, gold_mat)
			_build_saddle_and_blanket(horse_root, 1.02, 0.62, barding_mat, harness_mat, gold_mat, false)

			# Feline head, rounded ears, piercing golden eyes
			neck_pivot.position = Vector3(0.56, 0.84, 0.0)
			horse_root.add_child(neck_pivot)
			_add_mesh(neck_pivot, _cap(0.18, 0.46), Vector3(0.12, 0.14, 0.0), Vector3(0.0, 0.0, -34.0), panther_mat)
			_add_mesh(neck_pivot, _sph(0.22), Vector3(0.32, 0.28, 0.0), Vector3.ZERO, panther_mat, Vector3(1.16, 0.95, 0.98))
			_add_mesh(neck_pivot, _box(Vector3(0.20, 0.13, 0.18)), Vector3(0.48, 0.24, 0.0), Vector3.ZERO, panther_mat)
			for s in [-1.0, 1.0]:
				_add_mesh(neck_pivot, _sph(0.065), Vector3(0.22, 0.46, s * 0.14), Vector3.ZERO, panther_mat, Vector3(0.7, 1.1, 0.8))
			_add_eyes(neck_pivot, Vector3(0.46, 0.33, 0.0), 0.11, 0.038, gold_eye)

			# Long sinuous curling panther tail
			tail_pivot.position = Vector3(-0.74, 0.78, 0.0)
			horse_root.add_child(tail_pivot)
			_add_mesh(tail_pivot, _cap(0.052, 0.56), Vector3(-0.22, -0.14, 0.0), Vector3(0.0, 0.0, 56.0), panther_mat)
			_add_mesh(tail_pivot, _cap(0.046, 0.46), Vector3(-0.56, -0.18, 0.0), Vector3(0.0, 0.0, 118.0), panther_mat)
			_add_mesh(tail_pivot, _cap(0.040, 0.28), Vector3(-0.76, -0.02, 0.0), Vector3(0.0, 0.0, 165.0), panther_mat)

			legs.append(_make_leg(horse_root, Vector3(0.46, 0.58, -0.20), panther_mat, panther_mat, 0.078, 0.58, "paw"))
			legs.append(_make_leg(horse_root, Vector3(0.46, 0.58, 0.20), panther_mat, panther_mat, 0.078, 0.58, "paw"))
			legs.append(_make_leg(horse_root, Vector3(-0.48, 0.58, -0.20), panther_mat, panther_mat, 0.082, 0.58, "paw"))
			legs.append(_make_leg(horse_root, Vector3(-0.48, 0.58, 0.20), panther_mat, panther_mat, 0.082, 0.58, "paw"))
			rider_seat_y = 1.04

		"well":
			# === GIANT BIGHORN RAM (Massive Curled Horns) ===
			var ram_c := dye if has_custom_dye else Color(0.52, 0.35, 0.23)
			if body.is_boss:
				ram_c = Color(0.28, 0.18, 0.14)
			var ram_mat := make_mat(ram_c, 0.84, 0.02)
			var fleece_mat := make_mat(ram_c.darkened(0.14), 0.90, 0.0)
			var muzzle_mat := make_mat(Color(0.84, 0.74, 0.62), 0.76, 0.0)
			var horn_mat := make_mat(Color(0.84, 0.74, 0.52), 0.46, 0.18)
			var hoof := make_mat(Color(0.22, 0.16, 0.13), 0.6, 0.1)

			# Sturdy wooly ram body + thick shaggy chest ruff
			_add_mesh(horse_root, _cap(0.37, 1.38), Vector3(0.0, 0.80, 0.0), Vector3(0.0, 0.0, 90.0), ram_mat)
			_add_mesh(horse_root, _sph(0.42), Vector3(0.38, 0.82, 0.0), Vector3.ZERO, fleece_mat, Vector3(1.0, 1.08, 0.98))
			_build_saddle_and_blanket(horse_root, 1.14, 0.74, barding_mat, leather_mat, gold_mat, false)

			# Ram head + MASSIVE curled spiral bighorn horns!
			neck_pivot.position = Vector3(0.48, 0.92, 0.0)
			horse_root.add_child(neck_pivot)
			_add_mesh(neck_pivot, _cap(0.23, 0.52), Vector3(0.14, 0.18, 0.0), Vector3(0.0, 0.0, -24.0), fleece_mat)
			_add_mesh(neck_pivot, _box(Vector3(0.44, 0.25, 0.26)), Vector3(0.36, 0.38, 0.0), Vector3(0.0, 0.0, -18.0), ram_mat)
			_add_mesh(neck_pivot, _sph(0.12), Vector3(0.56, 0.32, 0.0), Vector3.ZERO, muzzle_mat, Vector3(1.0, 0.85, 0.95))
			_add_eyes(neck_pivot, Vector3(0.42, 0.43, 0.0), 0.13, 0.036, dark_eye)
			for s in [-1.0, 1.0]:
				# Ears
				_add_mesh(neck_pivot, _box(Vector3(0.08, 0.05, 0.18)), Vector3(0.24, 0.48, s * 0.18), Vector3(s * 16.0, 0.0, 0.0), ram_mat)
				# Big curled spiral horn (3 bold segments sweeping up, back, down & forward)
				var horn_t := TorusMesh.new()
				horn_t.inner_radius = 0.17
				horn_t.outer_radius = 0.29
				horn_t.rings = 18
				horn_t.ring_segments = 10
				_add_mesh(neck_pivot, horn_t, Vector3(0.24, 0.52, s * 0.24), Vector3(90.0, s * -16.0, 0.0), horn_mat, Vector3(1.15, 0.85, 1.15))
				# Forward-sweeping horn tip
				_add_mesh(neck_pivot, _cyl(0.015, 0.068, 0.26, 8), Vector3(0.42, 0.40, s * 0.34), Vector3(s * 14.0, 0.0, -56.0), horn_mat)

			tail_pivot.position = Vector3(-0.70, 0.86, 0.0)
			horse_root.add_child(tail_pivot)
			_add_mesh(tail_pivot, _cap(0.065, 0.24), Vector3(-0.08, -0.08, 0.0), Vector3(0.0, 0.0, 40.0), fleece_mat)

			legs.append(_make_leg(horse_root, Vector3(0.44, 0.60, -0.23), ram_mat, hoof, 0.085, 0.60))
			legs.append(_make_leg(horse_root, Vector3(0.44, 0.60, 0.23), ram_mat, hoof, 0.085, 0.60))
			legs.append(_make_leg(horse_root, Vector3(-0.46, 0.60, -0.23), ram_mat, hoof, 0.088, 0.60))
			legs.append(_make_leg(horse_root, Vector3(-0.46, 0.60, 0.23), ram_mat, hoof, 0.088, 0.60))
			rider_seat_y = 1.16

		"mirror":
			# === CRYSTAL UNICORN (Glowing Spiral Horn + Diamond Crystal Barding) ===
			var uni_c := dye if has_custom_dye else Color(0.95, 0.98, 1.0)
			if body.is_boss:
				uni_c = Color(0.32, 0.38, 0.52)
			var uni_mat := make_mat(uni_c, 0.38, 0.14)
			var crystal_mat := make_mat(Color(0.76, 0.94, 1.0), 0.12, 0.86, Color(0.50, 0.88, 1.0), 0.55)
			var horn_glow := make_mat(Color(0.68, 0.98, 1.0), 0.10, 0.5, Color(0.48, 0.96, 1.0), 2.2)
			var silver_mane := make_mat(Color(0.84, 0.90, 0.98), 0.45, 0.25)
			var silver_hoof := make_mat(Color(0.66, 0.74, 0.84), 0.25, 0.82)

			_add_mesh(horse_root, _cap(0.35, 1.48), Vector3(0.0, 0.84, 0.0), Vector3(0.0, 0.0, 90.0), uni_mat)
			_add_mesh(horse_root, _sph(0.38), Vector3(0.42, 0.86, 0.0), Vector3.ZERO, uni_mat)
			# Multi-faceted diamond crystal breastplate
			_add_mesh(horse_root, _box(Vector3(0.34, 0.34, 0.64)), Vector3(0.64, 0.82, 0.0), Vector3(0.0, 0.0, 32.0), crystal_mat)
			_build_saddle_and_blanket(horse_root, 1.18, 0.76, barding_mat, crystal_mat, silver_mane, true)

			neck_pivot.position = Vector3(0.52, 0.96, 0.0)
			horse_root.add_child(neck_pivot)
			_add_mesh(neck_pivot, _cap(0.19, 0.68), Vector3(0.16, 0.26, 0.0), Vector3(0.0, 0.0, -28.0), uni_mat)
			# Segmented crystal crinet along neck crest
			for ci in range(4):
				_add_mesh(neck_pivot, _box(Vector3(0.14, 0.13, 0.20)), Vector3(0.03 + float(ci) * 0.07, 0.14 + float(ci) * 0.13, 0.0), Vector3(0.0, 0.0, -28.0), crystal_mat)
			_add_mesh(neck_pivot, _box(Vector3(0.48, 0.24, 0.23)), Vector3(0.40, 0.50, 0.0), Vector3(0.0, 0.0, -18.0), uni_mat)
			_add_mesh(neck_pivot, _box(Vector3(0.34, 0.10, 0.25)), Vector3(0.44, 0.58, 0.0), Vector3(0.0, 0.0, -18.0), crystal_mat)
			for s in [-1.0, 1.0]:
				_add_mesh(neck_pivot, _cyl(0.012, 0.048, 0.18, 6), Vector3(0.24, 0.66, s * 0.10), Vector3(s * 14.0, 0.0, 8.0), uni_mat)
			_add_eyes(neck_pivot, Vector3(0.44, 0.54, 0.0), 0.12, 0.038, horn_glow)
			# Glowing Spiral Unicorn Horn!
			_add_mesh(neck_pivot, _cyl(0.010, 0.068, 0.66, 8), Vector3(0.54, 0.82, 0.0), Vector3(0.0, 0.0, -34.0), horn_glow)
			for ri in range(3):
				_add_mesh(neck_pivot, _cyl(0.062 - float(ri) * 0.014, 0.068 - float(ri) * 0.014, 0.05, 8), Vector3(0.44 + float(ri) * 0.08, 0.68 + float(ri) * 0.12, 0.0), Vector3(0.0, 0.0, -34.0), crystal_mat)

			tail_pivot.position = Vector3(-0.74, 0.92, 0.0)
			horse_root.add_child(tail_pivot)
			_add_mesh(tail_pivot, _cap(0.11, 0.68), Vector3(-0.20, -0.24, 0.0), Vector3(0.0, 0.0, 34.0), silver_mane)

			legs.append(_make_leg(horse_root, Vector3(0.46, 0.64, -0.22), uni_mat, silver_hoof, 0.082, 0.64))
			legs.append(_make_leg(horse_root, Vector3(0.46, 0.64, 0.22), uni_mat, silver_hoof, 0.082, 0.64))
			legs.append(_make_leg(horse_root, Vector3(-0.48, 0.64, -0.22), uni_mat, silver_hoof, 0.085, 0.64))
			legs.append(_make_leg(horse_root, Vector3(-0.48, 0.64, 0.22), uni_mat, silver_hoof, 0.085, 0.64))
			rider_seat_y = 1.20

		"quake":
			# === BRONZE ARMORED WAR RHINO (Glowing Molten-Gold Twin Horns) ===
			var rhino_c := dye if has_custom_dye else Color(0.50, 0.49, 0.47)
			if body.is_boss:
				rhino_c = Color(0.28, 0.24, 0.22)
			var rhino_mat := make_mat(rhino_c, 0.80, 0.06)
			var bronze_mat := make_mat(Color(0.78, 0.54, 0.24), 0.34, 0.78)
			var horn_glow := make_mat(Color(1.0, 0.74, 0.18), 0.18, 0.35, Color(1.0, 0.58, 0.10), 2.0)

			# Massive bulky rhino torso + layered riveted bronze plates
			_add_mesh(horse_root, _cap(0.48, 1.54), Vector3(0.0, 0.72, 0.0), Vector3(0.0, 0.0, 90.0), rhino_mat, Vector3(1.0, 1.02, 1.12))
			_add_mesh(horse_root, _box(Vector3(1.12, 0.46, 1.06)), Vector3(-0.02, 0.84, 0.0), Vector3.ZERO, bronze_mat)
			for s in [-1.0, 1.0]:
				_add_mesh(horse_root, _sph(0.34), Vector3(0.42, 0.78, s * 0.42), Vector3.ZERO, bronze_mat, Vector3(1.05, 1.0, 0.55))
				_add_mesh(horse_root, _sph(0.30), Vector3(-0.48, 0.82, s * 0.38), Vector3.ZERO, bronze_mat, Vector3(1.0, 0.95, 0.55))
			_build_saddle_and_blanket(horse_root, 1.18, 0.92, barding_mat, leather_mat, bronze_mat, false)

			# Heavy armored rhino head + twin glowing golden rhino horns!
			neck_pivot.position = Vector3(0.62, 0.82, 0.0)
			horse_root.add_child(neck_pivot)
			_add_mesh(neck_pivot, _box(Vector3(0.58, 0.40, 0.48)), Vector3(0.24, 0.02, 0.0), Vector3(0.0, 0.0, -14.0), rhino_mat)
			_add_mesh(neck_pivot, _box(Vector3(0.46, 0.30, 0.52)), Vector3(0.18, 0.14, 0.0), Vector3(0.0, 0.0, -14.0), bronze_mat)
			for s in [-1.0, 1.0]:
				_add_mesh(neck_pivot, _cyl(0.02, 0.06, 0.16, 6), Vector3(0.04, 0.32, s * 0.22), Vector3(s * 24.0, 0.0, 12.0), rhino_mat)
			_add_eyes(neck_pivot, Vector3(0.30, 0.12, 0.0), 0.25, 0.042, dark_eye)
			# Giant front glowing horn + rear secondary horn!
			_add_mesh(neck_pivot, _cyl(0.018, 0.125, 0.66, 10), Vector3(0.56, 0.34, 0.0), Vector3(0.0, 0.0, -16.0), horn_glow)
			_add_mesh(neck_pivot, _cyl(0.015, 0.085, 0.30, 8), Vector3(0.34, 0.30, 0.0), Vector3(0.0, 0.0, -6.0), horn_glow)

			tail_pivot.position = Vector3(-0.80, 0.78, 0.0)
			horse_root.add_child(tail_pivot)
			_add_mesh(tail_pivot, _cap(0.048, 0.38), Vector3(-0.12, -0.16, 0.0), Vector3(0.0, 0.0, 32.0), rhino_mat)

			legs.append(_make_leg(horse_root, Vector3(0.48, 0.52, -0.34), rhino_mat, rhino_mat, 0.125, 0.52, "rhino"))
			legs.append(_make_leg(horse_root, Vector3(0.48, 0.52, 0.34), rhino_mat, rhino_mat, 0.125, 0.52, "rhino"))
			legs.append(_make_leg(horse_root, Vector3(-0.50, 0.52, -0.34), rhino_mat, rhino_mat, 0.128, 0.52, "rhino"))
			legs.append(_make_leg(horse_root, Vector3(-0.50, 0.52, 0.34), rhino_mat, rhino_mat, 0.128, 0.52, "rhino"))
			rider_seat_y = 1.20

		"gale":
			# === WINGED TURQUOISE WIND STEED ===
			var wind_c := dye if has_custom_dye else Color(0.40, 0.80, 0.78)
			if body.is_boss:
				wind_c = Color(0.16, 0.42, 0.48)
			var wind_mat := make_mat(wind_c, 0.48, 0.10)
			var mane_mint := make_mat(Color(0.76, 0.98, 0.95), 0.55, 0.08, Color(0.32, 0.92, 0.86), 0.35)
			var silver_trim := make_mat(Color(0.84, 0.90, 0.94), 0.22, 0.86)
			var hoof := make_mat(Color(0.24, 0.36, 0.38), 0.45, 0.2)

			_add_mesh(horse_root, _cap(0.34, 1.48), Vector3(0.0, 0.84, 0.0), Vector3(0.0, 0.0, 90.0), wind_mat)
			_add_mesh(horse_root, _sph(0.37), Vector3(0.42, 0.86, 0.0), Vector3.ZERO, wind_mat)
			# Silver wing-embossed breastplate & rump armor
			_add_mesh(horse_root, _box(Vector3(0.28, 0.28, 0.62)), Vector3(0.62, 0.82, 0.0), Vector3(0.0, 0.0, 28.0), silver_trim)
			_add_mesh(horse_root, _sph(0.30), Vector3(-0.46, 0.90, 0.0), Vector3.ZERO, silver_trim, Vector3(0.95, 0.65, 1.08))
			_build_saddle_and_blanket(horse_root, 1.16, 0.72, barding_mat, make_mat(Color(0.22, 0.56, 0.52), 0.6, 0.1), silver_trim, false)

			# Articulated silver-white shoulder winglets!
			wing_l = Node3D.new()
			wing_l.position = Vector3(0.26, 0.98, -0.34)
			horse_root.add_child(wing_l)
			wing_r = Node3D.new()
			wing_r.position = Vector3(0.26, 0.98, 0.34)
			horse_root.add_child(wing_r)
			for idx in range(2):
				var wp := wing_l if idx == 0 else wing_r
				var s := -1.0 if idx == 0 else 1.0
				_add_mesh(wp, _box(Vector3(0.56, 0.06, 0.36)), Vector3(-0.18, 0.08, s * 0.18), Vector3(s * -24.0, s * 28.0, 12.0), mane_mint)
				_add_mesh(wp, _box(Vector3(0.46, 0.05, 0.24)), Vector3(-0.28, 0.04, s * 0.24), Vector3(s * -18.0, s * 36.0, 6.0), silver_trim)

			neck_pivot.position = Vector3(0.52, 0.96, 0.0)
			horse_root.add_child(neck_pivot)
			_add_mesh(neck_pivot, _cap(0.19, 0.68), Vector3(0.16, 0.26, 0.0), Vector3(0.0, 0.0, -30.0), wind_mat)
			_add_mesh(neck_pivot, _box(Vector3(0.20, 0.58, 0.14)), Vector3(0.0, 0.34, 0.0), Vector3(0.0, 0.0, -32.0), mane_mint)
			_add_mesh(neck_pivot, _box(Vector3(0.48, 0.24, 0.23)), Vector3(0.40, 0.50, 0.0), Vector3(0.0, 0.0, -18.0), wind_mat)
			_add_mesh(neck_pivot, _box(Vector3(0.36, 0.10, 0.25)), Vector3(0.44, 0.58, 0.0), Vector3(0.0, 0.0, -18.0), silver_trim)
			# Ear winglets!
			for s in [-1.0, 1.0]:
				_add_mesh(neck_pivot, _box(Vector3(0.22, 0.05, 0.14)), Vector3(0.18, 0.64, s * 0.16), Vector3(s * -22.0, s * 24.0, 22.0), mane_mint)
			_add_eyes(neck_pivot, Vector3(0.44, 0.54, 0.0), 0.12, 0.036, dark_eye)

			tail_pivot.position = Vector3(-0.74, 0.92, 0.0)
			horse_root.add_child(tail_pivot)
			_add_mesh(tail_pivot, _cap(0.12, 0.74), Vector3(-0.22, -0.22, 0.0), Vector3(0.0, 0.0, 42.0), mane_mint)

			legs.append(_make_leg(horse_root, Vector3(0.46, 0.64, -0.22), wind_mat, hoof, 0.080, 0.64, "hoof", null, mane_mint))
			legs.append(_make_leg(horse_root, Vector3(0.46, 0.64, 0.22), wind_mat, hoof, 0.080, 0.64, "hoof", null, mane_mint))
			legs.append(_make_leg(horse_root, Vector3(-0.48, 0.64, -0.22), wind_mat, hoof, 0.082, 0.64, "hoof", null, mane_mint))
			legs.append(_make_leg(horse_root, Vector3(-0.48, 0.64, 0.22), wind_mat, hoof, 0.082, 0.64, "hoof", null, mane_mint))
			rider_seat_y = 1.18

		"prism":
			# === COSMIC VIOLET LYNX (Crystal Ear-Tufts + Star-Gold Armor) ===
			var lynx_c := dye if has_custom_dye else Color(0.50, 0.32, 0.74)
			if body.is_boss:
				lynx_c = Color(0.28, 0.14, 0.48)
			var lynx_mat := make_mat(lynx_c, 0.55, 0.10, Color(0.45, 0.22, 0.75), 0.18)
			var white_fur := make_mat(Color(0.95, 0.93, 0.98), 0.75, 0.0)
			var star_gold := make_mat(Color(0.86, 0.66, 0.42), 0.26, 0.82)
			var gem_mat := make_mat(Color(0.94, 0.42, 1.0), 0.12, 0.3, Color(0.92, 0.38, 1.0), 2.0)
			var gold_eye := make_mat(Color(1.0, 0.86, 0.20), 0.10, 0.1, Color(1.0, 0.82, 0.16), 1.4)

			# Athletic feline torso + white chest ruff + star-etched gold chestplate
			_add_mesh(horse_root, _cap(0.32, 1.40), Vector3(0.0, 0.74, 0.0), Vector3(0.0, 0.0, 90.0), lynx_mat)
			_add_mesh(horse_root, _sph(0.35), Vector3(0.42, 0.76, 0.0), Vector3.ZERO, white_fur, Vector3(0.95, 1.02, 0.90))
			# Ornate gold breastplate with glowing violet star gem
			_add_mesh(horse_root, _box(Vector3(0.26, 0.28, 0.62)), Vector3(0.58, 0.78, 0.0), Vector3(0.0, 0.0, 26.0), star_gold)
			_add_mesh(horse_root, _sph(0.085), Vector3(0.72, 0.78, 0.0), Vector3.ZERO, gem_mat)
			_build_saddle_and_blanket(horse_root, 1.05, 0.68, barding_mat, star_gold, gem_mat, false)

			# Lynx head, cheek ruffs, golden tiara, tall crystal-tipped lynx ears!
			neck_pivot.position = Vector3(0.52, 0.84, 0.0)
			horse_root.add_child(neck_pivot)
			_add_mesh(neck_pivot, _cap(0.19, 0.44), Vector3(0.12, 0.16, 0.0), Vector3(0.0, 0.0, -28.0), lynx_mat)
			_add_mesh(neck_pivot, _sph(0.23), Vector3(0.28, 0.32, 0.0), Vector3.ZERO, lynx_mat, Vector3(1.08, 0.96, 1.06))
			_add_mesh(neck_pivot, _sph(0.11), Vector3(0.44, 0.27, 0.0), Vector3.ZERO, white_fur, Vector3(0.9, 0.8, 1.05))
			# Golden forehead tiara + gem
			_add_mesh(neck_pivot, _box(Vector3(0.10, 0.06, 0.32)), Vector3(0.38, 0.46, 0.0), Vector3.ZERO, star_gold)
			_add_mesh(neck_pivot, _sph(0.048), Vector3(0.44, 0.47, 0.0), Vector3.ZERO, gem_mat)
			for s in [-1.0, 1.0]:
				# Tall pointed lynx ears + glowing magenta crystal ear-tips!
				_add_mesh(neck_pivot, _cyl(0.018, 0.072, 0.28, 6), Vector3(0.22, 0.60, s * 0.14), Vector3(s * -10.0, 0.0, 6.0), lynx_mat)
				_add_mesh(neck_pivot, _cyl(0.008, 0.036, 0.16, 6), Vector3(0.22, 0.78, s * 0.16), Vector3(s * -10.0, 0.0, 6.0), gem_mat)
			_add_eyes(neck_pivot, Vector3(0.44, 0.35, 0.0), 0.12, 0.042, gold_eye)

			# Fluffy upturned lynx tail
			tail_pivot.position = Vector3(-0.70, 0.80, 0.0)
			horse_root.add_child(tail_pivot)
			_add_mesh(tail_pivot, _cap(0.11, 0.44), Vector3(-0.18, 0.02, 0.0), Vector3(0.0, 0.0, 118.0), lynx_mat)
			_add_mesh(tail_pivot, _sph(0.11), Vector3(-0.36, 0.14, 0.0), Vector3.ZERO, white_fur)

			legs.append(_make_leg(horse_root, Vector3(0.44, 0.60, -0.21), lynx_mat, white_fur, 0.082, 0.60, "paw", star_gold))
			legs.append(_make_leg(horse_root, Vector3(0.44, 0.60, 0.21), lynx_mat, white_fur, 0.082, 0.60, "paw", star_gold))
			legs.append(_make_leg(horse_root, Vector3(-0.46, 0.60, -0.21), lynx_mat, white_fur, 0.085, 0.60, "paw", star_gold))
			legs.append(_make_leg(horse_root, Vector3(-0.46, 0.60, 0.21), lynx_mat, white_fur, 0.085, 0.60, "paw", star_gold))
			rider_seat_y = 1.07

		_:
			# === HOOK (DEFAULT): ARMORED WHITE WARHORSE ===
			var coat_c := dye if has_custom_dye else Color(0.95, 0.93, 0.88)
			if body.is_boss:
				coat_c = Color(0.24, 0.15, 0.20)
			var horse_coat := make_mat(coat_c, 0.66, 0.04)
			var mane_mat := make_mat(Color(0.84, 0.80, 0.72) if not body.is_boss else Color(0.18, 0.12, 0.14), 0.82, 0.0)
			var hoof_mat := make_mat(Color(0.26, 0.20, 0.16), 0.60, 0.12)

			# Sculpted muscular warhorse barrel + chest + hindquarters
			_add_mesh(horse_root, _cap(0.36, 1.50), Vector3(0.0, 0.84, 0.0), Vector3(0.0, 0.0, 90.0), horse_coat)
			_add_mesh(horse_root, _sph(0.39), Vector3(0.42, 0.86, 0.0), Vector3.ZERO, horse_coat)
			_add_mesh(horse_root, _sph(0.37), Vector3(-0.44, 0.86, 0.0), Vector3.ZERO, horse_coat)
			# Steel peytral (chest armor) + team crest band
			_add_mesh(horse_root, _box(Vector3(0.30, 0.34, 0.66)), Vector3(0.64, 0.82, 0.0), Vector3(0.0, 0.0, 26.0), armor_mat)
			_add_mesh(horse_root, _box(Vector3(0.26, 0.12, 0.70)), Vector3(0.58, 0.96, 0.0), Vector3(0.0, 0.0, 20.0), barding_mat)
			_add_mesh(horse_root, _box(Vector3(0.27, 0.04, 0.72)), Vector3(0.59, 0.90, 0.0), Vector3(0.0, 0.0, 20.0), gold_mat)
			_build_saddle_and_blanket(horse_root, 1.18, 0.78, barding_mat, leather_mat, gold_mat, true)

			# Armored warhorse neck (segmented steel crinet) + steel chanfron + bridle
			neck_pivot.position = Vector3(0.54, 0.96, 0.0)
			horse_root.add_child(neck_pivot)
			_add_mesh(neck_pivot, _cap(0.20, 0.68), Vector3(0.18, 0.25, 0.0), Vector3(0.0, 0.0, -30.0), horse_coat)
			for ci in range(4):
				_add_mesh(neck_pivot, _box(Vector3(0.14, 0.13, 0.24)), Vector3(0.04 + float(ci) * 0.07, 0.14 + float(ci) * 0.12, 0.0), Vector3(0.0, 0.0, -30.0), armor_mat)
			_add_mesh(neck_pivot, _box(Vector3(0.50, 0.25, 0.24)), Vector3(0.43, 0.47, 0.0), Vector3(0.0, 0.0, -18.0), horse_coat)
			_add_mesh(neck_pivot, _box(Vector3(0.38, 0.11, 0.26)), Vector3(0.47, 0.56, 0.0), Vector3(0.0, 0.0, -18.0), armor_mat)
			_add_mesh(neck_pivot, _box(Vector3(0.08, 0.22, 0.27)), Vector3(0.54, 0.44, 0.0), Vector3(0.0, 0.0, -18.0), leather_mat)
			for s in [-1.0, 1.0]:
				_add_mesh(neck_pivot, _cyl(0.014, 0.046, 0.16, 6), Vector3(0.26, 0.64, s * 0.10), Vector3(s * 12.0, 0.0, 6.0), horse_coat)
				_add_mesh(neck_pivot, _sph(0.036), Vector3(0.52, 0.46, s * 0.14), Vector3.ZERO, gold_mat)
			_add_eyes(neck_pivot, Vector3(0.46, 0.51, 0.0), 0.125, 0.036, dark_eye)

			tail_pivot.position = Vector3(-0.74, 0.90, 0.0)
			horse_root.add_child(tail_pivot)
			_add_mesh(tail_pivot, _cap(0.10, 0.66), Vector3(-0.18, -0.22, 0.0), Vector3(0.0, 0.0, 38.0), mane_mat)

			legs.append(_make_leg(horse_root, Vector3(0.46, 0.64, -0.23), horse_coat, hoof_mat, 0.085, 0.64))
			legs.append(_make_leg(horse_root, Vector3(0.46, 0.64, 0.23), horse_coat, hoof_mat, 0.085, 0.64))
			legs.append(_make_leg(horse_root, Vector3(-0.48, 0.64, -0.23), horse_coat, hoof_mat, 0.088, 0.64))
			legs.append(_make_leg(horse_root, Vector3(-0.48, 0.64, 0.23), horse_coat, hoof_mat, 0.088, 0.64))
			rider_seat_y = 1.20

	return {
		"neck_pivot": neck_pivot,
		"tail_pivot": tail_pivot,
		"legs": legs,
		"wing_l": wing_l,
		"wing_r": wing_r,
		"rider_seat_y": rider_seat_y,
	}
