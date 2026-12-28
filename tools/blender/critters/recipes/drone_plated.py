# Rivet Armadillo (drone: plated): a heavy iron armadillo in banded plates, slow and hard to crack.
from clock import glare, rivets

def build(k):
    for i, (y, r) in enumerate(((-0.5, 0.9), (0.0, 1.0), (0.5, 1.0), (1.0, 0.85))):
        k.ball(f"Band{i}", (0, y, 1.0), r, "slate", (1.0, 0.42, 0.92))
        rivets(k, f"Rivet{i}", (0, y, 1.0), r * 0.97, 9, plane="xz", start=0.17, size=0.06)
    k.ball("Body", (0, 0.25, 0.8), 0.85, "char", (1.0, 1.4, 0.75))
    k.ball("Head", (0, -1.15, 0.85), 0.42, "stone", (0.9, 1.3, 0.8))
    k.cone("Snout", (0, -1.6, 0.78), 0.2, 0.1, 0.4, "stone", rot=(90, 0, 0))
    k.pair(k.cone, "Ear", 0, (0.25, -1.05, 1.25), 0.12, 0.02, 0.3, "stone", rot=(10, 20, 0))
    glare(k, 0.2, -1.45, 0.98, r=0.11)
    for j, y in enumerate((-0.55, 0.85)):
        k.pair(k.cyl, f"Leg{j}", 0, (0.6, y, 0.25), 0.2, 0.5, "char", verts=12)
        k.pair(k.ball, f"Paw{j}", 0, (0.6, y - 0.05, 0.05), 0.24, "stone", (1, 1.2, 0.5))
    k.cone("Tail", (0, 1.65, 0.7), 0.25, 0.04, 0.9, "slate", rot=(-80, 0, 0))
