# Jelly Bat (Common, Crystal Canopy): a wobbly two-tier jelly pudding with bat wings and a cherry on top.
import math


def build(k):
    k.ball("Body", (0, 0, 0.78), 0.82, "jelly", (1, 1, 0.92))
    for i in range(10):
        a = math.radians(i * 36 + 18)
        if math.sin(a) < -0.75:
            continue  # leave a smooth front for the face
        k.ball(f"Flute{i}", (math.cos(a) * 0.68, math.sin(a) * 0.68, 0.72), 0.24, "jelly", (1, 1, 2.4), sub=3)
    k.ring("Rim", (0, 0, 1.38), 0.5, 0.12, "jelly")
    k.ball("Top", (0, 0, 1.5), 0.5, "jelly", (1, 1, 0.75))
    k.ball("Gloss", (-0.38, -0.5, 1.25), 0.16, "white", (0.6, 0.4, 1.2), rot=(0, 20, 0), sub=3)
    k.ball("Gloss2", (-0.2, -0.28, 1.78), 0.08, "white", (1.2, 0.6, 0.6), sub=2)
    k.ball("Cherry", (0, 0, 1.98), 0.22, "cherry")
    k.ball("CherryShine", (-0.07, -0.13, 2.06), 0.05, "white", sub=2)
    k.tube("Stem", [(0, 0, 2.15), (0.05, 0.05, 2.35), (0.18, 0.1, 2.48)], 0.03, "fern")
    k.pair(k.cone, "Ear", 0, (0.36, 0.0, 1.8), 0.16, 0.0, 0.4, "jelly", rot=(0, 25, 0))
    k.pair(k.cone, "EarIn", 0, (0.35, -0.06, 1.78), 0.09, 0.0, 0.26, "rose", rot=(0, 25, 0))
    k.eyes(0.3, -0.74, 0.98, r=0.19)
    k.cheeks(0.53, -0.66, 0.74)
    k.smile((0, -0.82, 0.78), 0.08)
    k.pair(k.cone, "Fang", 0, (0.07, -0.82, 0.7), 0.035, 0.0, 0.09, "white", rot=(180, 0, 0), verts=8)
    # scalloped bat wings: three fingers of berry jelly per side
    for s, side in ((1, "R"), (-1, "L")):
        for j, (ang, ln) in enumerate(((45, 1.0), (10, 0.95), (-25, 0.75))):
            a = math.radians(ang)
            x, z = 0.7 + math.cos(a) * ln * 0.55, 1.0 + math.sin(a) * ln * 0.55
            k.ball(f"Wing{side}{j}", (x * s, 0.15, z), ln * 0.55, "berry", (1, 0.18, 0.55), rot=(0, -ang * s, 0), sub=3)
        k.tube(f"WingBone{side}", [(0.6 * s, 0.12, 1.05), (0.95 * s, 0.12, 1.45), (1.12 * s, 0.12, 1.42)], 0.05, "rose")
    k.pair(k.ball, "Foot", 0, (0.32, -0.3, 0.07), 0.16, "berry", (1, 1.3, 0.5), sub=3)
