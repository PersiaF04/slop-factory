# Crumb Alien (Common, Toaster Galaxy): a lumpy toast crumb from space with butter-tipped antennae.


def build(k):
    k.ball("Body", (0, 0, 1.0), 0.95, "toast", (1.0, 0.95, 0.92))
    for i, (x, y, z, r) in enumerate([
        (0.62, 0.1, 1.5, 0.42), (-0.6, 0.15, 1.45, 0.45), (0.0, 0.3, 1.72, 0.5),
        (0.75, 0.25, 0.85, 0.42), (-0.78, 0.2, 0.9, 0.4), (0.1, 0.62, 1.1, 0.5),
    ]):
        k.ball(f"Lump{i}", (x, y, z), r, "crust" if z > 1.4 else "toast")
    for i, (x, y, z) in enumerate([
        (0.9, 0.05, 1.25), (-0.92, 0.0, 1.1), (0.55, 0.45, 1.72), (-0.35, 0.55, 1.75), (0.2, 1.0, 1.3),
        (-0.4, 0.95, 0.95), (0.88, 0.55, 0.75), (-0.98, 0.45, 1.3), (0.15, 0.55, 2.12), (-0.9, -0.3, 0.7),
    ]):
        k.ball(f"Speck{i}", (x, y, z), 0.09, "cocoa", (1.2, 1.2, 0.8))
    k.ball("Belly", (0, -0.12, 0.55), 0.6, "cream", (1.1, 0.85, 0.6))
    k.eyes(0.3, -0.8, 1.12, r=0.19)
    k.cheeks(0.52, -0.74, 0.86)
    k.smile((0, -0.86, 0.88))
    for s in (1, -1):
        k.tube(f"Antenna{'R' if s > 0 else 'L'}",
               [(0.2 * s, 0.1, 1.8), (0.28 * s, 0.05, 2.1), (0.45 * s, -0.05, 2.3), (0.55 * s, -0.1, 2.38)], 0.045, "crust", taper=False)
        k.ball(f"AntennaTip{'R' if s > 0 else 'L'}", (0.57 * s, -0.11, 2.42), 0.13, "butter")
    k.pair(k.ball, "Arm", 0, (0.95, -0.3, 0.8), 0.2, "toast", (0.8, 0.8, 1.1))
    k.pair(k.ball, "Foot", 0, (0.38, -0.22, 0.1), 0.21, "crust", (1.0, 1.25, 0.6))
