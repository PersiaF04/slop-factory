# Game export (#1611 art): merges a built critter into one palette-UV mesh and writes game.fbx.
import bpy, bmesh, os
from palette import cell_uv, write_palette_png


def export_game(k, out_dir, budget=4000, objs=None, name=None):
    """Merge every part (or just `objs`, for one animated segment) into one mesh, UV each face
    onto its palette cell, decimate to the budget and write <out_dir>/game.fbx. Returns
    (triangles, size_m)."""
    dg = bpy.context.evaluated_depsgraph_get()
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    for o in objs if objs is not None else k.root.children:
        if o.type not in ("MESH", "CURVE"):
            continue
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
        me.transform(o.matrix_world)
        names = [m.get("palette", "white") if m else "white" for m in me.materials] or ["white"]
        tmp = bmesh.new()
        tmp.from_mesh(me)
        tuv = tmp.loops.layers.uv.verify()
        for f in tmp.faces:
            u, v = cell_uv(names[min(f.material_index, len(names) - 1)])
            for l in f.loops:
                l[tuv].uv = (u, v)
        tmp.to_mesh(me)
        tmp.free()
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new("Critter")
    bm.to_mesh(mesh)
    bm.free()
    ob = bpy.data.objects.new(name or k.root.name + "_Game", mesh)
    k.scene.collection.objects.link(ob)
    for p in mesh.polygons:
        p.use_smooth = True
    n = len(mesh.polygons)
    if n > budget:
        mod = ob.modifiers.new("dec", "DECIMATE")
        mod.ratio = budget / n
        mod.use_collapse_triangulate = True
        mod.delimit = {"UV"}  # never merge across palette cells, so colours stay crisp
    palette = bpy.data.images.get("palette") or write_palette_png(os.path.join(out_dir, "palette.png"))
    pm = bpy.data.materials.new("Palette")
    pm.use_nodes = True
    tex = pm.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = palette
    tex.interpolation = "Closest"
    pm.node_tree.links.new(tex.outputs["Color"], pm.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    mesh.materials.append(pm)
    dg = bpy.context.evaluated_depsgraph_get()
    tris = len(bpy.data.meshes.new_from_object(ob.evaluated_get(dg)).polygons)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=os.path.join(out_dir, "game.fbx"), use_selection=True,
                             use_mesh_modifiers=True, object_types={"MESH"}, path_mode="STRIP",
                             apply_scale_options="FBX_SCALE_ALL", axis_forward="-Z", axis_up="Y")
    xs, ys, zs = zip(*[(ob.matrix_world @ v.co)[:] for v in mesh.vertices])
    size = (max(xs) - min(xs), max(zs) - min(zs), max(ys) - min(ys))  # Roblox X, Y(up), Z
    ob.hide_render = True
    return tris, size