"""Builds the Phase 1 nature kit in Blender and exports one .glb per model.

Run from the repo root:
    blender -b --factory-startup --python source_art/nature/build_nature_kit.py

Outputs:
    world/kits/nature/<name>.glb      game models (Godot imports these)
    source_art/nature/nature_kit.blend  editable source (Git LFS)

Style (docs/STYLE_BIBLE.md, docs/REFERENCES.md): chunky low-poly, flat shading, materials
named after palette entries (pal_*), base-centre origins, metres, facing -Y in Blender
(-Z in Godot). Triangle budgets (docs/BUDGETS.md): tree <= 300, rock <= 100, bush <= 80,
ground plants (ferns, flowers) <= 60.
Every model is generated from a fixed seed, so re-running gives the same result.
"""

import math
import os
import random

import bmesh
import bpy
from mathutils import Vector, noise

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(REPO, "world", "kits", "nature")
BLEND_PATH = os.path.join(REPO, "source_art", "nature", "nature_kit.blend")

# Preview colours only; Godot swaps in shared/materials/pal_<name>.tres by material name.
PALETTE = {
    "pal_trunk": "6E4E36",
    "pal_foliage_round": "5F8240",
    "pal_foliage_dark": "40602F",
    "pal_autumn": "E0903A",
    "pal_pine": "33503D",
    "pal_rock_light": "B4AFA6",
    "pal_rock_dark": "6F6A64",
    "pal_snow": "F2F4F6",
    "pal_grass_dark": "4F6B3A",
    "pal_paint_red": "B8322E",
    "pal_trim_white": "F4F4F0",
    "pal_paint_yellow": "E8B83A",
}

BUDGET = {"tree": 300, "pine": 300, "rock": 100, "bush": 80, "plant": 60}


# ------------------------------------------------------------------ helpers

def material(name):
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    mat = bpy.data.materials.new(name)
    h = PALETTE[name]
    rgb = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    # sRGB -> linear for the preview colour.
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb]
    mat.diffuse_color = (*lin, 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*lin, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.85
    return mat


class Builder:
    """Accumulates parts into one bmesh with per-face material indices."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.mats = []

    def _mat_index(self, mat_name):
        if mat_name not in self.mats:
            self.mats.append(mat_name)
        return self.mats.index(mat_name)

    def add(self, geom_fn, mat_name, matrix=None, jitter=0.0, rng=None, squash=(1, 1, 1)):
        """geom_fn(bm) creates geometry in a temp bmesh; it is transformed and merged."""
        tmp = bmesh.new()
        geom_fn(tmp)
        # One noise offset per part, from the model's seed, so every model gets its own shape.
        offset = Vector((rng.uniform(0, 100), rng.uniform(0, 100), rng.uniform(0, 100))) if rng else Vector()
        for v in tmp.verts:
            co = v.co.copy()
            co = Vector((co.x * squash[0], co.y * squash[1], co.z * squash[2]))
            if jitter > 0.0 and rng is not None:
                # Position-keyed noise keeps shared vertices welded.
                n = noise.noise_vector(co * 1.7 + offset)
                co += Vector(n) * jitter
            if matrix is not None:
                co = matrix @ co
            v.co = co
        idx = self._mat_index(mat_name)
        for f in tmp.faces:
            f.material_index = idx
        mesh = bpy.data.meshes.new("tmp")
        tmp.to_mesh(mesh)
        tmp.free()
        self.bm.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)

    def finish(self, kind):
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces[:])
        tris = len(self.bm.faces)
        if tris > BUDGET[kind]:
            raise RuntimeError(f"{self.name}: {tris} triangles > budget {BUDGET[kind]}")
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for p in mesh.polygons:
            p.use_smooth = False  # flat shading
        for m in self.mats:
            mesh.materials.append(material(m))
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        print(f"built {self.name}: {tris} tris, materials {self.mats}")
        return obj


def ico(radius, subdiv=2):
    """bmesh icosphere: subdivisions=1 is the 20-face icosahedron, 2 gives 80 faces."""
    def make(bm):
        bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
    return make


def cone(r_bottom, r_top, depth, segments, cap_bottom=True):
    def make(bm):
        bmesh.ops.create_cone(bm, cap_ends=cap_bottom, cap_tris=True, segments=segments,
                              radius1=r_bottom, radius2=r_top, depth=depth)
    return make


def trs(loc=(0, 0, 0), rot_z=0.0, tilt=(0.0, 0.0), scale=1.0):
    from mathutils import Matrix
    m = Matrix.Translation(Vector(loc))
    m = m @ Matrix.Rotation(rot_z, 4, "Z")
    m = m @ Matrix.Rotation(tilt[0], 4, "X") @ Matrix.Rotation(tilt[1], 4, "Y")
    m = m @ Matrix.Scale(scale, 4)
    return m


# ------------------------------------------------------------------ models
# v2 (2026-12-26) follows docs/new_references/nature: tall slender pines with bare lower
# trunks and ragged drooping branch tiers; tall forked broadleaf trees with open canopies of
# small clusters; big light boulders with flat facets and layered slabs; airy bushes, ferns
# and flower patches.

def fan(length, width, droop, lift, thick, top=True):
    """One drooping branch spray along +X from the trunk: a flat 4-triangle wedge
    (top or bottom half), like the layered pine branches in the references."""
    def make(bm):
        root = bm.verts.new((0.08, 0.0, 0.05 if top else -thick))
        left = bm.verts.new((length * 0.55, width / 2, lift if top else lift - thick))
        right = bm.verts.new((length * 0.55, -width / 2, lift if top else lift - thick))
        tip = bm.verts.new((length, 0.0, -droop))
        if top:
            bm.faces.new((root, tip, left))
            bm.faces.new((root, right, tip))
        else:
            bm.faces.new((root, left, tip))
            bm.faces.new((root, tip, right))
    return make


def pine(name, seed, height, snow=False, young=False):
    """Conifer: straight tapered trunk, bare lower part, then tiers of 3-4 drooping branch
    fans that shrink toward a spiky top. Young pines keep branches almost to the ground."""
    rng = random.Random(seed)
    b = Builder(name)
    trunk_r = max(0.08, height * 0.022)
    b.add(cone(trunk_r, 0.03, height * 0.96, 6, cap_bottom=False), "pal_trunk", trs((0, 0, height * 0.48)))
    bare = height * (0.12 if young else 0.36)
    top = height * 0.93
    tiers = 8 if young else 12
    for t in range(tiers):
        f = t / (tiers - 1)
        z = bare + (top - bare) * f
        reach = (height * (0.24 if young else 0.19)) * (1.0 - f * 0.78) * rng.uniform(0.85, 1.15)
        fans = 4 if f > 0.75 else 5
        a0 = rng.uniform(0, math.tau)
        for k in range(fans):
            a = a0 + k * math.tau / fans + rng.uniform(-0.35, 0.35)
            L = reach * rng.uniform(0.8, 1.15)
            geo = dict(length=L, width=L * 0.95, droop=L * 0.42, lift=L * 0.08, thick=L * 0.12)
            m = trs((0, 0, z + rng.uniform(-0.2, 0.2) * reach), rot_z=a)
            b.add(fan(**geo, top=True), "pal_snow" if (snow and f > 0.15) else "pal_pine", m)
            b.add(fan(**geo, top=False), "pal_pine", m)
    b.add(cone(height * 0.035, 0.0, height * 0.1, 5, cap_bottom=False), "pal_snow" if snow else "pal_pine",
          trs((0, 0, top + height * 0.04)))
    return b.finish("pine")


def round_tree(name, seed, height, crown, autumn=False):
    """Broadleaf tree: tall thin trunk forking into three limbs, open canopy of small
    faceted leaf clusters at the limb ends and around the top (two greens, or autumn)."""
    rng = random.Random(seed)
    b = Builder(name)
    trunk_h = height * 0.46
    b.add(cone(height * 0.022, height * 0.013, trunk_h, 6, cap_bottom=False), "pal_trunk", trs((0, 0, trunk_h / 2)))
    leaf_a = "pal_autumn" if autumn else "pal_foliage_round"
    leaf_b = "pal_autumn" if autumn else "pal_foliage_dark"
    tips = []
    a0 = rng.uniform(0, math.tau)
    for k in range(3):
        a = a0 + k * math.tau / 3 + rng.uniform(-0.4, 0.4)
        tilt = rng.uniform(0.35, 0.6)
        L = height * rng.uniform(0.28, 0.36)
        base = Vector((0, 0, trunk_h - 0.2))
        d = Vector((math.cos(a) * math.sin(tilt), math.sin(a) * math.sin(tilt), math.cos(tilt)))
        b.add(cone(height * 0.012, height * 0.005, L, 5, cap_bottom=False), "pal_trunk",
              trs(tuple(base + d * (L / 2)), rot_z=a, tilt=(0.0, tilt)))
        tips.append(base + d * L)
    centres = [(t, crown * rng.uniform(0.46, 0.55)) for t in tips]
    top_c = Vector((0, 0, trunk_h + height * 0.42))
    centres.append((top_c, crown * 0.55))
    for k in range(8):
        a = k * math.tau / 8 + rng.uniform(-0.3, 0.3)
        r = crown * rng.uniform(0.45, 0.9)
        c = Vector((math.cos(a) * r, math.sin(a) * r, trunk_h + height * rng.uniform(0.14, 0.44)))
        centres.append((c, crown * rng.uniform(0.42, 0.52)))
    for i, (c, r) in enumerate(centres):
        b.add(ico(r, subdiv=1), leaf_a if i % 3 else leaf_b, trs(tuple(c), rot_z=rng.uniform(0, math.tau)),
              jitter=r * 0.18, rng=rng, squash=(1.0, 1.0, rng.uniform(0.62, 0.78)))
    return b.finish("tree")


def flat_top(make, cut):
    """Wraps a geometry builder and flattens everything above `cut` (local z) into a facet."""
    def wrapped(bm):
        make(bm)
        for v in bm.verts:
            if v.co.z > cut:
                v.co.z = cut + (v.co.z - cut) * 0.15
    return wrapped


def rock(name, seed, size, dark=False, flat=1.0):
    """Boulder: big smooth facets, a flattened top, half sunk (the scatter sinks it more)."""
    rng = random.Random(seed)
    b = Builder(name)
    sx = size * rng.uniform(1.15, 1.5)
    sy = size * rng.uniform(0.85, 1.1)
    sz = size * rng.uniform(0.6, 0.8) * flat
    b.add(flat_top(ico(1.0, subdiv=2), 0.55), "pal_rock_dark" if dark else "pal_rock_light",
          trs((0, 0, sz * 0.5), rot_z=rng.uniform(0, math.tau)), jitter=0.2, rng=rng, squash=(sx, sy, sz))
    return b.finish("rock")


def rock_slab(name, seed, size):
    """Layered outcrop: three stacked, offset slabs with jittered corners."""
    rng = random.Random(seed)
    b = Builder(name)
    z = 0.0
    for k in range(3):
        w = size * (1.0 - k * 0.22) * rng.uniform(0.9, 1.1)
        d = size * 0.65 * (1.0 - k * 0.18)
        h = size * rng.uniform(0.22, 0.3)
        def cube(bm):
            bmesh.ops.create_cube(bm, size=1.0)
        b.add(cube, "pal_rock_light",
              trs((rng.uniform(-0.1, 0.1) * size, rng.uniform(-0.1, 0.1) * size, z + h / 2), rot_z=rng.uniform(-0.3, 0.3)),
              jitter=0.12, rng=rng, squash=(w, d, h))
        z += h * 0.9
    return b.finish("rock")


def bush(name, seed, size):
    """Airy bush: three overlapping small leaf clusters."""
    rng = random.Random(seed)
    b = Builder(name)
    for k in range(3):
        a = k * math.tau / 3 + rng.uniform(-0.4, 0.4)
        r = size * rng.uniform(0.5, 0.65)
        c = (math.cos(a) * size * 0.35, math.sin(a) * size * 0.35, r * 0.8 + k * size * 0.12)
        b.add(ico(r, subdiv=1), "pal_foliage_dark" if k == 1 else "pal_foliage_round",
              trs(c, rot_z=rng.uniform(0, math.tau)), jitter=r * 0.2, rng=rng, squash=(1.0, 1.0, 0.8))
    return b.finish("bush")


def fern(name, seed, size):
    """Ground fern: seven arching fronds (top and bottom fans) from one root."""
    rng = random.Random(seed)
    b = Builder(name)
    for k in range(7):
        a = k * math.tau / 7 + rng.uniform(-0.3, 0.3)
        L = size * rng.uniform(0.8, 1.1)
        geo = dict(length=L, width=L * 0.42, droop=L * 0.15, lift=L * 0.45, thick=L * 0.04)
        m = trs((0, 0, 0.02), rot_z=a)
        b.add(fan(**geo, top=True), "pal_foliage_round", m)
        b.add(fan(**geo, top=False), "pal_foliage_dark", m)
    return b.finish("plant")


def flowers(name, seed, head_mat, count=7, spread=0.45):
    """Flower patch: small four-sided heads on thin crossed stems."""
    rng = random.Random(seed)
    b = Builder(name)
    for k in range(count):
        x, y = rng.uniform(-spread, spread), rng.uniform(-spread, spread)
        h = rng.uniform(0.22, 0.38)
        def stem(bm, h=h):
            v = [bm.verts.new(p) for p in ((-0.012, 0, 0), (0.012, 0, 0), (0, 0, h))]
            bm.faces.new(v)
            w = [bm.verts.new(p) for p in ((0, -0.012, 0), (0, 0.012, 0), (0, 0, h))]
            bm.faces.new(w)
        b.add(stem, "pal_grass_dark", trs((x, y, 0)))
        b.add(cone(0.045, 0.0, 0.05, 4, cap_bottom=False), head_mat, trs((x, y, h + 0.02), rot_z=rng.uniform(0, math.tau)))
    return b.finish("plant")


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
        round_tree("tree_round_a", 11, 10.0, 2.0),
        round_tree("tree_round_b", 23, 8.5, 1.8),
        round_tree("tree_round_c", 37, 12.0, 2.3),
        round_tree("tree_autumn_a", 41, 9.5, 1.9, autumn=True),
        pine("pine_a", 51, 16.0),
        pine("pine_b", 63, 12.5),
        pine("pine_c", 77, 21.0),
        pine("pine_snow_a", 81, 16.0, snow=True),
        pine("pine_young_a", 89, 4.5, young=True),
        rock("rock_a", 91, 0.6),
        rock("rock_b", 103, 1.0),
        rock("rock_c", 117, 1.6, dark=True),
        rock("rock_flat_a", 121, 1.3, flat=0.55),
        rock_slab("rock_slab_a", 127, 2.6),
        bush("bush_a", 131, 1.0),
        bush("bush_b", 143, 0.75),
        fern("fern_a", 151, 0.7),
        flowers("flowers_red", 161, "pal_paint_red"),
        flowers("flowers_white", 167, "pal_trim_white"),
        flowers("flowers_yellow", 173, "pal_paint_yellow"),
    ]
    for obj in models:
        export(obj)
    # Lay the models out in a row for editing, plus a 1.8 m human-scale reference.
    for i, obj in enumerate(models):
        obj.location.x = i * 4.0
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-3.0, 0.0, 0.9))
    ref = bpy.context.active_object
    ref.name = "ref_human_1_8m"
    ref.scale = (0.45, 0.25, 1.8)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH, compress=True)
    print("saved", os.path.relpath(BLEND_PATH, REPO))


main()
