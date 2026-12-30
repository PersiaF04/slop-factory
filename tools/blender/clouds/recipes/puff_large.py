# A large puff: the backdrop heap, a second tier of lumps on its crown.
BUDGET = 2000


def build(c):
    c.puff(28, 15, 11, lumps=8, seed=21)
    c.puff(14, 8, 7, lumps=4, seed=22, z=5)
    c.floor = 0.25  # the flat cartoon cloud bottom
