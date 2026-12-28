# Granny Star Whale (Mythic, Planet Grandma): a plump space whale in gold reading glasses,
# her knitting stuck through a yarn bun, freckled with glowing stars.
import math


def build(k):
    k.ball("Body", (0, 0.05, 1.05), 1.0, "navy", (1.0, 0.9, 0.95))
    k.ball("Face", (0, -0.45, 0.98), 0.8, "skylight", (0.95, 0.55, 0.95))
    k.eyes(0.33, -0.84, 1.22, r=0.19)
    k.pair(k.ring, "Lens", 0, (0.33, -0.93, 1.21), 0.25, 0.028, "gold", rot=(90, 0, 0))
    k.tube("Bridge", [(-0.08, -0.93, 1.25), (0, -0.96, 1.29), (0.08, -0.93, 1.25)], 0.025, "gold", taper=False)
    k.cheeks(0.55, -0.76, 0.92)
    k.smile((0, -0.9, 0.9))
    k.pair(k.ball, "Flipper", 0, (0.98, -0.1, 0.72), 0.32, "navy", (0.45, 0.8, 1.0), rot=(0, -35, 0))
    k.pair(k.ball, "Foot", 0, (0.42, -0.35, 0.12), 0.22, "navy", (1.0, 1.25, 0.6))
    k.tube("Tail", [(0, 0.8, 0.75), (0, 1.25, 0.95), (0, 1.4, 1.45), (0, 1.25, 1.85)], 0.32, "navy")
    for s, side in ((1, "R"), (-1, "L")):
        k.ball(f"Fluke{side}", (0.32 * s, 1.23, 1.98), 0.36, "navy", (1, 0.35, 0.5), rot=(0, -25 * s, 0))
        k.ball(f"FlukeTip{side}", (0.62 * s, 1.23, 2.12), 0.1, "starlight", sub=3, emit=1.5)
    k.ball("Bun", (0, 0.15, 2.1), 0.36, "yarn")
    for i in range(5):
        k.ring(f"BunStrand{i}", (0, 0.15, 2.1), 0.36, 0.025, "rose", rot=(90, 0, i * 36))
    for s, side in ((1, "R"), (-1, "L")):
        k.cyl(f"Needle{side}", (0.0, 0.15, 2.18), 0.03, 1.1, "thimble", rot=(0, 60 * s, 0), verts=12)
        k.ball(f"Knob{side}", (0.476 * s, 0.15, 2.455), 0.07, "gold", sub=3)
    for i, (az, el) in enumerate([(60, 35), (-55, 45), (100, 15), (-110, 25), (150, 40), (-150, 10), (180, 55), (125, 60), (-90, 60), (20, 70)]):
        a, e = math.radians(az + 180), math.radians(el)
        p = (0.99 * math.cos(e) * math.sin(a), 0.05 - 0.89 * math.cos(e) * math.cos(a), 1.05 + 0.93 * math.sin(e))
        k.ball(f"Freckle{i}", p, 0.05 if i % 2 else 0.07, "starlight", sub=2, emit=1.5)
