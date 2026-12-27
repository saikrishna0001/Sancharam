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
## - Parked with nobody on it: the visual leans onto the kickstand ("Body/Kickstand" swings
##   down). Stopped with the rider on: it leans a little onto the rider's left foot
##   (`foot_down` tells the rider pose) and the stand folds away.
## Optional child "Body/Steer" turns with the front wheel (forks, bars, headlight).

const PARK_DELAY: float = 1.5  ## s at rest before leaning onto the kickstand
## Kickstand leg directions in the bike's frame (the leg hangs along -Y of "Body/Kickstand").
const STAND_DOWN := Vector3(-0.177, -0.254, 0.08)  ## reaches the ground at the kickstand lean
const STAND_UP := Vector3(-0.04, 0.06, 1.0)  ## folded back along the frame

## Lean onto the rider's foot when stopped with the rider on (left, degrees).
@export var foot_down_lean_deg: float = 8.0
## Below this speed (m/s) with no throttle the rider puts a foot down.
@export var foot_down_speed: float = 1.2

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
var _stand: Node3D
var _stand_down: Basis
var _stand_up: Basis
var stand_out: float = 1.0  ## 0 folded .. 1 on the ground
var foot_down: float = 0.0  ## 0 feet on the pegs .. 1 left foot on the ground (rider pose)
var _ik_foot_l: Node3D  ## the rider's left ankle target, moved between the peg and the ground
var _peg_l: Node3D
var _foot_down_l: Node3D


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
	if not occupied:
		_parked_time = PARK_DELAY  # placed in the world parked, already on its stand
	_stand = get_node_or_null(^"Body/Kickstand") as Node3D
	_ik_foot_l = get_node_or_null(^"IkFootL") as Node3D
	_peg_l = get_node_or_null(^"Body/PegL") as Node3D
	_foot_down_l = get_node_or_null(^"FootDownL") as Node3D
	_stand_down = Basis(Quaternion(Vector3.DOWN, STAND_DOWN.normalized()))
	_stand_up = Basis(Quaternion(Vector3.DOWN, STAND_UP.normalized()))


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
	# Ease off as the rear gets light (under a tenth of the weight), so it keeps some grip to
	# hold its line; the front still does most of the stopping.
	var rear_load: float = _rear.load if _rear and _rear.in_contact else 0.0
	var by_load: float = rear_load / (mass * -_gravity.y * 0.1)
	return clampf(minf(by_pitch, by_load), 0.2, 1.0)


func _after_forces(delta: float) -> void:
	var b: Basis = global_basis
	var fwd: Vector3 = -b.z
	var g: float = -_gravity.y
	lean = atan2(-b.x.y, b.y.y)

	# Lean target from the turn: mostly the one the bars ask for (so the bike tips into a
	# corner as the rider steers, as a rider leans first), partly the one really being made.
	# None when nearly stopped.
	var yaw_rate: float = angular_velocity.dot(b.y)
	var v: float = speed_forward
	var full: float = 0.0
	if contacts > 0 and absf(v) > 1.5:
		var asked: float = v * tan(steer_angle) / wheelbase
		var limit: float = ground_grip * g / absf(v)
		asked = clampf(asked, -limit, limit)
		var turn: float = lerpf(yaw_rate, asked, config.lean_lead)
		full = atan(v * -turn / g)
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

	# Visual lean: the full target while riding; the rider's foot when stopped with the rider
	# on; the kickstand when parked with nobody on it.
	var stopped: bool = absf(v) < foot_down_speed and input.throttle < 0.05 and contacts > 0
	var parked: bool = absf(v) < 0.3 and input.throttle < 0.02 and absf(input.steer) < 0.05
	_parked_time = _parked_time + delta if parked and not occupied else 0.0
	foot_down = move_toward(foot_down, 1.0 if stopped and occupied else 0.0, delta * 4.0)
	var show: float = lean_target
	if _parked_time > PARK_DELAY:
		show = -deg_to_rad(config.kickstand_lean_deg)
	elif occupied:
		show = lerpf(lean_target, -deg_to_rad(foot_down_lean_deg), foot_down)
	visual_lean = lerpf(visual_lean, show, 1.0 - exp(-6.0 * delta))
	_apply_visual_lean(visual_lean - lean)
	# The stand swings down once parked, folds away as soon as someone gets on or it rolls.
	var stand_target: float = 1.0 if not occupied and absf(v) < 0.3 else 0.0
	stand_out = move_toward(stand_out, stand_target, delta * 5.0)
	if _ik_foot_l and _peg_l and _foot_down_l:
		var eased: float = smoothstep(0.0, 1.0, foot_down)
		_ik_foot_l.global_position = _peg_l.global_position.lerp(_foot_down_l.global_position, eased)
	if _stand:
		_stand.visible = stand_out > 0.02
		_stand.transform.basis = _stand_up.slerp(_stand_down, stand_out)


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


## Parked bikes start on the stand; the stand folds the moment the rider gets on.
func set_driven(by_player: bool) -> void:
	super(by_player)
	_parked_time = 0.0
	if not by_player and absf(speed_forward) < 0.3:
		_parked_time = PARK_DELAY
