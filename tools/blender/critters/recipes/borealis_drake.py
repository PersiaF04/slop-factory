# Toastmaster Drake (Mythic, Toaster Galaxy): a chrome toaster dragon in a bow tie, toast popping
# out of its slots as a crest, toast-slice wings and glowing coils under a starlight orbit.
import math


def slice_(k, name, loc, rot, s=1.0):
    """A bread slice face-on: a squarer base under a wider domed top, crust round both."""
    a = math.radians(rot[1])
    def at(dz):  # offset `dz` up the slice, tilted with it about Y
        return (loc[0] + math.sin(a) * dz, loc[1], loc[2] + math.cos(a) * dz)
    k.ball(name + "BaseCrust", at(-0.12 * s), 1, "crust", (0.4 * s, 0.07, 0.36 * s), rot=rot, sub=3)
    k.ball(name + "Base", at(-0.12 * s), 1, "toast", (0.35 * s, 0.085, 0.31 * s), rot=rot, sub=3)
    k.ball(name + "TopCrust", at(0.2 * s), 1, "crust", (0.5 * s, 0.07, 0.27 * s), rot=rot, sub=3)
    k.ball(name + "Top", at(0.2 * s), 1, "toast", (0.45 * s, 0.085, 0.22 * s), rot=rot, sub=3)


def build(k):
    k.mat("thimble", rough=0.18)
    k.ball("Body", (0, 0, 1.05), 1.0, "thimble", (1.0, 0.78, 0.98))
    k.ball("Base", (0, 0.02, 0.32), 0.85, "slate", (1.12, 0.9, 0.32))
    for s in (1, -1):
        x = 0.3 * s
        k.ball(f"Slot{s}", (x, 0, 1.98), 0.14, "char", (1.9, 0.42, 0.3))
        k.ball(f"Coil{s}", (x, 0, 2.0), 0.12, "orange", (1.7, 0.25, 0.25), emit=4)
        slice_(k, f"Toast{s}", (x * 1.15, 0, 2.55), (0, 10 * s, 0), 1.45)
        slice_(k, f"Wing{s}", (1.15 * s, 0.35, 1.55), (0, 48 * s, 0), 1.7)
        k.ball(f"WingButter{s}", (1.2 * s, 0.25, 1.62), 0.16, "butter", (1.0, 0.35, 1.0), rot=(0, 45 * s, 0))
        k.cone(f"Horn{s}", (0.66 * s, -0.2, 1.88), 0.13, 0.02, 0.5, "cream", rot=(-15, 32 * s, 0))
    k.ball("Snout", (0, -0.75, 0.98), 0.34, "thimble", (1.15, 1.0, 0.66))
    for i, (y, z) in enumerate([(0.55, 1.75), (0.74, 1.35), (0.78, 0.95)]):
        k.cone(f"Spike{i}", (0, y, z), 0.13, 0.02, 0.3, "cream", rot=(-60 + i * 15, 0, 0))
    k.eyes(0.36, -0.72, 1.38, r=0.2)
    k.cheeks(0.6, -0.62, 1.12, colour="coral")
    k.smile((0, -1.01, 0.9), size=0.07)
    k.pair(k.ball, "Bow", 0, (0.17, -0.78, 0.62), 0.15, "cherry", (1.2, 0.5, 0.8), rot=(0, 20, 0))
    k.ball("BowKnot", (0, -0.85, 0.62), 0.08, "red")
    k.ball("ButterPat", (0, 0.0, 2.05), 0.2, "butter", (1.2, 0.9, 0.35))
    # side lever with a glowing neon knob
    k.cyl("Lever", (1.02, 0, 1.15), 0.05, 0.25, "slate", rot=(0, 90, 0))
    k.ball("Knob", (1.18, 0, 1.15), 0.13, "neon", emit=3)
    for i, (x, z) in enumerate([(0.55, 0.6), (-0.55, 0.6), (0, 0.6)]):
        k.ball(f"Grille{i}", (x * 0.8, 0.79, z + 0.5), 0.07, "orange", (2.2, 0.4, 0.5), emit=4)
    k.tube("Tail", [(0, 0.7, 0.6), (0, 1.15, 0.5), (0.3, 1.45, 0.75), (0.45, 1.5, 1.1)], 0.16, "thimble")
    k.cyl("TailPat", (0.47, 1.5, 1.22), 0.16, 0.12, "butter", verts=4, rot=(0, 0, 45))
    k.pair(k.ball, "Foot", 0, (0.5, -0.2, 0.1), 0.24, "char", (1.0, 1.25, 0.55))
    k.ring("Orbit", (0, 0, 0.45), 1.6, 0.025, "cosmic", rot=(12, 0, 0))
    for i in range(6):
        a = i / 6 * math.tau
        p = (math.cos(a) * 1.6, math.sin(a) * 1.6 * 0.978, 0.45 + math.sin(a) * 1.6 * 0.208)
        k.ball(f"Star{i}", p, 0.09, "starlight", emit=5)
