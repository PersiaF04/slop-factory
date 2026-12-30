# Build one cloud: blender --background --factory-startup --python run.py -- <name> <out> <renders>
# [<reports>]. Writes <out>/<Name>.fbx and <Name>.model.json, <renders>/<Name>.png, and the mesh
# check <reports>/<name>.json (default <renders>; build.sh passes stats/ for the shipped assets,
# which tests/CloudMeshes.spec.luau reads) or <out>/<name>.error.txt. Fails when the mesh is open, inside out or over budget.
import importlib.util, json, os, sys, traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
args = sys.argv[sys.argv.index("--") + 1:]
name, out, renders = args[:3]
reports = args[3] if len(args) > 3 else renders
title = "".join(p.title() for p in name.split("_"))
try:
    from cloud_kit import Cloud

    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, "recipes", name + ".py"))
    recipe = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(recipe)
    c = Cloud(title, *getattr(recipe, "TONES", ()))
    recipe.build(c)
    stats = c.bake(recipe.BUDGET)
    if stats["open_edges"] or stats["shells"] != 1 or stats["volume"] <= 0 or stats["triangles"] > recipe.BUDGET:
        raise RuntimeError(f"{name}: not one closed, outward shell in budget {recipe.BUDGET}: {stats}")
    c.export(out)
    c.render(os.path.join(renders, title + ".png"), stats["size"])
    with open(os.path.join(out, title + ".model.json"), "w", newline="\n") as f:  # the Studio stub
        json.dump({"className": "Model", "children": [{"name": title, "className": "MeshPart", "properties": {
            "MeshId": "", "TextureID": "", "Size": stats["size"], "Anchored": True, "CanCollide": False,
            "CanQuery": False, "CanTouch": False, "CastShadow": False, "CollisionFidelity": "Box"}}]}, f)
        f.write("\n")
    with open(os.path.join(reports, name + ".json"), "w", newline="\n") as f:
        json.dump({"cloud": name, "budget": recipe.BUDGET, **stats}, f)
        f.write("\n")
except Exception:
    with open(os.path.join(out, name + ".error.txt"), "w", encoding="utf-8") as f:
        f.write(traceback.format_exc())
