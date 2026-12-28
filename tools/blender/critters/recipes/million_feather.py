# The Millionth Feather (Impossible, The Final Kite): the one-in-a-million hatch, a living
# feather with iridescent barbs, a glowing eye-spot jewel and twin starlight orbits.
import math

HEIGHT = 2.7
TIERS = ["neon", "teal", "sky", "dusk", "cosmic", "orchid", "pink", "butter", "starlight"]


def build(k):
    k.ball("Body", (0, 0, 1.2), 0.64, "cloud", (0.92, 0.45, 1.4))
    k.tube("Quill", [(0, 0.06, 0.03), (0, 0.08, 0.6), (0, 0.15, 1.5), (0, 0.14, 2.62)], 0.11, "starlight")
    for i, c in enumerate(TIERS):
        z = 0.45 + i * 0.26
        w = 0.92 * math.sin(math.pi * (0.2 + 0.8 * i / 8)) + 0.15
        a = 32 + i * 4
        for s, side in ((1, "R"), (-1, "L")):
            x, zz = w / 2 * math.cos(math.radians(a)), z + w / 2 * math.sin(math.radians(a))
            k.ball(f"Barb{side}{i}", (s * x, 0.06, zz), w / 2 + 0.12, c, (1, 0.12, 0.42), rot=(0, -a * s, 0),
                   sub=3, emit=0.5 if i > 5 else 0.0)
    k.ball("Tip", (0, 0.08, 2.72), 0.13, "starlight", (0.8, 0.5, 1.4), sub=3, emit=1.0)
    for r, c, y in ((0.27, "gold", -0.05), (0.18, "neon", -0.1), (0.1, "grape", -0.14)):
        k.ball(f"Ocellus{c}", (0, y, 2.05), r, c, (1, 0.25, 1.15), sub=3, emit=0.0 if c == "grape" else 0.8)
    k.tube("Rachis", [(0, -0.02, 2.3), (0, -0.02, 2.5), (0, 0.0, 2.72)], 0.05, "starlight")
    k.cone("Calamus", (0, -0.05, 0.25), 0.02, 0.1, 0.45, "starlight", verts=16)
    k.ball("Glint", (0.04, -0.17, 2.09), 0.035, "white", sub=2)
    k.eyes(0.25, -0.24, 1.4, r=0.18)
    k.cheeks(0.42, -0.2, 1.15, r=0.08, colour="orchid")
    k.smile((0, -0.29, 1.15), 0.065)
    k.pair(k.ball, "Foot", 0, (0.22, -0.12, 0.1), 0.17, "starlight", (1.0, 1.3, 0.6))
    for i, (r, rot, c) in enumerate([(1.05, (70, 0, 25), "starlight"), (1.15, (110, 0, -30), "neon")]):
        k.ring(f"Orbit{i}", (0, 0, 1.35), r, 0.03, c, rot=rot).data.materials[0] = k.mat(c, emit=1.5)
        for j in range(3):
            t = math.radians(j * 120 + 40 * i)
            from mathutils import Euler, Vector
            p = Euler([math.radians(v) for v in rot]).to_matrix() @ Vector((r * math.cos(t), r * math.sin(t), 0))
            k.ball(f"Sparkle{i}{j}", (p.x, p.y, 1.35 + p.z), 0.07, "starlight", sub=2, emit=2.0)
