"""Builds the Roadster motorbike (WP2.8) in Blender and exports it as one .glb.

Run from the repo root:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup \
        --python source_art/vehicles/build_roadster.py

Outputs:
    vehicles/roadster/roadster_parts.glb    game model parts (tools/build_roadster.gd puts them
                                             on the bike's moving nodes)
    source_art/vehicles/roadster.blend       editable source (Git LFS)

A classic standard roadster in the style of the bike references (docs/new_references/bikes):
faceted low-poly shapes, a two-tone teardrop tank (teal over cream), brown leather bench,
black cradle frame, a parallel-twin engine with finned cylinders and chrome covers, twin
chrome mufflers, a round chrome headlamp, upright bars with round mirrors, cast 5-spoke
wheels with discs. Our own design, fictional (no brand). Flat colours from the shared
palette materials (named pal_*; Godot swaps in shared/materials/pal_<name>.tres).

It fits the hero bike's physics frame exactly (vehicles/bike/bike.tscn), so the rider's
seat, grips, pegs and IK markers stay the same: wheelbase 1.4 m, axles 0.32 m up at rest,
steering axis raked 20 deg about (0, 0.62, -0.60), swingarm pivot (0, 0.38, 0.14) at 6 deg
with the rear axle 0.56 m along it, grips at (+-0.32, 0.98, -0.50).

Geometry is written in Godot coordinates (Y up, front -Z, metres), each part in its own
pivot's frame, then turned into Blender's (Z up) on output; the glTF exporter turns it back.
Parts (object names = what the Godot builder looks for):
    body          frame, engine, exhaust, tank, seat, side covers, rear fender, plate
    steer         fork tubes, clamps, bars, grips, levers, mirrors, headlamp shell, gauges
    slider_l/r    fork lower legs (axle 0.15 m below the origin); the left one carries
                  the front fender and the brake caliper
    wheel_front, wheel_rear   tyre, rim, spokes, hub, disc (rear: sprocket)
    swingarm      arms, pivot tube, chain and guard
    lamps         Headlight, IndicatorFL/FR (children of steer), Tail, IndicatorRL/RR
                  (children of body): VehicleLights finds them by name.
Budget (docs/BUDGETS.md): motorbike up to 6k triangles.
"""

import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_GLB = os.path.join(REPO, "vehicles", "roadster", "roadster_parts.glb")
BLEND_PATH = os.path.join(REPO, "source_art", "vehicles", "roadster.blend")

# Preview colours only; Godot uses shared/materials/pal_<name>.tres by material name.
PALETTE = {
    "pal_paint_teal": "2BA39A", "pal_paint_cream": "E8DCC0", "pal_paint_black": "1E1F24",
    "pal_chrome": "D8DCE2", "pal_metal": "B8BCC8", "pal_rubber": "2A2A2E",
    "pal_leather_brown": "6A4630", "pal_glass": "2E3A4A",
    "pal_lamp_head_off": "DBE0E6", "pal_lamp_tail": "9E0F0D", "pal_lamp_indicator_off": "C76B14",
}

RAKE = math.radians(20.0)
STEER_PIVOT = Matrix.Translation((0.0, 0.62, -0.60)) @ Matrix.Rotation(RAKE, 4, "X")
SWINGARM_PIVOT = Matrix.Translation((0.0, 0.38, 0.14)) @ Matrix.Rotation(math.radians(6.0), 4, "X")
SLIDER_Y = -0.18  # slider origin below the steering pivot at rest (the game moves it)
AXLE_Y = 0.32
WHEELBASE_HALF = 0.70
# Level forward and world up, seen in the raked steering frame.
FWD = Vector((0.0, -math.sin(RAKE), -math.cos(RAKE)))
UP_LEVEL = Vector((0.0, math.cos(RAKE), -math.sin(RAKE)))
# Godot (x, y, z) -> Blender (x, -z, y)
G2B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


# ---------------------------------------------------------------- mesh building

class Part:
    """One mesh being built in its pivot's frame (Godot coordinates)."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.mats = []

    def mat(self, name):
        if name not in self.mats:
            self.mats.append(name)
        return self.mats.index(name)

    def add(self, verts, faces, mat):
        index = self.mat(mat)
        vs = [self.bm.verts.new(v) for v in verts]
        for f in faces:
            face = self.bm.faces.new([vs[i] for i in f])
            face.material_index = index

    def add_bm(self, src, mat, matrix=None):
        index = self.mat(mat)
        if matrix is not None:
            src.transform(matrix)
        mapping = {v: self.bm.verts.new(v.co) for v in src.verts}
        for f in src.faces:
            face = self.bm.faces.new([mapping[v] for v in f.verts])
            face.material_index = index
        src.free()


def perpendiculars(axis):
    axis = axis.normalized()
    helper = Vector((1, 0, 0)) if abs(axis.x) < 0.9 else Vector((0, 1, 0))
    u = axis.cross(helper).normalized()
    v = axis.cross(u).normalized()
    return u, v


def rings_mesh(rings, closed_loop=False, cap=True):
    """Quads between rings of equal point count; caps at both ends (or the last ring joins
    the first when closed_loop, e.g. a lathed tyre profile)."""
    n = len(rings[0])
    verts = [p for ring in rings for p in ring]
    faces = []
    count = len(rings) if closed_loop else len(rings) - 1
    for i in range(count):
        a = i * n
        b = ((i + 1) % len(rings)) * n
        for k in range(n):
            k2 = (k + 1) % n
            faces.append([a + k, a + k2, b + k2, b + k])
    if cap and not closed_loop:
        faces.append(list(range(n))[::-1])
        faces.append([len(verts) - n + k for k in range(n)])
    return verts, faces


def axial(part, center, axis, rings, n, mat, closed_loop=False, phase=0.0):
    """Lathe: rings (offset along axis, radius) around `axis` through `center`."""
    center = Vector(center)
    axis = Vector(axis).normalized()
    u, v = perpendiculars(axis)
    out = []
    for t, r in rings:
        c = center + axis * t
        out.append([c + (u * math.cos(phase + 2 * math.pi * k / n) + v * math.sin(phase + 2 * math.pi * k / n)) * r
                    for k in range(n)])
    part.add(*rings_mesh(out, closed_loop=closed_loop), mat)


def tube(part, points, radius, mat, n=6, radii=None):
    """A bent tube through points (rings follow the path without twisting)."""
    pts = [Vector(p) for p in points]
    tangents = []
    for i in range(len(pts)):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, len(pts) - 1)]
        tangents.append((b - a).normalized())
    u, _ = perpendiculars(tangents[0])
    rings = []
    for i, p in enumerate(pts):
        t = tangents[i]
        u = (u - t * u.dot(t)).normalized()
        v = t.cross(u).normalized()
        r = radii[i] if radii else radius
        rings.append([p + (u * math.cos(2 * math.pi * k / n) + v * math.sin(2 * math.pi * k / n)) * r for k in range(n)])
    part.add(*rings_mesh(rings), mat)


def box(part, center, size, mat, chamfer=0.0, rot=None):
    """A box with chamfered edges, rotated by `rot` (3x3) about its centre."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bm.transform(Matrix.Diagonal((size[0], size[1], size[2], 1.0)))
    if chamfer > 0.0 and min(size) >= 0.04:  # small parts stay plain boxes (12 triangles)
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(chamfer, min(size) * 0.45), segments=1,
                        affect="EDGES", profile=0.5)
    m = Matrix.Translation(center) @ (rot.to_4x4() if rot is not None else Matrix.Identity(4))
    part.add_bm(bm, mat, m)


def loft_sections(part, sections, mat_fn):
    """Lofts cross-sections (lists of points) into one closed shell; mat_fn(i, k) picks each
    quad's material (i = -1 and len(sections) for the end caps)."""
    n = len(sections[0])
    vs = [part.bm.verts.new(v) for sec in sections for v in sec]
    for i in range(len(sections) - 1):
        for k in range(n):
            k2 = (k + 1) % n
            f = part.bm.faces.new([vs[i * n + k], vs[i * n + k2], vs[(i + 1) * n + k2], vs[(i + 1) * n + k]])
            f.material_index = part.mat(mat_fn(i, k))
    f = part.bm.faces.new([vs[k] for k in range(n)][::-1])
    f.material_index = part.mat(mat_fn(-1, 0))
    last = (len(sections) - 1) * n
    f = part.bm.faces.new([vs[last + k] for k in range(n)])
    f.material_index = part.mat(mat_fn(len(sections), 0))


def round_section(z, yc, w, h, n=10, power=0.55, flat_bottom=0.0):
    pts = []
    for k in range(n):
        a = 2 * math.pi * (k + 0.5) / n
        c, s = math.cos(a), math.sin(a)
        x = w * 0.5 * math.copysign(abs(c) ** power, c)
        y = h * 0.5 * math.copysign(abs(s) ** power, s)
        if s < 0.0:
            y *= 1.0 - flat_bottom
        pts.append(Vector((x, yc + y, z)))
    return pts


def arc_strip(part, center, radius, angles, plane_dirs, half_width, mat, thickness=0.012, skirt=0.028):
    """A fender: a U-section strip swept along an arc. plane_dirs(phi) gives the outward
    unit direction for angle phi; the strip lies across x."""
    profile = [(-half_width, -skirt), (-half_width, 0.0), (-half_width * 0.72, thickness),
               (half_width * 0.72, thickness), (half_width, 0.0), (half_width, -skirt),
               (half_width - 0.008, -skirt), (half_width - 0.008, -0.004), (half_width * 0.68, thickness - 0.007),
               (-half_width * 0.68, thickness - 0.007), (-half_width + 0.008, -0.004), (-half_width + 0.008, -skirt)]
    rings = []
    for phi in angles:
        out = plane_dirs(phi)
        base = Vector(center) + out * radius
        rings.append([base + Vector((x, 0, 0)) + out * r for x, r in profile])
    part.add(*rings_mesh(rings), mat)


def rot_x(deg):
    return Matrix.Rotation(math.radians(deg), 3, "X")


def finish(part, world_matrix, parent=None):
    """Writes the part as a Blender object placed at its pivot (Godot matrix)."""
    bm = part.bm
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.transform(G2B)
    me = bpy.data.meshes.new(part.name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = False
    for name in part.mats:
        me.materials.append(material(name))
    obj = bpy.data.objects.new(part.name, me)
    bpy.context.scene.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    obj.matrix_world = G2B @ world_matrix @ G2B.inverted()
    return obj


def material(name):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
        hexv = PALETTE[name]
        rgb = [int(hexv[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
        mat.diffuse_color = (*[c ** 2.2 for c in rgb], 1.0)
        bsdf = mat.node_tree.nodes.get("Principled BSDF") if mat.node_tree else None
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (*[c ** 2.2 for c in rgb], 1.0)
    return mat


# ---------------------------------------------------------------- body

def build_body():
    p = Part("body")
    black, chrome, metal = "pal_paint_black", "pal_chrome", "pal_metal"
    # Frame: steering head, backbone, double cradle, seat loop, rear struts.
    axis = Vector((0.0, math.cos(RAKE), math.sin(RAKE)))
    head = Vector((0.0, 0.62, -0.60))
    tube(p, [head - axis * 0.05, head + axis * 0.21], 0.034, black)
    tube(p, [(0, 0.80, -0.54), (0, 0.80, -0.30), (0, 0.765, 0.06)], 0.026, black)
    for s in (-1, 1):
        tube(p, [(0.03 * s, 0.59, -0.60), (0.06 * s, 0.46, -0.34), (0.07 * s, 0.26, -0.27),
                 (0.07 * s, 0.155, -0.13), (0.07 * s, 0.145, 0.06), (0.075 * s, 0.36, 0.15),
                 (0.085 * s, 0.62, 0.13), (0.09 * s, 0.735, 0.09)], 0.019, black)
        tube(p, [(0.075 * s, 0.40, 0.17), (0.10 * s, 0.762, 0.43)], 0.017, black)
        box(p, (0.08 * s, 0.38, 0.14), (0.022, 0.12, 0.11), black, 0.008)  # swingarm pivot plates
        box(p, (0.11 * s, 0.80, 0.42), (0.03, 0.045, 0.045), black, 0.006)  # shock top mount
    tube(p, [(-0.09, 0.735, 0.06), (-0.095, 0.752, 0.45), (-0.09, 0.77, 0.80), (-0.05, 0.775, 0.855),
             (0.05, 0.775, 0.855), (0.09, 0.77, 0.80), (0.095, 0.752, 0.45), (0.09, 0.735, 0.06)], 0.016, black)
    axial(p, (0, 0.38, 0.14), (1, 0, 0), [(-0.1, 0.03), (0.1, 0.03)], 8, chrome)  # pivot bolt

    # Engine: crankcase, finned twin cylinders tipped forward, head, covers, carbs.
    box(p, (0, 0.27, -0.02), (0.26, 0.18, 0.38), metal, 0.035)
    box(p, (0, 0.30, 0.20), (0.20, 0.16, 0.10), metal, 0.025)
    tilt = rot_x(-12.0)
    cyl_axis = tilt @ Vector((0, 1, 0))
    base = Vector((0, 0.36, -0.12))
    box(p, base + cyl_axis * 0.10, (0.21, 0.20, 0.12), black, 0.01, tilt)
    for i in range(6):
        box(p, base + cyl_axis * (0.025 + 0.032 * i), (0.27, 0.012, 0.17), metal, 0.004, tilt)
    box(p, base + cyl_axis * 0.225, (0.25, 0.06, 0.16), metal, 0.018, tilt)
    box(p, base + cyl_axis * 0.27, (0.20, 0.035, 0.11), chrome, 0.012, tilt)
    for s in (-1, 1):  # spark plug caps
        axial(p, base + cyl_axis * 0.20 + Vector((0.065 * s, 0, 0.09)), (0, 0.4, 1), [(-0.01, 0.012), (0.03, 0.012)], 6, black)
    axial(p, (0.135, 0.27, 0.06), (1, 0, 0), [(-0.02, 0.085), (0.0, 0.085), (0.012, 0.07), (0.02, 0.03)], 10, chrome)
    axial(p, (-0.135, 0.28, -0.08), (-1, 0, 0), [(-0.02, 0.075), (0.0, 0.075), (0.01, 0.062), (0.018, 0.025)], 10, chrome)
    box(p, (0, 0.52, 0.05), (0.22, 0.10, 0.14), black, 0.02)
    for s in (-1, 1):
        axial(p, (0.115 * s, 0.52, 0.05), (s, 0, 0), [(-0.01, 0.052), (0.015, 0.05), (0.022, 0.035)], 10, chrome)

    # Exhaust: a header each side curling under the engine into a chrome muffler.
    for s in (-1, 1):
        tube(p, [(0.06 * s, 0.55, -0.235), (0.07 * s, 0.50, -0.305), (0.09 * s, 0.38, -0.325),
                 (0.13 * s, 0.245, -0.265), (0.17 * s, 0.205, -0.12), (0.195 * s, 0.21, 0.10),
                 (0.20 * s, 0.215, 0.24)], 0.02, chrome)
        tube(p, [(0.20 * s, 0.215, 0.22), (0.20 * s, 0.225, 0.30), (0.20 * s, 0.27, 0.72), (0.20 * s, 0.278, 0.78)],
             0.05, chrome, n=10, radii=[0.03, 0.054, 0.054, 0.046])
        axial(p, (0.20 * s, 0.278, 0.78), (0, 0.02, 1), [(-0.004, 0.034), (0.006, 0.03)], 10, black)

    # Tank: a faceted teardrop, teal above and cream below, rubber knee pads, chrome cap.
    stations = [(-0.51, 0.86, 0.16, 0.12), (-0.46, 0.866, 0.27, 0.20), (-0.38, 0.868, 0.33, 0.225),
                (-0.26, 0.864, 0.35, 0.22), (-0.14, 0.855, 0.33, 0.20), (-0.04, 0.845, 0.28, 0.165),
                (0.03, 0.838, 0.20, 0.115), (0.055, 0.836, 0.13, 0.07)]
    n = 12
    sections = [round_section(z, yc, w, h, n, 0.7, 0.3) for z, yc, w, h in stations]
    # Cream on the facets facing down and the lower side facets (a classic two-tone band).
    lower = [math.sin(2 * math.pi * (k + 1) / n) < -0.05 for k in range(n)]
    loft_sections(p, sections, lambda i, k: "pal_paint_cream" if 0 <= i < len(sections) and lower[k] else "pal_paint_teal")
    for s in (-1, 1):
        box(p, (0.17 * s, 0.82, -0.19), (0.012, 0.05, 0.10), "pal_rubber", 0.004)
    axial(p, (0, 0.955, -0.30), (0, 1, 0.1), [(-0.01, 0.034), (0.012, 0.03)], 10, chrome)

    # Seat: brown leather bench on a black pan.
    seat = [(0.02, 0.80, 0.20, 0.07), (0.10, 0.805, 0.27, 0.09), (0.40, 0.81, 0.28, 0.085),
            (0.58, 0.815, 0.25, 0.08), (0.64, 0.815, 0.18, 0.055)]
    loft_sections(p, [round_section(z, yc, w, h, 10, 0.45, 0.5) for z, yc, w, h in seat], lambda i, k: "pal_leather_brown")
    box(p, (0, 0.765, 0.33), (0.23, 0.02, 0.60), black, 0.006)

    # Side covers with cream badges, battery box between.
    for s in (-1, 1):
        # Side cover: a rounded trapezoid filling the space under the seat.
        cover = [Vector((0.1 * s, 0.735, 0.07)), Vector((0.1 * s, 0.735, 0.33)), Vector((0.1 * s, 0.56, 0.29)),
                 Vector((0.1 * s, 0.53, 0.13))]
        inner = [v + Vector((-0.03 * s, 0, 0)) for v in cover]
        p.add(cover + inner, [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]],
              "pal_paint_teal")
        axial(p, (0.103 * s, 0.645, 0.20), (s, 0, 0), [(-0.003, 0.034), (0.004, 0.034)], 10, "pal_paint_cream")
    box(p, (0, 0.62, 0.22), (0.17, 0.14, 0.18), black, 0.01)

    # Rear fender (clears the tyre by 8 cm at rest), tail lamp housing, plate, indicator stalks.
    centre = Vector((0, AXLE_Y, WHEELBASE_HALF))
    arc_strip(p, centre, 0.40, [math.radians(a) for a in range(55, 131, 9)],
              lambda phi: Vector((0, math.sin(phi), -math.cos(phi))), 0.075, "pal_paint_teal")
    box(p, (0, 0.745, 0.888), (0.12, 0.062, 0.028), chrome, 0.008)
    box(p, (0, 0.715, 0.86), (0.03, 0.05, 0.06), black, 0.006)
    box(p, (0, 0.60, 0.962), (0.17, 0.10, 0.008), "pal_paint_cream", 0.002)
    box(p, (0, 0.60, 0.956), (0.18, 0.11, 0.006), black, 0.002)
    for s in (-1, 1):
        tube(p, [(0.03 * s, 0.74, 0.86), (0.10 * s, 0.74, 0.86)], 0.007, chrome, n=6)
        axial(p, (0.12 * s, 0.74, 0.86), (0, 0, 1), [(-0.035, 0.016), (-0.012, 0.024)], 6, chrome)

    # Foot controls: gear lever (left), brake pedal (right).
    tube(p, [(-0.12, 0.31, 0.07), (-0.16, 0.315, -0.02), (-0.175, 0.33, -0.09)], 0.008, chrome, n=6)
    tube(p, [(0.12, 0.30, 0.10), (0.16, 0.30, 0.0), (0.18, 0.31, -0.06)], 0.008, chrome, n=6)
    return p


# ---------------------------------------------------------------- steering

def build_steer():
    p = Part("steer")
    chrome, black, metal = "pal_chrome", "pal_paint_black", "pal_metal"
    for s in (-1, 1):
        axial(p, (0.08 * s, 0, 0), (0, 1, 0), [(-0.13, 0.021), (0.265, 0.021)], 8, chrome)
        axial(p, (0.035 * s, 0, 0), (0, 1, 0), [(0.235, 0.012), (0.30, 0.012)], 6, chrome)  # bar risers
    box(p, (0, -0.075, 0.0), (0.23, 0.035, 0.075), black, 0.012)
    box(p, (0, 0.228, 0.0), (0.23, 0.03, 0.08), metal, 0.012)
    axial(p, (0, 0.243, 0.0), (0, 1, 0), [(0.0, 0.018), (0.012, 0.015)], 6, chrome)
    # Upright bars: the grips sit where the hero bike's are (the rider's hands go there).
    bar = [(-0.39, 0.372, -0.029), (-0.25, 0.372, -0.029), (-0.17, 0.335, 0.0), (-0.08, 0.302, 0.01),
           (0.08, 0.302, 0.01), (0.17, 0.335, 0.0), (0.25, 0.372, -0.029), (0.39, 0.372, -0.029)]
    tube(p, bar, 0.011, chrome, n=6)
    for s in (-1, 1):
        axial(p, (0.26 * s, 0.372, -0.029), (s, 0, 0), [(0.0, 0.018), (0.125, 0.018)], 8, "pal_rubber")
        axial(p, (0.385 * s, 0.372, -0.029), (s, 0, 0), [(0.0, 0.016), (0.014, 0.016)], 8, chrome)
        box(p, (0.243 * s, 0.372, -0.029), (0.03, 0.035, 0.042), black, 0.008)  # switches
        box(p, (0.222 * s, 0.38, -0.055), (0.024, 0.02, 0.03), black, 0.005)  # lever perch
        tube(p, [(0.225 * s, 0.38, -0.07), (0.30 * s, 0.374, -0.095), (0.36 * s, 0.366, -0.10)], 0.006, chrome, n=6)
        # Mirrors: stalks up and out, round heads facing the rider.
        tube(p, [(0.20 * s, 0.385, -0.02), (0.24 * s, 0.46, 0.0), (0.27 * s, 0.535, 0.01)], 0.006, chrome, n=6)
        back = -FWD
        axial(p, Vector((0.28 * s, 0.56, 0.015)), back, [(-0.012, 0.03), (-0.004, 0.044), (0.008, 0.044)], 8, chrome)
        axial(p, Vector((0.28 * s, 0.56, 0.015)), back, [(0.008, 0.038), (0.01, 0.038)], 8, "pal_glass")
    # Headlamp shell (round, chrome, level) on brackets from the fork tubes.
    head = Vector((0, 0.20, -0.17))
    axial(p, head, FWD, [(-0.075, 0.042), (-0.045, 0.074), (0.0, 0.088), (0.03, 0.09), (0.042, 0.083)], 12, chrome)
    for s in (-1, 1):
        tube(p, [(0.088 * s, 0.20, -0.17), (0.084 * s, 0.17, -0.02)], 0.008, chrome, n=6)
        # Front indicator stalks and housings (lenses are their own lamp nodes).
        tube(p, [(0.08 * s, 0.15, -0.02), (0.15 * s, 0.172, -0.13)], 0.007, chrome, n=6)
        axial(p, Vector((0.16 * s, 0.179, -0.15)), FWD, [(-0.045, 0.012), (-0.03, 0.022), (-0.014, 0.024)], 6, chrome)
    # Speedo and tacho pods on the top clamp, faces tipped to the rider.
    face_axis = Vector((0, 0.957, 0.29)).normalized()
    for s in (-1, 1):
        c = Vector((0.055 * s, 0.285, 0.03))
        axial(p, c, face_axis, [(-0.03, 0.026), (-0.005, 0.039), (0.012, 0.039)], 8, black)
        axial(p, c, face_axis, [(0.012, 0.032), (0.014, 0.032)], 8, "pal_paint_cream")
    return p


def build_slider(name, carries_fender):
    p = Part(name)
    axial(p, (0, 0, 0), (0, 1, 0), [(-0.16, 0.026), (-0.12, 0.029), (0.12, 0.03), (0.15, 0.03)], 8, "pal_metal")
    axial(p, (0, 0, 0), (0, 1, 0), [(0.12, 0.033), (0.155, 0.031)], 8, "pal_rubber")  # fork seal
    box(p, (0, -0.152, 0.0), (0.05, 0.05, 0.07), "pal_metal", 0.012)  # axle lug
    if carries_fender:
        # Disc caliper (the disc is on the left of the wheel) and the front fender, which
        # moves with the wheel. In this slider's frame the wheel's centre is 8 cm to the right.
        box(p, (0.022, -0.08, 0.11), (0.04, 0.075, 0.05), "pal_paint_black", 0.01)
        axle = Vector((0.08, -0.15, 0.0))

        def out_dir(phi):
            # Level-world direction (forward then up over the top) seen in the raked frame.
            y, z = math.sin(phi), -math.cos(phi)
            return Vector((0, y * math.cos(RAKE) + z * math.sin(RAKE), -y * math.sin(RAKE) + z * math.cos(RAKE)))
        arc_strip(p, axle, 0.375, [math.radians(a) for a in range(28, 129, 10)], out_dir, 0.052, "pal_paint_teal",
                  skirt=0.022)
    return p


# ---------------------------------------------------------------- wheels and swingarm

def build_wheel(name, half_width, front):
    p = Part(name)
    hw = half_width
    tyre = [(0.7 * -hw, 0.248), (-hw, 0.272), (0.93 * -hw, 0.302), (0.5 * -hw, 0.32),
            (0.5 * hw, 0.32), (0.93 * hw, 0.302), (hw, 0.272), (0.7 * hw, 0.248)]
    axial(p, (0, 0, 0), (1, 0, 0), tyre, 18, "pal_rubber", closed_loop=True)
    rim = [(-0.6 * hw, 0.226), (-0.75 * hw, 0.25), (0.75 * hw, 0.25), (0.6 * hw, 0.226)]
    axial(p, (0, 0, 0), (1, 0, 0), rim, 18, "pal_metal", closed_loop=True)
    axial(p, (0, 0, 0), (1, 0, 0), [(-0.05, 0.042), (-0.04, 0.06), (0.04, 0.06), (0.05, 0.042)], 10, "pal_metal")
    axial(p, (0, 0, 0), (1, 0, 0), [(-0.065, 0.02), (0.065, 0.02)], 8, "pal_chrome")
    for k in range(5):
        a = 2 * math.pi * k / 5 + (0.0 if front else 0.3)
        r = Matrix.Rotation(a, 3, "X")
        box(p, r @ Vector((0, 0.142, 0)), (0.022, 0.18, 0.034), "pal_metal", 0.006, r)
    if front:
        disc = [(-0.048, 0.085), (-0.048, 0.15), (-0.042, 0.15), (-0.042, 0.085)]
        axial(p, (0, 0, 0), (1, 0, 0), [(x, r) for x, r in disc], 16, "pal_chrome", closed_loop=True)
    else:
        disc = [(0.044, 0.07), (0.044, 0.12), (0.05, 0.12), (0.05, 0.07)]
        axial(p, (0, 0, 0), (1, 0, 0), disc, 16, "pal_chrome", closed_loop=True)
        teeth = 18
        star = []
        for k in range(teeth * 2):
            a = math.pi * k / teeth
            rr = 0.106 if k % 2 == 0 else 0.096
            star.append((rr * math.cos(a), rr * math.sin(a)))
        verts, faces = [], []
        for x in (-0.074, -0.066):
            verts += [Vector((x, yy, zz)) for yy, zz in star]
        m = len(star)
        faces.append(list(range(m))[::-1])
        faces.append([m + k for k in range(m)])
        for k in range(m):
            k2 = (k + 1) % m
            faces.append([k, k2, m + k2, m + k])
        p.add(verts, faces, "pal_paint_black")
        axial(p, (0, 0, 0), (1, 0, 0), [(-0.07, 0.05), (-0.05, 0.05)], 10, "pal_metal")  # sprocket carrier
    return p


def build_swingarm():
    p = Part("swingarm")
    black = "pal_paint_black"
    for s in (-1, 1):
        box(p, (0.09 * s, 0.0, 0.295), (0.03, 0.05, 0.62), black, 0.009)
        box(p, (0.09 * s, 0.0, 0.56), (0.036, 0.036, 0.05), "pal_chrome", 0.006)
    axial(p, (0, 0, 0), (1, 0, 0), [(-0.105, 0.025), (0.105, 0.025)], 8, black)
    box(p, (0, 0.012, 0.19), (0.16, 0.03, 0.04), black, 0.008)
    # Chain (left), from the gearbox sprocket to the rear sprocket, under a chrome guard.
    tube(p, [(-0.07, 0.03, -0.03), (-0.07, 0.10, 0.56)], 0.008, "pal_rubber", n=4)
    tube(p, [(-0.07, -0.07, -0.03), (-0.07, -0.10, 0.56)], 0.008, "pal_rubber", n=4)
    tube(p, [(-0.07, 0.065, 0.02), (-0.07, 0.125, 0.42)], 0.012, "pal_chrome", n=4)
    return p


# ---------------------------------------------------------------- lamps

def lamp_lens(name, axis, rings, n, mat):
    p = Part(name)
    axial(p, (0, 0, 0), axis, rings, n, mat)
    return p


def build_tail():
    p = Part("Tail")
    box(p, (0, 0, 0.006), (0.10, 0.045, 0.02), "pal_lamp_tail", 0.008)
    return p


# ---------------------------------------------------------------- shadow stand-ins

def shadow_proxy(name, objects, frame_godot, parent):
    """One shadow-only mesh of several parts (as they sit at rest), in `frame_godot`'s frame.
    The game draws it into the shadow maps instead of the parts: 1 draw per cascade, not 1
    per part and material."""
    frame_inv = (G2B @ frame_godot @ G2B.inverted()).inverted()
    bm = bmesh.new()
    for obj in objects:
        tmp = bmesh.new()
        tmp.from_mesh(obj.data)
        tmp.transform(frame_inv @ obj.matrix_world)
        mapping = {v: bm.verts.new(v.co) for v in tmp.verts}
        for f in tmp.faces:
            bm.faces.new([mapping[v] for v in f.verts])
        tmp.free()
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material("pal_paint_black"))
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = parent
    obj.matrix_world = G2B @ frame_godot @ G2B.inverted()
    return obj


# ---------------------------------------------------------------- scene

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def main():
    reset_scene()
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    os.makedirs(os.path.dirname(BLEND_PATH), exist_ok=True)
    body = finish(build_body(), Matrix.Identity(4))
    steer = finish(build_steer(), STEER_PIVOT)
    slider_l = finish(build_slider("slider_l", True), STEER_PIVOT @ Matrix.Translation((-0.08, SLIDER_Y, 0.0)))
    slider_r = finish(build_slider("slider_r", False), STEER_PIVOT @ Matrix.Translation((0.08, SLIDER_Y, 0.0)))
    front = finish(build_wheel("wheel_front", 0.055, True), Matrix.Translation((0, AXLE_Y, -WHEELBASE_HALF)))
    rear = finish(build_wheel("wheel_rear", 0.07, False), Matrix.Translation((0, AXLE_Y, WHEELBASE_HALF)))
    arm = finish(build_swingarm(), SWINGARM_PIVOT)
    head_at = Vector((0, 0.20, -0.17)) + FWD * 0.040
    finish(lamp_lens("Headlight", FWD, [(-0.006, 0.079), (0.004, 0.079), (0.012, 0.05)], 12, "pal_lamp_head_off"),
           STEER_PIVOT @ Matrix.Translation(head_at), steer)
    for s, nm in ((-1, "IndicatorFL"), (1, "IndicatorFR")):
        finish(lamp_lens(nm, FWD, [(-0.016, 0.022), (0.012, 0.024), (0.02, 0.014)], 6, "pal_lamp_indicator_off"),
               STEER_PIVOT @ Matrix.Translation((0.16 * s, 0.179, -0.15)), steer)
    finish(build_tail(), Matrix.Translation((0, 0.745, 0.902)), body)
    for s, nm in ((-1, "IndicatorRL"), (1, "IndicatorRR")):
        finish(lamp_lens(nm, Vector((0, 0, 1)), [(-0.012, 0.022), (0.012, 0.022), (0.02, 0.014)], 6, "pal_lamp_indicator_off"),
               Matrix.Translation((0.12 * s, 0.74, 0.86)), body)
    shadow_proxy("shadow_body", [body, rear, arm], Matrix.Identity(4), body)
    shadow_proxy("shadow_steer", [steer, slider_l, slider_r, front], STEER_PIVOT, steer)
    tris = 0
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH" and not obj.name.startswith("shadow_"):
            obj.data.calc_loop_triangles()
            t = len(obj.data.loop_triangles)
            tris += t
            print("  %-12s %5d tris  %d materials" % (obj.name, t, len(obj.data.materials)))
    print("roadster total %d triangles (budget 6000)" % tris)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=True,
                              export_yup=True, export_apply=True, export_materials="EXPORT")
    print("exported", os.path.relpath(OUT_GLB, REPO))
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print("saved", os.path.relpath(BLEND_PATH, REPO))


main()
