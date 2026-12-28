# Ridge Hawklet (Rare, Windy Cliffs): a round baby hawk with a crest of jagged stone peaks and a
# red scarf streaming in the cliff wind.
import math

HEIGHT = 2.8


def build(k):
    k.ball("Body", (0, 0, 1.15), 1.0, "crust", (1.0, 0.9, 1.1))
    k.ball("Belly", (0, -0.42, 0.95), 0.7, "sand", (1.0, 0.7, 0.95))
    k.eyes(0.34, -0.76, 1.55, r=0.2)
    k.cheeks(0.55, -0.72, 1.32)
    k.ball("BeakBase", (0, -0.84, 1.38), 0.16, "gold", (1.1, 0.8, 0.9))
    k.cone("Beak", (0, -0.98, 1.32), 0.15, 0.0, 0.34, "gold", rot=(115, 0, 0), scale=(1.0, 0.8, 1))
    for i, (x, z, h, lean) in enumerate([(-0.36, 2.2, 0.75, -16), (0.0, 2.4, 1.0, 0), (0.34, 2.21, 0.7, 18)]):
        o = k.cone(f"Peak{i}", (x, 0.0, z), 0.36, 0.02, h, "slate", rot=(0, lean, 0), verts=5, scale=(1, 0.6, 1))
        a = math.radians(lean)
        cap = k.cone(f"Snow{i}", (x + math.sin(a) * h * 0.37, 0.0, z + math.cos(a) * h * 0.37),
                     0.125, 0.03, h * 0.26, "cloud", rot=(0, lean, 0), verts=5, scale=(1.02, 0.62, 1))
        for p in o.data.polygons[:] + cap.data.polygons[:]:
            p.use_smooth = False  # faceted like rock
    for s, side in ((1, "R"), (-1, "L")):
        k.ball(f"Brow{side}", (0.36 * s, -0.66, 1.82), 0.13, "cocoa", (1.3, 0.45, 0.4), rot=(0, -9 * s, 0))
        k.ball(f"Wing{side}", (0.95 * s, 0.1, 1.08), 0.46, "bark", (0.35, 0.85, 1.2), rot=(0, 15 * s, 0))
        k.ball(f"Foot{side}", (0.38 * s, -0.3, 0.1), 0.2, "amber", (1.0, 1.2, 0.5))
        for j, dx in enumerate((-0.12, 0.0, 0.12)):
            k.ball(f"Talon{side}{j}", ((0.38 + dx) * s, -0.52 + abs(dx) * 0.6, 0.08), 0.07, "amber", sub=2)
    for i, dx in enumerate((-0.22, 0.0, 0.22)):
        k.ball(f"Tail{i}", (dx, 0.9, 0.55), 0.22, "bark", (0.6, 1.0, 0.35), rot=(-25, dx * 80, 0))
    k.ring("Scarf", (0, 0, 0.98), 0.97, 0.15, "red", scale=(1.0, 0.92, 1.0))
    for j, path in enumerate(([(-0.62, 0.78, 1.0), (-1.0, 1.1, 1.1), (-1.38, 1.25, 1.22)],
                              [(-0.45, 0.88, 0.9), (-0.75, 1.25, 0.85), (-1.05, 1.5, 0.92)])):
        for i, (x, y, z) in enumerate(path):  # scarf ends streaming out behind
            nx, ny = path[min(i + 1, 2)][0] - path[max(i - 1, 0)][0], path[min(i + 1, 2)][1] - path[max(i - 1, 0)][1]
            k.ball(f"ScarfEnd{j}{i}", (x, y, z), 0.26 - i * 0.03, "red", (1.5, 0.3, 0.8),
                   rot=(0, 0, math.degrees(math.atan2(ny, nx))))
