# Thunder Ray (Legendary, Meadow): a chubby sky manta riding its own storm cloud, a lightning
# bolt for a crest and a crackling gold aura ring behind it.
import math

HEIGHT = 2.7


def bolt(k, name, base, size, colour="sun", lean=0.0, y_squash=0.45):
    """A zigzag lightning bolt rising from base, built from flattened cylinders and a cone tip."""
    pts = [(0, 0), (0.22, 0.42), (-0.06, 0.48), (0.16, 0.92)]
    pts = [(base[0] + (x + z * lean) * size, base[2] + z * size) for x, z in pts]
    r = 0.17 * size
    for i, ((x0, z0), (x1, z1)) in enumerate(zip(pts, pts[1:])):
        dx, dz = x1 - x0, z1 - z0
        k.cyl(f"{name}{i}", ((x0 + x1) / 2, base[1], (z0 + z1) / 2), r, math.hypot(dx, dz), colour,
              rot=(0, math.degrees(math.atan2(dx, dz)), 0), verts=8, scale=(1, y_squash, 1))
        k.ball(f"{name}Joint{i}", (x1, base[1], z1), r, colour, (1, y_squash, 1), sub=2)
    (x0, z0), (x1, z1) = pts[-2], pts[-1]
    a = math.atan2(x1 - x0, z1 - z0)
    k.cone(f"{name}Tip", (x1 + math.sin(a) * r * 1.4, base[1], z1 + math.cos(a) * r * 1.4), r * 1.5, 0, r * 2.8,
           colour, rot=(0, math.degrees(a), 0), verts=8, scale=(1, y_squash, 1))


def build(k):
    for i, (x, y, z, r) in enumerate([(0, 0, 0.42, 0.5), (0.5, 0.05, 0.32, 0.36), (-0.5, 0.05, 0.32, 0.36),
                                      (0.25, -0.3, 0.3, 0.32), (-0.28, -0.28, 0.3, 0.3), (0, 0.35, 0.36, 0.38)]):
        k.ball(f"Cloud{i}", (x, y, z), r, "cloudshade" if i else "fog")
    k.ball("Body", (0, 0, 1.42), 0.85, "skydeep", (1.0, 0.8, 0.85))
    k.ball("Belly", (0, -0.3, 1.32), 0.66, "skylight", (1.0, 0.65, 0.82))
    k.eyes(0.3, -0.64, 1.55, r=0.18)
    k.cheeks(0.5, -0.56, 1.3)
    k.smile((0, -0.72, 1.32))
    for s, side in ((1, "R"), (-1, "L")):
        # Broad pointed manta wings, swept up from the body, each with a glowing spark spot.
        k.cone(f"Wing{side}", (1.18 * s, 0.05, 1.75), 0.58, 0.07, 1.4, "skydeep", rot=(0, 65 * s, 0), scale=(1, 0.28, 1))
        k.ball(f"WingTip{side}", (1.82 * s, 0.05, 2.04), 0.08, "skydeep")
        k.ball(f"WingSpot{side}", (1.12 * s, -0.06, 1.72), 0.15, "sun", (1.0, 0.4, 1.0), emit=1.5)
        k.tube(f"Horn{side}", [(0.38 * s, -0.35, 1.92), (0.52 * s, -0.55, 2.1), (0.44 * s, -0.74, 2.02)], 0.11, "skydeep")
    bolt(k, "Crest", (-0.06, 0.05, 1.98), 0.68)
    k.tube("Tail", [(0, 0.6, 1.25), (0, 1.1, 1.05), (0.15, 1.45, 1.15), (0.25, 1.6, 1.35)], 0.07, "skydeep")
    bolt(k, "TailBolt", (0.22, 1.6, 1.3), 0.4, lean=0.3)
    aura = k.ring("Aura", (0, 0.42, 1.45), 1.3, 0.045, "sun", rot=(90, 0, 0))
    aura.data.materials[0] = k.mat("sun", emit=2.0)
