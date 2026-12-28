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
        # dragon wing: three knitting-needle fingers webbed with lace
        root = (0.6 * s, 0.35, 1.45)
        for j, (a, ln) in enumerate(((20, 1.25), (50, 1.15), (82, 0.95))):
            d = math.radians(a)
            tip = (root[0] + math.sin(d) * ln * s, 0.5, root[2] + math.cos(d) * ln)
            k.tube(f"Finger{side}{j}", [root, ((root[0] + tip[0]) / 2, 0.45, (root[2] + tip[2]) / 2 + 0.08), tip],
                   0.045, "thimble", taper=False)
            k.ball(f"FingerKnob{side}{j}", tip, 0.07, "gold", sub=2)
            if j < 2:
                d2 = math.radians(a + 30)
                mid = (root[0] + (math.sin(d) + math.sin(d2)) * 0.36 * s, 0.48, root[2] + (math.cos(d) + math.cos(d2)) * 0.36)
                k.ball(f"Web{side}{j}", mid, 1, "white", (0.58, 0.04, 0.4), rot=(0, (a + 15) * s, 0))
                for h in range(3):
                    hm = (mid[0] + (h - 1) * 0.12 * s * math.cos(math.radians(a)), mid[1] - 0.03,
                          mid[2] - (h - 1) * 0.12 * math.sin(math.radians(a)))
                    k.ball(f"Lace{side}{j}{h}", hm, 0.05, "cream", (1, 0.3, 1), sub=2)
    for i, (y, z) in enumerate([(0.3, 1.88), (0.7, 1.6), (0.92, 1.15)]):
        k.cone(f"Spike{i}", (0, y, z + 0.08), 0.17, 0.02, 0.38, "berry", rot=(-35 - i * 20, 0, 0))
    k.tube("Tail", [(0, 0.9, 0.6), (0.3, 1.35, 0.4), (0.7, 1.5, 0.3), (0.95, 1.3, 0.2), (1.1, 1.0, 0.15)], 0.08, "yarn", taper=False)
    k.cone("TailTip", (1.17, 0.88, 0.15), 0.18, 0.0, 0.3, "berry", rot=(90, 0, 150))
    k.pair(k.ball, "Foot", 0, (0.4, -0.3, 0.12), 0.22, "berry", (1.0, 1.25, 0.6))
    k.pair(k.ball, "Arm", 0, (0.62, -0.55, 0.95), 0.17, "yarn", (0.8, 0.8, 1.1))
