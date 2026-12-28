# Drizzle Newt (Common, Storm Peak): a round sky-blue newt wearing its own little rain cloud.
import math


def build(k):
    k.ball("Body", (0, 0.45, 0.62), 0.62, "sky", (0.95, 1.25, 0.8))
    k.ball("Head", (0, -0.3, 1.25), 0.72, "sky", (1.12, 0.95, 0.9))
    k.ball("Belly", (0, -0.35, 0.62), 0.5, "skylight", (1.0, 0.7, 0.75))
    for i, (x, y, z, r) in enumerate([(0.32, 0.55, 1.05, 0.12), (-0.3, 0.75, 1.0, 0.1),
                                      (0.05, 0.95, 0.98, 0.09), (0.5, 0.95, 0.75, 0.08), (-0.55, 0.4, 0.95, 0.09)]):
        k.ball(f"Spot{i}", (x, y, z), r, "skydeep", (1, 1, 0.6), sub=3)
    k.eyes(0.34, -0.93, 1.38, r=0.2)
    k.cheeks(0.56, -0.86, 1.08)
    k.smile((0, -0.98, 1.1), 0.09)
    for y, n in ((-0.2, "Front"), (0.85, "Back")):
        k.pair(k.ball, f"Leg{n}", 0, (0.5, y, 0.2), 0.22, "sky", (1.0, 1.1, 0.85), sub=3)
        for j, a in enumerate((-35, 0, 35)):
            dx, dy = math.sin(math.radians(a)) * 0.2, -math.cos(math.radians(a)) * 0.2
            k.pair(k.ball, f"Toe{n}{j}", 0, (0.5 + dx, y + dy, 0.07), 0.075, "skylight", sub=2)
    k.tube("Tail", [(0, 1.15, 0.55), (0.1, 1.6, 0.4), (0.45, 1.85, 0.5), (0.7, 1.7, 0.75), (0.55, 1.5, 0.85)], 0.24, "sky")
    # the rain cloud hat: a wide cloud with a grey underside, raindrops dangling past the head
    for i, (x, y, z, r) in enumerate([(0, -0.25, 2.05, 0.42), (0.45, -0.2, 2.0, 0.33), (-0.45, -0.2, 2.0, 0.33),
                                      (0.78, -0.2, 1.98, 0.24), (-0.78, -0.2, 1.98, 0.24),
                                      (0.22, 0.05, 2.28, 0.3), (-0.24, 0.0, 2.25, 0.28), (0, 0.15, 2.02, 0.34)]):
        k.ball(f"Cloud{i}", (x, y, z), r, "cloud", sub=3)
    k.ball("CloudBase", (0, -0.15, 1.88), 0.5, "cloudshade", (1.85, 0.9, 0.3), sub=3)
    for i, (x, y, z) in enumerate([(0.9, -0.3, 1.55), (-0.88, -0.25, 1.6), (0.62, -0.5, 1.42), (-0.6, -0.48, 1.45)]):
        k.ball(f"Drop{i}", (x, y, z), 0.1, "skydeep", (1, 1, 1.1), sub=2)
        k.cone(f"DropTip{i}", (x, y, z + 0.12), 0.095, 0.0, 0.17, "skydeep", verts=12)
        top = 1.86 if abs(x) > 0.7 else 1.8
        k.cyl(f"DropString{i}", (x, y, (z + 0.2 + top) / 2), 0.018, top - z - 0.18, "cloudshade", verts=6)
