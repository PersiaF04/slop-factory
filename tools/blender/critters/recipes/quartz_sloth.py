# Gummy Sloth (Common, Crystal Canopy): a sleepy, sugar-dusted orange gummy sloth.
import math
from mathutils import Vector


def sugar(k, name, c, rad, n, seed, zmin=-0.2):
    """Sugar crystals scattered over the front and top of an ellipsoid."""
    c, i = Vector(c), 0
    for j in range(n * 4):
        a, b = (j * 2.399 + seed) % (2 * math.pi), ((j * 0.618 + seed) % 1) * 2 - 1
        d = Vector((math.cos(a) * math.sqrt(1 - b * b), math.sin(a) * math.sqrt(1 - b * b), b))
        if d.y > 0.45 or d.z < zmin or abs(d.x) < 0.25 and d.y < -0.5 and d.z > 0.2:
            continue
        p = c + Vector((d.x * rad[0], d.y * rad[1], d.z * rad[2])) * 0.98
        k.cyl(f"{name}{i}", p, 0.045, 0.06, "white", rot=(j * 37 % 90, j * 53 % 90, 0), verts=4)
        i += 1
        if i == n:
            break


def build(k):
    k.ball("Body", (0, 0.05, 0.85), 0.8, "gummy", (1.0, 0.9, 1.1))
    k.ball("Belly", (0, -0.45, 0.75), 0.5, "butter", (1.0, 0.55, 1.05))
    k.ball("Head", (0, -0.12, 1.82), 0.6, "gummy", (1.18, 1.0, 0.9))
    k.ball("Face", (0, -0.5, 1.78), 0.46, "cream", (1.35, 0.55, 0.9))
    for s in (1, -1):
        k.ball(f"Stripe{s}", (0.27 * s, -0.68, 1.82), 0.2, "cocoa", (1.4, 0.4, 0.7), rot=(0, -22 * s, 0), sub=3)
    k.eyes(0.25, -0.76, 1.86, r=0.15)
    k.ball("Nose", (0, -0.79, 1.68), 0.08, "cocoa", (1.3, 0.9, 0.8), sub=3)
    k.cheeks(0.46, -0.66, 1.62, 0.08)
    k.smile((0, -0.8, 1.6), 0.07)
    k.ball("Tuft", (0, -0.05, 2.38), 0.14, "gummy", (1, 1, 1.3), sub=3)
    k.ball("Tuft2", (0.12, 0.0, 2.33), 0.11, "gummy", sub=3)
    # long gummy arms resting on the belly, with cream claws
    for s, side in ((1, "R"), (-1, "L")):
        k.tube(f"Arm{side}", [(0.68 * s, -0.05, 1.35), (0.78 * s, -0.4, 1.0), (0.3 * s, -0.68, 0.82)], 0.19, "gummy", taper=False)
        for j in range(3):
            k.cone(f"Claw{side}{j}", (0.22 * s - j * 0.07 * s, -0.86, 0.78 - j * 0.03), 0.04, 0.0, 0.2, "cream",
                   rot=(95, 0, 0), verts=8)
    k.pair(k.ball, "Leg", 0, (0.45, -0.45, 0.2), 0.24, "gummy", (1, 1.3, 0.8), sub=3)
    for s in (1, -1):
        for j in range(2):
            k.cone(f"Toe{s}{j}", (0.4 * s + j * 0.1 * s, -0.78, 0.15), 0.04, 0.0, 0.16, "cream", rot=(95, 0, 0), verts=8)
    sugar(k, "SugarB", (0, 0.05, 0.85), (0.8, 0.72, 0.88), 14, 0.3)
    sugar(k, "SugarH", (0, -0.12, 1.82), (0.71, 0.6, 0.54), 8, 1.7, zmin=0.25)
