# Cosmos Kite Drake (Legendary, The Final Kite): a starry little dragon whose wings are diamond
# kites, with a glowing kite-spine crest and a kite on the end of its tail.
import math


def build(k):
    g = lambda c, e=1.0: k.mat(c, emit=e)
    k.ball("Body", (0, 0.05, 0.82), 0.72, "dusk")
    k.ball("Belly", (0, -0.4, 0.8), 0.55, "butter", (1, 0.6, 1.05))
    k.ball("Head", (0, -0.15, 1.65), 0.62, "dusk")
    k.ball("Snout", (0, -0.68, 1.47), 0.26, "lilac", (1.2, 0.8, 0.8))
    k.eyes(0.25, -0.7, 1.76, r=0.18)
    k.cheeks(0.43, -0.6, 1.52, r=0.08)
    k.smile((0, -0.885, 1.44), 0.06)
    k.pair(k.cone, "Horn", 0, (0.28, 0.05, 2.17), 0.1, 0.02, 0.38, "starlight", rot=(-25, 22, 0), verts=16)
    for i, (a, r) in enumerate([(5, 0.19), (45, 0.17), (85, 0.15), (125, 0.13)]):
        y, z = -0.15 + 0.6 * math.sin(math.radians(a)), 1.65 + 0.6 * math.cos(math.radians(a))
        if a > 100:
            y, z = 0.3, 1.22
        k.cyl(f"Crest{i}", (0, y + 0.05, z), r, 0.05, "neon", rot=(0, 90, 0), verts=4, scale=(1.3, 0.8, 1)).data.materials[0] = g("neon")
    for s, side in ((1, "R"), (-1, "L")):
        rot = (90, 25 * s, 0)
        k.cyl(f"Wing{side}", (1.0 * s, 0.4, 1.45), 0.75, 0.05, "sky", rot=rot, verts=4, scale=(0.8, 1.25, 1))
        k.cyl(f"WingStar{side}", (1.0 * s, 0.35, 1.45), 0.42, 0.04, "cosmic", rot=rot, verts=4, scale=(0.8, 1.25, 1)).data.materials[0] = g("cosmic", 0.6)
        k.cyl(f"SparV{side}", (1.0 * s, 0.32, 1.45), 0.025, 1.85, "starlight", rot=(0, 25 * s, 0), verts=8)
        k.cyl(f"SparH{side}", (1.0 * s, 0.32, 1.45), 0.025, 0.95, "starlight", rot=(0, 90 + 25 * s, 0), verts=8)
    k.pair(k.ball, "Arm", 0, (0.6, -0.42, 0.95), 0.14, "dusk", sub=3)
    k.pair(k.ball, "Foot", 0, (0.36, -0.35, 0.12), 0.2, "dusk", (1.0, 1.3, 0.6))
    k.tube("Tail", [(0, 0.7, 0.55), (0.35, 1.15, 0.3), (0.75, 1.4, 0.45), (0.95, 1.5, 0.9)], 0.22, "dusk")
    k.cyl("TailKite", (0.95, 1.5, 1.08), 0.2, 0.05, "neon", rot=(90, 0, 0), verts=4, scale=(0.8, 1.3, 1)).data.materials[0] = g("neon")
    for i, (az, z) in enumerate([(40, 0.95), (-50, 0.75), (160, 0.7), (-150, 1.0), (110, 0.6)]):
        a = math.radians(az + 180)
        k.ball(f"Star{i}", (0.7 * math.sin(a), 0.05 - 0.7 * math.cos(a), z), 0.04, "starlight", sub=2, emit=1.5)
