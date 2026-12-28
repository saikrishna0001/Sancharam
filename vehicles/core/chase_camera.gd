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
## V goes round the vehicle: CHASE -> RIGHT -> FRONT -> LEFT -> FIRST PERSON -> CINEMATIC.
## Chase, right, front and left are points on one ring round the vehicle, and the camera
## swings round the ring between them (`ring_swing_time`) instead of cutting; first person
## and cinematic cut. The swing eases out: it starts at once and settles (no pause on V).
## Right, front and left share one distance, height and downward tilt.
## Reversing (any vehicle, from any view) swings the camera to the front view, looking back
## over the vehicle the way it is going, and back to the chosen view once it stops reversing.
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
## The order V steps through: round the ring clockwise from above, then first person, cinematic.
const CYCLE: Array[View] = [View.CHASE, View.RIGHT, View.FRONT, View.LEFT, View.INSIDE, View.CINEMATIC]
const REVERSE_HOLD: float = 0.8  ## s stopped with the brake released before leaving the reverse view
const SHOT_SECONDS := Vector2(4.5, 7.0)  ## each cinematic shot lasts between these
## The settings script itself (static helpers), so this class compiles without the autoload.
const SETTINGS := preload("res://core/settings/game_settings.gd")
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
@export_group("Side and front views")
@export var side_distance_share: float = 0.75  ## of the chase distance (at least `side_min_distance`)
@export var side_min_distance: float = 3.4
@export var side_tilt_deg: float = 18.0  ## looking down at the vehicle
@export var side_fov: float = 60.0
@export var ring_swing_time: float = 0.35  ## s to swing a quarter of the way round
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
var _shown: View = View.CHASE  ## what the camera shows: `view`, or FRONT while reversing
var _reversing: bool = false
var _reverse_idle: float = 0.0
## Ring swing: where it started (angle round the vehicle from behind, radius, height above the
## vehicle, fov), how far it turns and how far along it is (0..1; 1 = arrived).
var _ring_from := Vector4.ZERO
var _ring_turn: float = 0.0
var _ring_t: float = 1.0
var _ring_dur: float = 0.45

var _blur := MotionBlurEffect.new()
var _settings: Node  ## the GameSettings autoload (absent in unit tests)

@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group(&"chase_camera")
	_settings = get_node_or_null(^"/root/GameSettings")
	_ray = PhysicsRayQueryParameters3D.new()
	_ray.collision_mask = 1  # world only: the vehicle and the player never block the view
	var effects: Array[CompositorEffect] = [_blur]
	_camera.compositor = Compositor.new()
	_camera.compositor.compositor_effects = effects
	snap_to_target()
	if capture_mouse_on_start and not SETTINGS.is_automated_run():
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
	_hide_rider_head(active and _shown == View.INSIDE)
	input_enabled = active and not SETTINGS.is_automated_run()
	set_process(active)
	set_process_unhandled_input(active)
	_blur.strength = 0.0
	_blur.enabled = false
	if active:
		snap_to_target()


## The next view in the cycle (V); ring views swing round to it.
func cycle_view() -> void:
	var i: int = CYCLE.find(view)
	set_view(CYCLE[(i + 1) % CYCLE.size()], true)


## animate: swing round the ring when both views are on it (otherwise, and for tests, snap).
func set_view(new_view: View, animate: bool = false) -> void:
	view = new_view
	_orbit_yaw = 0.0
	_orbit_pitch = 0.0
	if not _reversing:
		_show(new_view, animate)
	if not animate:
		snap_to_target()
	view_changed.emit(VIEW_NAMES[view])


## Swing progress: ease-out (cubic), so it moves the moment V is pressed and settles gently.
static func ring_ease(t: float) -> float:
	var u: float = 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - u * u * u


## Ring views: behind, right, front, left.
static func is_ring_view(v: View) -> bool:
	return v == View.CHASE or v == View.RIGHT or v == View.FRONT or v == View.LEFT


## Angle round the vehicle from behind, clockwise from above (right side = +90 deg).
static func ring_angle(v: View) -> float:
	match v:
		View.RIGHT:
			return PI * 0.5
		View.FRONT:
			return PI
		View.LEFT:
			return PI * 1.5
	return 0.0


## The turn from one ring angle to another: the short way, and clockwise for a half turn.
static func ring_turn(from: float, to: float) -> float:
	var d: float = wrapf(to - from, -PI, PI)
	return PI if absf(absf(d) - PI) < 0.01 else d


## Switches what the camera shows. A ring view reached from another ring view (or from a
## cinematic shot) swings there; from first person it cuts.
func _show(new_view: View, animate: bool) -> void:
	var was: View = _shown
	_shown = new_view
	_camera.near = INSIDE_NEAR if _shown == View.INSIDE else OUTSIDE_NEAR
	_hide_rider_head(_shown == View.INSIDE)
	if _shown == View.CINEMATIC and was != View.CINEMATIC:
		_begin_shot(randi() % Shot.size() as Shot)
	if not is_ring_view(_shown):
		return
	if animate and target != null and was != View.INSIDE and was != _shown:
		# Start from where the camera is now, in the vehicle's (lagged) heading frame.
		var rel: Vector3 = Basis(Vector3.UP, _yaw).inverse() * (global_position - target.global_position)
		var from_angle: float = atan2(rel.x, rel.z)
		_ring_from = Vector4(from_angle, Vector2(rel.x, rel.z).length(), rel.y, _camera.fov)
		var steps: float = maxf(absf(ring_turn(from_angle, ring_angle(_shown))) / (PI * 0.5), 1.0)
		_ring_turn = ring_turn(from_angle, ring_angle(_shown))
		_ring_dur = ring_swing_time * sqrt(steps)
		_ring_t = 0.0
	else:
		_ring_t = 1.0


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
	return (_shown == View.CHASE and _ring_t >= 1.0) or _shown == View.INSIDE


func snap_to_target() -> void:
	if target == null:
		return
	_yaw = target.global_basis.get_euler().y
	_update(1.0, 0.0)


func _start_view() -> void:
	_reversing = false
	_shown = View.CHASE if view == View.CINEMATIC else view  # so a cinematic view starts a shot
	_show(view, false)


func _process(delta: float) -> void:
	if target == null:
		return
	_update_blur(delta)
	_update_reverse(delta)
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
	if _shown == View.CINEMATIC:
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
	match _shown:
		View.INSIDE:
			_place_inside(xf, rate)
			return
		View.CHASE, View.RIGHT, View.FRONT, View.LEFT:
			var at: Vector4 = _ring_goal(_shown, kmh)
			if _ring_t < 1.0:
				_ring_t = minf(_ring_t + delta / maxf(_ring_dur, 0.01), 1.0)
				var e: float = ring_ease(_ring_t)
				var angle: float = _ring_from.x + _ring_turn * e
				at = Vector4(angle + (at.x - ring_angle(_shown)) * e, lerpf(_ring_from.y, at.y, e),
						lerpf(_ring_from.z, at.z, e), lerpf(_ring_from.w, at.w, e))
				rate = 1.0  # the swing itself is the smoothing
			goal = xf.origin + heading * Vector3(sin(at.x) * at.y, at.z, cos(at.x) * at.y)
			fov = at.w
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


## Where a ring view puts the camera: (angle round the vehicle from behind, radius, height above
## the vehicle's origin, fov). Chase adds the look-around and pulls back with speed.
func _ring_goal(v: View, kmh: float) -> Vector4:
	if v == View.CHASE:
		var d: float = distance + kmh * speed_pullback
		return Vector4(_orbit_yaw, d * cos(_orbit_pitch), height + d * sin(_orbit_pitch), fov_base + kmh * fov_speed)
	var r: float = side_view_distance()
	return Vector4(ring_angle(v), r, look_height + r * tan(deg_to_rad(side_tilt_deg)), side_fov)


## Right, left and front sit this far out (same height and tilt for all three).
func side_view_distance() -> float:
	return maxf(distance * side_distance_share, side_min_distance)


## Any vehicle reversing turns the camera to the front view; back to the chosen view once it
## drives forward again, or has stood still with the brake let go for REVERSE_HOLD.
func _update_reverse(delta: float) -> void:
	var v := target as VehicleBase
	if v == null:
		return
	var backing: bool = v.gearbox != null and v.gearbox.gear < 0 and v.speed_forward < -0.3
	if backing and not _reversing:
		_reversing = true
		_reverse_idle = 0.0
		_orbit_yaw = 0.0
		_orbit_pitch = 0.0
		_show(View.FRONT, true)
	elif _reversing and not backing:
		var held: bool = v.input != null and v.input.brake > 0.05
		_reverse_idle = 0.0 if held and v.gearbox.gear < 0 else _reverse_idle + delta
		if v.speed_forward > 0.5 or _reverse_idle > REVERSE_HOLD:
			_reversing = false
			_show(view, true)


## True while reversing has turned the camera to the front view.
func is_reverse_view() -> bool:
	return _reversing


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
	if body and (_settings == null or bool(_settings.get(&"motion_blur"))):
		want = MotionBlurEffect.strength_for_speed(body.linear_velocity.length() * 3.6, blur_from_kmh, blur_full_kmh)
	_blur.strength = move_toward(_blur.strength, want, blur_rate * delta)
	_blur.enabled = _blur.strength > 0.001
