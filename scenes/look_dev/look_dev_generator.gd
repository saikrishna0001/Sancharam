@tool
class_name LookDevGenerator
extends Node3D
## Builds the look-dev world from code (style target: low-poly town and countryside under soft,
## realistic lighting; see docs/STYLE_BIBLE.md). Contents: smooth rolling ground with a
## flat road corridor, a two-lane asphalt road with markings, a house with porch and picket
## fence, a red barn, power poles with sagging wires, clustered low-poly trees, pines, rocks,
## bushes, grass and a hazy mountain ring.
## Repeated props use MultiMesh. Generated nodes are not owned by the scene, so nothing
## generated is saved into the .tscn.

const MAT_DIR: String = "res://shared/materials/"
const KIT_DIR: String = "res://world/kits/nature/"
const ROAD_HALF_WIDTH: float = 3.5
const SHOULDER: float = 1.3

@export var world_seed: int = 7:
	set(value):
		world_seed = value
		_queue_rebuild()
@export var ground_size: float = 260.0
@export var cell_size: float = 2.0
@export var hill_height: float = 14.0
@export var tree_count: int = 70
@export var pine_count: int = 60
@export var rock_count: int = 30
@export var bush_count: int = 50
@export var grass_count: int = 26000
@export var grass_radius: float = 42.0
@export var mountain_count: int = 18
@export var house_position: Vector2 = Vector2(0.0, -14.0)  ## x is an extra offset from the road side
## Adds static collision (ground, buildings, tree trunks, rocks, boundary walls) so the
## player can walk the world. Off for pure look-dev renders.
@export var with_collision: bool = false
## Use the Blender nature kit (world/kits/nature) instead of the built-in primitive props.
@export var use_kit_models: bool = true

var _noise: FastNoiseLite
var _detail_noise: FastNoiseLite
var _heights: PackedFloat32Array
var _grid_n: int = 0
var _house_center: Vector3
var _barn_center: Vector3 = Vector3(-46.0, 0.0, -58.0)
var _rebuild_queued: bool = false
var _mats: Dictionary = {}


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
	_noise.frequency = 0.012
	_noise.fractal_octaves = 3
	_detail_noise = FastNoiseLite.new()
	_detail_noise.seed = world_seed + 1
	_detail_noise.frequency = 0.05
	var hz: float = house_position.y
	_house_center = Vector3(road_x(hz) + 17.0 + house_position.x, 0.0, hz)
	_build_height_grid()
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	_add_ground()
	_add_far_ground()
	_add_road()
	_add_house()
	_add_barn()
	_add_fence()
	_add_power_lines()
	_add_mountains(rng)
	_add_props(rng)
	_add_grass(rng)
	if with_collision:
		_add_boundary()


# ---------------------------------------------------------------- helpers

func _body(parent: Node3D, body_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	parent.add_child(body)
	return body


## xform must not contain scale (physics shapes need unscaled transforms).
func _shape(body: StaticBody3D, shape: Shape3D, xform: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xform
	body.add_child(cs)


func _add_boundary() -> void:
	var body := _body(self, "BoundaryBody")
	var half: float = ground_size * 0.5 - 8.0
	for dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var plane := WorldBoundaryShape3D.new()
		plane.plane = Plane(-dir, -half)  # normal points inward, plane at distance `half`
		_shape(body, plane, Transform3D.IDENTITY)

func _mat(pal_name: String) -> Material:
	if not _mats.has(pal_name):
		_mats[pal_name] = load(MAT_DIR + "pal_" + pal_name + ".tres") as Material
	return _mats[pal_name] as Material


## Flat-shaded copy of a primitive: low-poly facets under smooth lighting.
func _faceted(mesh: Mesh, xform: Transform3D = Transform3D.IDENTITY) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.append_from(mesh, 0, xform)
	st.deindex()
	st.generate_normals()
	return st.commit()


func _box(parent: Node3D, size: Vector3, pos: Vector3, pal_name: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = _mat(pal_name)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, radius: float, height: float, pos: Vector3, pal_name: String, segments: int = 8) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = segments
	cm.rings = 0
	var mi := MeshInstance3D.new()
	mi.mesh = _faceted(cm)
	mi.material_override = _mat(pal_name)
	mi.position = pos
	parent.add_child(mi)
	return mi


## Triangular prism (gable end walls): ridge along X, width w (X), depth d (Z), height g.
func _gable_prism(w: float, d: float, g: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	var l0 := Vector3(-hw, 0.0, -hd)
	var l1 := Vector3(-hw, 0.0, hd)
	var l2 := Vector3(-hw, g, 0.0)
	var r0 := Vector3(hw, 0.0, -hd)
	var r1 := Vector3(hw, 0.0, hd)
	var r2 := Vector3(hw, g, 0.0)
	for tri: Array in [[l0, l2, l1], [r0, r1, r2], [l0, r0, r2], [l0, r2, l2], [l1, l2, r2], [l1, r2, r1]]:
		for v: Vector3 in tri:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------- terrain

## Road centre line: x as a function of z.
func road_x(z: float) -> float:
	return sin(z * 0.03) * 9.0 + sin(z * 0.07) * 3.0


func road_offset(x: float, z: float) -> float:
	return absf(x - road_x(z))


func _flat_mask(x: float, z: float) -> float:
	var road_mask: float = smoothstep(ROAD_HALF_WIDTH + 3.0, ROAD_HALF_WIDTH + 26.0, road_offset(x, z))
	var house_mask: float = smoothstep(16.0, 34.0, Vector2(x - _house_center.x, z - _house_center.z).length())
	var barn_mask: float = smoothstep(14.0, 30.0, Vector2(x - _barn_center.x, z - _barn_center.z).length())
	return road_mask * house_mask * barn_mask


func _raw_height(x: float, z: float) -> float:
	var d: float = Vector2(x, z).length()
	var h: float = (_noise.get_noise_2d(x, z) * 0.5 + 0.5) * hill_height
	h += smoothstep(ground_size * 0.28, ground_size * 0.5, d) * hill_height * 1.2
	return h * _flat_mask(x, z)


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


## Height of the ground mesh (same triangle split as _add_ground).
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


func _ground_color(p: Vector3) -> Color:
	var off: float = road_offset(p.x, p.z)
	var n: float = _detail_noise.get_noise_2d(p.x, p.z) * 0.5 + 0.5
	var c: Color = Color("#7E9650").lerp(Color("#6A8445"), n)
	c = c.lerp(Color("#58723E"), smoothstep(hill_height * 0.6, hill_height * 1.6, p.y))
	if off < ROAD_HALF_WIDTH + SHOULDER:
		c = Color("#9C9284")  # gravel shoulder
	elif off < ROAD_HALF_WIDTH + SHOULDER + 1.0:
		c = Color("#9C9284").lerp(c, off - ROAD_HALF_WIDTH - SHOULDER)
	if Vector2(p.x - _barn_center.x, p.z - _barn_center.z).length() < 12.0:
		c = c.lerp(Color("#A47A55"), 0.7)  # trampled farmyard
	return c


func _add_ground() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var row: int = _grid_n + 1
	for j: int in row:
		for i: int in row:
			var p: Vector3 = _grid_point(i, j)
			st.set_color(_ground_color(p))
			st.set_uv(Vector2(p.x, p.z) * 0.1)
			st.add_vertex(p)
	for j: int in _grid_n:
		for i: int in _grid_n:
			var a: int = j * row + i
			# Same split as height_at: (i,j) (i+1,j) (i,j+1) and (i+1,j+1) (i,j+1) (i+1,j).
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(a + row)
			st.add_index(a + row + 1)
			st.add_index(a + row)
			st.add_index(a + 1)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	mi.material_override = load(MAT_DIR + "ground_vertex_color.tres") as Material
	add_child(mi)
	if with_collision:
		var body := _body(self, "GroundBody")
		body.set_meta(&"surface", &"grass")
		_shape(body, mi.mesh.create_trimesh_shape(), Transform3D.IDENTITY)


## A wide plain under and beyond the detailed ground, so the horizon between the play
## area and the distant mountains is never empty. It sits just under the ground mesh.
func _add_far_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * ground_size * 16.0
	var mi := MeshInstance3D.new()
	mi.name = "FarGround"
	mi.mesh = plane
	mi.material_override = _mat("grass_mid")
	mi.position.y = -0.4
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------------------------------------------------------------- road

## Adds a ribbon that follows the road between lateral offsets a and b (metres from centre).
func _ribbon(st: SurfaceTool, a: float, b: float, y: float, z0: float, z1: float, step: float) -> void:
	var z: float = z0
	while z < z1:
		var zn: float = minf(z + step, z1)
		var p0a := Vector3(road_x(z) + a, y, z)
		var p0b := Vector3(road_x(z) + b, y, z)
		var p1a := Vector3(road_x(zn) + a, y, zn)
		var p1b := Vector3(road_x(zn) + b, y, zn)
		# Clockwise seen from above (Godot front faces).
		st.set_normal(Vector3.UP)
		st.add_vertex(p0a)
		st.add_vertex(p0b)
		st.add_vertex(p1a)
		st.add_vertex(p0b)
		st.add_vertex(p1b)
		st.add_vertex(p1a)
		z = zn


func _add_road() -> void:
	var z0: float = -ground_size * 0.5
	var z1: float = ground_size * 0.5
	var root := Node3D.new()
	root.name = "Road"
	add_child(root)
	var layers: Array[Dictionary] = [
		{"a": -ROAD_HALF_WIDTH, "b": ROAD_HALF_WIDTH, "y": 0.04, "mat": "asphalt"},
		{"a": -0.22, "b": -0.08, "y": 0.05, "mat": "road_line_yellow"},
		{"a": 0.08, "b": 0.22, "y": 0.05, "mat": "road_line_yellow"},
		{"a": -ROAD_HALF_WIDTH + 0.25, "b": -ROAD_HALF_WIDTH + 0.4, "y": 0.05, "mat": "road_line_white"},
		{"a": ROAD_HALF_WIDTH - 0.4, "b": ROAD_HALF_WIDTH - 0.25, "y": 0.05, "mat": "road_line_white"},
	]
	for layer: Dictionary in layers:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_ribbon(st, layer["a"], layer["b"], layer["y"], z0, z1, 1.0)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _mat(layer["mat"])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


# ---------------------------------------------------------------- buildings

## Gable-roofed building in local space, front facing -Z. Returns the root node.
func _gable_building(w: float, d: float, wall_h: float, gable_h: float, wall: String, roof: String, trim: String) -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(w + 0.3, 0.5, d + 0.3), Vector3(0, 0.25, 0), "concrete")
	_box(root, Vector3(w, wall_h, d), Vector3(0, 0.5 + wall_h * 0.5, 0), wall)
	var gable := MeshInstance3D.new()
	gable.mesh = _gable_prism(w, d, gable_h)
	gable.material_override = _mat(wall)
	gable.position = Vector3(0, 0.5 + wall_h, 0)
	root.add_child(gable)
	# Roof: two slabs with overhang, matching the gable pitch.
	var overhang: float = 0.5
	var pitch: float = atan2(gable_h, d * 0.5)
	var slope_len: float = Vector2(d * 0.5, gable_h).length() + overhang
	var eave_y: float = 0.5 + wall_h
	for side: int in [-1, 1]:
		var center := Vector3(0.0, eave_y + gable_h * 0.5, side * d * 0.25)
		center += Vector3(0.0, -sin(pitch), side * cos(pitch)) * (overhang * 0.5)
		center.y += 0.1 / cos(pitch)
		_box(root, Vector3(w + 0.8, 0.16, slope_len), center, roof, Vector3(side * pitch, 0, 0))
	# Fascia trim along the eaves.
	for side: int in [-1, 1]:
		var z: float = side * (d * 0.5 + overhang * cos(pitch))
		_box(root, Vector3(w + 0.85, 0.22, 0.08), Vector3(0, eave_y - overhang * sin(pitch), z), trim)
	# Corner boards.
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			_box(root, Vector3(0.18, wall_h, 0.18), Vector3(sx * w * 0.5, 0.5 + wall_h * 0.5, sz * d * 0.5), trim)
	return root


func _window(parent: Node3D, pos: Vector3, size: Vector2, facing_rot_y: float) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = facing_rot_y
	parent.add_child(holder)
	_box(holder, Vector3(size.x + 0.22, size.y + 0.22, 0.06), Vector3(0, 0, -0.02), "trim_white")
	_box(holder, Vector3(size.x, size.y, 0.06), Vector3(0, 0, -0.05), "glass")
	_box(holder, Vector3(0.06, size.y, 0.04), Vector3(0, 0, -0.09), "trim_white")
	_box(holder, Vector3(size.x, 0.06, 0.04), Vector3(0, 0, -0.09), "trim_white")
	_box(holder, Vector3(size.x + 0.36, 0.08, 0.16), Vector3(0, -size.y * 0.5 - 0.12, -0.08), "trim_white")


func _add_house() -> void:
	var w: float = 10.0
	var d: float = 8.0
	var wall_h: float = 5.6
	var house := _gable_building(w, d, wall_h, 2.6, "siding_blue", "roof_dark", "trim_white")
	house.name = "House"
	add_child(house)
	house.position = _house_center
	house.rotation.y = PI * 0.5  # front (-Z local) faces the road (-X world)
	if with_collision:
		var box := BoxShape3D.new()
		box.size = Vector3(w, wall_h + 1.3, d)
		_shape(_body(house, "HouseBody"), box, _at(Vector3(0, (wall_h + 1.3) * 0.5, 0)))
	var front_z: float = -d * 0.5
	# Front: door, windows on two floors.
	_box(house, Vector3(1.1, 2.2, 0.08), Vector3(-1.2, 0.5 + 1.1, front_z - 0.04), "paint_red")
	_box(house, Vector3(1.35, 2.4, 0.05), Vector3(-1.2, 0.5 + 1.15, front_z - 0.01), "trim_white")
	for x: float in [1.6, 3.4]:
		_window(house, Vector3(x, 2.1, front_z), Vector2(1.1, 1.4), 0.0)
	for x: float in [-3.2, -0.2, 2.8]:
		_window(house, Vector3(x, 4.6, front_z), Vector2(1.0, 1.3), 0.0)
	# Sides.
	for z: float in [-2.0, 2.0]:
		_window(house, Vector3(-w * 0.5, 2.1, z), Vector2(1.0, 1.3), PI * 0.5)
		_window(house, Vector3(w * 0.5, 2.1, z), Vector2(1.0, 1.3), -PI * 0.5)
		_window(house, Vector3(-w * 0.5, 4.6, z), Vector2(0.9, 1.2), PI * 0.5)
		_window(house, Vector3(w * 0.5, 4.6, z), Vector2(0.9, 1.2), -PI * 0.5)
	# Porch: deck, posts, roof, rail, steps.
	var porch_d: float = 2.6
	_box(house, Vector3(w, 0.35, porch_d), Vector3(0, 0.55, front_z - porch_d * 0.5), "siding_cream")
	for x: float in [-w * 0.5 + 0.2, -2.0, 1.0, w * 0.5 - 0.2]:
		_box(house, Vector3(0.2, 2.6, 0.2), Vector3(x, 0.7 + 1.3, front_z - porch_d + 0.15), "trim_white")
	_box(house, Vector3(w + 0.4, 0.14, porch_d + 0.3), Vector3(0, 3.35, front_z - porch_d * 0.5 - 0.05), "roof_dark", Vector3(-0.12, 0, 0))
	_box(house, Vector3(w - 3.2, 0.08, 0.1), Vector3(1.5, 1.6, front_z - porch_d + 0.15), "trim_white")
	_box(house, Vector3(w - 3.2, 0.08, 0.1), Vector3(1.5, 0.95, front_z - porch_d + 0.15), "trim_white")
	for k: int in 14:
		_box(house, Vector3(0.06, 0.65, 0.06), Vector3(-1.5 + k * 0.45, 1.27, front_z - porch_d + 0.15), "trim_white")
	_box(house, Vector3(1.6, 0.18, 0.4), Vector3(-1.2, 0.27, front_z - porch_d - 0.2), "concrete")
	_box(house, Vector3(1.6, 0.18, 0.4), Vector3(-1.2, 0.09, front_z - porch_d - 0.6), "concrete")
	# Chimney.
	_box(house, Vector3(0.9, 4.2, 0.9), Vector3(3.3, 0.5 + wall_h + 1.0, 1.2), "brick")
	_box(house, Vector3(1.05, 0.15, 1.05), Vector3(3.3, 0.5 + wall_h + 3.15, 1.2), "concrete")
	# Driveway from the road to the house, beside the front yard.
	var drive := Node3D.new()
	drive.name = "Driveway"
	add_child(drive)
	var dz: float = _house_center.z + 8.0
	var x_road: float = road_x(dz) + ROAD_HALF_WIDTH
	var x_house: float = _house_center.x - d * 0.5
	_box(drive, Vector3(x_house - x_road, 0.06, 3.6), Vector3((x_road + x_house) * 0.5, 0.03, dz), "concrete")
	# Mailbox.
	_box(drive, Vector3(0.1, 1.1, 0.1), Vector3(x_road + SHOULDER + 0.4, 0.55, dz - 2.4), "wood_pole")
	_box(drive, Vector3(0.45, 0.3, 0.25), Vector3(x_road + SHOULDER + 0.4, 1.2, dz - 2.4), "metal")


func _add_barn() -> void:
	var barn := _gable_building(10.0, 14.0, 5.0, 4.2, "brick", "roof_dark", "trim_white")
	barn.name = "Barn"
	add_child(barn)
	barn.position = _barn_center
	barn.rotation.y = 0.35
	if with_collision:
		var box := BoxShape3D.new()
		box.size = Vector3(10.0, 7.0, 14.0)
		_shape(_body(barn, "BarnBody"), box, _at(Vector3(0, 3.5, 0)))
	_box(barn, Vector3(4.0, 4.0, 0.1), Vector3(0, 2.5, -7.06), "trim_white")
	_box(barn, Vector3(3.6, 3.6, 0.1), Vector3(0, 2.5, -7.12), "brick")
	_box(barn, Vector3(0.12, 5.0, 0.12), Vector3(0, 2.5, -7.18), "trim_white", Vector3(0, 0, 0.78))
	_box(barn, Vector3(0.12, 5.0, 0.12), Vector3(0, 2.5, -7.18), "trim_white", Vector3(0, 0, -0.78))


# ---------------------------------------------------------------- fence and power lines

func _road_heading(z: float) -> float:
	return atan((road_x(z + 0.1) - road_x(z)) / 0.1)


func _add_fence() -> void:
	var picket := BoxMesh.new()
	picket.size = Vector3(0.09, 1.0, 0.03)
	picket.material = _mat("trim_white")
	var offset: float = ROAD_HALF_WIDTH + SHOULDER + 2.2
	var z_start: float = _house_center.z - 16.0
	var z_end: float = _house_center.z + 20.0
	var gap0: float = _house_center.z + 5.8
	var gap1: float = _house_center.z + 10.2
	var xforms: Array[Transform3D] = []
	var z: float = z_start
	while z < z_end:
		if z < gap0 or z > gap1:
			var x: float = road_x(z) + offset
			xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5 - _road_heading(z)), Vector3(x, 0.5, z)))
		z += 0.16
	var rail_box := BoxMesh.new()
	rail_box.size = Vector3(0.05, 0.08, 1.0)
	var rails := SurfaceTool.new()
	rails.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fence_segments: Array = []
	z = z_start
	while z < z_end:
		var zn: float = minf(z + 1.0, z_end)
		var mid: float = (z + zn) * 0.5
		if mid < gap0 or mid > gap1:
			var a := Vector3(road_x(z) + offset + 0.05, 0.0, z)
			var b := Vector3(road_x(zn) + offset + 0.05, 0.0, zn)
			var dir: Vector3 = b - a
			var rb := Basis.looking_at(dir.normalized(), Vector3.UP).scaled(Vector3(1.0, 1.0, dir.length()))
			for y: float in [0.3, 0.75]:
				rails.append_from(rail_box, 0, Transform3D(rb, (a + b) * 0.5 + Vector3(0.0, y, 0.0)))
			if with_collision:
				fence_segments.append([a, b])
		z = zn
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = picket
	mm.instance_count = xforms.size()
	for k: int in xforms.size():
		mm.set_instance_transform(k, xforms[k])
	var pickets := MultiMeshInstance3D.new()
	pickets.name = "Fence"
	pickets.multimesh = mm
	add_child(pickets)
	var rail_mi := MeshInstance3D.new()
	rail_mi.mesh = rails.commit()
	rail_mi.material_override = _mat("trim_white")
	pickets.add_child(rail_mi)
	if with_collision:
		var body := _body(self, "FenceBody")
		body.set_meta(&"surface", &"wood")
		for seg: Array in fence_segments:
			var a: Vector3 = seg[0]
			var b: Vector3 = seg[1]
			var box := BoxShape3D.new()
			box.size = Vector3(0.12, 1.1, a.distance_to(b) + 0.02)
			var mid: Vector3 = (a + b) * 0.5
			mid.y = height_at(mid.x, mid.z) + 0.55
			_shape(body, box, Transform3D(Basis.looking_at((b - a).normalized(), Vector3.UP), mid))


func _add_power_lines() -> void:
	var root := Node3D.new()
	root.name = "PowerLines"
	add_child(root)
	var side: float = -(ROAD_HALF_WIDTH + SHOULDER + 2.5)
	var tops: Array[Vector3] = []
	var pole_body: StaticBody3D = null
	if with_collision:
		pole_body = _body(root, "PolesBody")
		pole_body.set_meta(&"surface", &"wood")
	# Keep poles well inside the walkable area (boundary walls at ground_size / 2 - 8 m).
	var z_limit: float = ground_size * 0.5 - 16.0
	var z: float = -z_limit
	while z <= z_limit:
		var x: float = road_x(z) + side
		var base_y: float = height_at(x, z)
		_cyl(root, 0.14, 9.5, Vector3(x, base_y + 4.75, z), "wood_pole", 7)
		if pole_body:
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.2
			cyl.height = 9.5
			_shape(pole_body, cyl, _at(Vector3(x, base_y + 4.75, z)))
		var arm := _box(root, Vector3(2.4, 0.14, 0.14), Vector3(x, base_y + 8.9, z), "wood_pole")
		arm.rotation.y = -_road_heading(z)
		tops.append(Vector3(x, base_y + 9.05, z))
		z += 34.0
	var wire := CylinderMesh.new()
	wire.top_radius = 0.022
	wire.bottom_radius = 0.022
	wire.height = 1.0
	wire.radial_segments = 4
	wire.rings = 0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in tops.size() - 1:
		for lateral: float in [-1.0, 0.0, 1.0]:
			var a: Vector3 = tops[k] + Vector3(lateral, 0.0, 0.0)
			var b: Vector3 = tops[k + 1] + Vector3(lateral, 0.0, 0.0)
			var segments: int = 12
			for s: int in segments:
				var t0: float = float(s) / segments
				var t1: float = float(s + 1) / segments
				var p0: Vector3 = a.lerp(b, t0) + Vector3.DOWN * (4.0 * t0 * (1.0 - t0)) * 1.1
				var p1: Vector3 = a.lerp(b, t1) + Vector3.DOWN * (4.0 * t1 * (1.0 - t1)) * 1.1
				var dir: Vector3 = p1 - p0
				# CylinderMesh runs along local Y: build a basis whose Y follows the segment.
				var y_axis: Vector3 = dir.normalized()
				var x_axis: Vector3 = y_axis.cross(Vector3.FORWARD if absf(y_axis.z) < 0.9 else Vector3.RIGHT).normalized()
				var z_axis: Vector3 = x_axis.cross(y_axis)
				var wb := Basis(x_axis, y_axis * dir.length(), z_axis)
				st.append_from(wire, 0, Transform3D(wb, (p0 + p1) * 0.5))
	var wires := MeshInstance3D.new()
	wires.name = "Wires"
	wires.mesh = st.commit()
	wires.material_override = _mat("rubber")
	wires.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wires)


# ---------------------------------------------------------------- mountains

func _add_mountains(rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.name = "Mountains"
	add_child(root)
	for k: int in mountain_count:
		var ang: float = TAU * float(k) / mountain_count + rng.randf_range(-0.12, 0.12)
		var dist: float = rng.randf_range(ground_size * 0.75, ground_size * 1.6)
		var height: float = rng.randf_range(60.0, 140.0) * (dist / ground_size)
		var radius: float = height * rng.randf_range(1.3, 2.0)
		# Push out until the base (scaled up to 1.1 in Z) clears the play area with a margin.
		dist = maxf(dist, radius * 1.1 + ground_size * 0.62)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = radius
		cone.height = height
		cone.radial_segments = rng.randi_range(6, 9)
		cone.rings = 3
		var mountain := MeshInstance3D.new()
		mountain.mesh = _faceted(cone)
		mountain.material_override = _mat("rock_dark" if k % 3 != 0 else "rock_light")
		mountain.position = Vector3(cos(ang) * dist, height * 0.5 - 6.0, sin(ang) * dist)
		mountain.rotation.y = rng.randf() * TAU
		mountain.scale = Vector3(1.0, 1.0, rng.randf_range(0.6, 1.1))
		root.add_child(mountain)
		# Forested lower skirt and snow cap.
		var skirt := CylinderMesh.new()
		skirt.top_radius = radius * 0.55
		skirt.bottom_radius = radius * 1.04
		skirt.height = height * 0.45
		skirt.radial_segments = cone.radial_segments
		skirt.rings = 0
		var skirt_mi := MeshInstance3D.new()
		skirt_mi.mesh = _faceted(skirt)
		skirt_mi.material_override = _mat("pine")
		skirt_mi.position = Vector3(0.0, -height * 0.5 + height * 0.225, 0.0)
		mountain.add_child(skirt_mi)
		if height > 70.0:
			var cap := CylinderMesh.new()
			var cap_h: float = height * 0.25
			cap.top_radius = 0.0
			cap.bottom_radius = radius * 0.25 * 1.03
			cap.height = cap_h
			cap.radial_segments = cone.radial_segments
			cap.rings = 0
			var cap_mi := MeshInstance3D.new()
			cap_mi.mesh = _faceted(cap)
			cap_mi.material_override = _mat("snow")
			cap_mi.position = Vector3(0.0, (height - cap_h) * 0.5 + 0.05, 0.0)
			mountain.add_child(cap_mi)


# ---------------------------------------------------------------- props

func _merge(parts: Array[Dictionary]) -> ArrayMesh:
	# parts: { mesh: Mesh, xform: Transform3D, mat: String }; one flat-shaded surface per part.
	var out := ArrayMesh.new()
	for part: Dictionary in parts:
		var st := SurfaceTool.new()
		st.append_from(part["mesh"] as Mesh, 0, part["xform"] as Transform3D)
		st.deindex()
		st.generate_normals()
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, _mat(part["mat"]))
	return out


func _cone(bottom: float, height: float, segments: int) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = segments
	m.rings = 0
	return m


func _trunk(radius: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = radius * 0.7
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = 6
	m.rings = 0
	return m


func _blob(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 1.8
	m.radial_segments = 8
	m.rings = 5
	return m


func _at(p: Vector3) -> Transform3D:
	return Transform3D(Basis(), p)


func _tree_mesh() -> ArrayMesh:
	return _merge([
		{"mesh": _trunk(0.26, 3.4), "xform": _at(Vector3(0, 1.7, 0)), "mat": "trunk"},
		{"mesh": _blob(1.8), "xform": _at(Vector3(0, 4.3, 0)), "mat": "foliage_round"},
		{"mesh": _blob(1.3), "xform": _at(Vector3(1.3, 3.8, 0.5)), "mat": "foliage_dark"},
		{"mesh": _blob(1.35), "xform": _at(Vector3(-1.2, 3.9, -0.4)), "mat": "foliage_round"},
		{"mesh": _blob(1.25), "xform": _at(Vector3(0.2, 5.6, 0.2)), "mat": "foliage_round"},
		{"mesh": _blob(1.1), "xform": _at(Vector3(-0.4, 3.6, 1.2)), "mat": "foliage_dark"},
		{"mesh": _blob(1.0), "xform": _at(Vector3(0.6, 4.0, -1.2)), "mat": "foliage_dark"},
	])


func _pine_mesh() -> ArrayMesh:
	return _merge([
		{"mesh": _trunk(0.2, 2.0), "xform": _at(Vector3(0, 1.0, 0)), "mat": "trunk"},
		{"mesh": _cone(1.9, 2.6, 8), "xform": _at(Vector3(0, 2.8, 0)), "mat": "pine"},
		{"mesh": _cone(1.5, 2.3, 8), "xform": _at(Vector3(0, 4.2, 0)), "mat": "pine"},
		{"mesh": _cone(1.1, 2.0, 8), "xform": _at(Vector3(0, 5.5, 0)), "mat": "pine"},
		{"mesh": _cone(0.7, 1.6, 8), "xform": _at(Vector3(0, 6.6, 0)), "mat": "pine"},
	])


func _rock_mesh() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 0.8
	sphere.height = 1.6
	sphere.radial_segments = 7
	sphere.rings = 4
	var arrays: Array = sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for v: int in verts.size():
		var p: Vector3 = verts[v]
		# Position-keyed jitter keeps seam vertices welded.
		var h: float = absf(sin(p.x * 12.9898 + p.y * 78.233 + p.z * 37.719) * 43758.5453)
		h = h - floorf(h)
		verts[v] = p * Vector3(1.35, 0.7, 1.05) * (0.85 + 0.3 * h)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var raw := ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _merge([{"mesh": raw, "xform": Transform3D.IDENTITY, "mat": "rock_light"}])


func _bush_mesh() -> ArrayMesh:
	return _merge([
		{"mesh": _blob(0.7), "xform": _at(Vector3(0, 0.45, 0)), "mat": "foliage_dark"},
		{"mesh": _blob(0.5), "xform": _at(Vector3(0.55, 0.35, 0.2)), "mat": "foliage_round"},
	])


func _free_spot(x: float, z: float, clearance: float) -> bool:
	if road_offset(x, z) < ROAD_HALF_WIDTH + SHOULDER + 3.0 + clearance:
		return false
	if Vector2(x - _house_center.x, z - _house_center.z).length() < 11.0 + clearance:
		return false
	if Vector2(x - _barn_center.x, z - _barn_center.z).length() < 12.0 + clearance:
		return false
	# Front yard between the road and the house stays open lawn.
	if z > _house_center.z - 16.0 and z < _house_center.z + 20.0 and x > road_x(z) and x < _house_center.x:
		return false
	return true


func _add_props(rng: RandomNumberGenerator) -> void:
	if use_kit_models:
		_scatter("Trees", _kit(["tree_round_a", "tree_round_b", "tree_round_c"]), tree_count, rng, 10.0, 95.0, 0.85, 1.25, false, 2.0)
		_scatter("Pines", _kit(["pine_a", "pine_b", "pine_c"]), pine_count, rng, 30.0, 120.0, 0.85, 1.3, false, 1.5)
		_scatter("Rocks", _kit(["rock_a", "rock_b", "rock_c", "rock_flat_a"]), rock_count, rng, 8.0, 90.0, 0.7, 1.4, true, 0.5)
		_scatter("Bushes", _kit(["bush_a", "bush_b"]), bush_count, rng, 6.0, 70.0, 0.8, 1.3, false, 0.5)
	else:
		_scatter("Trees", [_tree_mesh()], tree_count, rng, 10.0, 95.0, 0.8, 1.3, false, 2.0)
		_scatter("Pines", [_pine_mesh()], pine_count, rng, 30.0, 120.0, 0.8, 1.5, false, 1.5)
		_scatter("Rocks", [_rock_mesh()], rock_count, rng, 8.0, 90.0, 0.5, 1.6, true, 0.5)
		_scatter("Bushes", [_bush_mesh()], bush_count, rng, 6.0, 70.0, 0.7, 1.3, false, 0.5)


## Blender kit models (world/kits/nature/*.glb) with palette materials applied.
func _kit(names: Array[String]) -> Array[Mesh]:
	var meshes: Array[Mesh] = []
	for n: String in names:
		var mesh: Mesh = PaletteMaterials.load_mesh(KIT_DIR + n + ".glb")
		if mesh:
			meshes.append(mesh)
	return meshes


## Scatters `count` instances over a ring, picking a random variant from `meshes` for each.
## One MultiMesh per variant.
func _scatter(node_name: String, meshes: Array[Mesh], count: int, rng: RandomNumberGenerator,
		min_dist: float, max_dist: float, min_scale: float, max_scale: float, tilt: bool, clearance: float) -> void:
	if meshes.is_empty():
		return
	var per_variant: Array = []
	for m: Mesh in meshes:
		per_variant.append([] as Array[Transform3D])
	var placed: Array[Dictionary] = []
	var attempts: int = 0
	while placed.size() < count and attempts < count * 20:
		attempts += 1
		var ang: float = rng.randf() * TAU
		var dist: float = lerpf(min_dist, max_dist, sqrt(rng.randf()))
		var x: float = cos(ang) * dist
		var z: float = sin(ang) * dist
		if not _free_spot(x, z, clearance):
			continue
		var s: float = rng.randf_range(min_scale, max_scale)
		var xb := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		if tilt:
			xb = Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)) * xb
		var variant: int = rng.randi() % meshes.size()
		var xf := Transform3D(xb, Vector3(x, height_at(x, z) - 0.08 * s, z))
		(per_variant[variant] as Array[Transform3D]).append(xf)
		placed.append({"xform": xf, "mesh": meshes[variant]})
	var group := Node3D.new()
	group.name = node_name
	add_child(group)
	for v: int in meshes.size():
		var xforms: Array[Transform3D] = per_variant[v]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[v]
		mm.instance_count = xforms.size()
		for k: int in xforms.size():
			mm.set_instance_transform(k, xforms[k])
		var instance := MultiMeshInstance3D.new()
		instance.name = "%s%d" % [node_name, v]
		instance.multimesh = mm
		group.add_child(instance)
	if with_collision:
		_add_scatter_collision(node_name, placed)


## Trunks and rocks block the player; bushes and grass do not. Sizes come from each mesh's
## bounds, so new kit models get sensible colliders without hand tuning.
func _add_scatter_collision(node_name: String, placed: Array[Dictionary]) -> void:
	if node_name != "Trees" and node_name != "Pines" and node_name != "Rocks":
		return
	var body := _body(self, node_name + "Body")
	body.set_meta(&"surface", &"rock" if node_name == "Rocks" else &"wood")
	for item: Dictionary in placed:
		var xf: Transform3D = item["xform"]
		var aabb: AABB = (item["mesh"] as Mesh).get_aabb()
		var s: float = xf.basis.get_scale().x
		var rot := Basis(xf.basis.get_rotation_quaternion())
		if node_name == "Rocks":
			var box := BoxShape3D.new()
			box.size = aabb.size * s * 0.85
			_shape(body, box, Transform3D(rot, xf.origin + rot * (aabb.get_center() * s)))
		else:
			var trunk_h: float = minf(aabb.size.y * 0.5, 4.0) * s
			var cyl := CylinderShape3D.new()
			cyl.radius = (0.3 if node_name == "Trees" else 0.25) * s
			cyl.height = trunk_h
			_shape(body, cyl, _at(xf.origin + Vector3(0, trunk_h * 0.5, 0)))


# ---------------------------------------------------------------- grass

func _blade_mesh() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(-0.035, 0.0, 0.0), Vector3(0.0, 0.3, 0.0), Vector3(0.035, 0.0, 0.0)])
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
	var tints: Array[Color] = [Color("#FFFFFF"), Color("#E4EED6"), Color("#F2EACB")]
	var placed: int = 0
	var attempts: int = 0
	while placed < grass_count and attempts < grass_count * 4:
		attempts += 1
		var x: float = rng.randf_range(-grass_radius, grass_radius)
		var z: float = rng.randf_range(-grass_radius * 1.6, grass_radius * 0.9)
		var off: float = road_offset(x, z)
		if off < ROAD_HALF_WIDTH + SHOULDER * 0.6:
			continue
		if Vector2(x - _house_center.x, z - _house_center.z).length() < 7.0:
			continue
		# Denser, taller grass along the shoulder and in clumps; sparse on the lawn.
		var clump: float = _detail_noise.get_noise_2d(x * 2.0, z * 2.0) * 0.5 + 0.5
		var near_road: float = 1.0 - smoothstep(ROAD_HALF_WIDTH + SHOULDER, ROAD_HALF_WIDTH + 9.0, off)
		if rng.randf() > clampf(clump * 0.7 + near_road * 0.6, 0.12, 1.0):
			continue
		var s: float = rng.randf_range(0.7, 1.5) * lerpf(1.0, 1.4, near_road)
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
