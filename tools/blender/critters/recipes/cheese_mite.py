# Moon Cheese Mite (Rare, Moon Bounce House): a hole-y wedge of moon cheese on six scuttling legs.
from mathutils import Vector


def flat(o):
    for p in o.data.polygons:
        p.use_smooth = False
    return o


def hole(k, name, loc, r, n):
    """A dark recess flattened against the face with normal n."""
    k.ball(name, loc, r, "honey", (1, 1, 0.15), sub=3).rotation_euler = Vector(n).to_track_quat("Z", "Y").to_euler()


def build(k):
    # Wedge: a 3-sided prism, flat rind face to the front (y = -0.5), tip pointing back.
    flat(k.cyl("Wedge", (0, 0.05, 1.05), 1.1, 1.1, "cheese", verts=3))
    for i, (x, y, z, r) in enumerate([(0.2, 0.3, 1.6, 0.14), (-0.3, 0.05, 1.6, 0.11), (0.0, 0.7, 1.6, 0.09)]):
        hole(k, f"TopHole{i}", (x, y, z), r, (0, 0, 1))
    for i, (t, z, r) in enumerate([(0.3, 1.25, 0.14), (0.6, 0.75, 0.11), (0.15, 0.68, 0.09), (0.75, 1.3, 0.08)]):
        for s in (1, -1):  # side faces run from the front corner (0.95, -0.5) to the tip (0, 1.15)
            hole(k, f"SideHole{i}{s}", (s * (0.95 - 0.95 * t) * 1.01, -0.5 + 1.65 * t, z), r * (1.1 if s < 0 else 1),
                 (s * 0.87, 0.5, 0))
    hole(k, "FaceHole", (0.6, -0.56, 1.42), 0.09, (0, -1, 0))
    k.eyes(0.3, -0.53, 1.1, r=0.22)
    k.cheeks(0.6, -0.53, 0.84, 0.09)
    k.smile((0, -0.54, 0.84), 0.08)
    for j, y in enumerate((-0.25, 0.15, 0.5)):
        for s in (1, -1):
            x = 0.58 if j == 0 else 0.4 if j == 1 else 0.2
            k.tube(f"Leg{j}{s}", [(x * s, y, 0.6), ((x + 0.35) * s, y - 0.05, 0.4), ((x + 0.38) * s, y - 0.1, 0.1)],
                   0.1, "crust", taper=False)
            k.ball(f"Toe{j}{s}", ((x + 0.38) * s, y - 0.12, 0.08), 0.13, "crust", (1, 1.2, 0.7), sub=3)
    for s in (1, -1):
        k.tube(f"Antenna{s}", [(0.25 * s, -0.25, 1.6), (0.35 * s, -0.35, 2.0), (0.55 * s, -0.4, 2.25)], 0.045, "crust",
               taper=False)
        k.ball(f"AntennaTip{s}", (0.55 * s, -0.4, 2.27), 0.13, "gold")
