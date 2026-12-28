# Crater Bunny (Common, Moon Bounce House): a round moon-rock bunny dotted with craters.
from mathutils import Vector


def crater(k, name, c, r, d, size):
    """A dimple on a sphere of radius r at centre c, facing direction d."""
    d = Vector(d).normalized()
    rot = d.to_track_quat("Z", "Y").to_euler()
    k.ball(name, Vector(c) + d * r * 0.985, size, "slate", (1, 1, 0.22), sub=3).rotation_euler = rot
    k.ring(name + "Rim", Vector(c) + d * r * 1.0, size, size * 0.24, "stone").rotation_euler = rot


def build(k):
    k.ball("Body", (0, 0, 1.0), 0.95, "fog")
    k.ball("Belly", (0, -0.42, 0.72), 0.6, "cloud", (1.0, 0.6, 0.85))
    for i, (d, s) in enumerate([((0.8, 0.1, 0.45), 0.2), ((-0.75, 0.3, 0.6), 0.15), ((0.3, 0.6, 0.75), 0.17),
                                ((-0.35, 0.85, 0.2), 0.22), ((0.55, 0.75, -0.1), 0.14), ((-0.15, 0.2, 1.0), 0.13),
                                ((-0.85, -0.25, 0.1), 0.12), ((0.55, -0.45, 0.85), 0.12), ((-0.4, -0.35, 0.95), 0.09)]):
        crater(k, f"Crater{i}", (0, 0, 1.0), 0.95, d, s)
    k.pair(k.ball, "Ear", 0, (0.34, 0.12, 2.15), 0.62, "fog", (0.33, 0.2, 1.0), rot=(-8, 14, 0))
    k.pair(k.ball, "EarIn", 0, (0.34, 0.03, 2.18), 0.46, "blush", (0.2, 0.1, 0.92), rot=(-8, 14, 0))
    k.eyes(0.32, -0.8, 1.2)
    k.cheeks(0.55, -0.72, 0.96)
    k.ball("Nose", (0, -0.94, 1.05), 0.07, "pink", (1.2, 0.7, 0.8))
    k.smile((0, -0.93, 0.93), 0.07)
    k.pair(k.ball, "Arm", 0, (0.72, -0.5, 0.82), 0.2, "fog", (0.8, 0.9, 1.1))
    k.pair(k.ball, "Foot", 0, (0.4, -0.32, 0.12), 0.24, "cloud", (0.95, 1.5, 0.55))
    k.ball("Tail", (0, 0.92, 0.6), 0.25, "white")
