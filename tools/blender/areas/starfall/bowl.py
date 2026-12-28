# Starfall Bowl arena (#1807): a floating sky island built at stud scale (1 m = 1 stud), Z up,
# every face on a palette cell. Export groups: Island (rock, grass rim, cloud wall), Floor (the
# patchwork quilt play floor), Decor (lantern poles, garlands, moon gate, sky rocks), Vent (one
# updraft vent prototype, instanced four times in game). Renders a hero and a top view.
import bpy, bmesh, math, os, random, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "critters"))
from palette import cell_uv, srgb_to_linear, HEX, write_palette_png

OUT = sys.argv[sys.argv.index("--") + 1]
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
FLOOR_R, SLOPE_R, WALL_R, LIP_R = 42, 48, 52, 58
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


# --- Island: grass slope, cloud wall top, lip, rock underside ------------------------------
N = 96
island = Group("Island")
r0 = ring_pts(FLOOR_R - 0.5, 0.0, N)
r1 = ring_pts(SLOPE_R, 3.0, N)
r2 = ring_pts(WALL_R, 8.0, N)
r3 = ring_pts(LIP_R, 7.0, N, jitter=0.8)
band(island, r0, r1, "leaf")
band(island, r1, r2, "fern")
band(island, r2, r3, "leaf")
prev = r3
for k, (rr, z) in enumerate([(56, 2), (52, -6), (44, -16), (34, -28), (22, -40), (10, -52)]):
    cur = ring_pts(rr, z + random.uniform(-1, 1), N, jitter=2.5)
    band(island, cur, prev, ("sand", "toast", "crust", "bark", "cocoa", "cocoa")[k])
    prev = cur
tip = (0, 0, -62)
for i in range(N):
    island.face([prev[(i + 1) % N], prev[i], tip], "cocoa")
CUSH = ["rose", "sky", "sun", "leaf", "violet", "orange"]
SEG = 24
for i in range(SEG):  # a stitched cushion bumper: SEG tufted pillows round the wall
    a0 = i * 2 * math.pi / SEG
    island.add(lambda: bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=1), CUSH[i % 6],
               (math.cos(a0 + math.pi / SEG) * 50, math.sin(a0 + math.pi / SEG) * 50, 9.2),
               rot=(0, 0, a0 + math.pi / SEG), scale=(3.4, 6.9, 3.0))
    island.add(lambda: bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.55), "grape",
               (math.cos(a0) * 50, math.sin(a0) * 50, 10.4))
for i in range(40):  # clouds hugging the outer lip
    a0 = i * 2 * math.pi / 40 + random.uniform(-0.04, 0.04)
    s0 = random.uniform(2.6, 4.0)
    island.add(lambda: bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1), ("white", "cloud")[i % 2],
               (math.cos(a0) * (LIP_R - 1), math.sin(a0) * (LIP_R - 1), 6.2), scale=(s0, s0, s0 * 0.6))
island_o = island.finish()

def clip(poly, r, n=72):
    """Clip a convex polygon to the circle of radius r (an n-gon), Sutherland-Hodgman."""
    out = poly
    for i in range(n):
        a0, a1 = i * 2 * math.pi / n, (i + 1) * 2 * math.pi / n
        ax, ay, bx, by = math.cos(a0) * r, math.sin(a0) * r, math.cos(a1) * r, math.sin(a1) * r
        inside = lambda p: (bx - ax) * (p[1] - ay) - (by - ay) * (p[0] - ax) >= 0
        def cross(p, q):
            dx, dy = q[0] - p[0], q[1] - p[1]
            ex, ey = bx - ax, by - ay
            t = ((ax - p[0]) * ey - (ay - p[1]) * ex) / (dx * ey - dy * ex)
            return (p[0] + dx * t, p[1] + dy * t)
        res = []
        for k in range(len(out)):
            p, q = out[k], out[(k + 1) % len(out)]
            if inside(q):
                if not inside(p):
                    res.append(cross(p, q))
                res.append(q)
            elif inside(p):
                res.append(cross(p, q))
        out = res
        if not out:
            break
    return out


# --- Floor: a square-grid patchwork quilt with motif patches, bound by a scalloped border ---
floor = Group("Floor")
QC = ["sky", "violet", "leaf", "sun", "orange", "rose", "teal", "coral", "skydeep", "lime"]
CELL, GAP, BIND = 6.0, 0.3, 37.5
floor.face(ring_pts(BIND + 0.6, 0.0, 96), "plum")  # the seam shade between patches
for gx in range(-7, 7):
    for gy in range(-7, 7):
        x0, y0, x1, y1 = gx * CELL + GAP, gy * CELL + GAP, (gx + 1) * CELL - GAP, (gy + 1) * CELL - GAP
        if min(math.hypot(x, y) for x in (x0, x1) for y in (y0, y1)) > BIND - 0.5:
            continue
        col = QC[(gx * 3 + gy * 7) % len(QC)]
        poly = clip([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], BIND - 0.2)
        if len(poly) < 3:
            continue
        floor.face([(x, y, 0.12) for x, y in poly], col)
        if max(math.hypot(x, y) for x in (x0, x1) for y in (y0, y1)) > BIND:
            continue  # edge patches stay plain: motifs and stitches only on whole patches
        cx, cy, motif = (x0 + x1) / 2, (y0 + y1) / 2, (gx * 5 + gy * 3) % 4
        if motif == 0:  # polka dots
            for dx in (-1.4, 1.4):
                for dy in (-1.4, 1.4):
                    floor.face(ring_pts(0.55, 0.15, 10, phase=0) and [(cx + dx + math.cos(t) * 0.55, cy + dy + math.sin(t) * 0.55, 0.15) for t in [i * math.pi / 5 for i in range(10)]], "white")
        elif motif == 1:  # stripes
            for k in (-1.5, 0, 1.5):
                floor.face([(x0 + 0.3, cy + k - 0.3, 0.15), (x1 - 0.3, cy + k - 0.3, 0.15), (x1 - 0.3, cy + k + 0.3, 0.15), (x0 + 0.3, cy + k + 0.3, 0.15)], "cream")
        elif motif == 2:  # a little star
            floor.face([(cx + math.cos(math.pi / 2 + i * math.pi / 5) * (1.9 if i % 2 == 0 else 0.8),
                         cy + math.sin(math.pi / 2 + i * math.pi / 5) * (1.9 if i % 2 == 0 else 0.8), 0.15) for i in range(10)], "starlight")
        # running stitches just inside the patch edge
        for (ax, ay, bx, by) in ((x0, y0, x1, y0), (x1, y0, x1, y1), (x1, y1, x0, y1), (x0, y1, x0, y0)):
            for k in range(4):
                t0, t1 = (k + 0.2) / 4, (k + 0.6) / 4
                px0, py0 = ax + (bx - ax) * t0, ay + (by - ay) * t0
                px1, py1 = ax + (bx - ax) * t1, ay + (by - ay) * t1
                nx, ny = (cx - px0), (cy - py0)
                ln = math.hypot(nx, ny) or 1
                ix, iy = nx / ln * 0.45, ny / ln * 0.45
                floor.face([(px0 + ix - 0.06, py0 + iy - 0.06, 0.14), (px1 + ix + 0.06, py1 + iy - 0.06, 0.14),
                            (px1 + ix + 0.06, py1 + iy + 0.06, 0.14), (px0 + ix - 0.06, py0 + iy + 0.06, 0.14)], "cream")
inner = ring_pts(BIND + 0.6, 0.14, 96)
outer = [(math.cos(i * 2 * math.pi / 96) * (FLOOR_R + 0.4 + 0.9 * abs(math.sin(i * math.pi / 4))),
          math.sin(i * 2 * math.pi / 96) * (FLOOR_R + 0.4 + 0.9 * abs(math.sin(i * math.pi / 4))), 0.14) for i in range(96)]
band(floor, inner, outer, "grape")  # the binding, scalloped
for i in range(64):
    ang = i * 2 * math.pi / 64
    r = (BIND + FLOOR_R) / 2 + 0.7
    floor.face([(math.cos(ang) * r - math.sin(ang) * 0.7, math.sin(ang) * r + math.cos(ang) * 0.7, 0.17),
                (math.cos(ang) * r + math.sin(ang) * 0.7, math.sin(ang) * r - math.cos(ang) * 0.7, 0.17),
                (math.cos(ang) * (r + 0.15) + math.sin(ang) * 0.7, math.sin(ang) * (r + 0.15) - math.cos(ang) * 0.7, 0.17),
                (math.cos(ang) * (r + 0.15) - math.sin(ang) * 0.7, math.sin(ang) * (r + 0.15) + math.cos(ang) * 0.7, 0.17)], "butter")
star_o = [(math.cos(math.pi / 2 + i * math.pi / 5) * (9.5 if i % 2 == 0 else 4.0), math.sin(math.pi / 2 + i * math.pi / 5) * (9.5 if i % 2 == 0 else 4.0), 0.2) for i in range(10)]
star_i = [(math.cos(math.pi / 2 + i * math.pi / 5) * (8.3 if i % 2 == 0 else 3.4), math.sin(math.pi / 2 + i * math.pi / 5) * (8.3 if i % 2 == 0 else 3.4), 0.24) for i in range(10)]
floor.face(star_o, "white")
floor.face(star_i, "sun")
floor_o = floor.finish()

# --- Decor: lantern poles with paper star lanterns, garlands, moon gate, sky rocks ----------
decor = Group("Decor")
poles = []
for i in range(8):
    a = math.pi / 8 + i * math.pi / 4
    x, y = math.cos(a) * 50, math.sin(a) * 50
    poles.append((x, y))
    decor.add(lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.45, depth=18), "white", (x, y, 3 + 9))
    decor.add(lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.9, depth=1.2), "grape", (x, y, 3.6))
    pts = []
    for k in range(10):
        ang = math.pi / 2 + k * math.pi / 5
        r = 2.4 if k % 2 == 0 else 1.0
        pts.append((x + math.cos(ang) * r * math.cos(a + math.pi / 2), y + math.cos(ang) * r * math.sin(a + math.pi / 2), 22.5 + math.sin(ang) * r))
    f = decor.face(pts, "sun")
    ext = bmesh.ops.extrude_face_region(decor.bm, geom=[f])
    nrm = (math.cos(a) * 0.8, math.sin(a) * 0.8, 0)
    bmesh.ops.translate(decor.bm, verts=[v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)], vec=nrm)
flag_cols = ["red", "sun", "sky", "leaf", "violet", "orange"]
for i in range(8):  # garlands sag between neighbouring poles
    (x0, y0), (x1, y1) = poles[i], poles[(i + 1) % 8]
    for k in range(9):
        t = (k + 0.5) / 9
        px, py = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
        pz = 19.5 - 3.2 * math.sin(math.pi * t)
        dx, dy = (x1 - x0) / 9 * 0.35, (y1 - y0) / 9 * 0.35
        decor.face([(px - dx, py - dy, pz), (px + dx, py + dy, pz), (px, py, pz - 1.8)], flag_cols[(i + k) % 6])
# the crescent-moon gate over the spawn pad on the rim, facing in
K = 28  # a crescent-moon arch (horns down) players walk under: outer r 13, inner r 11 lifted 1.6
outer = [(math.cos(math.pi * k / K) * 13, math.sin(math.pi * k / K) * 13) for k in range(K + 1)]
inner = [(math.cos(math.pi * k / K) * 10.6, 1.8 + math.sin(math.pi * k / K) * 10.6) for k in range(K + 1)]
for y0, y1, col in ((-61.5, -58.5, "butter"),):
    for k in range(K):
        o0, o1, i0, i1 = outer[k], outer[k + 1], inner[k], inner[k + 1]
        decor.face([(o0[0], y0, 7 + o0[1]), (o1[0], y0, 7 + o1[1]), (i1[0], y0, 7 + i1[1]), (i0[0], y0, 7 + i0[1])], col)
        decor.face([(i0[0], y1, 7 + i0[1]), (i1[0], y1, 7 + i1[1]), (o1[0], y1, 7 + o1[1]), (o0[0], y1, 7 + o0[1])], col)
        decor.face([(o1[0], y0, 7 + o1[1]), (o0[0], y0, 7 + o0[1]), (o0[0], y1, 7 + o0[1]), (o1[0], y1, 7 + o1[1])], "gold")
        decor.face([(i0[0], y0, 7 + i0[1]), (i1[0], y0, 7 + i1[1]), (i1[0], y1, 7 + i1[1]), (i0[0], y1, 7 + i0[1])], "gold")
decor.add(lambda: bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1), "sun", (0, -60, 17.5), scale=(1.2, 1.2, 1.2))
decor.add(lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=6, depth=1.2), "grape", (0, -60, 7.4))
decor.add(lambda: bpy.ops.mesh.primitive_torus_add(major_radius=6, minor_radius=0.3, major_segments=32, minor_segments=6), "butter", (0, -60, 8.0))
for (x, y, z, s) in [(95, 40, -10, 9), (-90, 60, 5, 7), (-70, -95, -20, 11), (60, -110, 10, 6)]:
    decor.add(lambda: bpy.ops.mesh.primitive_cone_add(vertices=9, radius1=s, radius2=0.5, depth=s * 1.6),
              "crust", (x, y, z - s * 0.8), rot=(math.radians(180), 0, 0))
    decor.add(lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=9, radius=s, depth=0.8), "leaf", (x, y, z))
    for c in range(3):
        decor.add(lambda: bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1), "cloud",
                  (x + random.uniform(-s, s) * 0.6, y + random.uniform(-s, s) * 0.6, z + 1.2), scale=(s * 0.35,) * 3)
decor_o = decor.finish()

# --- Vent: one updraft vent prototype at the origin (four in game, at r = 30) --------------
vent = Group("Vent")
vent.add(lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=4.2, depth=0.6), "thimble", (0, 0, 0.3))
vent.add(lambda: bpy.ops.mesh.primitive_torus_add(major_radius=4.2, minor_radius=0.35, major_segments=32, minor_segments=8), "neon", (0, 0, 0.62))
vent.add(lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=3.3, depth=0.2), "slate", (0, 0, 0.6))
for k in range(6):
    vent.add(lambda: bpy.ops.mesh.primitive_cube_add(size=1), "fog", (0, 0, 0.75),
             rot=(math.radians(18), 0, k * math.pi / 3), scale=(0.35, 3.0, 0.12))
vent.add(lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.7, depth=0.4), "sky", (0, 0, 0.85))
vent_o = vent.finish()

# --- Preview: four vents in place, lights, camera ------------------------------------------
vent_o.hide_render = True
for k in range(4):
    a = math.pi / 4 + k * math.pi / 2
    v = vent_o.copy(); v.location = (math.cos(a) * 30, math.sin(a) * 30, 0.1)
    scene.collection.objects.link(v)
world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (*srgb_to_linear("8CC8FF"), 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.5; sun.rotation_euler = (math.radians(50), 0, math.radians(35)); scene.collection.objects.link(sun)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scene.collection.objects.link(cam); scene.camera = cam
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
scene.render.resolution_x, scene.render.resolution_y = 1400, 900
scene.view_settings.view_transform = "Standard"
for name, loc, look, lens in [("hero", (40, -125, 60), (0, 0, -4), 30), ("top", (0, 0, 160), (0, 0, 0), 30), ("player", (0, -34, 6), (0, 10, 7), 22), ("rim", (-80, -80, 25), (0, 0, 2), 35)]:
    cam.location = loc
    d = [look[i] - loc[i] for i in range(3)]
    cam.rotation_euler = (math.atan2(math.hypot(d[0], d[1]), -d[2]), 0, math.atan2(d[1], d[0]) - math.pi / 2)
    cam.data.lens = lens
    scene.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)

# --- Export each group as its own FBX ------------------------------------------------------
stats = {}
for o in (island_o, floor_o, decor_o, vent_o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, o.name + ".fbx"), use_selection=True, object_types={"MESH"},
                             path_mode="STRIP", apply_scale_options="FBX_SCALE_ALL", axis_forward="-Z", axis_up="Y")
    xs, ys, zs = zip(*[v.co[:] for v in o.data.vertices])
    me = o.data
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    stats[o.name] = {"tris": tris, "size": [round(max(xs) - min(xs), 2), round(max(zs) - min(zs), 2), round(max(ys) - min(ys), 2)],
                     "centre": [round((max(xs) + min(xs)) / 2, 2), round((max(zs) + min(zs)) / 2, 2), round(-(max(ys) + min(ys)) / 2, 2)]}
import json
open(os.path.join(OUT, "stats.json"), "w").write(json.dumps(stats, indent=1))
