# Void Bounce Cat (Mythic, Black Hole Bouncy Castle): a starry void cat with neon eyes, sitting
# on its own little bouncy castle under a cosmic halo.
import math


def build(k):
    g = lambda c, e=3: k.mat(c, emit=e)
    k.cyl("Castle", (0, 0, 0.225), 1.15, 0.45, "cosmic", verts=8, rot=(0, 0, 22.5))
    k.ring("Bumper", (0, 0, 0.45), 1.02, 0.17, "jelly")
    for (x, y, h) in ((0.82, 0.55, 1.0), (-0.82, 0.55, 1.0), (0.92, -0.38, 0.55), (-0.92, -0.38, 0.55)):
        k.cyl("Turret", (x, y, 0.2 + h / 2), 0.2, h, "violet")
        k.ring("TurretBand", (x, y, 0.2 + h * 0.75), 0.205, 0.04, "sun")
        k.cone("Roof", (x, y, 0.2 + h + 0.18), 0.27, 0.0, 0.4, "neon").data.materials[0] = g("neon", 1.5)
    k.ball("Body", (0, 0, 0.98), 0.55, "void", (1, 0.9, 1.0))
    k.ball("Head", (0, -0.1, 1.65), 0.55, "void", (1.1, 0.95, 0.92))
    k.pair(k.ball, "Paw", 0, (0.22, -0.35, 0.55), 0.16, "void", (1, 1.2, 0.7))
    k.pair(k.cone, "Ear", 0, (0.3, -0.1, 2.07), 0.2, 0.02, 0.45, "void", rot=(0, 20, 0))
    for s in (1, -1):
        k.ball("EarIn", (0.31 * s, -0.19, 2.07), 0.12, "neon", (0.8, 0.3, 1.3), rot=(0, 20 * s, 0)).data.materials[0] = g("neon", 1.5)
    k.eyes(0.23, -0.56, 1.7, r=0.17)
    k.pair(k.ring, "EyeGlow", 0, (0.23, -0.56, 1.7), 0.17, 0.03, "neon", rot=(90, 0, 0), scale=(0.95, 1, 1.15))
    for o in k.root.children:
        if o.name.startswith("EyeGlow"):
            o.data.materials[0] = g("neon", 2)
    k.ball("Nose", (0, -0.62, 1.58), 0.05, "pink", (1.2, 0.8, 0.9), sub=3)
    k.smile((0, -0.61, 1.51), 0.065, colour="pink")
    k.cheeks(0.38, -0.55, 1.53, r=0.08, colour="jelly")
    k.ring("Collar", (0, -0.02, 1.28), 0.47, 0.06, "neon", scale=(1, 0.92, 1)).data.materials[0] = g("neon", 2)
    k.ball("Bell", (0, -0.5, 1.2), 0.09, "starlight", sub=3, emit=3)
    k.tube("Tail", [(0, 0.42, 0.7), (0.35, 0.75, 0.9), (0.5, 0.72, 1.45), (0.3, 0.6, 1.8), (0.1, 0.62, 1.92)], 0.1, "void")
    k.ball("TailStar", (0.08, 0.62, 1.95), 0.13, "starlight", sub=3, emit=4)
    k.ring("Halo", (0, -0.05, 2.5), 0.42, 0.04, "cosmic", rot=(15, 0, 0)).data.materials[0] = g("cosmic", 1)
    for i, (az, el, o) in enumerate([(40, 30, 0), (-60, 50, 0), (150, 20, 0), (-140, 45, 0), (100, 0, 1), (-110, -20, 1), (170, -10, 1), (60, -35, 1)]):
        a, e = math.radians(az + 180), math.radians(el)
        c, r = ((0, -0.1, 1.65), 0.53) if o == 0 else ((0, 0, 0.98), 0.52)
        k.ball(f"Star{i}", (c[0] + r * math.cos(e) * math.sin(a), c[1] - r * math.cos(e) * math.cos(a), c[2] + r * math.sin(e)), 0.035, "starlight", sub=2, emit=4)
