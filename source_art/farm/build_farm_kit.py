"""Builds the Phase 1 farm kit in Blender and exports one .glb per model.

Run from the repo root:
    blender -b --factory-startup --python source_art/farm/build_farm_kit.py

Outputs:
    world/kits/farm/<name>.glb      game models (Godot imports these)
    source_art/farm/farm_kit.blend  editable source (Git LFS)

Style (docs/REFERENCES.md, docs/new_references/town): two-storey lap-siding farmhouse with a
full-width porch, white trim, shutters and a brick chimney; red board-and-batten barn with a
gambrel metal roof, white X-braced doors and an open lean-to; metal silo; white picket and dark
ranch-rail fences; wooden power poles with crossarms; a street light; hay bales and a mailbox.
Our own designs in that style, not copies. Surfaces get their pattern (siding, brick, metal,
shingle, boards, wood) from the shared pal_* materials through triplanar mapping, so the
models need no UVs. Metres, base-centre origins, front faces -Y in Blender (+Z in Godot).
Budgets (docs/BUDGETS.md): building <= 1500 triangles, prop <= 300.
"""

import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(REPO, "world", "kits", "farm")
BLEND_PATH = os.path.join(REPO, "source_art", "farm", "farm_kit.blend")

# Preview colours only; Godot swaps in shared/materials/pal_<name>.tres by material name.
PALETTE = {
    "pal_concrete": "B9B9B4",
    "pal_trim_white": "F4F4F0",
    "pal_wood_fence": "7D6752",
    "pal_wood_pole": "6B5440",
    "pal_glass": "2E3A4A",
    "pal_shutter": "3E4A44",
    "pal_brick": "A2473A",
    "pal_roof_dark": "4A5058",
    "pal_roof_metal": "8C969D",
    "pal_barn_red": "A53E31",
    "pal_metal": "B8BCC8",
    "pal_hay": "C9A65E",
    "pal_paint_red": "B8322E",
    "pal_lamp_glass": "FFF3C4",
    "pal_siding_green": "5E7A62",
    "pal_siding_blue": "9FB1BE",
    "pal_siding_white": "ECEAE4",
    "pal_siding_cream": "E9DFC8",
}

BUDGET = {"building": 1500, "prop": 300}

# Wire attachment points of the power pole (Blender coordinates), mirrored in
# world/kits/farm/farm_kit_info.gd for the game.
POLE_WIRE_POINTS = [(-1.05, 0.0, 9.08), (1.05, 0.0, 9.08), (0.0, 0.0, 9.68)]


def material(name):
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    mat = bpy.data.materials.new(name)
    h = PALETTE[name]
    rgb = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb]
    mat.diffuse_color = (*lin, 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*lin, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.85
    return mat


FACES = {
    "bottom": (0, 0, -1), "top": (0, 0, 1), "front": (0, -1, 0),
    "back": (0, 1, 0), "left": (-1, 0, 0), "right": (1, 0, 0),
}


class Model:
    """Collects faces into one bmesh. Every face is oriented by a normal hint or a centre."""

    def __init__(self, name, kind):
        self.name = name
        self.kind = kind
        self.bm = bmesh.new()
        self.mats = []

    def _mi(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def poly(self, pts, mat, hint=None, center=None):
        pts = [Vector(p) for p in pts]
        n = Vector((0, 0, 0))
        for i, a in enumerate(pts):  # Newell normal
            b = pts[(i + 1) % len(pts)]
            n += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
        if hint is not None:
            flip = n.dot(Vector(hint)) < 0
        else:
            fc = sum(pts, Vector()) / len(pts)
            flip = n.dot(fc - Vector(center)) < 0
        if flip:
            pts.reverse()
        f = self.bm.faces.new([self.bm.verts.new(p) for p in pts])
        f.material_index = self._mi(mat)

    def box(self, x0, y0, z0, x1, y1, z1, mat, skip=(), mats=None, m=None):
        """Axis-aligned box (optionally transformed by matrix m). mats overrides per face."""
        c = {
            "bottom": [(x0, y0, z0), (x0, y1, z0), (x1, y1, z0), (x1, y0, z0)],
            "top": [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)],
            "front": [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)],
            "back": [(x1, y1, z0), (x0, y1, z0), (x0, y1, z1), (x1, y1, z1)],
            "left": [(x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1)],
            "right": [(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)],
        }
        for face, pts in c.items():
            if face in skip:
                continue
            hint = Vector(FACES[face])
            if m is not None:
                pts = [m @ Vector(p) for p in pts]
                hint = m.to_3x3() @ hint
            self.poly(pts, (mats or {}).get(face, mat), hint=hint)

    def prism(self, profile, a0, a1, axis, mat, edge_mats=None, cap_mat=None, caps=True, skip_edges=()):
        """Extrudes a convex 2D profile (p, z) along axis 'x' or 'y' from a0 to a1."""
        def to3(p, a):
            return (a, p[0], p[1]) if axis == "x" else (p[0], a, p[1])
        center = Vector(to3((sum(p[0] for p in profile) / len(profile),
                             sum(p[1] for p in profile) / len(profile)), (a0 + a1) * 0.5))
        n = len(profile)
        for i in range(n):
            if i in skip_edges:
                continue
            p, q = profile[i], profile[(i + 1) % n]
            self.poly([to3(p, a0), to3(q, a0), to3(q, a1), to3(p, a1)],
                      (edge_mats or {}).get(i, mat), center=center)
        if caps:
            for a in (a0, a1):
                self.poly([to3(p, a) for p in profile], cap_mat or mat, center=center)

    def cylinder(self, r0, r1, z0, z1, seg, mat, cap_top=True, cap_bottom=False, m=None, side_mat=None):
        mm = m or Matrix()
        ring0 = [mm @ Vector((r0 * math.cos(2 * math.pi * i / seg), r0 * math.sin(2 * math.pi * i / seg), z0)) for i in range(seg)]
        ring1 = [mm @ Vector((r1 * math.cos(2 * math.pi * i / seg), r1 * math.sin(2 * math.pi * i / seg), z1)) for i in range(seg)]
        center = mm @ Vector((0, 0, (z0 + z1) * 0.5))
        for i in range(seg):
            j = (i + 1) % seg
            if r1 > 1e-4:
                self.poly([ring0[i], ring0[j], ring1[j], ring1[i]], side_mat or mat, center=center)
            else:
                self.poly([ring0[i], ring0[j], ring1[0]], side_mat or mat, center=center)
        if cap_top and r1 > 1e-4:
            self.poly(ring1, mat, hint=mm.to_3x3() @ Vector((0, 0, 1)))
        if cap_bottom:
            self.poly(ring0, mat, hint=mm.to_3x3() @ Vector((0, 0, -1)))

    def finish(self):
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces[:])
        tris = len(self.bm.faces)
        if tris > BUDGET[self.kind]:
            raise RuntimeError(f"{self.name}: {tris} triangles > budget {BUDGET[self.kind]}")
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for p in mesh.polygons:
            p.use_smooth = False
        for mat in self.mats:
            mesh.materials.append(material(mat))
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        print(f"built {self.name}: {tris} tris, materials {self.mats}")
        return obj


def wall_frame(base, outward, lateral):
    """Matrix from wall-local (x along the wall, -y outward, z up) to model space."""
    o, l = Vector(outward), Vector(lateral)
    m = Matrix.Identity(4)
    for r in range(3):
        m[r][0] = l[r]
        m[r][1] = -o[r]
        m[r][2] = (0, 0, 1)[r]
        m[r][3] = base[r]
    return m


def window(md, frame, cx, cz, w=0.95, h=1.45, shutters=True, glass_mat="pal_glass"):
    t = 0.09
    md.box(cx - w / 2 - t, -0.05, cz - h / 2 - t, cx + w / 2 + t, 0.0, cz + h / 2 + t, "pal_trim_white", skip=("back",), m=frame)
    md.poly([frame @ Vector(p) for p in [(cx - w / 2, -0.055, cz - h / 2), (cx + w / 2, -0.055, cz - h / 2),
                                         (cx + w / 2, -0.055, cz + h / 2), (cx - w / 2, -0.055, cz + h / 2)]],
            glass_mat, hint=frame.to_3x3() @ Vector((0, -1, 0)))
    md.box(cx - w / 2, -0.08, cz - 0.03, cx + w / 2, -0.055, cz + 0.03, "pal_trim_white", skip=("back",), m=frame)
    md.box(cx - 0.025, -0.08, cz - h / 2, cx + 0.025, -0.055, cz + h / 2, "pal_trim_white", skip=("back",), m=frame)
    if shutters:
        sw = 0.42
        for s in (-1, 1):
            x_in = cx + s * (w / 2 + t + 0.02)
            x_out = x_in + s * sw
            md.box(min(x_in, x_out), -0.045, cz - h / 2 - 0.02, max(x_in, x_out), 0.0, cz + h / 2 + 0.02,
                   "pal_shutter", skip=("back",), m=frame)


def roof_slab(md, p_eave, p_ridge, a0, a1, axis, t, roof_mat, trim="pal_trim_white"):
    """Roof plane as a thin prism: top surface from eave to ridge, white soffit, fascia and ends."""
    (ue, ze), (ur, zr) = p_eave, p_ridge
    prof = [(ue, ze), (ur, zr), (ur, zr - t), (ue, ze - t)]
    md.prism(prof, a0, a1, axis, roof_mat, edge_mats={0: roof_mat, 1: roof_mat, 2: trim, 3: trim}, cap_mat=trim)


# ------------------------------------------------------------------ models

def house(name, siding, roof):
    md = Model(name, "building")
    W, D = 4.2, 3.6          # half width (x) and half depth (y) of the main block
    FZ, WZ, RZ = 0.6, 6.2, 8.6
    md.box(-W - 0.05, -D - 0.05, 0, W + 0.05, D + 0.05, FZ, "pal_concrete", skip=("bottom", "top"))
    md.box(-W, -D, FZ, W, D, WZ, siding, skip=("bottom", "top"))
    for sx in (-1, 1):
        md.poly([(sx * W, -D, WZ), (sx * W, D, WZ), (sx * W, 0, RZ)], siding, hint=(sx, 0, 0))
    slope = (RZ - WZ) / D
    ov, t = 0.45, 0.16
    for sy in (-1, 1):
        roof_slab(md, (sy * (D + ov), WZ + t - ov * slope), (0.0, RZ + t), -W - 0.35, W + 0.35, "x", t, roof)
    for sx in (-1, 1):
        for sy in (-1, 1):
            md.box(sx * W - 0.09, sy * D - 0.09, FZ, sx * W + 0.09, sy * D + 0.09, WZ, "pal_trim_white", skip=("bottom", "top"))
    for sy in (-1, 1):  # frieze boards under the eaves
        y0, y1 = (sy * D, sy * (D + 0.04)) if sy > 0 else (sy * (D + 0.04), sy * D)
        md.box(-W, y0, WZ - 0.3, W, y1, WZ, "pal_trim_white", skip=("top", "back" if sy < 0 else "front"))
    # Chimney through the roof.
    md.box(2.4, 0.6, 4.0, 3.1, 1.3, RZ + 0.9, "pal_brick", skip=("bottom",))
    md.box(2.32, 0.52, RZ + 0.9, 3.18, 1.38, RZ + 1.02, "pal_concrete", skip=("bottom",))
    # Porch.
    PX, PY0, PY1, PZ = 4.0, -D - 2.2, -D, 3.3
    md.box(-PX, PY0, 0, PX, PY1, FZ, "pal_trim_white", skip=("bottom", "back"), mats={"top": "pal_wood_fence"})
    for i in range(3):
        md.box(-0.7, PY0 - 0.3 * (3 - i), 0, 0.7, PY0, FZ * (i + 1) / 4, "pal_wood_fence", skip=("bottom", "back"))
    posts = (-3.85, -1.25, 1.25, 3.85)
    for x in posts:
        md.box(x - 0.08, PY0 + 0.07, FZ, x + 0.08, PY0 + 0.23, PZ, "pal_trim_white", skip=("bottom", "top"))
    md.box(-PX, PY0 + 0.05, PZ - 0.2, PX, PY0 + 0.25, PZ, "pal_trim_white", skip=("top",))
    roof_slab(md, (PY0 - 0.25, PZ + 0.12), (PY1, PZ + 0.6), -PX - 0.15, PX + 0.15, "x", 0.12, roof)
    # Railings: front bays beside the steps, and both sides.
    rail_z0, rail_z1 = FZ + 0.08, FZ + 0.9
    yr = PY0 + 0.15
    bays = [((-3.85, yr), (-1.25, yr)), ((1.25, yr), (3.85, yr)),
            ((-3.85, yr), (-3.85, PY1)), ((3.85, yr), (3.85, PY1))]
    for (ax, ay), (bx, by) in bays:
        along_x = abs(bx - ax) > 1e-3
        length = abs(bx - ax) if along_x else abs(by - ay)
        for z0, z1 in ((rail_z0, rail_z0 + 0.06), (rail_z1 - 0.06, rail_z1)):
            if along_x:
                md.box(min(ax, bx), ay - 0.035, z0, max(ax, bx), ay + 0.035, z1, "pal_trim_white", skip=("left", "right"))
            else:
                md.box(ax - 0.035, min(ay, by), z0, ax + 0.035, max(ay, by), z1, "pal_trim_white", skip=("front", "back"))
        n = int(length / 0.3)
        for k in range(1, n):
            f = k / n
            x, y = ax + (bx - ax) * f, ay + (by - ay) * f
            md.box(x - 0.022, y - 0.022, rail_z0 + 0.06, x + 0.022, y + 0.022, rail_z1 - 0.06, "pal_trim_white", skip=("bottom", "top"))
    # Front door.
    md.box(-0.6, -D - 0.05, FZ, 0.6, -D, FZ + 2.35, "pal_trim_white", skip=("back", "bottom"))
    md.box(-0.47, -D - 0.08, FZ + 0.02, 0.47, -D - 0.05, FZ + 2.2, "pal_shutter", skip=("back", "bottom"))
    # Windows.
    front = wall_frame((0, -D, 0), (0, -1, 0), (1, 0, 0))
    back = wall_frame((0, D, 0), (0, 1, 0), (-1, 0, 0))
    left = wall_frame((-W, 0, 0), (-1, 0, 0), (0, -1, 0))
    right = wall_frame((W, 0, 0), (1, 0, 0), (0, 1, 0))
    for x in (-2.6, 0.0, 2.6):
        window(md, front, x, 4.75)
        window(md, back, x, 4.75)
    for x in (-2.6, 2.6):
        window(md, front, x, 2.0)
        window(md, back, x, 2.0)
    for fr in (left, right):
        for x in (-1.6, 1.6):
            window(md, fr, x, 4.75, shutters=False)
            window(md, fr, x, 2.0, shutters=False)
    return md.finish()


def x_brace(md, cx, y, z0, z1, half_w, mat="pal_trim_white"):
    """White X across a door: two diagonal boards from corner to corner."""
    w, h = 2 * half_w, z1 - z0
    length = math.hypot(w, h) - 0.12
    a = math.atan2(h, w)
    for s in (1, -1):
        m = Matrix.Translation((cx, y, (z0 + z1) / 2)) @ Matrix.Rotation(-s * a, 4, "Y")
        md.box(-length / 2, -0.03, -0.07, length / 2, 0.0, 0.07, mat, skip=("back",), m=m)


def door_frame(md, x0, x1, z0, z1, y, b=0.15):
    md.box(x0 - b, y - 0.05, z0, x0, y, z1 + b, "pal_trim_white", skip=("back", "bottom"))
    md.box(x1, y - 0.05, z0, x1 + b, y, z1 + b, "pal_trim_white", skip=("back", "bottom"))
    md.box(x0, y - 0.05, z1, x1, y, z1 + b, "pal_trim_white", skip=("back", "left", "right"))


def barn(name):
    md = Model(name, "building")
    W, L, EZ, KX, KZ, RZ = 5.0, 7.0, 4.6, 3.7, 7.0, 8.4
    md.box(-W, -L, 0, W, L, EZ, "pal_barn_red", skip=("bottom", "top"))
    prof = [(W, EZ), (KX, KZ), (0, RZ), (-KX, KZ), (-W, EZ)]
    for sy in (-1, 1):
        md.poly([(x, sy * L, z) for x, z in prof], "pal_barn_red", hint=(0, sy, 0))
    t = 0.16
    s1 = (KZ - EZ) / (W - KX)
    for sx in (-1, 1):
        roof_slab(md, (sx * (W + 0.3), EZ + t - 0.3 * s1), (sx * KX, KZ + t), -L - 0.4, L + 0.4, "y", t, "pal_roof_metal")
        roof_slab(md, (sx * KX, KZ + t), (0.0, RZ + t), -L - 0.4, L + 0.4, "y", t, "pal_roof_metal")
    for sx in (-1, 1):
        for sy in (-1, 1):
            md.box(sx * W - 0.1, sy * L - 0.1, 0, sx * W + 0.1, sy * L + 0.1, EZ, "pal_trim_white", skip=("bottom", "top"))
    # Main door with white frame, X braces, centre stile and mid rail.
    y = -L
    md.box(-1.8, y - 0.06, 0, 1.8, y, 3.8, "pal_barn_red", skip=("back", "bottom"))
    door_frame(md, -1.8, 1.8, 0, 3.8, y - 0.02)
    for cx in (-0.9, 0.9):
        x_brace(md, cx, y - 0.06, 0.1, 3.7, 0.85)
    md.box(-0.07, y - 0.1, 0, 0.07, y - 0.06, 3.8, "pal_trim_white", skip=("back", "bottom"))
    # Hayloft door.
    md.box(-0.8, y - 0.05, 5.0, 0.8, y, 6.4, "pal_barn_red", skip=("back",))
    door_frame(md, -0.8, 0.8, 5.0, 6.4, y - 0.02, b=0.12)
    md.box(-0.92, y - 0.07, 4.88, 0.92, y, 5.0, "pal_trim_white", skip=("back",))
    x_brace(md, 0.0, y - 0.05, 5.05, 6.35, 0.75)
    # Side windows (small, four panes).
    for sx, fr in ((-1, wall_frame((-W, 0, 0), (-1, 0, 0), (0, -1, 0))), (1, wall_frame((W, 0, 0), (1, 0, 0), (0, 1, 0)))):
        for yy in (-4.0, 0.0, 4.0):
            window(md, fr, yy, 3.0, w=0.9, h=0.9, shutters=False)
    # Open lean-to on +X.
    roof_slab(md, (W + 4.3, 2.75 + t), (W, 3.9 + t), -5.3, 5.3, "y", t, "pal_roof_metal")
    for yy in (-5.0, -1.7, 1.7, 5.0):
        md.box(8.91, yy - 0.09, 0, 9.09, yy + 0.09, 2.85, "pal_wood_pole", skip=("bottom", "top"))
    md.box(8.92, -5.1, 2.65, 9.08, 5.1, 2.85, "pal_wood_pole")
    # Cupola on the ridge.
    md.box(-0.6, -0.6, RZ - 0.4, 0.6, 0.6, RZ + 0.7, "pal_trim_white", skip=("bottom", "top"))
    base = [(-0.78, -0.78), (0.78, -0.78), (0.78, 0.78), (-0.78, 0.78)]
    apex = (0, 0, RZ + 1.35)
    for i in range(4):
        a, b = base[i], base[(i + 1) % 4]
        md.poly([(a[0], a[1], RZ + 0.7), (b[0], b[1], RZ + 0.7), apex], "pal_roof_metal", center=(0, 0, RZ + 0.8))
    md.poly([(x, y_, RZ + 0.7) for x, y_ in base], "pal_trim_white", hint=(0, 0, -1))
    return md.finish()


def silo(name):
    md = Model(name, "building")
    md.cylinder(2.0, 2.0, 0.0, 9.0, 14, "pal_roof_metal", cap_top=False)
    md.cylinder(2.1, 0.0, 9.0, 10.4, 14, "pal_roof_metal", cap_top=False, cap_bottom=True)
    for z in (2.5, 5.0, 7.5):
        md.cylinder(2.05, 2.05, z, z + 0.12, 14, "pal_metal", cap_top=False)
    for x in (-0.25, 0.25):
        md.box(x - 0.03, -2.12, 0.4, x + 0.03, -2.06, 9.0, "pal_metal", skip=("back", "bottom"))
    return md.finish()


def fence_picket(name, posts_only=False):
    md = Model(name, "prop")
    md.box(-0.045, -0.045, 0, 0.045, 0.045, 1.1, "pal_trim_white", skip=("bottom",))
    if posts_only:
        return md.finish()
    for z0 in (0.25, 0.75):
        md.box(0.045, 0.01, z0, 2.0 - 0.045, 0.05, z0 + 0.07, "pal_trim_white", skip=("left", "right"))
    prof = [(-0.0375, 0.05), (0.0375, 0.05), (0.0375, 0.95), (0.0, 1.03), (-0.0375, 0.95)]
    for k in range(9):
        x = 0.2 + k * 0.2
        md.prism([(p + x, z) for p, z in prof], -0.01, 0.01, "y", "pal_trim_white", skip_edges=(0,))
    return md.finish()


def fence_rail(name, posts_only=False):
    md = Model(name, "prop")
    md.box(-0.07, -0.07, 0, 0.07, 0.07, 1.3, "pal_wood_fence", skip=("bottom",))
    if posts_only:
        return md.finish()
    for zc in (0.38, 0.72, 1.06):
        md.box(0.07, -0.12, zc - 0.07, 3.0 - 0.07, -0.07, zc + 0.07, "pal_wood_fence", skip=("left", "right", "back"))
    return md.finish()


def power_pole(name, transformer=False):
    md = Model(name, "prop")
    md.cylinder(0.15, 0.11, 0.0, 9.5, 8, "pal_wood_pole")
    md.box(-1.2, -0.06, 8.75, 1.2, 0.06, 8.9, "pal_wood_pole")
    for s in (-1, 1):  # diagonal braces
        m = Matrix.Translation((s * 0.33, -0.08, 8.48)) @ Matrix.Rotation(s * math.radians(-40), 4, "Y")
        md.box(-0.4, -0.015, -0.025, 0.4, 0.015, 0.025, "pal_metal", m=m)
    for (x, _y, z) in POLE_WIRE_POINTS:
        md.cylinder(0.05, 0.035, z - 0.18, z, 6, "pal_glass")
    if transformer:
        m = Matrix.Translation((0, -0.42, 0))
        md.cylinder(0.26, 0.26, 7.2, 8.1, 8, "pal_metal", cap_top=True, cap_bottom=True, m=m)
        md.box(-0.05, -0.2, 7.6, 0.05, -0.1, 7.75, "pal_metal")
    return md.finish()


def street_light(name):
    md = Model(name, "prop")
    md.cylinder(0.11, 0.07, 0.0, 7.2, 8, "pal_metal")
    md.box(-0.04, -1.8, 7.0, 0.04, 0.0, 7.1, "pal_metal")
    md.box(-0.17, -2.35, 6.92, 0.17, -1.6, 7.15, "pal_metal")
    md.poly([(-0.13, -2.3, 6.915), (0.13, -2.3, 6.915), (0.13, -1.65, 6.915), (-0.13, -1.65, 6.915)], "pal_lamp_glass", hint=(0, 0, -1))
    return md.finish()


def hay_bale(name):
    md = Model(name, "prop")
    m = Matrix.Translation((0, 0, 0.7)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
    md.cylinder(0.7, 0.7, -0.6, 0.6, 12, "pal_hay", cap_top=True, cap_bottom=True, m=m)
    return md.finish()


def mailbox(name):
    md = Model(name, "prop")
    md.box(-0.05, -0.05, 0, 0.05, 0.05, 1.0, "pal_wood_pole", skip=("bottom",))
    md.box(-0.13, -0.26, 1.0, 0.13, 0.26, 1.16, "pal_metal", skip=("top",))
    arc = [(0.13 * math.cos(a), 1.16 + 0.13 * math.sin(a)) for a in [math.pi * k / 4 for k in range(5)]]
    md.prism(arc, -0.26, 0.26, "y", "pal_metal", skip_edges=(len(arc) - 1,))
    md.box(0.13, 0.05, 1.05, 0.15, 0.09, 1.36, "pal_paint_red")
    md.box(0.13, 0.09, 1.27, 0.15, 0.24, 1.36, "pal_paint_red")
    return md.finish()


# ------------------------------------------------------------------ main

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def export(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    path = os.path.join(OUT_DIR, obj.name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_yup=True, export_apply=True, export_materials="EXPORT")
    print("exported", os.path.relpath(path, REPO))


def main():
    reset_scene()
    os.makedirs(OUT_DIR, exist_ok=True)
    models = [
        house("house_a_green", "pal_siding_green", "pal_roof_dark"),
        house("house_a_blue", "pal_siding_blue", "pal_roof_dark"),
        house("house_a_white", "pal_siding_white", "pal_roof_metal"),
        barn("barn_a"),
        silo("silo_a"),
        fence_picket("fence_picket"),
        fence_picket("fence_picket_post", posts_only=True),
        fence_rail("fence_rail"),
        fence_rail("fence_rail_post", posts_only=True),
        power_pole("power_pole"),
        power_pole("power_pole_tx", transformer=True),
        street_light("street_light"),
        hay_bale("hay_bale"),
        mailbox("mailbox"),
    ]
    for obj in models:
        export(obj)
    x = 0.0
    for obj in models:  # lay out side by side for editing
        obj.location.x = x
        x += obj.dimensions.x + 3.0
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-3.0, 0.0, 0.9))
    ref = bpy.context.active_object
    ref.name = "ref_human_1_8m"
    ref.scale = (0.45, 0.25, 1.8)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH, compress=True)
    print("saved", os.path.relpath(BLEND_PATH, REPO))


main()
