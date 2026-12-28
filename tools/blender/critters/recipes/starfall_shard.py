# Starfall Catch's shard (#1807): the one to dodge. A dark crystal burst of faceted spikes round
# a hot red core, with an angry face: reads "avoid" at a glance, still in the paper world.
import math

HEIGHT = 2.8
BUDGET = 1800


def build(k):
    k.ball("Core", (0, 0, 1.3), 0.55, "cherry", sub=1)
    # spikes on a Fibonacci sphere, skipping the face's patch, so the burst is even all round
    n, golden = 14, math.pi * (3 - math.sqrt(5))
    for i in range(n):
        y = 1 - (i + 0.5) / n * 2
        r = math.sqrt(1 - y * y)
        th = golden * i
        d = (math.cos(th) * r, math.sin(th) * r, y)  # x, y(front/back), z
        if d[1] < -0.55 and abs(d[2]) < 0.6:
            continue  # leave the face clear
        length = 0.9 + 0.35 * ((i * 7) % 3) / 2
        mid = (d[0] * (0.5 + length / 2), d[1] * (0.5 + length / 2), 1.3 + d[2] * (0.5 + length / 2))
        pitch = math.degrees(math.acos(max(-1, min(1, d[2]))))
        yaw = math.degrees(math.atan2(d[1], d[0])) + 90
        k.cone(f"Spike{i}", mid, 0.24, 0.0, length, ("night", "plum", "grape")[i % 3], rot=(pitch, 0, yaw), verts=5)
    for s, side in ((1, "R"), (-1, "L")):
        k.ball(f"Eye{side}", (0.19 * s, -0.5, 1.36), 0.1, "white", (1, 0.5, 0.8))
        k.ball(f"Pupil{side}", (0.16 * s, -0.55, 1.34), 0.05, "ink")
        k.cyl(f"Brow{side}", (0.2 * s, -0.53, 1.5), 0.035, 0.26, "ink", rot=(0, 90 - 28 * s, 0), verts=6)
    o = k.smile((0, -0.53, 1.14), 0.09)
    o.rotation_euler[1] = 3.14159
