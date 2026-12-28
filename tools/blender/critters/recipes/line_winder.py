# Line Winder (Rare, The Final Kite): a wooden kite reel standing on its rim, wound with string,
# its face on the front flange, flying its own tiny kite.


def build(k):
    for y, side in ((-0.3, "Front"), (0.3, "Back")):
        k.cyl(f"Flange{side}", (0, y, 1.08), 0.95, 0.14, "toast", rot=(90, 0, 0), verts=40)
        k.ring(f"Rim{side}", (0, y, 1.08), 0.95, 0.08, "crust", rot=(90, 0, 0))
    k.cyl("Line", (0, 0, 1.08), 0.8, 0.5, "cream", rot=(90, 0, 0), verts=40)
    for i, y in enumerate((-0.14, 0.0, 0.14)):
        k.ring(f"Wind{i}", (0, y, 1.08), 0.8, 0.025, "fog", rot=(90, 0, 0))
    k.ball("Hub", (0, 0.39, 1.08), 0.2, "crust", (1, 0.5, 1), sub=3)
    k.eyes(0.3, -0.39, 1.25, r=0.19)
    k.cheeks(0.52, -0.38, 0.95)
    k.smile((0, -0.38, 0.98))
    k.pair(k.cyl, "Handle", 0, (0.95, 0, 1.08), 0.08, 0.45, "crust", rot=(0, 90, 0), verts=12)
    k.pair(k.ball, "Knob", 0, (1.2, 0, 1.08), 0.13, "red", sub=3)
    k.pair(k.ball, "Foot", 0, (0.35, -0.12, 0.1), 0.2, "crust", (1.0, 1.4, 0.6))
    k.tube("KiteLine", [(1.25, 0, 1.15), (1.35, -0.02, 1.6), (1.5, -0.03, 1.95)], 0.02, "cream", taper=False)
    k.cyl("Kite", (1.5, -0.03, 2.25), 0.32, 0.05, "red", rot=(90, 0, 0), verts=4, scale=(0.85, 1.25, 1))
    k.cyl("KitePanel", (1.5, -0.07, 2.36), 0.15, 0.04, "sun", rot=(90, 0, 0), verts=4, scale=(0.85, 1.25, 1))
    k.cyl("SparV", (1.5, -0.08, 2.25), 0.018, 0.78, "bark", verts=8)
    k.cyl("SparH", (1.5, -0.08, 2.25), 0.018, 0.52, "bark", rot=(0, 90, 0), verts=8)
    k.tube("KiteTail", [(1.5, -0.03, 1.86), (1.62, -0.03, 1.65), (1.55, -0.03, 1.45)], 0.02, "cream", taper=False)
    for i, z in enumerate((1.7, 1.5)):
        for s in (1, -1):
            k.cone(f"Bow{i}{s}", (1.58 + 0.06 * s, -0.03, z), 0.06, 0.0, 0.12, "sun", rot=(0, -90 * s, 0), verts=8)
