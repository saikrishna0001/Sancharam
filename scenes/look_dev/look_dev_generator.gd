@tool
class_name LookDevGenerator
extends Node3D
## Builds the look-dev world from code: faceted noise ground with a flat centre,
## a ring of faceted mountains, seeded pines / round trees / rocks / bushes (MultiMesh,
## since Compatibility has no automatic instancing) and a grass MultiMesh.
## Generated nodes are not owned by the scene, so nothing generated is saved to the .tscn.

const MAT_DIR: String = "res://shared/materials/"

@export var world_seed: int = 7:
	set(value):
		world_seed = value
		_queue_rebuild()
@export var ground_size: float = 160.0
@export var cell_size: float = 3.0
@export var hill_height: float = 9.0
@export var flat_radius: float = 9.0
@export var flat_fade: float = 22.0
@export var prop_radius: float = 60.0
@export var pine_count: int = 70
@export var round_tree_count: int = 45
@export var rock_count: int = 40
@export var bush_count: int = 60
@export var grass_count: int = 9000
@export var grass_radius: float = 26.0
@export var mountain_count: int = 16
@export var path_width: float = 2.6

var _noise: FastNoiseLite
var _heights: PackedFloat32Array
var _grid_n: int = 0
var _rebuild_queued: bool = false


func _ready() -> void:
	rebuild()


func _queue_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	rebuild.call_deferred()


func rebuild() -> void:
	_rebuild_queued = false
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_noise = FastNoiseLite.new()
	_noise.seed = world_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.018
	_noise.fractal_octaves = 3
	_build_height_grid()
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	_add_ground(rng)
	_add_mountains(rng)
	_add_props(rng)
	_add_grass(rng)


# ---------------------------------------------------------------- terrain

func _raw_height(x: float, z: float) -> float:
	var d: float = Vector2(x, z).length()
	var mask: float = smoothstep(flat_radius, flat_radius + flat_fade, d)
	mask = minf(mask, lerpf(0.35, 1.0, smoothstep(path_width, path_width * 4.0, path_offset(x, z))))
	var h: float = (_noise.get_noise_2d(x, z) * 0.5 + 0.5) * hill_height
	# Rise toward the edges so the far ground meets the mountain ring.
	h += smoothstep(ground_size * 0.3, ground_size * 0.5, d) * hill_height * 0.8
	return h * mask


func _build_height_grid() -> void:
	_grid_n = int(ground_size / cell_size)
	_heights = PackedFloat32Array()
	_heights.resize((_grid_n + 1) * (_grid_n + 1))
	var half: float = ground_size * 0.5
	for j: int in _grid_n + 1:
		for i: int in _grid_n + 1:
			_heights[j * (_grid_n + 1) + i] = _raw_height(i * cell_size - half, j * cell_size - half)


func _grid_point(i: int, j: int) -> Vector3:
	var half: float = ground_size * 0.5
	return Vector3(i * cell_size - half, _heights[j * (_grid_n + 1) + i], j * cell_size - half)


## Winding dirt path through the scene (the "road" of the look-dev shot).
func path_offset(x: float, z: float) -> float:
	return absf(x - (sin(z * 0.045) * 7.0 + sin(z * 0.11) * 2.0))


func is_on_path(x: float, z: float) -> bool:
	return path_offset(x, z) < path_width


## Exact height of the faceted ground mesh (same triangle split as _add_ground).
func height_at(x: float, z: float) -> float:
	var half: float = ground_size * 0.5
	var gx: float = clampf((x + half) / cell_size, 0.0, _grid_n - 0.001)
	var gz: float = clampf((z + half) / cell_size, 0.0, _grid_n - 0.001)
	var i: int = int(gx)
	var j: int = int(gz)
	var fx: float = gx - i
	var fz: float = gz - j
	var h00: float = _grid_point(i, j).y
	var h10: float = _grid_point(i + 1, j).y
	var h01: float = _grid_point(i, j + 1).y
	var h11: float = _grid_point(i + 1, j + 1).y
	if fx + fz <= 1.0:
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)


func _ground_color(center: Vector3, normal: Vector3, rng: RandomNumberGenerator) -> Color:
	var d: float = Vector2(center.x, center.z).length()
	var slope: float = 1.0 - normal.y
	var c: Color
	if is_on_path(center.x, center.z):
		c = Color("#C98F5B")  # dirt path
	elif slope > 0.22:
		c = Color("#A8A097")  # rock on steep faces
	elif center.y > hill_height * 0.95:
		c = Color("#3F7A3C")
	elif center.y > hill_height * 0.45 or slope > 0.12:
		c = Color("#5F9F3F")
	else:
		c = Color("#8DBE4F")
	var jitter: float = rng.randf_range(-0.035, 0.035)
	return c.lightened(jitter) if jitter > 0.0 else c.darkened(-jitter)


func _add_ground(rng: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j: int in _grid_n:
		for i: int in _grid_n:
			var p00: Vector3 = _grid_point(i, j)
			var p10: Vector3 = _grid_point(i + 1, j)
			var p01: Vector3 = _grid_point(i, j + 1)
			var p11: Vector3 = _grid_point(i + 1, j + 1)
			_add_face(st, p00, p10, p01, rng)
			_add_face(st, p11, p01, p10, rng)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Ground"
	mesh_instance.mesh = st.commit()
	mesh_instance.material_override = load(MAT_DIR + "ground_vertex_color.tres") as Material
	add_child(mesh_instance)


func _add_face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, rng: RandomNumberGenerator) -> void:
	# Godot front faces are clockwise seen from the front; callers pass a, b, c in that order.
	var n: Vector3 = (c - a).cross(b - a).normalized()
	if n.y < 0.0:
		n = -n
	var col: Color = _ground_color((a + b + c) / 3.0, n, rng)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(c)


func _add_mountains(rng: RandomNumberGenerator) -> void:
	var rock_dark: Material = _no_outline("pal_rock_dark")
	var rock_light: Material = _no_outline("pal_rock_light")
	var snow: Material = _no_outline("pal_snow")
	var root := Node3D.new()
	root.name = "Mountains"
	add_child(root)
	for k: int in mountain_count:
		var ang: float = TAU * float(k) / mountain_count + rng.randf_range(-0.15, 0.15)
		var dist: float = rng.randf_range(ground_size * 0.7, ground_size * 1.4)
		var height: float = rng.randf_range(28.0, 75.0) * (dist / ground_size)
		var radius: float = height * rng.randf_range(1.0, 1.6)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = radius
		cone.height = height
		cone.radial_segments = rng.randi_range(5, 7)
		cone.rings = 0
		cone.material = rock_dark if k % 3 != 0 else rock_light
		var mountain := MeshInstance3D.new()
		mountain.mesh = cone
		mountain.position = Vector3(cos(ang) * dist, height * 0.5 - 2.0, sin(ang) * dist)
		mountain.rotation.y = rng.randf() * TAU
		mountain.scale = Vector3(1.0, 1.0, rng.randf_range(0.7, 1.2))
		root.add_child(mountain)
		if height > 32.0:
			var cap := CylinderMesh.new()
			var cap_h: float = height * 0.28
			cap.top_radius = 0.0
			cap.bottom_radius = radius * 0.28 * 1.02
			cap.height = cap_h
			cap.radial_segments = cone.radial_segments
			cap.rings = 0
			cap.material = snow
			var cap_instance := MeshInstance3D.new()
			cap_instance.mesh = cap
			cap_instance.position = Vector3(0.0, (height - cap_h) * 0.5 + 0.05, 0.0)
			mountain.add_child(cap_instance)


func _no_outline(pal_name: String) -> Material:
	var mat := (load(MAT_DIR + pal_name + ".tres") as ShaderMaterial).duplicate() as ShaderMaterial
	mat.next_pass = null
	return mat


# ---------------------------------------------------------------- props

func _pal(pal_name: String) -> Material:
	return load(MAT_DIR + pal_name + ".tres") as Material


func _merge(parts: Array[Dictionary]) -> ArrayMesh:
	# parts: { mesh: PrimitiveMesh, xform: Transform3D, mat: Material }; one surface per part.
	var out := ArrayMesh.new()
	for part: Dictionary in parts:
		var st := SurfaceTool.new()
		st.append_from(part["mesh"] as Mesh, 0, part["xform"] as Transform3D)
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, part["mat"] as Material)
	return out


func _cone(bottom: float, height: float, segments: int) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = segments
	m.rings = 0
	return m


func _cylinder(radius: float, height: float, segments: int) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = radius * 0.8
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = segments
	m.rings = 0
	return m


func _blob(radius: float, segments: int, rings: int) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segments
	m.rings = rings
	return m


func _pine_mesh() -> ArrayMesh:
	var trunk: Material = _pal("pal_trunk")
	var pine: Material = _pal("pal_pine")
	return _merge([
		{"mesh": _cylinder(0.16, 1.4, 6), "xform": Transform3D(Basis(), Vector3(0, 0.7, 0)), "mat": trunk},
		{"mesh": _cone(1.35, 1.7, 6), "xform": Transform3D(Basis(), Vector3(0, 2.0, 0)), "mat": pine},
		{"mesh": _cone(1.05, 1.5, 6), "xform": Transform3D(Basis(), Vector3(0, 2.9, 0)), "mat": pine},
		{"mesh": _cone(0.72, 1.3, 6), "xform": Transform3D(Basis(), Vector3(0, 3.7, 0)), "mat": pine},
	])


func _round_tree_mesh() -> ArrayMesh:
	return _merge([
		{"mesh": _cylinder(0.18, 1.6, 6), "xform": Transform3D(Basis(), Vector3(0, 0.8, 0)), "mat": _pal("pal_trunk")},
		{"mesh": _blob(1.25, 7, 4), "xform": Transform3D(Basis(), Vector3(0, 2.4, 0)), "mat": _pal("pal_foliage_round")},
		{"mesh": _blob(0.8, 6, 3), "xform": Transform3D(Basis(), Vector3(0.7, 2.0, 0.3)), "mat": _pal("pal_foliage_round")},
	])


func _rock_mesh() -> ArrayMesh:
	var sphere := _blob(0.8, 6, 3)
	var arrays: Array = sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for v: int in verts.size():
		var p: Vector3 = verts[v]
		# Position-keyed jitter keeps seam vertices welded.
		var h: float = absf(sin(p.x * 12.9898 + p.y * 78.233 + p.z * 37.719) * 43758.5453)
		h = h - floorf(h)
		verts[v] = p * Vector3(1.35, 0.75, 1.05) * (0.85 + 0.3 * h)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _pal("pal_rock_light"))
	return mesh


func _bush_mesh() -> ArrayMesh:
	return _merge([
		{"mesh": _blob(0.55, 6, 3), "xform": Transform3D(Basis(), Vector3(0, 0.35, 0)), "mat": _pal("pal_grass_dark")},
	])


func _add_props(rng: RandomNumberGenerator) -> void:
	_scatter("Pines", _pine_mesh(), pine_count, rng, 14.0, 0.8, 1.35, false)
	_scatter("RoundTrees", _round_tree_mesh(), round_tree_count, rng, 12.0, 0.8, 1.25, false)
	_scatter("Rocks", _rock_mesh(), rock_count, rng, 6.0, 0.5, 1.8, true)
	_scatter("Bushes", _bush_mesh(), bush_count, rng, 7.0, 0.7, 1.4, false)


func _scatter(node_name: String, mesh: Mesh, count: int, rng: RandomNumberGenerator,
		min_dist: float, min_scale: float, max_scale: float, tilt: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for k: int in count:
		var ang: float = rng.randf() * TAU
		var dist: float = lerpf(min_dist, prop_radius, sqrt(rng.randf()))
		var x: float = cos(ang) * dist
		var z: float = sin(ang) * dist
		if path_offset(x, z) < path_width + min_dist * 0.25:
			x += signf(x) * (path_width + min_dist * 0.25)
		var s: float = rng.randf_range(min_scale, max_scale)
		var xb := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		if tilt:
			xb = Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)) * xb
		# Sink slightly so props never float on slopes.
		var y: float = height_at(x, z) - 0.15 * s
		mm.set_instance_transform(k, Transform3D(xb, Vector3(x, y, z)))
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = mm
	add_child(instance)


# ---------------------------------------------------------------- grass

func _blade_mesh() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	# Clockwise winding when seen from -Z (front); the shader is double-sided anyway.
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(-0.045, 0.0, 0.0), Vector3(0.0, 0.5, 0.0), Vector3(0.045, 0.0, 0.0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(0.5, 1), Vector2(1, 0)])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, load(MAT_DIR + "grass_blade.tres") as Material)
	return mesh


func _add_grass(rng: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _blade_mesh()
	mm.instance_count = grass_count
	var tints: Array[Color] = [Color("#FFFFFF"), Color("#E8F0D8"), Color("#F4E8C8")]
	var placed: int = 0
	var attempts: int = 0
	while placed < grass_count and attempts < grass_count * 4:
		attempts += 1
		var ang: float = rng.randf() * TAU
		var dist: float = grass_radius * sqrt(rng.randf())
		var x: float = cos(ang) * dist
		var z: float = sin(ang) * dist
		if path_offset(x, z) < path_width + 0.3:
			continue
		var s: float = rng.randf_range(0.6, 1.4)
		var xb := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		mm.set_instance_transform(placed, Transform3D(xb, Vector3(x, height_at(x, z) - 0.02, z)))
		mm.set_instance_color(placed, tints[rng.randi() % tints.size()])
		placed += 1
	mm.visible_instance_count = placed
	var instance := MultiMeshInstance3D.new()
	instance.name = "Grass"
	instance.multimesh = mm
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
