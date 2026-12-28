# Kite Race checkpoint ring (#1862): a stitched kite-fabric hoop with four little kites and
# every face on a palette cell. Export groups: Island (rock, grass rim, cloud wall), Floor (the
# patchwork quilt play floor), Decor (lantern poles, garlands, moon gate, sky rocks), Vent (one
# updraft vent prototype, instanced four times in game). Renders a hero and a top view.
import bpy, bmesh, math, os, random, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "critters"))
from palette import cell_uv, srgb_to_linear, HEX, write_palette_png

OUT = sys.argv[sys.argv.index("--") + 1]
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

mats = {}


def mat(name, emit=0.0):
    key = (name, emit)
    if key not in mats:
        m = bpy.data.materials.new(name + ("_glow" if emit else ""))
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*srgb_to_linear(HEX[name]), 1)
        b.inputs["Roughness"].default_value = 0.7
        if emit:
            b.inputs["Emission Color"].default_value = (*srgb_to_linear(HEX[name]), 1)
            b.inputs["Emission Strength"].default_value = emit
        m["palette"] = name
        mats[key] = m
    return mats[key]


class Group:
    """One export mesh, built face by face with a palette colour per face."""

    def __init__(self, name):
        self.name, self.bm, self.cols = name, bmesh.new(), []

    def face(self, pts, col):
        vs = [self.bm.verts.new(p) for p in pts]
        f = self.bm.faces.new(vs)
        f.material_index = self._ci(col)
        return f

    def _ci(self, col):
        if col not in self.cols:
            self.cols.append(col)
        return self.cols.index(col)

    def add(self, obj_maker, col, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
        """Merge a primitive (a bpy.ops call that leaves an active object) into the group."""
        obj_maker()
        o = bpy.context.active_object
        o.location, o.rotation_euler, o.scale = loc, rot, scale
        bpy.context.view_layer.update()
        me = o.data.copy()
        me.transform(o.matrix_world)
        tmp = bmesh.new()
        tmp.from_mesh(me)
        ci = self._ci(col)
        for f in tmp.faces:
            f.material_index = ci
        tmp.to_mesh(me)
        tmp.free()
        self.bm.from_mesh(me)
        bpy.data.objects.remove(o)
        bpy.data.meshes.remove(me)

    def finish(self, smooth=False):
        me = bpy.data.meshes.new(self.name)
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts[:], dist=0.001)
        self.bm.to_mesh(me)
        self.bm.free()
        for c in self.cols:
            me.materials.append(mat(c, emit=2.0 if c in ("starlight", "neon") else 0.0))
        while me.uv_layers:  # merged primitives bring their own UVs: keep only the palette map
            me.uv_layers.remove(me.uv_layers[0])
        uv = me.uv_layers.new(name="UVMap")
        for p in me.polygons:
            u, v = cell_uv(self.cols[p.material_index])
            for li in p.loop_indices:
                uv.data[li].uv = (u, v)
            p.use_smooth = smooth
        o = bpy.data.objects.new(self.name, me)
        scene.collection.objects.link(o)
        return o


def ring_pts(r, z, n, jitter=0.0, phase=0.0):
    return [(math.cos(phase + i * 2 * math.pi / n) * (r + random.uniform(-jitter, jitter)),
             math.sin(phase + i * 2 * math.pi / n) * (r + random.uniform(-jitter, jitter)), z) for i in range(n)]


def band(g, inner, outer, col):
    n = len(inner)
    for i in range(n):
        j = (i + 1) % n
        g.face([inner[i], outer[i], outer[j], inner[j]], col)


# --- Frame: the hoop faces +Y (the flight direction), radius R, standing in the X-Z plane --------
R, TUBE, N, M = 12.0, 1.25, 64, 10
PATCH = ["rose", "sun", "sky", "leaf", "orange", "violet", "mint", "coral"]
frame = Group("RingFrame")


def hoop_pt(a, b, r=R, t=TUBE):
    # a around the hoop, b around the tube
    cx, cz = math.cos(a) * r, math.sin(a) * r
    nx, nz = math.cos(a), math.sin(a)
    return (cx + nx * math.cos(b) * t, math.sin(b) * t, cz + nz * math.cos(b) * t)


per = N // len(PATCH)
for i in range(N):
    a0, a1 = i * 2 * math.pi / N, (i + 1) * 2 * math.pi / N
    col = "cream" if i % per == 0 else PATCH[i // per]  # a cream stitch band opens each patch
    for j in range(M):
        b0, b1 = j * 2 * math.pi / M, (j + 1) * 2 * math.pi / M
        frame.face([hoop_pt(a0, b0), hoop_pt(a1, b0), hoop_pt(a1, b1), hoop_pt(a0, b1)], col)
# Tufted buttons where the patches meet, on the front and back faces of the hoop
for k in range(len(PATCH)):
    a = k * 2 * math.pi / len(PATCH)
    for side in (1, -1):
        p = hoop_pt(a, side * math.pi / 2, t=TUBE + 0.05)
        frame.add(lambda: bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=5, radius=0.38), "grape", loc=p)


def kite(cx, cz, h, w, cols, depth=0.35):
    """A diamond kite facing +Y, two-tone quarters, with a thin body."""
    top, bot, lft, rgt, mid = (cx, 0, cz + h * 0.6), (cx, 0, cz - h * 0.4), (cx - w / 2, 0, cz), (cx + w / 2, 0, cz), (cx, 0, cz)
    quads = [(top, rgt), (rgt, bot), (bot, lft), (lft, top)]
    for q, (p0, p1) in enumerate(quads):
        c = cols[q % 2]
        for y in (-depth / 2, depth / 2):
            pts = [(mid[0], y, mid[2]), (p0[0], y, p0[2]), (p1[0], y, p1[2])]
            frame.face(pts if y > 0 else pts[::-1], c)
        frame.face([(p0[0], -depth / 2, p0[2]), (p1[0], -depth / 2, p1[2]), (p1[0], depth / 2, p1[2]), (p0[0], depth / 2, p0[2])], "ink")
    # cross spars
    frame.add(lambda: bpy.ops.mesh.primitive_cube_add(size=1), "bark", loc=(cx, 0, cz + h * 0.1), scale=(0.12, depth + 0.1, h))
    frame.add(lambda: bpy.ops.mesh.primitive_cube_add(size=1), "bark", loc=(cx, 0, cz), scale=(w, depth + 0.1, 0.12))
    return bot


def cord(x0, z0, x1, z1, col, w=0.09):
    dx, dz = x1 - x0, z1 - z0
    ln = math.hypot(dx, dz)
    frame.add(lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=w, depth=ln), col,
              loc=((x0 + x1) / 2, 0, (z0 + z1) / 2), rot=(0, math.atan2(dx, dz), 0))


def bow(x, z, s, col):
    frame.face([(x, 0.05, z), (x - s, 0.05, z + s * 0.6), (x - s, 0.05, z - s * 0.6)], col)
    frame.face([(x, 0.05, z), (x + s, 0.05, z - s * 0.6), (x + s, 0.05, z + s * 0.6)], col)
    frame.face([(x, -0.05, z), (x - s, -0.05, z - s * 0.6), (x - s, -0.05, z + s * 0.6)], col)
    frame.face([(x, -0.05, z), (x + s, -0.05, z + s * 0.6), (x + s, -0.05, z - s * 0.6)], col)


KITES = [(math.pi / 2, ("red", "sun")), (0, ("sky", "white")), (math.pi, ("leaf", "butter")), (math.pi * 1.25, ("violet", "pink"))]
for a, cols in KITES:
    off = R + TUBE + 2.0
    cx, cz = math.cos(a) * off, math.sin(a) * off
    tail = kite(cx, cz, 4.2, 3.0, cols)
    # tether: a cord from the hoop's outer edge to the kite's centre
    ex, ez = math.cos(a) * (R + TUBE * 0.8), math.sin(a) * (R + TUBE * 0.8)
    cord(ex, ez, cx, cz, "ink")
    px, pz = tail[0], tail[2]
    for k in range(0 if math.sin(a) > 0.5 else 3):  # a tail line with bows (none on the top kite: it would hang into the hoop)
        nx, nz = px + math.cos(a) * 0.7 + 0.3 * math.sin(k + a), pz - 1.4
        cord(px, pz, nx, nz, "ink", 0.06)
        bow(nx, nz, 0.7, ("cherry", "sun", "sky")[k])
        px, pz = nx, nz

# Streamers hanging from the bottom of the hoop, rippled, two-sided
for k, col in enumerate(("rose", "sky", "sun", "mint")):
    x0, w = -3 + k * 2.0, 0.55
    prev = None
    for s in range(9):
        z = -math.sqrt(R * R - x0 * x0) - TUBE * 0.5 - s * 0.9
        x = x0 + math.sin(s * 0.9 + k) * 0.5
        row = ((x - w / 2, 0, z), (x + w / 2, 0, z))
        if prev:
            frame.face([prev[0], prev[1], row[1], row[0]], col)
            frame.face([row[0], row[1], prev[1], prev[0]], col)
        prev = row
frame_o = frame.finish(smooth=True)

# --- Glow: the inner rim the game lights (next ring bright, the rest dim): one colour --------
glow = Group("RingGlow")
for i in range(N):
    a0, a1 = i * 2 * math.pi / N, (i + 1) * 2 * math.pi / N
    for j in range(8):
        b0, b1 = j * 2 * math.pi / 8, (j + 1) * 2 * math.pi / 8
        glow.face([hoop_pt(a0, b0, R - TUBE - 0.35, 0.4), hoop_pt(a1, b0, R - TUBE - 0.35, 0.4),
                   hoop_pt(a1, b1, R - TUBE - 0.35, 0.4), hoop_pt(a0, b1, R - TUBE - 0.35, 0.4)], "neon")
glow_o = glow.finish(smooth=True)

world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (*srgb_to_linear("8CC8FF"), 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.5; sun.rotation_euler = (math.radians(50), 0, math.radians(35)); scene.collection.objects.link(sun)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scene.collection.objects.link(cam); scene.camera = cam
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
scene.render.resolution_x, scene.render.resolution_y = 1200, 900
scene.view_settings.view_transform = "Standard"
for name, loc, look, lens in [("front", (6, -48, 4), (0, 0, -2), 35), ("angle", (30, -38, 12), (0, 0, -2), 35)]:
    cam.location = loc
    d = [look[i] - loc[i] for i in range(3)]
    cam.rotation_euler = (math.atan2(math.hypot(d[0], d[1]), -d[2]), 0, math.atan2(d[1], d[0]) - math.pi / 2)
    cam.data.lens = lens
    scene.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)

stats = {}
for o in (frame_o, glow_o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, o.name + ".fbx"), use_selection=True, object_types={"MESH"},
                             path_mode="STRIP", apply_scale_options="FBX_SCALE_ALL", axis_forward="-Z", axis_up="Y")
    xs, ys, zs = zip(*[v.co[:] for v in o.data.vertices])
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    stats[o.name] = {"tris": tris, "size": [round(max(xs) - min(xs), 2), round(max(zs) - min(zs), 2), round(max(ys) - min(ys), 2)],
                     "centre": [round((max(xs) + min(xs)) / 2, 2), round((max(zs) + min(zs)) / 2, 2), round(-(max(ys) + min(ys)) / 2, 2)]}
import json
open(os.path.join(OUT, "stats.json"), "w").write(json.dumps(stats, indent=1))
