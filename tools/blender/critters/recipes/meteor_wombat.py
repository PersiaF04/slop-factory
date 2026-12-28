# Shouting Potato (Rare, The Brainrot Core): a lumpy potato yelling at full volume, arms in the
# air, sprouts quivering and sound waves blasting out both sides.
import math


def build(k):
    k.ball("Body", (0, 0, 1.1), 0.9, "sand", (0.95, 0.85, 1.15))
    k.ball("Lump", (0.35, 0.2, 1.7), 0.45, "sand")
    k.ball("Lump2", (-0.4, 0.25, 0.7), 0.5, "sand")
    for i, (x, y, z) in enumerate([(0.75, 0.0, 1.4), (-0.7, 0.2, 1.6), (0.5, 0.55, 0.9), (-0.3, 0.6, 1.9), (0.8, 0.1, 0.75), (-0.82, -0.1, 1.0)]):
        k.ball(f"Spot{i}", (x, y, z), 0.08, "crust", (1.2, 1.2, 0.8))
    k.ball("Mouth", (0, -0.7, 0.88), 0.3, "char", (1.15, 0.5, 1.0))
    k.ball("Tongue", (0, -0.74, 0.74), 0.17, "coral", (1.2, 0.6, 0.6))
    k.ball("Teeth", (0, -0.79, 1.08), 0.2, "white", (1.2, 0.35, 0.3))
    k.eyes(0.3, -0.72, 1.45, r=0.17)
    for s, side in ((1, "R"), (-1, "L")):
        k.tube(f"Brow{side}", [(0.12 * s, -0.83, 1.7), (0.3 * s, -0.8, 1.75), (0.48 * s, -0.74, 1.82)], 0.05, "cocoa", taper=False)
        k.tube(f"Arm{side}", [(0.75 * s, -0.1, 1.2), (1.05 * s, -0.15, 1.5), (1.15 * s, -0.2, 1.9)], 0.1, "sand", taper=False)
        k.ball(f"Hand{side}", (1.17 * s, -0.2, 2.0), 0.17, "sand")
        k.cheeks(0.55, -0.62, 1.2, colour="rose")
        # sound waves ))) blasting out to each side (deliberate effect, like a halo)
        for j in range(3):
            r = 0.5 + j * 0.25
            pts = [(s * (0.65 + r * math.cos(math.radians(a))), -0.55 - 0.1 * j, 0.95 + r * math.sin(math.radians(a))) for a in (-40, -15, 15, 40)]
            k.tube(f"Wave{side}{j}", pts, 0.045, "jelly" if j % 2 else "neon", taper=False)
    for i, (x, rot) in enumerate([(-0.1, -20), (0.12, 15), (0.0, 0)]):
        k.tube(f"Sprout{i}", [(x, 0.05, 2.1), (x + rot / 200, 0.05, 2.35), (x + rot / 100, 0.05, 2.5)], 0.035, "fern", taper=False)
        k.ball(f"SproutLeaf{i}", (x + rot / 100, 0.05, 2.55), 0.09, "leaf", (1.4, 0.5, 0.8), rot=(0, rot * 2, 0))
    k.pair(k.ball, "Foot", 0, (0.36, -0.2, 0.1), 0.2, "crust", (1.0, 1.25, 0.6))
