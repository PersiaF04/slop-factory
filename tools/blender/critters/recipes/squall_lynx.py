# Squall Lynx (Legendary, Windy Cliffs): a chunky storm-grey lynx whose ear tufts and tail are
# curling gusts of wind, crowned with three glowing gusts and standing in a glowing wind ring.
import math

HEIGHT = 2.7


def build(k):
    k.ball("Body", (0, 0.15, 0.85), 0.8, "storm", (1.0, 1.0, 1.05))
    k.ball("Chest", (0, -0.45, 0.85), 0.55, "cloud", (1.0, 0.6, 1.1))
    k.ball("Head", (0, -0.15, 1.65), 0.7, "storm", (1.15, 0.95, 0.9))
    k.ball("Muzzle", (0, -0.72, 1.48), 0.28, "cloud", (1.3, 0.7, 0.8))
    k.ball("Nose", (0, -0.9, 1.58), 0.07, "rose", (1.3, 0.8, 0.8))
    k.smile((0, -0.89, 1.45), size=0.06)
    k.eyes(0.33, -0.71, 1.8, r=0.2)
    for i, x in enumerate((-0.16, 0.0, 0.16)):  # sea-teal forehead stripes
        z = 1.65 + 0.63 * math.sqrt(1 - (x / 0.805) ** 2 - (0.2 / 0.665) ** 2)
        k.ball(f"Stripe{i}", (x, -0.35, z - 0.03), 0.09, "teal", (0.5, 1.4, 0.5))
    for s, side in ((1, "R"), (-1, "L")):
        k.cone(f"Ear{side}", (0.45 * s, -0.05, 2.3), 0.22, 0.03, 0.45, "storm", rot=(0, 18 * s, 0))
        k.cone(f"EarIn{side}", (0.46 * s, -0.14, 2.27), 0.13, 0.02, 0.3, "blush", rot=(0, 18 * s, 0), scale=(1, 0.4, 1))
        k.tube(f"EarWisp{side}", [(0.52 * s, -0.05, 2.48), (0.7 * s, -0.05, 2.7), (0.52 * s, -0.05, 2.86),
                                   (0.4 * s, -0.05, 2.72)], 0.07, "ice")
        for j, z in enumerate((1.42, 1.6)):  # lynx cheek ruff
            k.cone(f"Ruff{side}{j}", (0.85 * s, -0.3, z), 0.16, 0.0, 0.42, "cloud", rot=(0, 120 * s, 0))
        k.ball(f"Paw{side}", (0.35 * s, -0.55, 0.14), 0.2, "cloud", (1.0, 1.3, 0.7))
        k.ball(f"Haunch{side}", (0.6 * s, 0.2, 0.42), 0.38, "storm", (0.9, 1.1, 0.9))
    # The tail: a big storm-grey gust that sweeps up beside it and curls over like a wave.
    tail = [(0.2, 0.85, 0.45), (0.75, 1.0, 0.6), (1.15, 1.0, 1.1), (1.25, 0.95, 1.7), (1.0, 0.95, 2.1),
            (0.68, 0.95, 1.92), (0.72, 0.95, 1.6), (0.95, 0.95, 1.68)]
    k.tube("Tail", tail, 0.26, "storm")
    k.ball("TailTip", (0.93, 0.95, 1.69), 0.08, "ice", emit=1.2)
    k.ring("Aura", (0, 0.1, 0.04), 1.2, 0.045, "ice").data.materials[0] = k.mat("ice", emit=1.5)
    # The crest: three glowing gusts curling up from its brow.
    for i, x in enumerate((-0.2, 0.0, 0.2)):
        h, c = (0.3 if i == 1 else 0.2), (-1 if x < 0 else 1)
        z0 = 1.65 + 0.63 * math.sqrt(1 - (x / 0.805) ** 2 - (0.05 / 0.665) ** 2) - 0.05
        wisp = [(x, -0.2, z0), (x * 1.3, -0.24, z0 + h), (x * 1.3 + 0.12 * c, -0.24, z0 + h * 1.5),
                (x * 1.3 + 0.16 * c, -0.24, z0 + h * 1.15)]
        k.tube(f"Crest{i}", wisp, 0.09 if i == 1 else 0.07, "ice").data.materials[0] = k.mat("ice", emit=1.2)
