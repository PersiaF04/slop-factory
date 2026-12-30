# Wobblewing Moth (Rare, Crystal Canopy): a fluffy butter moth with wobbly jelly-blob wings and gumdrop antennae.
import math


def wing(k, name, s, cx, cz, r, base, rim, spot):
    k.ball(f"{name}", (cx * s, 0.35, cz), r, base, (1, 0.2, 0.85), sub=3)
    for j in range(9):
        a = math.radians(j * 40)
        k.ball(f"{name}Wob{j}", ((cx + math.cos(a) * r * 0.9) * s, 0.35, cz + math.sin(a) * r * 0.78),
               r * 0.32, rim, (1, 0.5, 1), sub=3)
    for j, (dx, dz, rr) in enumerate(((0.1, 0.15, 0.22), (-0.2, -0.15, 0.15), (0.3, -0.25, 0.12))):
        k.ball(f"{name}Spot{j}", ((cx + dx * r * 2) * s, 0.29, cz + dz * r * 2), rr * r * 2, spot, (1, 0.25, 1), sub=2)


def build(k):
    k.ball("Body", (0, 0.1, 0.9), 0.62, "butter", (1, 0.95, 1.2))
    k.ball("Abdomen", (0, 0.45, 0.55), 0.48, "honey", (0.9, 1.1, 0.9))
    k.ball("Head", (0, -0.15, 1.65), 0.52, "butter", (1.15, 1, 0.95))
    for i in range(10):
        a = math.radians(i * 36)
        k.ball(f"Ruff{i}", (math.cos(a) * 0.5, -0.05 + math.sin(a) * 0.42, 1.25), 0.2, "cream", sub=3)
    k.eyes(0.25, -0.58, 1.72, r=0.17)
    k.cheeks(0.43, -0.53, 1.5, 0.08)
    k.smile((0, -0.65, 1.52), 0.06)
    for s, side in ((1, "R"), (-1, "L")):
        k.tube(f"Antenna{side}", [(0.18 * s, -0.25, 2.05), (0.3 * s, -0.35, 2.35), (0.5 * s, -0.3, 2.45)], 0.04, "cocoa")
        k.ball(f"Gumdrop{side}", (0.52 * s, -0.3, 2.48), 0.11, "jelly", (1, 1, 0.85), sub=3)
        k.cone(f"GumdropTop{side}", (0.52 * s, -0.3, 2.56), 0.1, 0.03, 0.1, "jelly", verts=12)
        wing(k, f"WingUp{side}", s, 0.95, 1.5, 0.55, "lilac", "orchid", "jelly")
        wing(k, f"WingLo{side}", s, 0.72, 0.62, 0.38, "lilac", "orchid", "gummy")
    k.pair(k.ball, "Arm", 0, (0.38, -0.45, 0.95), 0.13, "cream", (0.9, 0.9, 1.3), sub=3)
    k.pair(k.ball, "Foot", 0, (0.28, -0.3, 0.1), 0.17, "honey", (1, 1.3, 0.6), sub=3)
