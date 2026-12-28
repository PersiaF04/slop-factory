# Critter kit (#1611 art): shared parts and the turnaround renders for every Kite Rush
# critter. A recipe (recipes/<pet_id>.py) is a `build(k)` function that places parts with this
# kit; run.py builds it, renders a turnaround and exports the game mesh (export.py).
import bpy, bmesh, math, os
from mathutils import Vector
from palette import HEX, srgb_to_linear


class Kit:
    """Builds a critter's parts under one root. Units are Blender metres, +Z up, face to -Y.
    A critter should stand about 2.5 m tall (it lands at ~4 studs in game)."""

    def __init__(self, name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.scene = bpy.context.scene
        self.root = bpy.data.objects.new(name, None)
        self.scene.collection.objects.link(self.root)
        self.mats = {}

    # -- materials ---------------------------------------------------------------------------
    def mat(self, name, rough=None, emit=0.0):
        key = (name, emit)
        if key in self.mats:
            return self.mats[key]
        m = bpy.data.materials.new(f"{name}{'_glow' if emit else ''}")
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*srgb_to_linear(HEX[name]), 1)
        b.inputs["Roughness"].default_value = rough if rough is not None else (0.15 if name == "ink" else 0.55)
        if emit:
            b.inputs["Emission Color"].default_value = (*srgb_to_linear(HEX[name]), 1)
            b.inputs["Emission Strength"].default_value = emit
        m["palette"] = name
        self.mats[key] = m
        return m

    def _finish(self, o, name, colour, smooth=True, emit=0.0):
        o.name = name
        o.data.materials.append(self.mat(colour, emit=emit))
        if smooth:
            for p in o.data.polygons:
                p.use_smooth = True
        o.parent = self.root
        return o

    # -- primitives --------------------------------------------------------------------------
    def ball(self, name, loc, r, colour, scale=(1, 1, 1), rot=(0, 0, 0), sub=4, emit=0.0):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=loc)
        o = bpy.context.active_object
        o.scale = scale
        o.rotation_euler = [math.radians(a) for a in rot]
        return self._finish(o, name, colour, emit=emit)

    def cone(self, name, loc, r1, r2, depth, colour, rot=(0, 0, 0), verts=24, scale=(1, 1, 1)):
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc)
        o = bpy.context.active_object
        o.rotation_euler = [math.radians(a) for a in rot]
        o.scale = scale
        return self._finish(o, name, colour)

    def cyl(self, name, loc, r, depth, colour, rot=(0, 0, 0), verts=24, scale=(1, 1, 1)):
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc)
        o = bpy.context.active_object
        o.rotation_euler = [math.radians(a) for a in rot]
        o.scale = scale
        return self._finish(o, name, colour)

    def ring(self, name, loc, major, minor, colour, rot=(0, 0, 0), scale=(1, 1, 1)):
        bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, location=loc,
                                         major_segments=40, minor_segments=12)
        o = bpy.context.active_object
        o.rotation_euler = [math.radians(a) for a in rot]
        o.scale = scale
        return self._finish(o, name, colour)

    def tube(self, name, points, radius, colour, taper=True):
        """A smooth tube along points (tails, antennae, whiskers, noodles)."""
        cu = bpy.data.curves.new(name, "CURVE")
        cu.dimensions = "3D"
        cu.bevel_depth = radius
        cu.bevel_resolution = 4
        cu.use_fill_caps = True
        sp = cu.splines.new("NURBS")
        sp.points.add(len(points) - 1)
        for i, (p, c) in enumerate(zip(sp.points, points)):
            w = 1 - 0.75 * i / max(1, len(points) - 1) if taper else 1
            p.co = (*c, 1)
            p.radius = w
        sp.use_endpoint_u = True
        sp.order_u = min(4, len(points))
        o = bpy.data.objects.new(name, cu)
        self.scene.collection.objects.link(o)
        o.data.materials.append(self.mat(colour))
        o.parent = self.root
        return o

    # -- composite parts ---------------------------------------------------------------------
    def eyes(self, x, y, z, r=0.17, colour="ink", squash=(0.9, 0.55, 1.15), shine=True):
        """A pair of glossy eyes at +-x; y is the face plane (negative = front)."""
        for s, side in ((1, "R"), (-1, "L")):
            self.ball(f"Eye{side}", (x * s, y, z), r, colour, squash)
            if shine:
                self.ball(f"EyeShine{side}", (x * s - 0.05 * s, y - r * 0.55, z + r * 0.45), r * 0.32, "white")
                self.ball(f"EyeShine2{side}", (x * s + 0.04 * s, y - r * 0.6, z - r * 0.4), r * 0.16, "white")

    def cheeks(self, x, y, z, r=0.1, colour="pink"):
        for s, side in ((1, "R"), (-1, "L")):
            self.ball(f"Cheek{side}", (x * s, y, z), r, colour, (1.2, 0.4, 0.8))

    def smile(self, loc, size=0.08, colour="ink"):
        bpy.ops.mesh.primitive_torus_add(major_radius=size, minor_radius=size * 0.28, location=loc,
                                         rotation=(math.radians(90), 0, 0))
        o = bpy.context.active_object
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y > 0.01], context="VERTS")
        bm.to_mesh(o.data)
        bm.free()
        return self._finish(o, "Smile", colour)

    def pair(self, fn, name, x, *args, **kw):
        """Mirror a part across X: fn(name, (x,y,z), ...) is called for +x and -x, with any
        'rot' kwarg's Y and Z angles negated on the left."""
        loc = args[0]
        out = []
        for s, side in ((1, "R"), (-1, "L")):
            k2 = dict(kw)
            if "rot" in k2:
                rx, ry, rz = k2["rot"]
                k2["rot"] = (rx, ry * s, rz * s)
            out.append(fn(f"{name}{side}", (loc[0] * s, loc[1], loc[2]), *args[1:], **k2))
        return out

    # -- stage -------------------------------------------------------------------------------
    def stage(self, sky="sky", ground="leaf"):
        world = bpy.data.worlds.new("Sky")
        self.scene.world = world
        world.use_nodes = True
        bg = world.node_tree.nodes["Background"]
        bg.inputs["Color"].default_value = (*srgb_to_linear("6FB8FF"), 1)
        bg.inputs["Strength"].default_value = 0.55
        bpy.ops.mesh.primitive_circle_add(vertices=64, radius=4, fill_type="NGON", location=(0, 0, 0))
        g = bpy.context.active_object
        g.name = "Ground"
        gm = bpy.data.materials.new("GroundMat")
        gm.use_nodes = True
        gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*srgb_to_linear("9FD8A8"), 1)
        g.data.materials.append(gm)
        for name, loc, e, col, size in (("Key", (3, -4, 5), 430, "FFF4E0", 4), ("Rim", (-3, 3.5, 3.5), 600, "B8DCFF", 3),
                                         ("Fill", (-4, -3, 1.5), 200, "FFFFFF", 4)):
            d = bpy.data.lights.new(name, "AREA")
            d.energy, d.size = e, size
            d.color = srgb_to_linear(col)
            o = bpy.data.objects.new(name, d)
            o.location = loc
            o.rotation_euler = (Vector((0, 0, 1)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
            self.scene.collection.objects.link(o)
        r = self.scene.render
        # CRITTER_ENGINE=CYCLES renders on the CPU, for machines with no GPU (cloud lanes).
        r.engine = os.environ.get("CRITTER_ENGINE", "BLENDER_EEVEE")
        if r.engine == "CYCLES":
            self.scene.cycles.device = "CPU"
            self.scene.cycles.samples = 24
            self.scene.cycles.use_denoising = True
        r.resolution_x = r.resolution_y = 900
        self.scene.view_settings.view_transform = "Standard"

    def render_turnaround(self, out_dir, height=2.5):
        cam_data = bpy.data.cameras.new("Cam")
        cam_data.lens = 70
        cam = bpy.data.objects.new("Cam", cam_data)
        self.scene.collection.objects.link(cam)
        self.scene.camera = cam
        target = Vector((0, 0, height * 0.46))
        dist = 3.4 * height
        paths = []
        for name, az, el in (("front", 0, 6), ("side", 90, 6), ("back", 180, 10), ("hero", -30, 14)):
            a, e = math.radians(az), math.radians(el)
            cam.location = target + Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * dist
            cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
            self.scene.render.filepath = os.path.join(out_dir, f"{name}.png")
            bpy.ops.render.render(write_still=True)
            paths.append(self.scene.render.filepath)
        return paths
