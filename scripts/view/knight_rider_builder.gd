class_name KnightRiderBuilder
extends RefCounted

## Lean emergency procedural rider & weapon fallback builder.
## Primary hero riders & 10 bespoke weapons are sculpted in Blender 4.0 (assets/models/heroes/hero_<id>.glb);
## this compact fallback keeps Knight3D fully articulated if a GLB is ever unavailable.


static func _mat(col: Color, rough: float = 0.48, metal: float = 0.25, em_col: Color = Color.BLACK, em_e: float = 0.0, alpha: bool = false) -> StandardMaterial3D:
	return KnightMountBuilder.make_mat(col, rough, metal, em_col, em_e, alpha)


static func _add_part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func build_rider(parent: Node3D, hero_id: String, barding_mat: StandardMaterial3D, armor_mat: StandardMaterial3D, accent_mat: StandardMaterial3D, is_boss: bool = false) -> Dictionary:
	var skin_mat := _mat(Color(0.95, 0.78, 0.64), 0.72, 0.0)
	var dark_mat := _mat(Color(0.20, 0.16, 0.14), 0.55, 0.20)

	var torso := CylinderMesh.new()
	torso.top_radius = 0.24
	torso.bottom_radius = 0.20
	torso.height = 0.54
	_add_part(parent, torso, Vector3(0.0, 0.30, 0.0), armor_mat)

	var paul := SphereMesh.new()
	paul.radius = 0.13
	for s in [-1.0, 1.0]:
		_add_part(parent, paul, Vector3(0.0, 0.50, s * 0.26), accent_mat if is_boss else armor_mat)

	var head := SphereMesh.new()
	head.radius = 0.18
	_add_part(parent, head, Vector3(0.02, 0.72, 0.0), skin_mat if hero_id == "well" or hero_id == "gale" else armor_mat)

	var shield := BoxMesh.new()
	shield.size = Vector3(0.32, 0.44, 0.07)
	_add_part(parent, shield, Vector3(0.18, 0.34, -0.34), barding_mat, Vector3(0.0, -18.0, 0.0))

	var leg_m := CapsuleMesh.new()
	leg_m.radius = 0.075
	leg_m.height = 0.42
	for s in [-1.0, 1.0]:
		_add_part(parent, leg_m, Vector3(0.04, -0.02, s * 0.36), dark_mat, Vector3(0.0, 0.0, 18.0))

	var cape_pivot: Node3D = null
	if hero_id != "nail" and hero_id != "well":
		cape_pivot = Node3D.new()
		cape_pivot.position = Vector3(-0.20, 0.52, 0.0)
		parent.add_child(cape_pivot)
		var cape_m := BoxMesh.new()
		cape_m.size = Vector3(0.05, 0.62, 0.42)
		_add_part(cape_pivot, cape_m, Vector3(-0.08, -0.28, 0.0), barding_mat, Vector3(0.0, 0.0, -14.0))

	var ornament_spin: Node3D = null
	if hero_id == "prism" or hero_id == "gale" or hero_id == "ring":
		ornament_spin = Node3D.new()
		ornament_spin.position = Vector3(-0.28, 0.68, 0.0)
		parent.add_child(ornament_spin)
		var ring_m := TorusMesh.new()
		ring_m.inner_radius = 0.26
		ring_m.outer_radius = 0.32
		_add_part(ornament_spin, ring_m, Vector3.ZERO, accent_mat, Vector3(90.0, 0.0, 0.0))

	return {
		"cape_pivot": cape_pivot,
		"ornament_spin": ornament_spin,
	}


static func build_weapon(pivot: Node3D, _hero_id: String, accent: Color, tip_dist: float) -> StandardMaterial3D:
	var shaft_mat := _mat(Color(0.46, 0.30, 0.16), 0.65, 0.08)
	var guard_mat := _mat(Color(0.90, 0.74, 0.26), 0.26, 0.85)
	var tip_mat := _mat(accent.lightened(0.22), 0.18, 0.72, accent, 1.35)

	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.045
	shaft.bottom_radius = 0.055
	shaft.height = maxf(0.8, tip_dist - 0.35)
	_add_part(pivot, shaft, Vector3(tip_dist * 0.45, 0.0, 0.34), shaft_mat, Vector3(0.0, 0.0, 90.0))

	var guard := CylinderMesh.new()
	guard.top_radius = 0.07
	guard.bottom_radius = 0.18
	guard.height = 0.26
	_add_part(pivot, guard, Vector3(0.46, 0.0, 0.34), guard_mat, Vector3(0.0, 0.0, -90.0))

	var tip := CylinderMesh.new()
	tip.top_radius = 0.01
	tip.bottom_radius = 0.10
	tip.height = 0.56
	_add_part(pivot, tip, Vector3(tip_dist - 0.18, 0.0, 0.22), tip_mat, Vector3(0.0, 0.0, -90.0))
	return tip_mat
