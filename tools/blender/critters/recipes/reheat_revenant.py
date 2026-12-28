# Reheat Revenant (Mythic, The Microwave Nebula): a cute little ghost haunting a microwave
# turntable, curls of glowing steam rising off its head and reheat sparks orbiting it.
import math


def build(k):
    def lit(o, colour, emit=3.0):
        o.data.materials[0] = k.mat(colour, emit=emit)
        return o

    k.cyl("Plate", (0, 0, 0.18), 1.05, 0.08, "skylight")
    lit(k.ring("PlateRim", (0, 0, 0.22), 1.05, 0.05, "neon"), "neon", 1.5)
    for i in range(3):
        a = math.radians(90 + i * 120)
        k.ball(f"Roller{i}", (math.cos(a) * 0.65, math.sin(a) * 0.65, 0.08), 0.09, "slate", sub=2)
    k.ball("Body", (0, 0, 1.2), 0.82, "cloud", (1.0, 1.0, 1.15))
    k.cyl("Skirt", (0, 0, 0.8), 0.82, 0.8, "cloud", verts=32)
    for i in range(10):
        a = math.radians(i * 36)
        k.ball(f"Hem{i}", (math.cos(a) * 0.72, math.sin(a) * 0.72, 0.42), 0.22, "cloud", (1, 1, 1.1), sub=3)
    k.eyes(0.3, -0.75, 1.48, r=0.2)
    k.cheeks(0.54, -0.68, 1.2, 0.1)
    k.ball("Mouth", (0, -0.82, 1.18), 0.09, "ink", (1.0, 0.5, 1.2))
    k.pair(k.ball, "Arm", 0, (0.8, -0.3, 1.1), 0.2, "cloud", (0.9, 0.9, 1.3), rot=(0, -30, 0))
    for i, (x, h, c) in enumerate([(0.0, 0.85, "neon"), (0.35, 0.6, "cosmic"), (-0.35, 0.6, "orchid")]):
        pts = []
        for j in range(8):
            t = j / 7
            pts.append((x + math.sin(t * math.pi * 2 + i) * 0.12, 0.1, 2.05 + t * h - abs(x) * 0.4))
        lit(k.tube(f"Steam{i}", pts, 0.11, c), c, 1.2)
    lit(k.ring("Halo", (0, 0.1, 0.9), 1.3, 0.04, "starlight", rot=(12, 0, 0)), "starlight", 2.5)
    for i in range(5):
        a = math.radians(i * 72 + 15)
        p = (math.cos(a) * 1.3, 0.1 + math.sin(a) * 1.27, 0.9 - math.sin(a) * 0.27)
        lit(k.ball(f"Ember{i}", p, 0.09, ("amber", "neon", "jelly", "cosmic", "gold")[i], sub=2),
            ("amber", "neon", "jelly", "cosmic", "gold")[i], 3.0)
