# A puffy five-point paper star, front facing -Y: a ring of tips, a raised inner ring each side
# and a domed centre, smoothed by subdivision into a cushion with soft points.
import math, bmesh, bpy


def pillow_star(k, name, centre, outer, inner, depth, colour, points=5, emit=0.0):
    bm = bmesh.new()
    cx, cy, cz = centre
    rim, front, back = [], [], []
    for i in range(points * 2):
        a = math.radians(90 + i * 180 / points)
        r = outer if i % 2 == 0 else inner
        rim.append(bm.verts.new((cx + math.cos(a) * r, cy, cz + math.sin(a) * r)))
        r2 = r * 0.55
        front.append(bm.verts.new((cx + math.cos(a) * r2, cy - depth * 0.8, cz + math.sin(a) * r2)))
        back.append(bm.verts.new((cx + math.cos(a) * r2, cy + depth * 0.8, cz + math.sin(a) * r2)))
    fc = bm.verts.new((cx, cy - depth, cz))
    bc = bm.verts.new((cx, cy + depth, cz))
    n = points * 2
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((rim[i], rim[j], front[j], front[i]))
        bm.faces.new((rim[j], rim[i], back[i], back[j]))
        bm.faces.new((front[i], front[j], fc))
        bm.faces.new((back[j], back[i], bc))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    crease = bm.edges.layers.float.new("crease_edge")
    for e in bm.edges:  # keep the tips pointed through the subdivision
        if all(v in rim for v in e.verts):
            e[crease] = 0.75
    me = bpy.data.meshes.new(name)
    me.uv_layers.new(name="UVMap")  # export merges UVs by layer name
    bm.to_mesh(me)
    bm.free()
    me.uv_layers.new(name="UVMap") if not me.uv_layers else None
    o = bpy.data.objects.new(name, me)
    k.scene.collection.objects.link(o)
    sub = o.modifiers.new("puff", "SUBSURF")
    sub.levels = sub.render_levels = 2
    return k._finish(o, name, colour, emit=emit)
