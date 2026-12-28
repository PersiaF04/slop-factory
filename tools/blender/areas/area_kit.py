# Area kit (#1756 AR0): minigame arenas built in Blender from the critter kit's primitives and
# its shared 64-colour palette, so arenas and critters share one uploaded texture. A piece
# recipe (recipes/<area>/<piece>.py) is `build(k)` plus KIND (hero, kit, prop or scatter); run.py
# exports each piece as its own MeshPart so repeated pieces instance in Studio. Units: 1 Blender
# unit is meant as 1 stud, +Z up, a piece's front faces -Y, its footprint centred on the origin.
import math, os, random, sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "critters"))
import bpy, bmesh  # noqa: E402
from mathutils import Vector  # noqa: E402
from kit import Kit  # noqa: E402

# Triangle budgets per piece kind (phone-first; see the #1756 area plan).
BUDGETS = {"hero": 8000, "kit": 1500, "prop": 400, "scatter": 150}


class AreaKit(Kit):
    def rock(self, name, loc, size, colour="stone", seed=1, sub=2):
        """A faceted low-poly rock: an ico sphere with seeded jitter, flattened at the base."""
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1, location=loc)
        o = bpy.context.active_object
        rnd = random.Random(seed)
        for v in o.data.vertices:
            v.co *= 0.8 + 0.4 * rnd.random()
            v.co.z = max(v.co.z, -0.35)
        o.scale = (size, size * (0.8 + 0.3 * rnd.random()), size * 0.7)
        return self._finish(o, name, colour, smooth=False)

    def slab(self, name, loc, w, d, h, colour, bevel=0.15, rot=0):
        """A bevelled block: path channels, pads, terrace steps, platforms."""
        bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=(0, 0, math.radians(rot)))
        o = bpy.context.active_object
        o.scale = (w, d, h)
        bpy.ops.object.transform_apply(scale=True)
        if bevel:
            m = o.modifiers.new("bev", "BEVEL")
            m.width, m.segments = bevel, 2
        return self._finish(o, name, colour, smooth=False)

    def pad(self, name, loc, r, h, colour, rim="ink", verts=24):
        """A round build or landing pad with a thin ink rim."""
        self.cyl(name + "Rim", (loc[0], loc[1], loc[2] - 0.02), r + 0.12, h, rim, verts=verts)
        return self.cyl(name, loc, r, h + 0.04, colour, verts=verts)

    def rail(self, name, points, radius, colour):
        """A rope, thread or handrail along a curve (the critter tube, untapered)."""
        return self.tube(name, points, radius, colour, taper=False)

    def arch(self, name, loc, span, height, thick, colour, rot=0):
        """A half-ring arch over a path, `span` wide, standing on the ground plane."""
        o = self.ring(name, (loc[0], loc[1], loc[2]), span / 2, thick, colour, rot=(90, 0, rot),
                      scale=(1, 1, height / (span / 2)))
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y < -thick * 0.5], context="VERTS")
        bm.to_mesh(o.data)
        bm.free()
        return o

    def cloud_puff(self, name, loc, size, colour="white", seed=1, lumps=5):
        """A cartoon cloud: a few squashed balls in a seeded cluster."""
        rnd = random.Random(seed)
        for i in range(lumps):
            a = 2 * math.pi * i / lumps
            r = size * (0.45 + 0.25 * rnd.random())
            self.ball(f"{name}{i}", (loc[0] + math.cos(a) * size * 0.6, loc[1] + math.sin(a) * size * 0.3,
                                     loc[2] + rnd.random() * size * 0.2), r, colour, (1, 0.8, 0.6), sub=2)

    def patch(self, name, loc, w, d, colour, seam="ink", rot=0, h=0.2):
        """A patchwork cloth tile: a soft slab with stitched ink seams along two edges."""
        self.slab(name, loc, w, d, h, colour, bevel=0.06, rot=rot)
        c, s = math.cos(math.radians(rot)), math.sin(math.radians(rot))
        for i, (dx, dy, lw, ld) in enumerate(((0, d / 2, w, 0.06), (w / 2, 0, 0.06, d))):
            x, y = loc[0] + dx * c - dy * s, loc[1] + dx * s + dy * c
            self.slab(f"{name}Seam{i}", (x, y, loc[2] + h / 2), lw, ld, 0.04, seam, bevel=0, rot=rot)

    def scatter(self, name, n, radius, make, seed=1):
        """Calls make(k, name_i, (x, y), rnd) for n seeded spots inside `radius`."""
        rnd = random.Random(seed)
        for i in range(n):
            a, r = rnd.random() * 2 * math.pi, radius * math.sqrt(rnd.random())
            make(self, f"{name}{i}", (math.cos(a) * r, math.sin(a) * r), rnd)

    def render_piece(self, out_dir, size):
        """One 3/4 view of the piece, framed to its size (in units), under a sun scaled for it."""
        sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
        sun.data.energy, sun.rotation_euler = 2.0, (math.radians(50), 0, math.radians(30))
        self.scene.collection.objects.link(sun)
        cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
        self.scene.collection.objects.link(cam)
        d = max(size) * 1.6 + 2
        cam.location = Vector((d * 0.75, -d, d * 0.7))
        cam.rotation_euler = (Vector((0, 0, size[1] * 0.3)) - cam.location).to_track_quat("-Z", "Y").to_euler()
        self.scene.camera = cam
        self.scene.render.filepath = os.path.join(out_dir, "piece.png")
        bpy.ops.render.render(write_still=True)
