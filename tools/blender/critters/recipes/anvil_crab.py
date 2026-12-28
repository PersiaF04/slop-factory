# Thimble Crab (Rare, Grandma's Attic): a coral crab wearing a dimpled silver thimble as its
# shell, with a sewing needle and red thread stuck through the top.
import math


def build(k):
    k.mat("thimble", rough=0.25)
    k.ball("Body", (0, -0.05, 0.72), 0.85, "coral", (1.15, 0.85, 0.75))
    k.ball("Belly", (0, -0.35, 0.45), 0.6, "salmon", (1.3, 0.8, 0.5))
    k.cone("Thimble", (0, 0.3, 1.5), 0.68, 0.52, 1.05, "thimble", rot=(-12, 0, 0))
    k.ball("Cap", (0, 0.41, 2.02), 0.52, "thimble", (1, 1, 0.35), rot=(-12, 0, 0))
    k.ring("Rim", (0, 0.2, 1.0), 0.68, 0.07, "stone", rot=(-12, 0, 0))
    c, s = math.cos(math.radians(12)), math.sin(math.radians(12))
    for row in range(4):
        h = -0.3 + row * 0.24
        r = 0.66 - (h + 0.52) * 0.15
        for i in range(14):
            a = (i + row * 0.5) / 14 * math.tau
            x, y = math.cos(a) * r, math.sin(a) * r
            k.ball(f"Dimple{row}_{i}", (x, 0.3 + y * c + h * s, 1.5 - y * s + h * c), 0.05, "slate", (1, 1, 1))
    k.cyl("Needle", (0.25, 0.42, 2.25), 0.03, 0.9, "fog", rot=(0, 30, 0))
    k.ring("NeedleEye", (0.47, 0.42, 2.63), 0.05, 0.015, "fog", rot=(90, 0, 30))
    k.tube("Thread", [(0.47, 0.42, 2.63), (0.75, 0.3, 2.5), (0.9, 0.5, 2.1), (0.7, 0.85, 1.8), (0.55, 1.0, 1.3)], 0.03, "red", taper=False)
    k.eyes(0.3, -0.72, 0.88, r=0.19)
    k.cheeks(0.6, -0.64, 0.66)
    k.smile((0, -0.8, 0.66), size=0.07)
    for s2, side in ((1, "R"), (-1, "L")):
        k.tube(f"Arm{side}", [(0.8 * s2, -0.3, 0.7), (1.0 * s2, -0.5, 0.85), (1.1 * s2, -0.7, 1.0)], 0.09, "coral", taper=False)
        k.ball(f"Claw{side}", (1.15 * s2, -0.8, 1.1), 0.3, "red", (0.9, 0.8, 1.0))
        k.ball(f"Pincer{side}", (1.2 * s2, -1.02, 1.3), 0.17, "red", (0.6, 1.2, 0.6), rot=(-30, 0, 0))
        k.ball(f"PincerLow{side}", (1.2 * s2, -1.02, 0.98), 0.13, "red", (0.6, 1.2, 0.6), rot=(30, 0, 0))
        for j in range(3):
            y = -0.05 + j * 0.3
            k.tube(f"Leg{side}{j}", [(0.75 * s2, y, 0.5), (1.05 * s2, y, 0.4), (1.15 * s2, y + 0.05, 0.08)], 0.07, "red")
