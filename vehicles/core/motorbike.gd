class_name Motorbike
extends VehicleBase
## Two-wheeled VehicleBase (WP2.3). Both wheels sit on the centre line, so nothing but the
## balance controller holds the bike up:
## - Lean target from the turn actually being made: theta = atan(v * yaw_rate / g), up to
##   lean_max. The body rolls `physical_lean_share` of it; the rest is drawn by tilting the
##   "Body" node and the wheel visuals about the ground line (visual lean).
## - Roll PD: tau = I (wn^2 (theta - phi) - 2 zeta wn phi_dot). The error is capped, so a bike
##   knocked flat rights itself gently (tip-over assist, no fail state).
## - Sideways tyre forces act at the centre of mass height (no roll from cornering); drive
##   and brake forces act at the ground, so throttle and brakes pitch the bike. Wheelie and
##   stoppie limits fade the drive or front brake near the limit and a soft spring holds it.
## - In the air the pitch eases towards the flight path, so jumps land on both wheels.
## - Parked: the visual leans onto the kickstand.
## Optional child "Body/Steer" turns with the front wheel (forks, bars, headlight).

const PARK_DELAY: float = 1.5  ## s at rest before leaning onto the kickstand

var lean: float = 0.0  ## physical roll, radians, + = right
var lean_target: float = 0.0  ## full lean the bike wants (physical + visual)
var visual_lean: float = 0.0  ## total lean drawn, radians, + = right
var ground_pitch: float = 0.0  ## nose-up pitch relative to the ground under the bike, radians
var ground_slope: float = 0.0  ## slope of the line between the contacts when both last touched

var _body_visual: Node3D
var _steer_node: Node3D
var _steer_rest: Basis = Basis.IDENTITY
var _parked_time: float = 0.0
var _front: VehicleWheel
var _rear: VehicleWheel


func _ready() -> void:
	super()
	tyre_force_height = 1.0
	long_force_height = 0.0
	cancel_spring_side_force = true
	_body_visual = get_node_or_null(^"Body") as Node3D
	_steer_node = get_node_or_null(^"Body/Steer") as Node3D
	if _steer_node:
		_steer_rest = _steer_node.transform.basis
	for w: VehicleWheel in wheels:
		if w.steer:
			_front = w
		else:
			_rear = w


func _drive_scale() -> float:
	# Fade the drive as the front goes light and over the last 30% before the wheelie limit.
	var limit: float = deg_to_rad(config.wheelie_max_deg)
	var by_pitch: float = (limit - ground_pitch) / (limit * 0.3)
	var by_load: float = 1.0
	if _rear and _rear.in_contact:
		var front_load: float = _front.load if _front and _front.in_contact else 0.0
		by_load = 0.25 + front_load / (mass * -_gravity.y * 0.12)
	return clampf(minf(by_pitch, by_load), 0.0, 1.0)


func _brake_scale(wheel: VehicleWheel) -> float:
	if wheel != _front:
		return config.rear_brake_share
	# Ease the front brake as the nose dips towards the limit and as the rear goes light.
	var limit: float = deg_to_rad(config.stoppie_max_deg)
	var by_pitch: float = (limit + ground_pitch) / (limit * 0.5)
	var rear_load: float = _rear.load if _rear and _rear.in_contact else 0.0
	var by_load: float = rear_load / (mass * -_gravity.y * 0.12)
	return clampf(minf(by_pitch, by_load), 0.2, 1.0)


func _after_forces(delta: float) -> void:
	var b: Basis = global_basis
	var fwd: Vector3 = -b.z
	var g: float = -_gravity.y
	lean = atan2(-b.x.y, b.y.y)

	# Lean target from the real turn rate; none when nearly stopped.
	var yaw_rate: float = angular_velocity.dot(b.y)
	var v: float = speed_forward
	var full: float = 0.0
	if contacts > 0 and absf(v) > 1.5:
		full = atan(v * -yaw_rate / g)
	var max_lean: float = deg_to_rad(config.lean_max_deg)
	full = clampf(full, -max_lean, max_lean)
	lean_target = lerpf(lean_target, full, 1.0 - exp(-config.lean_rate * delta))

	# Roll PD towards the physical share of the target.
	var wn: float = TAU * config.balance_frequency
	var cap: float = deg_to_rad(config.balance_max_error_deg)
	var err: float = clampf(lean_target * config.physical_lean_share - lean, -cap, cap)
	var roll_rate: float = angular_velocity.dot(fwd)
	var tau: float = inertia.z * (wn * wn * err - 2.0 * config.balance_damping * wn * roll_rate)
	apply_torque(fwd * tau)

	# Wheelie / stoppie: body pitch against the ground slope, taken from the line between the
	# two contacts while both touch and held while one wheel is up. No limits in the air.
	var body_pitch: float = asin(clampf(fwd.y, -1.0, 1.0))
	if _front and _rear and _front.in_contact and _rear.in_contact:
		var line: Vector3 = _front.contact_point - _rear.contact_point
		if line.length_squared() > 0.01:
			ground_slope = asin(clampf(line.normalized().y, -1.0, 1.0))
	ground_pitch = body_pitch - ground_slope if contacts > 0 else 0.0
	var over: float = 0.0
	if ground_pitch > deg_to_rad(config.wheelie_max_deg):
		over = ground_pitch - deg_to_rad(config.wheelie_max_deg)
	elif ground_pitch < -deg_to_rad(config.stoppie_max_deg):
		over = ground_pitch + deg_to_rad(config.stoppie_max_deg)
	var pitch_rate: float = angular_velocity.dot(b.x)
	if over != 0.0:
		var pw: float = TAU * config.pitch_limit_frequency
		apply_torque(b.x * inertia.x * (-pw * pw * over - 2.0 * pw * pitch_rate))
	elif contacts == 0 and linear_velocity.length_squared() > 4.0:
		var path: float = asin(clampf(linear_velocity.normalized().y, -1.0, 1.0))
		var aw: float = TAU * config.air_pitch_frequency
		apply_torque(b.x * inertia.x * (aw * aw * (path - body_pitch) - 2.0 * aw * pitch_rate))

	# Visual lean: the full target while riding, the kickstand when parked.
	var parked: bool = absf(v) < 0.3 and input.throttle < 0.02 and absf(input.steer) < 0.05
	_parked_time = _parked_time + delta if parked else 0.0
	var show: float = lean_target
	if _parked_time > PARK_DELAY:
		show = -deg_to_rad(config.kickstand_lean_deg)
	visual_lean = lerpf(visual_lean, show, 1.0 - exp(-6.0 * delta))
	_apply_visual_lean(visual_lean - lean)


## Tilts the body meshes and wheel visuals by `extra` about the ground line under the bike.
func _apply_visual_lean(extra: float) -> void:
	var tilt := Transform3D(Basis(Vector3.FORWARD, extra), Vector3.ZERO)
	if _body_visual:
		_body_visual.transform = tilt
	if _steer_node:
		_steer_node.transform.basis = _steer_rest * Basis(Vector3.UP, steer_angle)
	for w: VehicleWheel in wheels:
		if w.visual:
			var at := Transform3D(Basis.IDENTITY, w.position)
			w.visual.transform = at.affine_inverse() * tilt * at * w.visual.transform


func reset_upright(lift: float = 1.0) -> void:
	super(lift)
	lean_target = 0.0
	visual_lean = 0.0


func teleport(xform: Transform3D) -> void:
	super(xform)
	lean_target = 0.0
	visual_lean = 0.0
	_parked_time = 0.0
