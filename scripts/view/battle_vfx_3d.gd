class_name BattleVfx3D
extends Node3D

## 3D combat VFX, live aim telegraph cones/lanes/arrows, hook chain tether, and hoof dust.

var _aim_mesh: ImmediateMesh
var _aim_instance: MeshInstance3D
var _aim_mat: StandardMaterial3D
var _lock_ring: MeshInstance3D
var _cursor_ring: MeshInstance3D

var _chain_mesh: MeshInstance3D
var _fx_items: Array[Dictionary] = []
var _dust_timer: float = 0.0
var _anim_time: float = 0.0


func _ready() -> void:
	_aim_mesh = ImmediateMesh.new()
	_aim_instance = MeshInstance3D.new()
	_aim_instance.mesh = _aim_mesh
	_aim_mat = StandardMaterial3D.new()
	_aim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_aim_mat.vertex_color_use_as_albedo = true
	_aim_instance.material_override = _aim_mat
	add_child(_aim_instance)

	_lock_ring = MeshInstance3D.new()
	var lrm := TorusMesh.new()
	lrm.inner_radius = 1.12
	lrm.outer_radius = 1.32
	_lock_ring.mesh = lrm
	_lock_ring.scale = Vector3(1.0, 0.2, 1.0)
	var lock_mat := StandardMaterial3D.new()
	lock_mat.albedo_color = Color(1.0, 0.28, 0.16, 0.92)
	lock_mat.emission_enabled = true
	lock_mat.emission = Color(1.0, 0.32, 0.14)
	lock_mat.emission_energy_multiplier = 2.0
	lock_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lock_ring.material_override = lock_mat
	_lock_ring.visible = false
	add_child(_lock_ring)

	_cursor_ring = MeshInstance3D.new()
	var crm := TorusMesh.new()
	crm.inner_radius = 0.24
	crm.outer_radius = 0.34
	_cursor_ring.mesh = crm
	_cursor_ring.scale = Vector3(1.0, 0.15, 1.0)
	var cur_mat := StandardMaterial3D.new()
	cur_mat.albedo_color = Color(1.0, 0.90, 0.40, 0.62)
	cur_mat.emission_enabled = true
	cur_mat.emission = Color(1.0, 0.88, 0.35)
	cur_mat.emission_energy_multiplier = 0.8
	cur_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cur_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cursor_ring.material_override = cur_mat
	_cursor_ring.visible = false
	add_child(_cursor_ring)

	_chain_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.08
	cm.bottom_radius = 0.08
	cm.height = 1.0
	_chain_mesh.mesh = cm
	var chain_mat := StandardMaterial3D.new()
	chain_mat.albedo_color = Color(0.95, 0.82, 0.36)
	chain_mat.metallic = 0.85
	chain_mat.roughness = 0.22
	chain_mat.emission_enabled = true
	chain_mat.emission = Color(1.0, 0.78, 0.22)
	chain_mat.emission_energy_multiplier = 1.2
	_chain_mesh.material_override = chain_mat
	_chain_mesh.visible = false
	add_child(_chain_mesh)


func clear_all() -> void:
	for item in _fx_items:
		var n: Node3D = item["node"]
		if is_instance_valid(n):
			n.queue_free()
	_fx_items.clear()
	_aim_mesh.clear_surfaces()
	_lock_ring.visible = false
	_chain_mesh.visible = false


func update_aim_telegraph(player: KnightBody, preview: Dictionary, pointer_valid: bool, pointer_logic: Vector2) -> void:
	_aim_mesh.clear_surfaces()
	_lock_ring.visible = false

	_cursor_ring.visible = pointer_valid and player.in_play
	if _cursor_ring.visible:
		_cursor_ring.position = PinballConstants.logic_to_world(pointer_logic, 0.06)

	if preview.is_empty() or not player.in_play:
		return

	var shape: String = preview.get("shape", "")
	var dir: Vector2 = preview.get("dir", Vector2.RIGHT)
	var rng: float = float(preview.get("range", 5.0))
	var origin := PinballConstants.logic_to_world(player.pos, 0.09)
	var base_ang := atan2(dir.y, dir.x)

	if shape == "cone":
		var half_rad: float = float(preview.get("half_rad", 0.3))
		var fill_col := Color(1.0, 0.78, 0.22, 0.28) if int(preview["slot"]) == 1 else Color(1.0, 0.45, 0.16, 0.28)
		var segs := 18
		_aim_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(segs):
			var a0 := base_ang - half_rad + (half_rad * 2.0) * (float(i) / float(segs))
			var a1 := base_ang - half_rad + (half_rad * 2.0) * (float(i + 1) / float(segs))
			var p0 := origin + Vector3(cos(a0) * rng, 0.0, sin(a0) * rng)
			var p1 := origin + Vector3(cos(a1) * rng, 0.0, sin(a1) * rng)
			_aim_mesh.surface_set_color(fill_col)
			_aim_mesh.surface_add_vertex(origin)
			_aim_mesh.surface_set_color(fill_col)
			_aim_mesh.surface_add_vertex(p0)
			_aim_mesh.surface_set_color(fill_col)
			_aim_mesh.surface_add_vertex(p1)
		_aim_mesh.surface_end()
		if preview.get("has_lock", false):
			var lp: Vector2 = preview["lock_pos"]
			_lock_ring.visible = true
			_lock_ring.position = PinballConstants.logic_to_world(lp, 0.12)
			var s := 1.0 + 0.12 * sin(_anim_time * 14.0)
			_lock_ring.scale = Vector3(s, 0.2, s)
	elif shape == "lane" or shape == "arrow" or shape == "ult_arrow":
		var half_w := 0.85 if shape == "lane" else (0.55 if shape == "ult_arrow" else 0.35)
		var col := Color(1.0, 0.85, 0.20, 0.38) if shape == "ult_arrow" else Color(0.35, 0.88, 1.0, 0.30)
		var perp := Vector2(-dir.y, dir.x) * half_w
		var p_a := origin + Vector3(perp.x, 0.0, perp.y)
		var p_b := origin - Vector3(perp.x, 0.0, perp.y)
		var tip_base := origin + Vector3(dir.x * (rng - 0.9), 0.0, dir.y * (rng - 0.9))
		var p_c := tip_base + Vector3(perp.x, 0.0, perp.y)
		var p_d := tip_base - Vector3(perp.x, 0.0, perp.y)
		var tip := origin + Vector3(dir.x * rng, 0.0, dir.y * rng)
		var w_a := tip_base + Vector3(perp.x * 1.9, 0.0, perp.y * 1.9)
		var w_b := tip_base - Vector3(perp.x * 1.9, 0.0, perp.y * 1.9)

		_aim_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in [p_a, p_b, p_c, p_b, p_d, p_c, w_a, w_b, tip]:
			_aim_mesh.surface_set_color(col)
			_aim_mesh.surface_add_vertex(v)
		_aim_mesh.surface_end()


func update_active_chains(session: MatchSession) -> void:
	var shown := false
	for body in session.bodies:
		if not body.in_play:
			continue
		var caster := session.get_caster_for(body.id)
		if caster != null and not caster.yank.is_empty():
			var tid: int = int(caster.yank.get("target_id", -1))
			for other in session.bodies:
				if other.id == tid and other.in_play:
					var a := PinballConstants.logic_to_world(body.pos, 1.2)
					var b := PinballConstants.logic_to_world(other.pos, 1.2)
					var mid := (a + b) * 0.5
					var dist := a.distance_to(b)
					if dist > 0.1:
						_chain_mesh.visible = true
						_chain_mesh.position = mid
						_chain_mesh.scale = Vector3(1.0, dist, 1.0)
						var dir := (b - a).normalized()
						var up_ref := Vector3.FORWARD if absf(dir.y) > 0.95 else Vector3.UP
						_chain_mesh.look_at(b, up_ref)
						_chain_mesh.rotate_object_local(Vector3.RIGHT, PI * 0.5)
						shown = true
					break
		if shown:
			break
	if not shown:
		_chain_mesh.visible = false


func spawn_ring_burst(logic_pos: Vector2, color: Color, start_r: float, end_r: float, life: float) -> void:
	var inst := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.78
	tm.outer_radius = 1.0
	inst.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.8
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inst.material_override = mat
	inst.position = PinballConstants.logic_to_world(logic_pos, 0.12)
	inst.scale = Vector3(start_r, 0.25, start_r)
	add_child(inst)
	_fx_items.append({
		"kind": "ring",
		"node": inst,
		"mat": mat,
		"start_r": start_r,
		"end_r": end_r,
		"remain": life,
		"life": life,
	})


func spawn_beam(p0: Vector2, p1: Vector2, color: Color, width: float, life: float, height: float = 0.95) -> void:
	var delta := p1 - p0
	var length := delta.length()
	if length < 0.05:
		return
	var inst := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(length, width, width)
	inst.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inst.material_override = mat
	var mid := (p0 + p1) * 0.5
	inst.position = PinballConstants.logic_to_world(mid, height)
	inst.rotation.y = PinballConstants.logic_dir_to_yaw(delta)
	add_child(inst)
	_fx_items.append({
		"kind": "fade",
		"node": inst,
		"mat": mat,
		"remain": life,
		"life": life,
	})


func spawn_sparks(logic_pos: Vector2, color: Color, count: int = 6, spread: float = 4.2, life: float = 0.34) -> void:
	for i in range(count):
		var inst := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.18, 0.18, 0.18)
		inst.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 2.2
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		inst.material_override = mat
		inst.position = PinballConstants.logic_to_world(logic_pos, 1.0)
		add_child(inst)
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(spread * 0.45, spread)
		var vel := Vector3(cos(ang) * spd, randf_range(2.2, 5.2), sin(ang) * spd)
		_fx_items.append({
			"kind": "spark",
			"node": inst,
			"mat": mat,
			"vel": vel,
			"remain": life,
			"life": life,
		})


func spawn_dust(logic_pos: Vector2, move_dir: Vector2) -> void:
	var inst := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = randf_range(0.16, 0.26)
	inst.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.84, 0.78, 0.64, 0.48)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inst.material_override = mat
	var back := -move_dir.normalized() if move_dir.length_squared() > PinballConstants.EPS else Vector2.LEFT
	var jitter := Vector2(randf_range(-0.25, 0.25), randf_range(-0.25, 0.25))
	inst.position = PinballConstants.logic_to_world(logic_pos + back * 0.65 + jitter, 0.18)
	add_child(inst)
	_fx_items.append({
		"kind": "dust",
		"node": inst,
		"mat": mat,
		"vel": Vector3(back.x * 1.2, 0.85, back.y * 1.2),
		"remain": 0.36,
		"life": 0.36,
	})


func handle_event(ev: Dictionary) -> void:
	var kind: String = ev.get("kind", "")
	match kind:
		"hit":
			var pos: Vector2 = ev.get("pos", Vector2.ZERO)
			var is_win: bool = ev.get("joust_result", "") == "win" or ev.get("active_ram_crit", false)
			var col := Color(1.0, 0.86, 0.22) if is_win else Color(1.0, 0.56, 0.22)
			spawn_sparks(pos, col, 10 if is_win else 5, 5.6 if is_win else 3.8, 0.38)
			if is_win:
				spawn_ring_burst(pos, Color(1.0, 0.84, 0.20, 0.9), 0.4, 2.6, 0.32)
		"wall_hit":
			var spd: float = float(ev.get("speed", 0.0))
			if spd > 3.6:
				spawn_sparks(ev["pos"], Color(0.92, 0.86, 0.72), 4, 3.0, 0.25)
		"hook_miss":
			spawn_beam(ev["pos"], ev["end_pos"], Color(0.88, 0.86, 0.78, 0.65), 0.14, 0.24, 1.15)
		"hook_latch":
			var col := Color(1.0, 0.88, 0.24) if ev.get("far_snipe", false) else Color(0.95, 0.76, 0.28)
			spawn_beam(ev["pos"], ev["target_pos"], col, 0.22, 0.32, 1.2)
			spawn_ring_burst(ev["target_pos"], col, 0.4, 2.2, 0.34)
			spawn_sparks(ev["target_pos"], col, 8, 4.8, 0.36)
		"hook_arrive":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.80, 0.25, 0.9), 0.35, 2.1, 0.28)
		"stab_thrust":
			var step_idx: int = int(ev.get("step_index", 0))
			var col := Color(1.0, 0.88, 0.26) if step_idx == 2 else Color(1.0, 0.62, 0.22)
			spawn_beam(ev["pos"], ev["hit_pos"], col, 0.34 if step_idx == 2 else 0.20, 0.26, 1.2)
			if ev.get("hit", false):
				spawn_sparks(ev["hit_pos"], col, 7 if step_idx == 2 else 4, 4.6, 0.30)
		"shove_furrow":
			spawn_beam(ev["p0"], ev["p1"], Color(0.95, 0.72, 0.25, 0.55), 0.35, 0.42, 0.06)
		"shove_slam":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.66, 0.18, 0.95), 0.4, 3.2, 0.38)
			spawn_sparks(ev["pos"], Color(1.0, 0.78, 0.22), 10, 5.8, 0.40)
		"brake_brand":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.84, 0.20, 0.95), 0.5, 2.8, 0.36)
			spawn_sparks(ev["pos"], Color(1.0, 0.88, 0.30), 8, 4.5, 0.36)
		"ult_stomp":
			var s_num: int = int(ev.get("step", 1))
			spawn_ring_burst(ev["pos"], Color(1.0, 0.82, 0.16, 0.95), 0.6, 2.2 + float(s_num) * 0.75, 0.50)
		"ult_launch":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.92, 0.30, 1.0), 0.6, 4.2, 0.42)
			spawn_sparks(ev["pos"], Color(1.0, 0.90, 0.35), 12, 6.2, 0.45)
		"ult_furrow":
			spawn_beam(ev["p0"], ev["p1"], Color(1.0, 0.78, 0.18, 0.70), 0.55, 0.55, 0.07)
		"ult_cleave":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.38, 0.16, 0.95), 0.5, 3.6, 0.38)
			spawn_sparks(ev["pos"], Color(1.0, 0.86, 0.24), 12, 6.8, 0.42)
		"ult_wall_slam":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.62, 0.18, 0.95), 0.6, 3.8, 0.42)
			spawn_sparks(ev["pos"], Color(1.0, 0.76, 0.26), 14, 6.5, 0.48)
		"bell_ram":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.86, 0.22, 1.0), 0.6, 4.6, 0.52)
			spawn_sparks(ev["pos"], Color(1.0, 0.90, 0.35), 14, 6.2, 0.48)
		"potion_grab":
			var pcol: Color = PotionField.KIND_COLORS.get(ev.get("potion_kind", "heal"), Color.GOLD)
			spawn_ring_burst(ev["pos"], pcol, 0.4, 2.8, 0.40)
			spawn_sparks(ev["pos"], pcol, 10, 4.8, 0.42)
		"knockout":
			var kcol := Color(0.95, 0.25, 0.20) if ev.get("victim_team", "red") == "red" else Color(0.24, 0.52, 0.96)
			spawn_ring_burst(ev["pos"], kcol, 0.6, 4.0, 0.55)
			spawn_sparks(ev["pos"], Color(1.0, 0.88, 0.28), 16, 7.2, 0.56)


func tick(session: MatchSession, dt: float) -> void:
	_anim_time += dt
	_dust_timer -= dt
	if _dust_timer <= 0.0:
		_dust_timer = 0.08
		for body in session.bodies:
			if body.in_play and body.speed() >= 3.4:
				spawn_dust(body.pos, body.vel)

	var keep: Array[Dictionary] = []
	for item in _fx_items:
		var remain: float = float(item["remain"]) - dt
		var node: Node3D = item["node"]
		if remain <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			continue
		item["remain"] = remain
		var t := 1.0 - clampf(remain / maxf(0.01, float(item["life"])), 0.0, 1.0)
		var mat: StandardMaterial3D = item["mat"]
		mat.albedo_color.a = clampf((1.0 - t) * 0.9, 0.0, 1.0)
		var k: String = item["kind"]
		if k == "ring":
			var r := lerpf(float(item["start_r"]), float(item["end_r"]), t)
			node.scale = Vector3(r, 0.22 * (1.0 - t * 0.5), r)
		elif k == "spark":
			var vel: Vector3 = item["vel"]
			vel.y -= 13.5 * dt
			item["vel"] = vel
			node.position += vel * dt
			node.position.y = maxf(0.08, node.position.y)
			node.rotation += Vector3(6.0, 8.0, 5.0) * dt
		elif k == "dust":
			var vel: Vector3 = item["vel"]
			node.position += vel * dt
			var sc := 1.0 + t * 1.4
			node.scale = Vector3(sc, sc * 0.7, sc)
		keep.append(item)
	_fx_items = keep
