# Humming Pebble (Common, The Brainrot Core): a smooth river pebble humming one very proud
# music note out of its little round mouth.


def build(k):
    k.ball("Body", (0, 0, 0.82), 1, "stone", (1.05, 0.85, 0.8))
    k.ball("Belly", (0, -0.2, 0.5), 0.6, "fog", (1.2, 0.8, 0.6))
    for i, (x, y, z) in enumerate([(0.7, 0.3, 1.25), (-0.55, 0.45, 1.3), (0.2, 0.6, 1.4), (-0.85, 0.1, 0.9), (0.95, -0.1, 0.7)]):
        k.ball(f"Fleck{i}", (x, y, z), 0.08, "slate", (1.2, 1.2, 0.7))
    k.ball("Moss", (-0.25, 0.1, 1.58), 0.24, "moss", (1.3, 1.1, 0.45))
    k.ball("Moss2", (-0.05, 0.15, 1.62), 0.16, "fern", (1.2, 1.0, 0.5))
    k.eyes(0.32, -0.76, 0.98, r=0.19)
    k.cheeks(0.58, -0.66, 0.74)
    k.ball("Mouth", (0, -0.82, 0.62), 0.08, "char", (1, 0.5, 1.15))
    k.ring("Lips", (0, -0.83, 0.62), 0.08, 0.028, "slate", rot=(90, 0, 0), scale=(1, 1.15, 1))
    k.tube("Hum", [(0.06, -0.86, 0.64), (0.4, -1.0, 0.72), (0.5, -0.95, 1.0), (0.85, -0.9, 1.12), (0.62, -0.8, 1.42), (0.95, -0.72, 1.6), (0.78, -0.62, 1.88)], 0.055, "lilac")
    k.ball("NoteHead", (0.78, -0.6, 2.0), 0.2, "grape", (1.35, 0.75, 0.95), rot=(0, 25, 0))
    k.cyl("NoteStem", (0.95, -0.6, 2.33), 0.035, 0.62, "grape")
    k.tube("NoteFlag", [(0.95, -0.6, 2.62), (1.12, -0.6, 2.5), (1.18, -0.6, 2.32)], 0.05, "grape")
    k.pair(k.ball, "Foot", 0, (0.4, -0.25, 0.1), 0.2, "slate", (1.0, 1.25, 0.55))
