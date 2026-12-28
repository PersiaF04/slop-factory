# Sky Face (Legendary, The Brainrot Core): a whole blue sky with a face, cloud hair and a cloud
# beard, on tiny legs, with a blazing sun crown behind it.
import math


def build(k):
    k.ball("Face", (0, 0, 1.3), 1.0, "sky", (1.0, 0.85, 1.0))
    k.ball("Glow", (0, -0.25, 1.65), 0.55, "skylight", (1.2, 0.7, 0.6))
    for i, (x, y, z, r) in enumerate([
        (0.0, 0.1, 2.25, 0.42), (0.5, 0.1, 2.12, 0.38), (-0.5, 0.1, 2.12, 0.38), (0.85, 0.1, 1.8, 0.32), (-0.85, 0.1, 1.8, 0.32),
        (0.0, -0.5, 0.42, 0.42), (0.5, -0.4, 0.52, 0.38), (-0.5, -0.4, 0.52, 0.38), (0.85, -0.15, 0.75, 0.32), (-0.85, -0.15, 0.75, 0.32),
    ]):
        k.ball(f"Cloud{i}", (x, y, z), r, "cloud")
    k.eyes(0.34, -0.8, 1.52, r=0.22)
    k.cheeks(0.6, -0.7, 1.2, colour="coral")
    k.ball("Mouth", (0, -0.83, 1.05), 0.2, "night", (1.4, 0.4, 0.75))
    k.ball("Tongue", (0, -0.87, 0.98), 0.1, "pink", (1.3, 0.4, 0.6))
    k.ball("Sun", (0.55, -0.62, 1.92), 0.1, "sun", emit=1.5)  # a tiny sun crossing the sky
    for s, side in ((1, "R"), (-1, "L")):
        k.cyl(f"Leg{side}", (0.3 * s, -0.25, 0.2), 0.08, 0.4, "cloudshade")
        k.ball(f"Shoe{side}", (0.3 * s, -0.33, 0.07), 0.15, "skydeep", (1, 1.4, 0.6))
        k.tube(f"Bird{side}", [(0.25 * s, -0.81, 1.78), (0.35 * s, -0.83, 1.84), (0.45 * s, -0.81, 1.79)], 0.025, "navy", taper=False)
    # sun crown: a golden ring with rays, standing behind the face
    k.ring("Crown", (0, 0.55, 1.35), 1.18, 0.09, "gold", rot=(90, 0, 0))
    for i in range(14):
        a = i / 14 * math.tau
        p = (math.cos(a) * 1.42, 0.55, 1.35 + math.sin(a) * 1.42)
        if p[2] > 0.5:
            k.cone(f"Ray{i}", p, 0.13, 0.0, 0.48, "sun" if i % 2 else "amber", rot=(0, 90 - math.degrees(a), 0))
