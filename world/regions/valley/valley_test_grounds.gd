@tool
class_name ValleyTestGrounds
extends Node3D
## Vehicle test grounds (WP2.5d) on the flat dirt pad west of the path (ValleyLayout.TEST_*):
## five lanes running north from the spawn side, each a low-poly piece of ground with its own
## collision and surface, so the suspension, tyres, marks and spray all answer it.
##   x 10  rough road: washboard ripples, ruts and lumps (dirt)
##   x 18  rocky road: stones and boulders half buried in a stony track (rock)
##   x 26  water crossing: a ford dug into the terrain (ValleyLayout.ford_depth), water on top
##   x 34  snow patch: a drift with soft mounds (snow)
##   x 42  sand patch with wind ripples, then a mud patch with ruts (sand, mud)
## Lane posts with coloured caps mark each start. Shapes come from repeatable noise, so the
## course is the same every run.

const LANE_Z: Vector2 = Vector2(89.0, 143.0)  ## start and end of the lanes
const ROUGH_X: float = 10.0
const ROCKY_X: float = 18.0
const SNOW_X: float = 34.0
const SAND_MUD_X: float = 42.0
const LANE_WIDTH: float = 5.0
const SINK: float = 0.03  ## pieces start this far into the pad, so their edges meet the ground
const ROCK_KIT: String = "res://world/kits/nature/"
const MAT_DIR: String = "res://shared/materials/"
const VIEW_DISTANCE: float = 260.0

@export var with_collision: bool = true

var _layout := ValleyLayout.new()
var _noise := FastNoiseLite.new()
var _humps: Array[Vector4] = []  ## rocky road stones: x, z, radius, height
var _ground: float = 0.0


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	_ground = _layout.test_height - SINK
	_noise.seed = 21
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.9
	_place_stones()
	var length: float = LANE_Z.y - LANE_Z.x
	var mid_z: float = (LANE_Z.x + LANE_Z.y) * 0.5
	_piece("RoughRoad", &"dirt", "pal_dirt", Vector2(ROUGH_X, mid_z), Vector2(LANE_WIDTH, length), 0.25, 0.8, _rough_height)
	_piece("RockyRoad", &"rock", "pal_gravel", Vector2(ROCKY_X, mid_z), Vector2(LANE_WIDTH, length), 0.2, 0.7, _rocky_height)
	_piece("SnowPatch", &"snow", "pal_snow", Vector2(SNOW_X, mid_z), Vector2(LANE_WIDTH + 1.0, length - 8.0), 0.4, 1.4, _snow_height)
	_piece("SandPatch", &"sand", "pal_sand", Vector2(SAND_MUD_X, 101.5), Vector2(LANE_WIDTH + 1.0, 23.0), 0.4, 1.2, _sand_height)
	_piece("MudPatch", &"mud", "pal_mud", Vector2(SAND_MUD_X, 130.5), Vector2(LANE_WIDTH + 1.0, 23.0), 0.4, 1.0, _mud_height)
	_stones()
	_water()
	_posts()


## A strip of ground `size` (x, z) centred at `center`: a flat-shaded grid of `cell` metres
## whose height (above the pad) comes from `height_fn(x, z)` in world metres, tapering to
## nothing over `edge` metres at its sides and ends. Gets a trimesh collider tagged `surface`.
func _piece(node_name: String, surface: StringName, material: String, center: Vector2, size: Vector2,
		cell: float, edge: float, height_fn: Callable) -> void:
	var nx: int = ceili(size.x / cell)
	var nz: int = ceili(size.y / cell)
	var heights := PackedFloat32Array()
	heights.resize((nx + 1) * (nz + 1))
	var origin: Vector2 = center - size * 0.5
	for j: int in nz + 1:
		for i: int in nx + 1:
			var lx: float = i * size.x / nx
			var lz: float = j * size.y / nz
			var inset: float = minf(minf(lx, size.x - lx), minf(lz, size.y - lz))
			var taper: float = smoothstep(0.0, edge, inset)
			heights[j * (nx + 1) + i] = taper * float(height_fn.call(origin.x + lx, origin.y + lz))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # flat faces: the low-poly look
	for j: int in nz:
		for i: int in nx:
			var a: Vector3 = _grid_point(origin, size, nx, nz, heights, i, j)
			var b: Vector3 = _grid_point(origin, size, nx, nz, heights, i + 1, j)
			var c: Vector3 = _grid_point(origin, size, nx, nz, heights, i, j + 1)
			var d: Vector3 = _grid_point(origin, size, nx, nz, heights, i + 1, j + 1)
			# Clockwise seen from above (Godot's front faces).
			st.add_vertex(a)
			st.add_vertex(b)
			st.add_vertex(c)
			st.add_vertex(b)
			st.add_vertex(d)
			st.add_vertex(c)
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, load(MAT_DIR + material + ".tres"))
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.visibility_range_end = VIEW_DISTANCE
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # centimetres proud of the pad
	add_child(mi)
	if with_collision and not Engine.is_editor_hint():
		var body := StaticBody3D.new()
		body.name = node_name + "Body"
		body.set_meta(&"surface", surface)
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_trimesh_shape()
		body.add_child(cs)
		add_child(body)


func _grid_point(origin: Vector2, size: Vector2, nx: int, nz: int, heights: PackedFloat32Array, i: int, j: int) -> Vector3:
	return Vector3(origin.x + i * size.x / nx, _ground + heights[j * (nx + 1) + i], origin.y + j * size.y / nz)


# ------------------------------------------------------------------ lane shapes (m above the pad)

## Washboard across the lane, two ruts where the wheels go, and lumps.
func _rough_height(x: float, z: float) -> float:
	var across: float = x - ROUGH_X
	var washboard: float = sin(z * TAU / 0.75) * 0.035
	var ruts: float = 0.0
	for t: float in [-0.85, 0.85]:
		ruts -= 0.045 * (1.0 - smoothstep(0.0, 0.35, absf(across - t)))
	var lumps: float = _noise.get_noise_2d(x * 0.6, z * 0.6) * 0.08
	return SINK + 0.07 + washboard + ruts + lumps


## A stony track with stones and boulders standing out of it (their tops are the humps).
func _rocky_height(x: float, z: float) -> float:
	var h: float = SINK + 0.05 + absf(_noise.get_noise_2d(x * 1.6, z * 1.6)) * 0.07
	for s: Vector4 in _humps:
		if absf(z - s.y) > s.z:
			continue
		var d: float = Vector2(x - s.x, z - s.y).length()
		if d < s.z:
			h = maxf(h, SINK + s.w * sqrt(1.0 - (d * d) / (s.z * s.z)))
	return h


func _snow_height(x: float, z: float) -> float:
	return SINK + 0.1 + (_noise.get_noise_2d(x * 0.35, z * 0.35) * 0.5 + 0.5) * 0.08


func _sand_height(x: float, z: float) -> float:
	return SINK + 0.06 + sin((z + x * 0.4) * TAU / 0.9) * 0.022 + _noise.get_noise_2d(x * 0.3, z * 0.3) * 0.05


func _mud_height(x: float, z: float) -> float:
	var across: float = x - SAND_MUD_X
	var ruts: float = 0.0
	for t: float in [-0.85, 0.85]:
		ruts -= 0.03 * (1.0 - smoothstep(0.0, 0.4, absf(across - t)))
	return SINK + 0.035 + ruts + _noise.get_noise_2d(x * 0.8, z * 0.8) * 0.02


# ------------------------------------------------------------------ rocky road stones

## Where the stones sit: a repeatable scatter along the rocky lane, kept off its edges.
func _place_stones() -> void:
	_humps.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var z: float = LANE_Z.x + 2.5
	while z < LANE_Z.y - 2.5:
		var count: int = rng.randi_range(2, 4)
		for k: int in count:
			var r: float = rng.randf_range(0.2, 0.5)
			_humps.append(Vector4(ROCKY_X + rng.randf_range(-1.8, 1.8), z + rng.randf_range(-0.6, 0.6),
					r, clampf(r * rng.randf_range(0.35, 0.55), 0.08, 0.26)))
		z += rng.randf_range(0.8, 1.6)


## Rock models on the stones (no collider of their own: the track's shape holds them), each
## sized from its mesh bounds so its top is the stone the wheels feel, and smaller boulders
## lining the lane.
func _stones() -> void:
	var models: Array[String] = ["rock_a", "rock_b", "rock_c"]
	var meshes: Array[Mesh] = []
	for m: String in models:
		meshes.append(PaletteMaterials.load_mesh(ROCK_KIT + m + ".glb"))
	var by_model: Array[Array] = [[], [], []]
	var rng := RandomNumberGenerator.new()
	rng.seed = 78
	for s: Vector4 in _humps:
		var k: int = rng.randi() % 2  # the rounder two cover a stone; rock_c only lines the lane
		var box: AABB = meshes[k].get_aabb()
		# By the narrow side, so the rock covers its whole stone (it runs longer the other way).
		var across: float = minf(box.size.x, box.size.z)
		var scale := Vector3(s.z * 2.5 / across, (s.w + 0.06) * 1.7 / box.size.y, s.z * 2.5 / across)
		var top: float = box.end.y * scale.y  # rock top above its origin
		var at := Vector3(s.x, _ground + SINK + s.w + 0.035 - top, s.y)
		by_model[k].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(scale), at))
	for zi: int in range(int(LANE_Z.x) + 4, int(LANE_Z.y), 9):
		var z: float = float(zi)
		for side: float in [-1.0, 1.0]:
			var k: int = rng.randi() % 3
			var box: AABB = meshes[k].get_aabb()
			var size: float = rng.randf_range(0.5, 0.8) / maxf(box.size.x, box.size.z)
			var at := Vector3(ROCKY_X + side * (LANE_WIDTH * 0.5 + 0.6), _ground + SINK - box.position.y * size * 0.5,
					z + rng.randf_range(-2.0, 2.0))
			by_model[k].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), at))
	for m: int in models.size():
		_multimesh("Stones_" + models[m], meshes[m], by_model[m])


func _multimesh(node_name: String, mesh: Mesh, xforms: Array) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.visibility_range_end = VIEW_DISTANCE
	add_child(mmi)


# ------------------------------------------------------------------ water crossing

## Still water over the ford's bed: a flat sheet at the water line (the terrain's banks hide
## its edges), see-through so the gravel bed shows.
func _water() -> void:
	var length: float = (ValleyLayout.FORD_FLAT + ValleyLayout.FORD_BANK * 0.7) * 2.0
	var plane := PlaneMesh.new()
	plane.size = Vector2(ValleyLayout.FORD_HALF_WIDTH * 2.0 + 0.6, length)
	plane.material = load(MAT_DIR + "pal_water_ford.tres")
	var mi := MeshInstance3D.new()
	mi.name = "FordWater"
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(ValleyLayout.FORD_X, _layout.test_height - ValleyLayout.FORD_WATER_LEVEL, ValleyLayout.FORD_Z)
	mi.visibility_range_end = VIEW_DISTANCE
	add_child(mi)


# ------------------------------------------------------------------ lane posts

## Two posts at the start of each lane, capped in the lane's colour.
func _posts() -> void:
	var lanes: Array = [[ROUGH_X, "pal_paint_yellow"], [ROCKY_X, "pal_rock_dark"], [ValleyLayout.FORD_X, "pal_paint_teal"],
			[SNOW_X, "pal_trim_white"], [SAND_MUD_X, "pal_paint_red"]]
	var post := CylinderMesh.new()
	post.top_radius = 0.07
	post.bottom_radius = 0.08
	post.height = 1.1
	post.radial_segments = 6
	post.material = load(MAT_DIR + "pal_wood_pole.tres")
	var posts: Array[Transform3D] = []
	var body := StaticBody3D.new()
	body.name = "PostsBody"
	body.set_meta(&"surface", &"wood")
	body.collision_mask = 0
	for lane: Array in lanes:
		var cap := BoxMesh.new()
		cap.size = Vector3(0.2, 0.16, 0.2)
		cap.material = load(MAT_DIR + String(lane[1]) + ".tres")
		var caps: Array[Transform3D] = []
		for side: float in [-1.0, 1.0]:
			var at := Vector3(float(lane[0]) + side * (LANE_WIDTH * 0.5 + 0.4), _layout.test_height, LANE_Z.x - 1.0)
			posts.append(Transform3D(Basis(), at + Vector3.UP * 0.55))
			caps.append(Transform3D(Basis(), at + Vector3.UP * 1.18))
			var cs := CollisionShape3D.new()
			var shape := CylinderShape3D.new()
			shape.radius = 0.08
			shape.height = 1.1
			cs.shape = shape
			cs.position = at + Vector3.UP * 0.55
			body.add_child(cs)
		_instances("Caps_%d" % int(lane[0]), cap, caps)
	_instances("Posts", post, posts)
	if with_collision and not Engine.is_editor_hint():
		add_child(body)
	else:
		body.free()


## Posts and caps: thin, so no shadows (they would cost a draw call per cascade).
func _instances(node_name: String, mesh: Mesh, xforms: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.visibility_range_end = VIEW_DISTANCE
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
