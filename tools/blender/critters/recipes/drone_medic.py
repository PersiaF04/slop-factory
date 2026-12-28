# Oilcan Hedgehog (drone: medic): a tin hedgehog with a spout on its back that oils its friends.
from clock import glare
import math

def build(k):
    k.ball("Body", (0, 0.2, 0.85), 0.8, "moss", (1, 1.2, 0.9))
    # spines over the upper back half: rows from the shoulders to the rump, fanned across the top
    from mathutils import Vector
    for row, y in enumerate((-0.25, 0.1, 0.45, 0.8)):
        for col in range(5):
            a = math.radians(-70 + col * 35)  # angle across the back, 0 = straight up
            n = Vector((math.sin(a), 0.35 + row * 0.15, math.cos(a))).normalized()
            p = (n.x * 0.78, 0.2 + (y - 0.2) * 0.9, 0.85 + n.z * 0.68)
            o = k.cone(f"Spine{row}{col}", p, 0.1, 0.0, 0.42, "thimble")
            o.rotation_euler = n.to_track_quat("Z", "Y").to_euler()
    k.ball("Face", (0, -0.65, 0.75), 0.42, "cream", (0.95, 1.0, 0.9))
    k.cone("Snout", (0, -1.05, 0.68), 0.18, 0.05, 0.35, "cream", rot=(90, 0, 0))
    k.ball("Nose", (0, -1.24, 0.68), 0.07, "ink")
    glare(k, 0.17, -0.97, 0.88, r=0.1)
    k.cyl("Can", (0, 0.45, 1.75), 0.3, 0.45, "red", verts=20)
    k.cone("CanTop", (0, 0.45, 2.08), 0.3, 0.1, 0.22, "red")
    k.cyl("Spout", (0, 0.05, 2.15), 0.04, 0.7, "thimble", rot=(-60, 0, 0), verts=8)
    k.cyl("CrossV", (0, 0.13, 1.75), 0.06, 0.32, "white", rot=(0, 0, 0), scale=(1, 0.5, 1), verts=4)
    k.cyl("CrossH", (0, 0.13, 1.75), 0.06, 0.32, "white", rot=(0, 90, 0), scale=(1, 0.5, 1), verts=4)
    k.pair(k.ball, "Foot", 0, (0.4, -0.35, 0.12), 0.18, "cocoa", (1, 1.3, 0.6))
    k.pair(k.ball, "BackFoot", 0, (0.4, 0.75, 0.12), 0.18, "cocoa", (1, 1.3, 0.6))
