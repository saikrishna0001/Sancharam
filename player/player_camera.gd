class_name PlayerCamera
extends Node3D
## Third-person orbit camera. Lives under the Player but is top-level and follows the
## player's interpolated transform in _process, so it stays smooth at any refresh rate with
## physics interpolation on. Mouse (captured) or right stick to orbit, wheel or D-pad to zoom.
## A SpringArm3D pulls the camera in front of walls, and the arm never reaches below the
## terrain (CameraGround), so a low angle never shows the ground's underside. The pause
## menu releases the mouse; click to capture it again.

@export var target_height: float = 1.5
@export var distance: float = 4.5
@export var min_distance: float = 1.6
@export var max_distance: float = 9.0
@export var zoom_step: float = 0.6
@export_range(-89.0, 0.0) var min_pitch_degrees: float = -70.0
@export_range(0.0, 89.0) var max_pitch_degrees: float = 30.0
@export var mouse_sensitivity: float = 0.15  ## degrees per pixel
@export var stick_speed_degrees: float = 150.0  ## degrees per second at full deflection
@export var invert_y: bool = false
@export var horizontal_follow_rate: float = 30.0
@export var vertical_follow_rate: float = 10.0  ## softer, so steps and jumps do not jolt
@export var capture_mouse_on_start: bool = true
## Metres the camera keeps above the terrain.
@export var ground_clearance: float = 0.45

var yaw: float = 0.0  ## radians; read by Player for camera-relative movement
var input_enabled: bool = true  ## false during automated runs (bench, walk test, screenshots)
var pitch: float = deg_to_rad(-17.0)  ## a little above, looking down at the player

var _target: Node3D
var _input_disabled: bool = false  ## automated runs: never read input again
var _ground := CameraGround.new(self)

@onready var _pitch_node: Node3D = $Pitch
@onready var _spring: SpringArm3D = $Pitch/SpringArm3D


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_target = get_parent() as Node3D
	var body := _target as CollisionObject3D
	if body:
		_spring.add_excluded_object(body.get_rid())
	yaw = _target.global_rotation.y
	global_position = _goal()
	_spring.spring_length = distance
	_apply_rotation()
	if capture_mouse_on_start and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	var motion := event as InputEventMouseMotion
	if motion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= deg_to_rad(motion.relative.x * mouse_sensitivity)
		var dy: float = motion.relative.y * mouse_sensitivity * (-1.0 if invert_y else 1.0)
		pitch -= deg_to_rad(dy)
		return
	var button := event as InputEventMouseButton
	if button and button.pressed:
		match button.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				zoom(-zoom_step)
			MOUSE_BUTTON_WHEEL_DOWN:
				zoom(zoom_step)
			MOUSE_BUTTON_LEFT:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event.is_action_pressed("camera_zoom_in"):
		zoom(-zoom_step)
	elif event.is_action_pressed("camera_zoom_out"):
		zoom(zoom_step)


func _process(delta: float) -> void:
	var look: Vector2 = Vector2.ZERO
	if input_enabled:
		look = Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look != Vector2.ZERO:
		var step: float = deg_to_rad(stick_speed_degrees) * delta
		yaw -= look.x * step
		pitch -= look.y * step * (-1.0 if invert_y else 1.0)
	_apply_rotation()
	var goal: Vector3 = _goal()
	var p: Vector3 = global_position
	var h: float = PlayerMovement.smoothing(horizontal_follow_rate, delta)
	var v: float = PlayerMovement.smoothing(vertical_follow_rate, delta)
	global_position = Vector3(lerpf(p.x, goal.x, h), lerpf(p.y, goal.y, v), lerpf(p.z, goal.z, h))
	var length: float = lerpf(_spring.spring_length, distance, PlayerMovement.smoothing(8.0, delta))
	# The arm points along its +Z: shorten it where the end would go under the terrain.
	_spring.spring_length = _ground.clear_length(_spring.global_position, _spring.global_basis.z.normalized(),
			length, ground_clearance)


## Stops reading mouse and stick input and releases the mouse (automated runs).
func disable_input() -> void:
	input_enabled = false
	_input_disabled = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Hands the view to another camera (riding a vehicle) and back.
func set_active(active: bool) -> void:
	($Pitch/SpringArm3D/Camera3D as Camera3D).current = active
	input_enabled = active and not _input_disabled
	set_process(active)
	if active:
		snap_to_target()


func zoom(amount: float) -> void:
	distance = clampf(distance + amount, min_distance, max_distance)


## Points the camera from a yaw/pitch in degrees (used by screenshots and tests).
func set_view(yaw_degrees: float, pitch_degrees: float) -> void:
	yaw = deg_to_rad(yaw_degrees)
	pitch = deg_to_rad(pitch_degrees)
	_apply_rotation()


func snap_to_target() -> void:
	global_position = _goal()
	_spring.spring_length = distance


func _apply_rotation() -> void:
	pitch = clampf(pitch, deg_to_rad(min_pitch_degrees), deg_to_rad(max_pitch_degrees))
	yaw = wrapf(yaw, -PI, PI)
	rotation = Vector3(0.0, yaw, 0.0)
	_pitch_node.rotation = Vector3(pitch, 0.0, 0.0)


func _goal() -> Vector3:
	return _target.get_global_transform_interpolated().origin + Vector3.UP * target_height
