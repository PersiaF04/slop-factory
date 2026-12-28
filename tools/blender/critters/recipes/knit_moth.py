# Knit Moon Moth (Legendary, Planet Grandma): a fluffy moth in a striped knit jumper, with big
# crescent-moon wings that sweep down into long trailing tails.
import math


def build(k):
    k.ball("Body", (0, 0, 1.05), 0.7, "cream", (0.95, 0.9, 1.15))
    for i, z in enumerate((0.55, 0.78)):
        rx = 0.665 * math.sqrt(1 - ((z - 1.05) / 0.805) ** 2)
        k.ring(f"Stripe{i}", (0, 0, z), rx, 0.05, "violet", scale=(1, 0.95, 1))
    for i in range(9):
        a = math.radians(200 + i * 17.5)
        k.ball(f"Ruff{i}", (math.cos(a) * 0.64, math.sin(a) * 0.62, 1.12), 0.2, "cloud", sub=3)
    for s, side in ((1, "R"), (-1, "L")):
        k.ball(f"WingRim{side}", (1.05 * s, 0.32, 1.58), 0.85, "grape", (1.0, 0.1, 0.78), rot=(0, -22 * s, 0))
        k.ball(f"Wing{side}", (1.03 * s, 0.27, 1.58), 0.78, "lilac", (1.0, 0.1, 0.78), rot=(0, -22 * s, 0))
        k.ball(f"Moon{side}", (1.15 * s, 0.2, 1.7), 0.26, "starlight", (1, 0.15, 1), emit=1)
        k.ball(f"MoonBite{side}", (1.25 * s, 0.17, 1.8), 0.22, "lilac", (1, 0.15, 1))
        k.ball(f"HindWing{side}", (0.8 * s, 0.35, 0.72), 0.5, "butter", (0.9, 0.12, 1.0), rot=(0, 25 * s, 0))
        k.ball(f"HindDot{side}", (0.85 * s, 0.27, 0.72), 0.13, "gold", (1, 0.2, 1))
        k.tube(f"Tail{side}", [(1.0 * s, 0.36, 0.5), (1.3 * s, 0.4, 0.3), (1.38 * s, 0.38, 0.12)], 0.13, "butter")
        k.ball(f"TailTip{side}", (1.38 * s, 0.38, 0.1), 0.08, "gold", sub=3)
        stem = [(0.18 * s, -0.12, 1.8), (0.4 * s, -0.25, 2.2), (0.58 * s, -0.3, 2.45)]
        k.tube(f"Antenna{side}", stem, 0.04, "cocoa", taper=False)
        for j in range(4):
            t = 0.25 + j * 0.2
            x, z = 0.18 + 0.4 * t, 1.8 + 0.65 * t
            k.pair(k.ball, f"Plume{side}{j}", 0, (s * x + 0.08 * s, -0.24, z - 0.04), 0.08 - 0.01 * j, "butter", (1.6, 0.4, 0.5), rot=(0, 40 * s, 0), sub=2)
    k.eyes(0.25, -0.47, 1.5, r=0.17)
    k.cheeks(0.42, -0.42, 1.33, r=0.08)
    k.smile((0, -0.55, 1.35), 0.065)
    k.pair(k.ball, "Foot", 0, (0.28, -0.2, 0.12), 0.18, "cream", (1.0, 1.25, 0.6))
