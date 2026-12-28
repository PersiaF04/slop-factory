# Static Ferret (Rare, Storm Peak): an arched violet ferret whose tail has frizzed into a crackling static puff.
import math
from mathutils import Vector


def spike(k, name, a, b, r, colour):
    a, b = Vector(a), Vector(b)
    rot = [math.degrees(x) for x in (b - a).to_track_quat("Z", "Y").to_euler()]
    k.cone(name, (a + b) / 2, r, 0.0, (b - a).length, colour, rot=rot, verts=8)
    k.ball(name + "Spark", b, r * 0.6, "sun", sub=2)


def build(k):
    # a long body, arched in the ferret "happy hop"
    k.ball("Body", (0, 0.1, 0.85), 0.6, "violet", (0.85, 1.5, 0.82), rot=(-8, 0, 0))
    k.ball("Neck", (0, -0.55, 1.2), 0.4, "violet", (0.95, 1.0, 1.15))
    k.ball("Bib", (0, -0.8, 1.05), 0.28, "cream", (1.0, 0.55, 1.1), sub=3)
    k.ball("Head", (0, -0.62, 1.68), 0.5, "violet", (1.15, 1.0, 0.95))
    k.ball("Face", (0, -0.92, 1.6), 0.38, "cream", (1.35, 0.6, 0.85))
    for s in (1, -1):
        k.ball(f"Patch{s}", (0.25 * s, -0.98, 1.72), 0.2, "night", (1.1, 0.5, 1.2), rot=(0, -25 * s, 0), sub=3)
    k.eyes(0.25, -1.06, 1.74, r=0.15)
    k.ball("Nose", (0, -1.12, 1.56), 0.075, "berry", (1.3, 1, 0.9), sub=3)
    k.cheeks(0.42, -1.0, 1.5, 0.08)
    k.smile((0, -1.13, 1.46), 0.06)
    k.pair(k.ball, "Ear", 0, (0.46, -0.5, 1.98), 0.14, "violet", (1, 0.55, 1), sub=3)
    k.pair(k.ball, "EarIn", 0, (0.46, -0.56, 1.98), 0.085, "lilac", (1, 0.4, 1), sub=3)
    for i, (x, tilt) in enumerate([(0, 0), (0.18, 30), (-0.18, -30)]):
        t = math.radians(tilt)
        spike(k, f"Frizz{i}", (x, -0.6, 2.05), (x + math.sin(t) * 0.35, -0.6, 2.05 + math.cos(t) * 0.35), 0.1, "lilac")
    for y, n in ((-0.5, "F"), (0.6, "B")):
        k.pair(k.ball, f"Leg{n}", 0, (0.32, y, 0.32), 0.18, "violet", (0.9, 0.9, 1.5), sub=3)
        k.pair(k.ball, f"Paw{n}", 0, (0.32, y - 0.05, 0.1), 0.17, "night", (1, 1.3, 0.65), sub=3)
    # the static tail: a frizzed puff, every hair standing out with a spark on its tip
    k.tube("TailBase", [(0, 0.95, 0.85), (0, 1.25, 1.05), (0, 1.3, 1.3)], 0.2, "violet", taper=False)
    c = Vector((0, 1.3, 1.62))
    for i, (x, y, z, r) in enumerate([(0, 0, 0, 0.42), (0.28, 0, 0.15, 0.28), (-0.28, 0, 0.15, 0.28),
                                      (0, 0.1, 0.35, 0.28), (0.22, 0.15, -0.2, 0.26), (-0.22, 0.15, -0.2, 0.26)]):
        k.ball(f"Puff{i}", c + Vector((x, y, z)), r, "lilac" if i % 2 else "violet", sub=3)
    n = 12
    for i in range(n):
        a = i / n * math.pi * 2
        d = Vector((math.cos(a), 0.25 * math.sin(a * 2), math.sin(a) * 0.9 + 0.15)).normalized()
        spike(k, f"Hair{i}", c + d * 0.3, c + d * 0.8, 0.09, "lilac" if i % 2 else "violet")
