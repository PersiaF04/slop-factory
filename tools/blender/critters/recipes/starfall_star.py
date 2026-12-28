# Starfall Catch's star (#1807): a puffy paper star sprite with a happy face on both sides,
# so it reads mid-spin. Caught for points; warm and friendly against the sky.
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from _pillow import pillow_star

HEIGHT = 2.6
BUDGET = 1800


def face(k, y, s, tag):
    flip = 1 if y < 0 else -1
    k.ball(f"EyeR{tag}", (0.2, y, 1.42), 0.11, "ink", (0.9, 0.55, 1.2))
    k.ball(f"EyeL{tag}", (-0.2, y, 1.42), 0.11, "ink", (0.9, 0.55, 1.2))
    k.ball(f"ShineR{tag}", (0.17, y - 0.05 * flip, 1.47), 0.035, "white")
    k.ball(f"ShineL{tag}", (-0.23, y - 0.05 * flip, 1.47), 0.035, "white")
    k.ball(f"CheekR{tag}", (0.38, y + 0.02 * flip, 1.27), 0.08, "blush", (1.2, 0.4, 0.8))
    k.ball(f"CheekL{tag}", (-0.38, y + 0.02 * flip, 1.27), 0.08, "blush", (1.2, 0.4, 0.8))
    o = k.smile((0, y, 1.27), 0.09)
    o.name = f"Smile{tag}"
    if flip < 0:
        o.rotation_euler[2] = 3.14159


def build(k):
    pillow_star(k, "Body", (0, 0, 1.3), 1.45, 0.62, 0.55, "butter")
    pillow_star(k, "Glow", (0, 0, 1.3), 0.75, 0.36, 0.6, "starlight")  # a lighter heart that shows through the face
    face(k, -0.6, 1, "F")
    face(k, 0.6, -1, "B")
