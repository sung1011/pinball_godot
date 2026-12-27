extends RefCounted

## Shared assertion tracker and simulation test helpers for modular test suites.

var passed: int = 0
var failures: Array[String] = []


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failures.append(msg)
		push_error("FAIL: " + msg)


func cast_skill(
	caster: HeroCaster,
	body: KnightBody,
	slot: int,
	dir: Vector2,
	roster: Array[KnightBody],
	fields: ArenaFields = null,
	ptr: Vector2 = Vector2.ZERO
) -> void:
	var has_ptr := ptr != Vector2.ZERO
	var p := ptr if has_ptr else (body.pos + dir * 4.0)
	caster.handle_input(
		body,
		{"has_aim": true, "aim": dir, "has_pointer": has_ptr, "pointer_pos": p, "skill_press": slot, "confirm_release": false, "cancel_aim": false},
		roster,
		false,
		false,
		fields
	)
	caster.handle_input(
		body,
		{"has_aim": true, "aim": dir, "has_pointer": has_ptr, "pointer_pos": p, "skill_press": 0, "confirm_release": true, "cancel_aim": false},
		roster,
		false,
		false,
		fields
	)


func step_pair(
	caster: HeroCaster,
	body: KnightBody,
	roster: Array[KnightBody],
	fields: ArenaFields,
	frames: int
) -> Array[Dictionary]:
	var all_hits: Array[Dictionary] = []
	for _i in range(frames):
		all_hits.append_array(caster.tick(body, 1.0 / 60.0, roster, false, false, fields))
		var phys := ArenaPhysics.step_physics(roster, 1.0 / 60.0, {"fields": fields})
		all_hits.append_array(phys["hits"])
		all_hits.append_array(caster.after_physics(body, 1.0 / 60.0, roster, phys["wall_hit_ids"].has(body.id), fields))
		if fields != null:
			all_hits.append_array(fields.tick_fields(1.0 / 60.0, roster, false, false))
	return all_hits


func count_meshes(node: Node) -> int:
	var c := 1 if node is MeshInstance3D else 0
	for ch in node.get_children():
		c += count_meshes(ch)
	return c


func find_enhanced_glb_mat(node: Node) -> StandardMaterial3D:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var sm := mi.get_surface_override_material(0) as StandardMaterial3D
			if sm != null and sm.normal_enabled and sm.normal_texture != null and sm.next_pass != null:
				return sm
	for ch in node.get_children():
		var found := find_enhanced_glb_mat(ch)
		if found != null:
			return found
	return null
