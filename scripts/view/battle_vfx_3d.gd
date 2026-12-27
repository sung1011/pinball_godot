class_name BattleVfx3D
extends Node3D

## 3D combat VFX, live aim telegraphs (cone/lane/circle/band/arrow), active chains/tethers,
## persistent ArenaFields 3D geometry (cages, wells, stakes, webs, mirror walls, fissures,
## boomerangs, slipstreams, cyclones, prism boards, shuttles), and hoof dust.

var _aim_mesh: ImmediateMesh
var _aim_instance: MeshInstance3D
var _aim_mat: StandardMaterial3D
var _lock_ring: MeshInstance3D
var _cursor_ring: MeshInstance3D

var _field_mesh: ImmediateMesh
var _field_instance: MeshInstance3D
var _field_mat: StandardMaterial3D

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

	_field_mesh = ImmediateMesh.new()
	_field_instance = MeshInstance3D.new()
	_field_instance.mesh = _field_mesh
	_field_mat = StandardMaterial3D.new()
	_field_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_field_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_field_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_field_mat.vertex_color_use_as_albedo = true
	_field_instance.material_override = _field_mat
	add_child(_field_instance)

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
	_field_mesh.clear_surfaces()
	_lock_ring.visible = false
	_chain_mesh.visible = false


func _add_tri(mesh: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	mesh.surface_set_color(col)
	mesh.surface_add_vertex(a)
	mesh.surface_set_color(col)
	mesh.surface_add_vertex(b)
	mesh.surface_set_color(col)
	mesh.surface_add_vertex(c)


func _add_quad(mesh: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_add_tri(mesh, a, b, c, col)
	_add_tri(mesh, a, c, d, col)


func _draw_ring_strip(mesh: ImmediateMesh, center: Vector2, r_in: float, r_out: float, y: float, col: Color, segs: int = 24) -> void:
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var c0 := Vector3(center.x + cos(a0) * r_in, y, center.y + sin(a0) * r_in)
		var c1 := Vector3(center.x + cos(a0) * r_out, y, center.y + sin(a0) * r_out)
		var c2 := Vector3(center.x + cos(a1) * r_out, y, center.y + sin(a1) * r_out)
		var c3 := Vector3(center.x + cos(a1) * r_in, y, center.y + sin(a1) * r_in)
		_add_quad(mesh, c0, c1, c2, c3, col)


func _draw_wall_ribbon(mesh: ImmediateMesh, p0: Vector2, p1: Vector2, height: float, col: Color) -> void:
	var a := Vector3(p0.x, 0.05, p0.y)
	var b := Vector3(p1.x, 0.05, p1.y)
	var c := Vector3(p1.x, height, p1.y)
	var d := Vector3(p0.x, height, p0.y)
	_add_quad(mesh, a, b, c, d, col)


func _draw_ground_band(mesh: ImmediateMesh, p0: Vector2, p1: Vector2, half_w: float, y: float, col: Color) -> void:
	var delta := p1 - p0
	if delta.length_squared() < PinballConstants.EPS:
		return
	var perp := Vector2(-delta.y, delta.x).normalized() * half_w
	var a := Vector3(p0.x + perp.x, y, p0.y + perp.y)
	var b := Vector3(p0.x - perp.x, y, p0.y - perp.y)
	var c := Vector3(p1.x - perp.x, y, p1.y - perp.y)
	var d := Vector3(p1.x + perp.x, y, p1.y + perp.y)
	_add_quad(mesh, a, b, c, d, col)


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
		_aim_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _aim_mat)
		for i in range(segs):
			var a0 := base_ang - half_rad + (half_rad * 2.0) * (float(i) / float(segs))
			var a1 := base_ang - half_rad + (half_rad * 2.0) * (float(i + 1) / float(segs))
			var p0 := origin + Vector3(cos(a0) * rng, 0.0, sin(a0) * rng)
			var p1 := origin + Vector3(cos(a1) * rng, 0.0, sin(a1) * rng)
			_add_tri(_aim_mesh, origin, p0, p1, fill_col)
		_aim_mesh.surface_end()
		if preview.get("has_lock", false):
			var lp: Vector2 = preview["lock_pos"]
			_lock_ring.visible = true
			_lock_ring.position = PinballConstants.logic_to_world(lp, 0.12)
			var s := 1.0 + 0.12 * sin(_anim_time * 14.0)
			_lock_ring.scale = Vector3(s, 0.2, s)
	elif shape == "circle":
		var center: Vector2 = preview.get("center", player.pos)
		var col := Color(1.0, 0.85, 0.22, 0.25) if int(preview["slot"]) == 5 else Color(0.32, 0.88, 1.0, 0.24)
		var rim_col := Color(col.r, col.g, col.b, 0.72)
		_aim_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _aim_mat)
		_draw_ring_strip(_aim_mesh, center, 0.0, rng, 0.09, col, 28)
		_draw_ring_strip(_aim_mesh, center, maxf(0.1, rng - 0.16), rng, 0.11, rim_col, 28)
		_aim_mesh.surface_end()
	elif shape == "band":
		var p0: Vector2 = preview.get("p0", player.pos)
		var p1: Vector2 = preview.get("p1", player.pos + dir * rng)
		var hw: float = float(preview.get("half_width", 0.65))
		_aim_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _aim_mat)
		_draw_ground_band(_aim_mesh, p0, p1, hw, 0.09, Color(0.95, 0.82, 0.28, 0.34))
		_aim_mesh.surface_end()
	elif shape == "lane" or shape == "arrow" or shape == "ult_arrow":
		var half_w := 0.85 if shape == "lane" else (0.55 if shape == "ult_arrow" else 0.35)
		var col := Color(1.0, 0.85, 0.20, 0.38) if shape == "ult_arrow" else Color(0.35, 0.88, 1.0, 0.30)
		var perp := Vector2(-dir.y, dir.x) * half_w
		var p_a := origin + Vector3(perp.x, 0.0, perp.y)
		var p_b := origin - Vector3(perp.x, 0.0, perp.y)
		var tip_base := origin + Vector3(dir.x * maxf(0.2, rng - 0.9), 0.0, dir.y * maxf(0.2, rng - 0.9))
		var p_c := tip_base + Vector3(perp.x, 0.0, perp.y)
		var p_d := tip_base - Vector3(perp.x, 0.0, perp.y)
		var tip := origin + Vector3(dir.x * rng, 0.0, dir.y * rng)
		var w_a := tip_base + Vector3(perp.x * 1.9, 0.0, perp.y * 1.9)
		var w_b := tip_base - Vector3(perp.x * 1.9, 0.0, perp.y * 1.9)

		_aim_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _aim_mat)
		for v in [p_a, p_b, p_c, p_b, p_d, p_c, w_a, w_b, tip]:
			_aim_mesh.surface_set_color(col)
			_aim_mesh.surface_add_vertex(v)
		_aim_mesh.surface_end()


func _draw_vertical_hoop(mesh: ImmediateMesh, center: Vector2, dir: Vector2, r: float, center_y: float, col: Color, segs: int = 20) -> void:
	var n_dir := dir.normalized() if dir.length_squared() > PinballConstants.EPS else Vector2.RIGHT
	var side := Vector2(-n_dir.y, n_dir.x)
	var r_in := maxf(0.15, r - 0.18)
	var r_out := r + 0.08
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var ca0 := cos(a0)
		var sa0 := sin(a0)
		var ca1 := cos(a1)
		var sa1 := sin(a1)
		var p0_in := Vector3(center.x + side.x * ca0 * r_in, center_y + sa0 * r_in, center.y + side.y * ca0 * r_in)
		var p0_out := Vector3(center.x + side.x * ca0 * r_out, center_y + sa0 * r_out, center.y + side.y * ca0 * r_out)
		var p1_out := Vector3(center.x + side.x * ca1 * r_out, center_y + sa1 * r_out, center.y + side.y * ca1 * r_out)
		var p1_in := Vector3(center.x + side.x * ca1 * r_in, center_y + sa1 * r_in, center.y + side.y * ca1 * r_in)
		_add_quad(mesh, p0_in, p0_out, p1_out, p1_in, col)


## Renders all active persistent ArenaFields entities, hero tethers, and mode 3D props each frame.
func update_arena_fields(session: MatchSession) -> void:
	_field_mesh.clear_surfaces()
	var f := session.fields
	var sr := session.get_safe_rect()
	var fr := session.get_fire_ring()
	var has_safe_zone := bool(sr.get("active", false))
	var has_brawl_orbs := session.mode == ModeCatalog.MODE_ARENA_BRAWL and not session.arena_brawl.orbs.is_empty()
	var has_bombs := session.mode == ModeCatalog.MODE_BOMB_TAG and not session.bomb_tag.bombs.is_empty()
	var has_rings := session.mode == ModeCatalog.MODE_RING_TILT and not session.ring_tilt.rings.is_empty()
	var has_royale := session.mode == ModeCatalog.MODE_IRON_ROYALE
	var has_rally := session.mode == ModeCatalog.MODE_IRON_RALLY
	var has_pinball := session.mode == ModeCatalog.MODE_ROYAL_PINBALL
	var has_bounty := session.mode == ModeCatalog.MODE_BOUNTY_8 and session.bounty_8.leader_id >= 0
	var has_pve := ModeCatalog.is_pve_mode(session.mode) and (
		not session.pve_campaign.targets.is_empty()
		or not session.pve_campaign.telegraphs.is_empty()
	)
	var has_any := (
		f != null and (
			not f.trap_cages.is_empty()
			or not f.magnet_wells.is_empty()
			or not f.rope_stakes.is_empty()
			or not f.well_webs.is_empty()
			or not f.mirror_walls.is_empty()
			or not f.quake_fissures.is_empty()
			or not f.gale_boomerangs.is_empty()
			or not f.gale_slipstreams.is_empty()
			or not f.gale_cyclones.is_empty()
			or not f.prism_boards.is_empty()
			or not f.prism_shuttles.is_empty()
		)
	)
	var has_tethers := false
	for b in session.bodies:
		if b.in_play and b.chain_tether_remain > 0.0 and b.chain_tether_target_id >= 0:
			has_tethers = true
			break
	if (
		not has_any
		and not has_tethers
		and not has_safe_zone
		and not has_brawl_orbs
		and not has_bombs
		and not has_rings
		and not has_royale
		and not has_rally
		and not has_pinball
		and not has_bounty
		and not has_pve
	):
		return

	_field_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _field_mat)

	if f != null:
		# Ring Trap Cages (vertical glowing fence + floor ring)
		for cage in f.trap_cages:
			var cpos: Vector2 = cage["pos"]
			var r: float = float(cage["radius"])
			_draw_ring_strip(_field_mesh, cpos, r - 0.18, r + 0.06, 0.10, Color(0.22, 0.88, 1.0, 0.78), 24)
			for i in range(12):
				var a0 := TAU * float(i) / 12.0
				var a1 := TAU * float(i + 1) / 12.0
				_draw_wall_ribbon(_field_mesh, cpos + Vector2(cos(a0), sin(a0)) * r, cpos + Vector2(cos(a1), sin(a1)) * r, 1.35, Color(0.22, 0.88, 1.0, 0.30))

		# Ring Magnet Wells (pulsing inward vortex)
		for well in f.magnet_wells:
			var cpos: Vector2 = well["pos"]
			var r: float = float(well["radius"])
			var pulse_r := r * (0.3 + 0.7 * fmod(_anim_time * 1.4, 1.0))
			_draw_ring_strip(_field_mesh, cpos, 0.0, r, 0.07, Color(0.14, 0.65, 0.96, 0.22), 28)
			_draw_ring_strip(_field_mesh, cpos, maxf(0.1, pulse_r - 0.2), pulse_r, 0.12, Color(0.35, 0.95, 1.0, 0.75), 24)

		# Well Rope Stakes (solid wooden pillar + golden ring)
		for stake in f.rope_stakes:
			var spos: Vector2 = stake["pos"]
			var r: float = float(stake["radius"])
			_draw_ring_strip(_field_mesh, spos, 0.0, r * 2.2, 0.10, Color(0.95, 0.76, 0.24, 0.55), 14)
			for i in range(6):
				var a0 := TAU * float(i) / 6.0
				var a1 := TAU * float(i + 1) / 6.0
				_draw_wall_ribbon(_field_mesh, spos + Vector2(cos(a0), sin(a0)) * r, spos + Vector2(cos(a1), sin(a1)) * r, 1.6, Color(0.68, 0.46, 0.20, 0.95))

		# Well Spider Webs (5 golden tripwires)
		for web in f.well_webs:
			for line in web["lines"]:
				_draw_ground_band(_field_mesh, line["p0"], line["p1"], 0.12, 0.35, Color(1.0, 0.86, 0.28, 0.88))

		# Mirror Walls (gleaming gold-white barrier)
		for wall in f.mirror_walls:
			_draw_wall_ribbon(_field_mesh, wall["p0"], wall["p1"], 1.9, Color(1.0, 0.96, 0.72, 0.68))
			_draw_ground_band(_field_mesh, wall["p0"], wall["p1"], 0.24, 0.08, Color(1.0, 0.94, 0.60, 0.60))

		# Quake Fissures (molten orange ground crack)
		for fis in f.quake_fissures:
			_draw_ground_band(_field_mesh, fis["p0"], fis["p1"], float(fis["half_width"]), 0.07, Color(0.98, 0.36, 0.10, 0.42))
			_draw_ground_band(_field_mesh, fis["p0"], fis["p1"], float(fis["half_width"]) * 0.32, 0.09, Color(1.0, 0.72, 0.18, 0.75))

		# Gale Boomerangs (spinning jade crescent disc)
		for bm in f.gale_boomerangs:
			var bp: Vector2 = bm["pos"]
			_draw_ring_strip(_field_mesh, bp, 0.35, 0.82, 0.85, Color(0.28, 0.98, 0.82, 0.90), 14)

		# Gale Slipstreams (bright cyan-teal speed track)
		for slip in f.gale_slipstreams:
			_draw_ground_band(_field_mesh, slip["p0"], slip["p1"], float(slip["half_width"]), 0.08, Color(0.26, 0.96, 0.82, 0.30))
			_draw_ground_band(_field_mesh, slip["p0"], slip["p1"], 0.20, 0.11, Color(0.70, 1.0, 0.94, 0.72))

		# Gale Cyclones (swirling vertical rings)
		for cyc in f.gale_cyclones:
			var cp: Vector2 = cyc["pos"]
			var r: float = float(cyc["radius"])
			_draw_ring_strip(_field_mesh, cp, r * 0.3, r, 0.10, Color(0.32, 0.96, 0.84, 0.38), 18)
			_draw_ring_strip(_field_mesh, cp, r * 0.55, r * 0.85, 0.95, Color(0.50, 1.0, 0.90, 0.55), 16)
			_draw_ring_strip(_field_mesh, cp, r * 0.75, r * 1.05, 1.85, Color(0.75, 1.0, 0.96, 0.45), 16)

		# Prism Bounce Boards (violet elastic crystal wall)
		for board in f.prism_boards:
			_draw_wall_ribbon(_field_mesh, board["p0"], board["p1"], 1.75, Color(0.86, 0.42, 1.0, 0.72))
			_draw_ground_band(_field_mesh, board["p0"], board["p1"], 0.26, 0.08, Color(0.92, 0.58, 1.0, 0.65))

		# Prism Shuttles (high-speed crystal dart)
		for sh in f.prism_shuttles:
			var sp: Vector2 = sh["pos"]
			var svel: Vector2 = sh["vel"]
			var sdir: Vector2 = svel.normalized() if svel.length_squared() > PinballConstants.EPS else Vector2.RIGHT
			_draw_ground_band(_field_mesh, sp - sdir * 0.75, sp + sdir * 0.55, 0.32, 0.95, Color(0.95, 0.55, 1.0, 0.95))

	# Chain hero live tethers (heal / leech)
	for b in session.bodies:
		if not b.in_play or b.chain_tether_remain <= 0.0 or b.chain_tether_target_id < 0:
			continue
		for other in session.bodies:
			if other.id == b.chain_tether_target_id and other.in_play:
				var tcol := Color(0.32, 0.98, 0.54, 0.85) if b.chain_tether_kind == "heal" else Color(1.0, 0.82, 0.24, 0.85)
				_draw_ground_band(_field_mesh, b.pos, other.pos, 0.14, 1.1, tcol)
				break

	# Arena Brawl War Energy Orbs
	if has_brawl_orbs:
		for orb in session.arena_brawl.orbs:
			var opos: Vector2 = orb["pos"]
			var orad: float = float(orb["radius"])
			var is_mega: bool = orb["kind"] == "mega"
			var pulse := 1.0 + 0.16 * sin(_anim_time * (7.0 if is_mega else 10.0) + float(orb["id"]))
			var col := Color(1.0, 0.86, 0.20, 0.92) if is_mega else Color(1.0, 0.56, 0.16, 0.85)
			var halo := Color(1.0, 0.70, 0.14, 0.35) if is_mega else Color(1.0, 0.48, 0.12, 0.28)
			var y_hover := 0.75 + 0.18 * sin(_anim_time * 4.5 + float(orb["id"]))
			_draw_ring_strip(_field_mesh, opos, 0.0, orad * 1.45 * pulse, 0.10, halo, 18)
			_draw_ring_strip(_field_mesh, opos, 0.0, orad * 0.92 * pulse, y_hover, col, 16)
			_draw_ring_strip(_field_mesh, opos, orad * 0.85, orad * 1.15 * pulse, y_hover + 0.12, Color(1.0, 0.96, 0.65, 0.92), 16)

	# Bomb Tag active hot-potato bombs
	if has_bombs:
		for bm in session.bomb_tag.bombs:
			var hid: int = int(bm["holder_id"])
			var fuse: float = float(bm["fuse_remain"])
			var urgent := fuse <= BombTagMode.CLUTCH_THRESHOLD
			for b in session.bodies:
				if b.id == hid and b.in_play:
					var freq := 18.0 if urgent else 8.0
					var pulse := 1.0 + 0.22 * sin(_anim_time * freq)
					var col := Color(1.0, 0.14, 0.08, 0.92) if urgent else Color(1.0, 0.48, 0.10, 0.86)
					_draw_ring_strip(_field_mesh, b.pos, 1.05 * pulse, 1.45 * pulse, 0.14, col, 24)
					_draw_ring_strip(_field_mesh, b.pos, 0.0, 0.55 * pulse, 2.55, Color(1.0, 0.32, 0.08, 0.95), 16)
					_draw_ring_strip(_field_mesh, b.pos, 0.55 * pulse, 0.88 * pulse, 2.55, Color(1.0, 0.88, 0.22, 0.88), 16)
					break

	# Shrinking Flame Safe Zone (Bomb Tag & Four Teams)
	if has_safe_zone:
		var min_x := float(sr["min_x"])
		var max_x := float(sr["max_x"])
		var min_y := float(sr["min_y"])
		var max_y := float(sr["max_y"])
		var tl := Vector2(min_x, min_y)
		var tr := Vector2(max_x, min_y)
		var br := Vector2(max_x, max_y)
		var bl := Vector2(min_x, max_y)
		var f_alpha := 0.36 + 0.12 * sin(_anim_time * 7.5)
		var wall_col := Color(1.0, 0.30, 0.08, f_alpha)
		var edge_col := Color(1.0, 0.62, 0.14, 0.88)
		_draw_wall_ribbon(_field_mesh, tl, tr, 1.9, wall_col)
		_draw_wall_ribbon(_field_mesh, tr, br, 1.9, wall_col)
		_draw_wall_ribbon(_field_mesh, br, bl, 1.9, wall_col)
		_draw_wall_ribbon(_field_mesh, bl, tl, 1.9, wall_col)
		_draw_ground_band(_field_mesh, tl, tr, 0.22, 0.10, edge_col)
		_draw_ground_band(_field_mesh, tr, br, 0.22, 0.10, edge_col)
		_draw_ground_band(_field_mesh, br, bl, 0.22, 0.10, edge_col)
		_draw_ground_band(_field_mesh, bl, tl, 0.22, 0.10, edge_col)

	# Ring Tilt levitating 3D jousting hoops
	if has_rings:
		for ring in session.ring_tilt.rings:
			var rpos: Vector2 = ring["pos"]
			var rdir: Vector2 = ring["dir"]
			var rrad: float = float(ring["radius"])
			var rkind: String = ring["kind"]
			var col := Color(0.95, 0.72, 0.25, 0.92)
			if rkind == "royal":
				col = Color(1.0, 0.92, 0.30, 0.96)
			elif rkind == "wind":
				col = Color(0.26, 0.96, 0.84, 0.94)
			var bob := 1.48 + 0.14 * sin(_anim_time * 3.8 + float(ring["id"]))
			_draw_vertical_hoop(_field_mesh, rpos, rdir, rrad * 0.72, bob, col, 20)
			_draw_ring_strip(_field_mesh, rpos, rrad * 0.72, rrad * 0.95, 0.09, Color(col.r, col.g, col.b, 0.42), 20)
			_draw_ground_band(_field_mesh, rpos - rdir * rrad, rpos + rdir * rrad, 0.14, 0.11, Color(col.r, col.g, col.b, 0.72))

	# Iron Royale: circular Fire Ring, supply crates, and perk loot orbs
	if has_royale:
		if bool(fr.get("active", false)):
			var fc: Vector2 = fr["center"]
			var rad: float = float(fr["radius"])
			var f_alpha := 0.36 + 0.12 * sin(_anim_time * 7.0)
			_draw_ring_strip(_field_mesh, fc, maxf(0.1, rad - 0.3), rad + 0.25, 0.12, Color(1.0, 0.42, 0.08, 0.90), 32)
			for i in range(28):
				var a0 := TAU * float(i) / 28.0
				var a1 := TAU * float(i + 1) / 28.0
				_draw_wall_ribbon(_field_mesh, fc + Vector2(cos(a0), sin(a0)) * rad, fc + Vector2(cos(a1), sin(a1)) * rad, 2.0, Color(1.0, 0.28, 0.06, f_alpha))
		for cr in session.iron_royale.crates:
			var cp: Vector2 = cr["pos"]
			var r: float = float(cr["radius"])
			var kind: String = cr["kind"]
			var col := Color(0.74, 0.50, 0.24, 0.94)
			if kind == "iron":
				col = Color(0.55, 0.68, 0.84, 0.95)
			elif kind == "airdrop":
				col = Color(1.0, 0.84, 0.20, 0.98)
			if float(cr["hit_flash"]) > 0.0:
				col = Color(1.0, 1.0, 1.0, 0.98)
			_draw_ring_strip(_field_mesh, cp, 0.0, r * 1.15, 0.09, Color(col.r, col.g, col.b, 0.38), 14)
			for i in range(4):
				var a0 := PI * 0.25 + TAU * float(i) / 4.0
				var a1 := PI * 0.25 + TAU * float(i + 1) / 4.0
				_draw_wall_ribbon(_field_mesh, cp + Vector2(cos(a0), sin(a0)) * r, cp + Vector2(cos(a1), sin(a1)) * r, 1.35 if kind == "airdrop" else 1.05, col)
		for orb in session.iron_royale.orbs:
			var op: Vector2 = orb["pos"]
			var is_air: bool = orb["tier"] == "airdrop"
			var col := Color(1.0, 0.88, 0.22, 0.96) if is_air else Color(0.32, 0.92, 1.0, 0.92)
			var yh := 0.85 + 0.16 * sin(_anim_time * 5.0 + float(orb["id"]))
			_draw_ring_strip(_field_mesh, op, 0.0, 0.62 if is_air else 0.48, yh, col, 14)
			_draw_ring_strip(_field_mesh, op, 0.0, 0.92, 0.10, Color(col.r, col.g, col.b, 0.32), 14)

	# Iron Rally: boost pads, mud/lava vent, and player's next checkpoint gate
	if has_rally:
		for pad in IronRallyMode.get_boost_pads():
			_draw_ground_band(_field_mesh, pad["p0"], pad["p1"], float(pad["half_w"]), 0.09, Color(0.18, 0.92, 0.86, 0.45))
			_draw_ground_band(_field_mesh, pad["p0"], pad["p1"], 0.32, 0.12, Color(0.72, 1.0, 0.96, 0.85))
		var vcol := Color(1.0, 0.28, 0.08, 0.88) if session.iron_rally.lava_burst_flash > 0.0 else (Color(1.0, 0.62, 0.12, 0.55 + 0.25 * sin(_anim_time * 16.0)) if session.iron_rally.lava_warning else Color(0.55, 0.28, 0.12, 0.32))
		_draw_ring_strip(_field_mesh, IronRallyMode.LAVA_VENT_POS, 0.0, IronRallyMode.LAVA_VENT_RADIUS, 0.09, vcol, 20)
		var next_cp := session.iron_rally.next_checkpoint_for(session.player_body.id)
		var npos: Vector2 = next_cp["pos"]
		var nhalf: float = float(next_cp["half_span"])
		var naxis: String = next_cp["axis"]
		var gp0 := npos + (Vector2(0.0, -nhalf) if naxis == "x" else Vector2(-nhalf, 0.0))
		var gp1 := npos + (Vector2(0.0, nhalf) if naxis == "x" else Vector2(nhalf, 0.0))
		_draw_ground_band(_field_mesh, gp0, gp1, 0.35, 0.12, Color(1.0, 0.90, 0.22, 0.85))
		_draw_wall_ribbon(_field_mesh, gp0, gp1, 1.6, Color(1.0, 0.88, 0.22, 0.26))

	# Royal Pinball: drop-target banks, turbo ramps, fever aura, and multiball orbs
	if has_pinball:
		for ramp in session.royal_pinball.ramps:
			_draw_ground_band(_field_mesh, ramp["p0"], ramp["p1"], float(ramp["half_w"]), 0.09, Color(0.24, 0.88, 1.0, 0.38))
			_draw_ground_band(_field_mesh, ramp["p0"], ramp["p1"], 0.26, 0.12, Color(1.0, 0.92, 0.34, 0.82))
		for bank in session.royal_pinball.banks:
			for tgt in bank["targets"]:
				var tp: Vector2 = tgt["pos"]
				var lit: bool = bool(tgt["lit"])
				var tcol := Color(0.24, 0.98, 0.54, 0.92) if lit else Color(1.0, 0.72, 0.18, 0.90)
				_draw_ring_strip(_field_mesh, tp, 0.0, RoyalPinballMode.TARGET_RADIUS, 0.14, tcol, 14)
				_draw_ring_strip(_field_mesh, tp, RoyalPinballMode.TARGET_RADIUS * 0.8, RoyalPinballMode.TARGET_RADIUS * 1.15, 0.55 if not lit else 0.18, tcol, 14)
		if session.royal_pinball.fever_remain > 0.0:
			var pulse := 1.0 + 0.15 * sin(_anim_time * 12.0)
			_draw_ring_strip(_field_mesh, session.royal_pinball.shrine_pos, 1.8 * pulse, 2.35 * pulse, 0.14, Color(1.0, 0.92, 0.26, 0.92), 26)
		for orb in session.royal_pinball.multiball_orbs:
			var op: Vector2 = orb["pos"]
			_draw_ring_strip(_field_mesh, op, 0.0, 0.56, 0.85, Color(1.0, 0.92, 0.28, 0.96), 14)

	# Bounty 8: Golden Crown halo on Bounty Leader
	if has_bounty:
		for b in session.bodies:
			if b.id == session.bounty_8.leader_id and b.in_play:
				var pulse := 1.0 + 0.12 * sin(_anim_time * 9.0)
				_draw_ring_strip(_field_mesh, b.pos, 1.1 * pulse, 1.45 * pulse, 0.14, Color(1.0, 0.86, 0.18, 0.92), 24)
				_draw_ring_strip(_field_mesh, b.pos, 0.35, 0.72, 2.6, Color(1.0, 0.92, 0.28, 0.95), 16)
				break

	# PvE Campaign: destructible training dummies / energy pylons & Boss AoE hazard telegraphs
	if has_pve:
		for tgt in session.pve_campaign.targets:
			var tp: Vector2 = tgt["pos"]
			var tr: float = float(tgt["radius"])
			var is_dummy: bool = tgt.get("kind", "pylon") == "dummy"
			var col := Color(0.84, 0.62, 0.26, 0.96) if is_dummy else Color(0.92, 0.26, 0.38, 0.94)
			if float(tgt.get("hit_flash", 0.0)) > 0.0:
				col = Color(1.0, 1.0, 1.0, 0.98)
			_draw_ring_strip(_field_mesh, tp, 0.0, tr * 1.25, 0.10, Color(col.r, col.g, col.b, 0.40), 16)
			for i in range(6):
				var a0 := TAU * float(i) / 6.0
				var a1 := TAU * float(i + 1) / 6.0
				_draw_wall_ribbon(_field_mesh, tp + Vector2(cos(a0), sin(a0)) * tr, tp + Vector2(cos(a1), sin(a1)) * tr, 1.55 if not is_dummy else 1.25, col)
		for tele in session.pve_campaign.telegraphs:
			var tpos: Vector2 = tele["pos"]
			var trad: float = float(tele["radius"])
			var prog := 1.0 - clampf(float(tele["remain"]) / maxf(0.05, float(tele["total"])), 0.0, 1.0)
			_draw_ring_strip(_field_mesh, tpos, maxf(0.1, trad - 0.18), trad, 0.12, Color(1.0, 0.22, 0.10, 0.92), 28)
			_draw_ring_strip(_field_mesh, tpos, 0.0, trad * maxf(0.08, prog), 0.09, Color(1.0, 0.36, 0.12, 0.42 + 0.30 * prog), 24)

	_field_mesh.surface_end()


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
	for _i in range(count):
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
		"ring_pulse":
			var col: Color = ev.get("color", Color.GOLD)
			var r: float = float(ev.get("r", 2.5))
			spawn_ring_burst(ev["pos"], col, 0.35, r, 0.36)
			spawn_sparks(ev["pos"], col, 6, 4.2, 0.32)
		"skill_beam":
			var col: Color = ev.get("color", Color.GOLD)
			spawn_beam(ev["p0"], ev["p1"], col, 0.24, 0.32, 1.05)
		"skill_cone":
			var pos: Vector2 = ev["pos"]
			var dir: Vector2 = ev["dir"]
			var rng: float = float(ev.get("range", 4.0))
			var col: Color = ev.get("color", Color.GOLD)
			for ang_off in [-0.38, 0.0, 0.38]:
				var d := dir.rotated(ang_off)
				spawn_beam(pos, pos + d * rng, col, 0.20, 0.26, 0.95)
			spawn_ring_burst(pos + dir * (rng * 0.5), col, 0.4, rng * 0.75, 0.30)
		"heal_pulse":
			spawn_ring_burst(ev["pos"], Color(0.32, 0.98, 0.52, 0.9), 0.4, 2.2, 0.35)
		"gale_catch":
			spawn_ring_burst(ev["pos"], Color(0.28, 0.96, 0.82, 0.9), 0.35, 2.0, 0.28)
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
			var kcol: Color = ModeCatalog.team_color(ev.get("victim_team", "red"))
			spawn_ring_burst(ev["pos"], kcol, 0.6, 4.0, 0.55)
			spawn_sparks(ev["pos"], Color(1.0, 0.88, 0.28), 16, 7.2, 0.56)
		"pit_ko":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.34, 0.08, 0.98), 0.5, 4.8, 0.58)
			spawn_sparks(ev["pos"], Color(1.0, 0.56, 0.14), 18, 7.8, 0.55)
		"brawl_orb":
			var is_mega: bool = ev.get("orb_kind", "spark") == "mega"
			var ocol := Color(1.0, 0.88, 0.22, 0.95) if is_mega else Color(1.0, 0.58, 0.16, 0.9)
			spawn_ring_burst(ev["pos"], ocol, 0.35, 3.0 if is_mega else 2.0, 0.40)
			spawn_sparks(ev["pos"], ocol, 10 if is_mega else 6, 5.2, 0.40)
		"polo_shot":
			var scol := ModeCatalog.team_color(ev.get("team", "red"))
			spawn_ring_burst(ev["pos"], Color(1.0, 0.72, 0.18, 0.92), 0.3, 2.2, 0.28)
			spawn_sparks(ev["pos"], scol, 7, 5.0, 0.30)
		"polo_goal":
			var gcol := ModeCatalog.team_color(ev.get("scoring_team", "red"))
			spawn_ring_burst(ev["pos"], Color(1.0, 0.92, 0.30, 1.0), 0.6, 5.6, 0.65)
			spawn_sparks(ev["pos"], gcol, 22, 8.6, 0.62)
		"bomb_ignite":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.42, 0.10, 0.95), 0.4, 3.2, 0.42)
			spawn_sparks(ev["pos"], Color(1.0, 0.75, 0.18), 10, 5.5, 0.40)
		"bomb_pass":
			var pcol := Color(1.0, 0.92, 0.22, 0.95) if ev.get("clutch", false) else Color(1.0, 0.48, 0.12, 0.92)
			spawn_beam(ev["p0"], ev["p1"], pcol, 0.26, 0.34, 1.4)
			spawn_ring_burst(ev["p1"], pcol, 0.4, 2.4, 0.32)
		"bomb_explode":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.22, 0.06, 1.0), 0.6, 5.4, 0.62)
			spawn_sparks(ev["pos"], Color(1.0, 0.64, 0.14), 24, 9.0, 0.60)
		"ring_score":
			var rcol := Color(1.0, 0.92, 0.26, 0.98) if ev.get("bullseye", false) else Color(0.32, 0.96, 0.84, 0.92)
			spawn_ring_burst(ev["pos"], rcol, 0.4, 3.4 if ev.get("bullseye", false) else 2.4, 0.40)
			spawn_sparks(ev["pos"], rcol, 12 if ev.get("bullseye", false) else 6, 5.6, 0.38)
		"ring_finale":
			spawn_ring_burst(PinballConstants.CONTROL_CENTER, Color(1.0, 0.88, 0.24, 0.95), 1.0, 9.0, 0.65)
		"kof_relay":
			spawn_ring_burst(PinballConstants.CONTROL_CENTER, Color(1.0, 0.86, 0.22, 0.92), 0.6, 4.4, 0.45)
		"bounty_claim":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.88, 0.22, 0.98), 0.5, 4.2, 0.48)
			spawn_sparks(ev["pos"], Color(1.0, 0.90, 0.28), 14, 6.5, 0.45)
		"royale_crate_break":
			var ccol := Color(1.0, 0.88, 0.22, 0.96) if ev.get("crate_kind", "") == "airdrop" else Color(0.76, 0.54, 0.26, 0.92)
			spawn_ring_burst(ev["pos"], ccol, 0.4, 3.0, 0.36)
			spawn_sparks(ev["pos"], ccol, 12, 5.8, 0.40)
		"royale_perk":
			spawn_ring_burst(ev["pos"], Color(0.32, 0.94, 1.0, 0.95), 0.4, 2.8, 0.38)
		"royale_airdrop":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.86, 0.20, 1.0), 0.8, 5.2, 0.58)
		"royale_elim":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.28, 0.14, 0.95), 0.6, 4.6, 0.52)
			spawn_sparks(ev["pos"], Color(1.0, 0.55, 0.18), 16, 7.2, 0.50)
		"rally_pad":
			spawn_ring_burst(ev["pos"], Color(0.24, 0.96, 0.88, 0.92), 0.35, 2.4, 0.28)
		"rally_lava":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.34, 0.10, 0.96), 0.5, 3.4, 0.42)
			spawn_sparks(ev["pos"], Color(1.0, 0.56, 0.16), 12, 6.0, 0.42)
		"rally_lap", "rally_finish":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.92, 0.26, 0.98), 0.6, 4.8, 0.50)
			spawn_sparks(ev["pos"], Color(1.0, 0.92, 0.30), 14, 6.4, 0.46)
		"pinball_score":
			var big: bool = ev.get("big", false)
			var pcol := Color(1.0, 0.92, 0.24, 0.96) if big else Color(0.36, 0.92, 1.0, 0.90)
			spawn_ring_burst(ev["pos"], pcol, 0.35, 3.2 if big else 2.1, 0.34)
			spawn_sparks(ev["pos"], pcol, 10 if big else 5, 5.2, 0.32)
		"pinball_fever":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.90, 0.22, 1.0), 1.0, 8.8, 0.65)
			spawn_sparks(ev["pos"], Color(1.0, 0.92, 0.32), 20, 8.0, 0.55)
		"boss_enrage":
			spawn_ring_burst(ev["pos"], Color(1.0, 0.18, 0.10, 1.0), 0.8, 7.5, 0.65)
			spawn_sparks(ev["pos"], Color(1.0, 0.72, 0.18), 24, 9.2, 0.60)
		"boss_strike":
			var sr: float = float(ev.get("radius", 3.0))
			spawn_ring_burst(ev["pos"], Color(1.0, 0.26, 0.10, 0.98), 0.4, sr * 1.25, 0.42)
			spawn_sparks(ev["pos"], Color(1.0, 0.54, 0.14), 14, 6.8, 0.42)
		"pve_target_break":
			spawn_ring_burst(ev["pos"], Color(0.68, 0.42, 1.0, 0.95), 0.4, 3.2, 0.40)
			spawn_sparks(ev["pos"], Color(1.0, 0.86, 0.28), 14, 6.2, 0.42)


func tick(session: MatchSession, dt: float) -> void:
	_anim_time += dt
	update_arena_fields(session)
	_dust_timer -= dt
	if _dust_timer <= 0.0:
		_dust_timer = 0.08
		for body in session.bodies:
			if body.in_play and body.speed() >= 3.4 and body.airborne_height <= 0.05:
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
