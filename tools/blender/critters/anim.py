# Critter animation (#1756 AN0): clockwork critters animate as rigid segments (body, head,
# feet, tail, key...), keyframed in Blender and baked for the game. A recipe adds
#   RIG = {"Head": {"parts": ["Head", "Snout", ...], "pivot": (x, y, z)}, ...}  (the rest is Body)
#   CLIPS = {"walk": {"frames": 12, "loop": True, "keys": {"Head": [(frame, (dx, dy, dz), (rx, ry, rz)), ...]}}}
# with offsets in metres and rotations in degrees about the segment's pivot. export_segments
# writes one palette FBX per segment; bake keyframes Blender empties from CLIPS (Bezier eased),
# renders a filmstrip and samples them into clips.json in Roblox space, relative to the whole
# critter's bounding-box centre: Blender (x, y, z) maps to Roblox (-x, z, y), a proper rotation
# (the exported meshes nose along Roblox -Z). Run with CRITTER_ANIM=1 through run.py.
import bpy, json, math, os
from mathutils import Euler, Vector
from export import export_game

FPS = 24
SAMPLE = 2  # bake every 2nd frame (12 samples a second); the game lerps between them


def to_rbx(v):
    return [round(-v[0], 4), round(v[2], 4), round(v[1], 4)]


def _bounds(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in objs:
        me = o.evaluated_get(dg).to_mesh()
        pts += [o.matrix_world @ v.co for v in me.vertices]
        o.evaluated_get(dg).to_mesh_clear()
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    return lo, hi


def segments(k, rig):
    """{segment: [objects]}: each part goes to the first segment naming a prefix of it."""
    out = {name: [] for name in rig}
    out["Body"] = out.get("Body", [])
    for o in k.root.children:
        if o.type not in ("MESH", "CURVE"):
            continue
        seg = next((s for s, spec in rig.items() if any(o.name.startswith(p) for p in spec["parts"])), "Body")
        out[seg].append(o)
    return {s: objs for s, objs in out.items() if objs}


def export_segments(k, out_dir, rig, budget):
    """One FBX per segment under <out_dir>/segments/<name>/game.fbx, plus rig.json."""
    segs = segments(k, rig)
    lo, hi = _bounds([o for objs in segs.values() for o in objs])
    centre = (lo + hi) / 2
    meta = {"height": round(hi[2] - lo[2], 4), "segments": {}}
    total = sum(len(o.data.polygons) for objs in segs.values() for o in objs if o.type == "MESH") or 1
    for name, objs in segs.items():
        d = os.path.join(out_dir, "segments", name)
        os.makedirs(d, exist_ok=True)
        share = sum(len(o.data.polygons) for o in objs if o.type == "MESH") / total
        tris, size = export_game(k, d, max(150, int(budget * share)), objs, f"{k.root.name}_{name}")
        slo, shi = _bounds(objs)
        pivot = Vector(rig[name]["pivot"]) if name in rig else centre
        meta["segments"][name] = {"tris": tris, "size": [round(x, 3) for x in size],
                                  "centre": to_rbx((slo + shi) / 2 - centre), "pivot": to_rbx(pivot - centre)}
    # One rig.fbx with every segment as its own object, named for it: a single upload imports
    # as a Model holding one MeshPart per segment, in place.
    bpy.ops.object.select_all(action="DESELECT")
    for name in segs:
        ob = bpy.data.objects[f"{k.root.name}_{name}"]
        ob.name = name
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=os.path.join(out_dir, "rig.fbx"), use_selection=True,
                             use_mesh_modifiers=True, object_types={"MESH"}, path_mode="STRIP",
                             apply_scale_options="FBX_SCALE_ALL", axis_forward="-Z", axis_up="Y")
    with open(os.path.join(out_dir, "rig.json"), "w") as f:
        json.dump(meta, f, indent=1)
    return segs, meta


def bake(k, out_dir, rig, clips, segs):
    """Keyframe each segment's empty from CLIPS, render a filmstrip, sample to clips.json."""
    empties = {}
    for name, objs in segs.items():
        e = bpy.data.objects.new(f"Pivot{name}", None)
        e.location = Vector(rig[name]["pivot"]) if name in rig else Vector((0, 0, 0))
        k.scene.collection.objects.link(e)
        bpy.context.view_layer.update()
        for o in objs:
            m = o.matrix_world.copy()
            o.parent = e
            o.matrix_world = m
        empties[name] = (e, e.location.copy())
    baked = {}
    for clip, spec in clips.items():
        for name, (e, rest) in empties.items():
            e.animation_data_clear()
            e.location, e.rotation_euler = rest, (0, 0, 0)
            for frame, loc, rot in spec["keys"].get(name, []):
                e.location = rest + Vector(loc)
                e.rotation_euler = Euler([math.radians(a) for a in rot])
                e.keyframe_insert("location", frame=frame)
                e.keyframe_insert("rotation_euler", frame=frame)
        frames = []
        for f in range(0, spec["frames"] + 1, SAMPLE):
            k.scene.frame_set(f)
            row = {}
            for name, (e, rest) in empties.items():
                if name in spec["keys"]:
                    q = e.rotation_euler.to_quaternion()
                    row[name] = to_rbx(e.location - rest) + [round(-q.x, 4), round(q.z, 4), round(q.y, 4), round(q.w, 4)]
            frames.append(row)
        baked[clip] = {"fps": FPS / SAMPLE, "loop": spec.get("loop", False), "frames": frames}
        if clip == "walk":
            for i, f in enumerate(range(0, spec["frames"], max(1, spec["frames"] // 4))):
                k.scene.frame_set(f)
                k.scene.render.filepath = os.path.join(out_dir, f"walk{i}.png")
                bpy.ops.render.render(write_still=True)
    for name, (e, rest) in empties.items():  # back to the rest pose, parts under the root again
        e.animation_data_clear()
        e.location, e.rotation_euler = rest, (0, 0, 0)
    bpy.context.view_layer.update()
    for objs in segs.values():
        for o in objs:
            m = o.matrix_world.copy()
            o.parent = k.root
            o.matrix_world = m
    with open(os.path.join(out_dir, "clips.json"), "w") as f:
        json.dump(baked, f)
    return baked
