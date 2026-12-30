# Cloud kit (#1756): paper-craft clouds as ONE closed mesh each. Lumps are ellipsoids fused by an
# exact boolean union into one watertight shell, creased where they meet; a collapse decimate
# fits the budget, and the shell is shaded smooth with weighted normals (no visible facets).
# Each face sits on a palette cell (critters/palette.py): the top tone, or the shade tone where
# it looks down from the bottom band. `floor` flattens the underside into the cartoon cloud
# bottom. Units are studs, +Z up; the pivot is the visual centre (bottom-centre with
# `pivot_base`). A recipe (recipes/<name>.py) is `build(c)` plus BUDGET, and optional TONES
# (tone, shade, band).
import math, os, random, sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "critters"))
import bpy, bmesh  # noqa: E402
from mathutils import Vector  # noqa: E402
from palette import HEX, cell_uv, srgb_to_linear, write_palette_png  # noqa: E402


def shells(bm):
    """Connected pieces of the mesh: a cloud is exactly one."""
    seen, n = set(), 0
    for v in bm.verts:
        n, todo = n + (v not in seen), [v] if v not in seen else []
        while todo:
            for o in (o for e in todo.pop().link_edges for o in e.verts if o not in seen):
                seen.add(o)
                todo.append(o)
    return n


class Cloud:
    def __init__(self, name, tone="cloud", shade="cloudshade", band=0.3):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.scene, self.name = bpy.context.scene, name
        self.tone, self.shade, self.band = tone, shade, band
        self.lumps = bpy.data.collections.new("Lumps")
        self.scene.collection.children.link(self.lumps)
        self.floor, self.pivot_base = None, False
        self.facets, self.smooth = 0.9, True  # share of the budget kept; smooth weighted shading
        self.belly = -0.7  # a face takes the shade tone below this normal Z: the belly, not its rim

    def lump(self, x, y, z, r, squash=(1.0, 1.0, 0.75)):
        me = bpy.data.meshes.new("Lump")
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=3, radius=r)
        bmesh.ops.scale(bm, vec=squash, verts=bm.verts)
        bmesh.ops.translate(bm, vec=(x, y, z), verts=bm.verts)
        bm.to_mesh(me)
        bm.free()
        self.lumps.objects.link(bpy.data.objects.new("Lump", me))

    def puff(self, w, d, h, lumps, seed, z=0.0):
        """A seeded heap: a ring of lumps around a taller crown, wider than tall."""
        rnd = random.Random(seed)
        self.lump(0, 0, z + h * 0.15, h * 0.45, (1.2, 1.0, 0.9))
        for i in (-1, 1):  # two crown bumps break the dome into a cloud's top line
            self.lump(i * w * 0.14, rnd.uniform(-0.1, 0.1) * d, z + h * 0.42, h * 0.3)
        for i in range(lumps):
            a = 2 * math.pi * (i + rnd.random() * 0.5) / lumps
            r = h * (0.32 + 0.18 * rnd.random())
            self.lump(math.cos(a) * w * 0.38, math.sin(a) * d * 0.34, z + rnd.random() * h * 0.2, r)

    def bake(self, budget):
        """Lumps -> one mesh: flat floor, decimated facets, palette UVs, centred pivot."""
        ob = self.ob = bpy.data.objects.new(self.name, bpy.data.meshes.new(self.name))
        self.scene.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        union = ob.modifiers.new("union", "BOOLEAN")
        union.operation, union.solver = "UNION", "EXACT"
        union.operand_type, union.collection = "COLLECTION", self.lumps
        bpy.ops.object.modifier_apply(modifier="union")
        for lump in list(self.lumps.objects):  # only the fused cloud renders and exports
            bpy.data.objects.remove(lump)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        lo = min(v.co.z for v in bm.verts)
        if self.floor is not None:  # clamp the underside flat: the cartoon cloud's bottom
            cut = self.cut = lo + self.floor * (max(v.co.z for v in bm.verts) - lo)
            geom = bm.verts[:] + bm.edges[:] + bm.faces[:]  # slice the belly off, then cap it
            bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, cut), plane_no=(0, 0, 1), clear_inner=True)
            bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])  # the decimate ratio counts triangles
        bm.to_mesh(ob.data)
        bm.free()
        dec = ob.modifiers.new("dec", "DECIMATE")
        dec.ratio = min(1.0, budget * self.facets / len(ob.data.polygons))
        bpy.ops.object.modifier_apply(modifier="dec")
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        if self.floor is not None:  # the decimate nudges the floor's verts: lay them flat again
            for v in bm.verts:
                v.co.z = self.cut if v.co.z < self.cut + 0.05 else v.co.z
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        xs, ys, zs = (sorted(v.co[i] for v in bm.verts) for i in range(3))
        base = zs[0] if self.pivot_base else (zs[0] + zs[-1]) / 2
        off = Vector(((xs[0] + xs[-1]) / 2, (ys[0] + ys[-1]) / 2, base))
        for v in bm.verts:
            v.co -= off
        uv = bm.loops.layers.uv.new("UVMap")
        cut = zs[0] - base + self.band * (zs[-1] - zs[0])
        for f in bm.faces:
            under = f.normal.z < self.belly and f.calc_center_median().z < cut
            u = cell_uv(self.shade if under else self.tone)
            f.smooth = self.smooth
            for loop in f.loops:
                loop[uv].uv = u
        stats = {
            "triangles": len(bm.faces),
            "open_edges": sum(1 for e in bm.edges if not e.is_manifold),
            "shells": shells(bm),
            "floor_faces": sum(1 for f in bm.faces if all(abs(v.co.z - zs[0] + base) < 1e-4 for v in f.verts)),
            "volume": round(bm.calc_volume(signed=True), 2),
            "size": [round(xs[-1] - xs[0], 2), round(zs[-1] - zs[0], 2), round(ys[-1] - ys[0], 2)],
        }
        bm.to_mesh(ob.data)
        bm.free()
        if self.smooth:  # weighted normals keep the flat floor flat and the lumps soft
            ob.modifiers.new("wn", "WEIGHTED_NORMAL").keep_sharp = True
            bpy.ops.object.modifier_apply(modifier="wn")
        return stats

    def export(self, out_dir):
        """<Name>.fbx with the palette texture embedded."""
        img = write_palette_png(os.path.join(out_dir, "palette.png"))
        m = bpy.data.materials.new("Palette")
        m.use_nodes = True
        tex = m.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image, tex.interpolation = img, "Closest"
        m.node_tree.links.new(tex.outputs["Color"], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
        self.ob.data.materials.clear()  # the union leaves an empty slot behind
        self.ob.data.materials.append(m)
        bpy.ops.export_scene.fbx(filepath=os.path.join(out_dir, self.name + ".fbx"), use_selection=True,
                                 object_types={"MESH"}, path_mode="COPY", embed_textures=True,
                                 apply_scale_options="FBX_SCALE_ALL", axis_forward="-Z", axis_up="Y")

    def render(self, path, size):
        """The game camera's view: a follow cam 20 degrees down, three-quarter on, over sky."""
        world = self.scene.world = bpy.data.worlds.new("Sky")
        world.use_nodes = True
        world.node_tree.nodes["Background"].inputs["Color"].default_value = (*srgb_to_linear(HEX["skylight"]), 1)
        sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
        sun.data.energy, sun.rotation_euler = 3.0, (math.radians(35), 0, math.radians(30))
        self.scene.collection.objects.link(sun)
        cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
        self.scene.collection.objects.link(cam)
        d, pitch, yaw = max(size) * 1.5 + 4, math.radians(20), math.radians(35)
        centre = Vector((0, 0, size[1] * 0.5 if self.pivot_base else 0))
        cam.location = centre + Vector((math.sin(yaw), -math.cos(yaw), math.tan(pitch))) * d
        cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
        self.scene.camera = cam
        self.scene.view_settings.view_transform = "Standard"  # true palette colours
        r = self.scene.render
        r.resolution_x, r.resolution_y, r.filepath = 640, 400, path
        bpy.ops.render.render(write_still=True)
