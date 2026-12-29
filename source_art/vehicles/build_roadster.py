"""Builds the Roadster motorbike (WP2.8) in Blender and exports it as one .glb.

Run from the repo root:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup \
        --python source_art/vehicles/build_roadster.py

Outputs:
    vehicles/roadster/roadster_parts.glb    game model parts (tools/build_roadster.gd puts them
                                             on the bike's moving nodes)
    source_art/vehicles/roadster.blend       editable source (Git LFS)

A cherry-red cruiser after the Assetsville motorcycle-shop bike (docs/new_references/bikes/
roadster_red and the shop shots in docs/new_references/bikes): faceted low-poly shapes, a long
teardrop tank in deep cherry, a slate solo seat with a kicked-up tail, dark navy frame, a big
air-cooled twin with dark fins, chrome rocker cover, hex and round chrome covers and a red-
centred air filter, twin long chrome mufflers, black rubber fork boots, a big round headlamp
(cherry shell, chrome rim) with amber indicators below, tall round mirrors, fat balloon tyres
on black split-spoke wheels with a big silver front disc, deep-skirted cherry fenders, a round
tail lamp on top of the rear fender. Our own model in that style, fictional (no brand). Flat
colours from the shared palette materials (named pal_*; Godot swaps in shared/materials/
pal_<name>.tres).

It fits the hero bike's physics frame exactly (vehicles/bike/bike.tscn), so the rider's
seat, grips, pegs and IK markers stay the same: wheelbase 1.4 m, axles 0.32 m up at rest,
steering axis raked 20 deg about (0, 0.62, -0.60), swingarm pivot (0, 0.38, 0.14) at 6 deg
with the rear axle 0.56 m along it, grips at (+-0.32, 0.98, -0.50).

Geometry is written in Godot coordinates (Y up, front -Z, metres), each part in its own
pivot's frame, then turned into Blender's (Z up) on output; the glTF exporter turns it back.
Parts (object names = what the Godot builder looks for):
    body          frame, engine, exhaust, tank, seat, side boxes, rear fender, tail cup
    steer         fork tubes and boots, clamps, bars, grips, levers, mirrors, headlamp, speedo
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
    "pal_paint_cherry": "6E1014", "pal_metal_dark": "6E727C", "pal_paint_navy": "2B3550", "pal_paint_cream": "E8DCC0",
    "pal_paint_black": "1E1F24", "pal_chrome": "D8DCE2", "pal_metal": "B8BCC8", "pal_rubber": "2A2A2E",
    "pal_leather_slate": "4A5266", "pal_glass": "2E3A4A",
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

NAVY, CHERRY, CHROME, METAL, BLACK = "pal_paint_navy", "pal_paint_cherry", "pal_chrome", "pal_metal", "pal_paint_black"
ENGINE = "pal_metal_dark"
# Tail lamp on top of the rear fender's end, rear indicators low on its sides (as in the
# reference's rear view); lenses face back.
TAIL_AT = Vector((0.0, 0.712, 0.93))
TAIL_AXIS = Vector((0.0, 0.15, 1.0)).normalized()
REAR_IND_AT = (0.168, 0.635, 0.94)
# Headlamp centre and front indicators (below either side of it), in the steering frame.
HEAD_AT = Vector((0.0, 0.175, -0.175))
FRONT_IND_AT = (0.105, 0.088, -0.18)


def build_body():
    p = Part("body")
    # Frame (dark navy): steering head, backbone, twin cradle downtubes round the engine, seat
    # rails following the rear fender, stays from the swingarm pivot.
    axis = Vector((0.0, math.cos(RAKE), math.sin(RAKE)))
    head = Vector((0.0, 0.62, -0.60))
    tube(p, [head + axis * 0.03, head + axis * 0.25], 0.036, NAVY)
    for s in (-1, 1):
        tube(p, [(0.03 * s, 0.665, -0.585), (0.05 * s, 0.56, -0.43), (0.07 * s, 0.30, -0.315),
                 (0.075 * s, 0.15, -0.18), (0.075 * s, 0.135, 0.06), (0.08 * s, 0.36, 0.16),
                 (0.085 * s, 0.62, 0.13), (0.09 * s, 0.745, 0.08)], 0.02, NAVY)
        tube(p, [(0.09 * s, 0.745, 0.06), (0.10 * s, 0.772, 0.40), (0.10 * s, 0.785, 0.52)], 0.016, NAVY)
        tube(p, [(0.08 * s, 0.42, 0.18), (0.10 * s, 0.762, 0.36)], 0.016, NAVY)
        box(p, (0.085 * s, 0.38, 0.14), (0.022, 0.12, 0.11), NAVY)  # swingarm pivot plates
        box(p, (0.11 * s, 0.795, 0.42), (0.035, 0.05, 0.05), NAVY)  # shock top mount
    axial(p, (0, 0.38, 0.14), (1, 0, 0), [(-0.1, 0.03), (0.1, 0.03)], 8, CHROME)  # pivot bolt

    # Engine: a big air-cooled twin. Grey crankcase on a black sump, finned cylinder block
    # tipped forward, chrome rocker cover with a red badge, hex and round chrome covers, a
    # round chrome air filter with a red centre on the right.
    box(p, (0, 0.29, -0.04), (0.27, 0.20, 0.40), ENGINE, 0.04)
    box(p, (0, 0.185, -0.05), (0.21, 0.05, 0.30), BLACK)
    box(p, (0, 0.31, 0.20), (0.21, 0.17, 0.14), ENGINE, 0.03)
    tilt = rot_x(-8.0)
    cyl_axis = tilt @ Vector((0, 1, 0))
    fwd_c = tilt @ Vector((0, 0, -1))
    base = Vector((0, 0.385, -0.13))
    box(p, base + cyl_axis * 0.125, (0.19, 0.25, 0.12), BLACK, 0.0, tilt)
    for i in range(8):
        box(p, base + cyl_axis * (0.02 + 0.029 * i), (0.27, 0.011, 0.175), ENGINE, 0.0, tilt)
    box(p, base + cyl_axis * 0.255, (0.25, 0.05, 0.17), ENGINE, 0.015, tilt)
    box(p, base + cyl_axis * 0.298, (0.21, 0.036, 0.13), CHROME, 0.01, tilt)
    box(p, base + cyl_axis * 0.258 + fwd_c * 0.088, (0.03, 0.035, 0.008), CHERRY, 0.0, tilt)  # badge
    hexr = [(-0.02, 0.072), (0.0, 0.072), (0.014, 0.058), (0.022, 0.03)]
    axial(p, (-0.137, 0.27, 0.05), (-1, 0, 0), hexr, 6, CHROME, phase=math.pi / 6)
    axial(p, (0.137, 0.27, -0.02), (1, 0, 0), [(-0.02, 0.08), (0.0, 0.08), (0.012, 0.066), (0.02, 0.03)], 10, CHROME)
    box(p, (0, 0.53, 0.05), (0.20, 0.08, 0.10), BLACK, 0.02)  # carburettors
    axial(p, (0.10, 0.53, 0.06), (1, 0, 0), [(-0.005, 0.05), (0.01, 0.068), (0.03, 0.068), (0.038, 0.05)], 10, CHROME)
    axial(p, (0.10, 0.53, 0.06), (1, 0, 0), [(0.038, 0.036), (0.042, 0.03)], 10, CHERRY)

    # Exhaust: a header each side down the front of the engine, then a long chrome muffler
    # running past the rear axle (octagonal, tapered at both ends, black end hole).
    for s in (-1, 1):
        tube(p, [(0.06 * s, 0.56, -0.235), (0.075 * s, 0.51, -0.31), (0.10 * s, 0.39, -0.335),
                 (0.14 * s, 0.255, -0.285), (0.17 * s, 0.212, -0.15), (0.185 * s, 0.205, 0.05),
                 (0.19 * s, 0.212, 0.26)], 0.022, CHROME)
        tube(p, [(0.19 * s, 0.212, 0.24), (0.195 * s, 0.22, 0.32), (0.20 * s, 0.245, 0.80),
                 (0.20 * s, 0.252, 0.88), (0.20 * s, 0.256, 0.93)], 0.048, CHROME, n=8,
             radii=[0.024, 0.048, 0.048, 0.036, 0.03])
        axial(p, (0.20 * s, 0.256, 0.93), (0, 0.08, 1), [(-0.002, 0.026), (0.006, 0.022)], 8, BLACK)

    # Tank: a long faceted teardrop in deep cherry, nose pointed at the steering head, highest
    # in its front third, sloping down into the seat; chrome filler cap.
    stations = [(-0.505, 0.875, 0.10, 0.08), (-0.47, 0.872, 0.22, 0.18), (-0.41, 0.866, 0.30, 0.235),
                (-0.31, 0.86, 0.35, 0.255), (-0.19, 0.852, 0.36, 0.25), (-0.08, 0.842, 0.33, 0.215),
                (0.01, 0.832, 0.26, 0.16), (0.055, 0.828, 0.16, 0.09)]
    sections = [round_section(z, yc, w, h, 12, 0.7, 0.3) for z, yc, w, h in stations]
    loft_sections(p, sections, lambda i, k: CHERRY)
    axial(p, (0, 0.986, -0.31), (0, 1, 0.12), [(-0.01, 0.034), (0.012, 0.03)], 10, CHROME)

    # Seat: a slate solo saddle, low where the rider sits, its tail kicked up; black pan.
    seat = [(0.035, 0.808, 0.16, 0.045), (0.09, 0.815, 0.29, 0.07), (0.21, 0.817, 0.31, 0.072),
            (0.34, 0.826, 0.28, 0.07), (0.44, 0.845, 0.22, 0.07), (0.51, 0.872, 0.16, 0.07),
            (0.55, 0.895, 0.10, 0.05)]
    loft_sections(p, [round_section(z, yc, w, h, 10, 0.45, 0.5) for z, yc, w, h in seat],
                  lambda i, k: "pal_leather_slate")
    box(p, (0, 0.784, 0.29), (0.21, 0.02, 0.46), BLACK)

    # Red side boxes (oil tank, tool box) under the seat behind the engine; battery between.
    for s in (-1, 1):
        box(p, (0.10 * s, 0.665, 0.20), (0.06, 0.21, 0.22), CHERRY, 0.03)
    box(p, (0, 0.65, 0.20), (0.14, 0.16, 0.16), BLACK)

    # Rear fender: deep-skirted, close over the fat tyre, ending behind and below the tail lamp.
    centre = Vector((0, AXLE_Y, WHEELBASE_HALF))
    arc_strip(p, centre, 0.40, [math.radians(58 + 9.2 * i) for i in range(11)],
              lambda phi: Vector((0, math.sin(phi), -math.cos(phi))), 0.105, CHERRY,
              thickness=0.014, skirt=0.065)
    # Tail lamp: chrome cup on a short stem on top of the fender.
    box(p, (0, 0.688, 0.905), (0.02, 0.05, 0.03), BLACK, 0.0)
    axial(p, TAIL_AT, TAIL_AXIS, [(-0.04, 0.02), (-0.02, 0.042), (0.0, 0.046)], 10, CHROME)
    for s in (-1, 1):
        x, y, z = REAR_IND_AT
        tube(p, [(0.10 * s, y, z), ((x - 0.02) * s, y, z)], 0.007, CHROME, n=6)
        axial(p, (x * s, y, z), (0, 0, 1), [(-0.03, 0.012), (-0.018, 0.022), (-0.006, 0.024)], 8, CHROME)

    # Foot controls: gear lever (left), brake pedal (right).
    tube(p, [(-0.12, 0.31, 0.07), (-0.16, 0.315, -0.02), (-0.175, 0.33, -0.09)], 0.008, CHROME, n=6)
    tube(p, [(0.12, 0.30, 0.10), (0.16, 0.30, 0.0), (0.18, 0.31, -0.06)], 0.008, CHROME, n=6)
    return p


# ---------------------------------------------------------------- steering

def build_steer():
    p = Part("steer")
    for s in (-1, 1):
        x = 0.08 * s
        axial(p, (x, 0, 0), (0, 1, 0), [(-0.10, 0.021), (0.25, 0.021)], 8, CHROME)  # stanchion
        # Black rubber fork boot (bellows) between the slider and the lower clamp.
        boot = [(-0.085, 0.031), (-0.06, 0.037), (-0.035, 0.031), (-0.01, 0.037), (0.03, 0.03)]
        axial(p, (x, 0, 0), (0, 1, 0), boot, 6, "pal_rubber")
        axial(p, (x, 0, 0), (0, 1, 0), [(0.065, 0.031), (0.205, 0.031)], 8, CHROME)  # shroud
        axial(p, (x, 0, 0), (0, 1, 0), [(0.243, 0.024), (0.258, 0.018)], 8, CHROME)  # fork cap
        axial(p, (0.035 * s, 0, -0.06), (0, 1, 0), [(0.24, 0.013), (0.33, 0.013)], 6, CHROME)  # riser
    box(p, (0, 0.047, 0.0), (0.235, 0.035, 0.075), BLACK, 0.012)  # lower clamp
    box(p, (0, 0.228, -0.03), (0.235, 0.03, 0.13), METAL, 0.012)  # top clamp
    # Wide pull-back bar: the grips sit where the hero bike's are (the rider's hands go there).
    bar = [(-0.39, 0.372, -0.029), (-0.25, 0.372, -0.032), (-0.17, 0.355, -0.058), (-0.08, 0.334, -0.065),
           (0.08, 0.334, -0.065), (0.17, 0.355, -0.058), (0.25, 0.372, -0.032), (0.39, 0.372, -0.029)]
    tube(p, bar, 0.011, CHROME, n=6)
    for s in (-1, 1):
        axial(p, (0.26 * s, 0.372, -0.029), (s, 0, 0), [(0.0, 0.019), (0.125, 0.019)], 8, "pal_rubber")
        axial(p, (0.385 * s, 0.372, -0.029), (s, 0, 0), [(0.0, 0.016), (0.014, 0.016)], 8, CHROME)
        box(p, (0.243 * s, 0.372, -0.029), (0.03, 0.035, 0.042), BLACK, 0.008)  # switches
        box(p, (0.222 * s, 0.38, -0.055), (0.024, 0.02, 0.03), BLACK, 0.005)  # lever perch
        tube(p, [(0.225 * s, 0.38, -0.07), (0.30 * s, 0.374, -0.095), (0.36 * s, 0.366, -0.10)], 0.006, CHROME, n=6)
        # Tall mirrors: long stalks, round chrome heads facing the rider.
        tube(p, [(0.20 * s, 0.385, -0.03), (0.23 * s, 0.48, -0.02), (0.25 * s, 0.58, -0.005)], 0.006, CHROME, n=6)
        back = -FWD
        axial(p, Vector((0.255 * s, 0.605, 0.0)), back, [(-0.012, 0.03), (0.008, 0.044)], 8, CHROME)
        axial(p, Vector((0.255 * s, 0.605, 0.0)), back, [(0.008, 0.038), (0.01, 0.038)], 8, "pal_glass")
    # Big round headlamp: cherry shell, chrome rim, on chrome brackets from the shrouds.
    axial(p, HEAD_AT, FWD, [(-0.09, 0.04), (-0.06, 0.08), (-0.015, 0.097)], 12, CHERRY)
    axial(p, HEAD_AT, FWD, [(-0.015, 0.099), (0.03, 0.101), (0.044, 0.092)], 12, CHROME)
    for s in (-1, 1):
        tube(p, [(0.095 * s, HEAD_AT.y, HEAD_AT.z + 0.02), (0.08 * s, 0.15, -0.03)], 0.008, CHROME, n=6)
        # Front indicators just below either side of the headlamp (lenses are lamp nodes).
        x, y, z = FRONT_IND_AT
        tube(p, [(0.08 * s, 0.09, -0.02), (x * s, y, z + 0.035)], 0.007, CHROME, n=6)
        axial(p, Vector((x * s, y, z)), FWD, [(-0.035, 0.012), (-0.022, 0.022), (-0.01, 0.024)], 8, CHROME)
    # Speedo behind the risers: cherry cup, cream face tipped to the rider.
    face_axis = Vector((0, 0.957, 0.29)).normalized()
    c = Vector((0, 0.27, 0.035))
    axial(p, c, face_axis, [(-0.03, 0.028), (-0.005, 0.045), (0.012, 0.045)], 8, CHERRY)
    axial(p, c, face_axis, [(0.012, 0.037), (0.014, 0.037)], 8, "pal_paint_cream")
    return p


def build_slider(name, carries_fender):
    p = Part(name)
    out = -1.0 if name.endswith("_l") else 1.0
    axial(p, (0, 0, 0), (0, 1, 0), [(-0.165, 0.026), (-0.13, 0.03), (0.08, 0.031), (0.10, 0.029)], 8, CHROME)
    box(p, (0, -0.152, 0.0), (0.05, 0.05, 0.07), METAL, 0.012)  # axle lug
    box(p, (out * 0.031, -0.03, -0.008), (0.006, 0.075, 0.016), "pal_lamp_indicator_off")  # reflector
    if carries_fender:
        # Disc caliper (the disc is on the left of the wheel) and the front fender, which
        # moves with the wheel. In this slider's frame the wheel's centre is 8 cm to the right.
        box(p, (0.03, -0.08, 0.11), (0.035, 0.075, 0.05), BLACK, 0.01)
        axle = Vector((0.08, -0.15, 0.0))

        def out_dir(phi):
            # Level-world direction (forward then up over the top) seen in the raked frame.
            y, z = math.sin(phi), -math.cos(phi)
            return Vector((0, y * math.cos(RAKE) + z * math.sin(RAKE), -y * math.sin(RAKE) + z * math.cos(RAKE)))
        arc_strip(p, axle, 0.365, [math.radians(30 + 8.2 * i) for i in range(10)], out_dir, 0.085, CHERRY,
                  thickness=0.014, skirt=0.03)
    return p


# ---------------------------------------------------------------- wheels and swingarm

def bar_between(part, a, b, w, t, mat):
    """A plain box from a to b: w across x (the axle), t across the third axis."""
    a, b = Vector(a), Vector(b)
    y = (b - a).normalized()
    x = Vector((1, 0, 0))
    x = (x - y * x.dot(y)).normalized()
    z = x.cross(y)
    box(part, (a + b) * 0.5, (w, (b - a).length, t), mat, 0.0, Matrix((x, y, z)).transposed())


def build_wheel(name, half_width, front):
    p = Part(name)
    hw = half_width
    # Fat balloon tyre on a 0.23 m rim: tall rounded sidewalls, as in the reference.
    tyre = [(-0.74 * hw, 0.232), (-hw, 0.258), (-0.95 * hw, 0.292), (-0.55 * hw, 0.316),
            (0.55 * hw, 0.316), (0.95 * hw, 0.292), (hw, 0.258), (0.74 * hw, 0.232)]
    axial(p, (0, 0, 0), (1, 0, 0), tyre, 18, "pal_rubber", closed_loop=True)
    rim = [(-0.62 * hw, 0.208), (-0.78 * hw, 0.232), (0.78 * hw, 0.232), (0.62 * hw, 0.208)]
    axial(p, (0, 0, 0), (1, 0, 0), rim, 18, METAL, closed_loop=True)
    axial(p, (0, 0, 0), (1, 0, 0), [(-0.05, 0.04), (-0.042, 0.062), (0.042, 0.062), (0.05, 0.04)], 8, BLACK)
    axial(p, (0, 0, 0), (1, 0, 0), [(-0.068, 0.02), (0.068, 0.02)], 6, CHROME)

    def at(r, a):
        return Vector((0, r * math.cos(a), r * math.sin(a)))
    # Five black split spokes (a V each, joined at the hub).
    for k in range(5):
        a = 2 * math.pi * k / 5 + (0.0 if front else 0.3)
        for d in (-0.16, 0.16):
            bar_between(p, at(0.055, a), at(0.212, a + d), 0.026, 0.016, BLACK)
    if front:  # big silver disc on the left
        disc = [(-0.048, 0.07), (-0.048, 0.16), (-0.042, 0.16), (-0.042, 0.07)]
        axial(p, (0, 0, 0), (1, 0, 0), disc, 16, CHROME, closed_loop=True)
    else:
        teeth = 14
        star = []
        for k in range(teeth * 2):
            a = math.pi * k / teeth
            rr = 0.106 if k % 2 == 0 else 0.096
            star.append((rr * math.cos(a), rr * math.sin(a)))
        verts, faces = [], []
        for x in (-0.102, -0.094):
            verts += [Vector((x, yy, zz)) for yy, zz in star]
        m = len(star)
        faces.append(list(range(m))[::-1])
        faces.append([m + k for k in range(m)])
        for k in range(m):
            k2 = (k + 1) % m
            faces.append([k, k2, m + k2, m + k])
        p.add(verts, faces, BLACK)
        axial(p, (0, 0, 0), (1, 0, 0), [(-0.097, 0.05), (-0.05, 0.05)], 10, METAL)  # sprocket carrier
    return p


def build_swingarm():
    p = Part("swingarm")
    for s in (-1, 1):
        box(p, (0.12 * s, 0.0, 0.295), (0.03, 0.05, 0.62), NAVY, 0.009)
        box(p, (0.12 * s, 0.0, 0.56), (0.036, 0.036, 0.05), CHROME, 0.006)
    axial(p, (0, 0, 0), (1, 0, 0), [(-0.135, 0.025), (0.135, 0.025)], 8, NAVY)
    box(p, (0, 0.012, 0.19), (0.21, 0.03, 0.04), NAVY, 0.008)
    for s in (-1, 1):  # fender struts: axle up to the fender's tail (world (0.125, 0.63, 0.94) at rest)
        tube(p, [(0.125 * s, 0.0, 0.54), (0.125 * s, 0.332, 0.77)], 0.014, NAVY, n=6)
    # Chain (left), from the gearbox sprocket to the rear sprocket, under a chrome guard.
    tube(p, [(-0.098, 0.03, -0.03), (-0.098, 0.10, 0.56)], 0.007, "pal_rubber", n=4)
    tube(p, [(-0.098, -0.07, -0.03), (-0.098, -0.10, 0.56)], 0.007, "pal_rubber", n=4)
    tube(p, [(-0.098, 0.065, 0.02), (-0.098, 0.125, 0.42)], 0.010, CHROME, n=4)
    return p


# ---------------------------------------------------------------- lamps

def lamp_lens(name, axis, rings, n, mat):
    p = Part(name)
    axial(p, (0, 0, 0), axis, rings, n, mat)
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
    finish(lamp_lens("Headlight", FWD, [(-0.006, 0.088), (0.004, 0.088), (0.014, 0.06)], 12, "pal_lamp_head_off"),
           STEER_PIVOT @ Matrix.Translation(HEAD_AT + FWD * 0.042), steer)
    x, y, z = FRONT_IND_AT
    for s, nm in ((-1, "IndicatorFL"), (1, "IndicatorFR")):
        finish(lamp_lens(nm, FWD, [(-0.01, 0.022), (0.006, 0.025), (0.016, 0.015)], 8, "pal_lamp_indicator_off"),
               STEER_PIVOT @ Matrix.Translation((x * s, y, z)), steer)
    finish(lamp_lens("Tail", TAIL_AXIS, [(-0.004, 0.04), (0.004, 0.04), (0.014, 0.024)], 10, "pal_lamp_tail"),
           Matrix.Translation(TAIL_AT), body)
    x, y, z = REAR_IND_AT
    for s, nm in ((-1, "IndicatorRL"), (1, "IndicatorRR")):
        finish(lamp_lens(nm, Vector((0, 0, 1)), [(-0.006, 0.022), (0.006, 0.024), (0.016, 0.014)], 8, "pal_lamp_indicator_off"),
               Matrix.Translation((x * s, y, z)), body)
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
