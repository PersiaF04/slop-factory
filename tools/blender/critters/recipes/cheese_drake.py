# Big Cheese Drake (Mythic, Moon Bounce House): a hefty moon-cheese dragon with cheese-wedge
# wings, glowing neon back spikes and a starlight halo with a little moon.
from mathutils import Vector


def build(k):
    def lit(o, colour, emit=3.0):
        o.data.materials[0] = k.mat(colour, emit=emit)
        return o

    def hole(name, c, r, d, size):  # a dark dent on a ball of radius r centred at c
        d = Vector(d).normalized()
        k.ball(name, Vector(c) + d * r, size, "honey", (1, 1, 0.2), sub=3).rotation_euler = d.to_track_quat("Z", "Y").to_euler()

    k.ball("Body", (0, 0.2, 0.95), 0.9, "cheese")
    k.ball("Belly", (0, -0.38, 0.85), 0.62, "butter", (1.05, 0.6, 1.0))
    k.ball("Head", (0, -0.25, 1.85), 0.66, "cheese")
    k.ball("Snout", (0, -0.72, 1.64), 0.3, "butter", (1.2, 0.7, 0.62))
    for i, (d, sz) in enumerate([((0.8, 0.1, 0.2), 0.14), ((-0.75, 0.3, -0.1), 0.12), ((0.5, 0.7, -0.3), 0.11),
                                 ((-0.45, 0.8, 0.35), 0.13), ((0.2, 0.9, 0.3), 0.09), ((0.7, -0.2, -0.5), 0.08)]):
        hole(f"Hole{i}", (0, 0.2, 0.95), 0.9, d, sz)
    hole("HeadHole0", (0, -0.25, 1.85), 0.66, (0.75, 0.1, 0.5), 0.1)
    hole("HeadHole1", (0, -0.25, 1.85), 0.66, (-0.7, 0.3, 0.6), 0.08)
    k.eyes(0.29, -0.78, 1.98, r=0.19)
    k.cheeks(0.5, -0.78, 1.64, 0.09)
    k.smile((0, -0.93, 1.62), 0.08)
    for s in (1, -1):
        lit(k.cone(f"Horn{s}", (0.32 * s, -0.05, 2.45), 0.12, 0.03, 0.42, "starlight", rot=(-30, 22 * s, 0)), "starlight", 1.5)
        w = k.cyl(f"Wing{s}", (0.95 * s, 0.75, 1.75), 0.7, 0.14, "cheese", rot=(90, 0, 15 * s), verts=3)
        for p in w.data.polygons:
            p.use_smooth = False
        k.ball(f"WingHole{s}", (0.95 * s, 0.83, 1.65), 0.12, "honey", (1, 0.2, 1), sub=3)
        k.ball(f"WingHole2{s}", (1.15 * s, 0.83, 1.95), 0.08, "honey", (1, 0.2, 1), sub=3)
        k.ball(f"WingTip{s}", (1.12 * s, 0.75, 2.45), 0.1, "neon", sub=3, emit=3)
        k.ball(f"Arm{s}", (0.62 * s, -0.55, 1.0), 0.18, "cheese", (0.9, 0.9, 1.2))
        k.ball(f"Foot{s}", (0.45 * s, -0.3, 0.12), 0.26, "honey", (1.0, 1.4, 0.55))
    for i, (y, z, sz) in enumerate([(0.1, 2.48, 0.16), (0.55, 2.0, 0.2), (0.95, 1.65, 0.2), (1.12, 1.15, 0.17),
                                    (1.05, 0.65, 0.13)]):
        lit(k.cone(f"Spike{i}", (0, y, z), sz, 0.0, sz * 1.8, "neon", rot=(-20 - i * 22, 0, 0), verts=12), "neon")
    k.tube("Tail", [(0, 0.95, 0.45), (0.4, 1.45, 0.3), (0.75, 1.6, 0.55)], 0.24, "cheese")
    lit(k.cone("TailTip", (0.8, 1.62, 0.66), 0.14, 0.0, 0.32, "neon", rot=(25, 25, 0), verts=12), "neon")
    lit(k.ring("Halo", (0, 0.55, 2.25), 0.72, 0.05, "starlight", rot=(80, 0, 0)), "starlight", 3)
    k.ball("Moon", (0.55, 0.6, 2.72), 0.16, "sun", emit=2.5)
