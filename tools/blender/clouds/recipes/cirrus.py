# A long cirrus streak: thin lumps strung along X, tapering at both ends, the palest tone.
import math

BUDGET = 2000
TONES = ("white", "cloud", 0.4)


def build(c):
    c.facets, c.smooth = 0.45, False  # the streak keeps its first look
    for i in range(11):
        t = i / 10
        r = 1 + 2.2 * math.sin(math.pi * t)
        c.lump((t - 0.5) * 40, math.sin(t * 5) * 1.5, math.sin(t * 7) * 0.6, r, (1.8, 0.8, 0.45))
