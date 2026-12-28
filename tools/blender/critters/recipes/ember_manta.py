# Meatball Manta (Legendary, Spaghetti Reef): a meatball manta on tomato-sauce wings, a basil crest, a spaghetti tail and a parmesan halo.
import math


def build(k):
    k.ball("Meatball", (0, 0, 1.45), 0.68, "meatball")
    for i in range(16):
        a, b = i * 2.399, (i * 0.618) % 1 * 1.6 - 0.8
        d = (math.cos(a) * math.sqrt(1 - b * b), math.sin(a) * math.sqrt(1 - b * b), b)
        if d[1] < -0.55 and abs(d[0]) < 0.6:
            continue
        k.ball(f"Bump{i}", (d[0] * 0.66, d[1] * 0.66, 1.45 + d[2] * 0.66), 0.1, "crust" if i % 2 else "cocoa", sub=2)
    k.ball("SauceCap", (0, 0, 1.92), 0.45, "tomato", (1.1, 1.1, 0.42))
    for j in range(6):
        a = math.radians(j * 60 + 30)
        k.ball(f"CapDrip{j}", (math.cos(a) * 0.42, math.sin(a) * 0.42, 1.78), 0.1, "tomato", (1, 1, 1.6), sub=2)
    k.eyes(0.24, -0.68, 1.52, r=0.16)
    k.cheeks(0.42, -0.62, 1.3, 0.08)
    k.smile((0, -0.72, 1.3), 0.07)
    # sauce wings swept up in a V
    for s, side in ((1, "R"), (-1, "L")):
        k.ball(f"Wing{side}", (1.05 * s, 0.1, 1.65), 0.75, "tomato", (1.35, 0.85, 0.16), rot=(0, -28 * s, 0))
        k.ball(f"WingTip{side}", (1.85 * s, 0.2, 2.1), 0.3, "tomato", (1.2, 0.7, 0.2), rot=(0, -45 * s, 0), sub=3)
        k.ball(f"WingSpot{side}", (1.0 * s, -0.02, 1.68), 0.3, "rust", (1.3, 0.8, 0.18), rot=(0, -28 * s, 0), sub=3)
    # basil-leaf crest
    for j, (x, rz, ry) in enumerate(((0, 0, 0), (0.22, 0, 35), (-0.22, 0, -35))):
        k.ball(f"Basil{j}", (x, 0.0, 2.28), 0.24, "leaf" if j else "fern", (0.45, 0.18, 1.0), rot=(0, ry, rz), sub=3)
    # a spaghetti tail that coils on the ground, holding the manta up
    pts = [(0, 0.55, 1.2), (0, 0.9, 0.8), (0, 0.95, 0.4)]
    for i in range(1, 13):
        a = math.radians(90 + i * 52)
        r = 0.55 - i * 0.03
        pts.append((math.cos(a) * r, 0.4 + math.sin(a) * r, 0.12))
    k.tube("Tail", pts, 0.13, "pasta")
    # parmesan halo behind the meatball
    k.ring("Halo", (0, 0.55, 1.5), 0.95, 0.05, "cheese", rot=(90, 0, 0))
    for j in range(10):
        a = math.radians(j * 36)
        k.ball(f"Flake{j}", (math.cos(a) * 0.95, 0.55, 1.5 + math.sin(a) * 0.95), 0.09, "starlight", (1, 0.5, 1), sub=2)
