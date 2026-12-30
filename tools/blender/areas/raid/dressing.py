# Iron Sovereign raid set-dressing (#1756): clockwork fortress edge pieces & floor clutter.
# Run: blender --background --factory-startup --python tools/blender/areas/raid/dressing.py -- <out_dir> [--renders <dir>]
import bmesh, bpy, json, math, os, sys
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "critters"))
from palette import cell_uv, write_palette_png  # noqa: E402

STUD = 0.28  # 1 stud = 0.28 m (real stud scale)


class Piece:
    """Builds one rigid mesh in stud units (+Z up, front -Y), then scales to meters at Z>=0."""

    def __init__(self, name):
        self.name, self.bm, self.cols = name, bmesh.new(), []

    def _ci(self, col):
        if col not in self.cols:
            self.cols.append(col)
        return self.cols.index(col)

    def _xform(self, loc, rot):
        m = Matrix.Translation(loc)
        if rot != (0, 0, 0):
            m = m @ Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4()
        return m

    def _tag(self, faces, col):
        ci = self._ci(col)
        for f in faces:
            f.material_index = ci

    def box(self, size, loc=(0, 0, 0), rot=(0, 0, 0), col="slate", bevel=0.0):
        before = set(self.bm.faces)
        m = self._xform(loc, rot) @ Matrix.Diagonal((*size, 1.0))
        ret = bmesh.ops.create_cube(self.bm, size=1.0, matrix=m)
        if bevel > 0:
            edges = list({e for v in ret["verts"] for e in v.link_edges})
            bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        self._tag([f for f in self.bm.faces if f not in before], col)

    def cyl(self, r1, r2, depth, loc=(0, 0, 0), rot=(0, 0, 0), col="char", segs=12):
        ret = bmesh.ops.create_cone(
            self.bm, cap_ends=True, cap_tris=False, segments=segs,
            radius1=r1, radius2=r2, depth=depth, matrix=self._xform(loc, rot),
        )
        self._tag(list({f for v in ret["verts"] for f in v.link_faces}), col)

    def cog(self, r, thick, teeth=10, loc=(0, 0, 0), rot=(0, 0, 0),
            rim="honey", tooth="gold", hub="char", spokes=4, clip_z=None):
        """Clockwork cog wheel in local X-Y plane (axis along local Z); optional world Z clip."""
        m = self._xform(loc, rot)
        tmp = bmesh.new()
        r_in, r_hub, r_tip = r * 0.68, r * 0.30, r * 1.18
        n = teeth * 2
        def add_ring(ra, rb, z0, z1, col_i):
            pts = [(math.cos(2 * math.pi * i / n), math.sin(2 * math.pi * i / n)) for i in range(n)]
            vs = [[tmp.verts.new((c * rad, s * rad, z)) for c, s in pts]
                  for rad, z in ((ra, z0), (rb, z0), (rb, z1), (ra, z1))]
            for i in range(n):
                j = (i + 1) % n
                for quad in ((vs[0][i], vs[1][i], vs[1][j], vs[0][j]),
                             (vs[2][i], vs[3][i], vs[3][j], vs[2][j]),
                             (vs[1][i], vs[2][i], vs[2][j], vs[1][j]),
                             (vs[3][i], vs[0][i], vs[0][j], vs[3][j])):
                    tmp.faces.new(quad).material_index = col_i
        ci_rim, ci_tooth, ci_hub = self._ci(rim), self._ci(tooth), self._ci(hub)
        add_ring(r_in, r, -thick / 2, thick / 2, ci_rim)
        for t in range(teeth):
            a = 2 * math.pi * t / teeth
            da = math.pi / teeth * 0.42
            pts = [(r * 0.96, a - da), (r_tip, a - da * 0.65), (r_tip, a + da * 0.65), (r * 0.96, a + da)]
            bot = [tmp.verts.new((rad * math.cos(ang), rad * math.sin(ang), -thick * 0.46)) for rad, ang in pts]
            top = [tmp.verts.new((rad * math.cos(ang), rad * math.sin(ang), thick * 0.46)) for rad, ang in pts]
            for quad in (bot[::-1], top, (bot[0], bot[1], top[1], top[0]),
                         (bot[1], bot[2], top[2], top[1]), (bot[2], bot[3], top[3], top[2])):
                tmp.faces.new(quad).material_index = ci_tooth
        for s in range(spokes):
            ang = 2 * math.pi * s / spokes
            sm = Matrix.Rotation(ang, 4, "Z") @ Matrix.Diagonal((r_in * 1.9, r * 0.16, thick * 0.55, 1.0))
            ret = bmesh.ops.create_cube(tmp, size=1.0, matrix=sm)
            for f in {f for v in ret["verts"] for f in v.link_faces}:
                f.material_index = ci_hub
        ret = bmesh.ops.create_cone(tmp, cap_ends=True, cap_tris=False, segments=10,
                                    radius1=r_hub, radius2=r_hub, depth=thick * 1.35)
        for f in {f for v in ret["verts"] for f in v.link_faces}:
            f.material_index = ci_hub
        ret = bmesh.ops.create_cone(tmp, cap_ends=True, cap_tris=False, segments=6,
                                    radius1=r_hub * 0.48, radius2=r_hub * 0.48, depth=thick * 1.75)
        for f in {f for v in ret["verts"] for f in v.link_faces}:
            f.material_index = ci_tooth
        bmesh.ops.transform(tmp, matrix=m, verts=tmp.verts[:])
        if clip_z is not None:
            geom = tmp.verts[:] + tmp.edges[:] + tmp.faces[:]
            bmesh.ops.bisect_plane(tmp, geom=geom, plane_co=(0, 0, clip_z),
                                   plane_no=(0, 0, 1), clear_inner=True, use_snap_center=False)
            bmesh.ops.holes_fill(tmp, edges=[e for e in tmp.edges if e.is_boundary], sides=0)
            for f in tmp.faces:
                if f.material_index >= len(self.cols):
                    f.material_index = ci_hub
        me = bpy.data.meshes.new("_tmp")
        tmp.to_mesh(me)
        tmp.free()
        self.bm.from_mesh(me)
        bpy.data.meshes.remove(me)

    def rivets(self, pts, r=0.14, h=0.14, rot=(0, 0, 0), col="thimble"):
        for p in pts:
            self.cyl(r, r * 0.85, h, loc=p, rot=rot, col=col, segs=6)

    def finish(self, palette_mat):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts[:], dist=0.002)
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces[:])
        min_z = min(v.co.z for v in self.bm.verts)
        bmesh.ops.transform(self.bm, matrix=Matrix.Scale(STUD, 4) @ Matrix.Translation((0, 0, -min_z)),
                            verts=self.bm.verts[:])
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        uv = me.uv_layers.new(name="UVMap")
        for p in me.polygons:
            u, v = cell_uv(self.cols[min(p.material_index, len(self.cols) - 1)])
            for li in p.loop_indices:
                uv.data[li].uv = (u, v)
            p.material_index = 0
            p.use_smooth = False
        me.materials.append(palette_mat)
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


# --- Piece recipes (all dimensions in studs) -------------------------------------------------

def build_gear_cluster():
    p = Piece("GearCluster")
    p.box((8.8, 3.6, 0.7), (0, 0, 0.35), col="char", bevel=0.08)
    p.box((7.8, 2.8, 0.3), (0, 0, 0.82), col="slate", bevel=0.05)
    p.box((1.6, 2.2, 1.5), (-1.2, 0.2, 1.45), col="plum", bevel=0.06)
    p.rivets([(x, y, 1.0) for x in (-3.6, -1.2, 1.2, 3.6) for y in (-1.1, 1.1)])
    p.cog(3.4, 0.75, 12, (-1.1, 0.0, 2.1), (78, 8, -10), rim="slate", tooth="gold", hub="char", clip_z=0.0)
    p.cog(2.1, 0.65, 10, (2.4, -0.35, 1.95), (84, -12, 14), rim="honey", tooth="gold", hub="char", clip_z=0.0)
    p.cog(1.25, 0.55, 8, (-3.1, -0.65, 3.45), (80, 14, -8), rim="crust", tooth="honey", hub="slate")
    p.cyl(0.45, 0.52, 2.4, (2.4, -0.35, 1.95), (84, -12, 14), col="thimble", segs=8)
    return p


def build_buried_cog():
    p = Piece("BuriedCog")
    p.box((6.4, 2.6, 0.55), (0, 0, 0.275), col="slate", bevel=0.08)
    p.box((5.6, 1.8, 0.35), (0, 0, 0.65), col="char", bevel=0.05)
    p.rivets([(x, y, 0.84) for x in (-2.4, 0.0, 2.4) for y in (-0.7, 0.7)], col="gold")
    p.cog(3.1, 0.8, 12, (0, 0, 1.45), (72, 6, 8), rim="honey", tooth="gold", hub="char", spokes=5, clip_z=0.0)
    return p


def build_steam_pipe_run():
    p = Piece("SteamPipeRun")
    p.cyl(0.62, 0.62, 11.4, (0, 0.1, 1.35), (0, 90, 0), col="slate", segs=12)
    p.cyl(0.36, 0.36, 11.0, (0, -0.55, 2.35), (0, 90, 0), col="honey", segs=10)
    for x in (-4.8, -1.6, 1.6, 4.8):
        p.cyl(0.82, 0.82, 0.36, (x, 0.1, 1.35), (0, 90, 0), col="char", segs=12)
        p.cyl(0.50, 0.50, 0.28, (x, -0.55, 2.35), (0, 90, 0), col="gold", segs=10)
    for x in (-4.2, 0.0, 4.2):
        p.box((0.75, 2.4, 0.35), (x, -0.1, 0.175), col="stone", bevel=0.04)
        p.box((0.55, 1.4, 1.35), (x, 0.1, 0.9), col="char")
        p.rivets([(x, -1.0, 0.38), (x, 0.8, 0.38)])
    # Vertical steam vent stack + flared brass cowl + pressure gauge
    p.cyl(0.72, 0.65, 4.4, (4.3, 0.1, 3.55), col="char", segs=12)
    p.cyl(0.65, 1.05, 0.9, (4.3, 0.1, 6.1), col="gold", segs=12)
    p.cyl(0.78, 0.78, 0.2, (4.3, 0.1, 6.5), col="void", segs=12)
    p.cyl(0.86, 0.86, 0.28, (4.3, 0.1, 4.6), col="crust", segs=12)
    p.cyl(0.55, 0.55, 0.3, (4.3, -0.78, 3.6), (90, 0, 0), col="thimble", segs=10)
    p.cyl(0.42, 0.42, 0.34, (4.3, -0.80, 3.6), (90, 0, 0), col="cream", segs=10)
    p.box((0.08, 0.08, 0.32), (4.35, -0.98, 3.66), (0, 28, 0), col="red")
    return p


def build_catwalk_railing():
    p = Piece("CatwalkRailing")
    for y in (-1.45, 1.45):
        p.box((10.0, 0.36, 0.75), (0, y, 0.375), col="char", bevel=0.04)
        p.rivets([(x, y + (0.2 if y > 0 else -0.2), 0.38) for x in (-4.2, -2.1, 0, 2.1, 4.2)],
                 r=0.11, h=0.12, rot=(90, 0, 0))
    for i in range(8):
        p.box((1.05, 2.75, 0.26), (-4.375 + i * 1.25, 0, 0.62), col="slate" if i % 2 == 0 else "stone")
    for x in (-4.6, 0.0, 4.6):
        p.box((0.38, 0.38, 3.85), (x, -1.45, 2.35), col="char", bevel=0.04)
        p.cyl(0.28, 0.28, 0.38, (x, -1.45, 4.38), col="gold", segs=8)
    for z in (2.35, 3.95):
        p.cyl(0.16, 0.16, 10.0, (0, -1.45, z), (0, 90, 0), col="honey", segs=8)
    for s in (-1, 1):
        p.box((4.4, 0.14, 0.2), (s * 2.3, -1.45, 1.55), (0, s * 20, 0), col="slate")
    p.box((2.1, 0.22, 1.25), (0, -1.45, 3.15), col="plum", bevel=0.04)
    p.box((1.7, 0.26, 0.85), (0, -1.45, 3.15), col="gold")
    return p


def build_bolted_crate():
    p = Piece("BoltedCrate")
    p.box((3.2, 3.2, 3.0), (-0.3, 0, 1.5), col="crust", bevel=0.06)
    p.box((2.6, 3.3, 2.4), (-0.3, 0, 1.5), col="slate")
    p.box((3.3, 2.6, 2.4), (-0.3, 0, 1.5), col="slate")
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box((0.46, 0.46, 3.16), (-0.3 + sx * 1.48, sy * 1.48, 1.52), col="char", bevel=0.04)
            p.rivets([(-0.3 + sx * 1.52, sy * 1.52, 3.14)], r=0.12, h=0.12, col="gold")
    for z in (0.22, 2.86):
        p.box((3.42, 3.42, 0.34), (-0.3, 0, z), col="char", bevel=0.04)
    p.box((3.2, 0.22, 0.34), (-0.3, -1.72, 1.5), (0, 36, 0), col="honey")
    p.box((0.6, 0.32, 0.5), (-0.3, -1.76, 2.75), col="gold", bevel=0.03)
    p.cog(1.05, 0.32, 8, (1.82, -0.2, 1.05), (76, -18, 80), rim="honey", tooth="gold", hub="char", clip_z=0.0)
    return p


def build_floor_clutter_plate():
    p = Piece("FloorClutterPlate")
    p.box((4.4, 3.6, 0.24), (-0.4, 0.2, 0.12), (0, 0, 8), col="slate", bevel=0.04)
    p.box((3.2, 2.8, 0.24), (1.1, -0.7, 0.26), (0, 0, -14), col="stone", bevel=0.04)
    p.box((0.35, 3.5, 0.1), (-0.4, 0.2, 0.28), (0, 0, 8), col="honey")
    p.rivets([(-2.1, 1.4, 0.28), (1.1, 1.8, 0.28), (-2.3, -1.0, 0.28),
              (2.3, 0.2, 0.42), (0.0, -1.6, 0.42), (2.1, -1.8, 0.42)], r=0.13, h=0.12)
    p.cog(1.2, 0.34, 8, (-0.8, -0.4, 0.42), (0, 0, 15), rim="gold", tooth="honey", hub="char")
    p.cog(0.82, 0.28, 8, (1.35, 0.85, 0.78), (58, 18, -25), rim="slate", tooth="gold", hub="char", clip_z=0.0)
    for bx, by in ((-1.9, -1.8), (0.5, 1.9), (2.4, -0.7)):
        p.cyl(0.18, 0.18, 0.24, (bx, by, 0.12), col="thimble", segs=6)
    return p


def build_fortress_parapet():
    p = Piece("FortressParapet")
    p.box((16.0, 3.8, 1.3), (0, 0, 0.65), col="char", bevel=0.08)
    p.box((15.4, 2.8, 5.4), (0, 0.1, 3.95), col="slate", bevel=0.06)
    for x in (-4.8, 0.0, 4.8):
        p.box((4.2, 0.35, 3.8), (x, -1.35, 3.9), col="stone" if x == 0 else "slate", bevel=0.05)
        p.rivets([(x + dx, -1.56, z) for dx in (-1.7, 1.7) for z in (2.4, 5.4)], r=0.15, h=0.14, rot=(90, 0, 0))
    # 3 crenellated merlons with brass caps
    for x in (-5.4, 0.0, 5.4):
        p.box((3.8, 3.0, 2.4), (x, 0.1, 7.8), col="char", bevel=0.06)
        p.box((4.1, 3.25, 0.42), (x, 0.1, 9.15), col="honey", bevel=0.05)
    p.box((15.8, 3.1, 0.42), (0, 0.1, 6.65), col="gold", bevel=0.05)
    # 2 buttress piers with royal plum/gold crests + centre cog medallion
    for x in (-7.2, 7.2):
        p.box((1.6, 3.7, 6.6), (x, -0.1, 3.5), col="char", bevel=0.06)
        p.box((1.1, 0.3, 2.2), (x, -1.96, 4.1), col="plum", bevel=0.04)
        p.box((0.7, 0.34, 1.5), (x, -2.0, 4.1), col="gold")
    p.cog(1.35, 0.36, 10, (0, -1.62, 3.95), (90, 0, 0), rim="gold", tooth="honey", hub="plum")
    return p


RECIPES = [
    build_gear_cluster, build_buried_cog, build_steam_pipe_run,
    build_catwalk_railing, build_bolted_crate, build_floor_clutter_plate,
    build_fortress_parapet,
]


def make_palette_mat(png_path):
    img = write_palette_png(png_path)
    img.pack()
    m = bpy.data.materials.new("Palette")
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.58
    bsdf.inputs["Metallic"].default_value = 0.18
    tex = m.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image, tex.interpolation = img, "Closest"
    m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return m


def write_stub(out_dir, name, ob):
    xs, ys, zs = zip(*[(ob.matrix_world @ v.co)[:] for v in ob.data.vertices])
    size = [round((max(xs) - min(xs)) / STUD, 3), round((max(zs) - min(zs)) / STUD, 3),
            round((max(ys) - min(ys)) / STUD, 3)]
    pos = [round((max(xs) + min(xs)) / (2 * STUD), 3), round((max(zs) + min(zs)) / (2 * STUD), 3),
           round(-(max(ys) + min(ys)) / (2 * STUD), 3)]
    stub = (
        '{\n  "className": "Model",\n  "children": [\n    {\n'
        f'      "name": "{name}",\n      "className": "MeshPart",\n      "properties": {{\n'
        '        "MeshId": "",\n        "TextureID": "",\n'
        f'        "Size": {json.dumps(size)},\n'
        f'        "CFrame": {{ "CFrame": {{ "position": {json.dumps(pos)}, '
        '"orientation": [[1, 0, 0], [0, 1, 0], [0, 0, 1]] } },\n'
        '        "Anchored": true,\n        "CanCollide": false,\n        "CanQuery": false,\n'
        '        "CanTouch": false,\n        "CollisionFidelity": "Box"\n      }\n    }\n  ]\n}\n'
    )
    with open(os.path.join(out_dir, f"{name}.model.json"), "w") as f:
        f.write(stub)
    return size, pos


def render_object(ob, out_png):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device, scene.cycles.samples = "CPU", 24
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 960, 720
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("Sky")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.28, 0.48, 0.85, 1.0)
    bg.inputs["Strength"].default_value = 0.75
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.rotation_euler = 3.0, (math.radians(48), 0, math.radians(32))
    scene.collection.objects.link(sun)
    xs, ys, zs = zip(*[(ob.matrix_world @ v.co)[:] for v in ob.data.vertices])
    ctr = Vector(((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, (min(zs) + max(zs)) / 2))
    span = max(max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs))
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.lens = 45
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.location = ctr + Vector((span * 1.15, -span * 1.55, span * 0.9))
    cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    out_dir = os.path.abspath(args[0])
    render_dir = os.path.abspath(args[args.index("--renders") + 1]) if "--renders" in args else None
    os.makedirs(out_dir, exist_ok=True)
    if render_dir:
        os.makedirs(render_dir, exist_ok=True)
    tmp_pal = os.path.join("/tmp", "raid_dressing_palette.png")
    stats = {}
    for fn in RECIPES:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.preferences.filepaths.save_version = 0
        bpy.context.scene.unit_settings.system = "METRIC"
        bpy.context.scene.unit_settings.scale_length = 1.0
        p = fn()
        ob = p.finish(make_palette_mat(tmp_pal))
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out_dir, f"{p.name}.blend"))
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.export_scene.fbx(
            filepath=os.path.join(out_dir, f"{p.name}.fbx"), use_selection=True,
            object_types={"MESH"}, path_mode="COPY", embed_textures=True,
            apply_scale_options="FBX_SCALE_ALL", axis_forward="-Z", axis_up="Y",
        )
        size, pos = write_stub(out_dir, p.name, ob)
        tris = len(ob.data.polygons)
        stats[p.name] = {"tris": tris, "size_studs": size, "size_m": [round(s * STUD, 3) for s in size], "pos": pos}
        if render_dir:
            render_object(ob, os.path.join(render_dir, f"{p.name}.png"))
    print("DRESSING_STATS:" + json.dumps(stats, indent=2))


if __name__ == "__main__":
    main()
