# The storm cloud: the race hazard and the pinata. Light grey over a blue-grey belly, heavier
# lumps sagging underneath and two soft lobes trailing off the sides.
BUDGET = 2000
TONES = ("thimble", "stone", 0.4)


def build(c):
    c.puff(22, 13, 10, lumps=7, seed=61)
    for x, y, z, r in ((-5, 0, -1.5, 4.5), (4, 1, -2, 4.5), (0, -2, -2.5, 4)):
        c.lump(x, y, z, r, (1.4, 1.0, 0.7))
    for x, y, z in ((-10, 2, 0.5), (10, -1.5, 1.0)):
        c.lump(x, y, z, 3.0, (1.5, 1.0, 0.6))
