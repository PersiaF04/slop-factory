# Colossal Tabby (Mythic, Grandma's Attic): an enormous sitting tabby on a lace doily, crowned
# with glowing thimbles, a starlight bell at its collar and a glowing yarn ball in its paws.
import math


def build(k):
    k.cyl("Doily", (0, 0.05, 0.05), 1.35, 0.1, "white", verts=40)
    for i in range(20):
        a = i / 20 * math.tau
        k.ball(f"Scallop{i}", (math.cos(a) * 1.35, 0.05 + math.sin(a) * 1.35, 0.05), 0.14, "white", (1, 1, 0.5))
    k.ball("Body", (0, 0.15, 0.85), 1, "orange", (1.05, 0.95, 0.85))
    k.ball("Chest", (0, -0.45, 0.85), 0.62, "cream", (1.1, 0.6, 1.0))
    k.ball("Head", (0, -0.25, 1.82), 0.78, "orange", (1.1, 0.95, 0.9))
    k.ball("Muzzle", (0, -0.92, 1.62), 0.3, "cream", (1.4, 0.7, 0.8))
    k.ball("Nose", (0, -1.07, 1.72), 0.07, "rose", (1.4, 1, 0.9))
    k.eyes(0.33, -0.9, 1.9, r=0.2)
    k.cheeks(0.58, -0.82, 1.62)
    k.smile((0, -1.12, 1.6), size=0.06)
    for s, side in ((1, "R"), (-1, "L")):
        k.cone(f"Ear{side}", (0.5 * s, -0.25, 2.48), 0.26, 0.04, 0.5, "orange", rot=(0, 20 * s, 0))
        k.cone(f"EarIn{side}", (0.49 * s, -0.33, 2.45), 0.17, 0.02, 0.36, "blush", rot=(0, 20 * s, 0))
        for j in range(3):
            k.tube(f"Whisker{side}{j}", [(0.3 * s, -1.0, 1.66 - j * 0.06), (0.65 * s, -1.0, 1.7 - j * 0.12), (0.95 * s, -0.92, 1.72 - j * 0.2)], 0.015, "starlight")
        for j in range(3):  # body stripes
            k.ball(f"Stripe{side}{j}", (0.98 * s, 0.1 + j * 0.32, 1.0), 0.32, "rust", (0.12, 0.13, 0.7), rot=(0, -25 * s, 0))
        k.ball(f"Paw{side}", (0.42 * s, -0.75, 0.25), 0.25, "cream", (1, 1.2, 0.7))
    for i, x in enumerate((-0.22, 0, 0.22)):
        k.ball(f"Brow{i}", (x, -0.72, 2.25), 0.22, "rust", (0.22, 0.2, 0.8), rot=(25, 0, 0))
    for i, z in enumerate((0.55, 0.85, 1.15)):
        t = (z - 0.85) / 0.85
        k.ball(f"BackStripe{i}", (0, 0.13 + 0.95 * math.sqrt(1 - t * t), z), 0.5 - i * 0.05, "rust", (1.1, 0.12, 0.17), rot=(-math.degrees(math.asin(t)), 0, 0))
    k.tube("Tail", [(0.5, 0.95, 0.35), (1.15, 0.5, 0.3), (1.15, -0.3, 0.35), (0.9, -0.85, 0.5)], 0.15, "orange", taper=False)
    k.ball("TailTip", (0.88, -0.9, 0.52), 0.17, "rust")
    k.ring("Collar", (0, -0.25, 1.22), 0.62, 0.07, "cherry", scale=(1.1, 1, 1))
    k.ball("Bell", (0, -0.95, 1.12), 0.14, "starlight", emit=4)
    k.ball("YarnBall", (0, -1.05, 0.38), 0.3, "cosmic", emit=1.5)
    for i, rot in enumerate([(30, 20, 0), (80, -30, 40), (-20, 70, 0)]):
        k.ring(f"YarnStrand{i}", (0, -1.05, 0.38), 0.3, 0.025, "magenta", rot=rot)
    for i in range(5):
        a = math.radians(90 + (i - 2) * 30)
        p = (math.cos(a) * 0.5, -0.25 - math.sin(a) * 0.3 + 0.3, 2.55 + (0.05 if i == 2 else 0))
        k.cone(f"Thimble{i}", p, 0.17, 0.13, 0.36, "thimble", rot=((-10 if i == 2 else 0), (i - 2) * 15, 0))
        k.ball(f"Gem{i}", (p[0], p[1], p[2] + 0.24), 0.11, "neon" if i % 2 else "cosmic", emit=4)
