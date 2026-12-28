@tool
class_name ValleyScatter
extends Node3D
## Places the Blender nature kit over the valley terrain (WP1.2/1.3): pines on the hills,
## round trees in groves and on lower slopes, rocks on slopes, bushes along forest edges.
## Uses ValleyLayout for where things grow and the Terrain3D data for heights and slopes, so
## it follows hand sculpting. Instances are grouped per variant into square cells; each cell
## is one MultiMeshInstance3D with a visibility range (distance culling, few draw calls).
## Tree trunks and rocks get colliders.

const KIT: String = "res://world/kits/nature/"

@export var terrain: Terrain3D
@export var world_seed: int = 5
@export var pine_count: int = 3200
@export var tree_count: int = 1600
@export var rock_count: int = 900
@export var bush_count: int = 1500
@export var young_pine_count: int = 700
@export var fern_count: int = 2500
@export var flower_count: int = 4000
@export var tree_cell_size: float = 256.0
@export var small_cell_size: float = 128.0
@export var tree_view_distance: float = 900.0
@export var small_view_distance: float = 220.0
@export var with_collision: bool = true

var _layout: ValleyLayout


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	if terrain == null or terrain.data == null:
		push_warning("ValleyScatter: no terrain")
		return
	_layout = ValleyLayout.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	var t0: int = Time.get_ticks_msec()
	_place("Pines", ["pine_a", "pine_b", "pine_c"], pine_count, rng, _pine_weight, 0.8, 1.15, 1.5,
		tree_cell_size, tree_view_distance, "trunk")
	# Autumn trees are a rare accent (1 in 7).
	_place("Trees", ["tree_round_a", "tree_round_b", "tree_round_c", "tree_round_a", "tree_round_b", "tree_round_c", "tree_autumn_a"], tree_count, rng,
		_tree_weight, 0.85, 1.15, 2.0, tree_cell_size, tree_view_distance, "trunk")
	_place("Rocks", ["rock_a", "rock_b", "rock_c", "rock_flat_a", "rock_slab_a"], rock_count, rng, _rock_weight,
		0.7, 1.7, 0.5, small_cell_size, small_view_distance * 1.5, "rock", true)
	_place("Bushes", ["bush_a", "bush_b"], bush_count, rng, _bush_weight, 0.8, 1.4, 0.5,
		small_cell_size, small_view_distance, "")
	# v2 ground layer (docs/new_references/nature): young pines at forest edges, ferns under
	# the trees, flower patches in the meadows.
	_place("YoungPines", ["pine_young_a"], young_pine_count, rng, _bush_weight, 0.7, 1.3, 1.0,
		small_cell_size, small_view_distance * 1.5, "")
	_place("Ferns", ["fern_a"], fern_count, rng, _fern_weight, 0.8, 1.5, 0.3,
		64.0, 110.0, "")
	_place("Flowers", ["flowers_red", "flowers_white", "flowers_white", "flowers_yellow"], flower_count, rng,
		_flower_weight, 0.8, 1.4, 0.2, 64.0, 90.0, "", false, false)  # no shadows: 0.4 m plants in shadowless grass
	print("ValleyScatter: built in %d ms" % (Time.get_ticks_msec() - t0))


# Weights: probability (0..1) that a candidate point keeps an instance.
func _pine_weight(x: float, z: float, slope: float) -> float:
	var hills: float = ValleyLayout.hill_factor(x, z)
	return _layout.forest_density(x, z) * lerpf(0.25, 1.0, hills) * (1.0 - smoothstep(0.7, 1.0, slope))


func _tree_weight(x: float, z: float, slope: float) -> float:
	var hills: float = ValleyLayout.hill_factor(x, z)
	return _layout.forest_density(x, z) * lerpf(1.0, 0.3, hills) * (1.0 - smoothstep(0.45, 0.7, slope))


func _rock_weight(x: float, z: float, slope: float) -> float:
	return 0.08 + smoothstep(0.25, 0.7, slope) * 0.8 + ValleyLayout.rim_factor(x, z) * 0.3


func _fern_weight(x: float, z: float, slope: float) -> float:
	return smoothstep(0.2, 0.6, _layout.forest_density(x, z)) * (1.0 - smoothstep(0.5, 0.8, slope))


func _flower_weight(x: float, z: float, slope: float) -> float:
	var meadow: float = (1.0 - smoothstep(0.1, 0.35, _layout.forest_density(x, z))) * (1.0 - ValleyLayout.hill_factor(x, z) * 0.7)
	return meadow * (1.0 - smoothstep(0.3, 0.6, slope)) * (1.0 - ValleyLayout.rim_factor(x, z))


func _bush_weight(x: float, z: float, slope: float) -> float:
	var d: float = _layout.forest_density(x, z)
	return (0.1 + smoothstep(0.05, 0.3, d) * (1.0 - smoothstep(0.6, 0.9, d)) * 0.9) * (1.0 - smoothstep(0.5, 0.8, slope))


func _place(group_name: String, names: Array, count: int, rng: RandomNumberGenerator, weight: Callable,
		min_scale: float, max_scale: float, clearance: float, cell_size: float, view_distance: float,
		collider: String, align_to_ground: bool = false, shadows: bool = true) -> void:
	var meshes: Array[Mesh] = []
	var cache: Dictionary = {}
	for n: String in names:
		if not cache.has(n):
			cache[n] = PaletteMaterials.load_mesh(KIT + n + ".glb")
		if cache[n]:
			meshes.append(cache[n])
	if meshes.is_empty():
		return
	var limit: float = ValleyLayout.HALF - 12.0
	var cells: Dictionary = {}  # Vector3i(cx, cz, variant) -> Array[Transform3D]
	var placed: Array = []  # [Transform3D, Mesh]
	var attempts: int = 0
	while placed.size() < count and attempts < count * 30:
		attempts += 1
		var x: float = rng.randf_range(-limit, limit)
		var z: float = rng.randf_range(-limit, limit)
		if _layout.is_kept_clear(x, z, clearance):
			continue
		var nrm: Vector3 = terrain.data.get_normal(Vector3(x, 0.0, z))
		if not nrm.is_finite():
			continue
		var slope: float = sqrt(maxf(1.0 - nrm.y * nrm.y, 0.0)) / maxf(nrm.y, 0.05)
		if rng.randf() > float(weight.call(x, z, slope)):
			continue
		var y: float = terrain.data.get_height(Vector3(x, 0.0, z))
		if not is_finite(y):
			continue
		var s: float = rng.randf_range(min_scale, max_scale)
		var xb := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		var sink: float = 0.1 * s
		if align_to_ground:
			# Lean with the slope and sink deeper so no edge floats above the ground.
			xb = Basis(Quaternion(Vector3.UP, nrm.normalized())) * xb
			sink = (0.15 + slope * 0.5) * s
		var variant: int = rng.randi() % meshes.size()
		var xf := Transform3D(xb, Vector3(x, y - sink, z))
		# Names repeated as weights share one mesh: group them together, not one MultiMesh each.
		var key := Vector3i(floori(x / cell_size), floori(z / cell_size), meshes.find(meshes[variant]))
		if not cells.has(key):
			cells[key] = [] as Array[Transform3D]
		(cells[key] as Array[Transform3D]).append(xf)
		placed.append([xf, meshes[variant]])
	var group := Node3D.new()
	group.name = group_name
	add_child(group)
	for key: Vector3i in cells:
		var xforms: Array[Transform3D] = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[key.z]
		mm.instance_count = xforms.size()
		for k: int in xforms.size():
			mm.set_instance_transform(k, xforms[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d_%d" % [group_name, key.x, key.y, key.z]
		mmi.multimesh = mm
		if not shadows:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = view_distance
		mmi.visibility_range_end_margin = view_distance * 0.1
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		group.add_child(mmi)
	if with_collision and collider != "":
		_colliders(group_name, placed, collider)


func _colliders(group_name: String, placed: Array, kind: String) -> void:
	var body := StaticBody3D.new()
	body.name = group_name + "Body"
	body.set_meta(&"surface", &"rock" if kind == "rock" else &"wood")
	add_child(body)
	var hulls: Dictionary = {}  # Mesh -> ConvexPolygonShape3D, shared by every rock of that model
	for item: Array in placed:
		var xf: Transform3D = item[0]
		var mesh: Mesh = item[1]
		var aabb: AABB = mesh.get_aabb()
		var s: float = xf.basis.get_scale().x
		var cs := CollisionShape3D.new()
		if kind == "rock":
			# The rock's own outline (its convex hull, uniformly scaled with it): a box round a
			# rounded rock stood out past its surface, so vehicles hit air beside it.
			if not hulls.has(mesh):
				hulls[mesh] = mesh.create_convex_shape(true, false)
			cs.shape = hulls[mesh]
			cs.transform = xf
		else:
			var trunk_h: float = minf(aabb.size.y * 0.5, 4.0) * s
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.3 * s
			cyl.height = trunk_h
			cs.shape = cyl
			cs.transform = Transform3D(Basis(), xf.origin + Vector3(0, trunk_h * 0.5, 0))
		body.add_child(cs)
