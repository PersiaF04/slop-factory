# A medium puff: the everyday sky cloud.
BUDGET = 2000


def build(c):
    c.puff(16, 9, 7, lumps=6, seed=11)
    c.floor = 0.25  # the flat cartoon cloud bottom
