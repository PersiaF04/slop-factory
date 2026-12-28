# Butter Comet (Rare, Toaster Galaxy): a melting butter ball streaking through space with a
# blazing gold comet tail and starlight sparkles.


def build(k):
    k.ball("Body", (0, 0, 1.0), 0.92, "butter", (1.0, 0.95, 0.95))
    k.ball("Belly", (0, -0.15, 0.6), 0.55, "cream", (1.1, 0.8, 0.6))
    # a melting pat of butter on top, with drips
    k.cyl("Pat", (0, 0.0, 1.88), 0.34, 0.16, "gold", rot=(0, 0, 45), verts=4, scale=(1, 1, 1))
    for i, (x, y, l) in enumerate([(0.32, -0.2, 0.3), (-0.3, -0.15, 0.22), (0.05, -0.35, 0.18), (-0.2, 0.3, 0.3)]):
        k.tube(f"Drip{i}", [(x, y, 1.82), (x * 1.1, y * 1.1, 1.82 - l * 0.6), (x * 1.15, y * 1.15, 1.82 - l)], 0.06, "gold")
        k.ball(f"DripEnd{i}", (x * 1.15, y * 1.15, 1.82 - l), 0.065, "gold")
    # comet tail streaming back and up
    for i, (y, z, r, c) in enumerate([
        (0.7, 1.3, 0.62, "gold"), (1.05, 1.72, 0.5, "amber"), (1.3, 2.08, 0.4, "orange"), (1.45, 2.4, 0.28, "amber"), (1.5, 2.66, 0.17, "gold"),
    ]):
        k.ball(f"Tail{i}", (0, y, z), r, c)
    for i, (x, z) in enumerate([(0.45, 1.3), (-0.45, 1.3), (0.0, 1.6), (0.3, 0.85), (-0.3, 0.85)]):
        k.tube(f"Streak{i}", [(x, 0.55, z + 0.2), (x * 1.3, 1.05, z + 0.75), (x * 1.2, 1.45, z + 1.15), (x * 0.7, 1.75, z + 1.4)], 0.15, "sun")
    for i, (x, y, z, r) in enumerate([(0.6, 1.4, 2.55, 0.11), (-0.65, 1.2, 2.3, 0.1), (0.0, 1.75, 3.0, 0.12), (0.8, 0.9, 1.9, 0.08)]):
        for j, rot in enumerate([(0, 0, 0), (0, 90, 0), (90, 0, 0)]):
            k.ball(f"Spark{i}_{j}", (x, y, z), r, "starlight", (0.35, 0.35, 1.6), rot=rot)
    k.eyes(0.3, -0.78, 1.12, r=0.19)
    k.cheeks(0.52, -0.72, 0.86, colour="coral")
    k.smile((0, -0.85, 0.88))
    k.pair(k.ball, "Arm", 0, (0.92, -0.3, 0.85), 0.2, "butter", (0.8, 0.8, 1.1))
    k.pair(k.ball, "Foot", 0, (0.36, -0.22, 0.1), 0.2, "gold", (1.0, 1.25, 0.6))
