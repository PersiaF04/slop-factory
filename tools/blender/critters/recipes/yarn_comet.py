# Yarn Comet (Common, Planet Grandma): a ball of yarn with a face, streaking along on its own
# unravelling strand like a comet's tail.
import math
from mathutils import Matrix, Vector

C = Vector((0, 0, 1.0))


def face(p):  # leave a clear window for the face
    return p.y < -0.45 and abs(p.x) < 0.62 and 0.62 < p.z < 1.45


def build(k):
    k.ball("Body", C, 0.95, "yarn")
    n = 0
    for i, (ax, ay) in enumerate([(0, 0), (35, 20), (-35, -20), (70, 45), (-70, -45), (100, 0), (20, 90), (-20, 120), (55, 150), (-55, 60)]):
        rot = Matrix.Rotation(math.radians(ax), 3, "X") @ Matrix.Rotation(math.radians(ay), 3, "Y")
        run = []
        for s in range(37):
            t = 2 * math.pi * s / 36
            p = C + rot @ Vector((0.965 * math.cos(t), 0.965 * math.sin(t), 0))
            if not face(p):
                run.append(tuple(p))
            if (face(p) or s == 36) and len(run) > 2:
                k.tube(f"Strand{n}", run, 0.035, "rose", taper=False)
                n, run = n + 1, []
            elif face(p):
                run = []
    k.tube("Tail", [(0.0, 0.85, 1.2), (0.15, 1.45, 1.25), (0.35, 1.9, 1.6), (0.1, 2.15, 2.15), (-0.3, 1.95, 2.4)], 0.18, "yarn")
    k.ball("TailStar", (-0.3, 1.95, 2.4), 0.13, "starlight", sub=3, emit=1.5)
    k.eyes(0.32, -0.83, 1.12, r=0.19)
    k.cheeks(0.55, -0.73, 0.88)
    k.smile((0, -0.92, 0.88))
    k.pair(k.ball, "Foot", 0, (0.36, -0.3, 0.1), 0.2, "berry", (1.0, 1.25, 0.6))
    k.pair(k.ball, "Hand", 0, (0.93, -0.25, 0.8), 0.17, "berry", (0.8, 0.8, 1.1))
