# Popcorn Sprite (Common, The Microwave Nebula): a freshly popped kernel, fluffy buttery top
# bursting out of its golden hull.


def build(k):
    k.ball("Hull", (0, 0, 0.55), 0.62, "honey", (1.05, 1.0, 0.75))
    for i, (x, z) in enumerate([(0.55, 0.85), (-0.55, 0.85), (0.0, 0.92)]):
        k.cone(f"HullPetal{i}", (x, 0.25 if x == 0 else 0.0, z), 0.3, 0.0, 0.5, "honey",
               rot=(30 if x == 0 else 0, -35 if x > 0 else 35 if x < 0 else 0, 0), verts=12)
    k.ball("Body", (0, 0, 1.3), 0.78, "cream")
    for i, (x, y, z, r, c) in enumerate([
        (0.62, 0.0, 1.62, 0.42, "butter"), (-0.6, 0.05, 1.68, 0.4, "cream"), (0.25, 0.1, 2.05, 0.42, "cream"),
        (-0.3, 0.2, 2.0, 0.38, "butter"), (0.0, 0.5, 1.6, 0.48, "butter"), (0.72, 0.25, 1.1, 0.36, "cream"),
        (-0.72, 0.25, 1.15, 0.36, "butter"), (0.05, 0.4, 2.25, 0.25, "cream"),
    ]):
        k.ball(f"Pop{i}", (x, y, z), r, c, sub=3)
    k.ball("ButterDrip", (0.32, -0.2, 2.12), 0.14, "gold", (1.0, 0.8, 0.6), sub=3)
    k.eyes(0.29, -0.72, 1.36)
    k.cheeks(0.52, -0.64, 1.1)
    k.smile((0, -0.78, 1.12))
    k.pair(k.ball, "Arm", 0, (0.75, -0.3, 0.75), 0.17, "cream", (0.8, 0.9, 1.1))
    k.pair(k.ball, "Foot", 0, (0.32, -0.3, 0.1), 0.2, "crust", (1.0, 1.3, 0.55))
