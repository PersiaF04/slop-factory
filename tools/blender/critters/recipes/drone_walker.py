# Sovereign Spider (drone: walker, the boss): an iron spider with a crowned head, a great clock-
# face back and eight piston legs. It is the Iron Sovereign's own march captain.
from clock import gear, glare, rivets, key
import math

HEIGHT = 3.0
BUDGET = 4000

def build(k):
    k.ball("Abdomen", (0, 0.75, 1.55), 1.0, "char", (1.05, 1.2, 0.9))
    k.cyl("ClockFace", (0, 0.75, 2.38), 0.72, 0.1, "cream", verts=32)
    k.ring("ClockRim", (0, 0.75, 2.42), 0.72, 0.07, "gold")
    for i in range(12):
        a = 2 * math.pi * i / 12
        k.ball(f"Hour{i}", (math.sin(a) * 0.58, 0.75 + math.cos(a) * 0.58, 2.45), 0.04, "ink", sub=2)
    k.cyl("HandA", (0, 0.92, 2.46), 0.03, 0.4, "ink", rot=(90, 0, 0), verts=6)
    k.cyl("HandB", (0.13, 0.75, 2.46), 0.03, 0.28, "ink", rot=(0, 90, 0), verts=6)
    k.ball("Thorax", (0, -0.45, 1.45), 0.7, "slate", (1, 1, 0.85))
    rivets(k, "Collar", (0, -0.45, 1.45), 0.68, 12, plane="xz")
    k.ball("Head", (0, -1.15, 1.6), 0.5, "slate")
    glare(k, 0.2, -1.55, 1.7, r=0.15)
    for s in (1, -1):
        k.ball(f"SmallEye{s}", (0.38 * s, -1.42, 1.9), 0.07, "red", emit=3.0)
    k.pair(k.cone, "Fang", 0, (0.15, -1.55, 1.25), 0.07, 0.0, 0.3, "thimble", rot=(160, 0, 0))
    k.cyl("Crown", (0, -1.15, 2.12), 0.32, 0.22, "gold", verts=16)
    for i in range(5):
        a = 2 * math.pi * i / 5
        k.cone(f"CrownPoint{i}", (math.sin(a) * 0.28, -1.15 + math.cos(a) * 0.28, 2.33), 0.08, 0.0, 0.22, "gold",
               verts=8)
    k.ball("CrownGem", (0, -1.45, 2.15), 0.07, "red", emit=2.0)
    for j, (y, spread) in enumerate(((-0.75, -30), (-0.45, -8), (-0.15, 12), (0.15, 32))):
        for s in (1, -1):
            a = math.radians(spread)
            knee = (1.3 * s, y + math.sin(a) * 0.8, 2.1)
            foot = (1.75 * s, y + math.sin(a) * 1.25, 0.05)
            k.tube(f"Upper{j}{s}", [(0.5 * s, y, 1.45), ((0.5 * s + knee[0]) / 2, (y + knee[1]) / 2, 2.15), knee],
                   0.13, "slate", taper=False)
            k.ball(f"Knee{j}{s}", knee, 0.15, "gold", sub=3)
            k.tube(f"Lower{j}{s}", [knee, ((knee[0] + foot[0]) / 2, (knee[1] + foot[1]) / 2, 1.1), foot], 0.1,
                   "thimble", taper=False)
    gear(k, "SideGearR", (0.95, 0.75, 1.5), 0.35, "gold", axis="x", teeth=12)
    gear(k, "SideGearL", (-0.95, 0.75, 1.5), 0.35, "gold", axis="x", teeth=12)
    key(k, "Key", (0, 1.8, 1.6), 1.5)
