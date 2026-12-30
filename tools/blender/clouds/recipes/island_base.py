# The island base: a wide heap under a sky island, a lumpy skirt hanging below and a flat
# bottom, so the pivot is bottom-centre.
BUDGET = 4000


def build(c):
    c.puff(40, 34, 12, lumps=12, seed=41)
    c.puff(24, 20, 9, lumps=7, seed=42, z=-5)
    c.floor, c.pivot_base = 0.12, True
