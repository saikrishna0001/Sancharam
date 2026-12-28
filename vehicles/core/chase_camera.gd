class_name ChaseCamera
extends Node3D
## The camera while riding or driving (WP2.1, views added in WP2.5). V (gamepad View) cycles:
##   CHASE       behind and above, follows the heading with a lag, pulls back with speed;
##               mouse or right stick orbits and it swings back behind after a pause
##   INSIDE      first person from the vehicle's "Body/PovCamera" marker: over the bars on a
##               bike, behind the steering wheel and dashboard in a car or truck; look around
##               with the mouse or stick
##   RIGHT, LEFT alongside the vehicle
##   FRONT       ahead, looking back at the vehicle and its rider
##   CINEMATIC   a director cutting between shots every few seconds: drone orbit, roadside
##               pass-by, low chase, crossing three-quarter, wheel-level, overhead
## Outside views are pulled in front of anything between them and the vehicle (one ray a
## frame). In the world it waits inactive until the player gets on something (VehicleUser
## calls follow() and set_active()).
## Speed blur (MotionBlurEffect on this camera's Compositor) fades in from `blur_from_kmh`
## to `blur_full_kmh`; it is off on foot, standing still and with the setting off.

signal view_changed(view_name: String)

enum View { CHASE, INSIDE, RIGHT, LEFT, FRONT, CINEMATIC }
enum Shot { DRONE, PASS_BY, LOW_CHASE, CROSSING, WHEEL, OVERHEAD }

const VIEW_NAMES: PackedStringArray = ["CHASE VIEW", "FIRST PERSON", "RIGHT SIDE", "LEFT SIDE",
	"FRONT VIEW", "CINEMATIC"]
const SHOT_SECONDS := Vector2(4.5, 7.0)  ## each cinematic shot lasts between these
const INSIDE_NEAR: float = 0.03
const OUTSIDE_NEAR: float = 0.1

@export var target: Node3D
@export var distance: float = 7.4
@export var height: float = 3.0
@export var look_height: float = 0.9
@export var follow_rate: float = 6.0  ## heading lag (higher = stiffer)
@export var position_rate: float = 14.0
@export var speed_pullback: float = 0.025  ## extra metres of distance per km/h
@export var fov_base: float = 70.0
@export var fov_speed: float = 0.06  ## extra degrees per km/h
@export var inside_fov: float = 75.0
@export var mouse_sensitivity: float = 0.15
@export var recenter_delay: float = 1.5
@export var capture_mouse_on_start: bool = true
## Metres the camera keeps above the terrain, whatever the view (CameraGround).
@export var ground_clearance: float = 0.3
@export_group("Motion blur")
@export var blur_from_kmh: float = 50.0
@export var blur_full_kmh: float = 140.0
@export var blur_rate: float = 4.0  ## how quickly the blur follows the speed

var input_enabled: bool = true
var view: View = View.CHASE
var shot: Shot = Shot.DRONE

var _yaw: float = 0.0
var _orbit_yaw: float = 0.0
var _orbit_pitch: float = 0.0
var _since_orbit: float = 99.0
var _shot_time: float = 0.0
var _shot_length: float = 5.0
var _shot_angle: float = 0.0
var _shot_side: float = 1.0
var _anchor: Vector3 = Vector3.ZERO
var _ray: PhysicsRayQueryParameters3D
var _ground := CameraGround.new(self)

var _blur := MotionBlurEffect.new()

@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group(&"chase_camera")
	_ray = PhysicsRayQueryParameters3D.new()
	_ray.collision_mask = 1  # world only: the vehicle and the player never block the view
	var effects: Array[CompositorEffect] = [_blur]
	_camera.compositor = Compositor.new()
	_camera.compositor.compositor_effects = effects
	snap_to_target()
	if capture_mouse_on_start and not GameSettings.is_automated_run():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not _camera.current:
		set_active(false)


## Starts following a vehicle with its own camera distances (the chosen view is kept).
func follow(vehicle: VehicleBase) -> void:
	target = vehicle
	distance = vehicle.camera_distance
	height = vehicle.camera_height
	look_height = vehicle.camera_look_height
	_orbit_yaw = 0.0
	_orbit_pitch = 0.0
	_start_view()
	snap_to_target()


func set_active(active: bool) -> void:
	_camera.current = active
	_hide_rider_head(active and view == View.INSIDE)
	input_enabled = active and not GameSettings.is_automated_run()
	set_process(active)
	set_process_unhandled_input(active)
	_blur.strength = 0.0
	_blur.enabled = false
	if active:
		snap_to_target()


## The next view in the cycle (V).
func cycle_view() -> void:
	set_view(((view + 1) % View.size()) as View)


func set_view(new_view: View) -> void:
	view = new_view
	_orbit_yaw = 0.0
	_orbit_pitch = 0.0
	_start_view()
	snap_to_target()
	view_changed.emit(VIEW_NAMES[view])


## Forces a cinematic shot (tests and screenshots).
## Looks round as the mouse would: yaw offset and pitch (radians, - = from below), until
## the camera recentres. For scripts and tests.
func set_orbit(yaw_offset: float, pitch: float) -> void:
	_orbit_yaw = yaw_offset
	_orbit_pitch = clampf(pitch, -0.5, 0.6)
	_since_orbit = 0.0


func set_shot(new_shot: Shot) -> void:
	_begin_shot(new_shot)
	snap_to_target()


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event.is_action_pressed("vehicle_camera"):
		cycle_view()
		get_viewport().set_input_as_handled()
		return
	var motion := event as InputEventMouseMotion
	if motion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _can_orbit():
		_orbit_yaw -= deg_to_rad(motion.relative.x * mouse_sensitivity)
		_orbit_pitch = clampf(_orbit_pitch - deg_to_rad(motion.relative.y * mouse_sensitivity), -0.5, 0.6)
		_since_orbit = 0.0
		return
	var button := event as InputEventMouseButton
	if button and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _can_orbit() -> bool:
	return view == View.CHASE or view == View.INSIDE


func snap_to_target() -> void:
	if target == null:
		return
	_yaw = target.global_basis.get_euler().y
	_update(1.0, 0.0)


func _start_view() -> void:
	_camera.near = INSIDE_NEAR if view == View.INSIDE else OUTSIDE_NEAR
	_hide_rider_head(view == View.INSIDE)
	if view == View.CINEMATIC:
		_begin_shot(randi() % Shot.size() as Shot)


func _process(delta: float) -> void:
	if target == null:
		return
	_update_blur(delta)
	if input_enabled and _can_orbit():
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
	var heading: float = target.get_global_transform_interpolated().basis.get_euler().y
	_yaw = lerp_angle(_yaw, heading, PlayerMovement.smoothing(follow_rate, delta))
	if view == View.CINEMATIC:
		_shot_time += delta
		if _shot_time > _shot_length or (shot == Shot.PASS_BY and _passed_by()):
			_begin_shot(_next_shot())
			_update(1.0, delta)
			return
	_update(PlayerMovement.smoothing(position_rate, delta), delta)


## Places the camera for the current view. rate 1 = snap.
func _update(rate: float, delta: float) -> void:
	var xf: Transform3D = target.get_global_transform_interpolated()
	var body := target as RigidBody3D
	var kmh: float = body.linear_velocity.length() * 3.6 if body else 0.0
	var focus: Vector3 = xf.origin + Vector3.UP * look_height
	var heading := Basis(Vector3.UP, _yaw)
	var fov: float = fov_base + kmh * fov_speed
	var goal: Vector3
	var look: Vector3 = focus
	var roll: float = 0.0
	match view:
		View.INSIDE:
			_place_inside(xf, rate)
			return
		View.CHASE:
			var yaw: float = _yaw + _orbit_yaw
			var back := Vector3(sin(yaw), 0.0, cos(yaw))
			var d: float = distance + kmh * speed_pullback
			goal = xf.origin + back * d * cos(_orbit_pitch) + Vector3.UP * (height + d * sin(_orbit_pitch))
		View.RIGHT, View.LEFT:
			var side: float = 1.0 if view == View.RIGHT else -1.0
			goal = xf.origin + heading * Vector3(side * maxf(distance * 0.65, 3.0), height * 0.5, 0.3)
			fov = 60.0
		View.FRONT:
			goal = xf.origin + heading * Vector3(0.0, height * 0.6, -distance * 0.8)
			look = xf.origin + Vector3.UP * look_height * 1.1
			fov = 60.0
		View.CINEMATIC:
			var s: Array = _shot_goal(xf, heading, focus)
			goal = s[0]
			look = s[1]
			fov = s[2]
			roll = s[3]
			if rate < 1.0 and (shot == Shot.DRONE or shot == Shot.OVERHEAD):
				rate = PlayerMovement.smoothing(4.0, maxf(delta, 0.001))  # floats, like a drone
			elif shot == Shot.PASS_BY:
				rate = 1.0  # a fixed roadside camera
	goal = _unblocked(focus, goal)  # from above the vehicle's origin, never from under the ground
	global_position = global_position.lerp(goal, rate) if rate < 1.0 else goal
	global_position = _ground.lift(global_position, ground_clearance)  # never under the terrain
	if global_position.distance_squared_to(look) > 0.01:
		var up: Vector3 = Vector3.UP if absf((look - global_position).normalized().y) < 0.98 else -heading.z
		look_at(look, up)
		if roll != 0.0:
			rotate_object_local(Vector3.FORWARD, roll)
	_camera.fov = lerpf(_camera.fov, fov, rate if rate < 1.0 else 1.0)


## First person: the vehicle's eye marker (it leans with a bike), plus the look-around.
func _place_inside(xf: Transform3D, rate: float) -> void:
	var pov := target.get_node_or_null(^"Body/PovCamera") as Node3D
	var eye: Transform3D = pov.get_global_transform_interpolated() if pov else \
			Transform3D(xf.basis, xf.origin + xf.basis.y * (height * 0.7))
	global_transform = Transform3D(eye.basis.orthonormalized() * Basis.from_euler(Vector3(_orbit_pitch, _orbit_yaw, 0.0)),
			eye.origin)
	_camera.fov = lerpf(_camera.fov, inside_fov, rate if rate < 1.0 else 1.0)


## In first person the eye is inside the rider's head: hide it (VehicleBase riders only).
func _hide_rider_head(hidden: bool) -> void:
	var v := target as VehicleBase
	if v:
		RiderIK.set_head_hidden(v, hidden)


## Pulls a camera position in front of the first world surface between it and `from`.
func _unblocked(from: Vector3, to: Vector3) -> Vector3:
	if not is_inside_tree():
		return to
	_ray.from = from
	_ray.to = to
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return to
	return (hit["position"] as Vector3) + (from - to).normalized() * 0.3


# ---------------------------------------------------------------- cinematic director

func _begin_shot(new_shot: Shot) -> void:
	shot = new_shot
	_shot_time = 0.0
	_shot_length = randf_range(SHOT_SECONDS.x, SHOT_SECONDS.y)
	_shot_angle = randf() * TAU
	_shot_side = 1.0 if randf() < 0.5 else -1.0
	if target == null:
		return
	if shot == Shot.PASS_BY:
		# A fixed roadside spot a little ahead on the vehicle's path, off to one side.
		var body := target as RigidBody3D
		var vel: Vector3 = body.linear_velocity if body else Vector3.ZERO
		var fwd: Vector3 = -target.global_basis.z
		var ahead: Vector3 = vel * 2.5 if vel.length() > 3.0 else fwd * 8.0
		var side: Vector3 = fwd.cross(Vector3.UP).normalized() * _shot_side * maxf(distance * 0.6, 3.5)
		_anchor = target.global_position + Vector3(ahead.x, 0.0, ahead.z) + side
		_anchor.y = _ground_height(_anchor, target.global_position.y) + 1.2


func _next_shot() -> Shot:
	var next: int = randi() % (Shot.size() - 1)
	if next >= shot:
		next += 1  # never the same shot twice in a row
	return next as Shot


func _passed_by() -> bool:
	if _shot_time < 1.5:
		return false
	var to_cam: Vector3 = _anchor - target.global_position
	var fwd: Vector3 = -target.global_basis.z
	return to_cam.dot(fwd) < -distance * 3.0  # well behind the vehicle now


## [position, look-at point, fov, roll] for the current shot.
func _shot_goal(xf: Transform3D, heading: Basis, focus: Vector3) -> Array:
	var t: float = _shot_time
	var size: float = maxf(distance, 4.0)
	match shot:
		Shot.DRONE:
			var a: float = _shot_angle + t * 0.25
			return [xf.origin + Vector3(sin(a) * size * 1.5, size * 1.4, cos(a) * size * 1.5), focus, 55.0, 0.0]
		Shot.PASS_BY:
			var dist: float = _anchor.distance_to(focus)
			return [_anchor, focus, clampf(1400.0 / maxf(dist, 1.0), 25.0, 65.0), 0.0]
		Shot.LOW_CHASE:
			return [xf.origin + heading * Vector3(0.25 * _shot_side, 0.5, size * 0.7), focus, 80.0,
				deg_to_rad(4.0) * _shot_side]
		Shot.CROSSING:
			var a2: float = lerpf(deg_to_rad(35.0), deg_to_rad(115.0), clampf(t / _shot_length, 0.0, 1.0))
			var off := Vector3(sin(a2) * _shot_side, 0.0, -cos(a2)) * size * 0.8 + Vector3.UP * height * 0.6
			return [xf.origin + heading * off, focus, 55.0, 0.0]
		Shot.WHEEL:
			var half: float = size * 0.2
			return [xf.origin + heading * Vector3(_shot_side * (half + 0.6), 0.35, -half * 0.9),
				xf.origin + heading * Vector3(0.0, look_height * 0.6, size * 0.3), 65.0, 0.0]
		Shot.OVERHEAD:
			return [focus + Vector3.UP * size * 2.0, focus, 50.0, t * 0.05]
	return [xf.origin + heading * Vector3(0.0, height, distance), focus, fov_base, 0.0]


func _ground_height(at: Vector3, fallback: float) -> float:
	if not is_inside_tree():
		return fallback
	_ray.from = at + Vector3.UP * 30.0
	_ray.to = at + Vector3.DOWN * 30.0
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ray)
	return (hit["position"] as Vector3).y if not hit.is_empty() else fallback


func _update_blur(delta: float) -> void:
	var body := target as RigidBody3D
	var want: float = 0.0
	if body and GameSettings.motion_blur:
		want = MotionBlurEffect.strength_for_speed(body.linear_velocity.length() * 3.6, blur_from_kmh, blur_full_kmh)
	_blur.strength = move_toward(_blur.strength, want, blur_rate * delta)
	_blur.enabled = _blur.strength > 0.001
