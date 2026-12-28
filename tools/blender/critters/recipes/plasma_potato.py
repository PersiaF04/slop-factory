# Plasma Potato (Legendary, The Microwave Nebula): a nuked spud crackling with plasma: glowing
# sparks in its skin, a lightning sprout and a buzzing plasma ring.
import math


def build(k):
    def lit(o, colour, emit=3.0):
        o.data.materials[0] = k.mat(colour, emit=emit)
        return o

    k.ball("Body", (0, 0, 1.12), 0.95, "toast", (1.0, 0.88, 1.12))
    for i, (x, y, z, r) in enumerate([(0.55, 0.35, 1.85, 0.42), (-0.6, 0.25, 0.75, 0.45), (0.65, 0.3, 0.6, 0.38)]):
        k.ball(f"Lump{i}", (x, y, z), r, "toast", sub=3)
    for i, (x, y, z) in enumerate([(0.75, -0.25, 1.65), (-0.8, 0.2, 1.4), (0.3, 0.75, 1.5), (-0.4, 0.7, 0.8),
                                   (0.85, 0.3, 0.95), (-0.25, -0.65, 1.95)]):
        k.ball(f"Spot{i}", (x, y, z), 0.07, "crust", (1, 1, 0.5), sub=2)
    for i, (x, y, z, r) in enumerate([(0.88, 0.0, 1.25, 0.11), (-0.7, 0.5, 1.75, 0.1), (0.1, 0.82, 1.1, 0.12),
                                      (-0.88, -0.2, 0.95, 0.09), (0.45, 0.55, 2.0, 0.08)]):
        lit(k.ball(f"Spark{i}", (x, y, z), r, "neon", sub=2), "neon")
    k.eyes(0.3, -0.8, 1.38, r=0.19)
    k.cheeks(0.56, -0.7, 1.1, 0.1)
    k.smile((0, -0.86, 1.1), 0.08)
    k.pair(k.ball, "Arm", 0, (0.85, -0.35, 0.95), 0.18, "toast", (0.8, 0.9, 1.1))
    k.pair(k.ball, "Foot", 0, (0.36, -0.3, 0.12), 0.22, "crust", (1.0, 1.35, 0.55))
    bolt = [(0, 0.05, 2.1), (0.12, 0.05, 2.3), (-0.08, 0.05, 2.42), (0.1, 0.05, 2.62)]
    lit(k.tube("Bolt", bolt, 0.07, "cosmic", taper=False), "cosmic")
    for s in (1, -1):
        lit(k.cone(f"Flame{s}", (0.28 * s, 0.05, 2.12), 0.18, 0.0, 0.55, "violet", rot=(0, 25 * s, 0), verts=12), "violet", 1.5)
    lit(k.ball("BoltTip", (0.1, 0.05, 2.64), 0.1, "neon", sub=2), "neon")
    lit(k.ring("PlasmaRing", (0, 0.05, 1.0), 1.3, 0.06, "neon", rot=(12, 0, 0)), "neon", 2.0)
    for i in range(4):
        a = math.radians((0, 75, 115, 180)[i])
        lit(k.ball(f"Orb{i}", (math.cos(a) * 1.3, 0.05 + math.sin(a) * 1.27, 1.0 - math.sin(a) * 0.27), 0.09,
                   "starlight", sub=2), "starlight")
