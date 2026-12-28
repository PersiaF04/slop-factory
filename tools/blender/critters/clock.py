# Iron Sovereign clockwork parts (#1611 drones): wind-up keys, gears, rivets and angry brows
# shared by the Critter Defence enemy recipes. Same conventions as kit.py: +Z up, face to -Y.
import math


def key(k, name, loc, size=1.0, colour="gold"):
    """A wind-up key sticking out of the back (+Y): a shaft and two looped bows."""
    x, y, z = loc
    k.cyl(f"{name}Shaft", (x, y + 0.2 * size, z), 0.07 * size, 0.4 * size, "thimble", rot=(90, 0, 0), verts=12)
    k.cyl(f"{name}Hub", (x, y + 0.42 * size, z), 0.13 * size, 0.1 * size, colour, rot=(90, 0, 0), verts=16)
    for s in (1, -1):
        k.ring(f"{name}Bow{'R' if s > 0 else 'L'}", (x + 0.24 * size * s, y + 0.45 * size, z), 0.2 * size,
               0.06 * size, colour, rot=(90, 0, 0), scale=(1.1, 1, 0.8))


def gear(k, name, loc, r, colour="gold", axis="x", teeth=10, depth=0.12):
    """A toothed gear disc. axis x = facing sideways, y = facing front/back, z = lying flat."""
    rot = {"x": (0, 90, 0), "y": (90, 0, 0), "z": (0, 0, 0)}[axis]
    k.cyl(name, loc, r, depth, colour, rot=rot, verts=20)
    k.cyl(f"{name}Axle", loc, r * 0.3, depth * 1.6, "char", rot=rot, verts=12)
    for i in range(teeth):
        a = 2 * math.pi * i / teeth
        c, s = math.cos(a) * r * 1.08, math.sin(a) * r * 1.08
        off = {"x": (0, c, s), "y": (c, 0, s), "z": (c, s, 0)}[axis]
        p = (loc[0] + off[0], loc[1] + off[1], loc[2] + off[2])
        k.ball(f"{name}Tooth{i}", p, r * 0.16, colour, sub=1)


def rivets(k, name, centre, r, n, colour="thimble", plane="xz", start=0.0, size=0.05):
    """A ring of rivet heads around `centre` in the given plane."""
    for i in range(n):
        a = start + 2 * math.pi * i / n
        c, s = math.cos(a) * r, math.sin(a) * r
        off = {"xz": (c, 0, s), "xy": (c, s, 0), "yz": (0, c, s)}[plane]
        k.ball(f"{name}{i}", (centre[0] + off[0], centre[1] + off[1], centre[2] + off[2]), size, colour, sub=2)


def brows(k, x, y, z, length=0.26, colour="ink", tilt=22):
    """Two slanted brows over the eyes: down at the middle, so the face reads cross."""
    for s, side in ((1, "R"), (-1, "L")):
        k.cyl(f"Brow{side}", (x * s, y, z), 0.045, length, colour, rot=(0, 90 - tilt * s, 0), verts=10)


def glare(k, x, y, z, r=0.16):
    """Enemy eyes: glowing red pupils in ink sockets, with brows."""
    for s, side in ((1, "R"), (-1, "L")):
        k.ball(f"Socket{side}", (x * s, y, z), r, "ink", (1.0, 0.5, 0.85))
        k.ball(f"Pupil{side}", (x * s, y - r * 0.4, z - r * 0.1), r * 0.5, "red", (1, 0.6, 1), emit=3.0)
    brows(k, x, y - 0.02, z + r * 1.05, length=r * 1.9)
