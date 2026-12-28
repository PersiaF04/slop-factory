# Cloudburst Yak (Legendary, Storm Peak): a hulking storm-cloud yak with golden horns, a lightning crest and a rain halo.
import math
from mathutils import Vector

HEIGHT = 2.7


def seg(k, name, a, b, r1, r2, colour, flat=0.45):
    a, b = Vector(a), Vector(b)
    rot = [math.degrees(x) for x in (b - a).to_track_quat("Z", "Y").to_euler()]
    k.cone(name, (a + b) / 2, r1, r2, (b - a).length, colour, rot=rot, verts=4, scale=(1, flat, 1))


def build(k):
    k.ball("Body", (0, 0.25, 1.05), 0.95, "storm", (1.25, 1.05, 0.9))
    for i, (x, y, z, r) in enumerate([
        (0.85, 0.0, 1.35, 0.5), (-0.85, 0.0, 1.35, 0.5), (1.0, 0.45, 0.9, 0.5), (-1.0, 0.45, 0.9, 0.5),
        (0.45, 0.4, 1.8, 0.5), (-0.45, 0.4, 1.8, 0.5), (0, 0.85, 1.4, 0.55), (0.6, 0.8, 0.7, 0.45),
        (-0.6, 0.8, 0.7, 0.45), (0.55, -0.35, 0.75, 0.42), (-0.55, -0.35, 0.75, 0.42),
    ]):
        k.ball(f"Puff{i}", (x, y, z), r, "storm" if i % 3 else "cloudshade", sub=3)
    # face: a pale muzzle peeking out under a cloudy fringe
    k.ball("Face", (0, -0.55, 1.2), 0.62, "fog", (1.1, 0.75, 0.95))
    k.ball("Snout", (0, -1.0, 0.98), 0.34, "cream", (1.35, 0.7, 0.8))
    k.pair(k.ball, "Nostril", 0, (0.14, -1.22, 1.02), 0.05, "slate", sub=2)
    k.eyes(0.3, -1.03, 1.35, r=0.19)
    k.cheeks(0.52, -0.98, 1.08)
    k.smile((0, -1.22, 0.9), 0.07)
    for i, (x, z, r) in enumerate([(0, 1.72, 0.32), (0.32, 1.68, 0.27), (-0.32, 1.68, 0.27), (0.55, 1.55, 0.22), (-0.55, 1.55, 0.22)]):
        k.ball(f"Fringe{i}", (x, -0.75, z), r, "cloud", (1, 0.8, 0.8), sub=3)
    # golden horns curling out and up
    for s, side in ((1, "R"), (-1, "L")):
        pts = [(0.45 * s, -0.55, 1.75), (0.85 * s, -0.55, 1.85), (1.1 * s, -0.45, 2.15), (1.0 * s, -0.4, 2.45)]
        k.tube(f"Horn{side}", pts, 0.16, "gold")
    # a big lightning crest bursting up through a rain halo
    bolt = [(0.08, -0.62, 1.9), (-0.28, -0.62, 2.35), (0.12, -0.62, 2.38), (-0.2, -0.62, 2.95)]
    for i in range(3):
        seg(k, f"Crest{i}", bolt[i], bolt[i + 1], 0.27 - i * 0.04, 0.2 - i * 0.04 if i < 2 else 0.0, "sun", 0.55)
    k.ring("Halo", (0, -0.35, 2.52), 0.72, 0.05, "skylight", rot=(10, 0, 0))
    for i in range(10):
        a = math.radians(i * 36 + 18)
        x, y = math.cos(a) * 0.72, -0.35 + math.sin(a) * 0.72 * math.cos(math.radians(10))
        z = 2.52 + math.sin(a) * 0.72 * math.sin(math.radians(10))
        k.ball(f"Rain{i}", (x, y, z - 0.09), 0.075, "sky", (1, 1, 1.4), sub=2)
    # shaggy cloud skirt hanging low over stubby legs
    for i in range(12):
        a = math.radians(i * 30 + 15)
        if math.sin(a) < -0.6:
            continue
        k.ball(f"Skirt{i}", (math.cos(a) * 1.05, 0.3 + math.sin(a) * 0.85, 0.55), 0.36, "cloudshade" if i % 2 else "storm", (1, 1, 1.2), sub=3)
    for x, y, n in ((0.6, -0.3, "F"), (0.6, 0.8, "B")):
        k.pair(k.cyl, f"Leg{n}", 0, (x, y, 0.25), 0.24, 0.5, "slate", verts=16)
        k.pair(k.cyl, f"Hoof{n}", 0, (x, y, 0.06), 0.27, 0.12, "char", verts=16)
    k.tube("Tail", [(0, 1.1, 1.3), (0, 1.45, 1.3), (0, 1.6, 1.0)], 0.1, "storm")
    k.ball("TailPuff", (0, 1.62, 0.92), 0.22, "cloud", sub=3)
