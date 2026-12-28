# Seventh Sky Sunkite (Mythic, gift-only): a plump, glowing kite with a sun's smiling face, a
# burst of rays behind it, a starlit halo with seven stars and a tail of seven glowing bows.
import math
from mathutils import Matrix

HEIGHT = 2.8
BOWS = ["neon", "cosmic", "starlight", "orchid", "skylight", "jelly", "lime"]
CZ = 1.4


def tail_at(t):
    return (1.2 * t, 0.06 - 0.9 * t, 0.045 + 0.5 * (1 - t) ** 3 + 0.35 * t ** 10)


def build(k):
    def lit(o, colour, emit):
        o.data.materials[0] = k.mat(colour, emit=emit)
        return o

    # The body: a thick, bevelled kite diamond, so it reads as a plump pillow from every side.
    body = k.cyl("Body", (0, 0, CZ), 1.0, 0.6, "amber", rot=(90, 0, 0), verts=4)
    body.data.transform(Matrix.Diagonal((0.95, 1.15, 1.0, 1.0)))
    m = body.modifiers.new("Round", "BEVEL")
    m.width, m.segments, m.harden_normals = 0.24, 5, True
    k.tube("SparV", [(0, -0.29, CZ - 0.85), (0, -0.31, CZ), (0, -0.29, CZ + 0.85)], 0.04, "amber", taper=False)
    k.tube("SparH", [(-0.68, -0.29, CZ), (0, -0.31, CZ), (0.68, -0.29, CZ)], 0.04, "amber", taper=False)
    k.ball("Face", (0, -0.25, CZ + 0.05), 0.48, "butter", (1.0, 0.25, 1.0))
    k.eyes(0.19, -0.35, CZ + 0.13, r=0.15)
    k.cheeks(0.3, -0.34, CZ - 0.05, colour="coral")
    k.smile((0, -0.37, CZ - 0.07), size=0.07)
    for i in range(16):  # the sunburst behind it: long glowing gold rays between short orange ones
        a = (i + 0.5) / 16 * math.tau
        L, r, c, e = (0.75, 0.18, "sun", 1.2) if i % 2 == 0 else (0.45, 0.13, "orange", 0.0)
        d = 0.55 + L / 2
        lit(k.cone(f"Ray{i}", (math.sin(a) * d, 0.2, CZ + math.cos(a) * d), r, 0.02, L, c,
                   rot=(0, math.degrees(a), 0), scale=(1, 0.45, 1)), c, e)
    lit(k.ring("Halo", (0, 0.35, CZ), 1.3, 0.05, "starlight", rot=(90, 0, 0)), "starlight", 2.5)
    for i in range(7):  # the seven stars of the seventh sky
        a = i / 7 * math.tau
        k.ball(f"Star{i}", (math.sin(a) * 1.3, 0.3, CZ + math.cos(a) * 1.3), 0.11, "neon", emit=2.0)
    for i, (x, z) in enumerate(((0.78, CZ), (-0.78, CZ), (0, CZ + 0.98))):  # glowing corner gems
        k.ball(f"Gem{i}", (x, -0.22, z), 0.1, "cosmic", emit=1.5)
    pts = [tail_at(i / 15) for i in range(16)]
    k.tube("Tail", pts, 0.06, "cream", taper=False)
    for i, c in enumerate(BOWS):  # seven glowing bows: two loops and a knot each
        x, y, z = tail_at((i + 0.8) / 7.6)
        for s in (1, -1):
            k.ball(f"Bow{i}{s}", (x + 0.08 * s, y + 0.1 * s, z + 0.04), 0.14, c, (1.3, 0.5, 0.85),
                   rot=(0, 0, 53), emit=0.5)
        k.ball(f"Knot{i}", (x, y, z + 0.06), 0.075, c, emit=0.5)
