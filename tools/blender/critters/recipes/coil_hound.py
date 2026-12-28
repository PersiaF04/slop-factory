# Yarn Dragon (Legendary, Grandma's Attic): a dragon wound from a ball of yarn, with knitting
# needle horns, lacy doily wings and a loose strand for a tail.
import math


def build(k):
    k.ball("Body", (0, 0.1, 0.9), 0.85, "yarn")
    k.ball("Head", (0, -0.35, 1.8), 0.62, "yarn")
    for i, (o, r, rot) in enumerate([
        (0.9, 0.85, (20, 30, 0)), (0.9, 0.85, (80, -10, 40)), (0.9, 0.85, (-40, 60, 10)), (0.9, 0.85, (60, 70, -30)),
        (1.8, 0.62, (15, -40, 0)), (1.8, 0.62, (75, 20, 50)), (1.8, 0.62, (-30, 70, 0)),
    ]):
        y = 0.1 if o < 1 else -0.35
        k.ring(f"Strand{i}", (0, y, o), r, 0.035, "rose" if i % 2 else "berry", rot=rot)
    k.ball("Belly", (0, -0.55, 0.75), 0.45, "cream", (1.1, 0.6, 1.0))
    k.ball("Snout", (0, -0.85, 1.66), 0.3, "yarn", (1.0, 1.25, 0.72), rot=(-10, 0, 0))
    k.pair(k.ball, "Nostril", 0, (0.1, -1.1, 1.82), 0.04, "berry")
    k.pair(k.cone, "Fang", 0, (0.12, -1.09, 1.5), 0.04, 0.0, 0.1, "white", rot=(180, 0, 0))
    k.eyes(0.27, -0.88, 1.92, r=0.17)
    k.cheeks(0.46, -0.8, 1.66)
    k.smile((0, -1.15, 1.57), size=0.07)
    for s, side in ((1, "R"), (-1, "L")):
        k.cyl(f"Needle{side}", (0, -0.3, 2.42), 0.04, 1.6, "thimble", rot=(-20, 40 * s, 0))
        k.ball(f"NeedleKnob{side}", (0.48 * s, -0.03, 2.99), 0.1, "gold")
        # doily wing: lace disc with a scalloped rim and holes
        cx, cz = 1.05 * s, 1.5
        k.cyl(f"Doily{side}", (cx, 0.45, cz), 0.6, 0.04, "white", rot=(90, 0, -35 * s), verts=32)
        for i in range(14):
            a = i / 14 * math.tau
            dx, dz = math.cos(a) * 0.6, math.sin(a) * 0.6
            k.ball(f"Scallop{side}{i}", (cx + dx * math.cos(math.radians(35)), 0.45 + dx * math.sin(math.radians(35)) * s, cz + dz), 0.1, "white", (1, 1, 1))
        for i in range(6):
            a = i / 6 * math.tau
            dx, dz = math.cos(a) * 0.33, math.sin(a) * 0.33
            k.ball(f"Lace{side}{i}", (cx + dx * 0.82, 0.45 + dx * 0.57 * s - 0.03, cz + dz), 0.07, "cream", (1, 0.3, 1))
    for i, (y, z) in enumerate([(0.3, 1.88), (0.7, 1.6), (0.92, 1.15)]):
        k.ball(f"Pom{i}", (0, y, z), 0.15, "berry")
    k.tube("Tail", [(0, 0.9, 0.6), (0.3, 1.35, 0.4), (0.7, 1.5, 0.3), (0.95, 1.3, 0.2), (1.1, 1.0, 0.15)], 0.06, "yarn", taper=False)
    k.pair(k.ball, "Foot", 0, (0.4, -0.3, 0.12), 0.22, "berry", (1.0, 1.25, 0.6))
    k.pair(k.ball, "Arm", 0, (0.62, -0.55, 0.95), 0.17, "yarn", (0.8, 0.8, 1.1))
