class_name PaletteMaterials
extends RefCounted
## Imported models (.glb from Blender) name their materials after palette entries
## (pal_trunk, pal_pine, ...). These helpers swap them for the project's own materials in
## shared/materials/, so every model shares the same tuned PBR materials (STYLE_BIBLE.md).

const MAT_DIR: String = "res://shared/materials/"

static var _cache: Dictionary = {}


## The shared material for an imported material name ("pal_trunk" or "pal_trunk.001"), or null.
static func lookup(imported_name: String) -> Material:
	var key: String = imported_name.get_slice(".", 0)
	if not key.begins_with("pal_"):
		return null
	if not _cache.has(key):
		var path: String = MAT_DIR + key + ".tres"
		_cache[key] = load(path) if ResourceLoader.exists(path) else null
		if _cache[key] == null:
			push_warning("PaletteMaterials: no material for '%s' (%s)" % [imported_name, path])
	return _cache[key]


## A copy of `mesh` whose surfaces use the shared palette materials (for MultiMesh use).
static func remap_mesh(mesh: Mesh) -> Mesh:
	var copy: Mesh = mesh.duplicate()
	for i: int in copy.get_surface_count():
		var current: Material = copy.surface_get_material(i)
		if current:
			var shared: Material = lookup(current.resource_name)
			if shared:
				copy.surface_set_material(i, shared)
	return copy


## Loads a model scene and returns its first mesh with palette materials applied.
static func load_mesh(scene_path: String) -> Mesh:
	var scene: PackedScene = load(scene_path)
	if scene == null:
		push_error("PaletteMaterials: cannot load " + scene_path)
		return null
	var root: Node = scene.instantiate()
	var mesh: Mesh = null
	var mi: MeshInstance3D = root as MeshInstance3D
	if mi == null:
		mi = root.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
	if mi:
		mesh = remap_mesh(mi.mesh)
	root.free()
	return mesh
