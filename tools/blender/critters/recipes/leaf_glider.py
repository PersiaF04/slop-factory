# Leaf Glider (Common, Meadow): a round garden critter that glides on two big leaf wings.
import math


def build(k):
    k.ball("Body", (0, 0, 1.12), 1.0, "leaf", (1.0, 0.92, 0.95))
    k.ball("Belly", (0, -0.42, 0.92), 0.68, "cream", (1.0, 0.75, 0.88))
    k.eyes(0.36, -0.77, 1.37, r=0.2)
    k.cheeks(0.58, -0.73, 1.1)
    k.smile((0, -0.92, 1.18))
    k.tube("Stalk", [(0, 0.05, 1.98), (0.05, 0.05, 2.15), (0.16, 0.05, 2.25)], 0.04, "fern", taper=False)
    k.ball("Sprig", (0.3, 0.05, 2.32), 0.2, "lime", (1.0, 0.25, 0.45), rot=(0, -30, 0))
    for s, side in ((1, "R"), (-1, "L")):
        k.ball(f"Ear{side}", (0.55 * s, 0.05, 1.95), 0.3, "leaf", (0.8, 0.45, 1.25), rot=(0, -25 * s, 0))
        k.ball(f"EarIn{side}", (0.55 * s, -0.04, 1.93), 0.19, "lime", (0.75, 0.4, 1.1), rot=(0, -25 * s, 0))
        # The leaf wing: a long oval tilted up like a glider, with a midrib and veins.
        k.ball(f"Wing{side}", (1.45 * s, 0.2, 1.25), 0.78, "lime", (1.0, 0.1, 0.4), rot=(0, -22 * s, 0))
        for y in (0.13, 0.27):
            k.tube(f"Rib{side}{y}", [(0.7 * s, y, 0.98), (1.45 * s, y, 1.25), (2.12 * s, y, 1.52)], 0.04, "fern")
        for j, t in enumerate((-0.4, 0.0, 0.4)):
            x, z = 1.45 + t * 0.93, 1.25 + t * 0.37
            for up in (1, -1):
                k.tube(f"Vein{side}{j}{up}", [(x * s, 0.13, z), ((x + 0.24) * s, 0.13, z + 0.17 * up + 0.08)],
                       0.025, "fern")
        k.ball(f"Hand{side}", (0.9 * s, -0.15, 1.05), 0.2, "leaf")
        k.ball(f"Foot{side}", (0.38 * s, -0.3, 0.15), 0.22, "fern", (1.0, 1.3, 0.6))
    # A curled stem tail, like the stalk of the leaf.
    pts = [(0, 0.8 + t * 0.35, 0.55 + math.cos(t * 5.5) * 0.35 * (1 - t) + t * 0.7 - 0.35)
           for t in (i / 11 for i in range(12))]
    pts = [(math.sin(i / 11 * 5.5) * 0.35 * (1 - i / 11), y, z) for i, (_, y, z) in enumerate(pts)]
    k.tube("Tail", pts, 0.1, "fern")
