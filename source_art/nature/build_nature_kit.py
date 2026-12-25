"""Builds the Phase 1 nature kit in Blender and exports one .glb per model.

Run from the repo root:
    blender -b --factory-startup --python source_art/nature/build_nature_kit.py

Outputs:
    world/kits/nature/<name>.glb      game models (Godot imports these)
    source_art/nature/nature_kit.blend  editable source (Git LFS)

Style (docs/STYLE_BIBLE.md, docs/REFERENCES.md): chunky low-poly, flat shading, materials
named after palette entries (pal_*), base-centre origins, metres, facing -Y in Blender
(-Z in Godot). Triangle budgets (docs/BUDGETS.md): tree <= 300, rock <= 100, bush <= 80.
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
    "pal_rock_light": "A8A097",
    "pal_rock_dark": "6F6A64",
    "pal_snow": "F2F4F6",
}

BUDGET = {"tree": 300, "pine": 300, "rock": 100, "bush": 80}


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

def round_tree(name, seed, height, crown, autumn=False):
    """Deciduous tree: sturdy tapered trunk, two branches, and a lumpy crown of three
    faceted clumps (one big, two offset) that starts low, like the reference trees."""
    rng = random.Random(seed)
    b = Builder(name)
    trunk_h = height * 0.42
    # Trunk and branch ends are hidden (ground, crown), so no caps.
    b.add(cone(0.26, 0.15, trunk_h + crown * 0.4, 6, cap_bottom=False), "pal_trunk",
          trs((0, 0, (trunk_h + crown * 0.4) / 2)))
    for k in range(2):
        a = rng.uniform(0, math.tau)
        b.add(cone(0.09, 0.04, 1.2, 4, cap_bottom=False), "pal_trunk",
              trs((math.cos(a) * 0.3, math.sin(a) * 0.3, trunk_h * 0.95), rot_z=a, tilt=(0.0, 0.85)))
    leaf = "pal_autumn" if autumn else "pal_foliage_round"
    top = (rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), trunk_h + crown * 0.95)
    clumps = [(top, crown, leaf)]
    a0 = rng.uniform(0, math.tau)
    for k in range(2):
        a = a0 + k * math.pi + rng.uniform(-0.5, 0.5)
        r = crown * rng.uniform(0.68, 0.8)
        off = (math.cos(a) * crown * 0.85, math.sin(a) * crown * 0.85, trunk_h + crown * rng.uniform(0.35, 0.6))
        clumps.append((off, r, "pal_foliage_dark" if (k == 0 and not autumn) else leaf))
    for loc, r, mat in clumps:
        b.add(ico(r), mat, trs(loc, rot_z=rng.uniform(0, math.tau)), jitter=r * 0.24, rng=rng,
              squash=(1.0, 1.0, rng.uniform(0.74, 0.86)))
    return b.finish("tree")


def pine(name, seed, height, snow=False):
    """Conifer: thin trunk and 4 stacked, slightly offset 7-sided cones."""
    rng = random.Random(seed)
    b = Builder(name)
    b.add(cone(0.16, 0.1, height * 0.3, 6, cap_bottom=False), "pal_trunk", trs((0, 0, height * 0.15)))
    tiers = 4
    base = height * 0.2
    span = height - base
    for t in range(tiers):
        f = t / tiers
        r = (1.0 - f * 0.75) * height * 0.24
        depth = span * 0.42 * (1.0 - f * 0.25)
        z = base + span * f * 0.82 + depth / 2
        mat = "pal_snow" if (snow and t == tiers - 1) else "pal_pine"
        b.add(cone(r, 0.0, depth, 7), mat,
              trs((rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), z), rot_z=rng.uniform(0, math.tau)))
    return b.finish("pine")


def rock(name, seed, size, dark=False, flat=1.0):
    rng = random.Random(seed)
    b = Builder(name)
    sx = size * rng.uniform(1.1, 1.5)
    sy = size * rng.uniform(0.8, 1.1)
    sz = size * rng.uniform(0.55, 0.8) * flat
    b.add(ico(1.0), "pal_rock_dark" if dark else "pal_rock_light",
          trs((0, 0, sz * 0.55), rot_z=rng.uniform(0, math.tau)), jitter=0.28, rng=rng, squash=(sx, sy, sz))
    return b.finish("rock")


def bush(name, seed, size):
    rng = random.Random(seed)
    b = Builder(name)
    b.add(ico(size), "pal_foliage_dark", trs((0, 0, size * 0.55), rot_z=rng.uniform(0, math.tau)),
          jitter=size * 0.25, rng=rng, squash=(1.25, 1.0, 0.75))
    return b.finish("bush")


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
        round_tree("tree_round_a", 11, 5.6, 1.7),
        round_tree("tree_round_b", 23, 4.6, 1.4),
        round_tree("tree_round_c", 37, 6.6, 2.0),
        round_tree("tree_autumn_a", 41, 5.4, 1.6, autumn=True),
        pine("pine_a", 51, 7.0),
        pine("pine_b", 63, 5.2),
        pine("pine_c", 77, 9.0),
        pine("pine_snow_a", 81, 7.0, snow=True),
        rock("rock_a", 91, 0.6),
        rock("rock_b", 103, 0.9),
        rock("rock_c", 117, 1.4, dark=True),
        rock("rock_flat_a", 121, 1.2, flat=0.55),
        bush("bush_a", 131, 1.0),
        bush("bush_b", 143, 0.75),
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
