class_name GrassField
extends Node3D
## Grass that exists only around the player (a 1 km field of blades would not fit in memory).
## The ground is split into square tiles; tiles within `radius` of the target are built (a few
## per frame) and tiles that fall behind are freed. Each tile is one MultiMesh of blades
## using the shared grass shader, placed on the terrain height with per-instance tints.
## `density_at(x, z)` (0..1) comes from a provider so each region decides where grass grows.

signal tile_built(count: int)

@export var target: Node3D
@export var tile_size: float = 16.0
@export var radius: float = 52.0
@export var blades_per_m2: float = 5.0
@export var tiles_per_frame: int = 2
@export var blade_height: float = 0.36
@export var view_distance: float = 58.0

## Callables set by the region: height(x, z) -> float, density(x, z) -> float (0..1),
## dryness(x, z) -> float (0..1).
var height_fn: Callable
var density_fn: Callable
var dryness_fn: Callable

var _tiles: Dictionary = {}  # Vector2i -> MultiMeshInstance3D
var _queue: Array[Vector2i] = []
var _blade: ArrayMesh
var _last_center := Vector2i(1 << 30, 0)


func _ready() -> void:
	_blade = _make_blade()


func _process(_delta: float) -> void:
	if target == null or not height_fn.is_valid():
		return
	var p: Vector3 = target.global_position
	var center := Vector2i(floori(p.x / tile_size), floori(p.z / tile_size))
	if center != _last_center:
		_last_center = center
		_refresh(center)
	var built: int = 0
	while built < tiles_per_frame and not _queue.is_empty():
		var key: Vector2i = _queue.pop_front()
		if not _tiles.has(key) and _in_range(key, center):
			_tiles[key] = _build_tile(key)
			built += 1


func tile_count() -> int:
	return _tiles.size()


func _in_range(key: Vector2i, center: Vector2i) -> bool:
	var reach: float = radius / tile_size + 0.75
	return Vector2(key - center).length() <= reach


func _refresh(center: Vector2i) -> void:
	for key: Vector2i in _tiles.keys():
		if not _in_range(key, center):
			(_tiles[key] as Node).queue_free()
			_tiles.erase(key)
	_queue.clear()
	var r: int = ceili(radius / tile_size) + 1
	var wanted: Array[Vector2i] = []
	for dz: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			var key := center + Vector2i(dx, dz)
			if not _tiles.has(key) and _in_range(key, center):
				wanted.append(key)
	# Nearest tiles first.
	wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - center).length_squared() < (b - center).length_squared())
	_queue = wanted


func _build_tile(key: Vector2i) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)  # same tile, same grass, every time
	var origin := Vector2(key.x * tile_size, key.y * tile_size)
	var max_count: int = int(tile_size * tile_size * blades_per_m2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _blade
	mm.instance_count = max_count
	var green := Color(1.0, 1.0, 1.0)
	var dry := Color(1.25, 1.12, 0.72)
	var n: int = 0
	for i: int in max_count:
		var x: float = origin.x + rng.randf() * tile_size
		var z: float = origin.y + rng.randf() * tile_size
		var d: float = float(density_fn.call(x, z)) if density_fn.is_valid() else 1.0
		if rng.randf() > d:
			continue
		var y: float = float(height_fn.call(x, z))
		if not is_finite(y):
			continue
		var s: float = rng.randf_range(0.65, 1.35) * lerpf(0.75, 1.15, d)
		var xb := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * blade_height / 0.3, s))
		mm.set_instance_transform(n, Transform3D(xb, Vector3(x, y - 0.03, z)))
		var dryness: float = float(dryness_fn.call(x, z)) if dryness_fn.is_valid() else 0.0
		mm.set_instance_color(n, green.lerp(dry, clampf(dryness + rng.randf_range(-0.15, 0.15), 0.0, 1.0)))
		n += 1
	mm.visible_instance_count = n
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = view_distance
	mmi.visibility_range_end_margin = 6.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mmi)
	tile_built.emit(n)
	return mmi


func _make_blade() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(-0.035, 0.0, 0.0), Vector3(0.0, 0.3, 0.0), Vector3(0.035, 0.0, 0.0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(0.5, 1), Vector2(1, 0)])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, load("res://shared/materials/grass_blade.tres") as Material)
	return mesh
