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

@export_group("Suspension")
@export var rest_length: float = 0.35  ## m of travel below the wheel mount
@export var max_compression: float = 0.25  ## m before the bump stop
@export var spring_frequency: float = 1.6  ## Hz
@export_range(0.05, 1.5) var damping_ratio_bump: float = 0.35
@export_range(0.05, 1.5) var damping_ratio_rebound: float = 0.5
@export var bump_stop_stiffness: float = 120000.0  ## N/m past max_compression

@export_group("Tyres")
@export var wheel_radius: float = 0.42
@export var grip: float = 1.05  ## friction coefficient on asphalt
@export var lateral_curve: Curve  ## x: slip angle / max_slip_angle, y: share of grip
@export var max_slip_angle_deg: float = 30.0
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
@export var max_steer_deg: float = 34.0
@export var steer_curve: Curve  ## x: speed / max speed, y: share of max steer
@export var steer_speed_deg: float = 140.0  ## degrees per second the wheels can turn


## Default curves when a config has none (keeps scripts usable without tuning files).
func ensure_curves() -> void:
	if lateral_curve == null:
		lateral_curve = make_curve([Vector2(0, 0), Vector2(0.25, 1.0), Vector2(1.0, 0.72)])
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


## Spring rate (N/m) for one wheel carrying `corner_mass` kg.
func spring_rate(corner_mass: float) -> float:
	var w: float = TAU * spring_frequency
	return corner_mass * w * w


## Damping (N s/m) for one wheel at damping ratio `zeta`.
func damping(corner_mass: float, zeta: float) -> float:
	return 2.0 * zeta * sqrt(spring_rate(corner_mass) * corner_mass)
