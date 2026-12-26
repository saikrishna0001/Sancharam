class_name ChaseCamera
extends Node3D
## Basic chase camera for vehicles (WP2.1; WP2.5 refines it). Sits behind and above the
## target's interpolated transform, follows its heading with a lag, and leans the view out
## a little with speed. Mouse or right stick orbits; it swings back behind after a pause.
## The mouse is captured at start (click to capture it again after Esc).
## In the world it waits inactive until the player gets on something (VehicleUser calls
## follow() and set_active()).

@export var target: Node3D
@export var distance: float = 7.0
@export var height: float = 2.2
@export var look_height: float = 1.1
@export var follow_rate: float = 6.0  ## heading lag (higher = stiffer)
@export var position_rate: float = 14.0
@export var speed_pullback: float = 0.025  ## extra metres of distance per km/h
@export var fov_base: float = 70.0
@export var fov_speed: float = 0.06  ## extra degrees per km/h
@export var mouse_sensitivity: float = 0.15
@export var recenter_delay: float = 1.5
@export var capture_mouse_on_start: bool = true

var input_enabled: bool = true

var _yaw: float = 0.0
var _orbit_yaw: float = 0.0
var _orbit_pitch: float = 0.0
var _since_orbit: float = 99.0

@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group(&"chase_camera")
	snap_to_target()
	if capture_mouse_on_start and not GameSettings.is_automated_run():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not _camera.current:
		set_active(false)


## Starts following a vehicle with its own camera distances.
func follow(vehicle: VehicleBase) -> void:
	target = vehicle
	distance = vehicle.camera_distance
	height = vehicle.camera_height
	look_height = vehicle.camera_look_height
	_orbit_yaw = 0.0
	_orbit_pitch = 0.0
	snap_to_target()


func set_active(active: bool) -> void:
	_camera.current = active
	input_enabled = active and not GameSettings.is_automated_run()
	set_process(active)
	set_process_unhandled_input(active)
	if active:
		snap_to_target()


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	var motion := event as InputEventMouseMotion
	if motion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_orbit_yaw -= deg_to_rad(motion.relative.x * mouse_sensitivity)
		_orbit_pitch = clampf(_orbit_pitch - deg_to_rad(motion.relative.y * mouse_sensitivity), -0.5, 0.6)
		_since_orbit = 0.0
		return
	var button := event as InputEventMouseButton
	if button and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func snap_to_target() -> void:
	if target == null:
		return
	_yaw = target.global_basis.get_euler().y
	_place(1.0)


func _process(delta: float) -> void:
	if target == null:
		return
	if input_enabled:
		var stick := Vector2(Input.get_axis("look_left", "look_right"), Input.get_axis("look_up", "look_down"))
		if stick.length() > 0.0:
			_orbit_yaw -= stick.x * 2.5 * delta
			_orbit_pitch = clampf(_orbit_pitch + stick.y * 1.5 * delta, -0.5, 0.6)
			_since_orbit = 0.0
	_since_orbit += delta
	if _since_orbit > recenter_delay:
		var r: float = PlayerMovement.smoothing(2.5, delta)
		_orbit_yaw = lerp_angle(_orbit_yaw, 0.0, r)
		_orbit_pitch = lerpf(_orbit_pitch, 0.0, r)
	var xf: Transform3D = target.get_global_transform_interpolated()
	var body := target as RigidBody3D
	var heading: float = xf.basis.get_euler().y
	# Reversing: keep looking forward over the bonnet instead of spinning round.
	_yaw = lerp_angle(_yaw, heading, PlayerMovement.smoothing(follow_rate, delta))
	var kmh: float = body.linear_velocity.length() * 3.6 if body else 0.0
	_camera.fov = lerpf(_camera.fov, fov_base + kmh * fov_speed, PlayerMovement.smoothing(3.0, delta))
	_place(PlayerMovement.smoothing(position_rate, delta), kmh)


func _place(rate: float, kmh: float = 0.0) -> void:
	var xf: Transform3D = target.get_global_transform_interpolated()
	var yaw: float = _yaw + _orbit_yaw
	var back := Vector3(sin(yaw), 0.0, cos(yaw))
	var d: float = distance + kmh * speed_pullback
	var goal: Vector3 = xf.origin + back * d * cos(_orbit_pitch) + Vector3.UP * (height + d * sin(_orbit_pitch))
	global_position = global_position.lerp(goal, rate) if rate < 1.0 else goal
	var focus: Vector3 = xf.origin + Vector3.UP * look_height
	if global_position.distance_squared_to(focus) > 0.01:
		look_at(focus, Vector3.UP)
