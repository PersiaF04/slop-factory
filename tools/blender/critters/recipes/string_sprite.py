# String Sprite (Common, The Final Kite): a little mint sprite with a loop of kite string for
# a cowlick, trailing a string tail.
import math


def build(k):
    k.ball("Body", (0, 0, 0.98), 0.88, "mint", (1, 0.95, 1.05))
    k.ball("Belly", (0, -0.36, 0.68), 0.6, "ice", (1.05, 0.7, 0.75))
    loop = [(0, 0.05, 1.8), (0, 0.05, 2.05)]
    for i in range(13):
        a = math.radians(-90 - i * 30)
        loop.append((0.3 * math.cos(a) + 0.02 * i, 0.05, 2.32 + 0.27 * math.sin(a)))
    loop.append((0.45, 0.05, 2.2))
    k.tube("Loop", loop, 0.075, "cream", taper=False)
    k.ball("Knot", (0, 0.05, 1.9), 0.11, "cream", sub=3)
    k.ball("LoopEnd", (0.45, 0.05, 2.2), 0.08, "cream", sub=3)
    k.tube("Tail", [(0, 0.75, 0.6), (0.2, 1.15, 0.45), (0.5, 1.3, 0.3), (0.7, 1.45, 0.12)], 0.06, "cream", taper=False)
    k.ball("TailEnd", (0.7, 1.45, 0.12), 0.08, "cream", sub=3)
    k.eyes(0.3, -0.78, 1.12, r=0.19)
    k.cheeks(0.52, -0.7, 0.88)
    k.smile((0, -0.86, 0.88))
    k.pair(k.ball, "Arm", 0, (0.86, -0.2, 0.85), 0.17, "mint", (0.8, 0.8, 1.1))
    k.pair(k.ball, "Foot", 0, (0.34, -0.25, 0.1), 0.2, "jade", (1.0, 1.25, 0.6))
