# Singularity Snail (Legendary, Black Hole Bouncy Castle): a snail carrying a black hole for a
# shell, with a glowing spiral and a blazing accretion ring around it.
import math

S, R = (0, 0.45, 1.35), 0.9  # shell centre and radius


def build(k):
    k.ball("Foot", (0, -0.2, 0.33), 0.6, "lilac", (0.95, 2.0, 0.6))
    k.ball("Neck", (0, -0.8, 0.62), 0.5, "lilac")
    k.ball("Head", (0, -1.0, 0.95), 0.62, "lilac")
    k.ball("Shell", S, R, "void")
    k.mats[("void", 0.0)].node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.2
    glow = k.mat("cosmic", emit=0.8)
    for s in (1, -1):
        pts = []
        for i in range(24):
            t = i / 23
            a = t * math.pi * 4.4
            r = 0.78 * (1 - t) + 0.04
            u, v = math.cos(a) * r, math.sin(a) * r
            pts.append((s * (math.sqrt(max(R * R - u * u - v * v, 0)) + 0.01), S[1] + u, S[2] + v))
        k.tube(f"Spiral{'RL'[s < 0]}", pts, 0.07, "cosmic", taper=False).data.materials[0] = glow
    k.ring("Accretion", S, 1.18, 0.07, "gold", rot=(90, 18, 0)).data.materials[0] = k.mat("gold", emit=1.2)
    k.ring("Accretion2", S, 1.36, 0.035, "amber", rot=(90, 18, 0)).data.materials[0] = k.mat("amber", emit=1.2)
    for i, (y, z) in enumerate([(0.0, 2.1), (0.6, 2.18), (0.95, 1.9), (0.3, 0.75), (1.1, 1.2)]):
        k.ball(f"Speck{i}", (0.35 * (-1) ** i, y, z), 0.05, "starlight", sub=2, emit=4)
    k.eyes(0.24, -1.53, 1.05, r=0.17)
    k.cheeks(0.4, -1.46, 0.82, r=0.09)
    k.smile((0, -1.6, 0.85), 0.07)
    for s in (1, -1):
        pts = [(0.18 * s, -1.0, 1.45), (0.3 * s, -1.08, 1.8), (0.4 * s, -1.2, 2.02)]
        k.tube(f"Antenna{'RL'[s < 0]}", pts, 0.05, "lilac", taper=False)
        k.ball(f"AntennaTip{'RL'[s < 0]}", (0.4 * s, -1.2, 2.04), 0.1, "neon", sub=3, emit=2.5)
