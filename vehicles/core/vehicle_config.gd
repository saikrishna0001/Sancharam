class_name VehicleConfig
extends Resource
## Every tunable of a raycast-wheel vehicle (D-06). Wheel positions come from the
## VehicleWheel nodes in the vehicle scene; this resource holds how they behave.
## Suspension is set as a natural frequency and damping ratio, so it stays right when the
## mass changes. Curves are normalised (0..1 on both axes) unless noted.

@export_group("Body")
@export var mass: float = 1500.0  ## kg
@export var center_of_mass: Vector3 = Vector3(0.0, -0.25, 0.0)  ## local, low for stability
@export var max_speed_kmh: float = 150.0  ## harness fails above 110% of this
@export var drag_coefficient: float = 0.42  ## N per (m/s)^2
@export var downforce_coefficient: float = 0.6  ## N per (m/s)^2
@export var anti_roll: float = 12000.0  ## N per unit of compression difference on an axle
@export var inertia: Vector3 = Vector3.ZERO  ## kg m^2 about pitch, yaw, roll; zero = from the colliders
## Weight: gravity on this vehicle x this (game feel). Above 1 it sits down on its tyres,
## floats less over crests and bumps, and stops harder (grip comes from the load). Springs
## are sized for the heavier weight, so the ride height and sag stay the same.
@export_range(0.5, 3.0) var gravity_scale: float = 1.0
@export var headlight_power: float = 1.0  ## beam strength (VehicleLights): a pair of big lamps throws more

@export_group("Suspension")
@export var rest_length: float = 0.35  ## m of travel below the wheel mount
@export var max_compression: float = 0.25  ## m before the bump stop
## Front axle (axle 0), and the rear too unless the rear values below are set.
@export var spring_frequency: float = 1.6  ## Hz
@export_range(0.05, 1.5) var damping_ratio_bump: float = 0.35  ## compression damping
@export_range(0.05, 1.5) var damping_ratio_rebound: float = 0.5  ## rebound damping
@export var bump_stop_stiffness: float = 120000.0  ## N/m past max_compression
@export_subgroup("Rear axle (0 = as the front)")
@export var rear_spring_frequency: float = 0.0  ## Hz
@export_range(0.0, 1.5) var rear_damping_ratio_bump: float = 0.0  ## compression damping
@export_range(0.0, 1.5) var rear_damping_ratio_rebound: float = 0.0  ## rebound damping

@export_group("Tyres")
@export var wheel_radius: float = 0.42
@export var grip: float = 1.05  ## friction coefficient on asphalt
@export var lateral_curve: Curve  ## x: slip angle / max_slip_angle, y: share of grip
@export var max_slip_angle_deg: float = 30.0
var _peak_slip_deg: float = -1.0
@export var rolling_resistance: float = 0.012
@export_range(0.0, 1.0) var handbrake_rear_grip: float = 0.45  ## rear lateral grip while held

@export_group("Engine and gears")
@export var torque_curve: Curve  ## x: rpm / redline, y: share of max torque
@export var max_torque: float = 420.0  ## N m
@export var idle_rpm: float = 850.0
@export var redline_rpm: float = 6200.0
@export var engine_braking: float = 0.12  ## share of max torque pulling back off throttle
@export var gear_ratios: PackedFloat32Array = PackedFloat32Array([3.4, 2.1, 1.45, 1.1, 0.88])
@export var reverse_ratio: float = 3.2
@export var max_reverse_kmh: float = 28.0
@export var final_drive: float = 3.7
@export var shift_up_rpm: float = 5600.0
@export var shift_down_rpm: float = 2600.0
@export var shift_time: float = 0.25
@export_range(0.5, 1.0) var drivetrain_efficiency: float = 0.85

@export_group("Brakes and steering")
@export var brake_force: float = 9000.0  ## N per braked wheel at full brake
@export var handbrake_force: float = 6000.0  ## N per rear wheel
@export var brake_build_time: float = 0.15  ## s for the brakes to reach full pressure (releases 3x faster)
@export_range(0.3, 1.0) var abs_limit: float = 0.9  ## share of a tyre's grip the brakes may use
@export_range(0.0, 1.0) var rear_brake_share: float = 0.6  ## rear brake strength vs the front
## Share of a tyre's grip the engine may use (0 = off): wheelspin never takes all the grip.
@export_range(0.0, 1.0) var traction_control: float = 0.0
@export var max_steer_deg: float = 34.0
@export var steer_curve: Curve  ## x: speed / max speed, y: share of max steer
@export var steer_speed_deg: float = 140.0  ## degrees per second the wheels can turn
## Caps the steering angle to what turns at this share of the ground's grip (0 = off).
@export var steer_grip_limit: float = 0.0
## Pulls the yaw rate towards the one the steering asks for, per second (0 = off).
@export var yaw_assist: float = 0.0
## Turn assist (arcade feel): helps the body rotate into the turn the steering asks for
## while it is turning less than that or still swinging the other way, per second (0 = off).
## The tyres still have to hold the line; past their grip it slides.
@export var turn_assist: float = 0.0

@export_group("Bike")
@export var lean_max_deg: float = 45.0  ## full lean shown (physical + visual)
@export_range(0.0, 1.0) var physical_lean_share: float = 0.5  ## of the lean the body really rolls
@export var balance_frequency: float = 2.2  ## Hz of the roll controller
@export_range(0.1, 2.0) var balance_damping: float = 0.9
@export var balance_max_error_deg: float = 35.0  ## caps the righting torque (gentle tip-over recovery)
@export var lean_rate: float = 5.0  ## how fast the lean target follows the turn
## How much the lean follows the turn the bars ask for, against the one being made (0..1).
@export_range(0.0, 1.0) var lean_lead: float = 0.6
@export var wheelie_max_deg: float = 16.0  ## nose-up limit relative to the ground
@export var stoppie_max_deg: float = 10.0  ## nose-down limit relative to the ground
@export var pitch_limit_frequency: float = 3.0  ## Hz of the spring that holds those limits
@export var air_pitch_frequency: float = 1.2  ## Hz of the in-air pitch assist (towards the flight path)
@export var kickstand_lean_deg: float = 9.0  ## visual lean to the left when parked

@export_group("Audio")
@export var audio_set: AudioSet  ## engine, road and hit sounds (VehicleAudio); none = silent


## Drops cached values worked out from the fields (call after changing any of them).
func values_changed() -> void:
	_peak_slip_deg = -1.0


## Default curves when a config has none (keeps scripts usable without tuning files).
func ensure_curves() -> void:
	if lateral_curve == null:
		lateral_curve = make_curve([Vector2(0, 0), Vector2(0.25, 1.0), Vector2(0.5, 0.95), Vector2(1.0, 0.85)])
	if torque_curve == null:
		torque_curve = make_curve([Vector2(0, 0.45), Vector2(0.15, 0.62), Vector2(0.55, 1.0), Vector2(1.0, 0.82)])
	if steer_curve == null:
		steer_curve = make_curve([Vector2(0, 1.0), Vector2(0.35, 0.55), Vector2(1.0, 0.22)])


static func make_curve(points: Array[Vector2]) -> Curve:
	var c := Curve.new()
	for p: Vector2 in points:
		c.add_point(p)
	for i in c.point_count:
		c.set_point_left_mode(i, Curve.TANGENT_LINEAR)
		c.set_point_right_mode(i, Curve.TANGENT_LINEAR)
	c.bake()
	return c


## Spring frequency (Hz) of an axle: 0 = front, anything else = rear.
func axle_frequency(axle: int) -> float:
	return rear_spring_frequency if axle != 0 and rear_spring_frequency > 0.0 else spring_frequency


## Compression (bump) damping ratio of an axle.
func axle_bump(axle: int) -> float:
	return rear_damping_ratio_bump if axle != 0 and rear_damping_ratio_bump > 0.0 else damping_ratio_bump


## Rebound damping ratio of an axle.
func axle_rebound(axle: int) -> float:
	return rear_damping_ratio_rebound if axle != 0 and rear_damping_ratio_rebound > 0.0 else damping_ratio_rebound


## Spring rate (N/m) for one wheel carrying `corner_mass` kg on `axle`.
func spring_rate(corner_mass: float, axle: int = 0) -> float:
	var w: float = TAU * axle_frequency(axle)
	return corner_mass * w * w


## Damping (N s/m) for one wheel on `axle` at damping ratio `zeta`.
func damping(corner_mass: float, zeta: float, axle: int = 0) -> float:
	return 2.0 * zeta * sqrt(spring_rate(corner_mass, axle) * corner_mass)


## Slip angle where the lateral curve gives the most grip, degrees (cached).
func peak_slip_deg() -> float:
	if _peak_slip_deg < 0.0:
		var best: float = 0.0
		var at: float = 0.25
		for i: int in range(1, 65):
			var x: float = float(i) / 64.0
			var y: float = lateral_curve.sample_baked(x) if lateral_curve != null else 0.0
			if y > best:
				best = y
				at = x
		_peak_slip_deg = at * max_slip_angle_deg
	return _peak_slip_deg
