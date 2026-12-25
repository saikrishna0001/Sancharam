@tool
extends Node3D
## Builds the walk test arena from code (WP1.1): concrete lane and grass field, ramps of
## 10-50 degrees (50 is steeper than floor_max_angle 46, so it must be unclimbable), stairs
## (visual steps with a smooth ramp collider), jump platforms of 0.4-1.3 m (jump height
## 1.1 m), a low tunnel for the camera spring arm, and a wall.
## Each body carries a "surface" meta used for footsteps.

const MAT_DIR: String = "res://shared/materials/"


func _ready() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_block(Vector3(160, 1, 160), Vector3(0, -0.5, 0), 0.0, "grass_mid", &"grass")
	_block(Vector3(6, 0.1, 90), Vector3(0, -0.04, -35), 0.0, "concrete", &"concrete")
	# Ramps along +X, each climbing 3 m towards -Z, with a landing on top.
	var x: float = 10.0
	for deg: float in [10.0, 20.0, 30.0, 40.0, 50.0]:
		var rise: float = 3.0
		var run: float = rise / tan(deg_to_rad(deg))
		var length: float = sqrt(run * run + rise * rise)
		# Lower by half the slab thickness so the top surface starts flush with the ground.
		var mid := Vector3(x, rise * 0.5 - 0.15 / cos(deg_to_rad(deg)), -6.0 - run * 0.5)
		_block(Vector3(4, 0.3, length), mid, deg_to_rad(deg), "rock_light", &"rock")
		_block(Vector3(4, 3.0, 4), Vector3(x, 1.5, -6.0 - run - 2.0), 0.0, "concrete", &"concrete")
		_label_post(Vector3(x, 0, -4.0), deg)
		x += 6.0
	# Stairs: 10 steps of 0.18 m. Steps are visual; a hidden ramp gives smooth collision.
	var step_h: float = 0.18
	var step_d: float = 0.35
	for i: int in 10:
		_mesh_only(Vector3(4, step_h * (i + 1), step_d), Vector3(-12, step_h * (i + 1) * 0.5, -6.0 - step_d * (i + 0.5)), "concrete")
	var stair_run: float = step_d * 10.0
	var stair_rise: float = step_h * 10.0
	var stair_len: float = sqrt(stair_run * stair_run + stair_rise * stair_rise)
	var stair_angle: float = atan2(stair_rise, stair_run)
	_collider_only(Vector3(4, 0.1, stair_len), Vector3(-12, stair_rise * 0.5 - 0.05 / cos(stair_angle), -6.0 - stair_run * 0.5), stair_angle, &"concrete")
	_block(Vector3(4, stair_rise, 4), Vector3(-12, stair_rise * 0.5, -6.0 - stair_run - 2.0), 0.0, "concrete", &"concrete")
	# Jump platforms.
	var z: float = 6.0
	for h: float in [0.4, 0.8, 1.0, 1.3]:
		_block(Vector3(2.5, h, 2.5), Vector3(-12, h * 0.5, z), 0.0, "wood_pole", &"wood")
		z += 4.0
	# Low tunnel (2.4 m clear) behind the spawn, to test the camera spring arm.
	_block(Vector3(0.5, 2.4, 14), Vector3(-2.25, 1.2, 14), 0.0, "brick", &"concrete")
	_block(Vector3(0.5, 2.4, 14), Vector3(2.25, 1.2, 14), 0.0, "brick", &"concrete")
	_block(Vector3(5.0, 0.4, 14), Vector3(0, 2.6, 14), 0.0, "brick", &"concrete")
	# A long wall to walk along and test camera collision.
	_block(Vector3(0.5, 3.0, 30), Vector3(-6, 1.5, -30), 0.0, "brick", &"concrete")


func _material(pal: String) -> Material:
	return load(MAT_DIR + "pal_" + pal + ".tres") as Material


## Static box with mesh and collider. `pitch` tilts it about X (a ramp rising towards -Z).
func _block(size: Vector3, pos: Vector3, pitch: float, pal: String, surface: StringName) -> void:
	var body := StaticBody3D.new()
	body.set_meta(&"surface", surface)
	body.transform = Transform3D(Basis(Vector3.RIGHT, pitch), pos)
	add_child(body)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _material(pal)
	body.add_child(mi)


func _mesh_only(size: Vector3, pos: Vector3, pal: String) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _material(pal)
	mi.position = pos
	add_child(mi)


func _collider_only(size: Vector3, pos: Vector3, pitch: float, surface: StringName) -> void:
	var body := StaticBody3D.new()
	body.set_meta(&"surface", surface)
	body.transform = Transform3D(Basis(Vector3.RIGHT, pitch), pos)
	add_child(body)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)


## A small post with one stripe per 10 degrees, so ramps are easy to tell apart.
func _label_post(pos: Vector3, degrees: float) -> void:
	_mesh_only(Vector3(0.15, 1.2, 0.15), pos + Vector3(-2.4, 0.6, 0), "wood_pole")
	for i: int in int(degrees / 10.0):
		_mesh_only(Vector3(0.2, 0.06, 0.2), pos + Vector3(-2.4, 0.3 + i * 0.18, 0), "road_line_yellow")
