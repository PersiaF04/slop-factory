# The String Itself (Mythic, The Final Kite): the last kite string at the end of the sky, a
# glowing coil strung with star beads, with a sleepy-happy face and a bow at its loose end.
import math


def build(k):
    pts = []
    for i in range(61):
        t = i / 60
        a = -math.pi / 2 + t * 6 * math.pi
        r = 0.85 - 0.45 * t
        pts.append((r * math.cos(a), r * math.sin(a), 0.18 + 1.12 * t))
    k.tube("Coil", pts, 0.17, "cosmic", taper=False)
    for i in range(3, 58, 6):
        k.ball(f"Bead{i}", pts[i], 0.2, ["starlight", "neon", "gold"][i // 6 % 3], sub=3, emit=1.2)
    k.ball("End", pts[0], 0.17, "cosmic", sub=3)
    k.ball("Head", (0, 0, 1.68), 0.5, "starlight")
    k.ball("Core", (0, 0.06, 1.3), 0.3, "cosmic", sub=3)
    k.eyes(0.2, -0.44, 1.75, r=0.16)
    k.cheeks(0.33, -0.36, 1.57, r=0.08, colour="orchid")
    k.smile((0, -0.49, 1.58), 0.06)
    k.tube("LooseEnd", [(0, 0.05, 2.12), (0.1, 0.12, 2.35), (0.35, 0.12, 2.42), (0.45, 0.1, 2.6)], 0.09, "cosmic", taper=False)
    k.ball("BowKnot", (0.45, 0.1, 2.62), 0.08, "jelly", sub=3)
    k.pair(k.cone, "Bow", 0.0, (0.0, 0.1, 2.62), 0.12, 0.0, 0.26, "jelly", rot=(0, -90, 0), verts=12)
    for o in k.root.children:
        if o.name.startswith("Bow") and o.name != "BowKnot":
            o.location.x += 0.45 + (0.13 if o.name.endswith("R") else -0.13) * 1
    for i, (r, rot, c) in enumerate([(1.12, (72, 0, 18), "cosmic"), (1.3, (105, 0, -24), "neon")]):
        k.ring(f"Orbit{i}", (0, 0, 0.95), r, 0.03, c, rot=rot).data.materials[0] = k.mat(c, emit=1.2)
