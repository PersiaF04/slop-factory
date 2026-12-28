# Tin Mouse (drone: scout): a wind-up tin mouse with riveted ears, a coil tail and a key in its back.
from clock import key, glare, rivets

def build(k):
    k.ball("Body", (0, 0.15, 0.85), 0.8, "stone", (0.9, 1.25, 0.85))
    k.ball("Belly", (0, -0.05, 0.62), 0.6, "thimble", (0.85, 1.05, 0.6))
    k.ball("Head", (0, -0.85, 1.25), 0.55, "stone", (1, 1.05, 0.95))
    k.cone("Snout", (0, -1.42, 1.15), 0.32, 0.08, 0.55, "stone", rot=(90, 0, 0))
    k.ball("Nose", (0, -1.7, 1.15), 0.1, "cherry")
    for s, side in ((1, "R"), (-1, "L")):
        k.cyl(f"Ear{side}", (0.42 * s, -0.75, 1.78), 0.32, 0.08, "slate", rot=(90, 0, 25 * s), verts=24)
        k.cyl(f"EarInner{side}", (0.42 * s, -0.8, 1.78), 0.22, 0.04, "rust", rot=(90, 0, 25 * s), verts=24)
        k.cyl(f"Whisker{side}", (0.3 * s, -1.55, 1.12), 0.015, 0.55, "char", rot=(0, 90, 10 * s), verts=6)
    glare(k, 0.2, -1.3, 1.38, r=0.13)
    rivets(k, "Seam", (0, 0.15, 0.85), 0.72, 10, plane="xz")
    for j, y in enumerate((-0.4, 0.6)):
        k.pair(k.ball, f"Foot{j}", 0, (0.45, y, 0.14), 0.2, "slate", (1, 1.4, 0.6))
    k.tube("Tail", [(0, 1.1, 0.7), (0, 1.55, 0.55), (0.25, 1.85, 0.75), (0.05, 2.0, 1.0), (-0.2, 1.85, 0.95)],
           0.06, "thimble", taper=False)
    key(k, "Key", (0, 0.95, 1.15), 1.1)
