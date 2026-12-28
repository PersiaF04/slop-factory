# Ding Bat (Rare, The Microwave Nebula): a round little bat wearing a golden "ding!" service bell,
# with big scalloped wings and tiny fangs.


def build(k):
    k.ball("Body", (0, 0, 1.0), 0.85, "plum")
    k.ball("Belly", (0, -0.42, 0.83), 0.55, "lilac", (1.1, 0.55, 0.95))
    k.eyes(0.3, -0.76, 1.15, r=0.19)
    k.cheeks(0.54, -0.7, 0.9, 0.1)
    k.smile((0, -0.83, 0.91), 0.08)
    for s in (1, -1):
        k.cone(f"Fang{s}", (0.07 * s, -0.84, 0.84), 0.035, 0.0, 0.1, "white", rot=(180, 0, 0), verts=8)
        k.cone(f"Ear{s}", (0.5 * s, 0.0, 1.8), 0.28, 0.02, 0.62, "plum", rot=(0, 28 * s, 0))
        k.cone(f"EarIn{s}", (0.48 * s, -0.12, 1.77), 0.18, 0.01, 0.48, "orchid", rot=(0, 28 * s, 0))
        k.ball(f"Wing{s}", (1.15 * s, 0.2, 1.2), 0.62, "violet", (1.35, 0.14, 0.85), rot=(0, -12 * s, 0))
        for j, (x, z) in enumerate([(0.75, 0.68), (1.2, 0.62), (1.65, 0.75)]):
            k.ball(f"Scallop{s}{j}", (x * s, 0.2, z), 0.26, "violet", (1.0, 0.14, 0.9), sub=3)
        k.tube(f"WingArm{s}", [(0.6 * s, 0.15, 1.35), (1.2 * s, 0.22, 1.78), (1.95 * s, 0.25, 1.35)], 0.075, "night")
        k.ball(f"Claw{s}", (1.95 * s, 0.25, 1.33), 0.08, "night", sub=3)
    k.ball("Bell", (0, 0.05, 1.85), 0.38, "gold", (1.0, 1.0, 0.8))
    k.cyl("BellRim", (0, 0.05, 1.71), 0.42, 0.08, "honey")
    k.cyl("BellStem", (0, 0.05, 2.21), 0.05, 0.12, "honey")
    k.ball("BellButton", (0, 0.05, 2.31), 0.11, "gold", (1, 1, 0.7))
    k.ball("BellShine", (-0.15, -0.22, 1.97), 0.08, "starlight", (1, 0.6, 1.2), sub=3)
    k.pair(k.ball, "Foot", 0, (0.32, -0.3, 0.1), 0.19, "night", (1.0, 1.3, 0.55))
