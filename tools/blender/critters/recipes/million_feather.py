# The Millionth Feather (Impossible, The Final Kite): the one-in-a-million hatch. A pearly
# feather spirit whose body is the vane, fanned in a full rainbow of barbs, with spread
# wing-feathers, a jewelled eye-spot crown, a curling golden quill plume, a halo and a
# cloud to stand on: the loudest silhouette in the game.
import math

HEIGHT = 3.0
RAINBOW = ["cherry", "orange", "sun", "lime", "teal", "sky", "violet", "magenta"]


def feather(k, name, base, angle, length, colours, width=0.34):
    """One feather in the XZ plane: a quill from `base` at `angle` degrees off +Z (positive
    leans to +X), barbs pairing up along it, coloured from `colours` root to tip."""
    a = math.radians(angle)
    ux, uz = math.sin(a), math.cos(a)
    bx, by, bz = base
    tip = (bx + ux * length, by, bz + uz * length)
    k.tube(f"{name}Quill", [base, (bx + ux * length * 0.5, by - 0.02, bz + uz * length * 0.5), tip],
           0.04, "gold")
    n = len(colours)
    for i, c in enumerate(colours):
        t = 0.2 + 0.75 * i / max(1, n - 1)
        cx, cz = bx + ux * length * t, bz + uz * length * t
        w = width * math.sin(math.pi * (0.25 + 0.6 * t))
        for s in (1, -1):
            spread = angle + s * 38
            k.ball(f"{name}Barb{i}{'R' if s > 0 else 'L'}", (cx + s * uz * w * 0.55, by + 0.01 * i,
                   cz - s * ux * w * 0.55), w, c, (0.55, 0.14, 1.0), rot=(0, spread, 0), sub=3)
    return tip


def build(k):
    # Cloud to stand on, then the pearly vane body.
    for i in range(7):
        t = math.radians(i * 360 / 7 + 10)
        k.ball(f"Cloud{i}", (0.5 * math.cos(t), 0.42 * math.sin(t) + 0.05, 0.16), 0.26, "white",
               (1.1, 1.0, 0.7), sub=3)
    k.ball("CloudCore", (0, 0.05, 0.2), 0.42, "cloud", (1.2, 1.1, 0.55), sub=3)
    k.ball("Body", (0, 0, 1.25), 0.62, "cloud", (0.95, 0.62, 1.45))
    k.ball("Belly", (0, -0.24, 1.0), 0.42, "white", (0.95, 0.5, 1.05))

    # The vane's rainbow fan behind the body: barbs rising root to tip.
    for i, c in enumerate(RAINBOW):
        t = i / (len(RAINBOW) - 1)
        z = 0.75 + t * 1.55
        reach = 0.95 + 0.55 * math.sin(math.pi * (0.1 + 0.7 * t))
        for s, side in ((1, "R"), (-1, "L")):
            ang = s * (70 - 40 * t)
            k.ball(f"Fan{side}{i}", (s * reach * 0.7, 0.26, z), 0.44 + 0.08 * math.sin(math.pi * t), c,
                   (0.42, 0.16, 1.0), rot=(0, ang, 0), sub=3)

    # Spread wing-feathers either side.
    for s, side in ((1, "R"), (-1, "L")):
        feather(k, f"Wing{side}", (s * 0.5, 0.1, 1.05), s * 78, 1.0, ["magenta", "orchid", "violet", "sky"])

    # Curling golden quill plume and its neon tip.
    k.tube("Plume", [(0, 0.1, 2.0), (0, 0.12, 2.45), (0.12, 0.1, 2.8), (0.32, 0.08, 2.92), (0.42, 0.06, 2.78)],
           0.07, "gold")
    k.ball("PlumeTip", (0.43, 0.06, 2.76), 0.1, "neon", sub=3)

    # Jewelled eye-spot crown: gold, neon, grape.
    for r, c, y in ((0.2, "gold", -0.28), (0.13, "neon", -0.33), (0.07, "grape", -0.37)):
        k.ball(f"Crown{c}", (0, y, 2.02), r, c, (1, 0.35, 1.15), sub=3)
    k.ball("CrownGlint", (0.04, -0.42, 2.06), 0.03, "white", sub=2)

    # Halo above the head.
    k.ring("Halo", (0, 0.05, 2.62), 0.34, 0.05, "gold", rot=(12, 0, 0))

    # Face.
    k.eyes(0.24, -0.5, 1.48, r=0.17)
    k.cheeks(0.42, -0.42, 1.24, r=0.08, colour="pink")
    k.smile((0, -0.56, 1.26), 0.065)
    k.pair(k.ball, "Foot", 0.22, (0.22, -0.14, 0.42), 0.15, "starlight", (1.0, 1.35, 0.6))

    # One orbit of starlight sparkles.
    k.ring("Orbit", (0, 0, 1.35), 1.2, 0.025, "starlight", rot=(72, 0, 18))
    from mathutils import Euler, Vector
    rot = Euler([math.radians(v) for v in (72, 0, 18)]).to_matrix()
    for j in range(4):
        t = math.radians(j * 90 + 20)
        p = rot @ Vector((1.2 * math.cos(t), 1.2 * math.sin(t), 0))
        k.ball(f"Sparkle{j}", (p.x, p.y, 1.35 + p.z), 0.08, "starlight", sub=2)
