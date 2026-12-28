# Gear Tick (drone: mite): a tiny round clockwork tick with a gear for a back; pops into two more.
from clock import gear, glare

HEIGHT = 2.0

def build(k):
    k.ball("Body", (0, 0.1, 0.7), 0.62, "rust", (1, 1.1, 0.85))
    gear(k, "BackGear", (0, 0.25, 1.15), 0.42, "gold", axis="z", teeth=10, depth=0.1)
    k.ball("Head", (0, -0.55, 0.62), 0.3, "crust")
    glare(k, 0.14, -0.78, 0.7, r=0.11)
    k.pair(k.cone, "Fang", 0, (0.08, -0.82, 0.45), 0.04, 0.0, 0.16, "thimble", rot=(180, 0, 0))
    for j, y in enumerate((-0.3, 0.05, 0.4, 0.7)):
        for s in (1, -1):
            k.tube(f"Leg{j}{s}", [(0.45 * s, y, 0.55), (0.8 * s, y, 0.6), (0.95 * s, y + 0.05, 0.05)], 0.045, "char",
                   taper=False)
