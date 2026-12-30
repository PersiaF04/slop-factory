# The Desert Chosen (#1164): the Dune place's robed desert guide in the paper-craft style, built
# as R15 parts so it can take an idle animation. Each part is ONE closed mesh (its primitives
# fused by an exact boolean union, palette UVs from critters/palette.py, shaded smooth), plus
# two rigid extras: Eyes (glows in game as Neon) and Staff (held in the right hand).
#   blender --background --factory-startup --python tools/blender/chosen/build.py -- <out> <renders>
# Writes <out>/<Part>.fbx, <out>/DesertChosen.model.json (MeshIds empty until upload), the mesh
# check tools/blender/chosen/stats.json and <renders>/{front,side,three}.png.
import json, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "critters"))
import bpy, bmesh  # noqa: E402
from mathutils import Vector  # noqa: E402
from kit import Kit  # noqa: E402
from palette import HEX, cell_uv, srgb_to_linear, write_palette_png  # noqa: E402

OUT, RENDERS = (os.path.abspath(p) for p in sys.argv[sys.argv.index("--") + 1:][:2])
S = 1.4  # R15 at 1.4x: about 7.3 studs tall, the old block NPC's height
BUDGET = {"Head": 1200, "UpperTorso": 1200, "LowerTorso": 1200, "Staff": 600, "Eyes": 200}
k = Kit("DesertChosen")
parts = {}


def put(part, obj):
    parts.setdefault(part, []).append(obj)


def at(x, z, y=0.0):  # R15 units (x right, z up, y back) to Blender studs
    return (x * S, y * S, z * S)


# Head: a soft hood with a peak, a shadowed face under it.
put("Head", k.ball("Hood", at(0, 4.65), 0.78 * S, "sand", scale=(1.0, 1.05, 1.08)))
put("Head", k.cone("Peak", at(0, 5.2, 0.4), 0.4 * S, 0.05 * S, 0.7 * S, "sand", rot=(-40, 0, 0)))
put("Head", k.ball("Face", at(0, 4.6, -0.7), 0.55 * S, "night", scale=(1.0, 0.35, 0.95)))
put("Head", k.ring("Brim", at(0, 4.6, -0.68), 0.55 * S, 0.13 * S, "sand", rot=(90, 0, 0), scale=(1, 1.05, 1)))
for x in (-0.2, 0.2):
    put("Eyes", k.ball("Eye", at(x, 4.68, -1.03), 0.11 * S, "neon", scale=(1, 0.6, 1.2)))
put("Eyes", k.cyl("Bridge", at(0, 4.68, -1.01), 0.03 * S, 0.4 * S, "night", rot=(0, 90, 0)))
# UpperTorso: the robe's shoulders and a wound scarf with its tail down the chest.
put("UpperTorso", k.ball("Chest", at(0, 3.25), 0.9 * S, "sand", scale=(1.15, 0.7, 0.95)))
put("UpperTorso", k.ring("Scarf", at(0, 3.95), 0.55 * S, 0.18 * S, "teal"))
put("UpperTorso", k.cyl("Tail", at(-0.35, 3.3, -0.5), 0.17 * S, 1.1 * S, "teal", rot=(8, 0, 10), scale=(1, 0.4, 1)))
# LowerTorso: the sash and the long flared skirt the legs stand inside.
put("LowerTorso", k.cyl("Sash", at(0, 2.35), 0.85 * S, 0.3 * S, "rust", scale=(1, 0.75, 1)))
put("LowerTorso", k.cone("Skirt", at(0, 1.3), 1.05 * S, 0.8 * S, 2.0 * S, "sand", scale=(1, 0.8, 1)))
def sleeve(name, points, radii):
    o = k.tube(name, [at(*p) for p in points], S, "sand", taper=False)
    for point, radius in zip(o.data.splines[0].points, radii):
        point.radius = radius
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="MESH")
    return o


ARMS = {
    "Left": {
        "upper": [
            ((-0.62, 3.72, 0.04), (-0.82, 3.43, -0.01), (-0.94, 3.05, -0.06), (-0.94, 2.7, -0.14)),
            (0.35, 0.32, 0.28, 0.23),
        ],
        "lower": [
            ((-0.82, 3.43, -0.01), (-0.94, 3.05, -0.06), (-0.94, 2.7, -0.14), (-0.85, 2.28, -0.22)),
            (0.29, 0.29, 0.29, 0.34),
        ],
        "hand": (-0.82, 2.15, -0.22),
    },
    "Right": {
        "upper": [
            ((0.62, 3.72, 0.04), (0.9, 3.44, -0.02), (1.1, 3.08, -0.08), (1.22, 2.72, -0.16)),
            (0.35, 0.32, 0.28, 0.23),
        ],
        "lower": [
            ((0.9, 3.44, -0.02), (1.1, 3.08, -0.08), (1.22, 2.72, -0.16), (1.35, 2.35, -0.25)),
            (0.29, 0.29, 0.29, 0.34),
        ],
        "hand": (1.35, 2.23, -0.25),
    },
}
for side, s in (("Left", -1), ("Right", 1)):
    put(f"{side}UpperLeg", k.cyl(f"{side}Thigh", at(s * 0.4, 1.55), 0.3 * S, 0.9 * S, "cocoa"))
    put(f"{side}LowerLeg", k.cyl(f"{side}Shin", at(s * 0.4, 0.7), 0.26 * S, 0.8 * S, "cocoa"))
    put(f"{side}Foot", k.ball(f"{side}Sandal", at(s * 0.4, 0.15, -0.1), 0.32 * S, "crust", scale=(0.9, 1.3, 0.45)))
    arm = ARMS[side]
    put(f"{side}UpperArm", sleeve(f"{side}Sleeve", *arm["upper"]))
    put(f"{side}LowerArm", sleeve(f"{side}Cuff", *arm["lower"]))
    hx, hz, hy = arm["hand"]
    put(f"{side}Hand", k.ball(f"{side}Palm", at(hx, hz, hy), 0.25 * S, "toast", scale=(0.9, 0.9, 1.15)))
    put(f"{side}Hand", k.ball(f"{side}Thumb", at(hx + s * 0.13, hz + 0.05, hy - 0.13), 0.11 * S, "toast", scale=(0.85, 0.9, 1.1)))
    if side == "Right":  # fingers curl round the staff's front; the pole passes through the palm
        put(f"{side}Hand", k.ball("RightGrip", at(hx - 0.13, hz - 0.02, hy - 0.13), 0.1 * S, "toast", scale=(0.85, 0.9, 1.1)))
# Staff: a bark pole gripped by the right hand, with a small diamond kite on a teal tie.
put("Staff", k.cyl("Pole", at(1.35, 2.9, -0.25), 0.09 * S, 5.4 * S, "bark"))
put("Staff", k.cone("Kite", at(1.35, 5.75, -0.25), 0.5 * S, 0.0, 0.9 * S, "orange", verts=4, rot=(90, 45, 0), scale=(1, 1, 0.25)))
put("Staff", k.ring("Tie", at(1.35, 5.3, -0.25), 0.11 * S, 0.05 * S, "teal"))

dg, stats = bpy.context.evaluated_depsgraph_get(), {}
for name, objs in parts.items():
    for o in objs:  # bake each primitive's transform so the union sees real geometry
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
        me.transform(o.matrix_world)
        o.data, o.matrix_world = me, o.matrix_world.Identity(4)
    col = bpy.data.collections.new(name)
    k.scene.collection.children.link(col)
    ob = bpy.data.objects.new(name, bpy.data.meshes.new(name))
    k.scene.collection.objects.link(ob)
    for o in objs:
        col.objects.link(o)
        for m in (m for m in o.data.materials if m.name not in ob.data.materials):
            ob.data.materials.append(m)
    mod = ob.modifiers.new("union", "BOOLEAN")
    mod.operation, mod.solver, mod.operand_type, mod.collection = "UNION", "EXACT", "COLLECTION", col
    mod.material_mode = "TRANSFER"
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier="union")
    for o in objs:
        bpy.data.objects.remove(o)
    budget = BUDGET.get(name, 800)
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if tris > budget:
        dec = ob.modifiers.new("dec", "DECIMATE")
        dec.ratio, dec.delimit = budget * 0.95 / tris, {"MATERIAL"}
        bpy.ops.object.modifier_apply(modifier="dec")
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    while len(bm.loops.layers.uv) > 1:  # the primitives' own UV maps: keep one, repaint it
        bm.loops.layers.uv.remove(bm.loops.layers.uv[-1])
    uv = bm.loops.layers.uv.verify()
    names = [m.get("palette", "white") for m in ob.data.materials]
    for f in bm.faces:
        f.smooth = True
        for loop in f.loops:
            loop[uv].uv = cell_uv(names[min(f.material_index, len(names) - 1)])
    xs, ys, zs = (sorted(v.co[i] for v in bm.verts) for i in range(3))
    centre = Vector(((xs[0] + xs[-1]) / 2, (ys[0] + ys[-1]) / 2, (zs[0] + zs[-1]) / 2))
    stats[name] = {
        "triangles": len(bm.faces), "budget": budget,
        "open_edges": sum(1 for e in bm.edges if not e.is_manifold),
        "volume": round(bm.calc_volume(signed=True), 3),
        "size": [round(xs[-1] - xs[0], 3), round(zs[-1] - zs[0], 3), round(ys[-1] - ys[0], 3)],
        "position": [round(centre.x, 3), round(centre.z, 3), round(centre.y, 3)],  # Roblox X, Y, Z
    }
    bm.to_mesh(ob.data)
    bm.free()
    ob.modifiers.new("wn", "WEIGHTED_NORMAL").keep_sharp = True
    bpy.ops.object.modifier_apply(modifier="wn")
    if stats[name]["open_edges"] or stats[name]["volume"] <= 0 or stats[name]["triangles"] > budget:
        raise RuntimeError(f"{name}: not a closed, outward mesh in budget: {stats[name]}")

palette = write_palette_png(os.path.join(RENDERS, "palette.png"))
pm = bpy.data.materials.new("Palette")
pm.use_nodes = True
tex = pm.node_tree.nodes.new("ShaderNodeTexImage")
tex.image, tex.interpolation = palette, "Closest"
pm.node_tree.links.new(tex.outputs["Color"], pm.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
children = []
for name in parts:
    ob = bpy.data.objects[name]
    ob.data.materials.clear()
    ob.data.materials.append(pm)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, name + ".fbx"), use_selection=True,
                             object_types={"MESH"}, path_mode="COPY", embed_textures=True,
                             apply_scale_options="FBX_SCALE_ALL", axis_forward="-Z", axis_up="Y")
    st = stats[name]
    children.append({"name": name, "className": "MeshPart", "properties": {
        "MeshId": "", "TextureID": "rbxassetid://94895525422094", "Color": {"Color3": [1, 1, 1]},
        "Size": st["size"], "Anchored": True, "CanCollide": False,
        "Material": {"Enum": 288 if name == "Eyes" else 272},  # Neon glows; the rest SmoothPlastic
        "CFrame": {"CFrame": {"position": st["position"], "orientation": [[1, 0, 0], [0, 1, 0], [0, 0, 1]]}}}})
with open(os.path.join(OUT, "DesertChosen.model.json"), "w", newline="\n") as f:
    json.dump({"className": "Model", "children": children}, f, indent=1)
    f.write("\n")
with open(os.path.join(HERE, "stats.json"), "w", newline="\n") as f:
    json.dump(stats, f, indent=1, sort_keys=True)
    f.write("\n")

world = k.scene.world = bpy.data.worlds.new("Sky")
world.use_nodes, k.scene.view_settings.view_transform = True, "Standard"
world.node_tree.nodes["Background"].inputs["Color"].default_value = (*srgb_to_linear(HEX["sand"]), 1)
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy, sun.rotation_euler = 3.0, (math.radians(40), 0, math.radians(-30))
k.scene.collection.objects.link(sun)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
k.scene.collection.objects.link(cam)
k.scene.camera, k.scene.render.resolution_x, k.scene.render.resolution_y = cam, 480, 640
centre = Vector((0, 0, 3.4 * S))
for view, yaw in (("front", 0), ("side", 90), ("three", 35)):
    a = math.radians(yaw)
    cam.location = centre + Vector((math.sin(a), -math.cos(a), 0.12)) * 16 * S
    cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
    k.scene.render.filepath = os.path.join(RENDERS, view + ".png")
    bpy.ops.render.render(write_still=True)
print("CHOSEN", json.dumps({n: (s["triangles"], s["budget"]) for n, s in stats.items()}))
