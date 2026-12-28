# Starfall Catch's gold star (#1807): the rare catch. Bigger, amber-gold, wearing a little crown
# and a tilted halo, grinning on both sides; distinct from the plain star by colour and outline.
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from _pillow import pillow_star
from starfall_star import face

HEIGHT = 3.4
BUDGET = 2600


def build(k):
    pillow_star(k, "Body", (0, 0, 1.3), 1.55, 0.68, 0.6, "gold")
    pillow_star(k, "Glow", (0, 0, 1.3), 0.82, 0.4, 0.65, "butter")
    k.cyl("CrownBand", (0, 0, 2.55), 0.36, 0.2, "amber", verts=20)
    for i in range(5):
        a = math.radians(90 + i * 72)
        x, y = math.cos(a) * 0.32, math.sin(a) * 0.32
        k.cone(f"CrownPoint{i}", (x, y, 2.78), 0.11, 0.0, 0.3, "amber", verts=8)
    k.ball("CrownGem", (0, -0.36, 2.55), 0.08, "jelly", sub=2, emit=1.5)
    face(k, -0.66, 1, "F")
    face(k, 0.66, -1, "B")
