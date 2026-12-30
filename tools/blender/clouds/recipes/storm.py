# The storm cloud: the race hazard and the pinata. Storm blue over a slate belly, heavier lumps
# sagging underneath.
BUDGET = 2000
TONES = ("storm", "slate", 0.4)


def build(c):
    c.puff(22, 13, 10, lumps=7, seed=61)
    for x, y, z, r in ((-5, 0, -1.5, 4.5), (4, 1, -2, 4.5), (0, -2, -2.5, 4)):
        c.lump(x, y, z, r, (1.4, 1.0, 0.7))
