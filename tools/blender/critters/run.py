# Build one critter: blender --background --factory-startup --python run.py -- <pet_id> <out_root>
# Writes <out_root>/<pet_id>/{hero,front,side,back,game}.png, game.fbx and stats.json, or
# error.txt with the traceback. `game.png` renders the exported palette mesh from the 3/4 camera, so a check of the
# game asset is always next to the design renders.
import importlib.util, json, math, os, sys, traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
args = sys.argv[sys.argv.index("--") + 1:]
pet, out_root = args[0], args[1]
out = os.path.join(out_root, pet)
os.makedirs(out, exist_ok=True)
for stale in ("stats.json", "error.txt"):
    if os.path.exists(os.path.join(out, stale)):
        os.remove(os.path.join(out, stale))

try:
    import bpy
    from kit import Kit
    from export import export_game

    spec = importlib.util.spec_from_file_location(pet, os.path.join(HERE, "recipes", f"{pet}.py"))
    recipe = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(recipe)
    k = Kit(pet)
    recipe.build(k)
    k.stage()
    k.render_turnaround(out, getattr(recipe, "HEIGHT", 2.5))
    tris, size = export_game(k, out, int(os.environ.get("CRITTER_BUDGET", getattr(recipe, "BUDGET", 2500))))
    if os.environ.get("CRITTER_ANIM") and hasattr(recipe, "RIG"):  # #1756 AN0: segments + clips
        from anim import bake, export_segments
        segs, _ = export_segments(k, out, recipe.RIG, int(getattr(recipe, "BUDGET", 2500)))
        bake(k, out, recipe.RIG, getattr(recipe, "CLIPS", {}), segs)
    for o in k.root.children:
        o.hide_render = True
    game = bpy.data.objects[pet + "_Game"]
    game.hide_render = False
    k.scene.render.filepath = os.path.join(out, "game.png")
    bpy.ops.render.render(write_still=True)
    with open(os.path.join(out, "stats.json"), "w") as f:
        json.dump({"pet": pet, "triangles": tris, "size_m": [round(s, 3) for s in size]}, f)
except Exception:
    with open(os.path.join(out, "error.txt"), "w") as f:
        f.write(traceback.format_exc())
