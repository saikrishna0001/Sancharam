class_name VehicleDebugDraw
extends MeshInstance3D
## Draws each wheel's suspension ray and tyre forces (F5, or SHOW FORCES in the F4 tuning panel). Ray: green in contact,
## red in the air. Blue = load, yellow = sideways force, orange = drive or brake force.
## Debug only: it rebuilds an ImmediateMesh every frame while visible.

const FORCE_SCALE: float = 1.0 / 6000.0  ## metres per newton

@export var vehicle: VehicleBase

var _mesh := ImmediateMesh.new()


func _ready() -> void:
	top_level = true
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	material_override = mat
	add_to_group(&"vehicle_debug_draw")
	visible = vehicle != null and vehicle.debug_draw


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_vehicle_debug") and vehicle:
		vehicle.debug_draw = not vehicle.debug_draw
		visible = vehicle.debug_draw


func _process(_delta: float) -> void:
	visible = vehicle != null and vehicle.debug_draw
	_mesh.clear_surfaces()
	if not visible or vehicle == null or vehicle.wheels.is_empty():
		return
	global_transform = Transform3D.IDENTITY
	_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var up: Vector3 = vehicle.global_basis.y
	for w: VehicleWheel in vehicle.wheels:
		var top: Vector3 = w.global_position
		var reach: float = vehicle.config.rest_length + vehicle.config.wheel_radius
		var end: Vector3 = w.contact_point if w.in_contact else top - up * reach
		_line(top, end, Color.GREEN if w.in_contact else Color.RED)
		if not w.in_contact:
			continue
		var n: Vector3 = w.contact_normal
		var fwd: Vector3 = -w.global_basis.z
		if w.steer:
			fwd = fwd.rotated(up, vehicle.steer_angle)
		var side: Vector3 = n.cross(fwd).normalized()
		_line(end, end + up * w.load * FORCE_SCALE, Color(0.3, 0.5, 1.0))
		_line(end, end + side * w.force_lat * FORCE_SCALE, Color.YELLOW if not w.sliding else Color.MAGENTA)
		_line(end, end + fwd * w.force_long * FORCE_SCALE, Color.ORANGE)
	_mesh.surface_end()


func _line(a: Vector3, b: Vector3, c: Color) -> void:
	_mesh.surface_set_color(c)
	_mesh.surface_add_vertex(a)
	_mesh.surface_set_color(c)
	_mesh.surface_add_vertex(b)
