# Stretch Star (Rare, Black Hole Bouncy Castle): a chunky jelly star, candy-striped like a
# bouncy castle, with one arm stretched out like taffy to wave.
import math

C = (0, 0, 1.15)


def point(k, name, theta, length, r1=0.42, r2=0.1):
    d = (math.cos(math.radians(theta)), 0, math.sin(math.radians(theta)))
    at = lambda s: tuple(c + v * s for c, v in zip(C, d))
    rot = (0, 90 - theta, 0)
    k.cone(name, at(0.3 + length / 2), r1, r2, length, "jelly", rot=rot, verts=32)
    k.ball(name + "Tip", at(0.3 + length), r2 * 1.05, "jelly", sub=3)
    for i, t in enumerate((0.35, 0.7)):
        k.ring(f"{name}Band{i}", at(0.3 + length * t), r1 + (r2 - r1) * t + 0.01, 0.045, "sun", rot=rot)


def build(k):
    k.ball("Body", C, 0.72, "jelly", (1, 0.62, 1))
    point(k, "Top", 90, 1.0)
    point(k, "LegR", 306, 1.0)
    point(k, "LegL", 234, 1.0)
    point(k, "ArmL", 162, 0.85)
    pts = [(0.45, 0, 1.3), (0.9, -0.05, 1.42), (1.35, -0.1, 1.7), (1.55, -0.12, 2.05)]
    k.tube("ArmR", pts, 0.3, "jelly")
    k.ball("Hand", (1.58, -0.12, 2.12), 0.17, "jelly", sub=3)
    for i, (x, z) in enumerate([(0.85, 1.43), (1.3, 1.65)]):
        k.ball(f"Stripe{i}", (x, -0.07, z), 0.2 - 0.06 * i, "sun", (0.45, 1.1, 1.1), rot=(0, -30 - 20 * i, 0), sub=3)
    k.eyes(0.25, -0.43, 1.28, r=0.19)
    k.cheeks(0.43, -0.37, 1.03, r=0.09, colour="rose")
    k.smile((0, -0.44, 1.07), 0.075)
