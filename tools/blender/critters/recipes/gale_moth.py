# Gale Moth (Rare, Meadow): a fluffy moth with a cloud ruff and gust-swirl patterned wings.
import math


def build(k):
    k.ball("Body", (0, 0, 1.05), 0.9, "lilac", (1.0, 0.9, 1.0))
    for i in range(12):  # the cloud ruff round its middle
        a = i / 12 * math.tau
        k.ball(f"Ruff{i}", (math.sin(a) * 0.86, -math.cos(a) * 0.8, 0.74), 0.25, "cloud")
    for i, (x, z) in enumerate(((0, 2.0), (0.18, 1.94), (-0.18, 1.94))):
        k.ball(f"Tuft{i}", (x, 0.05, z), 0.17, "cloud")
    k.eyes(0.32, -0.7, 1.3, r=0.19)
    k.cheeks(0.52, -0.64, 1.05)
    k.smile((0, -0.8, 1.08))
    for s, side in ((1, "R"), (-1, "L")):
        k.tube(f"Antenna{side}", [(0.28 * s, 0.0, 1.85), (0.45 * s, -0.05, 2.25), (0.72 * s, -0.12, 2.42)],
               0.04, "plum", taper=False)
        k.ball(f"Feather{side}", (0.6 * s, -0.1, 2.33), 0.3, "plum", (0.45, 0.15, 1.0), rot=(0, 58 * s, 0))
        # Wings: a sky rim behind a skylight face, each with a white gust swirl and a sun dot.
        for w, (x, z, r, sz, tilt) in enumerate(((1.1, 1.6, 0.85, 0.75, -30), (0.9, 0.72, 0.55, 0.8, 28))):
            k.ball(f"Wing{w}{side}", (x * s, 0.46, z), r, "skylight", (1.0, 0.08, sz), rot=(0, tilt * s, 0))
            k.ball(f"WingRim{w}{side}", (x * s, 0.5, z), r * 1.1, "sky", (1.0, 0.08, sz), rot=(0, tilt * s, 0))
            sx, sr = (x + 0.1) * s, r * 0.42
            for face, y in (("F", 0.38), ("B", 0.59)):  # the swirl shows on both faces of the wing
                spiral = [(sx + math.cos(t * 9) * (0.04 + t * sr) * s, y, z + math.sin(t * 9) * (0.04 + t * sr))
                          for t in (i / 17 for i in range(18))]
                k.tube(f"Swirl{w}{side}{face}", spiral, sr * 0.17, "white")
                k.ball(f"SwirlDot{w}{side}{face}", (sx, y, z), sr * 0.22, "sun", (1.0, 0.5, 1.0))
        k.ball(f"Foot{side}", (0.34 * s, -0.25, 0.14), 0.19, "plum", (1.0, 1.25, 0.6))
