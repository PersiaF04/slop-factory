# Slipper Hound (Common, Grandma's Attic): a fuzzy pink house slipper that is also a puppy, with
# a pom-pom on its head.


def build(k):
    k.ball("Sole", (0, 0.15, 0.16), 1, "cream", (0.82, 1.3, 0.2))
    k.ball("Body", (0, 0.35, 0.62), 1, "pink", (0.78, 0.95, 0.55))
    k.ring("Cuff", (0, 0.6, 1.05), 0.48, 0.13, "white", rot=(-8, 0, 0), scale=(1.05, 1.2, 1))
    k.ball("Opening", (0, 0.6, 1.08), 1, "rose", (0.46, 0.56, 0.1), rot=(-8, 0, 0))
    k.ball("Head", (0, -0.4, 1.15), 0.72, "pink", (1.05, 0.95, 0.95))
    k.ball("Muzzle", (0, -0.98, 0.98), 0.3, "cream", (1.3, 0.8, 0.8))
    k.ball("Nose", (0, -1.2, 1.08), 0.1, "ink", (1.3, 0.9, 0.9))
    k.ball("Tongue", (0, -1.12, 0.84), 0.08, "coral", (1, 0.6, 1.3))
    k.eyes(0.3, -1.0, 1.3, r=0.18)
    k.cheeks(0.52, -0.92, 1.02)
    k.smile((0, -1.21, 0.95), size=0.06)
    k.pair(k.ball, "Ear", 0, (0.72, -0.35, 1.05), 1, "blush", (0.2, 0.32, 0.55), rot=(0, -18, 0))
    k.ball("PomPom", (0, -0.4, 2.0), 0.34, "white")
    for i, (x, y, z) in enumerate([(0.15, -0.35, 2.14), (-0.15, -0.42, 2.12), (0, -0.58, 2.0), (0.18, -0.3, 1.9), (-0.18, -0.55, 1.9)]):
        k.ball(f"Fluff{i}", (x, y, z), 0.16, "white")
    k.ball("Tail", (0, 1.25, 0.6), 0.2, "pink", (0.8, 1.2, 0.8))
    for x, y in ((0.45, -0.75), (-0.45, -0.75), (0.5, 0.95), (-0.5, 0.95)):
        k.ball(f"Paw{x}{y}", (x, y, 0.12), 0.17, "white", (1, 1.2, 0.6))
