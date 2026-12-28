# Defence plateau path: a straight sunken channel segment, 8 x 6 studs, the drones' road.
# Two raised patchwork kerbs with stitched seams frame a sandy floor.
KIND = "kit"


def build(k):
    k.slab("Floor", (0, 0, -0.25), 6, 8, 0.5, "sand", bevel=0.08)
    for s in (-1, 1):
        k.patch(f"Kerb{s}", (s * 3.5, 0, 0.1), 1.2, 8, "fern", rot=0, h=0.8)
