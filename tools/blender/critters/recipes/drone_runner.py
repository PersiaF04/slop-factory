# Gear Beetle (drone: runner): a low brass racing beetle with a split shell, a nose horn and six fast legs.
from clock import gear, glare

def build(k):
    k.ball("Shell", (0, 0.2, 0.75), 0.75, "honey", (0.85, 1.4, 0.55))
    k.cyl("Split", (0, 0.2, 1.14), 0.03, 1.5, "char", rot=(90, 0, 0), verts=8)
    k.ball("Under", (0, 0.2, 0.55), 0.7, "crust", (0.8, 1.3, 0.35))
    k.ball("Head", (0, -0.85, 0.65), 0.42, "crust", (1.1, 0.9, 0.8))
    k.cone("Horn", (0, -1.25, 0.95), 0.12, 0.0, 0.7, "gold", rot=(-55, 0, 0))
    glare(k, 0.2, -1.17, 0.72, r=0.12)
    for j, y in enumerate((-0.45, 0.15, 0.75)):
        for s in (1, -1):
            k.tube(f"Leg{j}{s}", [(0.5 * s, y, 0.5), (0.95 * s, y - 0.2, 0.55), (1.15 * s, y - 0.35, 0.08)], 0.06,
                   "char", taper=False)
    gear(k, "GearR", (0.62, 0.35, 0.82), 0.22, "gold", axis="x", teeth=8)
    gear(k, "GearL", (-0.62, 0.35, 0.82), 0.22, "gold", axis="x", teeth=8)
    k.pair(k.cone, "Exhaust", 0, (0.2, 1.3, 0.75), 0.09, 0.12, 0.3, "slate", rot=(90, 0, 0))
