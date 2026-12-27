class_name KnightMountBuilder
extends RefCounted

## Lean emergency procedural mount builder + shared toon StandardMaterial3D helper.
## Primary hero mounts are sculpted in Blender 4.0 (assets/models/heroes/hero_<id>.glb);
## this compact fallback guarantees Knight3D still renders an articulated mount if a GLB is absent.
## Local coordinate convention: +X forward, +Y up, -Z left (shield), +Z right (weapon).


static func get_ink_outline_mat() -> ShaderMaterial:
	return BattleMaterials.get_ink_outline_mat()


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


static func _add_part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _coat_color(hero_id: String, body: KnightBody) -> Color:
	if body.mount_coat_color.a > 0.1:
		return body.mount_coat_color
	var base := Color(0.92, 0.90, 0.86)
	match hero_id:
		"ring": base = Color(0.84, 0.88, 0.92)
		"chain": base = Color(0.92, 0.78, 0.40)
		"nail": base = Color(0.32, 0.30, 0.34)
		"arc": base = Color(0.16, 0.15, 0.22)
		"well": base = Color(0.60, 0.46, 0.32)
		"mirror": base = Color(0.90, 0.96, 1.0)
		"quake": base = Color(0.52, 0.46, 0.40)
		"gale": base = Color(0.46, 0.86, 0.82)
		"prism": base = Color(0.62, 0.44, 0.88)
	return base.darkened(0.42) if body.is_boss else base


static func build_mount(parent: Node3D, hero_id: String, body: KnightBody, barding_mat: StandardMaterial3D, armor_mat: StandardMaterial3D, accent_mat: StandardMaterial3D) -> Dictionary:
	var coat_mat := make_mat(_coat_color(hero_id, body), 0.56, 0.08)
	var hoof_mat := make_mat(Color(0.20, 0.16, 0.14), 0.65, 0.15)
	var eye_mat := make_mat(Color(1.0, 0.92, 0.45), 0.15, 0.1, Color(1.0, 0.82, 0.25), 1.4, false, false)

	var torso := CapsuleMesh.new()
	torso.radius = 0.40
	torso.height = 1.48
	_add_part(parent, torso, Vector3(0.0, 0.86, 0.0), coat_mat, Vector3(0.0, 0.0, 90.0), Vector3(1.0, 1.0, 0.92))

	var barding := BoxMesh.new()
	barding.size = Vector3(1.16, 0.48, 0.84)
	_add_part(parent, barding, Vector3(0.0, 0.86, 0.0), barding_mat)

	var breast := SphereMesh.new()
	breast.radius = 0.36
	_add_part(parent, breast, Vector3(0.56, 0.88, 0.0), armor_mat, Vector3.ZERO, Vector3(0.8, 0.95, 1.05))

	var neck_pivot := Node3D.new()
	neck_pivot.position = Vector3(0.56, 1.06, 0.0)
	parent.add_child(neck_pivot)

	var neck := CylinderMesh.new()
	neck.top_radius = 0.15
	neck.bottom_radius = 0.24
	neck.height = 0.62
	_add_part(neck_pivot, neck, Vector3(0.14, 0.24, 0.0), coat_mat, Vector3(0.0, 0.0, -26.0))

	var head := BoxMesh.new()
	head.size = Vector3(0.46, 0.24, 0.24)
	_add_part(neck_pivot, head, Vector3(0.36, 0.50, 0.0), coat_mat, Vector3(0.0, 0.0, -16.0))
	var eye_m := SphereMesh.new()
	eye_m.radius = 0.042
	for s in [-1.0, 1.0]:
		_add_part(neck_pivot, eye_m, Vector3(0.42, 0.55, s * 0.12), eye_mat)

	var tail_pivot := Node3D.new()
	tail_pivot.position = Vector3(-0.76, 0.96, 0.0)
	parent.add_child(tail_pivot)
	var tail_m := CapsuleMesh.new()
	tail_m.radius = 0.08
	tail_m.height = 0.64
	_add_part(tail_pivot, tail_m, Vector3(-0.18, -0.22, 0.0), accent_mat, Vector3(0.0, 0.0, 32.0))

	var legs: Array[Node3D] = []
	var leg_m := CylinderMesh.new()
	leg_m.top_radius = 0.10
	leg_m.bottom_radius = 0.07
	leg_m.height = 0.66
	var hoof_m := CylinderMesh.new()
	hoof_m.top_radius = 0.085
	hoof_m.bottom_radius = 0.095
	hoof_m.height = 0.12
	for lp in [Vector3(0.42, 0.66, -0.25), Vector3(0.42, 0.66, 0.25), Vector3(-0.46, 0.66, -0.25), Vector3(-0.46, 0.66, 0.25)]:
		var piv := Node3D.new()
		piv.position = lp
		parent.add_child(piv)
		_add_part(piv, leg_m, Vector3(0.0, -0.32, 0.0), coat_mat)
		_add_part(piv, hoof_m, Vector3(0.0, -0.60, 0.0), hoof_mat)
		legs.append(piv)

	var wing_l: Node3D = null
	var wing_r: Node3D = null
	if hero_id == "chain" or hero_id == "gale":
		var wm := BoxMesh.new()
		wm.size = Vector3(0.62, 0.06, 0.85)
		wing_l = Node3D.new()
		wing_l.position = Vector3(0.08, 1.06, -0.34)
		parent.add_child(wing_l)
		_add_part(wing_l, wm, Vector3(-0.12, 0.08, -0.42), accent_mat, Vector3(12.0, 0.0, -8.0))
		wing_r = Node3D.new()
		wing_r.position = Vector3(0.08, 1.06, 0.34)
		parent.add_child(wing_r)
		_add_part(wing_r, wm, Vector3(-0.12, 0.08, 0.42), accent_mat, Vector3(-12.0, 0.0, -8.0))

	return {
		"neck_pivot": neck_pivot,
		"tail_pivot": tail_pivot,
		"legs": legs,
		"wing_l": wing_l,
		"wing_r": wing_r,
		"rider_seat_y": 1.18,
	}
