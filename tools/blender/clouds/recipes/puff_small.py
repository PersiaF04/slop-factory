# A small puff: the scatter cloud for the sky and the AFK island.
BUDGET = 2000


def build(c):
    c.puff(8, 5, 4, lumps=4, seed=3)
    c.floor = 0.25  # the flat cartoon cloud bottom
