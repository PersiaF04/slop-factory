# Pebble Puffin (Common, Windy Cliffs): a puffin as smooth and round as a beach pebble, with a
# big striped beak and a little cairn of pebbles on its head.
import math

HEIGHT = 2.7


def build(k):
    k.ball("Body", (0, 0, 1.2), 1.0, "slate", (1.0, 0.9, 1.15))
    k.ball("Mask", (0, -0.45, 1.45), 0.7, "cloud", (1.0, 0.7, 0.85))
    k.ball("Belly", (0, -0.4, 0.8), 0.72, "cloud", (1.0, 0.7, 1.0))
    k.eyes(0.32, -0.85, 1.62, r=0.19)
    k.cheeks(0.5, -0.76, 1.32, colour="coral")
    # A tall, narrow puffin beak tipped slightly down: a sun band and an orange bill.
    k.cyl("BeakBand", (0, -0.92, 1.3), 0.33, 0.08, "sun", rot=(95, 0, 0), scale=(0.62, 1.37, 1))
    k.cone("Beak", (0, -1.07, 1.29), 0.3, 0.02, 0.3, "orange", rot=(95, 0, 0), scale=(0.6, 1.35, 1))
    for i, (z, r) in enumerate(((2.36, 0.2), (2.58, 0.15), (2.75, 0.1))):  # a little cairn of pebbles
        k.ball(f"Cairn{i}", (0.03 * (i % 2), 0.05, z), r, "stone" if i % 2 else "fog", (1.25, 1.1, 0.75))
    for s, side in ((1, "R"), (-1, "L")):
        k.ball(f"Wing{side}", (0.93 * s, 0.1, 1.15), 0.4, "slate", (0.35, 0.8, 1.2), rot=(0, 18 * s, 0))
        k.ball(f"Foot{side}", (0.36 * s, -0.32, 0.1), 0.24, "orange", (1.0, 1.4, 0.45))
    # Pebble speckles on the back and crown.
    for i, (x, z, r) in enumerate([(0.3, 1.75, 0.16), (-0.35, 1.35, 0.13), (0.2, 0.95, 0.11), (-0.1, 2.0, 0.09)]):
        y = 0.9 * math.sqrt(1 - x * x - ((z - 1.2) / 1.15) ** 2)
        k.ball(f"Speck{i}", (x, y - 0.02, z), r, "stone", (1.0, 0.35, 0.8), sub=3)
