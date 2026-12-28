# Build one area piece: blender --background --factory-startup --python run.py -- <area>/<piece> <out_root>
# Writes <out_root>/<area>/<piece>/{piece.png, game.png, game.fbx, stats.json}, or error.txt.
# stats.json carries kind, triangles, budget and size; a piece over its kind's budget fails.
import importlib.util, json, os, sys, traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(1, os.path.join(HERE, "..", "critters"))
args = sys.argv[sys.argv.index("--") + 1:]
piece, out_root = args[0], args[1]
out = os.path.join(out_root, *piece.split("/"))
os.makedirs(out, exist_ok=True)
for stale in ("stats.json", "error.txt"):
    if os.path.exists(os.path.join(out, stale)):
        os.remove(os.path.join(out, stale))

try:
    import bpy
    from area_kit import AreaKit, BUDGETS
    from export import export_game

    spec = importlib.util.spec_from_file_location(piece, os.path.join(HERE, "recipes", piece + ".py"))
    recipe = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(recipe)
    kind = getattr(recipe, "KIND", "kit")
    budget = BUDGETS[kind]
    k = AreaKit(piece.replace("/", "_"))
    recipe.build(k)
    k.stage()
    tris, size = export_game(k, out, budget)
    if tris > budget:
        raise RuntimeError(f"{piece}: {tris} triangles is over the {kind} budget of {budget}")
    k.render_piece(out, size)
    for o in k.root.children:
        o.hide_render = True
    bpy.data.objects[k.root.name + "_Game"].hide_render = False
    k.scene.render.filepath = os.path.join(out, "game.png")
    bpy.ops.render.render(write_still=True)
    with open(os.path.join(out, "stats.json"), "w") as f:
        json.dump({"piece": piece, "kind": kind, "triangles": tris, "budget": budget,
                   "size": [round(s, 3) for s in size]}, f)
except Exception:
    with open(os.path.join(out, "error.txt"), "w") as f:
        f.write(traceback.format_exc())
