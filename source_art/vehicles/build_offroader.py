"""Builds the Off-roader (WP2.9), a boxy 4x4 with a canvas top, in Blender and exports it as one .glb.

Run from the repo root:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup \
        --python source_art/vehicles/build_offroader.py

Outputs:
    vehicles/offroader/offroader_parts.glb   game model parts (tools/build_offroader.gd puts them
                                             on the rig made from the pickup's)
    source_art/vehicles/offroader.blend      editable source (Git LFS)

Our own low-poly rebuild, in the Assetsville style, of the shapes of the CC BY 4.0 model "UAZ 469
1973 (Classic)" by zhe_kan (see CREDITS.md and D-61). None of its meshes or textures are used: the
script only holds measurements taken from it. No badge and no number plates (D-13).
Two-tone paint laid out as in that model (colours from existing palette entries for now): hood,
cowl, upper body band and tail in one paint; wings, lower body, grille panel and windscreen frame
in the other; a dark canvas top with strap buckles; black window
frames, bumpers, mud flaps and chassis. Round headlamps in black buckets, round amber indicators
below them, two mesh grilles, louvres on the hood sides, flat-topped wheel arches with flares,
a spare wheel on the tail door, round mirrors on arms, wipers hanging from the screen header, an
aerial on the right wing. Chunky lugged tyres on grey steel wheels.
Flat colours from the shared palette materials (named pal_*; Godot swaps in shared/materials/
pal_<name>.tres).

Geometry is written in Godot coordinates (Y up, front -Z, metres), then turned into Blender's
(Z up) on output; the glTF exporter turns it back. Measurements are in the source model's frame,
whose ground is 0.023 m lower; Y_OFF lifts everything so the tyres stand on y = 0.
Parts (object names = what the Godot builder looks for):
    body          shell, hood, grille, bumpers, canvas top, windows, mirrors, chassis, spare wheel,
                  and the cabin (floor, dashboard, seats, wheel tubs): one mesh, so one draw per
                  material
    wheel         one road wheel at its centre, axle along x, outer face +x
    lamps         HeadlightL/R, IndicatorFL/FR (front lamps and side repeaters), TailL/R,
                  IndicatorRL/RR (children of body): VehicleLights finds them by name.
    shadow_body   shadow-only stand-in: body and the four wheels at rest
Budget (docs/BUDGETS.md): car up to 8k triangles.
"""

import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_GLB = os.path.join(REPO, "vehicles", "offroader", "offroader_parts.glb")
BLEND_PATH = os.path.join(REPO, "source_art", "vehicles", "offroader.blend")

# Preview colours only; Godot uses shared/materials/pal_<name>.tres by material name. Existing
# palette entries for now; the final paint comes with a later colour pass.
PALETTE = {
    "pal_paint_red": "B8322E", "pal_roof_metal": "8C969D", "pal_cloth_dark": "3A3F4B",
    "pal_paint_black": "1E1F24", "pal_rubber": "2A2A2E", "pal_metal_dark": "6E727C", "pal_chrome": "D8DCE2",
    "pal_glass_clear": "8CA8BC", "pal_leather_brown": "6A4630",
    "pal_lamp_head_off": "DBE0E6", "pal_lamp_tail": "9E0F0D", "pal_lamp_indicator_off": "C76B14",
}
# PAINT_A: hood, cowl, upper band, tail, front bumper. PAINT_B: wings, lower body, grille panel,
# windscreen frame.
PAINT_A, PAINT_B, CANVAS, BLACK = "pal_paint_red", "pal_roof_metal", "pal_cloth_dark", "pal_paint_black"
RUBBER, METAL, CHROME, GLASS = "pal_rubber", "pal_metal_dark", "pal_chrome", "pal_glass_clear"

Y_OFF = 0.023  # source ground -> ours
AXLE_F, AXLE_R, TRACK = -1.222, 1.261, 0.768
AXLE_Y = 0.377  # source frame (0.40 in ours)
TYRE_R, TYRE_HW = 0.40, 0.123

# Body side: outer face, inner face, sill, the shoulder that rounds in to the upper band.
X_OUT, X_IN, X_BAND = 0.895, 0.80, 0.832
SHOULDER = [(X_IN, 1.02), (X_OUT, 1.02), (0.885, 1.06), (0.855, 1.088), (X_BAND, 1.105)]
BELT_Y = 1.30
# Visible arch outlines (the flare's lower edge), front to back (z, y).
ARCH_FRONT = [(-1.66, 0.735), (-1.62, 0.785), (-1.57, 0.84), (-1.52, 0.88), (-1.45, 0.90),
              (-1.40, 0.905), (-1.12, 0.905), (-1.04, 0.885), (-0.97, 0.86), (-0.92, 0.815),
              (-0.87, 0.75), (-0.80, 0.65), (-0.72, 0.54), (-0.66, 0.485), (-0.62, 0.47)]
ARCH_REAR = [(0.62, 0.47), (0.76, 0.485), (0.84, 0.55), (0.92, 0.665), (1.00, 0.78), (1.06, 0.83),
             (1.12, 0.835), (1.40, 0.835), (1.47, 0.805), (1.54, 0.735), (1.61, 0.645), (1.66, 0.52),
             (1.70, 0.42)]
REAR_Z = 1.975  # rear face of the body (the tail door stands 3 cm proud of it)
# Side window plane: leans in 6.8 deg (x 0.806 at the glass bottom, 0.754 at its top).
WIN_Y0, WIN_Y1 = 1.393, 1.831
# Windscreen plane: 26 deg back from vertical, bottom on the cowl.
WS_Y0, WS_Y1, WS_Z0, WS_SLOPE = 1.32, 1.875, -0.563, 0.489
# Lamps (source frame).
HEAD_AT = (0.578, 1.014, -1.836)
FIND_AT = (0.642, 0.833, -1.783)
REPEATER_AT = (0.858, 1.158, -0.771)
TAIL_AT = (0.731, 0.79, 1.988)
RIND_AT = (0.731, 0.91, 1.988)
SPARE_AT = (0.124, 1.134, 2.196)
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
        vs = [self.bm.verts.new(v) for v in verts]
        for i, f in enumerate(faces):
            face = self.bm.faces.new([vs[k] for k in f])
            face.material_index = self.mat(mat(i) if callable(mat) else mat)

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


def axial(part, center, axis, rings, n, mat, closed_loop=False, phase=0.0, squash=None, cap=True):
    """Lathe: rings (offset along axis, radius) around `axis` through `center`. squash = (su, sv)
    scales the ring across its two perpendicular directions (ovals). cap=False leaves the end
    rings open."""
    center = Vector(center)
    axis = Vector(axis).normalized()
    u, v = perpendiculars(axis)
    su, sv = squash or (1.0, 1.0)
    out = []
    for t, r in rings:
        c = center + axis * t
        out.append([c + (u * su * math.cos(phase + 2 * math.pi * k / n) + v * sv * math.sin(phase + 2 * math.pi * k / n)) * r
                    for k in range(n)])
    part.add(*rings_mesh(out, closed_loop=closed_loop, cap=cap), mat)


def tube(part, points, radius, mat, n=6):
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
        rings.append([p + (u * math.cos(2 * math.pi * k / n) + v * math.sin(2 * math.pi * k / n)) * radius for k in range(n)])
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


def prism(part, outline, to3d, t0, t1, mat_cap0, mat_cap1, mat_side):
    """A 2D outline (list of (a, b)) swept straight from t0 to t1: to3d(a, b, t) places a point.
    mat_side(i) colours the side quad from outline point i to i + 1."""
    n = len(outline)
    verts = [to3d(a, b, t0) for a, b in outline] + [to3d(a, b, t1) for a, b in outline]
    faces = [list(range(n))[::-1], [n + k for k in range(n)]]
    mats = [mat_cap0, mat_cap1]
    for k in range(n):
        k2 = (k + 1) % n
        faces.append([k, k2, n + k2, n + k])
        mats.append(mat_side(k) if callable(mat_side) else mat_side)
    part.add(verts, faces, lambda i: mats[i])


def ring_prism(part, outer, inner, to3d, t0, t1, mat):
    """A frame: the band between two outlines of equal point count, swept from t0 to t1."""
    n = len(outer)
    rings = [[to3d(a, b, t0) for a, b in outer], [to3d(a, b, t1) for a, b in outer],
             [to3d(a, b, t1) for a, b in inner], [to3d(a, b, t0) for a, b in inner]]
    part.add(*rings_mesh(rings, closed_loop=True), mat)


def stadium(xc, yc, length, height, grow=0.0, steps=3):
    """Outline of a slot with round ends (centre, overall length and height), grown outwards."""
    r = height * 0.5 + grow
    half = length * 0.5 - height * 0.5
    pts = []
    for k in range(steps + 1):
        a = math.radians(-90 + 180 * k / steps)
        pts.append((xc + half + r * math.cos(a), yc + r * math.sin(a)))
    for k in range(steps + 1):
        a = math.radians(90 + 180 * k / steps)
        pts.append((xc - half + r * math.cos(a), yc + r * math.sin(a)))
    return pts


def loft(part, sections, mat_fn):
    """Lofts closed cross-sections (lists of points) into one shell with end caps; mat_fn(i, k)
    picks each quad's material (i = -1 and len(sections) for the caps)."""
    n = len(sections[0])
    verts = [p for sec in sections for p in sec]
    faces, mats = [], []
    for i in range(len(sections) - 1):
        for k in range(n):
            k2 = (k + 1) % n
            faces.append([i * n + k, i * n + k2, (i + 1) * n + k2, (i + 1) * n + k])
            mats.append(mat_fn(i, k))
    faces.append(list(range(n))[::-1])
    mats.append(mat_fn(-1, 0))
    last = (len(sections) - 1) * n
    faces.append([last + k for k in range(n)])
    mats.append(mat_fn(len(sections), 0))
    part.add(verts, faces, lambda i: mats[i])


def mirror_half(half, closing=()):
    """A closed section from its right half (x >= 0, listed from the bottom up): the half,
    then the same points mirrored in reverse, then `closing` points (back along the bottom)."""
    return half + [(-x, y) for x, y in reversed(half)] + list(closing)


def rot_x(deg):
    return Matrix.Rotation(math.radians(deg), 3, "X")


def rot_y(deg):
    return Matrix.Rotation(math.radians(deg), 3, "Y")


def rot_z(deg):
    return Matrix.Rotation(math.radians(deg), 3, "Z")


def bar(part, a, b, w, t, mat, up=(0, 1, 0)):
    """A box from a to b: w across (in the plane of `up`), t the third way."""
    a, b = Vector(a), Vector(b)
    y = (b - a).normalized()
    x = Vector(up).cross(y)
    if x.length < 1e-6:
        x = Vector((1, 0, 0)).cross(y)
    x.normalize()
    z = x.cross(y)
    box(part, (a + b) * 0.5, (w, (b - a).length, t), mat, 0.0, Matrix((x, y, z)).transposed())


def merge(dst, src, matrix=None):
    """Copies a part's faces, with their materials, into another part (`matrix` places them)."""
    bm = src.bm
    if matrix is not None:
        bm.transform(matrix)
    mapping = {v: dst.bm.verts.new(v.co) for v in bm.verts}
    for f in bm.faces:
        face = dst.bm.faces.new([mapping[v] for v in f.verts])
        face.material_index = dst.mat(src.mats[f.material_index])
    bm.free()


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


def lift(part):
    part.bm.transform(Matrix.Translation((0.0, Y_OFF, 0.0)))
    return part


# ---------------------------------------------------------------- body shell

def build_shell(p):
    for s in (-1, 1):
        # Lower side (grey): one slab from the wing to the rear corner, arches cut out of it.
        outline = [(-1.66, 1.02)] + ARCH_FRONT + ARCH_REAR + [(1.75, 0.41), (1.75, 1.02)]
        arch_edges = set(range(1, len(ARCH_FRONT))) | set(range(len(ARCH_FRONT) + 1, len(ARCH_FRONT) + len(ARCH_REAR)))
        prism(p, outline, lambda z, y, t, s=s: Vector((s * t, y, z)), X_IN, X_OUT, PAINT_B, PAINT_B,
              lambda k, e=arch_edges: BLACK if k in e or k == len(ARCH_FRONT) else PAINT_B)
        # Arch flares: a wedge-shaped lip swept along each arch, 2 cm proud, 6 cm deep.
        for arch in (ARCH_FRONT, ARCH_REAR):
            centre_z = AXLE_F if arch is ARCH_FRONT else AXLE_R
            rings = []
            for i, (z, y) in enumerate(arch):
                a = Vector(arch[max(i - 1, 0)])
                b = Vector(arch[min(i + 1, len(arch) - 1)])
                d = (b - a).normalized()
                nrm = Vector((-d.y, d.x))
                if nrm.dot(Vector((z - centre_z, y - AXLE_Y))) < 0:
                    nrm = -nrm
                rings.append([Vector((s * (X_OUT - 0.01), y, z)), Vector((s * (X_OUT + 0.02), y, z)),
                              Vector((s * (X_OUT - 0.01), y + nrm.y * 0.06, z + nrm.x * 0.06))])
            p.add(*rings_mesh(rings), PAINT_B)
        # Sill step between the arches, door seams, hinges, handles, fuel flap.
        box(p, (s * 0.895, 0.49, 0.02), (0.03, 0.05, 1.26), PAINT_B, 0.012)
        for z in (-0.553, 0.27, 1.092):
            box(p, (s * (X_OUT + 0.001), 0.80 if z != 1.092 else 0.93, z), (0.006, 0.54 if z != 1.092 else 0.27, 0.008), BLACK)
            box(p, (s * (X_BAND + 0.001), 1.20, z), (0.006, 0.19, 0.008), BLACK)
        for z in (-0.545, 0.285):
            for y in (0.70, 1.175):
                box(p, (s * (X_OUT + 0.008 if y < 1.0 else X_BAND + 0.008), y, z), (0.02, 0.055, 0.05), BLACK)
        for z in (0.061, 0.862):
            box(p, (s * (X_BAND + 0.016), 1.167, z), (0.03, 0.024, 0.14), CHROME)
            box(p, (s * (X_BAND + 0.004), 1.167, z + 0.09), (0.012, 0.03, 0.03), BLACK)  # lock
        box(p, (s * (X_OUT + 0.005), 0.85, 0.174), (0.012, 0.21, 0.165), PAINT_B)
        # Shoulder and the top of the wing (grey), under the hood's skirt.
        wing_top = [(0.72, 1.02), (X_OUT, 1.02), (0.888, 1.045), (0.865, 1.068), (0.83, 1.078), (0.72, 1.078)]
        prism(p, wing_top, lambda x, y, z, s=s: Vector((s * x, y, z)), -1.66, -0.83, PAINT_B, PAINT_B, PAINT_B)
        # Shoulder, rust upper band to the belt, from the cowl to the rear corner.
        band = SHOULDER + [(X_BAND, BELT_Y), (X_IN, BELT_Y)]
        prism(p, band, lambda x, y, z, s=s: Vector((s * x, y, z)), -0.555, 1.75, PAINT_B, PAINT_B,
              lambda k: PAINT_B if k < 4 else (PAINT_A if k == 4 else PAINT_B))
        # Wing nose: the wing's section shrunk into the grille panel's edge (a rounded corner
        # in plan, tucked in at the bottom).
        secs = []
        for z, k in ((-1.66, 1.0), (-1.73, 0.75), (-1.775, 0.42), (-1.80, 0.12)):
            def wx(full, kk=k):
                return 0.747 + (full - 0.747) * kk
            half = [(0.747, 0.735), (wx(X_OUT, k * k), 0.735), (wx(X_OUT), 0.80), (wx(X_OUT), 1.00),
                    (wx(0.888), 1.045), (wx(0.865), 1.068), (wx(0.83), 1.078), (0.747, 1.078)]
            secs.append([Vector((s * x, y, z)) for x, y in half])
        loft(p, secs, lambda i, k, n=len(secs): BLACK if k == 0 and 0 <= i < n else PAINT_B)
        # Rear corner: rounds in to the tail (big radius low down, small on the upper band).
        secs = []
        for z, xo, xu in ((1.75, X_OUT, X_BAND), (1.86, 0.862, 0.828), (1.93, 0.79, 0.815), (REAR_Z, 0.68, 0.78)):
            half = [(0.62, 0.41), (xo, 0.41), (xo, 1.02), (xo - 0.01, 1.06), (xu + 0.023, 1.088), (xu, 1.105),
                    (xu, BELT_Y), (0.62, BELT_Y)]
            secs.append([Vector((s * x, y, z)) for x, y in half])
        loft(p, secs, lambda i, k, n=len(secs): BLACK if k == 0 and 0 <= i < n else (PAINT_A if k in (5, 6) else PAINT_B))
        # Mud flaps behind the wheels.
        box(p, (s * 0.774, 0.36, -0.632), (0.24, 0.29, 0.014), RUBBER)
        box(p, (s * 0.767, 0.48, 1.716), (0.23, 0.33, 0.014), RUBBER)
        # Inner wheel wells (black): a roof and an inner wall over each wheel.
        for zc, length, roof_y, wall_x in ((AXLE_F, 0.86, 0.98, 0.56), (AXLE_R, 1.06, 0.95, 0.52)):
            box(p, (s * (wall_x + X_IN) * 0.5, roof_y, zc), (X_IN - wall_x, 0.03, length), BLACK)
            box(p, (s * wall_x, (roof_y + 0.42) * 0.5, zc), (0.02, roof_y - 0.42, length), BLACK)

    # Cowl: a low dome between the hood and the windscreen, rust over the grey shoulders.
    half = [(X_OUT, 1.02), (0.885, 1.06), (0.855, 1.088), (X_BAND, 1.105), (X_BAND, 1.16), (0.80, 1.205),
            (0.73, 1.248), (0.56, 1.292), (0.30, 1.314)]
    sec = mirror_half(half)
    loft(p, [[Vector((x, y, z)) for x, y in sec] for z in (-0.83, -0.555)],
         lambda i, k: PAINT_B if k < 3 or k >= len(sec) - 4 else PAINT_A)
    box(p, (0, 1.318, -0.72), (0.36, 0.008, 0.09), BLACK)  # air intake
    # Tail: rust panel under the door, the door with ribs, black corner bumpers, tow hook.
    box(p, (0, 0.54, REAR_Z - 0.03), (1.36, 0.26, 0.06), PAINT_A)
    box(p, (0, 0.97, REAR_Z + 0.02), (1.25, 0.60, 0.06), PAINT_A, 0.015)
    box(p, (0, 1.2025, REAR_Z - 0.0175), (1.58, 0.195, 0.045), PAINT_A)  # upper band round the tail
    for i in range(6):
        box(p, (-0.19 + 0.088 * i, 0.79, REAR_Z + 0.055), (0.014, 0.19, 0.012), PAINT_A)
    box(p, (-0.47, 1.0, REAR_Z + 0.058), (0.10, 0.025, 0.02), CHROME)  # door handle
    for s in (-1, 1):
        box(p, (s * 0.60, 0.97, REAR_Z + 0.055), (0.03, 0.55, 0.02), BLACK)  # door hinge/seam strips
        box(p, (s * 0.418, 0.574, 2.04), (0.35, 0.115, 0.15), BLACK, 0.02)
        box(p, (TAIL_AT[0] * s, 0.84, REAR_Z - 0.005), (0.11, 0.25, 0.03), BLACK)  # lamp housing
    box(p, (0, 0.585, 2.05), (0.11, 0.10, 0.16), BLACK, 0.02)
    tube(p, [(-0.03, 0.62, 2.10), (-0.03, 0.665, 2.14), (0.03, 0.665, 2.14), (0.03, 0.62, 2.10)], 0.012, BLACK)


# Hood crown: drop below the centre line at x / w, at the front edge and from z -1.2 back.
HOOD_X = [0.55, 0.78, 0.88, 0.94, 0.985]
HOOD_DROP_FRONT = [0.005, 0.019, 0.038, 0.060, 0.080]
HOOD_DROP_BACK = [0.018, 0.047, 0.068, 0.097, 0.130]
# Lower edge of the front lip at x / w 0.94, 0.78, 0.55: deep at the corners, clear of the lamps.
HOOD_LIP = [1.10, 1.177, 1.199]
HOOD_STATIONS = [(-1.822, 1.229, 0.745), (-1.795, 1.233, 0.747), (-1.62, 1.262, 0.765), (-1.30, 1.285, 0.791),
                 (-1.00, 1.300, 0.814), (-0.83, 1.309, 0.827)]


def hood_top(z, h, w):
    f = min(max((z + 1.822) / 0.622, 0.0), 1.0)
    return [(x * w, h - (df + (db - df) * f)) for x, df, db in zip(HOOD_X, HOOD_DROP_FRONT, HOOD_DROP_BACK)]


def build_hood(p):
    """Crowned hood from the grille to the cowl with a downturned front lip; its skirts sit on
    the wing tops; louvres on its side slopes."""
    secs = []
    for i, (z, h, w) in enumerate(HOOD_STATIONS):
        top = hood_top(z, h, w)
        half = [(w, 1.075)] + top[::-1]
        if i < 2:
            under = [(0.94 * w, HOOD_LIP[0]), (0.78 * w, HOOD_LIP[1]), (0.55 * w, HOOD_LIP[2])]
        else:
            under = [(top[3][0], top[3][1] - 0.03), (top[1][0], top[1][1] - 0.03), (top[0][0], top[0][1] - 0.03)]
        closing = [(-x, y) for x, y in reversed(under)] + under
        sec = mirror_half(half, closing)
        secs.append([Vector((x, y, z)) for x, y in sec])
    loft(p, secs, lambda i, k: PAINT_A)
    # Five louvres on each side slope near the cowl, on the facet between 0.88 w and 0.94 w.
    for s in (-1, 1):
        for i in range(5):
            z = -1.149 + 0.036 * i
            j = max(k for k in range(len(HOOD_STATIONS) - 1) if HOOD_STATIONS[k][0] <= z)
            f = (z - HOOD_STATIONS[j][0]) / (HOOD_STATIONS[j + 1][0] - HOOD_STATIONS[j][0])
            h = HOOD_STATIONS[j][1] + (HOOD_STATIONS[j + 1][1] - HOOD_STATIONS[j][1]) * f
            w = HOOD_STATIONS[j][2] + (HOOD_STATIONS[j + 1][2] - HOOD_STATIONS[j][2]) * f
            top = hood_top(z, h, w)
            (xa, ya), (xb, yb) = top[2], top[4]
            ang = math.degrees(math.atan2(yb - ya, xb - xa))
            box(p, (s * (xa + xb) * 0.5, (ya + yb) * 0.5 + 0.004, z), (0.085, 0.012, 0.018), PAINT_A, 0.0, rot_z(ang * s))


def build_front(p):
    """Grille panel with round lamp buckets, grilles and slots; the front bumper."""
    top = [(0.7375, 0.705), (0.7375, 1.075), (0.70, 1.098), (0.58, 1.174), (0.41, 1.196)]
    panel = mirror_half(top)
    prism(p, panel, lambda x, y, z: Vector((x, y, z)), -1.70, -1.7955, PAINT_B, PAINT_B, PAINT_B)
    # Two mesh grilles (slots with round ends): a raised grey rim round a recessed dark insert.
    for yc, length, h in ((1.097, 0.707, 0.112), (0.940, 0.765, 0.102)):
        inner = stadium(0.0, yc, length, h)
        ring_prism(p, stadium(0.0, yc, length, h, 0.016), inner, lambda x, y, z: Vector((x, y, z)), -1.79, -1.806, PAINT_B)
        prism(p, inner, lambda x, y, z: Vector((x, y, z)), -1.79, -1.799, BLACK, BLACK, BLACK)
    for x in (-0.23, 0.0, 0.23):  # three slots under the grilles
        box(p, (x, 0.844, -1.797), (0.17, 0.03, 0.006), BLACK)
    for s in (-1, 1):
        x, y, z = HEAD_AT
        axial(p, (s * x, y, -1.70), (0, 0, -1), [(0.0, 0.118), (0.122, 0.118), (0.134, 0.108), (0.134, 0.096)], 12, BLACK)
        x, y, z = FIND_AT
        axial(p, (s * x, y, -1.70), (0, 0, -1), [(0.0, 0.062), (0.075, 0.062), (0.082, 0.056)], 8, BLACK)
    # Bumper: a rust channel with rounded ends, two black towing eyes on top.
    box(p, (0, 0.624, -1.84), (1.80, 0.13, 0.21), PAINT_A, 0.03)
    for s in (-1, 1):
        tube(p, [(s * 0.361, 0.69, -1.875), (s * 0.361, 0.765, -1.86), (s * 0.361, 0.765, -1.80), (s * 0.361, 0.69, -1.79)],
             0.012, BLACK)
    # Badge: a small plain chrome lozenge (fictional brand, no lettering).
    axial(p, (0, 1.097, -1.806), (0, 0, -1), [(0.0, 0.035), (0.008, 0.03)], 6, CHROME, squash=(1.0, 0.5))


# ---------------------------------------------------------------- glass, frames, canvas

def ws_point(x, y, t):
    """A point on the windscreen plane at height y, t along its normal (forward and up)."""
    z = WS_Z0 + WS_SLOPE * (y - WS_Y0)
    n = Vector((0.0, 0.4393, -0.8984))
    return Vector((x, y, z)) + n * t


def ws_xout(y):
    return 0.81 - 0.072 * (y - WS_Y0)


def build_windscreen(p):
    def plate(pts, t0, t1, mat):
        prism(p, pts, lambda x, y, t: ws_point(x, y, t), t0, t1, mat, mat, mat)
    xo0, xo1 = ws_xout(WS_Y0), ws_xout(WS_Y1)
    plate([(-xo0, WS_Y0), (xo0, WS_Y0), (ws_xout(1.40), 1.40), (-ws_xout(1.40), 1.40)], -0.02, 0.02, PAINT_B)
    plate([(-ws_xout(1.814), 1.814), (ws_xout(1.814), 1.814), (xo1, WS_Y1), (-xo1, WS_Y1)], -0.02, 0.025, PAINT_B)
    for s in (-1, 1):
        pts = [(s * (ws_xout(1.40) - 0.058), 1.40), (s * ws_xout(1.40), 1.40), (s * ws_xout(1.814), 1.814),
               (s * (ws_xout(1.814) - 0.058), 1.814)]
        plate(pts, -0.02, 0.02, PAINT_B)
        glass = [(s * 0.0115, 1.40), (s * (ws_xout(1.40) - 0.058), 1.40), (s * (ws_xout(1.814) - 0.058), 1.814),
                 (s * 0.0115, 1.814)]
        plate(glass, -0.004, 0.002, GLASS)
        # Wipers hang from the header, parked across the top of each pane.
        xa, xb = (0.43, 0.05) if s > 0 else (-0.18, -0.57)
        a, b = ws_point(xa, 1.806, 0.012), ws_point(xb, 1.784, 0.012)  # tight under the header (clear of the eye line)
        bar(p, a, b, 0.012, 0.008, BLACK, up=(0, 0.4393, -0.8984))
        bar(p, ws_point(xa, 1.86, 0.03), a, 0.01, 0.008, BLACK, up=(0, 0.4393, -0.8984))
    plate([(-0.0115, 1.40), (0.0115, 1.40), (0.0115, 1.814), (-0.0115, 1.814)], -0.02, 0.02, BLACK)
    # Hinges on the cowl at the bottom corners; clamps on the header.
    for s in (-1, 1):
        box(p, (s * 0.76, 1.335, -0.585), (0.05, 0.04, 0.05), BLACK)
        for x in (0.108, 0.511):
            box(p, ws_point(s * x, 1.845, 0.03), (0.02, 0.02, 0.012), CHROME)


def win_x(y):
    return 0.806 - 0.1187 * (y - WIN_Y0)


def build_side_windows(p, s):
    """Black door window frames, four panes a side (two per door, the rear ones slide)."""
    n = Vector((0.993, 0.1181, 0.0))
    n.x *= s

    def at(z, y, t):
        return Vector((s * win_x(y), y, z)) + n * t

    def plate(pts, t0, t1, mat):
        prism(p, pts, at, t0, t1, mat, mat, mat)
    y0, y1 = 1.30, 1.865
    zf0, zf1 = -0.555, -0.29  # front edge (follows the windscreen) at y0 and y1
    zr0, zr1 = 1.12, 0.83    # rear door's slanted rear edge

    def zf(y):
        return zf0 + (zf1 - zf0) * (y - y0) / (y1 - y0)

    def zr(y):
        return zr0 + (zr1 - zr0) * (y - y0) / (y1 - y0)
    plate([(zf(y0), y0), (zr(y0), y0), (zr(WIN_Y0), WIN_Y0), (zf(WIN_Y0), WIN_Y0)], -0.02, 0.02, BLACK)  # sill rail
    plate([(zf(WIN_Y1), WIN_Y1), (zr(WIN_Y1), WIN_Y1), (zr(y1), y1), (zf(y1), y1)], -0.02, 0.02, BLACK)  # top rail
    plate([(zf(WIN_Y0), WIN_Y0), (zf(WIN_Y0) + 0.05, WIN_Y0), (zf(WIN_Y1) + 0.05, WIN_Y1), (zf(WIN_Y1), WIN_Y1)],
          -0.02, 0.02, BLACK)
    plate([(zr(WIN_Y0) - 0.04, WIN_Y0), (zr(WIN_Y0), WIN_Y0), (zr(WIN_Y1), WIN_Y1), (zr(WIN_Y1) - 0.04, WIN_Y1)],
          -0.02, 0.02, BLACK)
    for za, zb in ((-0.066, -0.040), (0.230, 0.311), (0.648, 0.672)):
        plate([(za, WIN_Y0), (zb, WIN_Y0), (zb, WIN_Y1), (za, WIN_Y1)], -0.02, 0.02, BLACK)
    panes = [[(zf(WIN_Y0) + 0.05, WIN_Y0), (-0.066, WIN_Y0), (-0.066, WIN_Y1), (zf(WIN_Y1) + 0.05, WIN_Y1)],
             [(-0.040, WIN_Y0), (0.230, WIN_Y0), (0.230, WIN_Y1), (-0.040, WIN_Y1)],
             [(0.311, WIN_Y0), (0.648, WIN_Y0), (0.648, WIN_Y1), (0.311, WIN_Y1)],
             [(0.672, WIN_Y0), (zr(WIN_Y0) - 0.04, WIN_Y0), (zr(WIN_Y1) - 0.04, WIN_Y1), (0.672, WIN_Y1)]]
    for i, pane in enumerate(panes):
        off = 0.006 if i in (1, 3) else 0.0  # sliding panes sit a little further out
        plate(pane, -0.004 + off, 0.002 + off, GLASS)
    # Belt rail on the door tops (grey), under the frames.
    plate([(zf(1.28), 1.28), (zr(1.28), 1.28), (zr(y0), y0), (zf(y0), y0)], -0.026, 0.026, PAINT_B)


CANVAS_TOP = [(-0.33, 1.872), (0.0, 1.935), (0.35, 2.014), (0.75, 1.99), (1.15, 1.984), (1.72, 2.017),
              (1.80, 1.995), (1.86, 1.94), (1.90, 1.875)]


def canvas_half(y_top, w_scale):
    """Right half of the roof's outer section: side at y 1.84, a rounded corner, flat top."""
    h = y_top - 1.84
    k = min(h / 0.15, 1.0)
    pts = [(0.765, 1.84), (0.765 - 0.02 * k, 1.84 + 0.33 * h), (0.765 - 0.055 * k, 1.84 + 0.56 * h),
           (0.765 - 0.105 * k, 1.84 + 0.80 * h), (0.765 - 0.165 * k, 1.84 + 0.95 * h)]
    return [(x * w_scale, y) for x, y in pts] + [(0.30, y_top)]


def build_canvas(p):
    # Roof: front bow, a slight sag, rear bow, rounding down into the back.
    secs = []
    for z, y_top in CANVAS_TOP:
        w = 1.0 if z <= 1.80 else 1.0 - (z - 1.80) * 0.85
        half = canvas_half(y_top, w)
        inner = [(-0.74 * w, 1.84), (-0.74 * w, y_top - 0.03), (0.74 * w, y_top - 0.03), (0.74 * w, 1.84)]
        sec = mirror_half(half, inner)
        secs.append([Vector((x, y, z)) for x, y in sec])
    loft(p, secs, lambda i, k: CANVAS)
    # Rear block: the canvas round the back seat and the load space, from the belt (hanging
    # 6 cm over the body) up to the roof; slanted front edge behind the rear door window.
    slices = []
    for y, zf, xs, zc, zb, xb in ((1.23, 1.14, 0.837, 1.92, 2.035, 0.72), (1.55, 0.975, 0.80, 1.86, 1.96, 0.71),
                                  (1.84, 0.825, 0.765, 1.80, 1.90, 0.70)):
        out = [(xs, zf), (xs, zc), (xb, zb), (-xb, zb), (-xs, zc), (-xs, zf)]
        inn = [(-xs + 0.02, zf), (-xs + 0.02, zc - 0.01), (-xb + 0.01, zb - 0.02), (xb - 0.01, zb - 0.02),
               (xs - 0.02, zc - 0.01), (xs - 0.02, zf)]
        slices.append([Vector((x, y, z)) for x, z in out + inn])
    loft(p, slices, lambda i, k: CANVAS)
    # Rear window: black rounded frame and glass on the slanted back.
    back_n = Vector((0.0, 0.13, 0.57)).normalized()

    def rear_at(x, y, t):
        z = 2.035 - 0.228 * (y - 1.23)
        return Vector((x, y, z)) + back_n * t
    for grow, t0, t1, mat in ((0.025, -0.01, 0.008, BLACK), (0.0, 0.008, 0.012, GLASS)):
        pts = []
        for cx, cy, a0 in ((0.32, 1.54, -90), (0.32, 1.71, 0), (-0.32, 1.71, 90), (-0.32, 1.54, 180)):
            for k in range(3):
                a = math.radians(a0 + 45 * k)
                pts.append((cx + (0.05 + grow) * math.cos(a), cy + (0.05 + grow) * math.sin(a)))
        prism(p, pts, rear_at, t0, t1, mat, mat, mat)
    # Strap buckles along the canvas skirt and on the back.
    for s in (-1, 1):
        for z in (1.12, 1.40, 1.66):
            box(p, (s * 0.842, 1.27, z), (0.008, 0.13, 0.018), BLACK)
        for x in (0.56, 0.70):
            for y in (1.30, 1.52):
                box(p, rear_at(s * x, y, 0.006), (0.018, 0.12, 0.008), BLACK, 0.0, rot_x(-12.8))


# ---------------------------------------------------------------- small parts

def build_details(p):
    for s in (-1, 1):
        # Mirrors: black arm from the screen's bottom corner, round head facing back.
        tube(p, [(s * 0.76, 1.39, -0.55), (s * 0.88, 1.46, -0.52), (s * 0.95, 1.50, -0.48)], 0.009, BLACK, n=4)
        c = Vector((s * 0.956, 1.522, -0.47))
        axial(p, c, (0, 0, 1), [(-0.022, 0.035), (-0.005, 0.056), (0.01, 0.056)], 8, BLACK)
        axial(p, c, (0, 0, 1), [(0.01, 0.05), (0.013, 0.05)], 8, CHROME)  # the mirror's face
        # Side repeater housings on the cowl sides (the lenses are lamps).
        box(p, (s * 0.842, 1.158, -0.771), (0.03, 0.07, 0.07), BLACK)
        # Tail lamp lens surround.
    # Aerial on the right wing behind the hood.
    axial(p, (0.729, 1.19, -0.736), (0, 1, 0), [(0.0, 0.032), (0.07, 0.032), (0.09, 0.014)], 6, BLACK)
    axial(p, (0.729, 1.28, -0.736), (0, 1, 0), [(0.0, 0.005), (0.60, 0.003)], 4, CHROME)
    # Spare wheel on a black carrier across the tail door.
    for y in (1.075, 1.19):
        box(p, (0.20, y, 2.05), (1.06, 0.05, 0.04), BLACK)
    box(p, (0.75, 1.13, 2.02), (0.05, 0.20, 0.07), BLACK)  # carrier hinge


def build_chassis(p):
    for s in (-1, 1):
        box(p, (s * 0.382, 0.551, 0.03), (0.138, 0.18, 3.80), BLACK)
    for zc, xd in ((AXLE_F, 0.12), (AXLE_R, 0.0)):
        axial(p, (-0.58, AXLE_Y, zc), (1, 0, 0), [(0.0, 0.048), (1.16, 0.048)], 6, BLACK)
        axial(p, (xd, AXLE_Y, zc + (0.06 if zc > 0 else -0.06)), (0, 0, 1 if zc > 0 else -1),
              [(-0.12, 0.09), (-0.05, 0.13), (0.04, 0.12), (0.08, 0.07)], 8, BLACK)
    tube(p, [(0.0, 0.46, -0.25), (0.10, 0.40, -1.05)], 0.03, BLACK)
    tube(p, [(0.0, 0.46, -0.10), (0.0, 0.40, 1.10)], 0.03, BLACK)
    box(p, (0.0, 0.53, -0.25), (0.30, 0.20, 0.40), METAL)  # gearbox and transfer case
    box(p, (0.0, 0.80, -1.20), (0.62, 0.50, 0.80), METAL)  # engine under the hood
    box(p, (0.0, 0.50, 0.55), (1.24, 0.08, 2.80), BLACK)  # floor pan
    box(p, (0.0, 0.69, -0.55), (1.60, 0.62, 0.04), BLACK)  # firewall (below the dash)
    tube(p, [(-0.45, 0.43, 1.55), (-0.45, 0.43, 2.06)], 0.025, METAL)  # tail pipe


def build_body():
    p = Part("body")
    build_shell(p)
    build_hood(p)
    build_front(p)
    build_windscreen(p)
    for s in (-1, 1):
        build_side_windows(p, s)
    build_canvas(p)
    build_details(p)
    build_chassis(p)
    return lift(p)


# ---------------------------------------------------------------- cabin

def build_cabin():
    p = Part("cabin")
    # Floor (rubber mat) cut round the rear wheel tubs; tunnel; gear and transfer levers.
    box(p, (0, 0.62, 0.055), (1.60, 0.03, 1.21), RUBBER)
    box(p, (0, 0.62, 1.32), (1.00, 0.03, 1.32), RUBBER)
    box(p, (0, 0.775, -0.30), (0.33, 0.29, 0.66), PAINT_B, 0.03)
    tube(p, [(0.0, 0.92, -0.25), (0.0, 1.10, -0.20), (0.0, 1.16, -0.17)], 0.008, BLACK, n=4)
    axial(p, (0.0, 1.16, -0.17), (0, 1, 0), [(-0.02, 0.025), (0.02, 0.025)], 6, BLACK)
    # Dashboard: painted metal with a black instrument panel on the driver's (left) side.
    box(p, (0, 1.17, -0.48), (1.62, 0.30, 0.16), PAINT_B, 0.02)
    box(p, (-0.42, 1.235, -0.398), (0.36, 0.13, 0.012), BLACK)
    box(p, (0.32, 1.20, -0.398), (0.30, 0.12, 0.012), BLACK)  # glovebox lid
    # Front seats (brown) on black bases; rear bench.
    for s in (-1, 1):
        box(p, (s * 0.452, 0.894, -0.025), (0.50, 0.11, 0.55), "pal_leather_brown", 0.035)
        box(p, (s * 0.452, 1.13, 0.29), (0.50, 0.52, 0.12), "pal_leather_brown", 0.035, rot_x(12.0))
        box(p, (s * 0.452, 0.74, -0.03), (0.36, 0.22, 0.42), BLACK)
    box(p, (0, 0.987, 0.93), (1.00, 0.08, 0.48), "pal_leather_brown")
    box(p, (0, 1.16, 1.23), (1.00, 0.40, 0.10), "pal_leather_brown", 0.0, rot_x(8.0))
    box(p, (0, 0.80, 0.93), (0.90, 0.34, 0.40), BLACK)
    # Rear wheel tubs.
    for s in (-1, 1):
        box(p, (s * 0.66, 0.95, AXLE_R), (0.28, 0.03, 0.92), BLACK)
        box(p, (s * 0.52, 0.79, AXLE_R), (0.02, 0.32, 0.92), BLACK)
    return lift(p)


# ---------------------------------------------------------------- wheel

def nut(part, center, axis, size, mat):
    """A wheel nut: a small four-sided pyramid standing on the rim face (no base: it is buried)."""
    c, a = Vector(center), Vector(axis).normalized()
    u, v = perpendiculars(a)
    base = [c + (u * math.cos(k * math.pi / 2) + v * math.sin(k * math.pi / 2)) * size for k in range(4)]
    part.add(base + [c + a * size * 1.2], [[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]], mat)


def build_wheel(name, sides=20):
    """Off-road tyre on a grey steel wheel, axle along x, outer face +x. The carcass is open at
    the bead (the rim's back cone hides its inside); one tread block on each face of the
    carcass, alternating sides and crossing the centre line, so the outline stays round."""
    p = Part(name)
    hw = TYRE_HW
    r_tread = 0.388
    tyre = [(-0.80 * hw, 0.258), (-hw, 0.33), (-0.90 * hw, r_tread), (0.90 * hw, r_tread), (hw, 0.33),
            (0.80 * hw, 0.258)]
    axial(p, (0, 0, 0), (1, 0, 0), tyre, sides, RUBBER, phase=math.pi / sides, cap=False)
    width = 2 * r_tread * math.sin(math.pi / sides) * 0.85
    r0, r1 = 0.374, TYRE_R  # the block's foot sinks below the face and the shoulder corner
    for k in range(sides):
        a = 2 * math.pi * k / sides
        side = 1 if k % 2 == 0 else -1
        t0, t1 = -0.12 * hw * side, 0.92 * hw * side
        rad = Vector((0, math.cos(a), math.sin(a)))
        tan = Vector((0, -math.sin(a), math.cos(a)))
        corners = [Vector((t, 0, 0)) + rad * r + tan * (w * width * 0.5)
                   for t in (t0, t1) for r in (r0, r1) for w in (-1, 1)]
        # corners: index = 4 * (t1?) + 2 * (top?) + (+tan?); five faces, the buried foot left out
        p.add(corners, [[2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3], [0, 1, 3, 2], [4, 6, 7, 5]], RUBBER)
    # Steel wheel: lip over the tyre's bead, dished face, flat hub with five nuts, back cone.
    rim = [(0.86 * hw, 0.272), (0.55 * hw, 0.252), (0.28 * hw, 0.14), (0.42 * hw, 0.085), (0.42 * hw, 0.03),
           (-0.6 * hw, 0.12)]
    axial(p, (0, 0, 0), (1, 0, 0), rim, 10, METAL, closed_loop=True)
    for k in range(5):
        a = 2 * math.pi * k / 5
        nut(p, (0.42 * hw, 0.062 * math.cos(a), 0.062 * math.sin(a)), (1, 0, 0), 0.011, METAL)
    return p


# ---------------------------------------------------------------- lamps

def lamp_round(name, axis, radius, depth, n, mat, extra=None):
    p = Part(name)
    axial(p, (0, 0, 0), axis, [(0.0, radius), (depth * 0.5, radius), (depth, radius * 0.7)], n, mat)
    if extra:
        extra(p)
    return p


def lamp_box(name, size, mat):
    p = Part(name)
    box(p, (0, 0, 0), size, mat)
    return p


# ---------------------------------------------------------------- shadow stand-in

def shadow_proxy(name, objects, parent, extra=()):
    """One shadow-only mesh of several parts (as they sit at rest), in the body's frame. The
    game draws it into the shadow maps instead of the parts: 1 draw per cascade, not 1 per
    part and material. extra: (object, Godot matrix) pairs placed by hand (the wheels)."""
    bm = bmesh.new()
    items = [(o, o.matrix_world) for o in objects] + [(o, G2B @ m @ G2B.inverted()) for o, m in extra]
    for obj, mw in items:
        tmp = bmesh.new()
        tmp.from_mesh(obj.data)
        tmp.transform(mw)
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
    return obj


# ---------------------------------------------------------------- scene

def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    os.makedirs(os.path.dirname(BLEND_PATH), exist_ok=True)
    body_part = build_body()
    merge(body_part, build_cabin())
    spare = Matrix.Translation(Vector(SPARE_AT) + Vector((0, Y_OFF, 0))) @ Matrix.Rotation(math.radians(-90.0), 4, "Y")
    merge(body_part, build_wheel("spare", 16), spare)
    body = finish(body_part, Matrix.Identity(4))
    wheel = finish(build_wheel("wheel"), Matrix.Translation((3.0, TYRE_R, 0.0)))  # parked aside

    def at(v, s=1.0):
        return Matrix.Translation((s * v[0], v[1] + Y_OFF, v[2]))
    for s, side in ((-1, "L"), (1, "R")):
        finish(lamp_round("Headlight" + side, (0, 0, -1), 0.098, 0.02, 12, "pal_lamp_head_off"), at(HEAD_AT, s), body)

        def repeater(p, s=s):
            off = Vector((s * (REPEATER_AT[0] - FIND_AT[0]), REPEATER_AT[1] - FIND_AT[1], REPEATER_AT[2] - FIND_AT[2]))
            axial(p, off, (s, 0, 0), [(0.0, 0.024), (0.01, 0.024), (0.016, 0.016)], 6, "pal_lamp_indicator_off")
        finish(lamp_round("IndicatorF" + side, (0, 0, -1), 0.054, 0.018, 8, "pal_lamp_indicator_off", repeater),
               at(FIND_AT, s), body)
        finish(lamp_box("Tail" + side, (0.085, 0.135, 0.012), "pal_lamp_tail"), at(TAIL_AT, s), body)
        finish(lamp_box("IndicatorR" + side, (0.085, 0.085, 0.012), "pal_lamp_indicator_off"), at(RIND_AT, s), body)
    wheels = []
    for x in (-TRACK, TRACK):
        for z in (AXLE_F, AXLE_R):
            turn = Matrix.Rotation(math.pi, 4, "Y") if x < 0 else Matrix.Identity(4)
            wheels.append((wheel, Matrix.Translation((x, TYRE_R, z)) @ turn))
    shadow_proxy("shadow_body", [body], body, wheels)
    tris = 0
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH" and not obj.name.startswith("shadow_"):
            obj.data.calc_loop_triangles()
            t = len(obj.data.loop_triangles)
            count = 4 if obj.name == "wheel" else 1
            tris += t * count
            print("  %-12s %5d tris x%d  %d materials" % (obj.name, t, count, len(obj.data.materials)))
    print("offroader total %d triangles (budget 8000)" % tris)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", use_selection=True,
                              export_yup=True, export_apply=True, export_materials="EXPORT")
    print("exported", os.path.relpath(OUT_GLB, REPO))
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print("saved", os.path.relpath(BLEND_PATH, REPO))


main()
