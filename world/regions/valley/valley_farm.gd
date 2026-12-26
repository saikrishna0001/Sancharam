@tool
class_name ValleyFarm
extends Node3D
## Places the Blender farm kit (WP1.3b) in the valley clearing: farmhouse with a picket-fenced
## front yard, red barn with lean-to, silo, ranch-rail paddock, hay bales, a mailbox at the
## path, and a power line along the path with a branch to the house. Positions are relative
## to ValleyLayout.clearing_center; heights come from the Terrain3D data. Adds colliders
## (the porch is walkable up its steps) and tells the grass where buildings stand.

const KIT: String = "res://world/kits/farm/"
## Wire attachment points of power_pole.glb in its local space (Blender script POLE_WIRE_POINTS,
## converted to Godot axes).
const POLE_WIRES: Array[Vector3] = [Vector3(-1.05, 9.08, 0.0), Vector3(1.05, 9.08, 0.0), Vector3(0.0, 9.68, 0.0)]
const POLE_SPACING: float = 40.0
const HOUSE_DROP_POINT := Vector3(-4.25, 5.6, 0.0)  # house-local, on the -X gable side
const WINDOW_GLOW: Material = preload("res://shared/materials/pal_window_glow.tres")
const LAMP_COLOR := Color(1.0, 0.8, 0.56)

@export var terrain: Terrain3D
@export var with_collision: bool = true
@export var wire_view_distance: float = 500.0
@export var wire_shadow_radius: float = 0.06
@export var wire_shadow_distance: float = 150.0

var _layout: ValleyLayout
var _grass_blocks: Array[Rect2] = []
var _meshes: Dictionary = {}


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_grass_blocks.clear()
	if terrain == null or terrain.data == null:
		push_warning("ValleyFarm: no terrain")
		return
	_layout = ValleyLayout.new()
	var c: Vector2 = _layout.clearing_center
	var house: Transform3D = _building("House", "house_a_green", c + Vector2(-8.0, -10.0), -90.0, _house_shapes())
	_building("Barn", "barn_a", c + Vector2(12.0, 6.0), -90.0, _barn_shapes())
	_building("Silo", "silo_a", c + Vector2(15.0, -3.5), 0.0, [[_cylinder(2.0, 10.0), Vector3(0, 5.0, 0)]])
	# Grass stays out of the buildings (world-space rectangles, slightly larger than the footprints).
	_grass_blocks.append(Rect2(c + Vector2(-15.0, -14.6), Vector2(11.0, 9.2)))
	_grass_blocks.append(Rect2(c + Vector2(4.3, 0.7), Vector2(15.4, 15.0)))
	_grass_blocks.append(Rect2(c + Vector2(12.8, -5.7), Vector2(4.4, 4.4)))
	# Picket fence around the front yard, gate in front of the porch steps.
	var pickets: Array[Transform3D] = []
	for run: Array in [[Vector2(-18, -17), Vector2(-18, -11)], [Vector2(-18, -9), Vector2(-18, -3)],
			[Vector2(-18, -17), Vector2(-6, -17)], [Vector2(-18, -3), Vector2(-6, -3)]]:
		_fence_run(c + run[0], c + run[1], 2.0, pickets, Vector3(0, 0.55, 0), Vector3(0, 1.1, 0.12))
	_multimesh("PicketFence", "fence_picket", pickets)
	_multimesh("PicketPosts", "fence_picket_post", _posts([c + Vector2(-18, -11), c + Vector2(-18, -9), c + Vector2(-6, -17), c + Vector2(-6, -3)]))
	# Ranch-rail paddock beside the barn, gate on the west side.
	var rails: Array[Transform3D] = []
	for run: Array in [[Vector2(2, 18), Vector2(22, 18)], [Vector2(22, 18), Vector2(22, 30)],
			[Vector2(22, 30), Vector2(2, 30)], [Vector2(2, 30), Vector2(2, 26)], [Vector2(2, 23), Vector2(2, 18)]]:
		_fence_run(c + run[0], c + run[1], 3.0, rails, Vector3(0, 0.65, 0.03), Vector3(0, 1.3, 0.2))
	_multimesh("RailFence", "fence_rail", rails)
	_multimesh("RailPosts", "fence_rail_post", _posts([c + Vector2(2, 26), c + Vector2(2, 23)]))
	# Hay: two bales under the lean-to, two in the paddock.
	var bales: Array[Transform3D] = []
	for p: Vector3 in [Vector3(10.0, 0, 13.2), Vector3(13.0, 20.0, 13.4), Vector3(8.0, 35.0, 22.0), Vector3(11.5, -15.0, 25.0)]:
		bales.append(_ground_xform(c + Vector2(p.x, p.z), p.y))
	_multimesh("HayBales", "hay_bale", bales)
	if with_collision:
		var body := _body("HayBody", &"grass")
		for xf: Transform3D in bales:
			var cs := CollisionShape3D.new()
			cs.shape = _cylinder(0.7, 1.2)
			cs.transform = xf * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, 0.7, 0))
			body.add_child(cs)
	# Mailbox at the path, level with the house.
	var mz: float = c.y - 10.0
	var mailbox: Transform3D = _ground_xform(Vector2(ValleyLayout.path_x(mz) + ValleyLayout.PATH_HALF_WIDTH + 0.9, mz), 90.0)
	_multimesh("Mailbox", "mailbox", [mailbox])
	if with_collision:
		_box_shape(_body("MailboxBody", &"metal"), mailbox, Vector3(0, 0.65, 0), Vector3(0.3, 1.3, 0.55))
	_power_line(house, c)
	_night_lights(house, mailbox)


# ------------------------------------------------------------------ buildings

func _house_shapes() -> Array:
	var shapes: Array = [
		[_box(Vector3(8.5, 6.2, 7.3)), Vector3(0, 3.1, 0)],
		[_box(Vector3(8.0, 0.6, 2.2)), Vector3(0, 0.3, 4.7)],  # porch deck
		[_box(Vector3(2.6, 0.9, 0.08)), Vector3(-2.55, 1.05, 5.65)],  # railings
		[_box(Vector3(2.6, 0.9, 0.08)), Vector3(2.55, 1.05, 5.65)],
		[_box(Vector3(0.08, 0.9, 2.05)), Vector3(-3.85, 1.05, 4.625)],
		[_box(Vector3(0.08, 0.9, 2.05)), Vector3(3.85, 1.05, 4.625)],
	]
	for x: float in [-3.85, -1.25, 1.25, 3.85]:
		shapes.append([_box(Vector3(0.16, 2.7, 0.16)), Vector3(x, 1.95, 5.65)])
	# Steps as a smooth ramp (0 m at z 6.7 up to the 0.6 m deck at z 5.8), like the arena stairs.
	var a: float = atan2(0.6, 0.9)
	var basis := Basis(Vector3.RIGHT, a)
	shapes.append([_box(Vector3(1.4, 0.1, sqrt(0.9 * 0.9 + 0.6 * 0.6))),
		Transform3D(basis, Vector3(0, 0.3, 6.25) - basis.y * 0.05)])
	return shapes


func _barn_shapes() -> Array:
	var shapes: Array = [[_box(Vector3(10.0, 8.4, 14.0)), Vector3(0, 4.2, 0)]]
	for z: float in [5.0, 1.7, -1.7, -5.0]:
		shapes.append([_box(Vector3(0.18, 2.85, 0.18)), Vector3(9.0, 1.425, z)])
	return shapes


## Places one model with its own collider shapes (model-local). Returns its transform.
func _building(node_name: String, model: String, at: Vector2, yaw_deg: float, shapes: Array) -> Transform3D:
	var xf: Transform3D = _ground_xform(at, yaw_deg)
	xf.origin.y -= 0.05
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _mesh(model)
	mi.transform = xf
	add_child(mi)
	if model.begins_with("house"):
		# Windows glow warm at night (TimeOfDay drives the glow material's emission).
		for s: int in mi.mesh.get_surface_count():
			var mat: Material = mi.mesh.surface_get_material(s)
			if mat and mat.resource_path.get_file().get_basename() == "pal_glass":
				mi.set_surface_override_material(s, WINDOW_GLOW)
	if with_collision:
		var body := _body(node_name + "Body", &"wood")
		body.transform = xf
		for item: Array in shapes:
			var cs := CollisionShape3D.new()
			cs.shape = item[0]
			cs.transform = item[1] if item[1] is Transform3D else Transform3D(Basis(), item[1])
			body.add_child(cs)
	return xf


# ------------------------------------------------------------------ night lights

## Porch lamp, barn yard light and a street light at the farm drive. They join the
## "night_lights" group; TimeOfDay sets their energy from the preset lamp level.
func _night_lights(house: Transform3D, mailbox: Transform3D) -> void:
	var porch := OmniLight3D.new()
	porch.name = "PorchLight"
	porch.omni_range = 8.0
	porch.omni_attenuation = 1.4
	porch.transform = Transform3D(Basis(), house * Vector3(0.0, 2.7, 4.6))
	_lamp(porch, 1.6)
	var barn: Transform3D = _ground_xform(_layout.clearing_center + Vector2(12.0, 6.0), -90.0)
	var yard := SpotLight3D.new()
	yard.name = "BarnYardLight"
	yard.spot_range = 16.0
	yard.spot_angle = 55.0
	yard.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-115.0)), Vector3(0.0, 6.2, 7.4))
	yard.transform = barn * yard.transform
	_lamp(yard, 3.0)
	# Street light beside the mailbox, arm reaching over the path (model arm points +Z).
	var at: Vector3 = mailbox.origin
	var post: Transform3D = _ground_xform(Vector2(at.x + 0.7, at.z + 3.0), -90.0)
	_multimesh("StreetLight", "street_light", [post])
	if with_collision:
		var body := _body("StreetLightBody", &"metal")
		var cs := CollisionShape3D.new()
		cs.shape = _cylinder(0.14, 7.0)
		cs.transform = post * Transform3D(Basis(), Vector3(0, 3.5, 0))
		body.add_child(cs)
	var street := SpotLight3D.new()
	street.name = "StreetLamp"
	street.spot_range = 20.0
	street.spot_angle = 62.0
	street.transform = post * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 6.8, 2.0))
	_lamp(street, 5.0)


## Every lamp casts soft shadows like the sun (STYLE_BIBLE section 4): a light size for
## contact-hardening penumbrae plus blur.
func _lamp(light: Light3D, energy: float) -> void:
	light.light_color = LAMP_COLOR
	light.shadow_enabled = true
	light.shadow_blur = 1.8
	light.light_size = 0.25
	light.light_energy = 0.0
	light.visible = false
	light.set_meta(&"base_energy", energy)
	light.add_to_group(&"night_lights")
	add_child(light)


# ------------------------------------------------------------------ fences

## Fills `out` with segment transforms from a to b. Segments are sheared to follow the ground
## (posts stay vertical) and stretched so a whole number fits.
func _fence_run(a: Vector2, b: Vector2, seg_len: float, out: Array[Transform3D], shape_center: Vector3, shape_size: Vector3) -> void:
	var d: Vector2 = b - a
	var n: int = maxi(1, int(ceil(d.length() / seg_len - 0.15)))
	var step: Vector2 = d / n
	var dir: Vector2 = d.normalized()
	var body: StaticBody3D = _body("FenceBody", &"wood") if with_collision else null
	for i: int in n:
		var p0: Vector2 = a + step * i
		var p1: Vector2 = p0 + step
		var h0: float = _height(p0)
		var h1: float = _height(p1)
		var x_axis := Vector3(step.x, h1 - h0, step.y) / seg_len
		var basis := Basis(x_axis, Vector3.UP, Vector3(-dir.y, 0.0, dir.x))
		out.append(Transform3D(basis, Vector3(p0.x, h0 - 0.03, p0.y)))
		if body:
			var yaw := Basis(Vector3.RIGHT * dir.x + Vector3.BACK * dir.y, Vector3.UP, Vector3(-dir.y, 0.0, dir.x))
			var mid := Vector3((p0.x + p1.x) * 0.5, (h0 + h1) * 0.5, (p0.y + p1.y) * 0.5)
			var cs := CollisionShape3D.new()
			cs.shape = _box(Vector3(step.length(), shape_size.y, shape_size.z))
			cs.transform = Transform3D(yaw, mid + yaw * Vector3(0, shape_center.y, shape_center.z))
			body.add_child(cs)


func _posts(points: Array[Vector2]) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for p: Vector2 in points:
		out.append(_ground_xform(p, 0.0))
	return out


# ------------------------------------------------------------------ power line

func _power_line(house: Transform3D, c: Vector2) -> void:
	var poles: Array[Transform3D] = []
	var z: float = -ValleyLayout.POLE_END
	while z <= ValleyLayout.POLE_END + 0.1:
		var p := Vector2(ValleyLayout.pole_x(z), z)
		var ahead := Vector2(ValleyLayout.pole_x(z + 5.0), z + 5.0)
		poles.append(_ground_xform(p, rad_to_deg(atan2(ahead.x - p.x, ahead.y - p.y))))
		z += POLE_SPACING
	# Transformer pole beside the house, fed from the nearest line pole.
	var tx_pos: Vector2 = c + Vector2(-9.0, -19.5)
	var nearest: Transform3D = poles[0]
	for xf: Transform3D in poles:
		if Vector2(xf.origin.x, xf.origin.z).distance_to(tx_pos) < Vector2(nearest.origin.x, nearest.origin.z).distance_to(tx_pos):
			nearest = xf
	var to_line := Vector2(nearest.origin.x, nearest.origin.z) - tx_pos
	var tx: Transform3D = _ground_xform(tx_pos, rad_to_deg(atan2(to_line.x, to_line.y)))
	_multimesh("PowerPoles", "power_pole", poles)
	_multimesh("TransformerPole", "power_pole_tx", [tx])
	var spans: Array = []
	for i: int in poles.size() - 1:
		for w: Vector3 in POLE_WIRES:
			spans.append([poles[i] * w, poles[i + 1] * w])
	spans.append([nearest * POLE_WIRES[2], tx * POLE_WIRES[2]])
	spans.append([nearest * POLE_WIRES[1], tx * POLE_WIRES[0]])
	spans.append([tx * (POLE_WIRES[2] + Vector3(0, -1.6, 0)), house * HOUSE_DROP_POINT])
	_wires(spans)
	if with_collision:
		var body := _body("PoleBody", &"wood")
		for xf: Transform3D in poles + [tx]:
			var cs := CollisionShape3D.new()
			cs.shape = _cylinder(0.16, 9.5)
			cs.transform = Transform3D(Basis(), xf.origin + Vector3(0, 4.75, 0))
			body.add_child(cs)


## Sagging wires as thin four-sided tubes in one mesh.
func _wires(spans: Array) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Wires"
	mi.mesh = _wire_mesh(spans, 0.022)
	mi.material_override = PaletteMaterials.lookup("pal_rubber")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = wire_view_distance
	add_child(mi)
	# Shadow-only stand-in, thicker than a shadow-map texel, so the wires cast a continuous
	# soft line (the real 2 cm wire breaks into crawling dots in the shadow map).
	var shadow := MeshInstance3D.new()
	shadow.name = "WireShadows"
	shadow.mesh = _wire_mesh(spans, wire_shadow_radius)
	shadow.material_override = PaletteMaterials.lookup("pal_rubber")
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shadow.visibility_range_end = wire_shadow_distance
	add_child(shadow)


func _wire_mesh(spans: Array, r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 10
	for span: Array in spans:
		var a: Vector3 = span[0]
		var b: Vector3 = span[1]
		var length: float = a.distance_to(b)
		var sag: float = maxf(0.3, length * 0.025)
		var pts: Array[Vector3] = []
		for k: int in segs + 1:
			var t: float = float(k) / segs
			pts.append(a.lerp(b, t) + Vector3(0, -4.0 * sag * t * (1.0 - t), 0))
		for k: int in segs:
			var p: Vector3 = pts[k]
			var q: Vector3 = pts[k + 1]
			var fwd: Vector3 = (q - p).normalized()
			var side: Vector3 = fwd.cross(Vector3.UP).normalized() * r
			var up: Vector3 = side.cross(fwd).normalized() * r
			var ring: Array[Vector3] = [side, up, -side, -up]
			for j: int in 4:
				var o0: Vector3 = ring[j]
				var o1: Vector3 = ring[(j + 1) % 4]
				var n: Vector3 = (o0 + o1).normalized()
				st.set_normal(n)
				st.add_vertex(p + o0)
				st.add_vertex(q + o0)
				st.add_vertex(q + o1)
				st.add_vertex(p + o0)
				st.add_vertex(q + o1)
				st.add_vertex(p + o1)
	return st.commit()


func _mesh(model: String) -> Mesh:
	if not _meshes.has(model):
		_meshes[model] = PaletteMaterials.load_mesh(KIT + model + ".glb")
	return _meshes[model]


func _height(p: Vector2) -> float:
	var h: float = terrain.data.get_height(Vector3(p.x, 0.0, p.y))
	return h if is_finite(h) else 0.0


func _ground_xform(p: Vector2, yaw_deg: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(p.x, _height(p), p.y))


func _multimesh(node_name: String, model: String, xforms: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _mesh(model)
	mm.instance_count = xforms.size()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	add_child(mmi)


func _body(node_name: String, surface: StringName) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.set_meta(&"surface", surface)
	add_child(body)
	return body


func _box_shape(body: StaticBody3D, xf: Transform3D, center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = _box(size)
	cs.transform = xf * Transform3D(Basis(), center)
	body.add_child(cs)


func _box(size: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = size
	return b


func _cylinder(radius: float, height: float) -> CylinderShape3D:
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	return c


## True where grass blades must not grow (inside buildings).
func blocks_grass(x: float, z: float) -> bool:
	for r: Rect2 in _grass_blocks:
		if r.has_point(Vector2(x, z)):
			return true
	return false
