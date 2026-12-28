# Goose King (Mythic, The Brainrot Core): a chubby white goose that crowned itself, in a royal
# cape, honking, with a glowing jewelled crown and a starlight sceptre.
import math


def build(k):
    k.ball("Body", (0, 0.1, 0.85), 0.85, "white", (1.0, 1.2, 0.85))
    k.ball("Belly", (0, -0.45, 0.75), 0.5, "cloud", (1.1, 0.7, 0.9))
    k.tube("Neck", [(0, -0.2, 1.3), (0, -0.4, 1.6), (0, -0.45, 1.85)], 0.3, "white", taper=False)
    k.ball("Head", (0, -0.45, 1.98), 0.5, "white")
    k.cone("BeakTop", (0, -1.12, 1.92), 0.19, 0.03, 0.5, "orange", rot=(84, 0, 0))
    k.cone("BeakLow", (0, -1.05, 1.76), 0.13, 0.02, 0.36, "amber", rot=(102, 0, 0))
    k.eyes(0.2, -0.86, 2.1, r=0.14)
    k.cheeks(0.34, -0.82, 1.86)
    k.mat("gold", rough=0.25)
    k.cyl("Crown", (0, -0.45, 2.55), 0.3, 0.24, "gold")
    for i in range(6):
        a = i / 6 * math.tau + math.pi / 2
        p = (math.cos(a) * 0.27, -0.45 - math.sin(a) * 0.27, 2.76)
        k.cone(f"Spike{i}", p, 0.09, 0.0, 0.24, "gold")
        k.ball(f"Gem{i}", (p[0], p[1], p[2] + 0.14), 0.06, "neon" if i % 2 else "jelly", emit=4)
    k.ball("CrownGem", (0, -0.76, 2.55), 0.09, "cosmic", (1, 0.6, 1), emit=4)
    # royal cape with an ermine collar
    k.ball("Cape", (0, 0.42, 0.9), 1, "cherry", (0.92, 1.08, 0.82))
    k.ball("Crest", (0, 1.47, 1.0), 0.24, "gold", (1, 0.3, 1.1))
    for j, sc in enumerate([(0.3, 0.3, 1.5), (1.5, 0.3, 0.3)]):
        k.ball(f"CrestStar{j}", (0, 1.53, 1.0), 0.2, "starlight", sc, emit=4)
    k.ring("Ermine", (0, -0.22, 1.55), 0.34, 0.13, "cloud", scale=(1.2, 1, 1))
    for i in range(6):
        a = i / 6 * math.tau
        k.ball(f"Fleck{i}", (math.cos(a) * 0.41, -0.22 + math.sin(a) * 0.34, 1.67), 0.035, "ink")
    for s, side in ((1, "R"), (-1, "L")):
        k.ball(f"Wing{side}", (0.82 * s, -0.15, 0.95), 0.42, "white", (0.4, 0.9, 0.75), rot=(0, 15 * s, 0))
        k.ball(f"Foot{side}", (0.35 * s, -0.4, 0.07), 0.24, "orange", (1.2, 1.3, 0.35))
    k.cyl("Sceptre", (1.05, -0.45, 0.95), 0.05, 1.5, "gold")
    k.ball("Orb", (1.05, -0.45, 1.82), 0.2, "starlight", emit=5)
    k.ring("OrbRing", (1.05, -0.45, 1.82), 0.26, 0.03, "cosmic", rot=(70, 0, 30))
