"""Blender 4.0 generator for all 10 sculpted hero GLB models in Pinball Godot.

Run via:
  blender --background --python tools/blender/build_heroes_glb.py

Exports:
  assets/models/heroes/hero_<id>.glb  (for hook, ring, chain, nail, arc, well, mirror, quake, gale, prism)

Node hierarchy inside every GLB (Y-up, +X forward, -Z left, +Z right):
  MountRoot
    ├── NeckPivot
    ├── TailPivot
    ├── LegFL / LegFR / LegHL / LegHR
    ├── WingL / WingR          (chain Griffin, gale Wind Steed)
    └── RiderRoot
        ├── CapePivot          (all caped/scarfed heroes)
        └── OrnamentSpin       (ring, gale, prism)
  WeaponRoot                   (sibling at origin; Knight3D reparents to _lance_pivot)
"""

import os
import sys
import math
import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from mesh_kit import (
    clear_scene,
    make_mat,
    make_empty,
    create_loft_tube,
    create_lathe,
    create_beveled_box,
    create_sphere,
    create_draped_cape,
    create_feathered_wing,
    create_shield,
    export_glb,
)

REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "models", "heroes")


HERO_SPECS = {
    "hook":   {"accent": (0.95, 0.72, 0.22), "tip_dist": 2.24, "seat_y": 1.18},
    "ring":   {"accent": (0.24, 0.84, 1.00), "tip_dist": 2.02, "seat_y": 1.16},
    "chain":  {"accent": (0.36, 0.94, 0.56), "tip_dist": 2.02, "seat_y": 1.16},
    "nail":   {"accent": (0.82, 0.56, 0.30), "tip_dist": 2.24, "seat_y": 1.04},
    "arc":    {"accent": (0.68, 0.44, 1.00), "tip_dist": 2.24, "seat_y": 1.02},
    "well":   {"accent": (0.88, 0.72, 0.34), "tip_dist": 2.24, "seat_y": 1.14},
    "mirror": {"accent": (0.68, 0.92, 1.00), "tip_dist": 2.02, "seat_y": 1.18},
    "quake":  {"accent": (0.96, 0.44, 0.16), "tip_dist": 2.24, "seat_y": 1.18},
    "gale":   {"accent": (0.28, 0.92, 0.78), "tip_dist": 2.24, "seat_y": 1.16},
    "prism":  {"accent": (0.84, 0.42, 0.98), "tip_dist": 2.02, "seat_y": 1.05},
}


def _build_leg(name, parent, pos, upper_mat, foot_mat, r_top, length, foot_kind="hoof", armor_mat=None, fetlock_mat=None):
    piv = make_empty(name, parent=parent, godot_pos=pos)
    # Anatomically contoured upper thigh -> knee -> slender cannon bone -> fetlock
    stations = [
        ((0.0, 0.04, 0.0), r_top * 1.16, r_top * 1.24),
        ((0.02, -length * 0.28, 0.0), r_top * 0.95, r_top * 1.02),
        ((0.03, -length * 0.52, 0.0), r_top * 0.74, r_top * 0.76),
        ((0.0, -length * 0.78, 0.0), r_top * 0.66, r_top * 0.68),
        ((0.01, -length * 0.90, 0.0), r_top * 0.78, r_top * 0.78),
    ]
    create_loft_tube(f"{name}_Mesh", stations, upper_mat, parent=piv, segs=12, subsurf=1)

    if armor_mat is not None:
        create_lathe(
            f"{name}_Greave",
            [(r_top * 0.96, -length * 0.44), (r_top * 0.88, -length * 0.76), (r_top * 0.94, -length * 0.78)],
            armor_mat,
            parent=piv,
            segs=12,
        )

    if fetlock_mat is not None:
        create_lathe(
            f"{name}_Fetlock",
            [(r_top * 0.72, -length * 0.72), (r_top * 1.24, -length * 0.86), (r_top * 1.05, -length * 0.90)],
            fetlock_mat,
            parent=piv,
            segs=10,
        )

    if foot_kind == "paw":
        create_sphere(f"{name}_Paw", r_top * 1.18, foot_mat, parent=piv, godot_pos=(0.05, -length * 0.93, 0.0), scale_godot=(1.32, 0.62, 1.06), segs=12, rings=8)
    elif foot_kind == "talon":
        create_lathe(f"{name}_Shank", [(r_top * 0.66, -length * 0.50), (r_top * 0.58, -length * 0.88)], foot_mat, parent=piv, segs=10)
        for ang in (-26.0, 0.0, 26.0):
            rad = math.radians(ang)
            t_st = [
                ((0.0, -length * 0.90, 0.0), 0.036, 0.032),
                ((0.10 * math.cos(rad), -length * 0.94, 0.10 * math.sin(rad)), 0.026, 0.024),
                ((0.18 * math.cos(rad), -length * 0.98, 0.18 * math.sin(rad)), 0.008, 0.008),
            ]
            create_loft_tube(f"{name}_Claw_{int(ang)}", t_st, foot_mat, parent=piv, segs=6, subsurf=0)
    elif foot_kind == "rhino":
        create_lathe(f"{name}_Foot", [(r_top * 0.96, -length * 0.82), (r_top * 1.18, -length * 0.97)], foot_mat, parent=piv, segs=12)
        toe_mat = make_mat("Mat_RhinoToe", (0.80, 0.76, 0.66), rough=0.45, metal=0.1)
        for dz in (-0.075, 0.0, 0.075):
            create_sphere(f"{name}_Toe_{dz}", 0.044, toe_mat, parent=piv, godot_pos=(r_top * 0.95, -length * 0.95, dz), segs=8, rings=6)
    else:
        create_lathe(f"{name}_Hoof", [(r_top * 0.78, -length * 0.86), (r_top * 1.08, -length * 0.98)], foot_mat, parent=piv, segs=12)
    return piv


def _add_eyes(parent, prefix, x, y, z_spread, r, eye_mat):
    for s in (-1.0, 1.0):
        create_sphere(f"{prefix}_Eye_{int(s)}", r, eye_mat, parent=parent, godot_pos=(x, y, s * z_spread), segs=10, rings=8)


def _build_saddle(mount_root, seat_y, half_w, barding_mat, leather_mat, gold_mat, full_caparison=True):
    # Draped contoured cloth saddlecloth
    if full_caparison:
        for s in (-1.0, 1.0):
            drape_st = [
                ((-0.56, seat_y - 0.04, s * half_w * 0.55), 0.04, 0.04),
                ((-0.04, seat_y - 0.04, s * half_w * 0.95), 0.05, 0.06),
                ((0.48, seat_y - 0.04, s * half_w * 0.55), 0.04, 0.04),
            ]
            create_beveled_box(f"Caparison_{int(s)}", (1.06, 0.44, 0.07), barding_mat, parent=mount_root, godot_pos=(-0.04, seat_y - 0.30, s * half_w), bevel=0.02, subsurf=1)
            create_beveled_box(f"CapTrim_{int(s)}", (1.10, 0.055, 0.085), gold_mat, parent=mount_root, godot_pos=(-0.04, seat_y - 0.50, s * half_w), bevel=0.012)
        create_beveled_box("CapTop", (1.06, 0.08, half_w * 2.02), barding_mat, parent=mount_root, godot_pos=(-0.04, seat_y - 0.08, 0.0), bevel=0.025, subsurf=1)
    else:
        create_beveled_box("Blanket", (0.72, 0.24, half_w * 2.02), barding_mat, parent=mount_root, godot_pos=(-0.04, seat_y - 0.16, 0.0), bevel=0.03, subsurf=1)
        create_beveled_box("BlanketTrim", (0.75, 0.045, half_w * 2.06), gold_mat, parent=mount_root, godot_pos=(-0.04, seat_y - 0.26, 0.0), bevel=0.01)

    # Sculpted leather high-cantle medieval saddle + pommel + stirrups
    create_beveled_box("SaddleSeat", (0.50, 0.11, half_w * 1.46), leather_mat, parent=mount_root, godot_pos=(-0.05, seat_y - 0.02, 0.0), bevel=0.025, subsurf=1)
    create_beveled_box("SaddlePommel", (0.13, 0.20, half_w * 1.32), leather_mat, parent=mount_root, godot_pos=(0.18, seat_y + 0.05, 0.0), rot_deg_godot=(0.0, 0.0, -16.0), bevel=0.025, subsurf=1)
    create_beveled_box("SaddleCantle", (0.14, 0.24, half_w * 1.38), leather_mat, parent=mount_root, godot_pos=(-0.29, seat_y + 0.07, 0.0), rot_deg_godot=(0.0, 0.0, 18.0), bevel=0.025, subsurf=1)
    for s in (-1.0, 1.0):
        create_beveled_box(f"StirrupStrap_{int(s)}", (0.045, 0.30, 0.03), leather_mat, parent=mount_root, godot_pos=(-0.02, seat_y - 0.22, s * (half_w + 0.05)), bevel=0.008)
        create_lathe(f"StirrupIron_{int(s)}", [(0.055, -0.02), (0.055, 0.02)], gold_mat, parent=mount_root, godot_pos=(-0.02, seat_y - 0.39, s * (half_w + 0.05)), axis="Z", segs=10)


def _build_mount(mount_root, hero_id, mats):
    barding = mats["barding"]
    armor = mats["armor"]
    gold = mats["gold"]
    leather = mats["leather"]
    dark_eye = mats["dark_eye"]
    seat_y = HERO_SPECS[hero_id]["seat_y"]

    if hero_id == "ring":
        # === SILVER FROST STAG ===
        coat = make_mat("Mat_Coat", (0.68, 0.76, 0.86), rough=0.66, metal=0.04)
        ruff = make_mat("Mat_FurRuff", (0.92, 0.96, 1.0), rough=0.76, metal=0.02)
        antler = make_mat("Mat_HornGold", (0.88, 0.70, 0.30), rough=0.28, metal=0.76, emit_rgba=(0.75, 0.58, 0.20), emit_strength=0.22)
        hoof = make_mat("Mat_Hoof", (0.20, 0.19, 0.22), rough=0.52, metal=0.14)
        cyan_eye = make_mat("Mat_EyeGlow", (0.55, 0.96, 1.0), rough=0.1, emit_rgba=(0.45, 0.94, 1.0), emit_strength=1.8)

        # Slender deer barrel with deep chest & tapered waist
        body_st = [
            ((-0.68, 0.88, 0.0), 0.22, 0.20),
            ((-0.44, 0.89, 0.0), 0.32, 0.29),
            ((-0.05, 0.85, 0.0), 0.28, 0.26),
            ((0.36, 0.88, 0.0), 0.34, 0.31),
            ((0.62, 0.90, 0.0), 0.24, 0.22),
        ]
        create_loft_tube("StagBody", body_st, coat, parent=mount_root, segs=16, subsurf=1)
        create_sphere("StagRuff", 0.34, ruff, parent=mount_root, godot_pos=(0.42, 0.88, 0.0), scale_godot=(0.95, 1.08, 0.92))
        _build_saddle(mount_root, seat_y, 0.34, barding, leather, gold, full_caparison=False)

        neck = make_empty("NeckPivot", parent=mount_root, godot_pos=(0.46, 0.96, 0.0))
        neck_st = [
            ((0.0, 0.0, 0.0), 0.22, 0.20),
            ((0.12, 0.26, 0.0), 0.16, 0.14),
            ((0.24, 0.52, 0.0), 0.14, 0.13),
        ]
        create_loft_tube("StagNeck", neck_st, coat, parent=neck, segs=14, subsurf=1)
        create_sphere("NeckRuff", 0.22, ruff, parent=neck, godot_pos=(0.08, 0.16, 0.0), scale_godot=(1.1, 1.3, 0.95))
        head_st = [
            ((0.18, 0.56, 0.0), 0.13, 0.12),
            ((0.38, 0.55, 0.0), 0.11, 0.10),
            ((0.58, 0.50, 0.0), 0.068, 0.064),
        ]
        create_loft_tube("StagHead", head_st, coat, parent=neck, segs=12, subsurf=1)
        create_sphere("StagNose", 0.055, hoof, parent=neck, godot_pos=(0.61, 0.49, 0.0))
        _add_eyes(neck, "Stag", 0.42, 0.60, 0.10, 0.036, cyan_eye)
        for s in (-1.0, 1.0):
            # Pointed deer ears
            ear_st = [((0.22, 0.65, s * 0.10), 0.042, 0.025), ((0.18, 0.76, s * 0.22), 0.048, 0.02), ((0.16, 0.84, s * 0.30), 0.012, 0.01)]
            create_loft_tube(f"Ear_{int(s)}", ear_st, coat, parent=neck, segs=8, subsurf=0)
            # Sweeping multi-branched Golden Antlers!
            main_a = [
                ((0.26, 0.66, s * 0.08), 0.036, 0.036),
                ((0.22, 0.88, s * 0.20), 0.030, 0.030),
                ((0.14, 1.12, s * 0.34), 0.024, 0.024),
                ((0.18, 1.38, s * 0.38), 0.014, 0.014),
                ((0.28, 1.52, s * 0.34), 0.006, 0.006),
            ]
            create_loft_tube(f"AntlerMain_{int(s)}", main_a, antler, parent=neck, segs=8, subsurf=1)
            tine1 = [((0.24, 0.84, s * 0.18), 0.024, 0.024), ((0.38, 0.96, s * 0.24), 0.016, 0.016), ((0.46, 1.10, s * 0.22), 0.006, 0.006)]
            create_loft_tube(f"AntlerTine1_{int(s)}", tine1, antler, parent=neck, segs=7, subsurf=0)
            tine2 = [((0.15, 1.10, s * 0.33), 0.020, 0.020), ((0.06, 1.28, s * 0.44), 0.012, 0.012), ((0.02, 1.44, s * 0.48), 0.005, 0.005)]
            create_loft_tube(f"AntlerTine2_{int(s)}", tine2, antler, parent=neck, segs=7, subsurf=0)

        tail = make_empty("TailPivot", parent=mount_root, godot_pos=(-0.70, 0.94, 0.0))
        create_loft_tube("StagTail", [((0.0, 0.0, 0.0), 0.06, 0.06), ((-0.14, -0.06, 0.0), 0.075, 0.07), ((-0.22, -0.14, 0.0), 0.02, 0.02)], ruff, parent=tail, segs=10, subsurf=1)

        _build_leg("LegFL", mount_root, (0.42, 0.68, -0.20), coat, hoof, 0.072, 0.68)
        _build_leg("LegFR", mount_root, (0.42, 0.68, 0.20), coat, hoof, 0.072, 0.68)
        _build_leg("LegHL", mount_root, (-0.44, 0.68, -0.20), coat, hoof, 0.076, 0.68)
        _build_leg("LegHR", mount_root, (-0.44, 0.68, 0.20), coat, hoof, 0.076, 0.68)

    elif hero_id == "chain":
        # === WINGED GOLDEN GRIFFIN ===
        lion = make_mat("Mat_Coat", (0.86, 0.66, 0.28), rough=0.64, metal=0.06)
        feather = make_mat("Mat_Feather", (0.96, 0.94, 0.87), rough=0.70, metal=0.02)
        gold_tip = make_mat("Mat_GoldFeather", (0.92, 0.74, 0.28), rough=0.40, metal=0.28)
        beak = make_mat("Mat_BeakGold", (0.98, 0.72, 0.14), rough=0.28, metal=0.35)

        body_st = [
            ((-0.70, 0.82, 0.0), 0.24, 0.22),
            ((-0.44, 0.84, 0.0), 0.34, 0.30),
            ((-0.06, 0.80, 0.0), 0.32, 0.29),
            ((0.36, 0.86, 0.0), 0.39, 0.36),
            ((0.60, 0.88, 0.0), 0.28, 0.26),
        ]
        create_loft_tube("GriffinBody", body_st, lion, parent=mount_root, segs=16, subsurf=1)
        create_sphere("EagleBreast", 0.40, feather, parent=mount_root, godot_pos=(0.35, 0.86, 0.0), scale_godot=(1.08, 1.06, 0.96))
        _build_saddle(mount_root, seat_y, 0.37, barding, leather, gold, full_caparison=False)

        neck = make_empty("NeckPivot", parent=mount_root, godot_pos=(0.46, 0.94, 0.0))
        create_loft_tube("EagleNeck", [((0.0, 0.0, 0.0), 0.25, 0.23), ((0.14, 0.24, 0.0), 0.20, 0.18), ((0.28, 0.48, 0.0), 0.21, 0.19)], feather, parent=neck, segs=14, subsurf=1)
        create_sphere("EagleHead", 0.22, feather, parent=neck, godot_pos=(0.31, 0.50, 0.0), scale_godot=(1.18, 0.98, 0.96))
        # Curved hooked raptor beak!
        beak_st = [((0.46, 0.50, 0.0), 0.095, 0.08), ((0.62, 0.48, 0.0), 0.06, 0.052), ((0.72, 0.40, 0.0), 0.025, 0.022), ((0.70, 0.33, 0.0), 0.008, 0.008)]
        create_loft_tube("EagleBeak", beak_st, beak, parent=neck, segs=10, subsurf=1)
        for s in (-1.0, 1.0):
            tuft = [((0.20, 0.58, s * 0.12), 0.048, 0.03), ((0.06, 0.70, s * 0.18), 0.032, 0.02), ((-0.04, 0.78, s * 0.22), 0.008, 0.008)]
            create_loft_tube(f"EarTuft_{int(s)}", tuft, feather, parent=neck, segs=7, subsurf=0)
        _add_eyes(neck, "Griffin", 0.42, 0.54, 0.13, 0.042, beak)

        # Articulated sculpted multi-feather Wings!
        wing_l = make_empty("WingL", parent=mount_root, godot_pos=(0.16, 1.06, -0.32))
        wing_r = make_empty("WingR", parent=mount_root, godot_pos=(0.16, 1.06, 0.32))
        create_feathered_wing("WingL", -1.0, feather, gold_tip, parent=wing_l, span=0.98, feather_count=6)
        create_feathered_wing("WingR", 1.0, feather, gold_tip, parent=wing_r, span=0.98, feather_count=6)

        tail = make_empty("TailPivot", parent=mount_root, godot_pos=(-0.74, 0.84, 0.0))
        create_loft_tube("LionTail", [((0.0, 0.0, 0.0), 0.055, 0.055), ((-0.24, -0.14, 0.0), 0.046, 0.046), ((-0.46, -0.26, 0.0), 0.042, 0.042), ((-0.58, -0.20, 0.0), 0.095, 0.088), ((-0.68, -0.14, 0.0), 0.02, 0.02)], lion, parent=tail, segs=10, subsurf=1)

        _build_leg("LegFL", mount_root, (0.42, 0.64, -0.24), feather, beak, 0.088, 0.64, "talon")
        _build_leg("LegFR", mount_root, (0.42, 0.64, 0.24), feather, beak, 0.088, 0.64, "talon")
        _build_leg("LegHL", mount_root, (-0.46, 0.64, -0.24), lion, lion, 0.092, 0.64, "paw")
        _build_leg("LegHR", mount_root, (-0.46, 0.64, 0.24), lion, lion, 0.092, 0.64, "paw")

    elif hero_id == "nail":
        # === ARMORED IRON WAR BOAR ===
        coat = make_mat("Mat_Coat", (0.24, 0.22, 0.23), rough=0.78, metal=0.06)
        dark_iron = make_mat("Mat_ArmorIron", (0.30, 0.32, 0.37), rough=0.34, metal=0.86)
        snout_m = make_mat("Mat_Snout", (0.84, 0.56, 0.56), rough=0.58, metal=0.04)
        tusk_m = make_mat("Mat_HornIvory", (0.96, 0.93, 0.84), rough=0.26, metal=0.14)
        bristle = make_mat("Mat_FurMane", (0.14, 0.13, 0.15), rough=0.88)
        amber_eye = make_mat("Mat_EyeGlow", (1.0, 0.66, 0.16), rough=0.15, emit_rgba=(1.0, 0.50, 0.08), emit_strength=1.4)

        # Low barrel-chested boar torso
        body_st = [
            ((-0.72, 0.68, 0.0), 0.26, 0.28),
            ((-0.44, 0.68, 0.0), 0.42, 0.45),
            ((0.02, 0.66, 0.0), 0.46, 0.50),
            ((0.46, 0.70, 0.0), 0.44, 0.46),
            ((0.68, 0.72, 0.0), 0.30, 0.32),
        ]
        create_loft_tube("BoarBody", body_st, coat, parent=mount_root, segs=16, subsurf=1)
        # Bristled dorsal crest ridge
        create_loft_tube("BoarMane", [((-0.36, 1.06, 0.0), 0.08, 0.06), ((0.14, 1.18, 0.0), 0.12, 0.08), ((0.54, 1.12, 0.0), 0.08, 0.06)], bristle, parent=mount_root, segs=8, subsurf=1)
        # Beveled heavy dark-iron armor barding plates
        create_beveled_box("BoarBackPlate", (0.90, 0.34, 1.02), dark_iron, parent=mount_root, godot_pos=(-0.06, 0.78, 0.0), bevel=0.03, subsurf=1)
        for s in (-1.0, 1.0):
            create_sphere(f"BoarShld_{int(s)}", 0.30, dark_iron, parent=mount_root, godot_pos=(0.40, 0.72, s * 0.40), scale_godot=(1.08, 1.04, 0.52))
        _build_saddle(mount_root, seat_y, 0.44, barding, leather, dark_iron, full_caparison=False)

        neck = make_empty("NeckPivot", parent=mount_root, godot_pos=(0.56, 0.72, 0.0))
        create_loft_tube("BoarHead", [((0.0, 0.04, 0.0), 0.34, 0.34), ((0.26, 0.0, 0.0), 0.28, 0.28), ((0.52, -0.07, 0.0), 0.16, 0.16), ((0.64, -0.10, 0.0), 0.13, 0.13)], coat, parent=neck, segs=14, subsurf=1)
        create_beveled_box("BoarHelm", (0.36, 0.24, 0.44), dark_iron, parent=neck, godot_pos=(0.16, 0.14, 0.0), rot_deg_godot=(0.0, 0.0, -18.0), bevel=0.025, subsurf=1)
        create_lathe("PigSnout", [(0.135, 0.0), (0.135, 0.06)], snout_m, parent=neck, godot_pos=(0.60, -0.10, 0.0), axis="X", segs=14)
        # Dramatic curved ivory tusks!
        for s in (-1.0, 1.0):
            tusk_st = [
                ((0.36, -0.14, s * 0.16), 0.058, 0.058),
                ((0.50, -0.12, s * 0.28), 0.048, 0.048),
                ((0.58, 0.04, s * 0.33), 0.036, 0.036),
                ((0.54, 0.24, s * 0.30), 0.016, 0.016),
                ((0.48, 0.34, s * 0.26), 0.006, 0.006),
            ]
            create_loft_tube(f"BoarTusk_{int(s)}", tusk_st, tusk_m, parent=neck, segs=10, subsurf=1)
            ear = [((0.08, 0.22, s * 0.20), 0.06, 0.03), ((0.06, 0.36, s * 0.28), 0.04, 0.02), ((0.05, 0.44, s * 0.32), 0.01, 0.01)]
            create_loft_tube(f"BoarEar_{int(s)}", ear, coat, parent=neck, segs=7, subsurf=0)
        _add_eyes(neck, "Boar", 0.32, 0.14, 0.22, 0.044, amber_eye)

        tail = make_empty("TailPivot", parent=mount_root, godot_pos=(-0.74, 0.72, 0.0))
        create_loft_tube("BoarTail", [((0.0, 0.0, 0.0), 0.045, 0.045), ((-0.14, -0.10, 0.0), 0.036, 0.036), ((-0.22, -0.22, 0.0), 0.06, 0.05)], coat, parent=tail, segs=8, subsurf=1)

        _build_leg("LegFL", mount_root, (0.44, 0.48, -0.28), coat, dark_iron, 0.095, 0.48, "hoof", dark_iron)
        _build_leg("LegFR", mount_root, (0.44, 0.48, 0.28), coat, dark_iron, 0.095, 0.48, "hoof", dark_iron)
        _build_leg("LegHL", mount_root, (-0.46, 0.48, -0.28), coat, dark_iron, 0.098, 0.48, "hoof", dark_iron)
        _build_leg("LegHR", mount_root, (-0.46, 0.48, 0.28), coat, dark_iron, 0.098, 0.48, "hoof", dark_iron)

    elif hero_id == "arc":
        # === SHADOW BLACK PANTHER ===
        coat = make_mat("Mat_Coat", (0.14, 0.15, 0.22), rough=0.40, metal=0.14)
        gold_eye = make_mat("Mat_EyeGlow", (1.0, 0.86, 0.18), rough=0.1, emit_rgba=(1.0, 0.80, 0.12), emit_strength=1.9)

        # Sleek supple feline body with narrow waist & muscular shoulders
        body_st = [
            ((-0.72, 0.74, 0.0), 0.21, 0.20),
            ((-0.46, 0.76, 0.0), 0.30, 0.27),
            ((-0.08, 0.70, 0.0), 0.25, 0.23),
            ((0.38, 0.77, 0.0), 0.33, 0.30),
            ((0.64, 0.79, 0.0), 0.24, 0.22),
        ]
        create_loft_tube("PantherBody", body_st, coat, parent=mount_root, segs=16, subsurf=1)
        create_lathe("ChestHarness", [(0.34, -0.045), (0.34, 0.045)], barding, parent=mount_root, godot_pos=(0.42, 0.77, 0.0), axis="X", segs=18)
        create_sphere("ChestRing", 0.072, gold, parent=mount_root, godot_pos=(0.72, 0.72, 0.0))
        _build_saddle(mount_root, seat_y, 0.31, barding, barding, gold, full_caparison=False)

        neck = make_empty("NeckPivot", parent=mount_root, godot_pos=(0.56, 0.84, 0.0))
        create_loft_tube("PantherHead", [((0.0, 0.0, 0.0), 0.20, 0.18), ((0.20, 0.20, 0.0), 0.21, 0.21), ((0.44, 0.24, 0.0), 0.14, 0.14), ((0.56, 0.20, 0.0), 0.095, 0.10)], coat, parent=neck, segs=14, subsurf=1)
        for s in (-1.0, 1.0):
            create_sphere(f"PantherEar_{int(s)}", 0.068, coat, parent=neck, godot_pos=(0.20, 0.42, s * 0.14), scale_godot=(0.68, 1.12, 0.82))
        _add_eyes(neck, "Panther", 0.44, 0.30, 0.105, 0.040, gold_eye)

        # Long graceful S-curved panther tail!
        tail = make_empty("TailPivot", parent=mount_root, godot_pos=(-0.74, 0.78, 0.0))
        tail_st = [
            ((0.0, 0.0, 0.0), 0.056, 0.056),
            ((-0.24, -0.14, 0.0), 0.048, 0.048),
            ((-0.52, -0.22, 0.0), 0.044, 0.044),
            ((-0.76, -0.10, 0.0), 0.040, 0.040),
            ((-0.88, 0.14, 0.0), 0.032, 0.032),
        ]
        create_loft_tube("PantherTail", tail_st, coat, parent=tail, segs=10, subsurf=1)

        _build_leg("LegFL", mount_root, (0.46, 0.58, -0.20), coat, coat, 0.078, 0.58, "paw")
        _build_leg("LegFR", mount_root, (0.46, 0.58, 0.20), coat, coat, 0.078, 0.58, "paw")
        _build_leg("LegHL", mount_root, (-0.48, 0.58, -0.20), coat, coat, 0.082, 0.58, "paw")
        _build_leg("LegHR", mount_root, (-0.48, 0.58, 0.20), coat, coat, 0.082, 0.58, "paw")

    elif hero_id == "well":
        # === GIANT BIGHORN RAM (True 3D Helical Spiral Horns!) ===
        coat = make_mat("Mat_Coat", (0.52, 0.35, 0.23), rough=0.82, metal=0.02)
        fleece = make_mat("Mat_FurFleece", (0.42, 0.27, 0.17), rough=0.88)
        muzzle = make_mat("Mat_FurMuzzle", (0.85, 0.75, 0.62), rough=0.74)
        horn = make_mat("Mat_HornRam", (0.84, 0.74, 0.50), rough=0.42, metal=0.18)
        hoof = make_mat("Mat_Hoof", (0.20, 0.15, 0.12), rough=0.58, metal=0.12)

        body_st = [
            ((-0.68, 0.80, 0.0), 0.26, 0.26),
            ((-0.40, 0.82, 0.0), 0.37, 0.36),
            ((0.02, 0.80, 0.0), 0.38, 0.37),
            ((0.40, 0.84, 0.0), 0.42, 0.40),
            ((0.62, 0.85, 0.0), 0.28, 0.28),
        ]
        create_loft_tube("RamBody", body_st, coat, parent=mount_root, segs=16, subsurf=1)
        create_sphere("RamFleece", 0.42, fleece, parent=mount_root, godot_pos=(0.38, 0.82, 0.0), scale_godot=(1.0, 1.12, 1.0))
        _build_saddle(mount_root, seat_y, 0.38, barding, leather, gold, full_caparison=False)

        neck = make_empty("NeckPivot", parent=mount_root, godot_pos=(0.48, 0.92, 0.0))
        create_loft_tube("RamNeckHead", [((0.0, 0.0, 0.0), 0.24, 0.24), ((0.18, 0.24, 0.0), 0.20, 0.20), ((0.38, 0.38, 0.0), 0.17, 0.15), ((0.58, 0.32, 0.0), 0.11, 0.11)], coat, parent=neck, segs=14, subsurf=1)
        create_sphere("RamMuzzle", 0.115, muzzle, parent=neck, godot_pos=(0.58, 0.31, 0.0), scale_godot=(1.05, 0.86, 0.96))
        _add_eyes(neck, "Ram", 0.42, 0.42, 0.135, 0.038, dark_eye)
        # Iconic sweeping 3D Spiral Bighorn Horns!
        for s in (-1.0, 1.0):
            h_pts = []
            steps = 12
            for k in range(steps):
                t = k / float(steps - 1)
                ang = -0.35 + t * math.pi * 1.65
                rad_curl = 0.22 - t * 0.03
                hx = 0.24 + math.cos(ang) * rad_curl
                hy = 0.54 + math.sin(ang) * rad_curl
                hz = s * (0.14 + t * 0.24)
                rr = 0.088 * (1.0 - 0.78 * t)
                h_pts.append(((hx, hy, hz), rr, rr))
            create_loft_tube(f"RamHorn_{int(s)}", h_pts, horn, parent=neck, segs=10, subsurf=1)

        tail = make_empty("TailPivot", parent=mount_root, godot_pos=(-0.70, 0.86, 0.0))
        create_loft_tube("RamTail", [((0.0, 0.0, 0.0), 0.065, 0.065), ((-0.16, -0.10, 0.0), 0.04, 0.04)], fleece, parent=tail, segs=8, subsurf=1)

        _build_leg("LegFL", mount_root, (0.44, 0.60, -0.23), coat, hoof, 0.085, 0.60)
        _build_leg("LegFR", mount_root, (0.44, 0.60, 0.23), coat, hoof, 0.085, 0.60)
        _build_leg("LegHL", mount_root, (-0.46, 0.60, -0.23), coat, hoof, 0.088, 0.60)
        _build_leg("LegHR", mount_root, (-0.46, 0.60, 0.23), coat, hoof, 0.088, 0.60)

    elif hero_id == "mirror":
        # === CRYSTAL UNICORN (Twisted Glowing Crystal Horn + Diamond Barding) ===
        coat = make_mat("Mat_Coat", (0.95, 0.98, 1.0), rough=0.36, metal=0.14)
        crystal = make_mat("Mat_CrystalArmor", (0.76, 0.94, 1.0), rough=0.12, metal=0.88, emit_rgba=(0.48, 0.88, 1.0), emit_strength=0.48)
        horn_glow = make_mat("Mat_HornGlow", (0.68, 0.98, 1.0), rough=0.10, metal=0.45, emit_rgba=(0.48, 0.96, 1.0), emit_strength=2.2)
        mane = make_mat("Mat_HairSilver", (0.84, 0.92, 0.99), rough=0.42, metal=0.22)
        hoof = make_mat("Mat_MetalHoof", (0.66, 0.74, 0.84), rough=0.24, metal=0.85)

        body_st = [
            ((-0.72, 0.85, 0.0), 0.26, 0.25),
            ((-0.44, 0.87, 0.0), 0.37, 0.35),
            ((-0.02, 0.83, 0.0), 0.34, 0.32),
            ((0.40, 0.87, 0.0), 0.38, 0.36),
            ((0.66, 0.88, 0.0), 0.26, 0.25),
        ]
        create_loft_tube("UnicornBody", body_st, coat, parent=mount_root, segs=16, subsurf=1)
        create_beveled_box("CrystalBreast", (0.34, 0.34, 0.66), crystal, parent=mount_root, godot_pos=(0.64, 0.82, 0.0), rot_deg_godot=(0.0, 0.0, 32.0), bevel=0.03)
        _build_saddle(mount_root, seat_y, 0.38, barding, crystal, mane, full_caparison=True)

        neck = make_empty("NeckPivot", parent=mount_root, godot_pos=(0.52, 0.96, 0.0))
        create_loft_tube("UnicornNeck", [((0.0, 0.0, 0.0), 0.24, 0.21), ((0.14, 0.28, 0.0), 0.19, 0.17), ((0.26, 0.50, 0.0), 0.17, 0.15)], coat, parent=neck, segs=14, subsurf=1)
        create_loft_tube("UnicornHead", [((0.20, 0.54, 0.0), 0.15, 0.14), ((0.44, 0.48, 0.0), 0.12, 0.11), ((0.64, 0.40, 0.0), 0.08, 0.08)], coat, parent=neck, segs=12, subsurf=1)
        for ci in range(4):
            create_beveled_box(f"Crinet_{ci}", (0.14, 0.13, 0.22), crystal, parent=neck, godot_pos=(0.02 + ci * 0.065, 0.14 + ci * 0.13, 0.0), rot_deg_godot=(0.0, 0.0, -28.0), bevel=0.018)
        for s in (-1.0, 1.0):
            create_loft_tube(f"UniEar_{int(s)}", [((0.24, 0.62, s * 0.09), 0.04, 0.025), ((0.22, 0.78, s * 0.12), 0.012, 0.01)], coat, parent=neck, segs=7, subsurf=0)
        _add_eyes(neck, "Uni", 0.44, 0.52, 0.115, 0.038, horn_glow)
        # Twisted Glowing Crystal Unicorn Horn!
        horn_st = [((0.40 + k * 0.055, 0.62 + k * 0.095, 0.0), 0.066 * (1.0 - k * 0.16), 0.066 * (1.0 - k * 0.16)) for k in range(6)]
        create_loft_tube("UnicornHorn", horn_st, horn_glow, parent=neck, segs=8, subsurf=1, twist_rad=math.pi * 2.5)

        tail = make_empty("TailPivot", parent=mount_root, godot_pos=(-0.74, 0.92, 0.0))
        create_loft_tube("UniTail", [((0.0, 0.0, 0.0), 0.09, 0.08), ((-0.16, -0.18, 0.0), 0.13, 0.12), ((-0.32, -0.44, 0.0), 0.11, 0.10), ((-0.42, -0.62, 0.0), 0.03, 0.03)], mane, parent=tail, segs=12, subsurf=1)

        _build_leg("LegFL", mount_root, (0.46, 0.64, -0.22), coat, hoof, 0.082, 0.64)
        _build_leg("LegFR", mount_root, (0.46, 0.64, 0.22), coat, hoof, 0.082, 0.64)
        _build_leg("LegHL", mount_root, (-0.48, 0.64, -0.22), coat, hoof, 0.085, 0.64)
        _build_leg("LegHR", mount_root, (-0.48, 0.64, 0.22), coat, hoof, 0.085, 0.64)

    elif hero_id == "quake":
        # === BRONZE ARMORED WAR RHINO ===
        coat = make_mat("Mat_Coat", (0.50, 0.49, 0.47), rough=0.78, metal=0.06)
        bronze = make_mat("Mat_ArmorBronze", (0.80, 0.55, 0.24), rough=0.32, metal=0.82)
        horn_glow = make_mat("Mat_HornGlow", (1.0, 0.74, 0.18), rough=0.16, metal=0.35, emit_rgba=(1.0, 0.56, 0.10), emit_strength=2.1)

        # Massive hulking rhino body
        body_st = [
            ((-0.78, 0.74, 0.0), 0.30, 0.32),
            ((-0.48, 0.76, 0.0), 0.47, 0.50),
            ((0.02, 0.74, 0.0), 0.50, 0.54),
            ((0.46, 0.78, 0.0), 0.52, 0.54),
            ((0.72, 0.80, 0.0), 0.36, 0.38),
        ]
        create_loft_tube("RhinoBody", body_st, coat, parent=mount_root, segs=16, subsurf=1)
        create_beveled_box("RhinoArmor", (1.12, 0.44, 1.08), bronze, parent=mount_root, godot_pos=(-0.02, 0.84, 0.0), bevel=0.035, subsurf=1)
        for s in (-1.0, 1.0):
            create_sphere(f"RhinoShld_{int(s)}", 0.35, bronze, parent=mount_root, godot_pos=(0.42, 0.78, s * 0.44), scale_godot=(1.08, 1.02, 0.54))
            create_sphere(f"RhinoRump_{int(s)}", 0.30, bronze, parent=mount_root, godot_pos=(-0.48, 0.82, s * 0.40), scale_godot=(1.02, 0.96, 0.52))
        _build_saddle(mount_root, seat_y, 0.46, barding, leather, bronze, full_caparison=False)

        neck = make_empty("NeckPivot", parent=mount_root, godot_pos=(0.62, 0.82, 0.0))
        create_loft_tube("RhinoHead", [((0.0, 0.06, 0.0), 0.36, 0.36), ((0.28, 0.02, 0.0), 0.28, 0.28), ((0.56, -0.04, 0.0), 0.20, 0.22)], coat, parent=neck, segs=14, subsurf=1)
        create_beveled_box("RhinoMask", (0.46, 0.30, 0.52), bronze, parent=neck, godot_pos=(0.18, 0.14, 0.0), rot_deg_godot=(0.0, 0.0, -14.0), bevel=0.03, subsurf=1)
        _add_eyes(neck, "Rhino", 0.30, 0.12, 0.25, 0.044, dark_eye)
        # Curved Glowing Molten-Gold Twin Rhino Horns!
        f_horn = [((0.46, 0.08, 0.0), 0.125, 0.115), ((0.58, 0.32, 0.0), 0.085, 0.078), ((0.64, 0.56, 0.0), 0.042, 0.04), ((0.62, 0.74, 0.0), 0.012, 0.012)]
        create_loft_tube("RhinoFrontHorn", f_horn, horn_glow, parent=neck, segs=12, subsurf=1)
        r_horn = [((0.30, 0.16, 0.0), 0.082, 0.076), ((0.34, 0.34, 0.0), 0.042, 0.040), ((0.35, 0.46, 0.0), 0.012, 0.012)]
        create_loft_tube("RhinoRearHorn", r_horn, horn_glow, parent=neck, segs=10, subsurf=1)

        tail = make_empty("TailPivot", parent=mount_root, godot_pos=(-0.80, 0.78, 0.0))
        create_loft_tube("RhinoTail", [((0.0, 0.0, 0.0), 0.05, 0.05), ((-0.16, -0.18, 0.0), 0.038, 0.038), ((-0.22, -0.28, 0.0), 0.06, 0.055)], coat, parent=tail, segs=8, subsurf=1)

        _build_leg("LegFL", mount_root, (0.48, 0.52, -0.34), coat, coat, 0.125, 0.52, "rhino")
        _build_leg("LegFR", mount_root, (0.48, 0.52, 0.34), coat, coat, 0.125, 0.52, "rhino")
        _build_leg("LegHL", mount_root, (-0.50, 0.52, -0.34), coat, coat, 0.128, 0.52, "rhino")
        _build_leg("LegHR", mount_root, (-0.50, 0.52, 0.34), coat, coat, 0.128, 0.52, "rhino")

    elif hero_id == "gale":
        # === WINGED TURQUOISE WIND STEED ===
        coat = make_mat("Mat_Coat", (0.40, 0.82, 0.80), rough=0.46, metal=0.10)
        mint = make_mat("Mat_HairMint", (0.76, 0.98, 0.95), rough=0.50, metal=0.10, emit_rgba=(0.30, 0.92, 0.86), emit_strength=0.32)
        silver = make_mat("Mat_ArmorSilver", (0.84, 0.91, 0.95), rough=0.20, metal=0.88)
        hoof = make_mat("Mat_Hoof", (0.24, 0.38, 0.40), rough=0.44, metal=0.22)

        body_st = [
            ((-0.72, 0.85, 0.0), 0.25, 0.24),
            ((-0.44, 0.87, 0.0), 0.36, 0.33),
            ((-0.02, 0.83, 0.0), 0.33, 0.30),
            ((0.40, 0.87, 0.0), 0.37, 0.35),
            ((0.66, 0.88, 0.0), 0.25, 0.24),
        ]
        create_loft_tube("WindSteedBody", body_st, coat, parent=mount_root, segs=16, subsurf=1)
        create_beveled_box("WindBreast", (0.28, 0.30, 0.62), silver, parent=mount_root, godot_pos=(0.62, 0.82, 0.0), rot_deg_godot=(0.0, 0.0, 28.0), bevel=0.025)
        create_sphere("WindCrupper", 0.30, silver, parent=mount_root, godot_pos=(-0.46, 0.90, 0.0), scale_godot=(0.95, 0.65, 1.08))
        _build_saddle(mount_root, seat_y, 0.36, barding, make_mat("Mat_LeatherJade", (0.20, 0.54, 0.50), rough=0.6), silver, full_caparison=False)

        # Articulated Silver-Mint Shoulder Winglets!
        wing_l = make_empty("WingL", parent=mount_root, godot_pos=(0.24, 0.98, -0.34))
        wing_r = make_empty("WingR", parent=mount_root, godot_pos=(0.24, 0.98, 0.34))
        create_feathered_wing("WindWingL", -1.0, mint, silver, parent=wing_l, span=0.62, feather_count=4)
        create_feathered_wing("WindWingR", 1.0, mint, silver, parent=wing_r, span=0.62, feather_count=4)

        neck = make_empty("NeckPivot", parent=mount_root, godot_pos=(0.52, 0.96, 0.0))
        create_loft_tube("WindNeck", [((0.0, 0.0, 0.0), 0.23, 0.20), ((0.14, 0.28, 0.0), 0.18, 0.16), ((0.26, 0.50, 0.0), 0.16, 0.15)], coat, parent=neck, segs=14, subsurf=1)
        create_loft_tube("WindMane", [((-0.08, 0.10, 0.0), 0.10, 0.06), ((-0.02, 0.36, 0.0), 0.14, 0.08), ((0.14, 0.62, 0.0), 0.10, 0.06)], mint, parent=neck, segs=10, subsurf=1)
        create_loft_tube("WindHead", [((0.20, 0.54, 0.0), 0.15, 0.14), ((0.44, 0.48, 0.0), 0.12, 0.11), ((0.64, 0.40, 0.0), 0.08, 0.08)], coat, parent=neck, segs=12, subsurf=1)
        create_beveled_box("WindChanfron", (0.36, 0.10, 0.25), silver, parent=neck, godot_pos=(0.44, 0.56, 0.0), rot_deg_godot=(0.0, 0.0, -18.0), bevel=0.015)
        for s in (-1.0, 1.0):
            create_loft_tube(f"EarWing_{int(s)}", [((0.22, 0.62, s * 0.12), 0.04, 0.02), ((0.06, 0.72, s * 0.22), 0.045, 0.018), ((-0.08, 0.76, s * 0.28), 0.01, 0.01)], mint, parent=neck, segs=6, subsurf=0)
        _add_eyes(neck, "Wind", 0.44, 0.52, 0.115, 0.036, dark_eye)

        tail = make_empty("TailPivot", parent=mount_root, godot_pos=(-0.74, 0.92, 0.0))
        create_loft_tube("WindTail", [((0.0, 0.0, 0.0), 0.09, 0.08), ((-0.20, -0.14, 0.0), 0.14, 0.13), ((-0.46, -0.34, 0.0), 0.11, 0.10), ((-0.62, -0.44, 0.0), 0.025, 0.025)], mint, parent=tail, segs=12, subsurf=1)

        _build_leg("LegFL", mount_root, (0.46, 0.64, -0.22), coat, hoof, 0.080, 0.64, "hoof", None, mint)
        _build_leg("LegFR", mount_root, (0.46, 0.64, 0.22), coat, hoof, 0.080, 0.64, "hoof", None, mint)
        _build_leg("LegHL", mount_root, (-0.48, 0.64, -0.22), coat, hoof, 0.082, 0.64, "hoof", None, mint)
        _build_leg("LegHR", mount_root, (-0.48, 0.64, 0.22), coat, hoof, 0.082, 0.64, "hoof", None, mint)

    elif hero_id == "prism":
        # === COSMIC VIOLET LYNX (Crystal Ear-Tufts + Star-Gold Armor) ===
        coat = make_mat("Mat_Coat", (0.50, 0.32, 0.75), rough=0.54, metal=0.10, emit_rgba=(0.45, 0.22, 0.75), emit_strength=0.16)
        white_fur = make_mat("Mat_FurWhite", (0.95, 0.93, 0.98), rough=0.72)
        star_gold = make_mat("Mat_ArmorGold", (0.86, 0.66, 0.42), rough=0.25, metal=0.84)
        gem = make_mat("Mat_GemGlow", (0.96, 0.42, 1.0), rough=0.10, metal=0.35, emit_rgba=(0.94, 0.38, 1.0), emit_strength=2.2)
        gold_eye = make_mat("Mat_EyeGlow", (1.0, 0.86, 0.18), rough=0.1, emit_rgba=(1.0, 0.82, 0.14), emit_strength=1.5)

        body_st = [
            ((-0.68, 0.74, 0.0), 0.22, 0.22),
            ((-0.44, 0.76, 0.0), 0.32, 0.30),
            ((-0.04, 0.72, 0.0), 0.29, 0.27),
            ((0.40, 0.77, 0.0), 0.35, 0.33),
            ((0.62, 0.78, 0.0), 0.25, 0.24),
        ]
        create_loft_tube("LynxBody", body_st, coat, parent=mount_root, segs=16, subsurf=1)
        create_sphere("LynxChestFur", 0.35, white_fur, parent=mount_root, godot_pos=(0.42, 0.76, 0.0), scale_godot=(0.95, 1.04, 0.92))
        create_beveled_box("LynxBreast", (0.26, 0.28, 0.64), star_gold, parent=mount_root, godot_pos=(0.58, 0.78, 0.0), rot_deg_godot=(0.0, 0.0, 26.0), bevel=0.025)
        create_sphere("LynxStarGem", 0.088, gem, parent=mount_root, godot_pos=(0.73, 0.78, 0.0))
        _build_saddle(mount_root, seat_y, 0.34, barding, star_gold, gem, full_caparison=False)

        neck = make_empty("NeckPivot", parent=mount_root, godot_pos=(0.52, 0.84, 0.0))
        create_loft_tube("LynxHead", [((0.0, 0.0, 0.0), 0.20, 0.19), ((0.22, 0.26, 0.0), 0.23, 0.24), ((0.44, 0.28, 0.0), 0.13, 0.14)], coat, parent=neck, segs=14, subsurf=1)
        create_sphere("LynxMuzzle", 0.11, white_fur, parent=neck, godot_pos=(0.45, 0.26, 0.0), scale_godot=(0.95, 0.82, 1.08))
        create_beveled_box("LynxTiara", (0.10, 0.06, 0.34), star_gold, parent=neck, godot_pos=(0.38, 0.45, 0.0), bevel=0.015)
        create_sphere("TiaraGem", 0.052, gem, parent=neck, godot_pos=(0.44, 0.46, 0.0))
        for s in (-1.0, 1.0):
            # Tall pointed lynx ears topped with glowing amethyst crystal tufts!
            create_loft_tube(f"LynxEar_{int(s)}", [((0.22, 0.44, s * 0.12), 0.072, 0.055), ((0.22, 0.66, s * 0.16), 0.036, 0.028)], coat, parent=neck, segs=8, subsurf=0)
            create_loft_tube(f"LynxTuft_{int(s)}", [((0.22, 0.65, s * 0.16), 0.036, 0.030), ((0.22, 0.86, s * 0.19), 0.008, 0.008)], gem, parent=neck, segs=6, subsurf=0)
        _add_eyes(neck, "Lynx", 0.44, 0.34, 0.12, 0.044, gold_eye)

        tail = make_empty("TailPivot", parent=mount_root, godot_pos=(-0.70, 0.80, 0.0))
        create_loft_tube("LynxTail", [((0.0, 0.0, 0.0), 0.085, 0.085), ((-0.20, 0.04, 0.0), 0.115, 0.11), ((-0.38, 0.18, 0.0), 0.105, 0.10), ((-0.46, 0.24, 0.0), 0.04, 0.04)], coat, parent=tail, segs=10, subsurf=1)

        _build_leg("LegFL", mount_root, (0.44, 0.60, -0.21), coat, white_fur, 0.082, 0.60, "paw", star_gold)
        _build_leg("LegFR", mount_root, (0.44, 0.60, 0.21), coat, white_fur, 0.082, 0.60, "paw", star_gold)
        _build_leg("LegHL", mount_root, (-0.46, 0.60, -0.21), coat, white_fur, 0.085, 0.60, "paw", star_gold)
        _build_leg("LegHR", mount_root, (-0.46, 0.60, 0.21), coat, white_fur, 0.085, 0.60, "paw", star_gold)

    else:
        # === HOOK: ARMORED WHITE WARHORSE ===
        coat = make_mat("Mat_Coat", (0.95, 0.93, 0.88), rough=0.62, metal=0.04)
        mane = make_mat("Mat_HairMane", (0.84, 0.80, 0.72), rough=0.78)
        hoof = make_mat("Mat_Hoof", (0.24, 0.18, 0.15), rough=0.55, metal=0.14)

        body_st = [
            ((-0.74, 0.85, 0.0), 0.27, 0.26),
            ((-0.44, 0.87, 0.0), 0.38, 0.36),
            ((-0.02, 0.83, 0.0), 0.35, 0.33),
            ((0.42, 0.87, 0.0), 0.39, 0.37),
            ((0.68, 0.88, 0.0), 0.27, 0.26),
        ]
        create_loft_tube("HorseBody", body_st, coat, parent=mount_root, segs=16, subsurf=1)
        # Sculpted steel peytral breastplate + team scalloped trim
        create_beveled_box("Peytral", (0.32, 0.34, 0.68), armor, parent=mount_root, godot_pos=(0.64, 0.82, 0.0), rot_deg_godot=(0.0, 0.0, 26.0), bevel=0.03, subsurf=1)
        create_beveled_box("BreastBand", (0.28, 0.12, 0.72), barding, parent=mount_root, godot_pos=(0.58, 0.96, 0.0), rot_deg_godot=(0.0, 0.0, 20.0), bevel=0.015)
        create_beveled_box("BreastGold", (0.29, 0.042, 0.74), gold, parent=mount_root, godot_pos=(0.59, 0.90, 0.0), rot_deg_godot=(0.0, 0.0, 20.0), bevel=0.008)
        _build_saddle(mount_root, seat_y, 0.39, barding, leather, gold, full_caparison=True)

        neck = make_empty("NeckPivot", parent=mount_root, godot_pos=(0.54, 0.96, 0.0))
        create_loft_tube("HorseNeck", [((0.0, 0.0, 0.0), 0.24, 0.21), ((0.16, 0.26, 0.0), 0.19, 0.17), ((0.28, 0.48, 0.0), 0.17, 0.15)], coat, parent=neck, segs=14, subsurf=1)
        for ci in range(4):
            create_beveled_box(f"Crinet_{ci}", (0.14, 0.13, 0.25), armor, parent=neck, godot_pos=(0.04 + ci * 0.068, 0.14 + ci * 0.12, 0.0), rot_deg_godot=(0.0, 0.0, -30.0), bevel=0.018)
        create_loft_tube("HorseHead", [((0.22, 0.52, 0.0), 0.16, 0.14), ((0.46, 0.46, 0.0), 0.12, 0.11), ((0.66, 0.38, 0.0), 0.085, 0.085)], coat, parent=neck, segs=12, subsurf=1)
        create_beveled_box("Chanfron", (0.38, 0.10, 0.26), armor, parent=neck, godot_pos=(0.47, 0.55, 0.0), rot_deg_godot=(0.0, 0.0, -18.0), bevel=0.018)
        for s in (-1.0, 1.0):
            create_loft_tube(f"HorseEar_{int(s)}", [((0.26, 0.60, s * 0.09), 0.04, 0.025), ((0.25, 0.74, s * 0.12), 0.012, 0.01)], coat, parent=neck, segs=7, subsurf=0)
            create_sphere(f"BridleRing_{int(s)}", 0.036, gold, parent=neck, godot_pos=(0.52, 0.44, s * 0.14))
        _add_eyes(neck, "Horse", 0.46, 0.50, 0.12, 0.036, dark_eye)

        tail = make_empty("TailPivot", parent=mount_root, godot_pos=(-0.74, 0.90, 0.0))
        create_loft_tube("HorseTail", [((0.0, 0.0, 0.0), 0.085, 0.08), ((-0.16, -0.18, 0.0), 0.12, 0.11), ((-0.32, -0.44, 0.0), 0.10, 0.095), ((-0.40, -0.60, 0.0), 0.03, 0.03)], mane, parent=tail, segs=12, subsurf=1)

        _build_leg("LegFL", mount_root, (0.46, 0.64, -0.23), coat, hoof, 0.085, 0.64)
        _build_leg("LegFR", mount_root, (0.46, 0.64, 0.23), coat, hoof, 0.085, 0.64)
        _build_leg("LegHL", mount_root, (-0.48, 0.64, -0.23), coat, hoof, 0.088, 0.64)
        _build_leg("LegHR", mount_root, (-0.48, 0.64, 0.23), coat, hoof, 0.088, 0.64)


def _add_sculpted_head(rider, head_y, skin_mat, eye_col):
    create_sphere("Head", 0.165, skin_mat, parent=rider, godot_pos=(0.0, head_y, 0.0), scale_godot=(0.98, 1.06, 0.94), segs=16, rings=12)
    create_sphere("Nose", 0.032, skin_mat, parent=rider, godot_pos=(0.155, head_y - 0.01, 0.0), scale_godot=(1.1, 0.8, 0.8), segs=8, rings=6)
    eye_m = make_mat("Mat_RiderEye", eye_col, rough=0.14)
    _add_eyes(rider, "Rider", 0.142, head_y + 0.024, 0.056, 0.025, eye_m)


def _add_rider_limbs(rider, sleeve_mat, glove_mat, boot_mat):
    # Right weapon-bearing arm (reaches forward-right to weapon grip at z=+0.28)
    r_arm = [
        ((0.0, 0.46, 0.24), 0.072, 0.070),
        ((0.08, 0.34, 0.30), 0.062, 0.060),
        ((0.24, 0.28, 0.28), 0.056, 0.056),
    ]
    create_loft_tube("RightArm", r_arm, sleeve_mat, parent=rider, segs=10, subsurf=1)
    create_sphere("RightGauntlet", 0.068, glove_mat, parent=rider, godot_pos=(0.27, 0.28, 0.28), segs=10, rings=8)

    # Left offhand / shield arm
    l_arm = [
        ((0.0, 0.46, -0.24), 0.072, 0.070),
        ((0.08, 0.36, -0.32), 0.062, 0.060),
        ((0.18, 0.34, -0.34), 0.056, 0.056),
    ]
    create_loft_tube("LeftArm", l_arm, sleeve_mat, parent=rider, segs=10, subsurf=1)
    create_sphere("LeftGauntlet", 0.066, glove_mat, parent=rider, godot_pos=(0.20, 0.34, -0.35), segs=10, rings=8)

    # Seated thighs & armored boots gripping mount flanks
    for s in (-1.0, 1.0):
        leg_st = [
            ((0.0, 0.06, s * 0.20), 0.082, 0.080),
            ((0.08, -0.14, s * 0.35), 0.074, 0.070),
            ((0.02, -0.36, s * 0.38), 0.062, 0.062),
        ]
        create_loft_tube(f"RiderLeg_{int(s)}", leg_st, sleeve_mat, parent=rider, segs=10, subsurf=1)
        create_sphere(f"RiderBoot_{int(s)}", 0.072, boot_mat, parent=rider, godot_pos=(0.06, -0.39, s * 0.38), scale_godot=(1.4, 0.72, 0.9), segs=10, rings=8)


def _build_rider(mount_root, hero_id, mats):
    seat_y = HERO_SPECS[hero_id]["seat_y"]
    rider = make_empty("RiderRoot", parent=mount_root, godot_pos=(-0.04, seat_y, 0.0))

    skin = mats["skin"]
    barding = mats["barding"]
    armor = mats["armor"]
    gold = mats["gold"]
    leather = mats["leather"]
    accent = mats["accent"]
    dark_steel = make_mat("Mat_ArmorDark", (0.28, 0.30, 0.35), rough=0.32, metal=0.86)
    _add_rider_limbs(rider, dark_steel if hero_id in ("nail", "arc") else armor, leather if hero_id in ("well", "ring", "arc") else armor, leather if hero_id in ("well", "ring", "chain", "arc") else armor)

    if hero_id == "ring":
        robe = make_mat("Mat_ClothTeal", (0.16, 0.50, 0.48), rough=0.70, metal=0.04)
        hair = make_mat("Mat_HairSilver", (0.88, 0.91, 0.96), rough=0.48, metal=0.08)
        em = make_mat("Mat_GemEmerald", (0.22, 0.88, 0.56), rough=0.18, metal=0.35, emit_rgba=(0.18, 0.86, 0.54), emit_strength=1.2)
        cglow = make_mat("Mat_GlowCompass", (0.30, 0.95, 1.0), rough=0.12, emit_rgba=(0.28, 0.94, 1.0), emit_strength=1.8)

        create_lathe("Robe", [(0.28, 0.0), (0.22, 0.24), (0.21, 0.48), (0.16, 0.58)], robe, parent=rider, segs=16, subsurf=1)
        create_beveled_box("CoatLapel", (0.28, 0.48, 0.14), barding, parent=rider, godot_pos=(0.04, 0.26, 0.0), bevel=0.015)
        create_beveled_box("Belt", (0.25, 0.065, 0.45), leather, parent=rider, godot_pos=(0.0, 0.19, 0.0), bevel=0.012)
        create_beveled_box("Satchel", (0.15, 0.17, 0.16), leather, parent=rider, godot_pos=(0.04, 0.12, -0.25), bevel=0.02)
        create_lathe("Mantle", [(0.31, 0.43), (0.23, 0.57)], barding, parent=rider, segs=16)

        cape = make_empty("CapePivot", parent=rider, godot_pos=(-0.18, 0.52, 0.0))
        create_draped_cape("RingCape", 0.48, 0.64, barding, parent=cape)

        _add_sculpted_head(rider, 0.72, skin, (0.18, 0.52, 0.82))
        create_sphere("HairCap", 0.186, hair, parent=rider, godot_pos=(-0.025, 0.75, 0.0), scale_godot=(1.02, 0.96, 1.04))
        create_lathe("Circlet", [(0.175, 0.76), (0.175, 0.80)], gold, parent=rider, segs=18)
        create_sphere("CircletGem", 0.042, em, parent=rider, godot_pos=(0.175, 0.785, 0.0))
        for s in (-1.0, 1.0):
            braid = [((0.08, 0.68, s * 0.14), 0.052, 0.050), ((0.12, 0.50, s * 0.17), 0.046, 0.044), ((0.10, 0.34, s * 0.15), 0.024, 0.024)]
            create_loft_tube(f"Braid_{int(s)}", braid, hair, parent=rider, segs=8, subsurf=1)

        # Glowing Golden Compass in left hand
        create_lathe("CompassCase", [(0.115, 0.0), (0.115, 0.045)], gold, parent=rider, godot_pos=(0.24, 0.38, -0.34), segs=16)
        create_lathe("CompassDial", [(0.088, 0.04), (0.088, 0.055)], cglow, parent=rider, godot_pos=(0.24, 0.38, -0.34), segs=16)

        # Spinning Magnetic Halo behind back!
        orn = make_empty("OrnamentSpin", parent=rider, godot_pos=(-0.34, 0.62, 0.0))
        ring_pts = [((0.0, math.sin(a) * 0.30, math.cos(a) * 0.30), 0.028, 0.028) for a in [2.0 * math.pi * i / 18.0 for i in range(19)]]
        create_loft_tube("MagHalo", ring_pts, accent, parent=orn, segs=8, subsurf=0, cap_ends=False)

    elif hero_id == "chain":
        white_robe = make_mat("Mat_ClothWhite", (0.95, 0.93, 0.88), rough=0.70)
        blonde = make_mat("Mat_HairBlonde", (0.95, 0.80, 0.34), rough=0.52)
        emerald = make_mat("Mat_GemEmerald", (0.18, 0.82, 0.46), rough=0.20, metal=0.42, emit_rgba=(0.16, 0.78, 0.42), emit_strength=0.65)

        create_lathe("ClericRobe", [(0.30, 0.0), (0.22, 0.28), (0.20, 0.50), (0.15, 0.58)], white_robe, parent=rider, segs=16, subsurf=1)
        create_beveled_box("Stole", (0.34, 0.52, 0.16), barding, parent=rider, godot_pos=(0.06, 0.26, 0.0), bevel=0.015)
        create_lathe("VineBelt", [(0.23, 0.15), (0.23, 0.20)], emerald, parent=rider, segs=16)
        create_beveled_box("CrossV", (0.04, 0.11, 0.028), gold, parent=rider, godot_pos=(0.21, 0.48, 0.0), bevel=0.005)
        create_beveled_box("CrossH", (0.04, 0.028, 0.085), gold, parent=rider, godot_pos=(0.21, 0.50, 0.0), bevel=0.005)

        cape = make_empty("CapePivot", parent=rider, godot_pos=(-0.18, 0.52, 0.0))
        create_draped_cape("ChainCape", 0.44, 0.58, barding, parent=cape)

        _add_sculpted_head(rider, 0.72, skin, (0.18, 0.68, 0.38))
        create_sphere("WimpleHood", 0.198, barding, parent=rider, godot_pos=(-0.04, 0.74, 0.0), scale_godot=(1.04, 1.06, 1.10))
        create_lathe("WimpleTrim", [(0.175, 0.04), (0.175, 0.08)], white_robe, parent=rider, godot_pos=(0.03, 0.73, 0.0), axis="X", segs=16)
        for s in (-1.0, 1.0):
            braid = [((0.09, 0.68, s * 0.12), 0.048, 0.045), ((0.12, 0.50, s * 0.14), 0.044, 0.042), ((0.10, 0.34, s * 0.12), 0.022, 0.022)]
            create_loft_tube(f"BlondeBraid_{int(s)}", braid, blonde, parent=rider, segs=8, subsurf=1)

        create_shield("EmeraldShield", "hex", emerald, gold, parent=rider, godot_pos=(0.16, 0.34, -0.36), size=0.29)

    elif hero_id == "nail":
        beard_m = make_mat("Mat_HairRed", (0.86, 0.34, 0.12), rough=0.76)
        spike_m = make_mat("Mat_ArmorSteel", (0.82, 0.85, 0.90), rough=0.20, metal=0.90)

        create_lathe("DwarfCuirass", [(0.26, 0.0), (0.30, 0.26), (0.28, 0.52), (0.22, 0.56)], dark_steel, parent=rider, segs=16, subsurf=1)
        create_beveled_box("DwarfTabard", (0.36, 0.28, 0.38), barding, parent=rider, godot_pos=(0.0, 0.30, 0.0), bevel=0.02)
        create_beveled_box("DwarfBelt", (0.38, 0.09, 0.50), leather, parent=rider, godot_pos=(0.0, 0.16, 0.0), bevel=0.015)
        for s in (-1.0, 1.0):
            create_sphere(f"Pauldron_{int(s)}", 0.21, dark_steel, parent=rider, godot_pos=(0.0, 0.46, s * 0.34))
            create_lathe(f"PldSpike_{int(s)}", [(0.046, 0.0), (0.01, 0.16)], spike_m, parent=rider, godot_pos=(0.0, 0.62, s * 0.38), rot_deg_godot=(s * -24.0, 0.0, 0.0), segs=8)

        _add_sculpted_head(rider, 0.68, skin, (0.22, 0.46, 0.52))
        create_sphere("DwarfHair", 0.188, beard_m, parent=rider, godot_pos=(-0.04, 0.73, 0.0), scale_godot=(1.06, 0.92, 1.08))
        # Iconic twin-braided bushy red dwarf beard!
        for s in (-1.0, 1.0):
            b_st = [((0.12, 0.62, s * 0.06), 0.09, 0.08), ((0.16, 0.48, s * 0.09), 0.08, 0.07), ((0.14, 0.32, s * 0.08), 0.045, 0.045)]
            create_loft_tube(f"DwarfBeard_{int(s)}", b_st, beard_m, parent=rider, segs=10, subsurf=1)

        create_shield("TowerShield", "tower", barding, dark_steel, parent=rider, godot_pos=(0.18, 0.34, -0.44), size=0.31, spikes=True, spike_mat=spike_m)

    elif hero_id == "arc":
        tunic = make_mat("Mat_ClothDark", (0.22, 0.23, 0.29), rough=0.70, metal=0.08)
        hair = make_mat("Mat_HairSilver", (0.86, 0.90, 0.95), rough=0.46, metal=0.10)
        blade = make_mat("Mat_ArmorBlade", (0.84, 0.92, 1.0), rough=0.16, metal=0.92, emit_rgba=(0.68, 0.44, 1.0), emit_strength=0.6)

        create_lathe("AssassinTunic", [(0.21, 0.0), (0.18, 0.24), (0.20, 0.46), (0.14, 0.55)], tunic, parent=rider, segs=14, subsurf=1)
        create_beveled_box("Belt", (0.26, 0.06, 0.36), leather, parent=rider, godot_pos=(0.0, 0.18, 0.0), bevel=0.012)
        create_lathe("ScarfCollar", [(0.22, 0.48), (0.20, 0.56)], barding, parent=rider, segs=16)

        cape = make_empty("CapePivot", parent=rider, godot_pos=(-0.16, 0.52, 0.0))
        create_draped_cape("ArcScarf", 0.26, 0.68, barding, parent=cape, sweep_back=0.28)

        _add_sculpted_head(rider, 0.70, skin, (0.26, 0.46, 0.56))
        create_sphere("SilverBob", 0.182, hair, parent=rider, godot_pos=(-0.025, 0.74, 0.0), scale_godot=(1.04, 0.98, 1.08))
        for s in (-1.0, 1.0):
            create_loft_tube(f"BobSide_{int(s)}", [((0.02, 0.74, s * 0.15), 0.065, 0.04), ((0.06, 0.60, s * 0.16), 0.04, 0.03)], hair, parent=rider, segs=8, subsurf=1)

        # Curved Reverse-Grip Assassin Dagger in left hand!
        dag = make_empty("OffhandDagger", parent=rider, godot_pos=(0.18, 0.32, -0.32))
        create_lathe("DagGrip", [(0.024, -0.09), (0.024, 0.09)], leather, parent=dag, axis="X", segs=8)
        dag_st = [((-0.08, 0.0, 0.0), 0.045, 0.016), ((-0.26, -0.02, -0.04), 0.040, 0.014), ((-0.42, -0.06, -0.10), 0.008, 0.006)]
        create_loft_tube("DagBlade", dag_st, blade, parent=dag, segs=6, subsurf=0)

    elif hero_id == "well":
        shirt = make_mat("Mat_ClothCream", (0.90, 0.85, 0.72), rough=0.78)
        vest = make_mat("Mat_LeatherVest", (0.56, 0.38, 0.22), rough=0.74)
        hat_m = make_mat("Mat_LeatherHat", (0.45, 0.29, 0.17), rough=0.78)
        beard = make_mat("Mat_HairBrown", (0.40, 0.25, 0.15), rough=0.80)
        rope = make_mat("Mat_RopeHemp", (0.86, 0.74, 0.44), rough=0.72)

        create_lathe("CowboyVest", [(0.23, 0.0), (0.22, 0.28), (0.23, 0.50), (0.16, 0.56)], vest, parent=rider, segs=14, subsurf=1)
        for s in (-1.0, 1.0):
            create_sphere(f"Sleeve_{int(s)}", 0.125, shirt, parent=rider, godot_pos=(0.0, 0.46, s * 0.26))
        create_beveled_box("Belt", (0.27, 0.065, 0.44), leather, parent=rider, godot_pos=(0.0, 0.18, 0.0), bevel=0.012)
        create_lathe("Bandana", [(0.19, 0.49), (0.17, 0.56)], barding, parent=rider, segs=14)
        # Coiled hemp lasso bandolier slung diagonally across chest!
        for ri in range(3):
            ring_pts = [((math.cos(a) * 0.26, 0.32 + ri * 0.032 + math.sin(a) * 0.18, math.sin(a) * 0.24), 0.022, 0.022) for a in [2.0 * math.pi * i / 16.0 for i in range(17)]]
            create_loft_tube(f"LassoCoil_{ri}", ring_pts, rope, parent=rider, segs=6, subsurf=0, cap_ends=False)

        _add_sculpted_head(rider, 0.71, skin, (0.24, 0.18, 0.12))
        create_sphere("CowboyBeard", 0.13, beard, parent=rider, godot_pos=(0.09, 0.62, 0.0), scale_godot=(1.0, 0.85, 1.12))
        # Sculpted Wide-Brimmed Cowboy Hat (curved brim + tapered crown + feather!)
        hat_profile = [(0.36, 0.83), (0.38, 0.855), (0.20, 0.84), (0.18, 0.88), (0.15, 1.01), (0.10, 1.03)]
        create_lathe("CowboyHat", hat_profile, hat_m, parent=rider, segs=18, subsurf=1)
        create_lathe("HatBand", [(0.185, 0.85), (0.182, 0.89)], barding, parent=rider, segs=16)
        create_loft_tube("HatFeather", [((0.02, 0.88, -0.18), 0.022, 0.01), ((0.12, 0.98, -0.22), 0.025, 0.008), ((0.20, 1.04, -0.24), 0.008, 0.005)], gold, parent=rider, segs=6, subsurf=0)

    elif hero_id == "mirror":
        crys_a = make_mat("Mat_CrystalArmor", (0.84, 0.94, 1.0), rough=0.14, metal=0.90, emit_rgba=(0.50, 0.88, 1.0), emit_strength=0.35)
        mir_face = make_mat("Mat_CrystalMirror", (0.76, 0.96, 1.0), rough=0.06, metal=0.96, emit_rgba=(0.60, 0.94, 1.0), emit_strength=0.90)
        hair = make_mat("Mat_HairSilver", (0.90, 0.94, 0.99), rough=0.44, metal=0.10)

        # Angular faceted 6-sided diamond crystal cuirass & pauldrons
        create_lathe("CrystalCuirass", [(0.27, 0.0), (0.19, 0.16), (0.24, 0.44), (0.16, 0.56)], crys_a, parent=rider, segs=6)
        for s in (-1.0, 1.0):
            create_lathe(f"CrysPauldron_{int(s)}", [(0.18, -0.10), (0.20, 0.0), (0.04, 0.16)], crys_a, parent=rider, godot_pos=(0.0, 0.49, s * 0.28), rot_deg_godot=(s * 24.0, 0.0, 0.0), segs=6)

        cape = make_empty("CapePivot", parent=rider, godot_pos=(-0.18, 0.52, 0.0))
        create_draped_cape("MirrorCape", 0.48, 0.66, barding, parent=cape)

        _add_sculpted_head(rider, 0.72, skin, (0.30, 0.68, 0.90))
        create_sphere("MirrorHairTop", 0.186, hair, parent=rider, godot_pos=(-0.03, 0.75, 0.0), scale_godot=(1.04, 0.98, 1.06))
        create_draped_cape("MirrorLongHair", 0.30, 0.34, hair, parent=rider, godot_pos=(-0.09, 0.76, 0.0), sweep_back=0.12)

        create_shield("MirrorShield", "hex", mir_face, crys_a, parent=rider, godot_pos=(0.18, 0.36, -0.38), size=0.31)

    elif hero_id == "quake":
        bronze = make_mat("Mat_ArmorBronze", (0.80, 0.55, 0.24), rough=0.28, metal=0.84)
        brown_h = make_mat("Mat_HairBrown", (0.38, 0.23, 0.14), rough=0.76)
        amber_c = make_mat("Mat_ClothAmber", (0.90, 0.56, 0.14), rough=0.66, metal=0.06)

        create_lathe("WarlordCuirass", [(0.25, 0.0), (0.27, 0.22), (0.31, 0.48), (0.22, 0.60)], bronze, parent=rider, segs=16, subsurf=1)
        create_beveled_box("WaistPlate", (0.38, 0.14, 0.46), dark_steel, parent=rider, godot_pos=(0.02, 0.18, 0.0), bevel=0.02)
        for s in (-1.0, 1.0):
            create_sphere(f"BronzePauldron_{int(s)}", 0.23, bronze, parent=rider, godot_pos=(0.0, 0.52, s * 0.36), scale_godot=(1.08, 0.96, 1.02))
            create_sphere(f"PauldronStud_{int(s)}", 0.072, gold, parent=rider, godot_pos=(0.16, 0.50, s * 0.24))

        cape = make_empty("CapePivot", parent=rider, godot_pos=(-0.20, 0.54, 0.0))
        create_draped_cape("QuakeCape", 0.56, 0.68, amber_c, parent=cape)

        _add_sculpted_head(rider, 0.76, skin, (0.28, 0.20, 0.14))
        create_sphere("WarlordHair", 0.182, brown_h, parent=rider, godot_pos=(-0.02, 0.81, 0.0), scale_godot=(1.04, 0.88, 1.02))
        create_sphere("WarlordBeard", 0.145, brown_h, parent=rider, godot_pos=(0.09, 0.67, 0.0), scale_godot=(1.02, 0.90, 1.12))

        create_shield("BronzeBuckler", "round", barding, bronze, parent=rider, godot_pos=(0.20, 0.38, -0.44), size=0.31, spikes=True, spike_mat=gold)

    elif hero_id == "gale":
        silv_t = make_mat("Mat_ArmorSilver", (0.76, 0.88, 0.88), rough=0.22, metal=0.86)
        jade_c = make_mat("Mat_ClothJade", (0.24, 0.66, 0.52), rough=0.64, metal=0.06)
        blonde = make_mat("Mat_HairBlonde", (0.94, 0.93, 0.84), rough=0.46, metal=0.08)
        chakram = make_mat("Mat_WeaponChakram", (0.62, 0.98, 0.94), rough=0.14, metal=0.92, emit_rgba=(0.28, 0.96, 0.86), emit_strength=1.1)

        create_lathe("WindArmor", [(0.22, 0.0), (0.18, 0.22), (0.22, 0.48), (0.15, 0.56)], silv_t, parent=rider, segs=14, subsurf=1)
        create_beveled_box("WindTabard", (0.28, 0.42, 0.16), barding, parent=rider, godot_pos=(0.04, 0.22, 0.0), bevel=0.015)
        for s in (-1.0, 1.0):
            create_sphere(f"WindPld_{int(s)}", 0.16, silv_t, parent=rider, godot_pos=(0.0, 0.49, s * 0.26), scale_godot=(1.18, 0.84, 1.0))

        cape = make_empty("CapePivot", parent=rider, godot_pos=(-0.18, 0.52, 0.0))
        create_draped_cape("GaleCape", 0.48, 0.68, jade_c, parent=cape, sweep_back=0.28)

        _add_sculpted_head(rider, 0.72, skin, (0.18, 0.60, 0.58))
        create_sphere("WindHair", 0.185, blonde, parent=rider, godot_pos=(-0.02, 0.75, 0.0), scale_godot=(1.06, 0.96, 1.04))
        create_loft_tube("SweptHair", [((-0.06, 0.76, 0.0), 0.12, 0.10), ((-0.22, 0.70, -0.06), 0.10, 0.09), ((-0.38, 0.60, -0.10), 0.03, 0.03)], blonde, parent=rider, segs=10, subsurf=1)

        # Spinning Saw-Toothed Wind Chakram in left hand!
        orn = make_empty("OrnamentSpin", parent=rider, godot_pos=(0.22, 0.32, -0.36))
        ring_pts = [((math.cos(a) * 0.18, math.sin(a) * 0.18, 0.0), 0.028, 0.016) for a in [2.0 * math.pi * i / 16.0 for i in range(17)]]
        create_loft_tube("ChakramRing", ring_pts, chakram, parent=orn, segs=6, subsurf=0, cap_ends=False)
        for ti in range(6):
            ang = 2.0 * math.pi * ti / 6.0
            blade_st = [((math.cos(ang) * 0.18, math.sin(ang) * 0.18, 0.0), 0.032, 0.012), ((math.cos(ang + 0.25) * 0.28, math.sin(ang + 0.25) * 0.28, 0.0), 0.008, 0.006)]
            create_loft_tube(f"ChakTooth_{ti}", blade_st, chakram, parent=orn, segs=5, subsurf=0)

    elif hero_id == "prism":
        cosmic = make_mat("Mat_ArmorCosmic", (0.56, 0.42, 0.68), rough=0.24, metal=0.82)
        rgold = make_mat("Mat_ArmorRoseGold", (0.86, 0.66, 0.44), rough=0.22, metal=0.88)
        dhair = make_mat("Mat_HairDark", (0.18, 0.14, 0.26), rough=0.56)
        gem = make_mat("Mat_GemGlow", (0.96, 0.44, 1.0), rough=0.10, metal=0.35, emit_rgba=(0.94, 0.38, 1.0), emit_strength=2.2)

        create_lathe("PrismCuirass", [(0.24, 0.0), (0.22, 0.24), (0.26, 0.48), (0.17, 0.58)], cosmic, parent=rider, segs=16, subsurf=1)
        create_beveled_box("PrismTabard", (0.30, 0.44, 0.20), barding, parent=rider, godot_pos=(0.04, 0.24, 0.0), bevel=0.015)
        create_sphere("ChestGem", 0.075, gem, parent=rider, godot_pos=(0.25, 0.38, 0.0))
        for s in (-1.0, 1.0):
            create_sphere(f"PrismPld_{int(s)}", 0.19, rgold, parent=rider, godot_pos=(0.0, 0.50, s * 0.30))
            create_sphere(f"PldGem_{int(s)}", 0.056, gem, parent=rider, godot_pos=(0.0, 0.52, s * 0.45))

        cape = make_empty("CapePivot", parent=rider, godot_pos=(-0.18, 0.52, 0.0))
        create_draped_cape("PrismCape", 0.52, 0.68, barding, parent=cape)

        _add_sculpted_head(rider, 0.72, skin, (0.32, 0.22, 0.48))
        create_sphere("CosmicHair", 0.186, dhair, parent=rider, godot_pos=(-0.02, 0.76, 0.0), scale_godot=(1.06, 0.96, 1.04))
        create_lathe("StarCrown", [(0.18, 0.76), (0.182, 0.81)], gold, parent=rider, segs=18)
        create_sphere("CrownGem", 0.050, gem, parent=rider, godot_pos=(0.182, 0.79, 0.0))

        # Spinning 3-Ring Golden Armillary Sphere beside left hand!
        orn = make_empty("OrnamentSpin", parent=rider, godot_pos=(0.16, 0.34, -0.42))
        for idx, tilt in enumerate([(0.0, 0.0), (1.05, 0.75), (-1.05, -0.75)]):
            pts = []
            for i in range(17):
                a = 2.0 * math.pi * i / 16.0
                x0, y0, z0 = math.cos(a) * 0.17, math.sin(a) * 0.17, 0.0
                # Rotate by tilt
                ca, sa = math.cos(tilt[0]), math.sin(tilt[0])
                y1, z1 = y0 * ca - z0 * sa, y0 * sa + z0 * ca
                cb, sb = math.cos(tilt[1]), math.sin(tilt[1])
                x2, z2 = x0 * cb + z1 * sb, -x0 * sb + z1 * cb
                pts.append(((x2, y1, z2), 0.016, 0.016))
            create_loft_tube(f"ArmRing_{idx}", pts, gold, parent=orn, segs=6, subsurf=0, cap_ends=False)
        create_sphere("ArmCore", 0.075, gem, parent=orn)

    else:
        # === HOOK: CLASSIC STEEL PLATE KNIGHT + OPEN BASCINET HELM + CRIMSON PLUME ===
        plume_m = make_mat("Mat_ClothPlume", (0.86, 0.16, 0.16), rough=0.60)

        create_lathe("KnightCuirass", [(0.24, 0.0), (0.21, 0.22), (0.26, 0.48), (0.18, 0.58)], armor, parent=rider, segs=16, subsurf=1)
        create_beveled_box("KnightTabard", (0.30, 0.46, 0.35), barding, parent=rider, godot_pos=(0.02, 0.24, 0.0), bevel=0.02)
        create_beveled_box("KnightBelt", (0.33, 0.07, 0.45), leather, parent=rider, godot_pos=(0.0, 0.18, 0.0), bevel=0.012)
        create_beveled_box("BeltBuckle", (0.06, 0.09, 0.09), gold, parent=rider, godot_pos=(0.17, 0.18, 0.0), bevel=0.01)
        for s in (-1.0, 1.0):
            create_sphere(f"KnightPld_{int(s)}", 0.165, armor, parent=rider, godot_pos=(0.0, 0.49, s * 0.29), scale_godot=(1.08, 0.94, 1.02))
            create_beveled_box(f"PldLame_{int(s)}", (0.22, 0.06, 0.16), armor, parent=rider, godot_pos=(0.0, 0.39, s * 0.30), rot_deg_godot=(s * 14.0, 0.0, 0.0), bevel=0.012)
        create_sphere("CapeClasp", 0.052, gold, parent=rider, godot_pos=(0.19, 0.50, -0.10))

        cape = make_empty("CapePivot", parent=rider, godot_pos=(-0.18, 0.52, 0.0))
        create_draped_cape("HookCape", 0.50, 0.66, barding, parent=cape)

        _add_sculpted_head(rider, 0.72, skin, (0.22, 0.16, 0.12))
        # Sculpted steel bascinet helmet dome + brow ridge + cheek guards + sweeping plume!
        create_sphere("BascinetDome", 0.198, armor, parent=rider, godot_pos=(-0.02, 0.76, 0.0), scale_godot=(1.08, 1.04, 1.04))
        create_beveled_box("BrowVisor", (0.16, 0.065, 0.25), armor, parent=rider, godot_pos=(0.11, 0.81, 0.0), rot_deg_godot=(0.0, 0.0, -14.0), bevel=0.015)
        for s in (-1.0, 1.0):
            create_beveled_box(f"CheekGuard_{int(s)}", (0.16, 0.18, 0.06), armor, parent=rider, godot_pos=(0.07, 0.69, s * 0.16), bevel=0.015)
        plume_st = [((-0.02, 0.92, 0.0), 0.045, 0.045), ((-0.12, 1.06, 0.0), 0.10, 0.085), ((-0.32, 1.00, 0.0), 0.095, 0.08), ((-0.46, 0.84, 0.0), 0.03, 0.025)]
        create_loft_tube("KnightPlume", plume_st, plume_m, parent=rider, segs=10, subsurf=1)

        create_shield("KiteShield", "kite", barding, gold, parent=rider, godot_pos=(0.17, 0.36, -0.37), size=0.30)


def _build_weapon(hero_id, mats):
    """Build bespoke sculpted 3D weapon inside WeaponRoot (centered at origin, pointing +X)."""
    wroot = make_empty("WeaponRoot", parent=None, godot_pos=(0.0, 0.0, 0.0))
    tip_dist = HERO_SPECS[hero_id]["tip_dist"]
    wood = make_mat("Mat_WoodShaft", (0.46, 0.28, 0.14), rough=0.72, metal=0.06)
    steel = make_mat("Mat_ArmorSteel", (0.82, 0.86, 0.92), rough=0.22, metal=0.90)
    gold = mats["gold"]
    tip = mats["weapon_tip"]

    # Slight horizontal angle from right hand (z=+0.26) toward center tip (z=+0.02)
    def shaft_pt(frac):
        x = frac * tip_dist
        z = 0.28 * (1.0 - frac) + 0.02 * frac
        return (x, 0.0, z)

    if hero_id == "ring":
        # U-Shaped Golden Magnetic Tuning-Fork Staff
        create_loft_tube("StaffShaft", [(shaft_pt(0.04), 0.048, 0.048), (shaft_pt(0.72), 0.040, 0.040)], wood, parent=wroot, segs=12, subsurf=0)
        base_p = shaft_pt(0.73)
        create_lathe("ForkCollar", [(0.065, 0.0), (0.092, 0.12), (0.070, 0.16)], gold, parent=wroot, godot_pos=base_p, axis="X", segs=12)
        for s in (-1.0, 1.0):
            prong = [
                (base_p, 0.042, 0.042),
                ((base_p[0] + 0.14, 0.0, base_p[2] + s * 0.22), 0.042, 0.040),
                ((tip_dist - 0.18, 0.0, 0.04 + s * 0.24), 0.036, 0.034),
                ((tip_dist + 0.02, 0.0, 0.04 + s * 0.20), 0.014, 0.014),
            ]
            create_loft_tube(f"ForkProng_{int(s)}", prong, gold, parent=wroot, segs=10, subsurf=1)
        create_sphere("MagArcOrb", 0.125, tip, parent=wroot, godot_pos=(tip_dist - 0.08, 0.0, 0.04))

    elif hero_id == "chain":
        # Emerald Vine Holy Spear (twisted spiral vine + glowing emerald crystal blade)
        jade_wood = make_mat("Mat_WoodJade", (0.18, 0.50, 0.34), rough=0.45, metal=0.30)
        create_loft_tube("SpearShaft", [(shaft_pt(0.05), 0.046, 0.046), (shaft_pt(0.76), 0.038, 0.038)], jade_wood, parent=wroot, segs=12, subsurf=0)
        # Coiled 3D spiral emerald vine wrapping the shaft!
        v_pts = []
        for k in range(18):
            t = 0.22 + (k / 17.0) * 0.54
            sp = shaft_pt(t)
            ang = k * 0.95
            v_pts.append(((sp[0], math.sin(ang) * 0.075, sp[2] + math.cos(ang) * 0.075), 0.022, 0.022))
        create_loft_tube("EmeraldVine", v_pts, tip, parent=wroot, segs=7, subsurf=1)
        create_beveled_box("SpearGuard", (0.12, 0.08, 0.36), jade_wood, parent=wroot, godot_pos=shaft_pt(0.76), bevel=0.015)
        blade_st = [(shaft_pt(0.76), 0.05, 0.12), (shaft_pt(0.86), 0.045, 0.15), ((tip_dist + 0.06, 0.0, 0.02), 0.008, 0.008)]
        create_loft_tube("EmeraldBlade", blade_st, tip, parent=wroot, segs=6, subsurf=0)

    elif hero_id == "nail":
        # Spiral Steel Drill Lance (genuine helical spiral grooves!)
        d_steel = make_mat("Mat_ArmorDrill", (0.58, 0.62, 0.68), rough=0.26, metal=0.90)
        create_loft_tube("DrillShaft", [(shaft_pt(0.02), 0.052, 0.052), (shaft_pt(0.45), 0.052, 0.052)], wood, parent=wroot, segs=12, subsurf=0)
        create_lathe("DrillGuard", [(0.19, 0.0), (0.21, 0.08), (0.17, 0.14)], d_steel, parent=wroot, godot_pos=shaft_pt(0.45), axis="X", segs=16)
        create_loft_tube("DrillCone", [(shaft_pt(0.48), 0.17, 0.17), (shaft_pt(0.75), 0.105, 0.105), ((tip_dist + 0.04, 0.0, 0.02), 0.012, 0.012)], d_steel, parent=wroot, segs=16, subsurf=0)
        # True 3D helical spiral flute!
        h_pts = []
        for k in range(26):
            t = k / 25.0
            sp = shaft_pt(0.50 + t * 0.48)
            r = 0.175 * (1.0 - t * 0.86)
            ang = t * math.pi * 7.5
            h_pts.append(((sp[0], math.sin(ang) * r, sp[2] + math.cos(ang) * r), 0.028 * (1.0 - 0.5 * t), 0.028 * (1.0 - 0.5 * t)))
        create_loft_tube("DrillHelix", h_pts, tip, parent=wroot, segs=6, subsurf=1)

    elif hero_id == "arc":
        # Lightning Crescent Halberd
        create_loft_tube("HalbShaft", [(shaft_pt(0.04), 0.042, 0.042), (shaft_pt(0.84), 0.036, 0.036)], wood, parent=wroot, segs=10, subsurf=0)
        create_loft_tube("HalbSpike", [(shaft_pt(0.82), 0.04, 0.08), ((tip_dist + 0.06, 0.0, 0.02), 0.008, 0.008)], tip, parent=wroot, segs=6, subsurf=0)
        # Sweeping curved crescent axe blade!
        axe_st = [
            ((tip_dist - 0.14, 0.0, -0.34), 0.015, 0.035),
            ((tip_dist - 0.34, 0.0, -0.28), 0.024, 0.14),
            ((tip_dist - 0.52, 0.0, -0.22), 0.020, 0.11),
            ((tip_dist - 0.64, 0.0, -0.32), 0.010, 0.028),
        ]
        create_loft_tube("CrescentAxe", axe_st, tip, parent=wroot, segs=6, subsurf=1)
        hook_st = [((tip_dist - 0.38, 0.0, 0.06), 0.022, 0.05), ((tip_dist - 0.44, 0.0, 0.22), 0.018, 0.04), ((tip_dist - 0.54, 0.0, 0.30), 0.008, 0.01)]
        create_loft_tube("BackHook", hook_st, steel, parent=wroot, segs=6, subsurf=0)

    elif hero_id == "well":
        # Barbed Whaling Harpoon
        rope = make_mat("Mat_RopeHemp", (0.86, 0.74, 0.44), rough=0.76)
        create_loft_tube("HarpShaft", [(shaft_pt(0.04), 0.046, 0.046), (shaft_pt(0.76), 0.040, 0.040)], wood, parent=wroot, segs=12, subsurf=0)
        create_lathe("RopeWrap", [(0.062, -0.10), (0.068, 0.0), (0.062, 0.10)], rope, parent=wroot, godot_pos=shaft_pt(0.75), axis="X", segs=12)
        create_loft_tube("HarpTip", [(shaft_pt(0.78), 0.032, 0.11), ((tip_dist + 0.06, 0.0, 0.02), 0.008, 0.008)], tip, parent=wroot, segs=6, subsurf=0)
        create_loft_tube("HarpBarb", [((tip_dist - 0.16, 0.0, 0.0), 0.026, 0.06), ((tip_dist - 0.44, 0.0, -0.22), 0.010, 0.02)], steel, parent=wroot, segs=6, subsurf=0)

    elif hero_id == "mirror":
        # Faceted Crystal Lance
        s_shaft = make_mat("Mat_ArmorSilver", (0.78, 0.86, 0.94), rough=0.18, metal=0.92)
        create_loft_tube("CrysShaft", [(shaft_pt(0.04), 0.042, 0.042), (shaft_pt(0.50), 0.036, 0.036)], s_shaft, parent=wroot, segs=8, subsurf=0)
        create_lathe("CrysGuard", [(0.04, -0.12), (0.20, 0.0), (0.14, 0.10)], tip, parent=wroot, godot_pos=shaft_pt(0.50), axis="X", segs=6)
        create_loft_tube("CrysBlade", [(shaft_pt(0.52), 0.14, 0.14), (shaft_pt(0.76), 0.09, 0.09), ((tip_dist + 0.06, 0.0, 0.02), 0.008, 0.008)], tip, parent=wroot, segs=6, subsurf=0)

    elif hero_id == "quake":
        # Spiked Great Warhammer
        stone_s = make_mat("Mat_ArmorStone", (0.44, 0.46, 0.50), rough=0.38, metal=0.80)
        create_loft_tube("HamShaft", [(shaft_pt(0.04), 0.058, 0.058), (shaft_pt(0.84), 0.052, 0.052)], wood, parent=wroot, segs=12, subsurf=0)
        create_lathe("HamCollar", [(0.088, -0.10), (0.096, 0.0), (0.088, 0.10)], gold, parent=wroot, godot_pos=shaft_pt(0.76), axis="X", segs=10)
        hp = (tip_dist - 0.24, 0.0, 0.02)
        create_beveled_box("HamHead", (0.40, 0.40, 0.80), stone_s, parent=wroot, godot_pos=hp, bevel=0.045, bevel_segs=2)
        create_lathe("HamTopSpike", [(0.082, 0.0), (0.012, 0.28)], tip, parent=wroot, godot_pos=(hp[0] + 0.20, 0.0, hp[2]), axis="X", segs=8)
        for s in (-1.0, 1.0):
            create_lathe(f"HamSideSp_{int(s)}", [(0.075, 0.0), (0.012, 0.22)], tip, parent=wroot, godot_pos=(hp[0], 0.0, hp[2] + s * 0.40), rot_deg_godot=(s * 90.0, 0.0, 0.0), segs=8)
            create_lathe(f"HamCapSp_{int(s)}", [(0.055, 0.0), (0.010, 0.15)], gold, parent=wroot, godot_pos=(hp[0], s * 0.20, hp[2]), rot_deg_godot=(0.0, 0.0, 0.0 if s > 0 else 180.0), segs=8)

    elif hero_id == "gale":
        # Crescent Wind Glaive
        sea_s = make_mat("Mat_ArmorSea", (0.42, 0.64, 0.66), rough=0.26, metal=0.84)
        create_loft_tube("GlaiveShaft", [(shaft_pt(0.04), 0.040, 0.040), (shaft_pt(0.70), 0.036, 0.036)], sea_s, parent=wroot, segs=10, subsurf=0)
        # Gracefully swept double-curved crescent glaive blade!
        glaive_st = [
            (shaft_pt(0.68), 0.026, 0.06),
            ((tip_dist - 0.48, 0.0, -0.04), 0.024, 0.15),
            ((tip_dist - 0.24, 0.0, -0.14), 0.020, 0.17),
            ((tip_dist - 0.04, 0.0, -0.22), 0.014, 0.10),
            ((tip_dist + 0.08, 0.0, -0.10), 0.006, 0.014),
        ]
        create_loft_tube("GlaiveBlade", glaive_st, tip, parent=wroot, segs=6, subsurf=1)

    elif hero_id == "prism":
        # Golden Star-Crystal Lance
        v_shaft = make_mat("Mat_ArmorViolet", (0.38, 0.24, 0.50), rough=0.34, metal=0.68)
        gem = make_mat("Mat_GemGlow", (0.96, 0.42, 1.0), rough=0.10, metal=0.35, emit_rgba=(0.94, 0.38, 1.0), emit_strength=2.2)
        create_loft_tube("StarShaft", [(shaft_pt(0.04), 0.046, 0.046), (shaft_pt(0.66), 0.040, 0.040)], v_shaft, parent=wroot, segs=10, subsurf=0)
        gp = shaft_pt(0.66)
        create_beveled_box("WingGuard", (0.14, 0.10, 0.48), gold, parent=wroot, godot_pos=gp, bevel=0.02)
        create_sphere("GuardGem", 0.075, gem, parent=wroot, godot_pos=gp)
        blade_st = [(gp, 0.055, 0.15), (shaft_pt(0.80), 0.048, 0.19), ((tip_dist + 0.06, 0.0, 0.02), 0.008, 0.008)]
        create_loft_tube("StarBlade", blade_st, tip, parent=wroot, segs=6, subsurf=0)

    else:
        # HOOK: Fluted Golden Barbed Jousting Lance!
        create_loft_tube("LanceButt", [(shaft_pt(-0.04), 0.046, 0.046), (shaft_pt(0.24), 0.046, 0.046)], wood, parent=wroot, segs=12, subsurf=0)
        # Fluted conical gold vamplate guard
        create_lathe("Vamplate", [(0.21, -0.02), (0.17, 0.10), (0.11, 0.26), (0.095, 0.32)], gold, parent=wroot, godot_pos=shaft_pt(0.22), axis="X", segs=16)
        # Tapered golden tournament lance shaft
        create_loft_tube("LanceShaft", [(shaft_pt(0.32), 0.105, 0.105), (shaft_pt(0.84), 0.046, 0.046)], gold, parent=wroot, segs=14, subsurf=0)
        # Iconic dual cross-barbs (hooks!) + diamond lance point
        bp = shaft_pt(0.84)
        for s in (-1.0, 1.0):
            barb = [(bp, 0.038, 0.036), ((bp[0] - 0.06, 0.0, bp[2] + s * 0.22), 0.012, 0.012)]
            create_loft_tube(f"LanceBarb_{int(s)}", barb, gold, parent=wroot, segs=8, subsurf=0)
        create_loft_tube("LanceTip", [(bp, 0.078, 0.078), ((tip_dist + 0.06, 0.0, 0.02), 0.008, 0.008)], tip, parent=wroot, segs=8, subsurf=0)

    return wroot


def build_hero_glb(hero_id):
    clear_scene()
    spec = HERO_SPECS[hero_id]
    acc = spec["accent"]

    mats = {
        "barding": make_mat("Mat_Barding", (0.84, 0.18, 0.16), rough=0.52, metal=0.14),
        "armor": make_mat("Mat_Armor", (0.84, 0.86, 0.90), rough=0.24, metal=0.88),
        "gold": make_mat("Mat_Gold", (0.94, 0.76, 0.24), rough=0.22, metal=0.88),
        "leather": make_mat("Mat_Leather", (0.42, 0.24, 0.12), rough=0.72, metal=0.06),
        "skin": make_mat("Mat_Skin", (0.95, 0.78, 0.64), rough=0.68, metal=0.0),
        "dark_eye": make_mat("Mat_EyeDark", (0.07, 0.06, 0.07), rough=0.12, metal=0.1),
        "accent": make_mat("Mat_AccentGlow", acc, rough=0.20, metal=0.75, emit_rgba=acc, emit_strength=0.6),
        "weapon_tip": make_mat("Mat_WeaponTip", (min(1.0, acc[0] + 0.2), min(1.0, acc[1] + 0.2), min(1.0, acc[2] + 0.2)), rough=0.16, metal=0.90, emit_rgba=acc, emit_strength=1.4),
    }

    mount_root = make_empty("MountRoot", parent=None, godot_pos=(0.0, 0.0, 0.0))
    _build_mount(mount_root, hero_id, mats)
    _build_rider(mount_root, hero_id, mats)
    _build_weapon(hero_id, mats)

    os.makedirs(OUT_DIR, exist_ok=True)
    out_path = os.path.join(OUT_DIR, f"hero_{hero_id}.glb")
    export_glb(out_path)
    print(f"[Blender] Exported {out_path} ({os.path.getsize(out_path)} bytes)")


def main():
    for hid in HERO_SPECS.keys():
        build_hero_glb(hid)
    print(f"[Blender] All {len(HERO_SPECS)} hero GLBs exported cleanly!")


if __name__ == "__main__":
    main()
