# Shield Crab (drone: aegis): an iron crab carrying a big round tin shield in its claws.
from clock import glare, rivets

def build(k):
    k.ball("Body", (0, 0.25, 0.9), 0.8, "slate", (1.25, 0.95, 0.6))
    rivets(k, "Shell", (0, 0.25, 1.2), 0.55, 8, plane="xy", size=0.06)
    for s, side in ((1, "R"), (-1, "L")):
        k.cyl(f"Stalk{side}", (0.25 * s, -0.25, 1.4), 0.05, 0.4, "char", verts=8)
        k.ball(f"EyeBall{side}", (0.25 * s, -0.28, 1.62), 0.13, "ink")
        k.ball(f"Pupil{side}", (0.25 * s, -0.38, 1.62), 0.07, "red", emit=3.0)
        k.tube(f"Arm{side}", [(0.8 * s, -0.1, 0.9), (1.05 * s, -0.5, 1.0), (0.75 * s, -0.95, 1.05)], 0.09, "slate",
               taper=False)
        k.ball(f"Claw{side}", (0.65 * s, -1.0, 1.05), 0.2, "stone", (0.9, 0.7, 1.2))
        for j, y in enumerate((0.0, 0.35, 0.7)):
            k.tube(f"Leg{side}{j}", [(0.85 * s, y, 0.75), (1.3 * s, y + 0.05, 0.75), (1.45 * s, y + 0.1, 0.05)], 0.06,
                   "char", taper=False)
    k.cyl("Shield", (0, -1.15, 1.05), 0.8, 0.12, "skylight", rot=(90, 0, 0), verts=32)
    k.ring("ShieldRim", (0, -1.2, 1.05), 0.78, 0.07, "gold", rot=(90, 0, 0))
    k.cyl("ShieldBoss", (0, -1.25, 1.05), 0.25, 0.12, "gold", rot=(90, 0, 0), verts=20)
    rivets(k, "ShieldRivet", (0, -1.26, 1.05), 0.55, 8, plane="xz", size=0.05)
