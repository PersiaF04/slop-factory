# Defence dressing: a small faceted boulder for the terrace edges.
KIND = "prop"


def build(k):
    k.rock("Rock", (0, 0, 0.6), 1.2, "stone", seed=3, sub=1)
    k.rock("Pebble", (1.3, -0.4, 0.25), 0.4, "slate", seed=8, sub=1)
