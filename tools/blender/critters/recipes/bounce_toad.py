# Bounce Rock Toad (Legendary, Moon Bounce House): a lilac moon-rock toad perched on a gold
# pogo spring, a glowing bounce ring around its middle.
import math
from mathutils import Vector


def crater(k, name, c, r, d, size, scale=(1, 1, 1)):
    d = Vector(d).normalized()
    p = Vector(c) + Vector([d[i] * r * scale[i] for i in range(3)])
    k.ball(name, p, size, "violet", (1, 1, 0.25), sub=3).rotation_euler = d.to_track_quat("Z", "Y").to_euler()


def build(k):
    k.cyl("Pad", (0, 0, 0.06), 0.55, 0.12, "slate")
    pts = [(math.cos(t * 0.35) * 0.42, math.sin(t * 0.35) * 0.42, 0.12 + t * 0.016) for t in range(0, 37, 2)]
    k.tube("Spring", pts, 0.06, "gold", taper=False)
    k.cyl("Seat", (0, 0, 0.72), 0.5, 0.12, "gold")
    S = (1.2, 1.0, 0.78)
    k.ball("Body", (0, 0, 1.45), 0.95, "lilac", S)
    k.ball("Belly", (0, -0.45, 1.3), 0.7, "cream", (1.15, 0.6, 0.7))
    for i, d in enumerate([(0.7, 0.4, 0.6), (-0.6, 0.55, 0.55), (0.1, 0.9, 0.4), (0.85, 0.1, -0.1), (-0.85, 0.2, 0.05),
                           (0.35, 0.6, 0.9), (-0.25, 0.75, -0.2)]):
        crater(k, f"Crater{i}", (0, 0, 1.45), 0.97, d, (0.16, 0.12, 0.2, 0.13, 0.11, 0.1, 0.14)[i], S)
    k.pair(k.ball, "EyeDome", 0, (0.42, -0.35, 2.05), 0.36, "lilac")
    k.eyes(0.42, -0.66, 2.08, r=0.21)
    k.pair(k.ball, "Lid", 0, (0.42, -0.4, 2.3), 0.22, "violet", (1.1, 1.0, 0.45))
    k.cheeks(0.78, -0.72, 1.6, 0.11)
    k.smile((0, -0.97, 1.57), 0.14)
    k.pair(k.ball, "Hand", 0, (0.62, -0.62, 0.86), 0.2, "lilac", (1.2, 1.3, 0.6))
    k.pair(k.ball, "Foot", 0, (0.95, -0.1, 0.82), 0.3, "lilac", (0.9, 1.4, 0.55))
    k.ring("BounceRing", (0, 0, 1.4), 1.42, 0.05, "sun", rot=(12, -8, 0)).data.materials[0] = k.mat("sun", emit=1.2)
    for i in range(3):
        a = math.radians((90, 200, 340)[i])
        k.ball(f"Pebble{i}", (math.cos(a) * 1.42, math.sin(a) * 1.42 * 0.98, 1.4 - math.sin(a) * 0.2 + math.cos(a) * 0.2),
               0.13, "starlight", sub=3, emit=1.5)
