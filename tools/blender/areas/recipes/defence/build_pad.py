# Defence build pad: where a critter tower stands; a raised round pad with an ink rim and a
# stitched cloth top, readable from the top-down camera on a phone.
KIND = "kit"


def build(k):
    k.slab("Base", (0, 0, 0.2), 5.2, 5.2, 0.4, "stone", bevel=0.25)
    k.pad("Top", (0, 0, 0.55), 2.1, 0.3, "cream")
    k.ring("Stitch", (0, 0, 0.72), 1.6, 0.05, "amber")
