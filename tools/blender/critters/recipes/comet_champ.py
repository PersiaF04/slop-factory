# Comet Champion (Mythic, Saturn's Ring Road): a blazing comet on the winner's podium, crowned,
# medalled and trailing a three-colour flame tail.
import math


def build(k):
    def lit(o, colour, emit=3.0):
        o.data.materials[0] = k.mat(colour, emit=emit)
        return o

    k.cyl("Podium", (0, 0.1, 0.22), 1.0, 0.44, "gold", rot=(0, 0, 45), verts=4)
    k.cyl("PodiumTop", (0, 0.1, 0.46), 0.9, 0.06, "white", rot=(0, 0, 45), verts=4)
    k.ball("PodiumStar", (0, -0.6, 0.24), 0.14, "white", (1, 0.3, 1), sub=3)
    for i, (col, r, x) in enumerate([("amber", 0.62, 0.0), ("magenta", 0.42, 0.55), ("neon", 0.42, -0.55)]):
        pts = [(x * 0.3, 0.35, 1.35), (x * 0.7, 1.05, 1.5), (x, 1.75, 1.8), (x * 0.9, 2.35, 2.2)]
        lit(k.tube(f"Flame{i}", pts, r, col), col, 1.5 if col == "amber" else 3.0)
    for i, (x, z, h) in enumerate([(0, 2.05, 0.6), (0.28, 1.95, 0.45), (-0.28, 1.95, 0.45)]):
        lit(k.cone(f"Flare{i}", (x, 0.3, z), 0.22, 0.0, h, "orange", rot=(-35, x * 40, 0), verts=12), "orange", 1.2)
    k.ball("Body", (0, 0, 1.25), 0.78, "sun")
    k.eyes(0.29, -0.72, 1.38, r=0.19)
    k.cheeks(0.52, -0.66, 1.12, 0.1)
    k.smile((0, -0.77, 1.12), 0.08)
    k.pair(k.ball, "Foot", 0, (0.32, -0.25, 0.55), 0.18, "orange", (1.0, 1.3, 0.55))
    k.pair(k.ball, "Arm", 0, (0.72, -0.45, 1.25), 0.17, "sun", (0.9, 0.9, 1.2), rot=(0, -35, 0))
    k.ring("Crown", (0, -0.05, 1.98), 0.36, 0.08, "gold")
    for i in range(5):
        a = math.radians(90 + i * 72)
        x, y = math.cos(a) * 0.36, math.sin(a) * 0.36
        k.cone(f"Point{i}", (x, y, 2.16), 0.1, 0.0, 0.32, "gold", verts=8)
        lit(k.ball(f"Gem{i}", (x * 1.05, y * 1.05, 2.0), 0.06, ("neon", "jelly", "cosmic", "neon", "jelly")[i], sub=2),
            ("neon", "jelly", "cosmic", "neon", "jelly")[i], 2.0)
    for i in range(6):
        a = math.radians(i * 60)
        lit(k.ball(f"Spark{i}", (math.cos(a) * 1.35, 0.3 + math.sin(a) * 0.3, 1.3 + math.sin(a) * 0.5), 0.07,
                   "starlight", sub=2), "starlight", 3.0)
