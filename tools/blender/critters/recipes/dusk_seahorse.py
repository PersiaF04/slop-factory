# Parmesan Crab (Rare, Spaghetti Reef): a crab wearing a parmesan wedge as its shell, gripping a tiny fork.
import math


def build(k):
    k.ball("Body", (0, 0, 0.6), 0.7, "coral", (1.3, 1.0, 0.6))
    # the parmesan wedge: a triangular prism with a crust rind and grainy flecks
    k.cyl("Wedge", (0, 0.15, 1.12), 0.85, 0.95, "cheese", rot=(90, 0, 0), verts=3, scale=(1.15, 1, 1))
    k.cyl("Rind", (0, 0.66, 1.1), 0.9, 0.08, "honey", rot=(90, 0, 0), verts=3, scale=(1.15, 1, 1))
    for i, (x, y, z) in enumerate([(0.25, -0.33, 1.35), (-0.2, -0.33, 1.55), (0.05, -0.33, 1.75), (-0.55, -0.33, 0.98),
                                   (0.6, -0.33, 0.95), (0.4, 0.1, 1.42), (-0.4, 0.3, 1.42), (0.0, 0.2, 1.95)]):
        k.ball(f"Fleck{i}", (x, y, z), 0.05, "cream", sub=2)
    k.ball("Face", (0, -0.55, 0.6), 0.42, "salmon", (1.3, 0.5, 0.75))
    for s, side in ((1, "R"), (-1, "L")):
        k.tube(f"Stalk{side}", [(0.28 * s, -0.6, 0.75), (0.32 * s, -0.68, 1.1), (0.34 * s, -0.7, 1.3)], 0.07, "coral",
               taper=False)
        k.ball(f"EyeBall{side}", (0.34 * s, -0.7, 1.42), 0.2, "white", sub=3)
    k.eyes(0.34, -0.84, 1.44, r=0.14)
    k.cheeks(0.4, -0.78, 0.55, 0.08)
    k.smile((0, -0.84, 0.52), 0.08)
    # big claws, three legs a side
    for s, side in ((1, "R"), (-1, "L")):
        k.tube(f"Arm{side}", [(0.75 * s, -0.25, 0.6), (1.05 * s, -0.45, 0.75), (1.0 * s, -0.7, 0.95)], 0.12, "coral",
               taper=False)
        k.ball(f"Claw{side}", (1.0 * s, -0.8, 1.05), 0.3, "coral", (0.75, 0.9, 1))
        k.ball(f"Pincer{side}", (1.0 * s, -0.95, 1.33), 0.17, "coral", (0.6, 0.8, 1.2), rot=(25, 0, 0), sub=3)
        k.ball(f"ClawTip{side}", (1.0 * s, -1.05, 1.12), 0.1, "salmon", sub=2)
        for j in range(3):
            y = -0.15 + j * 0.3
            k.tube(f"Leg{side}{j}", [(0.8 * s, y, 0.5), (1.15 * s, y + 0.05, 0.45), (1.25 * s, y + 0.1, 0.1)], 0.08, "coral")
    # the Rare accessory: a little fork held upright in the right claw
    k.cyl("ForkHandle", (1.22, -0.82, 1.3), 0.04, 1.0, "thimble", verts=8)
    k.cyl("ForkNeck", (1.22, -0.82, 1.83), 0.12, 0.08, "thimble", rot=(90, 0, 0), verts=4, scale=(1, 0.4, 1))
    for j in (-1, 0, 1):
        k.cyl(f"Tine{j}", (1.22 + j * 0.08, -0.82, 2.0), 0.025, 0.3, "thimble", verts=6)
    k.tube("Noodle", [(1.22, -0.9, 2.02), (1.34, -0.82, 1.98), (1.22, -0.74, 1.94), (1.1, -0.82, 1.9), (1.22, -0.9, 1.86), (1.3, -0.85, 1.72)], 0.035, "pasta")
