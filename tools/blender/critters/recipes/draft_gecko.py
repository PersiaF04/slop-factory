# Draft Gecko (Common, Windy Cliffs): a chunky sea-teal gecko whose neck frill is a kite sail.


HEIGHT = 2.8


def diamond(k, name, loc, w, h, colour):
    """A flat kite diamond in the XZ plane: a four-sided cylinder turned to face -Y."""
    o = k.cyl(name, loc, 1.0, 0.05, colour, rot=(90, 0, 0), verts=4, scale=(w, h, 1))
    for p in o.data.polygons:
        p.use_smooth = False
    return o


def build(k):
    # The frill: a two-sided kite sail behind the head, wider than the head so it frames the face.
    diamond(k, "SailRim", (0, 0.85, 1.72), 1.5, 1.24, "rust")
    for side, y, d in (("F", 0.79, -1), ("B", 0.91, 1)):
        diamond(k, f"Sail{side}", (0, y, 1.72), 1.38, 1.12, "sun")
        diamond(k, f"Panel{side}", (0, y + 0.04 * d, 1.72), 0.62, 0.5, "orange")
        k.cyl(f"SparV{side}", (0, y + 0.08 * d, 1.72), 0.045, 2.2, "bark")
        k.cyl(f"SparH{side}", (0, y + 0.08 * d, 1.72), 0.045, 2.72, "bark", rot=(0, 90, 0))
    k.cyl("Strut", (0, 0.5, 1.72), 0.07, 0.56, "bark", rot=(90, 0, 0))
    k.ball("Body", (0, 0.05, 0.85), 0.78, "teal", (1.0, 0.95, 1.05))
    k.ball("Belly", (0, -0.4, 0.8), 0.55, "mint", (1.0, 0.6, 1.05))
    k.ball("Head", (0, -0.2, 1.75), 0.62, "teal", (1.2, 0.95, 0.85))
    k.eyes(0.4, -0.66, 1.86, r=0.22)
    k.cheeks(0.55, -0.57, 1.62)
    k.smile((0, -0.76, 1.6))
    for s, side in ((1, "R"), (-1, "L")):
        k.ball(f"Arm{side}", (0.55 * s, -0.48, 0.95), 0.17, "teal", (0.9, 0.9, 1.1))
        k.ball(f"Foot{side}", (0.45 * s, -0.25, 0.12), 0.24, "teal", (1.1, 1.3, 0.5))
        for j, dx in enumerate((-0.14, 0.0, 0.14)):  # sticky toe pads
            k.ball(f"Toe{side}{j}", ((0.45 + dx) * s, -0.52 + abs(dx) * 0.5, 0.1), 0.08, "mint", sub=2)
            k.ball(f"Finger{side}{j}", ((0.55 + dx * 0.8) * s, -0.64, 0.95 + dx * 0.4), 0.055, "mint", sub=2)
    k.tube("Tail", [(0, 0.75, 0.4), (0.4, 1.05, 0.2), (0.95, 0.85, 0.16), (1.15, 0.45, 0.16)], 0.2, "teal")
    for i, (x, y) in enumerate([(0.3, -0.25), (-0.32, -0.1), (0.02, 0.05), (0.42, 0.05), (-0.15, -0.4)]):
        z = 1.75 + 0.527 * (1 - (x / 0.744) ** 2 - ((y + 0.2) / 0.589) ** 2) ** 0.5  # on the head's crown
        k.ball(f"Spot{i}", (x, y, z), 0.08, "jade", (1.0, 1.0, 0.5), sub=2)
