# Jam Jar Owl (Legendary, Crystal Canopy): an owl that is a jar of berry jam, its gingham lid cloth tied into ear tufts.
import math


def build(k):
    k.cyl("Jar", (0, 0, 0.8), 0.8, 1.14, "berry", verts=32)
    k.ring("JarBase", (0, 0, 0.25), 0.7, 0.15, "berry")
    k.ball("JarBottom", (0, 0, 0.24), 0.78, "berry", (1, 1, 0.28))
    k.cyl("Headspace", (0, 0, 1.45), 0.79, 0.14, "ice", verts=32)
    k.ring("JarShoulder", (0, 0, 1.58), 0.68, 0.14, "ice")
    k.ring("JamLine", (0, 0, 1.38), 0.8, 0.05, "cherry")
    k.ring("Rim", (0, 0, 1.68), 0.66, 0.08, "ice")
    k.ball("Glint", (-0.62, -0.42, 1.0), 0.13, "white", (0.5, 0.5, 3.0), rot=(0, 0, 35), sub=3)
    k.ball("Glint2", (-0.42, -0.66, 1.42), 0.06, "white", sub=2)
    # owl face on a cream jar label
    k.ball("Label", (0, -0.62, 0.95), 0.55, "cream", (1.25, 0.35, 0.95))
    for s in (1, -1):
        k.ball(f"EyeDisc{s}", (0.3 * s, -0.78, 1.06), 0.27, "white", (1, 0.3, 1), sub=3)
    k.eyes(0.3, -0.84, 1.06, r=0.19)
    k.cone("Beak", (0, -0.86, 0.86), 0.1, 0.0, 0.18, "gold", rot=(180, 0, 0), verts=12, scale=(1, 0.6, 1))
    k.cheeks(0.52, -0.8, 0.8, 0.08)
    for j, (x, z) in enumerate(((-0.25, 0.6), (0.25, 0.6), (0, 0.52))):
        k.ball(f"Berry{j}", (x, -0.83, z), 0.06, "cherry", sub=2)
    # gingham cloth lid: red dome, white checks, corners up as ear tufts, tied with a gold ribbon
    k.ball("Cloth", (0, 0, 1.76), 0.7, "red", (1.15, 1.15, 0.38))
    for j in range(12):
        a = math.radians(j * 30)
        rr = 0.42 if j % 2 else 0.62
        k.ball(f"Check{j}", (math.cos(a) * rr, math.sin(a) * rr, 1.76 + (0.2 if j % 2 else 0.11)), 0.09, "white",
               (1, 1, 0.35), sub=2)
    k.ball("CheckTop", (0, 0, 2.03), 0.1, "white", (1, 1, 0.3), sub=2)
    k.pair(k.cone, "Tuft", 0, (0.62, -0.05, 2.05), 0.24, 0.02, 0.6, "red", rot=(0, 35, 0), verts=4)
    k.pair(k.ball, "TuftCheck", 0, (0.66, -0.15, 2.05), 0.07, "white", (1, 0.4, 1), sub=2)
    k.ring("Ribbon", (0, 0, 1.64), 0.8, 0.065, "gold")
    k.pair(k.ball, "Bow", 0, (0.22, -0.84, 1.66), 0.16, "gold", (1.3, 0.5, 0.8), rot=(0, 20, 0), sub=3)
    k.ball("BowKnot", (0, -0.88, 1.65), 0.08, "gold", sub=3)
    # jam-dipped wings and golden toes
    for s, side in ((1, "R"), (-1, "L")):
        k.ball(f"Wing{side}", (0.82 * s, 0.05, 0.95), 0.45, "cherry", (0.35, 0.9, 1.1), rot=(0, 15 * s, 0), sub=3)
        k.ball(f"WingTip{side}", (0.9 * s, 0.15, 0.6), 0.25, "cherry", (0.35, 0.8, 1), sub=3)
        for j in range(3):
            k.ball(f"Toe{side}{j}", ((0.28 + (j - 1) * 0.12) * s, -0.72, 0.07), 0.08, "gold", (1, 1.4, 0.6), sub=2)
    # the Legendary flourish: a glowing ring of jam drops and berries orbiting the jar
    k.ring("Aura", (0, 0.1, 2.5), 0.78, 0.045, "gold", rot=(14, 0, 0))
    for j in range(12):
        a = math.radians(j * 30 + 15)
        x, y = math.cos(a) * 0.78, 0.1 + math.sin(a) * 0.78 * math.cos(math.radians(14))
        z = 2.5 + math.sin(a) * 0.78 * math.sin(math.radians(14)) - 0.07
        k.ball(f"AuraBead{j}", (x, y, z), 0.1, "jelly" if j % 2 else "cherry", sub=2)
