# Saturn Skate Ray (Legendary, Saturn's Ring Road): a chubby manta ray surfing a glowing planet
# ring, wide wings swept up, its own little ring orbiting and a star-tipped tail streaming behind.
import math
from mathutils import Euler, Vector


def build(k):
    def lit(o, colour, emit=2.5):
        o.data.materials[0] = k.mat(colour, emit=emit)
        return o

    lit(k.ring("Board", (0, 0.1, 0.3), 1.15, 0.12, "gold", scale=(1, 1.15, 1)), "gold", 0.6)
    lit(k.ring("BoardGlow", (0, 0.1, 0.3), 0.92, 0.06, "neon", scale=(1, 1.15, 1)), "neon")
    k.ball("Body", (0, 0.05, 1.08), 0.78, "sky", (1.2, 1.05, 0.82))
    k.ball("Belly", (0, -0.42, 0.95), 0.6, "cloud", (1.15, 0.5, 0.75))
    for s in (1, -1):
        k.ball(f"Wing{s}", (1.05 * s, 0.25, 1.35), 0.8, "sky", (1.25, 0.6, 0.2), rot=(0, -22 * s, 25 * s))
        k.ball(f"WingTip{s}", (1.85 * s, 0.6, 1.72), 0.15, "skydeep", (1.4, 0.6, 0.4), rot=(0, -22 * s, 25 * s), sub=3)
        k.ball(f"WingSpot{s}", (1.05 * s, 0.15, 1.53), 0.2, "skylight", (1.2, 0.6, 0.3), rot=(0, -22 * s, 25 * s), sub=3)
        k.ball(f"Lobe{s}", (0.62 * s, -0.66, 0.92), 0.13, "skydeep", (0.8, 1.6, 0.9), rot=(-20, 0, -15 * s), sub=3)
    k.ball("Back", (0, 0.3, 1.45), 0.55, "skydeep", (1.1, 1.0, 0.5))
    k.eyes(0.32, -0.74, 1.24, r=0.19)
    k.cheeks(0.58, -0.66, 1.0, 0.1)
    k.smile((0, -0.8, 1.0), 0.09)
    k.pair(k.ball, "Fin", 0, (0.38, -0.05, 0.42), 0.22, "skydeep", (1.0, 1.4, 0.5))
    k.tube("Tail", [(0, 0.7, 1.1), (0, 1.35, 1.25), (0, 1.75, 1.75), (0, 1.8, 2.25)], 0.11, "skydeep")
    lit(k.ball("TailStar", (0, 1.8, 2.3), 0.16, "sun", (1, 0.6, 1), sub=3), "sun", 2.0)
    tilt = Euler((math.radians(16), 0, math.radians(8)))
    lit(k.ring("Orbit", (0, 0.1, 1.15), 1.45, 0.04, "cosmic", rot=(16, 0, 8), scale=(1, 0.75, 1)), "cosmic")
    for i, a in enumerate((20, 140, 260)):
        p = Vector((math.cos(math.radians(a)) * 1.45, math.sin(math.radians(a)) * 1.09, 0))
        p.rotate(tilt)
        lit(k.ball(f"Moonlet{i}", p + Vector((0, 0.1, 1.15)), 0.09, "starlight", sub=3), "starlight", 2.0)
