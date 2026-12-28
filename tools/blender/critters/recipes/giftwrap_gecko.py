# Giftwrap Gecko (Legendary, gift-only): a gecko whose body is a wrapped present, with a giant
# gold bow for a crest and a curly-ribbon tail tip.
import math
from mathutils import Matrix

HEIGHT = 2.7


def box(k, name, loc, half, colour, bevel=0.14):
    """A rounded box: a four-sided cylinder squared up and bevelled."""
    o = k.cyl(name, loc, 1.0, 2.0, colour, verts=4)
    o.data.transform(Matrix.Diagonal((*(h / math.sqrt(0.5) for h in half[:2]), half[2], 1)) @
                     Matrix.Rotation(math.radians(45), 4, "Z"))
    m = o.modifiers.new("Round", "BEVEL")
    m.width, m.segments, m.harden_normals = bevel, 4, True
    return o


def build(k):
    box(k, "Box", (0, 0.1, 0.85), (0.85, 0.75, 0.7), "rose")
    box(k, "RibbonA", (0, 0.1, 0.85), (0.14, 0.77, 0.72), "gold", 0.08)
    box(k, "RibbonB", (0, 0.1, 0.85), (0.87, 0.14, 0.72), "gold", 0.08)
    dots = [((sx * 0.5, -0.66, z), (1, 0.3, 1)) for sx in (1, -1) for z in (0.45, 1.2)]
    dots += [((sx * 0.86, y, z), (0.3, 1, 1)) for sx in (1, -1) for y, z in ((-0.35, 0.5), (0.55, 1.15), (0.5, 0.45))]
    dots += [((sx * 0.5, 0.86, z), (1, 0.3, 1)) for sx in (1, -1) for z in (0.5, 1.2)]
    for i, (loc, sq) in enumerate(dots):
        k.ball(f"Dot{i}", loc, 0.1, "white", sq, sub=2)
    k.ball("Head", (0, -0.35, 1.85), 0.6, "leaf", (1.2, 0.95, 0.85))
    k.eyes(0.4, -0.8, 1.95, r=0.21)
    k.cheeks(0.55, -0.69, 1.75)
    k.smile((0, -0.9, 1.72))
    k.ball("Knot", (0, -0.3, 2.42), 0.17, "gold")
    for i, (x, y) in enumerate([(0.3, -0.5), (-0.34, -0.35), (0.42, -0.18), (-0.2, -0.08), (0.12, -0.05)]):
        z = 1.85 + 0.51 * math.sqrt(1 - (x / 0.72) ** 2 - ((y + 0.35) / 0.57) ** 2)  # gecko spots on the crown
        k.ball(f"Spot{i}", (x, y, z), 0.08, "lime", (1.0, 1.0, 0.5), sub=2)
    for s, side in ((1, "R"), (-1, "L")):
        k.ring(f"BowLoop{side}", (0.36 * s, -0.3, 2.52), 0.27, 0.13, "gold", rot=(90, -28 * s, 0), scale=(1.25, 0.8, 1))
        k.tube(f"BowTail{side}", [(0.08 * s, -0.38, 2.36), (0.3 * s, -0.5, 2.22), (0.42 * s, -0.55, 2.1)], 0.07, "gold")
        for j, y in enumerate((-0.6, 0.78)):
            k.ball(f"Foot{side}{j}", (0.7 * s, y, 0.1), 0.2, "leaf", (1.0, 1.25, 0.5))
            for t, dx in enumerate((-0.12, 0.0, 0.12)):  # sticky toe pads
                k.ball(f"Toe{side}{j}{t}", ((0.7 + dx) * s, y - 0.24 + abs(dx) * 0.5, 0.08), 0.07, "lime", sub=2)
    k.tube("Tail", [(0, 0.8, 0.45), (0.2, 1.2, 0.3), (0.6, 1.35, 0.3), (0.85, 1.2, 0.4)], 0.17, "leaf")
    curl = [(0.71 + math.cos(t * 11) * 0.14, 1.2 + t * 0.15, 0.45 + t * 0.55 + math.sin(t * 11) * 0.14)
            for t in (i / 15 for i in range(16))]
    k.tube("RibbonCurl", curl, 0.045, "gold", taper=False)
