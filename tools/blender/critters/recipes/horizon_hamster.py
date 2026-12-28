# Horizon Hamster (Common, Black Hole Bouncy Castle): a cream hamster whose back is the night
# sky, split from its face by a glowing horizon line.
import bmesh, math

N, D = (0, -0.8, -0.6), 0.12  # the horizon plane: its normal (front-down) and offset


def build(k):
    k.ball("Body", (0, 0, 1.0), 1.0, "cream")
    sky = k.ball("Sky", (0, 0, 1.0), 1.025, "night")
    bm = bmesh.new()
    bm.from_mesh(sky.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=[n * D * 1.025 for n in N],
                           plane_no=N, clear_outer=True)
    bm.to_mesh(sky.data)
    bm.free()
    r = 1.025 * math.sqrt(1 - D ** 2)
    k.ring("Horizon", (0, N[1] * D * 1.025, 1.0 + N[2] * D * 1.025), r, 0.045, "gold", rot=(-53.13, 0, 0)).data.materials[0] = k.mat("gold", emit=1.2)
    for i, (az, el) in enumerate([(30, 40), (-40, 55), (70, 20), (-80, 30), (150, 35), (-150, 50), (180, 15), (110, 60), (-115, 10), (0, 75)]):
        a, e = math.radians(az + 180), math.radians(el)
        p = (1.02 * math.cos(e) * math.sin(a), -1.02 * math.cos(e) * math.cos(a), 1.0 + 1.02 * math.sin(e))
        k.ball(f"Star{i}", p, 0.045 if i % 3 else 0.065, "starlight", sub=2, emit=3)
    k.pair(k.ball, "Pouch", 0, (0.72, -0.5, 0.85), 0.42, "cream")
    k.eyes(0.36, -0.93, 1.25, r=0.2)
    k.cheeks(0.6, -0.86, 0.9, r=0.11)
    k.ball("Nose", (0, -0.99, 1.07), 0.07, "pink", (1.2, 0.8, 0.9))
    k.smile((0, -0.99, 0.98), 0.07)
    k.ball("Tooth", (0, -0.975, 0.87), 0.05, "white", (1.2, 0.5, 1.4), sub=3)
    k.pair(k.ball, "Ear", 0, (0.55, 0.15, 1.88), 0.26, "dusk", (1, 0.5, 1))
    k.pair(k.ball, "EarIn", 0, (0.55, 0.03, 1.9), 0.16, "pink", (1, 0.4, 1))
    k.pair(k.ball, "Paw", 0, (0.35, -0.88, 0.62), 0.15, "cream", (1, 0.9, 1.1))
    k.pair(k.ball, "Foot", 0, (0.45, -0.4, 0.1), 0.22, "cream", (1, 1.3, 0.55))
