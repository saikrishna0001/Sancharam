@tool
class_name VehicleLabBuilder
extends Node3D
## Builds the vehicle test arena from code (WP2.1). Everything sits on a 700 x 900 m
## asphalt plane; each test has its own lane so harness runs never meet:
## The plane spans x -350..350, z -750..300.
##   x = 0      long straight (acceleration, braking, rest)
##   x = 14     high-speed lane: 5 cm bumps and a 4 degree crest, for 140 km/h
##   x = 40     slopes of 5, 15 and 30 degrees with landings
##   x = -40    bump strip and washboard
##   x = -60    kerbs
##   x = 80     tabletop jump: 12 degree kicker, 12 m table, 8 degree ramp down
##   x = -100   slalom cones (markers, no collision)
##   x = 150    grip zones: mud, sand, ice
##   (-180, 160) open pad with a painted figure-eight; (-170, -260) banked turn
##   x = 200..320  grip pads, 26 x 240 m, one per surface (brake and turn tests), two rows
## Ground bodies carry a "surface" meta (SurfaceType ids).

const MAT_DIR: String = "res://shared/materials/"
## Spawn transforms for the drive harness and manual driving (facing -Z unless noted).
const SPAWNS: Dictionary = {
	&"straight": Vector3(0, 0, 0),
	&"high_speed": Vector3(14, 0, 0),
	&"slope": Vector3(40, 0, -6),
	&"bumps": Vector3(-40, 0, 0),
	&"kerbs": Vector3(-60, 0, 0),
	&"jump": Vector3(80, 0, 0),
	&"slalom": Vector3(-100, 0, 0),
	&"surfaces": Vector3(150, 0, 0),
	&"figure_eight": Vector3(-180, 0, 190),
	&"reverse": Vector3(-130, 0, 60),
	&"tip_over": Vector3(-20, 0, 40),
}
## Grip pads: surface -> [pad centre x, pad start z, palette material]. Runs go towards -Z.
const GRIP_PADS: Dictionary = {
	&"asphalt": [200.0, 0.0, "asphalt"],
	&"grass": [230.0, 0.0, "grass_mid"],
	&"dirt": [260.0, 0.0, "dirt"],
	&"gravel": [290.0, 0.0, "gravel"],
	&"mud": [320.0, 0.0, "rock_dark"],
	&"sand": [200.0, -260.0, "sand"],
	&"snow": [230.0, -260.0, "snow"],
	&"water": [260.0, -260.0, "water_shallow"],
	&"ice": [290.0, -260.0, "glass"],
}
const PAD_SIZE := Vector2(26.0, 240.0)


## Where a run on a grip pad starts.
static func pad_spawn(surface: StringName) -> Vector3:
	var pad: Array = GRIP_PADS[surface]
	return Vector3(pad[0], 0.0, pad[1] - 6.0)


func _ready() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_block(Vector3(700, 1, 1050), Vector3(0, -0.5, -225), 0.0, 0.0, "asphalt", &"asphalt")
	_lane_paint(0.0)
	_lane_paint(14.0)
	_high_speed_lane()
	_slopes()
	_bumps()
	_kerbs()
	_jump()
	_slalom()
	_grip_zones()
	_grip_pads()
	_figure_eight()
	_banked_turn()


func _lane_paint(x: float) -> void:
	for i: int in 60:
		_mesh_only(Vector3(0.18, 0.012, 3.0), Vector3(x - 3.0, 0.006, -10.0 - i * 9.0), "road_line_white")


func _high_speed_lane() -> void:
	for i: int in 24:  # 5 cm bumps every 2.5 m from z = -380
		_block(Vector3(6, 0.05, 0.5), Vector3(14, 0.025, -380.0 - i * 2.5), 0.0, 0.0, "rock_light", &"asphalt")
	# A gentle crest: 4 degrees up for 20 m, then down.
	var deg: float = 4.0
	var run: float = 20.0
	var rise: float = run * tan(deg_to_rad(deg))
	var length: float = run / cos(deg_to_rad(deg))
	_block(Vector3(8, 0.4, length), Vector3(14, rise * 0.5 - 0.2, -460.0 - run * 0.5), deg_to_rad(deg), 0.0, "concrete", &"asphalt")
	_block(Vector3(8, 0.4, length), Vector3(14, rise * 0.5 - 0.2, -480.0 - run * 0.5), -deg_to_rad(deg), 0.0, "concrete", &"asphalt")


func _slopes() -> void:
	var z: float = -30.0
	for deg: float in [15.0, 5.0, 30.0]:
		var rise: float = 4.0
		var run: float = rise / tan(deg_to_rad(deg))
		var length: float = sqrt(run * run + rise * rise)
		var x: float = 40.0 if deg == 15.0 else (52.0 if deg == 5.0 else 64.0)
		_block(Vector3(8, 0.4, length), Vector3(x, rise * 0.5 - 0.2 / cos(deg_to_rad(deg)), z - run * 0.5),
				deg_to_rad(deg), 0.0, "rock_light", &"concrete")
		_block(Vector3(8, rise, 14), Vector3(x, rise * 0.5, z - run - 7.0), 0.0, 0.0, "concrete", &"concrete")


func _bumps() -> void:
	for i: int in 20:  # 8 cm bumps every 1.6 m
		_block(Vector3(6, 0.08, 0.4), Vector3(-40, 0.04, -20.0 - i * 1.6), 0.0, 0.0, "rock_light", &"asphalt")
	for i: int in 90:  # washboard: 3 cm ridges every 0.4 m
		_block(Vector3(6, 0.03, 0.18), Vector3(-40, 0.015, -60.0 - i * 0.4), 0.0, 0.0, "dirt", &"dirt")


func _kerbs() -> void:
	for i: int in 6:  # 15 cm kerbs at 30 degrees across the lane
		var b := _block(Vector3(10, 0.15, 0.35), Vector3(-60, 0.075, -20.0 - i * 10.0), 0.0, deg_to_rad(30.0), "paint_red", &"concrete")
		b.rotation.y = deg_to_rad(30.0 if i % 2 == 0 else -30.0)


func _jump() -> void:
	var deg: float = 12.0
	var rise: float = 1.6
	var run: float = rise / tan(deg_to_rad(deg))
	var length: float = sqrt(run * run + rise * rise)
	_block(Vector3(7, 0.4, length), Vector3(80, rise * 0.5 - 0.2, -50.0 - run * 0.5), deg_to_rad(deg), 0.0, "wood_pole", &"wood")
	# Tabletop: a 12 m flat table straight after the lip (short jumps land on it, never
	# against a wall), then a ramp down at 8 degrees.
	var table: float = 12.0
	var land_run: float = rise / tan(deg_to_rad(8.0))
	var land_len: float = sqrt(land_run * land_run + rise * rise)
	_block(Vector3(7, rise, table), Vector3(80, rise * 0.5, -50.0 - run - table * 0.5), 0.0, 0.0, "wood_pole", &"wood")
	_block(Vector3(7, 0.4, land_len), Vector3(80, rise * 0.5 - 0.2, -50.0 - run - table - land_run * 0.5),
			-deg_to_rad(8.0), 0.0, "wood_pole", &"wood")


func _slalom() -> void:
	for i: int in 16:
		var cone := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.06
		mesh.bottom_radius = 0.28
		mesh.height = 0.7
		cone.mesh = mesh
		cone.material_override = _material("paint_red")
		cone.position = Vector3(-100.0 + (1.8 if i % 2 == 0 else -1.8), 0.35, -20.0 - i * 15.0)
		add_child(cone)


func _grip_zones() -> void:
	var z: float = -20.0
	for zone: Array in [["mud", "dirt"], ["sand", "sand"], ["ice", "glass"]]:
		_block(Vector3(24, 0.02, 30), Vector3(150, 0.01, z - 15.0), 0.0, 0.0, zone[1], StringName(zone[0]))
		z -= 40.0


func _grip_pads() -> void:
	for surface: StringName in GRIP_PADS:
		var pad: Array = GRIP_PADS[surface]
		_block(Vector3(PAD_SIZE.x, 0.02, PAD_SIZE.y), Vector3(pad[0], 0.01, pad[1] - PAD_SIZE.y * 0.5),
				0.0, 0.0, pad[2], surface)


func _figure_eight() -> void:
	for c: Vector2 in [Vector2(-180, 160), Vector2(-180, 220)]:
		for i: int in 36:
			var a: float = TAU * i / 36.0
			_mesh_only(Vector3(0.5, 0.012, 1.4), Vector3(c.x + cos(a) * 30.0, 0.006, c.y + sin(a) * 30.0), "paint_cream", -a)


func _banked_turn() -> void:
	var centre := Vector3(-170, 0, -260)
	var radius: float = 45.0
	var bank: float = deg_to_rad(15.0)
	for i: int in 28:  # a half circle of banked panels
		var a: float = PI * i / 27.0
		var p := centre + Vector3(cos(a) * radius, 0.0, sin(a) * radius)
		var b := _block(Vector3(10, 0.4, 5.5), p + Vector3(0, 1.2, 0), 0.0, 0.0, "concrete", &"asphalt")
		b.rotation = Vector3(0.0, -a, bank)  # outer edge up


func _material(pal: String) -> Material:
	return load(MAT_DIR + "pal_" + pal + ".tres") as Material


## Static box with mesh and collider. `pitch` tilts it about X (rising towards -Z).
func _block(size: Vector3, pos: Vector3, pitch: float, _yaw: float, pal: String, surface: StringName) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.x = pitch
	body.set_meta(&"surface", surface)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = _material(pal)
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	add_child(body)
	return body


func _mesh_only(size: Vector3, pos: Vector3, pal: String, yaw: float = 0.0) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = _material(pal)
	mesh.position = pos
	mesh.rotation.y = yaw
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
