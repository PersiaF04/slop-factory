# Tin Moth (drone: glider): a brass moth on stamped tin wings, with a propeller key in its tail.
from clock import glare, rivets

HEIGHT = 2.2

def build(k):
    k.ball("Body", (0, 0.2, 1.0), 0.32, "honey", (0.9, 2.6, 0.9))
    for i in range(4):
        k.ring(f"Stripe{i}", (0, -0.1 + i * 0.3, 1.0), 0.29, 0.035, "crust", rot=(90, 0, 0))
    k.ball("Head", (0, -0.75, 1.05), 0.3, "crust")
    glare(k, 0.14, -0.98, 1.12, r=0.1)
    for s, side in ((1, "R"), (-1, "L")):
        k.ball(f"WingF{side}", (0.95 * s, -0.15, 1.15), 0.8, "thimble", (1.0, 0.65, 0.05), rot=(0, -8 * s, 15 * s))
        k.ball(f"WingFEdge{side}", (0.95 * s, -0.15, 1.13), 0.86, "gold", (1.0, 0.68, 0.035), rot=(0, -8 * s, 15 * s))
        k.ball(f"WingB{side}", (0.7 * s, 0.6, 1.05), 0.55, "thimble", (1.0, 0.75, 0.05), rot=(0, -8 * s, -20 * s))
        k.ball(f"Spot{side}", (1.15 * s, -0.25, 1.22), 0.2, "rust", (1, 1, 0.08), rot=(0, -8 * s, 15 * s))
        rivets(k, f"WingRivet{side}", (0.95 * s, -0.15, 1.2), 0.45, 6, plane="xy", size=0.04)
        k.tube(f"Antenna{side}", [(0.08 * s, -0.9, 1.25), (0.25 * s, -1.2, 1.6), (0.45 * s, -1.25, 1.75)], 0.025,
               "char", taper=False)
        k.ball(f"AntennaTip{side}", (0.45 * s, -1.25, 1.77), 0.06, "gold")
    k.cyl("Prop", (0, 1.05, 1.0), 0.05, 0.3, "char", rot=(90, 0, 0), verts=8)
    for i, a in enumerate((0, 120, 240)):
        k.ball(f"Blade{i}", (0, 1.2, 1.0), 0.28, "gold", (0.25, 0.04, 1.0), rot=(0, a, 0))
