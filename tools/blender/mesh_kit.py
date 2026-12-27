"""Shared Blender 4.0 bmesh sculpting & organic lofting helpers for Pinball Godot.

Coordinate helper g2b(gx, gy, gz) maps Godot local coordinates:
  Godot +X (forward) -> Blender +X
  Godot +Y (up)      -> Blender +Z
  Godot +Z (right)   -> Blender -Y
so glTF 2.0 export (export_yup=True) lands with millimeter precision inside Godot 4.
"""

import math
import bpy
import bmesh
from mathutils import Vector, Matrix


def g2b(x, y, z):
    """Convert Godot (x, y_up, z_right) to Blender (x, -z, y_up)."""
    return Vector((float(x), float(-z), float(y)))


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _srgb_to_lin(c):
    c = max(0.0, min(1.0, float(c)))
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def make_mat(name, rgba, rough=0.52, metal=0.08, emit_rgba=None, emit_strength=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        r, g, b = _srgb_to_lin(rgba[0]), _srgb_to_lin(rgba[1]), _srgb_to_lin(rgba[2])
        a = rgba[3] if len(rgba) > 3 else 1.0
        bsdf.inputs["Base Color"].default_value = (r, g, b, a)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        if emit_rgba is not None and emit_strength > 0.0:
            er, eg, eb = _srgb_to_lin(emit_rgba[0]), _srgb_to_lin(emit_rgba[1]), _srgb_to_lin(emit_rgba[2])
            if "Emission Color" in bsdf.inputs:
                bsdf.inputs["Emission Color"].default_value = (er, eg, eb, 1.0)
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emit_strength
        if a < 0.99:
            mat.blend_method = "BLEND"
    return mat


def make_empty(name, parent=None, godot_pos=(0.0, 0.0, 0.0)):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.location = g2b(*godot_pos)
    if parent is not None:
        obj.parent = parent
    return obj


def _finalize_mesh(name, bm, mat, parent=None, godot_pos=(0.0, 0.0, 0.0), subsurf=0, smooth=True, bevel=0.0, bevel_segs=1):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()

    if smooth:
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = g2b(*godot_pos)
    if mat is not None:
        obj.data.materials.append(mat)
    if parent is not None:
        obj.parent = parent

    if bevel > 0.0:
        mod = obj.modifiers.new(name="Bevel", type="BEVEL")
        mod.width = bevel
        mod.segments = min(1, int(bevel_segs))
        mod.limit_method = "ANGLE"

    # Skip heavy Catmull-Clark subsurf for lean real-time WebGL2 geometry;
    # smooth vertex normals + toon shading keep silhouettes crisp at 1/4 poly budget.
    return obj


def create_loft_tube(name, stations, mat, parent=None, segs=10, subsurf=0, cap_ends=True, twist_rad=0.0):
    """Loft a smooth organic tube through stations: [(godot_xyz, r_up, r_side), ...].
    Tangent frames are computed cleanly along the 3D curve so horses, necks, tails,
    antlers, horns, and muscular legs are truly contoured rather than stiff cylinders.
    """
    segs = min(12, max(6, int(segs)))
    bm = bmesh.new()
    pts = [g2b(*s[0]) for s in stations]
    rings = []

    for idx, st in enumerate(stations):
        p = pts[idx]
        r_a = float(st[1])
        r_b = float(st[2])
        if idx == 0:
            tangent = (pts[1] - pts[0]).normalized()
        elif idx == len(pts) - 1:
            tangent = (pts[-1] - pts[-2]).normalized()
        else:
            tangent = (pts[idx + 1] - pts[idx - 1]).normalized()
        if tangent.length < 1e-6:
            tangent = Vector((1.0, 0.0, 0.0))

        ref = Vector((0.0, 0.0, 1.0)) if abs(tangent.z) < 0.92 else Vector((1.0, 0.0, 0.0))
        side = tangent.cross(ref).normalized()
        up = side.cross(tangent).normalized()

        ring_verts = []
        t_frac = idx / max(1, len(stations) - 1)
        tw = twist_rad * t_frac
        for si in range(segs):
            ang = 2.0 * math.pi * si / segs + tw
            local_off = up * (math.sin(ang) * r_a) + side * (math.cos(ang) * r_b)
            ring_verts.append(bm.verts.new(p + local_off))
        rings.append(ring_verts)

    for ri in range(len(rings) - 1):
        r0 = rings[ri]
        r1 = rings[ri + 1]
        for si in range(segs):
            sn = (si + 1) % segs
            bm.faces.new((r0[si], r0[sn], r1[sn], r1[si]))

    if cap_ends and len(rings) >= 2:
        c0 = bm.verts.new(pts[0] + (pts[0] - pts[1]).normalized() * (stations[0][1] * 0.25))
        for si in range(segs):
            sn = (si + 1) % segs
            bm.faces.new((c0, rings[0][sn], rings[0][si]))
        c1 = bm.verts.new(pts[-1] + (pts[-1] - pts[-2]).normalized() * (stations[-1][1] * 0.25))
        for si in range(segs):
            sn = (si + 1) % segs
            bm.faces.new((c1, rings[-1][si], rings[-1][sn]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _finalize_mesh(name, bm, mat, parent=parent, subsurf=0, smooth=True)


def create_lathe(name, profile_ry, mat, parent=None, godot_pos=(0.0, 0.0, 0.0), axis="Y", segs=12, subsurf=0, rot_deg_godot=(0.0, 0.0, 0.0)):
    """Revolve [(radius, along_axis_pos), ...] into a crisp lathed solid.
    axis='Y' revolves around Godot +Y (Blender +Z).
    axis='X' revolves around Godot +X (Blender +X) for horizontal lances/weapons!
    """
    segs = min(14, max(6, int(segs)))
    bm = bmesh.new()
    rings = []
    for r, h in profile_ry:
        r_clamped = max(0.002, float(r))
        ring = []
        for si in range(segs):
            ang = 2.0 * math.pi * si / segs
            ca, sa = math.cos(ang) * r_clamped, math.sin(ang) * r_clamped
            if axis == "X":
                v = g2b(h, sa, ca)
            elif axis == "Z":
                v = g2b(ca, sa, h)
            else:
                v = g2b(ca, h, sa)
            ring.append(bm.verts.new(v))
        rings.append(ring)

    for ri in range(len(rings) - 1):
        r0, r1 = rings[ri], rings[ri + 1]
        for si in range(segs):
            sn = (si + 1) % segs
            bm.faces.new((r0[si], r0[sn], r1[sn], r1[si]))

    # Cap bottom and top cleanly
    if len(rings) >= 2:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = _finalize_mesh(name, bm, mat, parent=parent, godot_pos=godot_pos, subsurf=0, smooth=True)
    if rot_deg_godot != (0.0, 0.0, 0.0):
        # Convert Godot euler (rx, ry, rz) to Blender (rx, -rz, ry)
        gx, gy, gz = rot_deg_godot
        obj.rotation_euler = (math.radians(gx), math.radians(-gz), math.radians(gy))
    return obj


def create_beveled_box(name, size_godot, mat, parent=None, godot_pos=(0.0, 0.0, 0.0), rot_deg_godot=(0.0, 0.0, 0.0), bevel=0.02, bevel_segs=1, subsurf=0):
    bm = bmesh.new()
    sx, sy, sz = size_godot
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((sx, sz, sy)), verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = _finalize_mesh(name, bm, mat, parent=parent, godot_pos=godot_pos, bevel=bevel, bevel_segs=1, subsurf=0, smooth=True)
    if rot_deg_godot != (0.0, 0.0, 0.0):
        gx, gy, gz = rot_deg_godot
        obj.rotation_euler = (math.radians(gx), math.radians(-gz), math.radians(gy))
    return obj


def create_sphere(name, radius, mat, parent=None, godot_pos=(0.0, 0.0, 0.0), scale_godot=(1.0, 1.0, 1.0), segs=12, rings=7):
    segs = min(12, max(6, int(segs)))
    rings = min(7, max(4, int(rings)))
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius)
    sx, sy, sz = scale_godot
    bmesh.ops.scale(bm, vec=Vector((sx, sz, sy)), verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _finalize_mesh(name, bm, mat, parent=parent, godot_pos=godot_pos, smooth=True)


def create_draped_cape(name, width, length, mat, parent=None, godot_pos=(0.0, 0.0, 0.0), sweep_back=0.22):
    """Build a pleated, gently sweeping medieval cloak/cape with real cloth thickness."""
    bm = bmesh.new()
    cols, rows = 7, 5
    grid = []
    for r in range(rows):
        v = r / float(rows - 1)
        row_verts = []
        w_cur = width * (0.72 + 0.42 * v)
        y_pos = -v * length
        x_back = -sweep_back * (v ** 1.25) - 0.03
        for c in range(cols):
            u = (c / float(cols - 1)) * 2.0 - 1.0
            z_pos = u * (w_cur * 0.5)
            # Subtle cloth folds & curved wrap around shoulders
            fold = math.sin(u * math.pi * 2.5) * 0.025 * (0.2 + v)
            wrap = -0.05 * (u * u) * (1.0 - 0.4 * v)
            row_verts.append(bm.verts.new(g2b(x_back + fold + wrap, y_pos, z_pos)))
        grid.append(row_verts)

    for r in range(rows - 1):
        for c in range(cols - 1):
            bm.faces.new((grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = _finalize_mesh(name, bm, mat, parent=parent, godot_pos=godot_pos, subsurf=0, smooth=True)
    sol = obj.modifiers.new(name="Solidify", type="SOLIDIFY")
    sol.thickness = 0.028
    sol.offset = 0.0
    return obj


def create_feathered_wing(name, side, main_mat, tip_mat, parent=None, span=0.95, feather_count=6):
    """Build an arched feathered bird/griffin wing with curved leading arm + layered cambered feathers."""
    # Curved upper wing covert arm
    arm_stations = [
        ((0.0, 0.0, 0.0), 0.075, 0.07),
        ((-0.08, 0.14, side * span * 0.34), 0.085, 0.06),
        ((-0.24, 0.22, side * span * 0.72), 0.062, 0.045),
        ((-0.44, 0.16, side * span * 1.02), 0.028, 0.025),
    ]
    create_loft_tube(f"{name}_Arm", arm_stations, main_mat, parent=parent, segs=8, subsurf=0)

    for fi in range(feather_count):
        t = fi / max(1, feather_count - 1)
        base_x = -0.06 - t * 0.30
        base_y = 0.10 + math.sin(t * math.pi) * 0.12
        base_z = side * (0.14 + t * span * 0.72)
        f_len = 0.56 + (1.0 - abs(t - 0.35)) * 0.28
        mat = tip_mat if fi >= feather_count - 2 else main_mat
        f_st = [
            ((base_x, base_y, base_z), 0.026, 0.065),
            ((base_x - f_len * 0.48, base_y - 0.03, base_z + side * f_len * 0.38), 0.022, 0.072),
            ((base_x - f_len * 0.96, base_y - 0.10, base_z + side * f_len * 0.62), 0.010, 0.026),
        ]
        create_loft_tube(f"{name}_F{fi}", f_st, mat, parent=parent, segs=6, subsurf=0)


def create_shield(name, shape, main_mat, rim_mat, parent=None, godot_pos=(0.17, 0.35, -0.38), size=0.30, spikes=False, spike_mat=None):
    """Build a beveled medieval shield (kite, hex, round, tower) with recessed inner panel & boss."""
    sh_root = make_empty(name, parent=parent, godot_pos=godot_pos)
    sh_root.rotation_euler = (0.0, 0.0, math.radians(-18.0))

    if shape == "round":
        create_lathe(f"{name}_Rim", [(size, -0.035), (size, 0.035), (size * 0.85, 0.045)], rim_mat, parent=sh_root, axis="Z", segs=14)
        create_lathe(f"{name}_Face", [(size * 0.82, -0.02), (size * 0.82, 0.045), (0.04, 0.075)], main_mat, parent=sh_root, axis="Z", segs=14)
        if spikes and spike_mat:
            create_lathe(f"{name}_Boss", [(0.075, 0.05), (0.01, 0.22)], spike_mat, parent=sh_root, axis="Z", segs=8)
    elif shape == "hex":
        create_lathe(f"{name}_Rim", [(size, -0.035), (size, 0.035), (size * 0.86, 0.05)], rim_mat, parent=sh_root, axis="Z", segs=6)
        create_lathe(f"{name}_Face", [(size * 0.80, -0.02), (size * 0.80, 0.055), (0.03, 0.08)], main_mat, parent=sh_root, axis="Z", segs=6)
    elif shape == "tower":
        create_beveled_box(f"{name}_Plate", (size * 1.45, size * 2.05, 0.085), rim_mat, parent=sh_root, bevel=0.022)
        create_beveled_box(f"{name}_Inlay", (size * 1.18, size * 1.78, 0.098), main_mat, parent=sh_root, bevel=0.015)
        if spikes and spike_mat:
            for ox, oy in [(0.0, 0.0), (0.14, 0.20), (-0.14, 0.20), (0.14, -0.20), (-0.14, -0.20)]:
                create_lathe(f"{name}_Sp_{ox}_{oy}", [(0.048, 0.04), (0.008, 0.20)], spike_mat, parent=sh_root, godot_pos=(ox, oy, -0.04), axis="Z", segs=6)
    else:
        # Classic medieval heater / kite shield sculpted via bmesh
        bm = bmesh.new()
        pts = [
            (-size * 0.62, size * 0.78),
            (size * 0.62, size * 0.78),
            (size * 0.60, size * 0.10),
            (size * 0.38, -size * 0.45),
            (0.0, -size * 0.92),
            (-size * 0.38, -size * 0.45),
            (-size * 0.60, size * 0.10),
        ]
        front_v = [bm.verts.new(g2b(px, py, -0.045)) for px, py in pts]
        back_v = [bm.verts.new(g2b(px, py, 0.045)) for px, py in pts]
        bm.faces.new(front_v)
        bm.faces.new(list(reversed(back_v)))
        n = len(pts)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((front_v[i], front_v[j], back_v[j], back_v[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        _finalize_mesh(f"{name}_Body", bm, main_mat, parent=sh_root, bevel=0.018, bevel_segs=1)
        create_beveled_box(f"{name}_Emblem", (size * 0.44, size * 0.62, 0.105), rim_mat, parent=sh_root, godot_pos=(0.0, 0.06, 0.0), bevel=0.015)

    return sh_root


def _merge_leaf_meshes_by_parent_and_material():
    """Apply modifiers and join sibling leaf MESH objects sharing the same (parent, material).
    Preserves every Empty animation pivot intact while slashing draw calls & GLB size by ~60%.
    """
    depsgraph = bpy.context.evaluated_depsgraph_get()
    groups = {}
    for obj in list(bpy.data.objects):
        if obj.type != "MESH" or len(obj.children) > 0:
            continue
        if not obj.data or len(obj.data.materials) != 1:
            continue
        mat = obj.data.materials[0]
        if mat is None:
            continue
        key = (obj.parent.name if obj.parent else "", mat.name)
        groups.setdefault(key, []).append(obj)

    for (pname, mname), objs in groups.items():
        if len(objs) < 2:
            continue
        parent_obj = objs[0].parent
        mat = objs[0].data.materials[0]
        merged_bm = bmesh.new()
        for o in objs:
            eval_o = o.evaluated_get(depsgraph)
            tmp_mesh = eval_o.to_mesh()
            if tmp_mesh is not None and len(tmp_mesh.vertices) > 0:
                sub_bm = bmesh.new()
                sub_bm.from_mesh(tmp_mesh)
                # Transform vertices into parent's local space using o.matrix_local
                bmesh.ops.transform(sub_bm, matrix=o.matrix_local, verts=sub_bm.verts)
                v_map = [merged_bm.verts.new(v.co) for v in sub_bm.verts]
                for f in sub_bm.faces:
                    try:
                        merged_bm.faces.new([v_map[v.index] for v in f.verts])
                    except ValueError:
                        pass
                sub_bm.free()
            eval_o.to_mesh_clear()

        new_mesh = bpy.data.meshes.new(f"{pname or 'Root'}_{mname}")
        merged_bm.normal_update()
        merged_bm.to_mesh(new_mesh)
        merged_bm.free()
        new_mesh.polygons.foreach_set("use_smooth", [True] * len(new_mesh.polygons))
        new_mesh.materials.append(mat)

        new_obj = bpy.data.objects.new(f"{pname or 'Root'}_{mname}", new_mesh)
        bpy.context.collection.objects.link(new_obj)
        if parent_obj is not None:
            new_obj.parent = parent_obj

        for o in objs:
            old_mesh = o.data
            bpy.data.objects.remove(o, do_unlink=True)
            if old_mesh and old_mesh.users == 0:
                bpy.data.meshes.remove(old_mesh)


def export_glb(filepath):
    _merge_leaf_meshes_by_parent_and_material()
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )
