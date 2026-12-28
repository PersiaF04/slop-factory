# Noodle Eel (Common, Spaghetti Reef): one long spaghetti noodle coiled like a spring, with a happy eel face on top.
import math


def build(k):
    pts = [(0, -0.05, 1.72), (0, 0.1, 1.5), (0.1, 0.25, 1.32)]
    n = 30
    for i in range(1, n + 1):
        t = i / n
        a = math.radians(90 + t * 760)
        r = 0.42 + t * 0.32
        pts.append((math.cos(a) * r, math.sin(a) * r, 1.25 - t * 1.17))
    k.tube("Noodle", pts, 0.3, "pasta")
    k.ball("Head", (0, -0.12, 1.9), 0.48, "pasta", (1.1, 1.0, 0.92))
    k.ball("Snout", (0, -0.48, 1.8), 0.28, "pasta", (1.3, 0.8, 0.75))
    k.eyes(0.24, -0.5, 2.0, r=0.16)
    k.cheeks(0.4, -0.55, 1.78, 0.07)
    k.smile((0, -0.71, 1.76), 0.07)
    # a dollop of tomato sauce and a basil leaf on its head
    k.ball("Sauce", (0, -0.1, 2.27), 0.26, "tomato", (1.2, 1.15, 0.5), sub=3)
    for j, (x, y) in enumerate(((0.28, -0.2), (-0.22, -0.32), (-0.3, 0.05))):
        k.ball(f"SauceDrip{j}", (x, y, 2.17), 0.07, "tomato", (1, 1, 1.6), sub=2)
    k.ball("Basil", (0.1, -0.05, 2.43), 0.22, "leaf", (0.45, 1.0, 0.18), rot=(0, 0, 30), sub=3)
