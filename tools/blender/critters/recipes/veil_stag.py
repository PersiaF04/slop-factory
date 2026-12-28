# Bagel Stag (Legendary, Toaster Galaxy): a chunky toasty fawn with bagel-tipped antlers and a
# giant sesame bagel rising behind its head like a halo.
import math


def build(k):
    k.ball("Body", (0, 0.15, 0.78), 0.68, "toast", (1.0, 1.15, 0.85))
    k.ball("Belly", (0, -0.25, 0.68), 0.5, "cream", (1.0, 0.7, 0.85))
    k.ball("Head", (0, -0.15, 1.6), 0.7, "toast", (1.05, 0.95, 0.95))
    k.ball("Muzzle", (0, -0.72, 1.38), 0.3, "cream", (1.25, 0.8, 0.85))
    k.ball("Nose", (0, -0.94, 1.46), 0.09, "cocoa", (1.4, 1, 1))
    k.eyes(0.29, -0.76, 1.7, r=0.17)
    k.cheeks(0.5, -0.68, 1.45)
    k.smile((0, -0.96, 1.34), size=0.06)
    k.pair(k.ball, "Ear", 0, (0.68, -0.05, 1.85), 0.22, "toast", (1.4, 0.5, 0.7), rot=(0, -25, 0))
    k.pair(k.ball, "EarIn", 0, (0.7, -0.1, 1.85), 0.15, "blush", (1.4, 0.4, 0.6), rot=(0, -25, 0))
    for s, side in ((1, "R"), (-1, "L")):
        k.tube(f"Antler{side}", [(0.25 * s, -0.1, 2.15), (0.35 * s, -0.12, 2.45), (0.55 * s, -0.1, 2.62)], 0.06, "crust", taper=False)
        k.tube(f"Tine{side}", [(0.33 * s, -0.12, 2.38), (0.18 * s, -0.12, 2.6)], 0.045, "crust", taper=False)
        k.ring(f"AntlerBagel{side}", (0.66 * s, -0.1, 2.68), 0.13, 0.06, "toast", rot=(90, 0, 0))
        k.ring(f"TineBagel{side}", (0.13 * s, -0.12, 2.68), 0.1, 0.05, "crust", rot=(90, 0, 0))
    # the halo bagel: toasted ring with sesame seeds on its face
    k.ring("Bagel", (0, 0.5, 1.75), 0.95, 0.3, "toast", rot=(90, 0, 0), scale=(1, 1, 1.1))
    for i in range(18):
        a = i / 18 * math.tau + 0.2
        r = 0.95 + (0.1 if i % 2 else -0.08)
        k.ball(f"Seed{i}", (math.cos(a) * r, 0.2, 1.75 + math.sin(a) * r * 1.1), 0.05, "cream", (1.6, 0.6, 0.8), rot=(0, -math.degrees(a) + 30 * (i % 3), 0))
    for x, y in ((0.35, -0.3), (-0.35, -0.3), (0.35, 0.55), (-0.35, 0.55)):
        k.cyl(f"Leg{x}{y}", (x, y, 0.2), 0.14, 0.4, "toast")
        k.ball(f"Hoof{x}{y}", (x, y - 0.02, 0.06), 0.16, "cocoa", (1, 1.1, 0.5))
    k.ball("Tail", (0, 0.98, 1.0), 0.18, "cream")
