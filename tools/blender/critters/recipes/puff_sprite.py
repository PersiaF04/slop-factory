# Puff Sprite (Common, Meadow): a cloud with a face and a garden sprout on top.
import math


def build(k):
    k.ball("Body", (0, 0, 1.0), 0.95, "cloud", (1.0, 0.92, 0.9))
    for i, (x, y, z, r) in enumerate([
        (0.72, 0.05, 1.25, 0.48), (-0.72, 0.05, 1.25, 0.48), (0.38, 0.2, 1.72, 0.45),
        (-0.4, 0.15, 1.68, 0.42), (0.0, 0.35, 1.85, 0.4), (0.0, 0.55, 1.1, 0.55),
        (0.62, 0.3, 0.62, 0.4), (-0.62, 0.3, 0.62, 0.4),
    ]):
        k.ball(f"Puff{i}", (x, y, z), r, "cloud")
    k.ball("Belly", (0, -0.08, 0.5), 0.62, "cloudshade", (1.15, 0.9, 0.55))
    k.eyes(0.3, -0.8, 1.12)
    k.cheeks(0.5, -0.75, 0.86)
    k.smile((0, -0.86, 0.9))
    k.pair(k.ball, "Arm", 0, (0.98, -0.25, 0.85), 0.2, "cloud", (0.8, 0.8, 1.1))
    k.pair(k.ball, "Foot", 0, (0.36, -0.25, 0.1), 0.2, "cloudshade", (1.0, 1.25, 0.6))
    k.cyl("Stem", (0.02, 0.1, 2.3), 0.035, 0.35, "mint")
    k.pair(k.ball, "Leaf", 0, (0.2, 0.1, 2.48), 0.2, "mint", (1.0, 0.25, 0.5), rot=(0, -35, 0))
    k.ball("Seed", (0.02, 0.1, 2.5), 0.08, "gold")
    pts = []
    for i in range(14):
        t = i / 13
        a = t * math.pi * 2.6
        r = 0.42 * (1 - t) + 0.06
        pts.append((math.cos(a) * r, 1.0 + t * 0.25, 0.85 + math.sin(a) * r))
    k.tube("Tail", pts, 0.06, "cloudshade")
