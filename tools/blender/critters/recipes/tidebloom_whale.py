# Lasagna Whale (Mythic, Spaghetti Reef): a whale built from stacked lasagna sheets, spouting a glowing neon fountain under a starlight halo.
import math
from mathutils import Matrix

HEIGHT = 2.7
LAYERS = [  # bottom, top, front y, back y, width, colour: sheets step down toward the tail like a whale's back
    (0.06, 0.3, -1.2, 1.3, 1.7, "pasta"), (0.3, 0.42, -1.16, 1.22, 1.64, "tomato"), (0.42, 0.62, -1.3, 1.12, 1.8, "pasta"),
    (0.62, 0.74, -1.25, 1.0, 1.72, "cream"), (0.74, 0.94, -1.32, 0.86, 1.76, "pasta"), (0.94, 1.06, -1.26, 0.7, 1.66, "tomato"),
    (1.06, 1.26, -1.24, 0.5, 1.6, "pasta"), (1.26, 1.4, -1.12, 0.32, 1.46, "cheese"),
]


def slab(k, name, x0, x1, y0, y1, z0, z1, colour):
    """A rounded box: a 4-sided kit cylinder squared up, sized, then bevelled."""
    o = k.cyl(name, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), 1, 1, colour, verts=4)
    o.data.transform(Matrix.Diagonal(((x1 - x0) / 2 ** 0.5, (y1 - y0) / 2 ** 0.5, z1 - z0, 1)) @ Matrix.Rotation(math.pi / 4, 4, "Z"))
    bev = o.modifiers.new("Bevel", "BEVEL")
    bev.width, bev.segments = min(0.07, (z1 - z0) * 0.45), 3
    return o


def build(k):
    for i, (z0, z1, y0, y1, w, col) in enumerate(LAYERS):
        slab(k, f"Layer{i}", -w / 2, w / 2, y0, y1, z0, z1, col)
        if col == "pasta":  # ruffled long edges, like a real lasagna sheet
            n = int((y1 - y0) / 0.2)
            for j in range(n + 1):
                y = y0 + 0.08 + j * (y1 - y0 - 0.16) / n
                for s in (1, -1):
                    k.ball(f"Ruffle{i}_{j}{s}", (s * w / 2, y, (z0 + z1) / 2), (z1 - z0) * 0.6, "pasta", (0.7, 1, 1), sub=2)
    for j, (x, y) in enumerate([(0.5, -1.13), (-0.42, -1.13), (0.1, -1.13), (0.74, -0.5), (-0.74, -0.2), (0.74, 0.1)]):
        k.ball(f"CheeseDrip{j}", (x, y, 1.24), 0.07, "cheese", (1, 1, 1.9), sub=2)
    for j, (x, y) in enumerate([(0.62, -1.17), (-0.55, -1.17), (0.83, -0.4), (-0.83, 0.5)]):
        k.ball(f"SauceDrip{j}", (x, y, 0.28), 0.06, "tomato", (1, 1, 1.8), sub=2)
    k.eyes(0.42, -1.34, 0.86, r=0.21)
    k.cheeks(0.66, -1.33, 0.56, 0.09)
    k.smile((0, -1.35, 0.55), 0.11)
    k.pair(k.ball, "Flipper", 0, (1.0, -0.55, 0.35), 0.36, "pasta", (1.1, 0.75, 0.2), rot=(0, 25, -25), sub=3)
    k.tube("Tail", [(0, 1.1, 0.35), (0, 1.55, 0.5), (0, 1.85, 0.95), (0, 1.9, 1.3)], 0.3, "pasta")
    k.pair(k.ball, "Fluke", 0, (0.38, 1.92, 1.42), 0.42, "pasta", (1.0, 0.4, 0.22), rot=(0, -30, 10), sub=3)
    k.pair(k.ball, "FlukeSauce", 0, (0.38, 1.9, 1.49), 0.3, "tomato", (1.0, 0.38, 0.13), rot=(0, -30, 10), sub=3)
    for j, (x, ry) in enumerate(((0, 0), (0.16, 35), (-0.16, -35))):
        k.ball(f"Basil{j}", (x + 0.4, 0.05, 1.52), 0.17, "leaf" if j else "fern", (0.45, 0.18, 1.0), rot=(0, ry, 0), sub=3)
    # Mythic flourish: a glowing neon spout bursting into droplets under a starlight halo
    k.cyl("Blowhole", (0, -0.55, 1.42), 0.13, 0.06, "char", verts=16)
    k.ball("Spout", (0, -0.55, 1.75), 0.14, "neon", (1, 1, 2.6), sub=3, emit=2.0)
    k.ball("SpoutTop", (0, -0.55, 2.18), 0.18, "neon", sub=3, emit=2.0)
    for j in range(7):
        a = math.radians(j * 360 / 7)
        c, s = math.cos(a), math.sin(a)
        k.tube(f"Stream{j}", [(0, -0.55, 2.18), (c * 0.25, -0.55 + s * 0.25, 2.32), (c * 0.42, -0.55 + s * 0.42, 2.2)],
               0.06, "neon", taper=False)
        k.ball(f"Splash{j}", (c * 0.44, -0.55 + s * 0.44, 2.17), 0.08, "cosmic", sub=2, emit=1.5)
    k.ring("Halo", (0, -0.55, 2.6), 0.42, 0.04, "starlight", rot=(10, 0, 0))
    for j in range(6):
        a = math.radians(j * 60)
        k.ball(f"Star{j}", (math.cos(a) * 0.42, -0.55 + math.sin(a) * 0.41, 2.6 + math.sin(a) * 0.07), 0.07,
               "starlight", sub=2, emit=3.0)
