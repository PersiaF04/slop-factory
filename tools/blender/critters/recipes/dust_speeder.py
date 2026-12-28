# Dust Speeder (Rare, Saturn's Ring Road): a fluffy ring-dust puff leaning into a sprint, racing
# goggles strapped on and a trail of dust whooshing behind it.


def build(k):
    k.ball("Body", (0, 0.05, 1.05), 0.9, "sand", (1.0, 1.05, 1.0), rot=(-18, 0, 0))
    for i, (x, y, z, r) in enumerate([(0.2, 0.85, 1.15, 0.48), (-0.25, 1.3, 0.95, 0.36), (0.15, 1.68, 1.2, 0.26),
                                      (-0.12, 1.95, 0.9, 0.17), (0.08, 2.15, 1.12, 0.1)]):
        k.ball(f"Dust{i}", (x, y, z), r, ("toast", "sand")[i % 2], sub=3)
    for i, (x, y, z, r) in enumerate([(0.55, 0.35, 1.7, 0.3), (-0.55, 0.35, 1.7, 0.3), (0.0, 0.3, 1.9, 0.34),
                                      (0.7, 0.4, 0.9, 0.3), (-0.7, 0.4, 0.9, 0.3)]):
        k.ball(f"Fluff{i}", (x, y, z), r, "sand", sub=3)
    k.ball("Belly", (0, -0.4, 0.85), 0.55, "cream", (1.05, 0.5, 0.85))
    k.ring("Strap", (0, 0.05, 1.55), 0.74, 0.06, "red", rot=(-12, 0, 0))
    for s in (1, -1):
        k.ring(f"Goggle{s}", (0.27 * s, -0.68, 1.72), 0.2, 0.06, "gold", rot=(70, 0, 0))
        k.ball(f"Lens{s}", (0.27 * s, -0.66, 1.72), 0.18, "ice", (1, 0.4, 1), rot=(-20, 0, 0))
        k.ball(f"LensShine{s}", (0.22 * s, -0.74, 1.79), 0.05, "white")
        k.cone(f"Fin{s}", (0.62 * s, 0.35, 1.95), 0.16, 0.0, 0.55, "toast", rot=(-60, -25 * s, 0))
    k.cyl("Bridge", (0, -0.7, 1.72), 0.04, 0.16, "gold", rot=(0, 90, 0))
    k.eyes(0.29, -0.84, 1.22, r=0.17)
    k.cheeks(0.52, -0.76, 0.98, 0.09)
    k.smile((0, -0.9, 1.0), 0.07)
    k.pair(k.ball, "Arm", 0, (0.8, -0.35, 0.95), 0.17, "sand", (0.8, 1.2, 0.9), rot=(30, 0, 0))
    k.pair(k.ball, "Foot", 0, (0.36, -0.3, 0.12), 0.22, "red", (1.0, 1.45, 0.55))
    k.pair(k.ball, "Sole", 0, (0.36, -0.32, 0.06), 0.2, "white", (1.0, 1.4, 0.3))
