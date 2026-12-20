class_name KnightRiderBuilder
extends RefCounted

## Builds bespoke 3D armored riders (heads, hair/beards/helmets, armor/robes, capes, offhand gear)
## and bespoke 3D signature weapons matching all 10 heroes' official standee designs.
##
## Local coordinate convention: +X forward, +Y up, -Z left (offhand/shield), +Z right (weapon).


static func _m(col: Color, rough: float = 0.50, metal: float = 0.10, em_col: Color = Color.BLACK, em_e: float = 0.0, alpha: bool = false) -> StandardMaterial3D:
	return KnightMountBuilder.make_mat(col, rough, metal, em_col, em_e, alpha)


static func _add(parent: Node3D, mesh: Mesh, pos: Vector3, rot_deg: Vector3, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.material_override = mat
	parent.add_child(mi)
	return mi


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


static func _sph(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 14
	m.rings = 8
	return m


static func _cap(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 12
	m.rings = 6
	return m


static func _torus(ir: float, orad: float, rings: int = 18) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = ir
	m.outer_radius = orad
	m.rings = rings
	m.ring_segments = 8
	return m


static func _prism(sz: Vector3) -> PrismMesh:
	var m := PrismMesh.new()
	m.size = sz
	return m


static func _add_face_head(rider: Node3D, head_y: float, skin_mat: Material, eye_col: Color) -> void:
	_add(rider, _sph(0.165), Vector3(0.0, head_y, 0.0), Vector3.ZERO, skin_mat, Vector3(0.96, 1.04, 0.94))
	var eye_mat := _m(eye_col, 0.15, 0.1)
	for s in [-1.0, 1.0]:
		_add(rider, _sph(0.025), Vector3(0.145, head_y + 0.02, s * 0.056), Vector3.ZERO, eye_mat)


static func _make_cape(rider: Node3D, cape_mat: Material, trim_mat: Material, width: float = 0.44, length: float = 0.62, y_top: float = 0.52) -> Node3D:
	var cape_pivot := Node3D.new()
	cape_pivot.position = Vector3(-0.18, y_top, 0.0)
	rider.add_child(cape_pivot)
	_add(cape_pivot, _box(Vector3(0.05, length, width)), Vector3(-0.08, -length * 0.46, 0.0), Vector3(0.0, 0.0, -18.0), cape_mat)
	_add(cape_pivot, _box(Vector3(0.055, 0.06, width + 0.02)), Vector3(-0.18, -length * 0.88, 0.0), Vector3(0.0, 0.0, -18.0), trim_mat)
	return cape_pivot


static func build_rider(rider: Node3D, hero_id: String, barding_mat: Material, armor_mat: Material, accent_mat: Material, is_boss: bool) -> Dictionary:
	var skin := _m(Color(0.95, 0.78, 0.64), 0.72, 0.0)
	var gold := _m(Color(0.93, 0.74, 0.24), 0.26, 0.86)
	var leather := _m(Color(0.42, 0.25, 0.13), 0.76, 0.05)
	var dark_steel := _m(Color(0.30, 0.32, 0.36), 0.34, 0.84)
	var cape_pivot: Node3D = null
	var ornament_spin: Node3D = null

	match hero_id:
		"ring":
			# === RING: Silver-braided Geomancer / Magnetic Compass Mage ===
			var robe_teal := _m(Color(0.16, 0.50, 0.48), 0.72, 0.04)
			var silver_hair := _m(Color(0.88, 0.91, 0.95), 0.52, 0.06)
			var emerald := _m(Color(0.24, 0.88, 0.58), 0.2, 0.4, Color(0.20, 0.86, 0.55), 1.0)
			var compass_glow := _m(Color(0.30, 0.94, 1.0), 0.15, 0.3, Color(0.28, 0.92, 1.0), 1.6)

			# Teal explorer coat + leather cross-strap & satchel
			_add(rider, _cyl(0.20, 0.27, 0.58, 12), Vector3(0.0, 0.27, 0.0), Vector3.ZERO, robe_teal)
			_add(rider, _box(Vector3(0.26, 0.48, 0.12)), Vector3(0.04, 0.24, 0.0), Vector3.ZERO, barding_mat)
			_add(rider, _box(Vector3(0.24, 0.06, 0.44)), Vector3(0.0, 0.18, 0.0), Vector3.ZERO, leather)
			_add(rider, _box(Vector3(0.14, 0.16, 0.16)), Vector3(0.04, 0.12, -0.24), Vector3.ZERO, leather)
			# Mantle & cape
			_add(rider, _cyl(0.22, 0.30, 0.16, 12), Vector3(0.0, 0.50, 0.0), Vector3.ZERO, barding_mat)
			cape_pivot = _make_cape(rider, barding_mat, gold, 0.46, 0.64, 0.52)

			# Head, silver-white hair, twin braids & emerald circlet!
			_add_face_head(rider, 0.72, skin, Color(0.18, 0.52, 0.80))
			_add(rider, _sph(0.185), Vector3(-0.02, 0.75, 0.0), Vector3.ZERO, silver_hair, Vector3(1.0, 0.96, 1.04))
			_add(rider, _torus(0.15, 0.175, 16), Vector3(0.0, 0.78, 0.0), Vector3.ZERO, gold)
			_add(rider, _sph(0.042), Vector3(0.17, 0.79, 0.0), Vector3.ZERO, emerald)
			for s in [-1.0, 1.0]:
				_add(rider, _cap(0.048, 0.36), Vector3(0.08, 0.52, s * 0.15), Vector3(s * 10.0, 0.0, -10.0), silver_hair)

			# Left hand holding glowing Golden Magnetic Compass!
			var hand_p := Node3D.new()
			hand_p.position = Vector3(0.24, 0.38, -0.34)
			rider.add_child(hand_p)
			_add(hand_p, _cyl(0.11, 0.11, 0.04, 14), Vector3.ZERO, Vector3.ZERO, gold)
			_add(hand_p, _cyl(0.085, 0.085, 0.045, 14), Vector3(0.0, 0.01, 0.0), Vector3.ZERO, compass_glow)
			# Subtle floating magnetic halo behind back
			ornament_spin = Node3D.new()
			ornament_spin.position = Vector3(-0.34, 0.62, 0.0)
			rider.add_child(ornament_spin)
			_add(ornament_spin, _torus(0.28, 0.33, 20), Vector3.ZERO, Vector3(0.0, 0.0, 90.0), accent_mat)

		"chain":
			# === CHAIN: Blonde Twin-Braid Saint Cleric with Nun Hood & Emerald Hex Shield ===
			var white_robe := _m(Color(0.95, 0.93, 0.88), 0.72, 0.02)
			var blonde := _m(Color(0.95, 0.80, 0.34), 0.55, 0.06)
			var emerald := _m(Color(0.18, 0.82, 0.46), 0.22, 0.45, Color(0.16, 0.78, 0.42), 0.65)

			# White clerical robe + red/team vertical stole + gold cross + emerald vine belt
			_add(rider, _cyl(0.19, 0.29, 0.60, 12), Vector3(0.0, 0.27, 0.0), Vector3.ZERO, white_robe)
			_add(rider, _box(Vector3(0.32, 0.52, 0.16)), Vector3(0.06, 0.26, 0.0), Vector3.ZERO, barding_mat)
			_add(rider, _box(Vector3(0.34, 0.06, 0.40)), Vector3(0.0, 0.16, 0.0), Vector3.ZERO, emerald)
			_add(rider, _box(Vector3(0.04, 0.11, 0.03)), Vector3(0.20, 0.48, 0.0), Vector3.ZERO, gold)
			_add(rider, _box(Vector3(0.04, 0.03, 0.08)), Vector3(0.20, 0.50, 0.0), Vector3.ZERO, gold)
			cape_pivot = _make_cape(rider, barding_mat, gold, 0.42, 0.58, 0.52)

			# Head, red/white nun wimple hood & blonde twin braids!
			_add_face_head(rider, 0.72, skin, Color(0.18, 0.68, 0.38))
			_add(rider, _sph(0.195), Vector3(-0.04, 0.74, 0.0), Vector3.ZERO, barding_mat, Vector3(1.02, 1.05, 1.08))
			_add(rider, _torus(0.145, 0.175, 16), Vector3(0.06, 0.73, 0.0), Vector3(0.0, 0.0, 90.0), white_robe)
			for s in [-1.0, 1.0]:
				_add(rider, _cap(0.046, 0.34), Vector3(0.10, 0.52, s * 0.13), Vector3(s * 8.0, 0.0, -8.0), blonde)

			# Iconic Emerald Hexagonal Shield on left arm!
			var sh_p := Node3D.new()
			sh_p.position = Vector3(0.16, 0.34, -0.36)
			sh_p.rotation_degrees = Vector3(0.0, -16.0, 0.0)
			rider.add_child(sh_p)
			_add(sh_p, _cyl(0.28, 0.28, 0.08, 6), Vector3.ZERO, Vector3(90.0, 0.0, 0.0), gold)
			_add(sh_p, _cyl(0.22, 0.22, 0.10, 6), Vector3.ZERO, Vector3(90.0, 0.0, 0.0), emerald)
			_add(sh_p, _cyl(0.09, 0.09, 0.13, 6), Vector3.ZERO, Vector3(90.0, 0.0, 0.0), accent_mat)

		"nail":
			# === NAIL: Fiery Red-Bearded Dwarf Heavy Knight + 5-Spike Tower Shield ===
			var dwarf_beard := _m(Color(0.84, 0.34, 0.12), 0.78, 0.02)
			var spike_steel := _m(Color(0.80, 0.82, 0.86), 0.22, 0.88)

			# Broad heavy stocky dark-iron plate torso + massive dome pauldrons
			_add(rider, _cyl(0.28, 0.26, 0.54, 12), Vector3(0.0, 0.26, 0.0), Vector3.ZERO, dark_steel)
			_add(rider, _box(Vector3(0.36, 0.10, 0.48)), Vector3(0.0, 0.16, 0.0), Vector3.ZERO, leather)
			_add(rider, _box(Vector3(0.34, 0.26, 0.36)), Vector3(0.0, 0.30, 0.0), Vector3.ZERO, barding_mat)
			for s in [-1.0, 1.0]:
				_add(rider, _sph(0.20), Vector3(0.0, 0.46, s * 0.33), Vector3.ZERO, dark_steel)
				_add(rider, _cyl(0.015, 0.045, 0.14, 6), Vector3(0.0, 0.64, s * 0.36), Vector3(s * -24.0, 0.0, 0.0), spike_steel)

			# Bare dwarf head, bushy fiery-orange hair & massive braided beard!
			_add_face_head(rider, 0.68, skin, Color(0.22, 0.46, 0.52))
			_add(rider, _sph(0.185), Vector3(-0.04, 0.73, 0.0), Vector3.ZERO, dwarf_beard, Vector3(1.06, 0.92, 1.08))
			_add(rider, _box(Vector3(0.18, 0.28, 0.28)), Vector3(0.13, 0.53, 0.0), Vector3(0.0, 0.0, -10.0), dwarf_beard)
			for s in [-1.0, 1.0]:
				_add(rider, _cap(0.055, 0.24), Vector3(0.15, 0.44, s * 0.09), Vector3.ZERO, dwarf_beard)

			# Massive 5-Spiked Dark-Iron Tower Shield on left arm!
			var sh_p := Node3D.new()
			sh_p.position = Vector3(0.18, 0.34, -0.44)
			sh_p.rotation_degrees = Vector3(0.0, -20.0, 0.0)
			rider.add_child(sh_p)
			_add(sh_p, _box(Vector3(0.46, 0.64, 0.10)), Vector3.ZERO, Vector3.ZERO, dark_steel)
			_add(sh_p, _box(Vector3(0.38, 0.56, 0.11)), Vector3.ZERO, Vector3.ZERO, barding_mat)
			for sp in [Vector3(0.0, 0.0, -0.09), Vector3(0.14, 0.20, -0.09), Vector3(-0.14, 0.20, -0.09), Vector3(0.14, -0.20, -0.09), Vector3(-0.14, -0.20, -0.09)]:
				_add(sh_p, _cyl(0.012, 0.048, 0.16, 6), sp, Vector3(-90.0, 0.0, 0.0), spike_steel)

		"arc":
			# === ARC: Silver-Bob Assassin with Crimson Scarf & Reverse-Grip Curved Dagger ===
			var dark_tunic := _m(Color(0.24, 0.25, 0.30), 0.72, 0.08)
			var silver_bob := _m(Color(0.86, 0.89, 0.94), 0.48, 0.10)
			var blade_mat := _m(Color(0.84, 0.92, 1.0), 0.18, 0.92, Color(0.66, 0.44, 1.0), 0.55)

			# Sleek slim leather assassin armor + crimson/team neck scarf
			_add(rider, _cyl(0.18, 0.20, 0.54, 12), Vector3(0.0, 0.26, 0.0), Vector3.ZERO, dark_tunic)
			_add(rider, _box(Vector3(0.26, 0.06, 0.36)), Vector3(0.0, 0.18, 0.0), Vector3.ZERO, leather)
			_add(rider, _torus(0.14, 0.22, 16), Vector3(0.0, 0.52, 0.0), Vector3.ZERO, barding_mat)
			# Fluttering crimson scarf tail!
			cape_pivot = _make_cape(rider, barding_mat, accent_mat, 0.24, 0.68, 0.52)

			# Short sleek silver bob hair (no heavy helmet!)
			_add_face_head(rider, 0.70, skin, Color(0.26, 0.46, 0.54))
			_add(rider, _sph(0.18), Vector3(-0.02, 0.74, 0.0), Vector3.ZERO, silver_bob, Vector3(1.02, 0.98, 1.08))
			for s in [-1.0, 1.0]:
				_add(rider, _box(Vector3(0.12, 0.20, 0.06)), Vector3(0.04, 0.66, s * 0.15), Vector3.ZERO, silver_bob)

			# Left hand reverse-gripping Curved Silver Assassin Dagger!
			var dag_p := Node3D.new()
			dag_p.position = Vector3(0.18, 0.32, -0.32)
			rider.add_child(dag_p)
			_add(dag_p, _cyl(0.025, 0.025, 0.18, 8), Vector3.ZERO, Vector3(0.0, 0.0, 90.0), leather)
			_add(dag_p, _prism(Vector3(0.10, 0.36, 0.035)), Vector3(-0.18, -0.02, -0.06), Vector3(0.0, 20.0, 96.0), blade_mat)

		"well":
			# === WELL: Frontier Cowboy Bounty Hunter + Wide-Brimmed Hat & Coiled Hemp Lasso ===
			var shirt := _m(Color(0.90, 0.85, 0.72), 0.80, 0.0)
			var vest := _m(Color(0.56, 0.38, 0.22), 0.78, 0.02)
			var hat_mat := _m(Color(0.46, 0.30, 0.18), 0.80, 0.02)
			var beard_mat := _m(Color(0.42, 0.26, 0.16), 0.82, 0.0)
			var rope_mat := _m(Color(0.86, 0.74, 0.44), 0.76, 0.04)

			# Shirt + brown leather vest + belt & pouch + coiled golden hemp rope across chest!
			_add(rider, _cyl(0.21, 0.22, 0.56, 12), Vector3(0.0, 0.27, 0.0), Vector3.ZERO, vest)
			for s in [-1.0, 1.0]:
				_add(rider, _sph(0.12), Vector3(0.0, 0.46, s * 0.25), Vector3.ZERO, shirt)
			_add(rider, _box(Vector3(0.26, 0.06, 0.42)), Vector3(0.0, 0.18, 0.0), Vector3.ZERO, leather)
			_add(rider, _box(Vector3(0.16, 0.14, 0.12)), Vector3(0.06, 0.12, -0.24), Vector3.ZERO, leather)
			# Team neckerchief
			_add(rider, _torus(0.13, 0.19, 14), Vector3(0.02, 0.52, 0.0), Vector3.ZERO, barding_mat)
			# Iconic coiled hemp rope bandolier slung diagonally across chest!
			for ri in range(3):
				_add(rider, _torus(0.24, 0.275, 18), Vector3(0.02, 0.32 + float(ri) * 0.03, 0.0), Vector3(38.0, 0.0, 90.0), rope_mat)

			# Rugged bearded face + Wide-Brimmed Cowboy Hat!
			_add_face_head(rider, 0.71, skin, Color(0.24, 0.18, 0.12))
			_add(rider, _box(Vector3(0.16, 0.14, 0.22)), Vector3(0.11, 0.62, 0.0), Vector3.ZERO, beard_mat)
			# Cowboy hat brim + indented crown + feather
			_add(rider, _cyl(0.34, 0.36, 0.035, 16), Vector3(0.0, 0.83, 0.0), Vector3(0.0, 0.0, -5.0), hat_mat, Vector3(1.12, 1.0, 0.96))
			_add(rider, _cyl(0.14, 0.18, 0.18, 12), Vector3(0.0, 0.93, 0.0), Vector3(0.0, 0.0, -5.0), hat_mat)
			_add(rider, _cyl(0.175, 0.18, 0.04, 12), Vector3(0.0, 0.86, 0.0), Vector3(0.0, 0.0, -5.0), barding_mat)
			_add(rider, _box(Vector3(0.12, 0.04, 0.02)), Vector3(0.04, 0.92, -0.18), Vector3(0.0, 0.0, 32.0), gold)

		"mirror":
			# === MIRROR: Silver-Haired Crystal Paladin + Hexagonal Faceted Mirror Shield ===
			var crystal_armor := _m(Color(0.84, 0.94, 1.0), 0.14, 0.90, Color(0.50, 0.88, 1.0), 0.35)
			var mirror_face := _m(Color(0.76, 0.96, 1.0), 0.06, 0.96, Color(0.62, 0.94, 1.0), 0.85)
			var silver_long := _m(Color(0.90, 0.93, 0.98), 0.45, 0.10)

			# Angular faceted crystal cuirass & diamond pauldrons + crimson/team cloak
			_add(rider, _cyl(0.22, 0.19, 0.56, 6), Vector3(0.0, 0.28, 0.0), Vector3.ZERO, crystal_armor)
			_add(rider, _cyl(0.20, 0.27, 0.24, 6), Vector3(0.0, 0.06, 0.0), Vector3.ZERO, crystal_armor)
			for s in [-1.0, 1.0]:
				_add(rider, _prism(Vector3(0.26, 0.22, 0.24)), Vector3(0.0, 0.49, s * 0.28), Vector3(s * 18.0, 0.0, 0.0), crystal_armor)
			cape_pivot = _make_cape(rider, barding_mat, crystal_armor, 0.46, 0.66, 0.52)

			# Flowing silver-white shoulder-length hair
			_add_face_head(rider, 0.72, skin, Color(0.32, 0.68, 0.88))
			_add(rider, _sph(0.185), Vector3(-0.03, 0.75, 0.0), Vector3.ZERO, silver_long, Vector3(1.04, 0.98, 1.06))
			_add(rider, _box(Vector3(0.14, 0.26, 0.34)), Vector3(-0.08, 0.62, 0.0), Vector3.ZERO, silver_long)

			# Iconic Hexagonal Faceted Mirror Shield!
			var sh_p := Node3D.new()
			sh_p.position = Vector3(0.18, 0.36, -0.38)
			sh_p.rotation_degrees = Vector3(0.0, -20.0, 0.0)
			rider.add_child(sh_p)
			_add(sh_p, _cyl(0.30, 0.30, 0.09, 6), Vector3.ZERO, Vector3(90.0, 0.0, 0.0), crystal_armor)
			_add(sh_p, _cyl(0.24, 0.24, 0.11, 6), Vector3.ZERO, Vector3(90.0, 0.0, 0.0), mirror_face)

		"quake":
			# === QUAKE: Bearded Bronze-Plated Warlord + Spiked Bronze Buckler ===
			var bronze := _m(Color(0.80, 0.55, 0.24), 0.30, 0.82)
			var brown_hair := _m(Color(0.38, 0.23, 0.14), 0.78, 0.02)
			var amber_cape := _m(Color(0.90, 0.56, 0.14), 0.68, 0.06)

			# Colossal bronze & steel heavy plate cuirass + giant bronze dome pauldrons
			_add(rider, _cyl(0.29, 0.25, 0.62, 12), Vector3(0.0, 0.30, 0.0), Vector3.ZERO, bronze)
			_add(rider, _box(Vector3(0.36, 0.24, 0.40)), Vector3(0.02, 0.22, 0.0), Vector3.ZERO, dark_steel)
			_add(rider, _box(Vector3(0.38, 0.08, 0.44)), Vector3(0.0, 0.16, 0.0), Vector3.ZERO, barding_mat)
			for s in [-1.0, 1.0]:
				_add(rider, _sph(0.22), Vector3(0.0, 0.52, s * 0.34), Vector3.ZERO, bronze)
				_add(rider, _sph(0.075), Vector3(0.14, 0.50, s * 0.22), Vector3.ZERO, gold)
			cape_pivot = _make_cape(rider, amber_cape if not is_boss else barding_mat, barding_mat, 0.54, 0.68, 0.54)

			# Short brown hair & thick rugged warrior beard
			_add_face_head(rider, 0.76, skin, Color(0.28, 0.20, 0.14))
			_add(rider, _sph(0.18), Vector3(-0.02, 0.81, 0.0), Vector3.ZERO, brown_hair, Vector3(1.04, 0.88, 1.02))
			_add(rider, _box(Vector3(0.16, 0.16, 0.24)), Vector3(0.12, 0.66, 0.0), Vector3.ZERO, brown_hair)

			# Bronze Spiked Round Buckler on left arm!
			var sh_p := Node3D.new()
			sh_p.position = Vector3(0.20, 0.38, -0.44)
			sh_p.rotation_degrees = Vector3(0.0, -20.0, 0.0)
			rider.add_child(sh_p)
			_add(sh_p, _cyl(0.30, 0.30, 0.08, 16), Vector3.ZERO, Vector3(90.0, 0.0, 0.0), bronze)
			_add(sh_p, _cyl(0.22, 0.22, 0.095, 16), Vector3.ZERO, Vector3(90.0, 0.0, 0.0), barding_mat)
			_add(sh_p, _cyl(0.015, 0.07, 0.18, 8), Vector3(0.0, 0.0, -0.10), Vector3(-90.0, 0.0, 0.0), gold)

		"gale":
			# === GALE: Windswept Silver-Blonde Wind Knight + Spinning Wind Chakram ===
			var silver_teal := _m(Color(0.76, 0.88, 0.88), 0.24, 0.84)
			var jade_cape := _m(Color(0.24, 0.66, 0.52), 0.65, 0.06)
			var hair_blonde := _m(Color(0.94, 0.93, 0.84), 0.48, 0.08)
			var chakram_mat := _m(Color(0.62, 0.98, 0.94), 0.16, 0.90, Color(0.28, 0.96, 0.86), 1.0)

			# Sleek silver-teal light plate armor + winged pauldrons + emerald/team cloak
			_add(rider, _cyl(0.20, 0.18, 0.56, 12), Vector3(0.0, 0.28, 0.0), Vector3.ZERO, silver_teal)
			_add(rider, _box(Vector3(0.26, 0.42, 0.16)), Vector3(0.04, 0.22, 0.0), Vector3.ZERO, barding_mat)
			for s in [-1.0, 1.0]:
				_add(rider, _sph(0.15), Vector3(0.0, 0.49, s * 0.25), Vector3.ZERO, silver_teal, Vector3(1.15, 0.85, 1.0))
			cape_pivot = _make_cape(rider, jade_cape, barding_mat, 0.46, 0.68, 0.52)

			# Windswept silver-blonde flowing hair!
			_add_face_head(rider, 0.72, skin, Color(0.18, 0.60, 0.58))
			_add(rider, _sph(0.185), Vector3(-0.02, 0.75, 0.0), Vector3.ZERO, hair_blonde, Vector3(1.06, 0.96, 1.04))
			_add(rider, _cap(0.10, 0.34), Vector3(-0.14, 0.66, -0.06), Vector3(0.0, 0.0, 56.0), hair_blonde)

			# Spinning Saw-Toothed Wind Chakram held on left hand!
			ornament_spin = Node3D.new()
			ornament_spin.position = Vector3(0.22, 0.32, -0.36)
			rider.add_child(ornament_spin)
			_add(ornament_spin, _torus(0.14, 0.21, 16), Vector3.ZERO, Vector3(90.0, 0.0, 0.0), chakram_mat)
			for ti in range(6):
				var ang := TAU * float(ti) / 6.0
				_add(ornament_spin, _prism(Vector3(0.08, 0.12, 0.03)), Vector3(cos(ang) * 0.22, sin(ang) * 0.22, 0.0), Vector3(0.0, 0.0, rad_to_deg(ang) - 90.0), chakram_mat)

		"prism":
			# === PRISM: Star-Crowned Cosmic Prince + Spinning Golden Armillary Sphere ===
			var cosmic_plate := _m(Color(0.56, 0.42, 0.66), 0.26, 0.80)
			var rose_gold := _m(Color(0.86, 0.66, 0.44), 0.24, 0.86)
			var dark_hair := _m(Color(0.18, 0.14, 0.26), 0.58, 0.08)
			var gem := _m(Color(0.96, 0.44, 1.0), 0.12, 0.35, Color(0.92, 0.38, 1.0), 2.2)

			# Regal amethyst-and-gold heavy armor with chest star gem + violet/team cape
			_add(rider, _cyl(0.24, 0.21, 0.58, 12), Vector3(0.0, 0.28, 0.0), Vector3.ZERO, cosmic_plate)
			_add(rider, _box(Vector3(0.28, 0.44, 0.20)), Vector3(0.04, 0.24, 0.0), Vector3.ZERO, barding_mat)
			_add(rider, _sph(0.075), Vector3(0.24, 0.38, 0.0), Vector3.ZERO, gem)
			for s in [-1.0, 1.0]:
				_add(rider, _sph(0.18), Vector3(0.0, 0.50, s * 0.29), Vector3.ZERO, rose_gold)
				_add(rider, _sph(0.055), Vector3(0.0, 0.52, s * 0.44), Vector3.ZERO, gem)
			cape_pivot = _make_cape(rider, barding_mat, rose_gold, 0.50, 0.68, 0.52)

			# Spiky dark cosmic hair + Golden Star-Gem Circlet!
			_add_face_head(rider, 0.72, skin, Color(0.32, 0.22, 0.48))
			_add(rider, _sph(0.185), Vector3(-0.02, 0.76, 0.0), Vector3.ZERO, dark_hair, Vector3(1.06, 0.96, 1.02))
			_add(rider, _torus(0.155, 0.185, 16), Vector3(0.0, 0.78, 0.0), Vector3.ZERO, gold)
			_add(rider, _sph(0.048), Vector3(0.18, 0.79, 0.0), Vector3.ZERO, gem)

			# Floating Spinning Golden Armillary Sphere beside left hip/hand!
			ornament_spin = Node3D.new()
			ornament_spin.position = Vector3(0.16, 0.34, -0.40)
			rider.add_child(ornament_spin)
			_add(ornament_spin, _torus(0.15, 0.175, 16), Vector3.ZERO, Vector3.ZERO, gold)
			_add(ornament_spin, _torus(0.15, 0.175, 16), Vector3.ZERO, Vector3(60.0, 45.0, 0.0), gold)
			_add(ornament_spin, _torus(0.15, 0.175, 16), Vector3.ZERO, Vector3(-60.0, -45.0, 0.0), gold)
			_add(ornament_spin, _sph(0.075), Vector3.ZERO, Vector3.ZERO, gem)

		_:
			# === HOOK (DEFAULT): Classic Steel Plate Knight + Open Bascinet Helm + Crimson Plume ===
			var plume_mat := _m(Color(0.84, 0.16, 0.16), 0.62, 0.05) if not is_boss else accent_mat

			_add(rider, _cyl(0.24, 0.21, 0.58, 12), Vector3(0.0, 0.28, 0.0), Vector3.ZERO, armor_mat)
			_add(rider, _box(Vector3(0.28, 0.46, 0.34)), Vector3(0.02, 0.24, 0.0), Vector3.ZERO, barding_mat)
			_add(rider, _box(Vector3(0.32, 0.07, 0.44)), Vector3(0.0, 0.18, 0.0), Vector3.ZERO, leather)
			_add(rider, _box(Vector3(0.06, 0.09, 0.09)), Vector3(0.17, 0.18, 0.0), Vector3.ZERO, gold)
			for s in [-1.0, 1.0]:
				_add(rider, _sph(0.16), Vector3(0.0, 0.49, s * 0.28), Vector3.ZERO, armor_mat)
				_add(rider, _box(Vector3(0.22, 0.06, 0.16)), Vector3(0.0, 0.40, s * 0.29), Vector3(s * 14.0, 0.0, 0.0), armor_mat)
			# Mantle clasp + fluttering knight cape
			_add(rider, _sph(0.052), Vector3(0.19, 0.50, -0.10), Vector3.ZERO, gold)
			cape_pivot = _make_cape(rider, barding_mat, gold, 0.48, 0.66, 0.52)

			# Open-face steel bascinet helmet with cheek guards + flowing crimson plume crest!
			_add_face_head(rider, 0.72, skin, Color(0.22, 0.16, 0.12))
			_add(rider, _sph(0.195), Vector3(-0.02, 0.76, 0.0), Vector3.ZERO, armor_mat, Vector3(1.06, 1.02, 1.04))
			_add(rider, _box(Vector3(0.16, 0.07, 0.24)), Vector3(0.11, 0.81, 0.0), Vector3(0.0, 0.0, -14.0), armor_mat)
			for s in [-1.0, 1.0]:
				_add(rider, _box(Vector3(0.16, 0.18, 0.06)), Vector3(0.07, 0.69, s * 0.16), Vector3.ZERO, armor_mat)
			_add(rider, _cap(0.09, 0.42), Vector3(-0.11, 0.98, 0.0), Vector3(0.0, 0.0, 56.0), plume_mat)

			# Heraldic kite shield on left arm
			var sh_p := Node3D.new()
			sh_p.position = Vector3(0.17, 0.36, -0.37)
			sh_p.rotation_degrees = Vector3(0.0, -18.0, 0.0)
			rider.add_child(sh_p)
			_add(sh_p, _box(Vector3(0.36, 0.50, 0.08)), Vector3.ZERO, Vector3.ZERO, barding_mat)
			_add(sh_p, _box(Vector3(0.20, 0.30, 0.10)), Vector3.ZERO, Vector3.ZERO, gold)

	return {
		"cape_pivot": cape_pivot,
		"ornament_spin": ornament_spin,
	}


static func build_weapon(lance_pivot: Node3D, hero_id: String, hero_accent: Color, tip_dist: float) -> StandardMaterial3D:
	var wood_mat := _m(Color(0.46, 0.28, 0.14), 0.76, 0.06)
	var steel_mat := _m(Color(0.80, 0.84, 0.90), 0.24, 0.88)
	var gold_mat := _m(Color(0.95, 0.76, 0.24), 0.22, 0.88)
	var tip_mat := _m(hero_accent.lightened(0.22), 0.16, 0.90, hero_accent, 1.4)

	var shaft_len := maxf(1.2, tip_dist - 0.36)
	var shaft_pos := Vector3(tip_dist * 0.50, 0.0, 0.16)
	var shaft_rot := Vector3(0.0, 6.5, -90.0)

	match hero_id:
		"ring":
			# === U-SHAPED GOLDEN MAGNETIC TUNING-FORK STAFF ===
			_add(lance_pivot, _cyl(0.042, 0.052, shaft_len, 10), shaft_pos, shaft_rot, wood_mat)
			_add(lance_pivot, _cyl(0.085, 0.06, 0.16, 10), Vector3(tip_dist - 0.54, 0.0, 0.06), Vector3(0.0, 0.0, -90.0), gold_mat)
			# U-shaped twin golden prongs + glowing cyan energy arc orb between them!
			_add(lance_pivot, _box(Vector3(0.10, 0.08, 0.50)), Vector3(tip_dist - 0.44, 0.0, 0.04), Vector3.ZERO, gold_mat)
			for s in [-1.0, 1.0]:
				_add(lance_pivot, _cyl(0.032, 0.046, 0.54, 8), Vector3(tip_dist - 0.16, 0.0, 0.04 + s * 0.22), Vector3(0.0, 0.0, -90.0), gold_mat)
			_add(lance_pivot, _sph(0.12), Vector3(tip_dist - 0.08, 0.0, 0.04), Vector3.ZERO, tip_mat)

		"chain":
			# === EMERALD VINE HOLY SPEAR ===
			var jade_shaft := _m(Color(0.18, 0.52, 0.34), 0.45, 0.35)
			_add(lance_pivot, _cyl(0.04, 0.05, shaft_len, 10), shaft_pos, shaft_rot, jade_shaft)
			# Coiled emerald thorny vines around shaft + horned guard + glowing emerald crystal blade
			for vi in range(4):
				_add(lance_pivot, _torus(0.055, 0.085, 10), Vector3(0.75 + float(vi) * 0.28, 0.0, 0.14 - float(vi) * 0.025), Vector3(0.0, 28.0, 72.0), tip_mat)
			_add(lance_pivot, _box(Vector3(0.12, 0.08, 0.36)), Vector3(tip_dist - 0.44, 0.0, 0.04), Vector3.ZERO, jade_shaft)
			_add(lance_pivot, _prism(Vector3(0.24, 0.56, 0.12)), Vector3(tip_dist - 0.14, 0.0, 0.02), Vector3(0.0, 0.0, -90.0), tip_mat)

		"nail":
			# === SPIRAL STEEL DRILL LANCE ===
			var drill_steel := _m(Color(0.58, 0.62, 0.68), 0.28, 0.88)
			_add(lance_pivot, _cyl(0.05, 0.055, shaft_len * 0.55, 10), Vector3(tip_dist * 0.26, 0.0, 0.22), shaft_rot, wood_mat)
			_add(lance_pivot, _cyl(0.16, 0.19, 0.14, 12), Vector3(tip_dist * 0.48, 0.0, 0.16), Vector3(0.0, 0.0, -90.0), drill_steel)
			# Long conical steel drill with helical raised rings!
			_add(lance_pivot, _cyl(0.012, 0.18, 1.18, 12), Vector3(tip_dist - 0.48, 0.0, 0.08), Vector3(0.0, 6.0, -90.0), drill_steel)
			for di in range(5):
				var t := float(di) / 5.0
				var r := lerpf(0.175, 0.045, t)
				_add(lance_pivot, _torus(r * 0.78, r * 1.08, 12), Vector3(tip_dist - 0.96 + t * 0.88, 0.0, 0.12 - t * 0.09), Vector3(0.0, 14.0, 76.0), tip_mat)

		"arc":
			# === LIGHTNING CRESCENT HALBERD ===
			_add(lance_pivot, _cyl(0.038, 0.046, shaft_len, 10), shaft_pos, shaft_rot, wood_mat)
			# Sweeping crescent axe blade (left) + curved back hook (right) + top spear tip
			_add(lance_pivot, _prism(Vector3(0.16, 0.44, 0.06)), Vector3(tip_dist - 0.12, 0.0, 0.02), Vector3(0.0, 0.0, -90.0), tip_mat)
			_add(lance_pivot, _box(Vector3(0.52, 0.055, 0.34)), Vector3(tip_dist - 0.38, 0.0, -0.18), Vector3(0.0, 18.0, 0.0), tip_mat)
			_add(lance_pivot, _prism(Vector3(0.20, 0.32, 0.055)), Vector3(tip_dist - 0.42, 0.0, 0.18), Vector3(0.0, 0.0, -14.0), steel_mat)

		"well":
			# === BARBED WHALING HARPOON ===
			var rope_mat := _m(Color(0.86, 0.74, 0.44), 0.78, 0.02)
			_add(lance_pivot, _cyl(0.042, 0.052, shaft_len, 10), shaft_pos, shaft_rot, wood_mat)
			# Rope lashing + asymmetrical barbed harpoon point!
			_add(lance_pivot, _cyl(0.068, 0.068, 0.22, 10), Vector3(tip_dist - 0.50, 0.0, 0.06), Vector3(0.0, 0.0, -90.0), rope_mat)
			_add(lance_pivot, _prism(Vector3(0.22, 0.50, 0.06)), Vector3(tip_dist - 0.16, 0.0, 0.02), Vector3(0.0, 0.0, -90.0), tip_mat)
			# Sharp protruding side barb!
			_add(lance_pivot, _prism(Vector3(0.14, 0.30, 0.055)), Vector3(tip_dist - 0.34, 0.0, -0.14), Vector3(0.0, 32.0, -90.0), steel_mat)

		"mirror":
			# === FACETED CRYSTAL LANCE ===
			var silver_shaft := _m(Color(0.76, 0.84, 0.92), 0.20, 0.90)
			_add(lance_pivot, _cyl(0.036, 0.046, shaft_len * 0.62, 8), Vector3(tip_dist * 0.28, 0.0, 0.20), shaft_rot, silver_shaft)
			# Diamond faceted crystal guard + long elongated crystal blade!
			_add(lance_pivot, _prism(Vector3(0.28, 0.28, 0.28)), Vector3(tip_dist * 0.54, 0.0, 0.14), Vector3(0.0, 0.0, 90.0), tip_mat)
			_add(lance_pivot, _cyl(0.006, 0.14, 1.15, 6), Vector3(tip_dist - 0.42, 0.0, 0.06), Vector3(0.0, 5.0, -90.0), tip_mat)

		"quake":
			# === SPIKED HEAVY GREAT WARHAMMER ===
			var stone_steel := _m(Color(0.46, 0.48, 0.52), 0.42, 0.78)
			_add(lance_pivot, _cyl(0.055, 0.065, shaft_len, 10), shaft_pos, shaft_rot, wood_mat)
			_add(lance_pivot, _cyl(0.09, 0.09, 0.22, 8), Vector3(tip_dist - 0.52, 0.0, 0.08), Vector3(0.0, 0.0, -90.0), gold_mat)
			# Massive hammer head + gold spikes on front, sides, and tip!
			_add(lance_pivot, _box(Vector3(0.38, 0.38, 0.78)), Vector3(tip_dist - 0.26, 0.0, 0.02), Vector3.ZERO, stone_steel)
			_add(lance_pivot, _cyl(0.015, 0.08, 0.28, 6), Vector3(tip_dist + 0.02, 0.0, 0.02), Vector3(0.0, 0.0, -90.0), tip_mat)
			for s in [-1.0, 1.0]:
				_add(lance_pivot, _cyl(0.015, 0.075, 0.20, 6), Vector3(tip_dist - 0.26, 0.0, 0.02 + s * 0.46), Vector3(s * 90.0, 0.0, 0.0), tip_mat)
				_add(lance_pivot, _cyl(0.012, 0.055, 0.14, 6), Vector3(tip_dist - 0.26, s * 0.24, 0.02), Vector3(0.0, 0.0, 0.0 if s > 0.0 else 180.0), gold_mat)

		"gale":
			# === CRESCENT WIND GLAIVE ===
			var sea_shaft := _m(Color(0.42, 0.62, 0.64), 0.28, 0.82)
			_add(lance_pivot, _cyl(0.036, 0.044, shaft_len, 10), shaft_pos, shaft_rot, sea_shaft)
			# Sweeping crescent wind scythe blade!
			_add(lance_pivot, _box(Vector3(0.72, 0.045, 0.26)), Vector3(tip_dist - 0.28, 0.0, -0.06), Vector3(0.0, -14.0, 0.0), tip_mat)
			_add(lance_pivot, _prism(Vector3(0.24, 0.56, 0.05)), Vector3(tip_dist - 0.06, 0.0, -0.14), Vector3(0.0, -28.0, -90.0), tip_mat)
			_add(lance_pivot, _prism(Vector3(0.14, 0.22, 0.05)), Vector3(tip_dist - 0.48, 0.0, 0.10), Vector3(0.0, 35.0, -90.0), steel_mat)

		"prism":
			# === GOLDEN STAR-CRYSTAL LANCE ===
			var violet_shaft := _m(Color(0.38, 0.24, 0.48), 0.35, 0.65)
			var star_gem := _m(Color(0.96, 0.42, 1.0), 0.12, 0.4, Color(0.94, 0.38, 1.0), 2.2)
			_add(lance_pivot, _cyl(0.042, 0.052, shaft_len * 0.72, 10), Vector3(tip_dist * 0.34, 0.0, 0.18), shaft_rot, violet_shaft)
			# Ornate golden winged crossguard with central amethyst gem
			_add(lance_pivot, _box(Vector3(0.14, 0.10, 0.46)), Vector3(tip_dist - 0.60, 0.0, 0.06), Vector3.ZERO, gold_mat)
			_add(lance_pivot, _sph(0.075), Vector3(tip_dist - 0.60, 0.0, 0.06), Vector3.ZERO, star_gem)
			# Broad luminous golden star-crystal blade!
			_add(lance_pivot, _prism(Vector3(0.30, 0.76, 0.11)), Vector3(tip_dist - 0.20, 0.0, 0.02), Vector3(0.0, 0.0, -90.0), tip_mat)

		_:
			# === HOOK (DEFAULT): GOLDEN BARBED JOUSTING LANCE ===
			_add(lance_pivot, _cyl(0.04, 0.05, 0.65, 10), Vector3(0.24, 0.0, 0.28), shaft_rot, wood_mat)
			# Conical gold vamplate guard
			_add(lance_pivot, _cyl(0.08, 0.20, 0.30, 12), Vector3(0.56, 0.0, 0.26), Vector3(0.0, 0.0, -90.0), gold_mat)
			# Tapered golden tournament lance shaft
			_add(lance_pivot, _cyl(0.042, 0.11, maxf(1.0, tip_dist - 0.76), 12), Vector3(tip_dist * 0.58, 0.0, 0.14), shaft_rot, gold_mat)
			# Iconic dual cross-barbs (hooks!) near spearhead + diamond tip
			_add(lance_pivot, _box(Vector3(0.10, 0.07, 0.42)), Vector3(tip_dist - 0.34, 0.0, 0.04), Vector3(0.0, 0.0, 0.0), gold_mat)
			_add(lance_pivot, _cyl(0.008, 0.095, 0.40, 8), Vector3(tip_dist - 0.14, 0.0, 0.02), Vector3(0.0, 0.0, -90.0), tip_mat)

	return tip_mat
