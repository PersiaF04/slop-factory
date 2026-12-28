# Ring Racer Snail (Common, Saturn's Ring Road): a snail whose shell is a little ringed planet.


def build(k):
    k.ball("Foot", (0, 0.1, 0.32), 0.6, "mint", (0.85, 1.75, 0.55))
    k.ball("Head", (0, -0.68, 0.95), 0.58, "mint", (1.0, 0.95, 1.05))
    k.eyes(0.24, -1.17, 1.05, r=0.18)
    k.cheeks(0.42, -1.1, 0.8, 0.09)
    k.smile((0, -1.22, 0.82), 0.07)
    for s in (1, -1):
        k.tube(f"Stalk{s}", [(0.2 * s, -0.75, 1.45), (0.3 * s, -0.85, 1.75), (0.38 * s, -0.95, 1.95)], 0.05, "mint",
               taper=False)
        k.ball(f"StalkTip{s}", (0.38 * s, -0.95, 1.98), 0.11, "sun")
    k.ball("Shell", (0, 0.42, 1.35), 0.82, "amber")
    for i, (z, r) in enumerate([(1.7, 0.68), (1.05, 0.74)]):
        k.ring(f"Band{i}", (0, 0.42, z), r, 0.06, "honey", rot=(0, 0, 0))
    k.ball("Spot", (0.45, -0.05, 1.7), 0.12, "honey", (1, 1, 0.3), rot=(50, 0, 30), sub=3)
    k.ring("Ring", (0, 0.42, 1.38), 1.25, 0.06, "lilac", rot=(-18, 12, 0), scale=(1, 1, 0.6))
    k.ring("RingInner", (0, 0.42, 1.38), 1.08, 0.04, "cosmic", rot=(-18, 12, 0), scale=(1, 1, 0.6))
