"""Builds the player character (one body, three outfits, rig and animations) and exports a .glb.

Run from the repo root:
    blender -b --factory-startup --python source_art/characters/build_traveller.py

Outputs:
    player/character/traveller.glb          game model (Godot imports this)
    source_art/characters/traveller.blend   editable source (Git LFS)

Style (docs/master_reference PDF, page 46 and the people line-up; docs/new_references/people):
blocky people with realistic proportions. Box head slightly taller than wide with small built
face parts (dark eyes, brows, wedge nose, box ears, mouth line), blocky hair, tapered box torso,
straight box limbs, mitten hands, box shoes, muted clothes. Our own design in that style.

Rig: 18 bones, rigid-weighted head/hands/feet, limbs lofted from 4-vertex rings with 50/50
weights at knees, elbows and waist so joints never open. Animations (30 fps):
    idle  3.0 s loop   breathing, small sway
    walk  1.0 s loop   left foot contact at t=0, right at t=0.5 (the game seeks by stride phase)
    run   1.0 s loop   same contact timing as walk
    fall  1.0 s pose   arms out, legs tucked
    ride  1.0 s pose   astride a motorbike: knees on the tank, feet on the pegs, hands on the
                       bars, leaning forward. Hips stay at standing height, so with the model's
                       origin on the ground the seat should be ~0.84 m up (vehicles/bike).
    drive 1.0 s pose   in a car seat: thighs level, shins down, hands forward to the wheel
                       (IK in the game puts hands on the wheel and feet on the pedals).
    ride_stop 1.0 s pose  stopped on the bike: as ride, but the left foot is down on the
                       ground (the bike leans 8 degrees onto it); the game blends it in.
Hip height of walk/run/idle is solved so the lowest sole touches the ground (feet stay planted).

Metres, origin at the feet, character faces +Y in Blender (-Z in Godot). Budget: 3k triangles
for the visible model (head + one outfit + backpack).
"""

import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_PATH = os.path.join(REPO, "player", "character", "traveller.glb")
BLEND_PATH = os.path.join(REPO, "source_art", "characters", "traveller.blend")

# Preview colours only; Godot swaps in shared/materials/pal_<name>.tres by material name.
PALETTE = {
    "pal_skin_mid": "B97A57",
    "pal_ink": "2B2438",
    "pal_hair_dark": "2E2620",
    "pal_cloth_white": "E4E2DC",
    "pal_cloth_denim": "4C5F7C",
    "pal_cloth_dark": "3A3F4B",
    "pal_cloth_olive": "5F6142",
    "pal_cloth_navy": "2E3850",
    "pal_cloth_khaki": "A8956F",
    "pal_cloth_rust": "9A5034",
    "pal_leather_brown": "6A4630",
    "pal_rubber": "2A2A2C",
}

BUDGET = 3000
FPS = 30

# name, parent, head, tail (Blender coordinates). Left side is -X (character faces +Y).
BONES = [
    ("root", None, (0, 0, 0), (0, 0.25, 0)),
    ("hips", "root", (0, 0, 0.94), (0, 0, 1.06)),
    ("spine", "hips", (0, 0, 1.06), (0, 0, 1.24)),
    ("chest", "spine", (0, 0, 1.24), (0, 0, 1.45)),
    ("neck", "chest", (0, 0, 1.45), (0, 0, 1.54)),
    ("head", "neck", (0, 0, 1.54), (0, 0, 1.80)),
]
ARM_X = 0.255
LEG_X = 0.10
HIP_Z, KNEE_Z, ANKLE_Z = 0.92, 0.48, 0.085
for _s, _sx in (("l", -1), ("r", 1)):
    BONES += [
        (f"upper_arm_{_s}", "chest", (_sx * ARM_X, 0, 1.41), (_sx * ARM_X, 0, 1.12)),
        (f"forearm_{_s}", f"upper_arm_{_s}", (_sx * ARM_X, 0, 1.12), (_sx * ARM_X, 0, 0.86)),
        (f"hand_{_s}", f"forearm_{_s}", (_sx * ARM_X, 0, 0.86), (_sx * ARM_X, 0, 0.72)),
        (f"thigh_{_s}", "hips", (_sx * LEG_X, 0, HIP_Z), (_sx * LEG_X, 0, KNEE_Z)),
        (f"shin_{_s}", f"thigh_{_s}", (_sx * LEG_X, 0, KNEE_Z), (_sx * LEG_X, 0, ANKLE_Z)),
        (f"foot_{_s}", f"shin_{_s}", (_sx * LEG_X, 0, ANKLE_Z), (_sx * LEG_X, 0.15, 0.03)),
    ]
BONE_NAMES = [b[0] for b in BONES]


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


class Part:
    """One skinned mesh object built face by face. Every face carries per-vertex bone weights."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.deform = self.bm.verts.layers.deform.verify()
        self.mats = []

    def _mi(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def poly(self, pts, mat, weights, hint=None, center=None):
        """pts: corner positions; weights: one {bone: w} for all corners, or a list per corner."""
        pts = [Vector(p) for p in pts]
        if isinstance(weights, dict):
            weights = [weights] * len(pts)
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
            weights = list(reversed(weights))
        verts = []
        for p, w in zip(pts, weights):
            v = self.bm.verts.new(p)
            for bone, value in w.items():
                v[self.deform][BONE_NAMES.index(bone)] = value
            verts.append(v)
        f = self.bm.faces.new(verts)
        f.material_index = self._mi(mat)

    def box(self, x0, y0, z0, x1, y1, z1, mat, bone, skip=(), mats=None, m=None):
        """bone: a bone name (rigid) or a function position -> weights (follows a loft).
        Weighted boxes are cut at the torso ring heights so they bend with the torso."""
        if callable(bone) and m is None:
            cuts = [z for z in TORSO_CUTS if z0 + 1e-4 < z < z1 - 1e-4]
            if cuts:
                zs = [z0] + cuts + [z1]
                for i, (a, b) in enumerate(zip(zs, zs[1:])):
                    sk = set(skip)
                    if i > 0:
                        sk.add("bottom")
                    if i < len(zs) - 2:
                        sk.add("top")
                    self.box(x0, y0, a, x1, y1, b, mat, bone, skip=tuple(sk), mats=mats)
                return
        c = {
            "bottom": ([(x0, y0, z0), (x0, y1, z0), (x1, y1, z0), (x1, y0, z0)], (0, 0, -1)),
            "top": ([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], (0, 0, 1)),
            "front": ([(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], (0, 1, 0)),
            "back": ([(x1, y0, z0), (x0, y0, z0), (x0, y0, z1), (x1, y0, z1)], (0, -1, 0)),
            "left": ([(x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1)], (-1, 0, 0)),
            "right": ([(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)], (1, 0, 0)),
        }
        for face, (pts, hint) in c.items():
            if face in skip:
                continue
            hint = Vector(hint)
            if m is not None:
                pts = [m @ Vector(p) for p in pts]
                hint = m.to_3x3() @ hint
            w = [bone(Vector(q)) for q in pts] if callable(bone) else {bone: 1.0}
            self.poly(pts, (mats or {}).get(face, mat), w, hint=hint)

    def hull(self, pts, mat, bone):
        """Convex solid from points (used for the chamfered head and the shoe toes)."""
        tmp = bmesh.new()
        for p in pts:
            tmp.verts.new(p)
        bmesh.ops.convex_hull(tmp, input=tmp.verts[:])
        bmesh.ops.dissolve_limit(tmp, angle_limit=0.01, verts=tmp.verts[:], edges=tmp.edges[:])
        tmp.normal_update()
        center = sum((Vector(p) for p in pts), Vector()) / len(pts)
        for f in tmp.faces:
            corners = [v.co.copy() for v in f.verts]
            w = [bone(q) for q in corners] if callable(bone) else {bone: 1.0}
            self.poly(corners, mat, w, center=center)
        tmp.free()

    def wedge(self, profile, x0, x1, mat, bone):
        """Convex YZ profile extruded along X (nose, collars)."""
        pts = [(x, y, z) for x in (x0, x1) for (y, z) in profile]
        self.hull(pts, mat, bone)

    def loft(self, cx, cy, rings, cap_bottom=None, cap_top=None):
        """Vertical loft of axis-aligned rectangles.
        rings: [(z, half_x, half_y, weights, mat_up)], bottom to top; mat_up colours the band to
        the next ring. Two rings at the same z make a flat step (cuffs, hems)."""
        def corners(r):
            z, hx, hy = r[0], r[1], r[2]
            return [(cx - hx, cy - hy, z), (cx + hx, cy - hy, z), (cx + hx, cy + hy, z), (cx - hx, cy + hy, z)]
        for a, b in zip(rings, rings[1:]):
            ca, cb = corners(a), corners(b)
            mid = Vector((cx, cy, (a[0] + b[0]) * 0.5))
            # A flat step points outward/up or down depending on which ring is larger.
            step = abs(a[0] - b[0]) < 1e-6
            mat = a[4] if not step else (a[4] if a[1] > b[1] else b[4])
            for i in range(4):
                j = (i + 1) % 4
                quad = [ca[i], ca[j], cb[j], cb[i]]
                wq = [a[3], a[3], b[3], b[3]]
                if step:
                    hint = (0, 0, 1) if a[1] > b[1] else (0, 0, -1)
                    self.poly(quad, mat, wq, hint=hint)
                else:
                    self.poly(quad, mat, wq, center=mid)
        if cap_bottom:
            r = rings[0]
            self.poly(corners(r), cap_bottom, r[3], hint=(0, 0, -1))
        if cap_top:
            r = rings[-1]
            self.poly(corners(r), cap_top, r[3], hint=(0, 0, 1))

    def tris(self):
        return sum(len(f.verts) - 2 for f in self.bm.faces)

    def to_object(self, rig):
        mesh = bpy.data.meshes.new(self.name)
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts[:], dist=1e-5)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for mat in self.mats:
            mesh.materials.append(mat)
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        for bone in BONE_NAMES:
            obj.vertex_groups.new(name=bone)
        obj.parent = rig
        mod = obj.modifiers.new("Armature", "ARMATURE")
        mod.object = rig
        return obj


# ---------------------------------------------------------------- body parts

def blend(a, b, t=0.5):
    return {a: 1.0 - t, b: t} if a != b else {a: 1.0}


def build_head(p):
    skin, ink, hair = material("pal_skin_mid"), material("pal_ink"), material("pal_hair_dark")
    h = "head"
    # Neck.
    p.box(-0.045, -0.05, 1.42, 0.045, 0.045, 1.56, skin, "neck", skip=("bottom",))
    # Head: tapered box (narrower jaw) with chamfered edges, front face at y = 0.12.
    z0, z1, yb, yf, c = 1.535, 1.79, -0.10, 0.12, 0.014
    pts = []  # three points per corner, each pulled in along two axes = chamfered edges
    for z, hx in ((z0, 0.086), (z1, 0.10)):
        dz = c if z == z0 else -c
        for sx in (-1, 1):
            x, dx = sx * hx, -sx * c
            for y in (yb, yf):
                dy = c if y == yb else -c
                pts += [(x, y + dy, z + dz), (x + dx, y, z + dz), (x + dx, y + dy, z)]
    p.hull(pts, skin, h)
    # Ears.
    for sx in (-1, 1):
        p.box(min(sx * 0.088, sx * 0.112), -0.012, 1.615, max(sx * 0.088, sx * 0.112), 0.034, 1.69, skin, h)
    # Face parts on the front (+Y) face.
    for sx in (-1, 1):
        p.box(sx * 0.042 - 0.014, yf - 0.004, 1.664, sx * 0.042 + 0.014, yf + 0.005, 1.686, ink, h,
              skip=("back",))
        p.box(sx * 0.045 - 0.027, yf - 0.004, 1.702, sx * 0.045 + 0.027, yf + 0.009, 1.716, hair, h,
              skip=("back",))
    p.wedge([(yf - 0.004, 1.676), (yf - 0.004, 1.612), (yf + 0.034, 1.612)], -0.017, 0.017, skin, h)
    p.box(-0.026, yf - 0.004, 1.586, 0.026, yf + 0.004, 1.594, ink, h, skip=("back",))
    # Blocky short hair: crown, back, sides and an angled fringe.
    p.box(-0.108, -0.115, 1.765, 0.108, 0.128, 1.822, hair, h)
    p.box(-0.108, -0.118, 1.60, 0.108, -0.06, 1.80, hair, h)
    for sx in (-1, 1):
        p.box(min(sx * 0.09, sx * 0.108), -0.09, 1.695, max(sx * 0.09, sx * 0.108), 0.07, 1.80, hair, h)
    p.wedge([(0.095, 1.79), (0.132, 1.79), (0.132, 1.765), (0.095, 1.735)], -0.10, 0.07, hair, h)


def build_shoe(p, sx, upper, sole, high=False):
    cx = sx * LEG_X
    f = f"foot_{sx < 0 and 'l' or 'r'}"
    top = 0.13 if high else 0.095
    p.box(cx - 0.06, -0.08, 0.0, cx + 0.06, 0.195, 0.026, sole, f)
    # Upper: heel block plus a lower, rounded-off toe.
    p.hull([(cx + dx, y, z) for dx in (-0.056, 0.056)
            for (y, z) in ((-0.075, 0.026), (-0.075, top), (0.06, top), (0.06, 0.026),
                           (0.19, 0.026), (0.19, 0.055), (0.15, 0.075))], upper, f)


def build_hand(p, sx, skin):
    s = "l" if sx < 0 else "r"
    cx = sx * ARM_X
    p.box(cx - 0.028, -0.047, 0.73, cx + 0.028, 0.047, 0.875, skin, f"hand_{s}")
    # Thumb on the front, turned toward the body.
    ix = cx - sx * 0.012
    p.box(ix - 0.016, 0.04, 0.785, ix + 0.016, 0.066, 0.85, skin, f"hand_{s}")


def build_arm(p, sx, sleeve, skin, short=False):
    s = "l" if sx < 0 else "r"
    ua, fa = f"upper_arm_{s}", f"forearm_{s}"
    elbow = blend(ua, fa)
    if short:  # rolled sleeves just below the elbow, bare forearm
        rings = [
            (0.86, 0.042, 0.046, {fa: 1.0}, skin),
            (1.06, 0.046, 0.050, {fa: 1.0}, skin),
            (1.06, 0.056, 0.060, {fa: 1.0}, sleeve),
            (1.10, 0.056, 0.060, {fa: 1.0}, sleeve),
            (1.13, 0.053, 0.058, elbow, sleeve),
            (1.45, 0.058, 0.064, {ua: 1.0}, sleeve),
        ]
        p.loft(sx * ARM_X, 0.0, rings, cap_bottom=skin, cap_top=sleeve)
    else:  # long sleeve with a cuff, skin wrist under it
        rings = [
            (0.86, 0.040, 0.044, {fa: 1.0}, skin),
            (0.885, 0.040, 0.044, {fa: 1.0}, skin),
            (0.885, 0.051, 0.055, {fa: 1.0}, sleeve),
            (1.13, 0.054, 0.059, elbow, sleeve),
            (1.45, 0.059, 0.065, {ua: 1.0}, sleeve),
        ]
        p.loft(sx * ARM_X, 0.0, rings, cap_bottom=skin, cap_top=sleeve)


def build_legs(p, pants):
    for sx in (-1, 1):
        s = "l" if sx < 0 else "r"
        th, sh = f"thigh_{s}", f"shin_{s}"
        rings = [
            (0.075, 0.062, 0.070, {sh: 1.0}, pants),
            (KNEE_Z, 0.068, 0.076, blend(th, sh), pants),
            (0.80, 0.082, 0.090, {th: 1.0}, pants),
            (0.95, 0.088, 0.096, blend("hips", th, 0.35), pants),
        ]
        p.loft(sx * LEG_X, 0.0, rings, cap_bottom=pants)
    # Pelvis block joining the legs.
    p.box(-0.172, -0.1, 0.86, 0.172, 0.1, 1.0, pants, "hips")


TORSO_CUTS = (1.06, 1.24, 1.40)
TORSO_WEIGHTS = [(0.86, {"hips": 1.0}), (1.06, blend("hips", "spine")),
                 (1.24, blend("spine", "chest")), (1.40, {"chest": 1.0})]


def torso_w(pos):
    """Weights of a point on the torso surface, interpolated by height like the torso loft."""
    z = pos.z
    pts = TORSO_WEIGHTS
    if z <= pts[0][0]:
        return dict(pts[0][1])
    for (za, wa), (zb, wb) in zip(pts, pts[1:]):
        if z <= zb:
            t = (z - za) / (zb - za)
            out = {}
            for b in set(wa) | set(wb):
                out[b] = wa.get(b, 0.0) * (1 - t) + wb.get(b, 0.0) * t
            return {b: v for b, v in out.items() if v > 1e-4}
    return dict(pts[-1][1])


def torso_rings(hem, mat, wide=0.0):
    def w(z):
        return torso_w(Vector((0, 0, z)))
    r = [
        (hem, 0.188 + wide, 0.112 + wide, w(hem), mat),
        (1.06, 0.178 + wide, 0.108 + wide, w(1.06), mat),
        (1.24, 0.192 + wide, 0.118 + wide, w(1.24), mat),
        (1.40, 0.205 + wide, 0.118 + wide, w(1.40), mat),
        (1.475, 0.165, 0.098, w(1.475), mat),
    ]
    return r


def build_outfit_a(p):
    """Traveller: olive field jacket over a white shirt, jeans, brown boots."""
    skin, jacket = material("pal_skin_mid"), material("pal_cloth_olive")
    shirt, jeans = material("pal_cloth_white"), material("pal_cloth_denim")
    boot, sole = material("pal_leather_brown"), material("pal_rubber")
    build_legs(p, jeans)
    rings = torso_rings(0.86, jacket, wide=0.006)
    p.loft(0.0, 0.004, rings, cap_bottom=jacket, cap_top=jacket)
    # Open front: shirt placket between the jacket fronts, then collar.
    p.box(-0.05, 0.10, 1.05, 0.05, 0.134, 1.44, shirt, torso_w, skip=("back",))
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 0.05, sx * 0.075))
        p.box(x0, 0.105, 0.87, x1, 0.139, 1.44, jacket, torso_w, skip=("back",))
        # Chest pockets with flaps, lower pockets.
        x0, x1 = sorted((sx * 0.09, sx * 0.165))
        p.box(x0, 0.11, 1.22, x1, 0.14, 1.32, jacket, torso_w, skip=("back",))
        p.box(x0 - 0.004, 0.11, 1.305, x1 + 0.004, 0.145, 1.33, jacket, torso_w, skip=("back",))
        p.box(x0, 0.11, 0.90, x1, 0.138, 1.01, jacket, torso_w, skip=("back",))
    build_collar(p, jacket)
    for sx in (-1, 1):
        build_arm(p, sx, jacket, skin)
        build_hand(p, sx, skin)
        build_shoe(p, sx, boot, sole, high=True)


def build_outfit_b(p):
    """Casual: white shirt with rolled sleeves tucked into dark trousers, belt, dark shoes."""
    skin, shirt = material("pal_skin_mid"), material("pal_cloth_white")
    pants, belt = material("pal_cloth_dark"), material("pal_leather_brown")
    shoe, sole = material("pal_ink"), material("pal_rubber")
    build_legs(p, pants)
    rings = torso_rings(0.97, shirt)
    p.loft(0.0, 0.004, rings, cap_bottom=shirt, cap_top=shirt)
    p.box(-0.196, -0.114, 0.955, 0.196, 0.114, 0.995, belt, torso_w)
    p.box(-0.022, 0.11, 0.96, 0.022, 0.12, 0.99, material("pal_cloth_khaki"), torso_w, skip=("back",))
    p.box(-0.012, 0.118, 1.0, 0.012, 0.134, 1.44, shirt, torso_w, skip=("back",))
    for sx in (-1, 1):  # breast pocket
        x0, x1 = sorted((sx * 0.07, sx * 0.14))
        if sx < 0:
            p.box(x0, 0.118, 1.24, x1, 0.136, 1.33, shirt, torso_w, skip=("back",))
    build_collar(p, shirt)
    for sx in (-1, 1):
        build_arm(p, sx, shirt, skin, short=True)
        build_hand(p, sx, skin)
        build_shoe(p, sx, shoe, sole)


def build_outfit_c(p):
    """Hiker: navy hooded sweater with a front pocket, khaki trousers, white trainers."""
    skin, top = material("pal_skin_mid"), material("pal_cloth_navy")
    pants, shoe, sole = material("pal_cloth_khaki"), material("pal_cloth_white"), material("pal_rubber")
    build_legs(p, pants)
    rings = torso_rings(0.90, top, wide=0.006)
    rings.insert(1, (0.935, 0.192, 0.116, torso_w(Vector((0, 0, 0.935))), top))
    rings[0] = (0.90, 0.194, 0.118, torso_w(Vector((0, 0, 0.90))), top)
    p.loft(0.0, 0.004, rings, cap_bottom=top, cap_top=top)
    p.box(-0.105, 0.112, 0.95, 0.105, 0.138, 1.09, top, torso_w, skip=("back",))
    # Hood bunched behind the neck, drawstrings in front.
    p.box(-0.115, -0.135, 1.40, 0.115, -0.05, 1.53, top, "chest")
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 0.08, sx * 0.115))
        p.box(x0, -0.07, 1.44, x1, 0.09, 1.52, top, "chest")
        p.box(sx * 0.03 - 0.006, 0.112, 1.30, sx * 0.03 + 0.006, 0.142, 1.43, shoe, torso_w, skip=("back",))
    for sx in (-1, 1):
        build_arm(p, sx, top, skin)
        build_hand(p, sx, skin)
        build_shoe(p, sx, shoe, sole)


def build_collar(p, mat):
    p.box(-0.085, -0.092, 1.44, 0.085, -0.048, 1.515, mat, "chest")
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 0.052, sx * 0.088))
        p.box(x0, -0.07, 1.44, x1, 0.07, 1.505, mat, "chest")
        p.wedge([(0.06, 1.505), (0.10, 1.44), (0.06, 1.44)], x0, x1, mat, "chest")


def build_backpack(p):
    pack, strap, roll = material("pal_cloth_rust"), material("pal_cloth_dark"), material("pal_cloth_khaki")
    b = "chest"
    p.box(-0.15, -0.30, 1.02, 0.15, -0.122, 1.36, pack, b)
    p.box(-0.153, -0.305, 1.30, 0.153, -0.15, 1.39, pack, b)
    p.box(-0.10, -0.33, 1.06, 0.10, -0.29, 1.22, pack, b)
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 0.15, sx * 0.18))
        p.box(x0, -0.27, 1.06, x1, -0.16, 1.24, pack, b)
        x0, x1 = sorted((sx * 0.07, sx * 0.115))
        p.box(x0, -0.13, 1.468, x1, 0.12, 1.49, strap, b)
        p.box(x0, 0.118, 1.10, x1, 0.15, 1.49, strap, torso_w)
    # Bed roll strapped on top.
    seg, r, cy, cz = 8, 0.058, -0.21, 1.45
    ring = [(cy + r * math.cos(2 * math.pi * i / seg), cz + r * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
    p.wedge(ring, -0.17, 0.17, roll, b)


# ---------------------------------------------------------------- rig

def build_rig():
    arm = bpy.data.armatures.new("traveller_rig")
    rig = bpy.data.objects.new("traveller", arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, head, tail in BONES:
        eb = arm.edit_bones.new(name)
        eb.head, eb.tail, eb.roll = head, tail, 0.0
        if parent:
            eb.parent = arm.edit_bones[parent]
        eb.use_connect = False
        eb.use_deform = name != "root"
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


# ---------------------------------------------------------------- animation

def periodic(p, pts):
    """Cosine-eased interpolation through (phase, value) points, period 1."""
    p %= 1.0
    n = len(pts)
    for i in range(n):
        a, b = pts[i], pts[(i + 1) % n]
        pa, pb = a[0], b[0] + (1.0 if i == n - 1 else 0.0)
        q = p if p >= pa else p + 1.0
        if pa <= q <= pb:
            t = (q - pa) / (pb - pa)
            t = 0.5 - 0.5 * math.cos(math.pi * t)
            return a[1] + (b[1] - a[1]) * t
    return pts[0][1]


THIGH_L, SHIN_L = HIP_Z - KNEE_Z, KNEE_Z - ANKLE_Z
SOLE = [(-0.08, -ANKLE_Z), (0.195, -ANKLE_Z)]  # heel, toe relative to the ankle (y, z)


def sole_low(t, k, g):
    """Lowest sole point below the hip joint for thigh t, knee k, foot global g (degrees)."""
    t, k, g = math.radians(t), math.radians(k), math.radians(g)
    z = -THIGH_L * math.cos(t) - SHIN_L * math.cos(t + k)
    return min(z + y * math.sin(g) + zz * math.cos(g) for y, zz in SOLE)


def leg_pose(pose, side, t, k, g):
    pose[f"thigh_{side}"] = (t, 0, 0)
    pose[f"shin_{side}"] = (k, 0, 0)
    pose[f"foot_{side}"] = (g - t - k, 0, 0)


def plant(pose, legs, lift=0.0, drop=0.0):
    rest = -HIP_Z
    low = min(sole_low(*l) for l in legs)
    pose["hips_loc"] = (0.0, 0.0, rest - low + lift - drop)


def arms(pose, swing_l, swing_r, fore_l, fore_r, out=4.0):
    pose["upper_arm_l"] = (swing_l, out, 0)
    pose["upper_arm_r"] = (swing_r, -out, 0)
    pose["forearm_l"] = (fore_l, 0, 0)
    pose["forearm_r"] = (fore_r, 0, 0)


WALK = {
    "thigh": [(0.0, 24), (0.25, 2), (0.5, -20), (0.62, -12), (0.8, 18), (0.92, 26)],
    "knee": [(0.0, -4), (0.1, -14), (0.3, -5), (0.45, -10), (0.6, -45), (0.72, -58), (0.86, -22), (0.95, -5)],
    "foot": [(0.0, 14), (0.08, 0), (0.35, 0), (0.5, -10), (0.6, -32), (0.7, -14), (0.85, 0), (0.95, 9)],
}
RUN = {
    "thigh": [(0.0, 30), (0.15, 6), (0.32, -30), (0.45, -20), (0.6, 18), (0.76, 48), (0.9, 40)],
    "knee": [(0.0, -16), (0.12, -36), (0.3, -18), (0.42, -62), (0.56, -115), (0.7, -100), (0.85, -45), (0.95, -22)],
    "foot": [(0.0, 6), (0.1, 0), (0.25, -8), (0.36, -42), (0.5, -30), (0.7, -6), (0.9, 10)],
}


def cycle_pose(p, table, run):
    pose = {}
    legs = []
    for side, off in (("l", 0.0), ("r", 0.5)):
        t = periodic(p + off, table["thigh"])
        k = periodic(p + off, table["knee"])
        g = periodic(p + off, table["foot"])
        leg_pose(pose, side, t, k, g)
        legs.append((t, k, g))
    c = math.cos(2 * math.pi * p)
    if run:
        lift = 0.035 * (0.5 - 0.5 * math.cos(4 * math.pi * (p - 0.18)))
        plant(pose, legs, lift=lift, drop=0.02)
        pose["hips"] = (0, 0, -9 * c)
        pose["spine"] = (-9, 0, 5 * c)
        pose["chest"] = (-3, 0, 8 * c)
        pose["neck"] = (6, 0, -6 * c)
        pose["head"] = (6, 0, -2 * c)
        arms(pose, -48 * c - 6, 48 * c - 6, 88 - 12 * c, 88 + 12 * c, out=7)
    else:
        plant(pose, legs)
        pose["hips"] = (0, 0, -6 * c)
        pose["spine"] = (-2, 0, 3 * c)
        pose["chest"] = (-1, 0, 5 * c)
        pose["neck"] = (1, 0, -4 * c)
        pose["head"] = (2, 0, -1 * c)
        arms(pose, -20 * c, 20 * c, 14 + 8 * max(0.0, -c), 14 + 8 * max(0.0, c))
    return pose


def idle_pose(p):
    s = math.sin(2 * math.pi * p)
    s2 = math.sin(2 * math.pi * p + 1.3)
    pose = {}
    legs = []
    for side, sx in (("l", -1), ("r", 1)):
        t, k = 2.0, -4.0
        leg_pose(pose, side, t, k, 0.0)
        legs.append((t, k, 0.0))
    plant(pose, legs)
    x, y, z = pose["hips_loc"]
    pose["hips_loc"] = (0.008 * s2, y, z - 0.004 * (1 + s))
    pose["hips"] = (0, 1.2 * s2, 0)
    pose["spine"] = (0.8 * s, -0.8 * s2, 0)
    pose["chest"] = (1.4 * s, 0, 0)
    pose["neck"] = (-1.0 * s, 0, 3 * math.sin(2 * math.pi * p + 2.0))
    pose["head"] = (-0.6 * s, 0, 0)
    arms(pose, 3 + 1.5 * s, 3 + 1.5 * s, 9 + 1.5 * s, 9 + 1.5 * s, out=5 + s)
    return pose


def fall_pose(_p):
    pose = {}
    leg_pose(pose, "l", 32, -62, -8)
    leg_pose(pose, "r", -8, -34, -14)
    pose["hips_loc"] = (0, 0, 0.0)
    pose["spine"] = (-4, 0, 0)
    pose["chest"] = (-2, 0, 0)
    pose["head"] = (6, 0, 0)
    arms(pose, 18, 8, 28, 22, out=24)
    return pose


def ride_pose(_p):
    pose = {}
    for side, out in (("l", 9.0), ("r", -9.0)):
        leg_pose(pose, side, 52, -100, -8)
        t, z = pose[f"thigh_{side}"][0], out
        pose[f"thigh_{side}"] = (t, z, 0)
    pose["hips_loc"] = (0, 0, 0.0)
    pose["hips"] = (-6, 0, 0)
    pose["spine"] = (-26, 0, 0)  # leans in enough that the hands reach the grips (IK)
    pose["chest"] = (-8, 0, 0)
    pose["neck"] = (20, 0, 0)
    pose["head"] = (16, 0, 0)
    # The torso leans 36 degrees, which swings the shoulders' "down" back by the same: the arms
    # rotate 92 degrees from there to point ~56 degrees forward, hands on the bars
    # (0.32 m out, 0.74 m ahead of the hips, 1.0 m up).
    arms(pose, 92, 92, 10, 10, out=11)
    return pose


def ride_stop_pose(_p):
    """Stopped on the bike: the bike leans onto the left foot (Motorbike.foot_down_lean_deg,
    8 degrees), so the left leg reaches out and down to the ground beside the bike, knee
    nearly straight; the right foot stays on its peg."""
    pose = ride_pose(_p)
    pose["thigh_l"] = (STOP_THIGH_FWD, STOP_THIGH_OUT, 0)
    pose["shin_l"] = (STOP_KNEE, 0, 0)
    pose["foot_l"] = (STOP_FOOT, 0, 0)
    return pose


def drive_pose(_p):
    """Sitting in a car seat: thighs forward and level, shins down to the pedals, back
    against a slightly reclined seat, arms forward to the wheel. In the game, IK then puts
    the hands on the wheel and the feet on the pedals (the hips stay at standing height, so
    the seat marker sits 0.92 m below the hip point)."""
    pose = {}
    for side, out in (("l", 6.0), ("r", -6.0)):
        leg_pose(pose, side, 82, -78, 0)
        pose[f"thigh_{side}"] = (82, out, 0)
    pose["hips_loc"] = (0, 0, 0.0)
    pose["hips"] = (8, 0, 0)   # reclined against the seat back
    pose["spine"] = (0, 0, 0)
    pose["chest"] = (-2, 0, 0)
    pose["neck"] = (-4, 0, 0)
    pose["head"] = (-2, 0, 0)  # eyes level on the road
    arms(pose, 58, 58, 28, 28, out=10)
    return pose


STOP_THIGH_FWD = 14.0
STOP_THIGH_OUT = 21.0
STOP_KNEE = -14.0
STOP_FOOT = 0.0


def euler_matrix(deg):
    rx, ry, rz = (math.radians(a) for a in deg)
    return Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X")


def key_action(rig, name, frames, pose_fn):
    """Keys every frame. Rotations are given about armature axes in each bone's rest frame."""
    action = bpy.data.actions.new(name)
    rig.animation_data.action = action
    for f in range(frames + 1):
        pose = pose_fn(f / frames)
        for pb in rig.pose.bones:
            pb.rotation_mode = "QUATERNION"
            bl = pb.bone.matrix_local
            head = bl.to_translation()
            rot = euler_matrix(pose.get(pb.name, (0, 0, 0)))
            m = Matrix.Translation(head) @ rot @ Matrix.Translation(-head)
            if pb.name == "hips":
                m = Matrix.Translation(Vector(pose.get("hips_loc", (0, 0, 0)))) @ m
            pb.matrix_basis = bl.inverted() @ m @ bl
            q = pb.rotation_quaternion
            if q.w < 0:
                pb.rotation_quaternion = -q
            pb.keyframe_insert("location", frame=f, group=pb.name)
            pb.keyframe_insert("rotation_quaternion", frame=f, group=pb.name)
    track = rig.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action)
    track.mute = True
    rig.animation_data.action = None
    return action


# ---------------------------------------------------------------- main

def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    rig = build_rig()

    parts = {}
    for name, fn in (("head", build_head), ("outfit_a", build_outfit_a), ("outfit_b", build_outfit_b),
                     ("outfit_c", build_outfit_c), ("backpack", build_backpack)):
        p = Part(name)
        fn(p)
        parts[name] = p.tris()
        p.to_object(rig)

    worst = max(parts["outfit_a"], parts["outfit_b"], parts["outfit_c"])
    visible = parts["head"] + worst + parts["backpack"]
    for name, n in parts.items():
        print(f"TRIS {name} {n}")
    print(f"TRIS visible_max {visible} (budget {BUDGET})")
    if visible > BUDGET:
        raise SystemExit(f"over budget: {visible} > {BUDGET}")

    rig.animation_data_create()
    key_action(rig, "idle", 90, idle_pose)
    key_action(rig, "walk", 30, lambda p: cycle_pose(p, WALK, False))
    key_action(rig, "run", 30, lambda p: cycle_pose(p, RUN, True))
    key_action(rig, "fall", 30, fall_pose)
    key_action(rig, "ride", 30, ride_pose)
    key_action(rig, "ride_stop", 30, ride_stop_pose)
    key_action(rig, "drive", 30, drive_pose)
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    os.makedirs(os.path.dirname(BLEND_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH, export_format="GLB", use_selection=False, export_apply=False,
        export_skins=True, export_animations=True, export_animation_mode="ACTIONS",
        export_force_sampling=True, export_reset_pose_bones=True, export_def_bones=False,
        export_morph=False, export_yup=True,
    )
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print("EXPORTED", OUT_PATH)


main()
