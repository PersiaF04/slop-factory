# Cookie Asteroid (Rare, Planet Grandma): a lumpy cookie space rock studded with chocolate-chip
# craters, wearing a dripping cap of pink icing and sprinkles.
import math
from mathutils import Vector

C, R = Vector((0, 0, 1.05)), 0.98


def on_surface(k, fn, name, az, el, *a, lift=0.0, **kw):
    n = Vector((math.cos(el) * math.sin(az), -math.cos(el) * math.cos(az), math.sin(el)))
    o = fn(name, tuple(C + n * (R + lift)), *a, **kw)
    o.rotation_euler = n.to_track_quat("Z", "Y").to_euler()
    return o


def build(k):
    k.ball("Body", C, R, "toast")
    for i, (az, el, r) in enumerate([(70, 10, 0.4), (-80, -15, 0.38), (160, 20, 0.42), (-140, 35, 0.35), (120, -25, 0.36)]):
        on_surface(k, k.ball, f"Lump{i}", math.radians(az), math.radians(el), r, "toast", (1, 1, 0.4), lift=-0.1)
    for i, (az, el) in enumerate([(55, -20), (-60, 15), (100, 30), (-105, -10), (170, -5), (-170, 10), (140, 5), (-35, -45), (35, -40)]):
        on_surface(k, k.ring, f"Crater{i}", math.radians(az), math.radians(el), 0.14, 0.05, "crust")
        on_surface(k, k.ball, f"Chip{i}", math.radians(az), math.radians(el), 0.12, "cocoa", (1, 1, 0.5), sub=3)
    k.ball("Icing", (0, 0, 1.78), 0.72, "pink", (1, 1, 0.42))
    for i in range(8):
        a = math.radians(i * 45 + 20)
        x, y = math.cos(a) * 0.66, math.sin(a) * 0.66
        k.ball(f"Drip{i}", (x, y, 1.62 - 0.08 * (i % 3)), 0.12, "pink", (1, 1, 1.6 + 0.5 * (i % 3)), sub=3)
    for i in range(14):
        a = math.radians(i * 137.5)
        r = 0.18 + 0.4 * ((i * 7) % 11) / 11
        z = 1.78 + 0.3 * math.sqrt(max(0, 1 - (r / 0.72) ** 2))
        k.cyl(f"Sprinkle{i}", (math.cos(a) * r, math.sin(a) * r, z), 0.025, 0.13,
              ["white", "sky", "sun", "mint", "violet"][i % 5], rot=(90, 0, i * 53), verts=8)
    k.eyes(0.32, -0.87, 1.15, r=0.19)
    k.cheeks(0.55, -0.78, 0.9)
    k.smile((0, -0.96, 0.9))
    k.pair(k.ball, "Foot", 0, (0.4, -0.3, 0.12), 0.22, "crust", (1.0, 1.25, 0.6))
