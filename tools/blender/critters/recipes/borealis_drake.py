# Toastmaster Drake (Mythic, Toaster Galaxy): a chrome toaster dragon in a bow tie, toast popping
# out of its slots as a crest, toast-slice wings and glowing coils under a starlight orbit.
import math


def slice_(k, name, loc, rot, s=1.0):
    k.ball(name + "Crust", loc, 1, "crust", (0.46 * s, 0.07, 0.5 * s), rot=rot)
    k.ball(name, loc, 1, "toast", (0.41 * s, 0.085, 0.45 * s), rot=rot)


def build(k):
    k.mat("thimble", rough=0.18)
    k.ball("Body", (0, 0, 1.05), 1.0, "thimble", (1.0, 0.78, 0.98))
    k.ball("Base", (0, 0.02, 0.32), 0.85, "slate", (1.12, 0.9, 0.32))
    for s in (1, -1):
        x = 0.3 * s
        k.ball(f"Slot{s}", (x, 0, 1.98), 0.14, "char", (1.9, 0.42, 0.3))
        k.ball(f"Coil{s}", (x, 0, 2.0), 0.12, "orange", (1.7, 0.25, 0.25), emit=4)
        slice_(k, f"Toast{s}", (x, 0, 2.3), (0, 8 * s, 0))
        for j, a in enumerate((30, 58, 86)):
            d = math.radians(a)
            c = (0.8 * s + math.sin(d) * 0.5 * s, 0.5, 1.55 + math.cos(d) * 0.5)
            k.ball(f"Wing{s}_{j}", c, 1, "crust", (0.17, 0.07, 0.55 - j * 0.07), rot=(0, a * s, 0))
            k.ball(f"WingIn{s}_{j}", c, 1, "toast", (0.13, 0.085, 0.49 - j * 0.07), rot=(0, a * s, 0))
        k.cone(f"Horn{s}", (0.62 * s, -0.25, 1.82), 0.1, 0.02, 0.35, "cream", rot=(-15, 30 * s, 0))
    k.ball("Snout", (0, -0.75, 0.98), 0.34, "thimble", (1.15, 1.0, 0.66))
    for i, (y, z) in enumerate([(0.55, 1.75), (0.74, 1.35), (0.78, 0.95)]):
        k.cone(f"Spike{i}", (0, y, z), 0.13, 0.02, 0.3, "cream", rot=(-60 + i * 15, 0, 0))
    k.eyes(0.36, -0.72, 1.38, r=0.2)
    k.cheeks(0.6, -0.62, 1.12, colour="coral")
    k.smile((0, -1.01, 0.9), size=0.07)
    k.pair(k.ball, "Bow", 0, (0.17, -0.78, 0.62), 0.15, "cherry", (1.2, 0.5, 0.8), rot=(0, 20, 0))
    k.ball("BowKnot", (0, -0.85, 0.62), 0.08, "red")
    # side lever with a glowing neon knob
    k.cyl("Lever", (1.02, 0, 1.15), 0.05, 0.25, "slate", rot=(0, 90, 0))
    k.ball("Knob", (1.18, 0, 1.15), 0.13, "neon", emit=3)
    for i, (x, z) in enumerate([(0.55, 0.6), (-0.55, 0.6), (0, 0.6)]):
        k.ball(f"Grille{i}", (x * 0.8, 0.79, z + 0.5), 0.07, "orange", (2.2, 0.4, 0.5), emit=4)
    k.tube("Tail", [(0, 0.7, 0.6), (0, 1.15, 0.5), (0.3, 1.45, 0.75), (0.45, 1.5, 1.1)], 0.16, "thimble")
    k.cyl("TailPat", (0.47, 1.5, 1.22), 0.16, 0.12, "butter", verts=4, rot=(0, 0, 45))
    k.pair(k.ball, "Foot", 0, (0.5, -0.2, 0.1), 0.24, "char", (1.0, 1.25, 0.55))
    k.ring("Orbit", (0, 0, 1.2), 1.6, 0.025, "cosmic", rot=(12, 0, 0))
    for i in range(6):
        a = i / 6 * math.tau
        p = (math.cos(a) * 1.6, math.sin(a) * 1.6 * 0.978, 1.2 + math.sin(a) * 1.6 * 0.208)
        k.ball(f"Star{i}", p, 0.09, "starlight", emit=5)
