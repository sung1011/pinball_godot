"""Blender 4.0 generator for 6 sculpted medieval battle & arena prop GLBs in Pinball Godot.

Run via:
  blender --background --python tools/blender/build_arena_props_glb.py

Exports to assets/models/props/:
  - holy_bell.glb       (Control Point Bronze Shrine Bell)
  - joust_post.glb      (Eight-Kill / Polo Tournament Jousting Post)
  - stone_pillar.glb    (Control Point Stone Barricade Pillar)
  - golden_crown.glb    (Boss / Kill-Streak / Bounty King 5-Point Royal Crown)
  - royal_chalice.glb   (Eight-Kill Levitating Holy Chalice Pickup)
  - pinball_bumper.glb  (Royal Pinball Ornate Brass Bell Bumper)
"""

import os
import sys
import math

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
    export_glb,
)

REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "models", "props")


def build_holy_bell():
    clear_scene()
    root = make_empty("HolyBell")
    bronze = make_mat("Mat_MetalBronze", (0.88, 0.65, 0.24), rough=0.25, metal=0.88, emit_rgba=(1.0, 0.80, 0.28), emit_strength=0.22)
    gold = make_mat("Mat_GoldTrim", (0.96, 0.80, 0.30), rough=0.20, metal=0.92)
    oak = make_mat("Mat_WoodOak", (0.42, 0.26, 0.13), rough=0.72, metal=0.04)

    # Classic lathed medieval cathedral bell silhouette (radius 1.05 at flared mouth)
    profile = [
        (0.95, 0.06),
        (1.06, 0.12),
        (1.08, 0.22),
        (0.92, 0.42),
        (0.76, 0.78),
        (0.68, 1.15),
        (0.56, 1.38),
        (0.32, 1.50),
        (0.16, 1.54),
    ]
    create_lathe("BellBody", profile, bronze, parent=root, segs=24, subsurf=1)
    # Decorative embossed bronze sound-bow rings
    create_lathe("BellRingLow", [(1.02, 0.26), (1.06, 0.30), (1.00, 0.34)], gold, parent=root, segs=24)
    create_lathe("BellRingHigh", [(0.70, 1.16), (0.74, 1.20), (0.68, 1.24)], gold, parent=root, segs=24)
    # Crown loop + wooden hanging yoke + clapper sphere
    create_sphere("BellCrown", 0.24, gold, parent=root, godot_pos=(0.0, 1.62, 0.0), scale_godot=(1.1, 0.9, 1.1))
    create_beveled_box("BellYoke", (1.28, 0.22, 0.34), oak, parent=root, godot_pos=(0.0, 1.76, 0.0), bevel=0.03)
    create_sphere("BellClapper", 0.22, gold, parent=root, godot_pos=(0.0, 0.16, 0.0))

    export_glb(os.path.join(OUT_DIR, "holy_bell.glb"))


def build_joust_post():
    clear_scene()
    root = make_empty("JoustPost")
    stone = make_mat("Mat_StoneBase", (0.56, 0.52, 0.46), rough=0.80, metal=0.04)
    oak = make_mat("Mat_WoodOak", (0.46, 0.28, 0.14), rough=0.70, metal=0.06)
    iron = make_mat("Mat_ArmorIron", (0.28, 0.30, 0.35), rough=0.34, metal=0.86)
    gold = make_mat("Mat_GoldFinial", (0.94, 0.76, 0.26), rough=0.22, metal=0.90)

    # Stepped octagonal medieval stone plinth
    create_lathe("StonePlinth", [(1.08, 0.0), (1.06, 0.22), (0.96, 0.34)], stone, parent=root, segs=8)
    # Turned timber column with slight taper
    create_lathe("TimberShaft", [(0.92, 0.30), (0.88, 1.0), (0.84, 1.62), (0.90, 1.70)], oak, parent=root, segs=16)
    # Twin riveted wrought-iron bands
    for ry in (0.58, 1.30):
        create_lathe(f"IronBand_{int(ry*100)}", [(0.93, ry - 0.08), (0.96, ry), (0.93, ry + 0.08)], iron, parent=root, segs=16)
        for ri in range(8):
            a = 2.0 * math.pi * ri / 8.0
            create_sphere(f"Rivet_{int(ry*100)}_{ri}", 0.045, iron, parent=root, godot_pos=(math.cos(a) * 0.96, ry, math.sin(a) * 0.96), segs=6, rings=5)
    # Turned golden finial spire
    create_lathe("GoldFinial", [(0.38, 1.68), (0.22, 1.78), (0.30, 1.94), (0.14, 2.12), (0.02, 2.26)], gold, parent=root, segs=16, subsurf=1)

    export_glb(os.path.join(OUT_DIR, "joust_post.glb"))


def build_stone_pillar():
    clear_scene()
    root = make_empty("StonePillar")
    stone = make_mat("Mat_StoneWall", (0.60, 0.56, 0.49), rough=0.80, metal=0.04)
    iron = make_mat("Mat_ArmorIron", (0.26, 0.28, 0.32), rough=0.36, metal=0.82)
    gold = make_mat("Mat_GoldCap", (0.92, 0.74, 0.26), rough=0.24, metal=0.88)

    # Capsule-proportioned medieval stone barricade (2.2m wide x 1.2m deep x 1.45m tall)
    create_beveled_box("PlinthBase", (2.28, 0.26, 1.28), stone, parent=root, godot_pos=(0.0, 0.13, 0.0), bevel=0.04)
    create_beveled_box("StoneBody", (2.06, 1.06, 1.14), stone, parent=root, godot_pos=(0.0, 0.76, 0.0), bevel=0.08, bevel_segs=3)
    for ex in (-0.54, 0.54):
        create_lathe(f"EndCol_{int(ex*100)}", [(0.58, 0.22), (0.56, 1.28)], stone, parent=root, godot_pos=(ex, 0.0, 0.0), segs=14)
    create_beveled_box("IronCrown", (2.24, 0.16, 1.24), iron, parent=root, godot_pos=(0.0, 1.34, 0.0), bevel=0.03)
    create_lathe("CenterOrb", [(0.26, 1.40), (0.18, 1.48), (0.24, 1.66), (0.04, 1.84)], gold, parent=root, segs=14, subsurf=1)

    export_glb(os.path.join(OUT_DIR, "stone_pillar.glb"))


def build_golden_crown():
    clear_scene()
    root = make_empty("GoldenCrown")
    gold = make_mat("Mat_GoldCrown", (1.0, 0.84, 0.16), rough=0.18, metal=0.92, emit_rgba=(1.0, 0.78, 0.14), emit_strength=0.95)
    ruby = make_mat("Mat_GemRuby", (0.96, 0.16, 0.22), rough=0.12, metal=0.25, emit_rgba=(1.0, 0.20, 0.24), emit_strength=1.8)

    # Circlet band
    create_lathe("CrownBand", [(0.24, 0.0), (0.27, 0.06), (0.26, 0.14), (0.23, 0.16)], gold, parent=root, segs=20)
    # 5 Royal Spires + pearl tips + ruby studs
    for i in range(5):
        ang = 2.0 * math.pi * i / 5.0
        cx, cz = math.cos(ang) * 0.25, math.sin(ang) * 0.25
        spire = [((cx, 0.13, cz), 0.048, 0.036), ((cx * 1.12, 0.32, cz * 1.12), 0.018, 0.016)]
        create_loft_tube(f"Spire_{i}", spire, gold, parent=root, segs=8, subsurf=0)
        create_sphere(f"Pearl_{i}", 0.036, gold, parent=root, godot_pos=(cx * 1.14, 0.35, cz * 1.14), segs=8, rings=6)
        create_sphere(f"Ruby_{i}", 0.038, ruby, parent=root, godot_pos=(cx * 1.08, 0.08, cz * 1.08), segs=8, rings=6)

    export_glb(os.path.join(OUT_DIR, "golden_crown.glb"))


def build_royal_chalice():
    clear_scene()
    root = make_empty("RoyalChalice")
    gold = make_mat("Mat_GoldChalice", (0.98, 0.80, 0.24), rough=0.20, metal=0.92, emit_rgba=(1.0, 0.78, 0.20), emit_strength=0.35)
    gem = make_mat("Mat_GlowCore", (0.26, 0.92, 0.54), rough=0.10, metal=0.30, emit_rgba=(0.24, 0.96, 0.56), emit_strength=2.0)

    profile = [
        (0.28, 0.0),
        (0.24, 0.07),
        (0.10, 0.14),
        (0.08, 0.28),
        (0.14, 0.36),
        (0.08, 0.44),
        (0.16, 0.54),
        (0.32, 0.72),
        (0.36, 0.92),
        (0.33, 0.94),
    ]
    create_lathe("ChaliceCup", profile, gold, parent=root, segs=20, subsurf=1)
    create_sphere("ChaliceJewel", 0.20, gem, parent=root, godot_pos=(0.0, 0.94, 0.0), scale_godot=(1.0, 1.3, 1.0))

    export_glb(os.path.join(OUT_DIR, "royal_chalice.glb"))


def build_pinball_bumper():
    clear_scene()
    root = make_empty("PinballBumper")
    brass = make_mat("Mat_GoldBrass", (0.95, 0.76, 0.22), rough=0.22, metal=0.88, emit_rgba=(1.0, 0.72, 0.16), emit_strength=0.40)
    enamel = make_mat("Mat_BardingEnamel", (0.86, 0.22, 0.18), rough=0.24, metal=0.35, emit_rgba=(1.0, 0.34, 0.16), emit_strength=0.55)
    glow = make_mat("Mat_GlowDome", (1.0, 0.94, 0.48), rough=0.12, metal=0.20, emit_rgba=(1.0, 0.90, 0.32), emit_strength=1.8)

    # Stepped brass column + mushroom bumper cap + glowing crown dome
    create_lathe("BumperBase", [(1.18, 0.0), (1.12, 0.18), (0.82, 0.30), (0.76, 0.92), (1.16, 1.05), (1.22, 1.24), (1.06, 1.38)], brass, parent=root, segs=22, subsurf=1)
    create_lathe("BumperCap", [(1.14, 1.18), (1.16, 1.34), (0.84, 1.54), (0.46, 1.62)], enamel, parent=root, segs=22, subsurf=1)
    create_sphere("BumperCrown", 0.42, glow, parent=root, godot_pos=(0.0, 1.56, 0.0), scale_godot=(1.0, 0.65, 1.0))

    export_glb(os.path.join(OUT_DIR, "pinball_bumper.glb"))


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    builders = [
        ("holy_bell.glb", build_holy_bell),
        ("joust_post.glb", build_joust_post),
        ("stone_pillar.glb", build_stone_pillar),
        ("golden_crown.glb", build_golden_crown),
        ("royal_chalice.glb", build_royal_chalice),
        ("pinball_bumper.glb", build_pinball_bumper),
    ]
    for fname, fn in builders:
        fn()
        path = os.path.join(OUT_DIR, fname)
        print(f"[Blender] Exported {path} ({os.path.getsize(path)} bytes)")
    print("[Blender] All 6 sculpted arena prop GLBs exported cleanly!")


if __name__ == "__main__":
    main()
