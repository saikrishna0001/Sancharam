class_name VehicleBase
extends RigidBody3D
## Raycast-wheel vehicle on a RigidBody3D (Jolt, D-06), shared by every vehicle.
## Per wheel each physics tick: a ray finds the ground; a spring-damper pushes along the
## body's up axis; tyre forces along and across the wheel come from the load, the surface
## grip and a slip-angle curve, inside a friction circle. Forces never exceed what would
## stop the tyre sliding in one tick (using the body's real inertia at that point, shared
## between the wheels on the ground), so the vehicle cannot jitter at rest.
## Drive: torque curve x gear x final drive through an automatic gearbox; engine braking;
## steering angle shrinks with speed; anti-roll bars; drag and downforce.
## Brake held at a standstill (for `reverse_delay`) selects reverse. No allocations in _physics_process.
## Subclasses (Motorbike) hook in through _drive_scale, _brake_scale and _after_forces.

signal gear_changed(gear: int)

@export var config: VehicleConfig
@export var player_controlled: bool = false  ## reads keys and gamepad (else set `input`)
## Sideways tyre forces act this far from the contact patch towards the centre of mass
## (0..1): a little height keeps a tall vehicle from rolling over too eagerly; 1 = no roll
## from cornering at all (the bike's balance controller owns its roll).
@export_range(0.0, 1.0) var tyre_force_height: float = 0.35
## The same for brake forces: lower = more nose dive (1 - this is the share of the pitch
## that real anti-dive geometry would leave).
@export_range(0.0, 1.0) var long_force_height: float = 0.35
## The same for drive forces: lower = more squat and easier wheelies (anti-squat).
@export_range(0.0, 1.0) var drive_force_height: float = 0.35
## Cancel the sideways part of a leaned spring (bikes): with the body rolled, a spring along
## its up axis would also push sideways, and more at the loaded end, yawing the vehicle.
@export var cancel_spring_side_force: bool = false
@export var debug_draw: bool = false
@export var tyre_marks: bool = true  ## lay ruts and skid marks (TyreMarks)
@export var wheel_spray: bool = false  ## dust, mud, grass bits and splashes off the tyres (WheelSpray); off for now (D-52)
@export var reverse_delay: float = 0.35  ## s of brake at a standstill before reverse engages
## Parked and more than this far from `focus` (the player): frozen, because the terrain only
## has collision near the player. 0 = never.
@export var freeze_distance: float = 0.0

@export_group("Driver")
@export var enter_verb: String = "DRIVE"  ## prompt next to the player, e.g. "F  DRIVE"
@export var exit_verb: String = "GET OUT"
@export var enter_radius: float = 3.5  ## m from the vehicle's origin, on the ground plane
@export var rider_visible: bool = false  ## true: the player's model sits on "Body/Seat"
@export var rider_pose: StringName = &""  ## seated pose while visible (e.g. &"ride")
@export var camera_distance: float = 7.4  ## chase camera
@export var camera_height: float = 3.0
@export var camera_look_height: float = 0.9
## How the rider's body answers what it feels (felt_accel), per m/s^2: x = sideways lean
## in radians (+ = outwards, as a driver is pushed; - = into the turn, as a rider leans in),
## y = metres the hips bob, z = radians the back pitches forward under braking.
@export var rider_sway: Vector3 = Vector3(0.007, 0.003, 0.008)
## Steering wheel turns this many times the road wheels' angle ("Body/SteeringWheel").
@export var steering_wheel_ratio: float = 3.0

## Every vehicle in the scene (for "which one is near me?" without a per-tick group lookup).
static var all: Array[VehicleBase] = []
## What `freeze_distance` is measured from (the player).
static var focus: Node3D

var input: VehicleInput = VehicleInput.new()
var lights: VehicleLights  ## head, tail and brake lamps, indicators, hazards (added at ready)
var audio: VehicleAudio  ## engine, road and hit sounds (added at ready when the config has an AudioSet)
var wheels: Array[VehicleWheel] = []
var gearbox: Gearbox
var steer_angle: float = 0.0  ## radians, + = left
var rpm: float = 0.0
var speed_forward: float = 0.0  ## m/s along the body's forward axis
var engine_torque: float = 0.0
var contacts: int = 0
var upside_down_time: float = 0.0
var wheelbase: float = 2.5
var occupied: bool = false  ## the player is driving it
var ground_grip: float = 1.0  ## friction under the steered wheels (config grip x surface)
## Share of ground_grip the steering may use: bumpy ground (gravel) keeps the tyre load
## jumping, so the turn is held a little short of the limit there.
var steer_ground_share: float = 1.0
const ROUGH_STEER_LOSS: float = 12.0  ## share lost per metre of surface roughness (gravel 0.016: 19%)
var brake_pressure: float = 0.0  ## 0..1 at the wheels: builds over `brake_build_time`
## What a rider feels, m/s^2 in the vehicle's frame (x right, y up, z back): acceleration
## minus gravity, smoothed a little. Parked on level ground it is (0, 9.8, 0); braking adds +z,
## a left turn +x, a bump +y. The rider's posture sways with it (RiderPostureModifier).
var felt_accel: Vector3 = Vector3(0.0, 9.8, 0.0)

var _corner_mass: float = 375.0
var _surface_provider: Node
var _last_gear: int = 1
var _stopped_brake_time: float = 0.0
var gravity_strength: float = 9.8  ## m/s^2 on this vehicle (world gravity x config.gravity_scale)
var _gravity: Vector3 = Vector3.DOWN * 9.8
var _inv_inertia: Basis = Basis.IDENTITY  ## world space, refreshed every tick
var _hold_time: float = 0.0  ## frozen for this long (waiting for the ground to exist)
var _far: bool = false
var _marks: TyreMarks
var _steering_wheel: Node3D
var _steering_rest: Basis
var _speedo: Node3D
var _tacho: Node3D
var _foot_r: Node3D
var _foot_gas: Node3D
var _foot_brake: Node3D
var _prev_velocity: Vector3 = Vector3.ZERO


func _ready() -> void:
	if config == null:
		config = VehicleConfig.new()
	SurfaceType.preload_all()
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	can_sleep = false
	# No engine damping: drag, rolling resistance and engine braking are modelled here.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	collision_layer = 4  # vehicles
	collision_mask = 1 | 2 | 4  # world, player, vehicles
	for child: Node in get_children():
		var w := child as VehicleWheel
		if w:
			wheels.append(w)
	var z_min: float = INF
	var z_max: float = -INF
	for w: VehicleWheel in wheels:
		z_min = minf(z_min, w.position.z)
		z_max = maxf(z_max, w.position.z)
	if wheels.size() > 1:
		wheelbase = maxf(z_max - z_min, 0.5)
	for w: VehicleWheel in wheels:
		w.setup(config.rest_length, config.wheel_radius, self)
	gearbox = Gearbox.new(config.gear_ratios, config.final_drive)
	apply_config()
	if player_controlled:
		input = PlayerVehicleInput.new()
		occupied = true
	else:
		input = _parked_input()
	_surface_provider = get_tree().get_first_node_in_group(&"surface_provider")
	if wheel_spray:
		var spray := WheelSpray.new()
		spray.name = "WheelSpray"
		add_child(spray)
	lights = VehicleLights.new()
	lights.name = "Lights"
	add_child(lights)
	if config.audio_set:
		contact_monitor = true  # impacts (VehicleAudio)
		max_contacts_reported = 4
		audio = VehicleAudio.new()
		audio.name = "Audio"
		audio.setup(self, config.audio_set)
		add_child(audio)
	_steering_wheel = get_node_or_null(^"Body/SteeringWheel") as Node3D
	if _steering_wheel:
		_steering_rest = _steering_wheel.transform.basis
	_speedo = get_node_or_null(^"Body/Gauges/Speedo/Needle") as Node3D
	_tacho = get_node_or_null(^"Body/Gauges/Tacho/Needle") as Node3D
	_foot_r = get_node_or_null(^"Body/IkFootR") as Node3D
	_foot_gas = get_node_or_null(^"Body/FootGas") as Node3D
	_foot_brake = get_node_or_null(^"Body/FootBrake") as Node3D
	add_to_group(&"vehicles")
	add_to_group(&"persist")


## Takes everything derived from `config` into the body, the wheels and the gearbox. Called
## at ready and again whenever the config changes while driving (TuningPanel): masses,
## springs, gravity and gear settings follow at once, without resetting the suspension.
func apply_config() -> void:
	config.ensure_curves()
	config.values_changed()
	mass = config.mass
	center_of_mass = config.center_of_mass
	inertia = config.inertia  # zero = from the colliders
	_corner_mass = config.mass / maxf(wheels.size(), 1)
	for w: VehicleWheel in wheels:
		w.set_reach(config.rest_length, config.wheel_radius)
		# Each axle has its own spring, compression and rebound damping.
		# Sized for the corner's weight under this vehicle's gravity (sag stays the same).
		var weight_mass: float = _corner_mass * config.gravity_scale
		w.spring_k = config.spring_rate(weight_mass, w.axle)
		w.damp_bump = config.damping(weight_mass, config.axle_bump(w.axle), w.axle)
		w.damp_rebound = config.damping(weight_mass, config.axle_rebound(w.axle), w.axle)
	gravity_scale = config.gravity_scale
	gravity_strength = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * config.gravity_scale
	_gravity = Vector3.DOWN * gravity_strength
	if gearbox:
		gearbox.ratios = config.gear_ratios
		gearbox.final_drive = config.final_drive
		gearbox.shift_up_rpm = config.shift_up_rpm
		gearbox.shift_down_rpm = config.shift_down_rpm
		gearbox.shift_time = config.shift_time
		gearbox.gear = mini(gearbox.gear, gearbox.top_gear())

func _enter_tree() -> void:
	if not self in all:
		all.append(self)


func _exit_tree() -> void:
	all.erase(self)


## The player takes or gives up the controls. Parked vehicles keep the handbrake on.
func set_driven(by_player: bool) -> void:
	occupied = by_player
	player_controlled = by_player
	input = PlayerVehicleInput.new() if by_player else _parked_input()
	freeze = false
	_far = false


func _parked_input() -> VehicleInput:
	var parked := VehicleInput.new()
	parked.handbrake = true
	return parked


## Where the rider's model goes (its origin, facing the vehicle's forward).
func seat() -> Node3D:
	return get_node_or_null(^"Body/Seat") as Node3D


## Places to step off, best first (left side, then right).
func exit_points() -> Array[Node3D]:
	var points: Array[Node3D] = []
	for n: String in ["ExitLeft", "ExitRight"]:
		var m := get_node_or_null(n) as Node3D
		if m:
			points.append(m)
	return points


## Keeps the vehicle frozen for `seconds` (e.g. until the terrain collision is built).
func hold(seconds: float) -> void:
	_hold_time = seconds
	freeze = true


func save_state() -> Dictionary:
	var p: Vector3 = global_position
	var r: Vector3 = global_rotation
	return {
		"position": [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)],
		"rotation": [snappedf(r.x, 0.0001), snappedf(r.y, 0.0001), snappedf(r.z, 0.0001)],
	}


func load_state(data: Dictionary) -> void:
	var p: Array = data.get("position", [])
	var r: Array = data.get("rotation", [])
	if p.size() == 3 and r.size() == 3:
		teleport(Transform3D(Basis.from_euler(Vector3(float(r[0]), float(r[1]), float(r[2]))),
				Vector3(float(p[0]), float(p[1]), float(p[2]))))
		hold(0.3)


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


func roll_deg() -> float:
	return rad_to_deg(global_basis.get_euler().z)


func pitch_deg() -> float:
	return rad_to_deg(global_basis.get_euler().x)


## Stands the vehicle back on its wheels where it is, facing the same way.
func reset_upright(lift: float = 1.0) -> void:
	var yaw: float = global_basis.get_euler().y
	global_transform = Transform3D(Basis(Vector3.UP, yaw), global_position + Vector3.UP * lift)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	for w: VehicleWheel in wheels:
		w.prev_spring_length = config.rest_length
	upside_down_time = 0.0


## Places the vehicle at a transform, at rest.
func teleport(xform: Transform3D) -> void:
	global_transform = xform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reset_physics_interpolation()
	_prev_velocity = Vector3.ZERO
	felt_accel = Vector3(0.0, gravity_strength, 0.0)
	for w: VehicleWheel in wheels:
		w.prev_spring_length = config.rest_length
		w.mark_open = false
	upside_down_time = 0.0


func _physics_process(delta: float) -> void:
	if _hold_time > 0.0:
		_hold_time -= delta
		freeze = _hold_time > 0.0 or _far
		return
	if freeze_distance > 0.0 and not occupied and is_instance_valid(focus):
		var far: bool = global_position.distance_squared_to(focus.global_position) > freeze_distance * freeze_distance
		if far != _far:
			_far = far
			freeze = far
	if _far:
		return
	input.update(delta, self)
	if tyre_marks and _marks == null:
		_marks = TyreMarks.get_for(self)
	var pedal_brake: float = input.brake if gearbox.gear >= 0 else input.throttle
	var build: float = delta / maxf(config.brake_build_time, 0.001)
	brake_pressure = move_toward(brake_pressure, pedal_brake, build if pedal_brake > brake_pressure else build * 3.0)
	var basis: Basis = global_basis
	var up: Vector3 = basis.y
	var forward: Vector3 = -basis.z
	speed_forward = linear_velocity.dot(forward)
	var accel: Vector3 = (linear_velocity - _prev_velocity) / delta - _gravity
	_prev_velocity = linear_velocity
	felt_accel = felt_accel.lerp(basis.transposed() * accel, 1.0 - exp(-25.0 * delta))
	upside_down_time = upside_down_time + delta if up.y < 0.2 else 0.0
	var drive_force: float = _update_engine(delta) * _drive_scale()
	var com: Vector3 = global_transform * center_of_mass
	var state: PhysicsDirectBodyState3D = PhysicsServer3D.body_get_direct_state(get_rid())
	if state:
		_inv_inertia = state.inverse_inertia_tensor
	contacts = 0
	var driven_in_contact: int = 0
	var grip_sum: float = 0.0
	var rough_sum: float = 0.0
	var grip_n: int = 0
	for w: VehicleWheel in wheels:
		_cast(w)
		if w.in_contact:
			contacts += 1
			if w.drive:
				driven_in_contact += 1
			if w.steer:
				var st: SurfaceType = SurfaceType.lookup(w.surface)
				grip_sum += config.grip * st.grip_at(speed_forward)
				rough_sum += st.roughness
				grip_n += 1
	if grip_n > 0:
		ground_grip = grip_sum / grip_n
		steer_ground_share = 1.0 - minf(rough_sum / grip_n * ROUGH_STEER_LOSS, 0.3)
	_update_steering(delta)
	var drive_share: float = drive_force / maxf(driven_in_contact, 1)
	for w: VehicleWheel in wheels:
		if w.in_contact:
			_wheel_forces(w, up, com, drive_share if w.drive else 0.0, delta)
		else:
			w.load = 0.0
			w.force_long = 0.0
			w.force_lat = 0.0
			w.sliding = false
		if _marks:
			_marks.track(w, SurfaceType.lookup(w.surface))
		var locked: bool = input.handbrake and w.handbrake and w.in_contact
		w.update_visual(steer_angle, 0.0 if locked else -speed_forward / config.wheel_radius * delta)
	_update_cockpit()
	_anti_roll(up)
	_yaw_assist(up)
	_after_forces(delta)
	# Air: drag against the motion, downforce along the body's down axis.
	var v2: float = linear_velocity.length_squared()
	if v2 > 0.01:
		apply_central_force(-linear_velocity * sqrt(v2) * config.drag_coefficient)
		apply_central_force(-up * v2 * config.downforce_coefficient)


func _update_steering(delta: float) -> void:
	var speed_ratio: float = clampf(absf(speed_forward) * 3.6 / config.max_speed_kmh, 0.0, 1.0)
	var max_angle: float = deg_to_rad(config.max_steer_deg) * config.steer_curve.sample_baked(speed_ratio)
	if config.steer_grip_limit > 0.0 and absf(speed_forward) > 1.0:
		# Never more lock than the tyres can turn on this ground at this speed (keeps
		# keyboard steering from sliding the front: less lock on grass, far less on ice).
		# Braking uses part of the grip, so less is left for turning (friction circle).
		var braking: float = clampf(input.brake if gearbox.gear >= 0 else input.throttle, 0.0, 1.0) * config.abs_limit
		var lateral_share: float = config.steer_grip_limit * sqrt(maxf(1.0 - braking * braking, 0.3))
		var v2: float = speed_forward * speed_forward
		# The vehicle's own (heavier) gravity: its tyres are loaded by that, so it corners harder.
		max_angle = minf(max_angle, atan(wheelbase * lateral_share * ground_grip * steer_ground_share * gravity_strength / v2))
	var target: float = -input.steer * max_angle  # steer right (+1) turns the wheels right (-angle)
	var rate: float = deg_to_rad(config.steer_speed_deg)
	if absf(target) > absf(steer_angle) and input.brake > 0.3 and gearbox.gear >= 0:
		rate *= 0.3  # braking hard: lock winds on slowly as the speed drops (as a rider would)
	steer_angle = move_toward(steer_angle, target, rate * delta)


## Engine speed, gear choice and the total drive force at the wheels (N, + = forward).
func _update_engine(delta: float) -> float:
	var braking_stopped: bool = input.brake > 0.5 and input.throttle < 0.05 and speed_forward < 0.8
	_stopped_brake_time = _stopped_brake_time + delta if braking_stopped and absf(speed_forward) < 0.8 else 0.0
	var want_reverse: bool = braking_stopped and (gearbox.gear < 0 or _stopped_brake_time >= reverse_delay)
	if gearbox.gear < 0 and input.throttle > 0.05:
		want_reverse = false  # throttle while reversing brakes, then drives forward
	var ratio_now: float = absf(gearbox.total_ratio(config.reverse_ratio))
	var wheel_rpm: float = absf(speed_forward) / config.wheel_radius * 60.0 / TAU
	var pedal: float = input.brake if gearbox.gear < 0 else input.throttle
	rpm = maxf(wheel_rpm * ratio_now, config.idle_rpm + pedal * 1800.0)
	gearbox.update(rpm, speed_forward, input.throttle, want_reverse, delta)
	if gearbox.gear != _last_gear:
		_last_gear = gearbox.gear
		gear_changed.emit(gearbox.gear)
	ratio_now = gearbox.total_ratio(config.reverse_ratio)
	rpm = clampf(rpm, config.idle_rpm, config.redline_rpm * 1.02)
	var x: float = rpm / config.redline_rpm
	var over_reverse: bool = gearbox.gear < 0 and -speed_forward * 3.6 > config.max_reverse_kmh
	if pedal > 0.02 and wheel_rpm * absf(ratio_now) < config.redline_rpm and not over_reverse:
		engine_torque = config.torque_curve.sample_baked(x) * config.max_torque * pedal
		if gearbox.gear < 0:
			# Fade over the last 1 km/h so reverse settles at its top speed, not past it.
			engine_torque *= clampf(config.max_reverse_kmh + speed_forward * 3.6, 0.0, 1.0)
	elif gearbox.gear > 0 and pedal <= 0.02:
		engine_torque = -config.engine_braking * config.max_torque * x
	else:
		engine_torque = 0.0
	if engine_torque > 0.0:
		# Soft limiter: throttle fades out over the last few km/h below the top speed.
		engine_torque *= clampf((config.max_speed_kmh - absf(speed_forward) * 3.6) / 6.0, 0.0, 1.0)
	return engine_torque * ratio_now * config.drivetrain_efficiency * gearbox.drive_factor() \
			/ config.wheel_radius


func _cast(w: VehicleWheel) -> void:
	w.ray.force_raycast_update()
	w.in_contact = w.ray.is_colliding()
	if not w.in_contact:
		w.spring_length = config.rest_length
		w.prev_spring_length = config.rest_length
		w.compression = 0.0
		return
	w.contact_point = w.ray.get_collision_point()
	w.contact_normal = w.ray.get_collision_normal()
	var dist: float = w.global_position.distance_to(w.contact_point)
	w.spring_length = clampf(dist - config.wheel_radius, 0.0, config.rest_length)
	w.compression = 1.0 - w.spring_length / config.rest_length
	var collider: Object = w.ray.get_collider()
	if collider and collider.has_meta(&"surface"):
		w.surface = collider.get_meta(&"surface")
	elif _surface_provider:
		w.surface = _surface_provider.call(&"surface_at", w.contact_point)
	else:
		w.surface = &"asphalt"
	# The surface's small bumps (stones, ruts) push the wheel up or let it drop a little.
	var bump: float = SurfaceType.lookup(w.surface).bump_at(w.contact_point)
	if bump != 0.0:
		w.spring_length = clampf(w.spring_length - bump, 0.0, config.rest_length)
		w.compression = 1.0 - w.spring_length / config.rest_length


func _wheel_forces(w: VehicleWheel, up: Vector3, com: Vector3, drive: float, delta: float) -> void:
	# Suspension: spring plus damper (harder on rebound), bump stop past max compression.
	var travel: float = config.rest_length - w.spring_length
	var travel_speed: float = (w.prev_spring_length - w.spring_length) / delta
	w.prev_spring_length = w.spring_length
	w.travel_speed = travel_speed
	var damper: float = w.damp_bump if travel_speed > 0.0 else w.damp_rebound
	var f_spring: float = w.spring_k * travel + damper * travel_speed
	if travel > config.max_compression:
		f_spring += config.bump_stop_stiffness * (travel - config.max_compression)
	f_spring = maxf(f_spring, 0.0)
	w.load = f_spring
	var at: Vector3 = w.contact_point - global_position
	apply_force(up * f_spring, at)

	# Tyre frame on the ground plane.
	var n: Vector3 = w.contact_normal
	var wheel_fwd: Vector3 = (-w.global_basis.z).rotated(up, steer_angle if w.steer else 0.0)
	var fwd: Vector3 = (wheel_fwd - n * wheel_fwd.dot(n)).normalized()
	var side: Vector3 = n.cross(fwd)
	var rise: Vector3 = (com - w.contact_point).project(up)
	var r: Vector3 = w.contact_point - com
	# Each force reads the speed where it pushes: sideways at its lifted point (a bike's
	# balance roll then never shows up as tyre slip), along the tyre at its own height.
	var v_long: float = (linear_velocity + angular_velocity.cross(r + rise * long_force_height)).dot(fwd)
	var v_lat: float = (linear_velocity + angular_velocity.cross(r + rise * tyre_force_height)).dot(side)
	if cancel_spring_side_force:
		apply_force(side * -(up * f_spring).dot(side), at + rise * tyre_force_height)
	var surf: SurfaceType = SurfaceType.lookup(w.surface)
	var mu: float = config.grip * surf.grip_at(v_long)
	var max_force: float = mu * f_spring
	# Force that stops this tyre's slide in one tick (rotation included, shared by the wheels).
	var stop_lat: float = _stop_mass(r, r + rise * tyre_force_height, side) / delta
	var stop_long: float = _stop_mass(r, r + rise * long_force_height, fwd) / delta

	# Across the tyre: slip-angle curve, never more than stops the sideways slide.
	var slip: float = rad_to_deg(atan2(absf(v_lat), maxf(absf(v_long), 0.5)))
	w.slip_angle_deg = slip
	var lat_grip: float = max_force * config.lateral_curve.sample_baked(minf(slip / config.max_slip_angle_deg, 1.0))
	if input.handbrake and w.handbrake:
		lat_grip *= config.handbrake_rear_grip
	var f_lat: float = clampf(-v_lat * stop_lat, -lat_grip, lat_grip)

	# Along the tyre: drive, then rolling resistance and brakes up to a standstill.
	# Grip left along the tyre once the turn has what it needs (friction circle). ABS and
	# traction control only use that, so braking or accelerating in a turn never slides the
	# tyre off its line (cornering ABS); a floor keeps some braking even at the limit.
	var long_room: float = maxf(sqrt(maxf(max_force * max_force - f_lat * f_lat, 0.0)), max_force * 0.25)
	var resist: float = (config.rolling_resistance + surf.rolling_resistance) * f_spring
	var braking: float = brake_pressure
	var abs_active: bool = false
	if w.brake:
		resist += config.brake_force * braking * _brake_scale(w)
		var abs_cap: float = long_room * config.abs_limit
		abs_active = braking > 0.3 and resist >= abs_cap
		resist = minf(resist, abs_cap)
	if input.handbrake and w.handbrake:
		resist += config.handbrake_force  # the handbrake still locks, for slides
	var hold: bool = input.throttle < 0.02 and (input.brake < 0.02 or gearbox.gear >= 0) \
			and absf(speed_forward) < 0.6
	if config.traction_control > 0.0:
		# Traction control: drive never takes all the grip, so a spinning tyre still holds its line.
		drive = clampf(drive, -long_room * config.traction_control, long_room * config.traction_control)
	var f_long: float = drive - signf(v_long) * minf(resist, absf(v_long) * stop_long)
	if hold:
		# Parked: cancel this corner's motion and its share of gravity along and across the
		# ground, so the vehicle stays put on slopes instead of creeping.
		f_long = clampf(-v_long * stop_long - _corner_mass * _gravity.dot(fwd), -max_force, max_force)
		f_lat = clampf(-v_lat * stop_lat - _corner_mass * _gravity.dot(side), -max_force, max_force)

	# Friction circle.
	var total: float = sqrt(f_long * f_long + f_lat * f_lat)
	w.sliding = total > max_force * 0.98 and total > 1.0
	# How hard the tyre is scrubbing (0..1, for tyre marks): over the grip limit, past the
	# slip-angle peak, braking at the ABS limit (a lighter mark) or locked by the handbrake.
	# Traction control's launches sit just under the limit and leave none.
	w.slide = 0.0
	if absf(v_long) > 1.0 or absf(v_lat) > 1.0:
		w.slide = maxf(smoothstep(0.95, 1.05, total / maxf(max_force, 1.0)),
				smoothstep(9.0, 22.0, slip))
		if abs_active:
			w.slide = maxf(w.slide, 0.3 * braking)
		if input.handbrake and w.handbrake:
			w.slide = 1.0
	if total > max_force and total > 0.0:
		var k: float = max_force / total
		f_long *= k
		f_lat *= k
	w.force_long = f_long
	w.force_lat = f_lat
	if surf.wheel_drag > 0.0:
		# Pushing through water: drag on the tyre's frontal width, never past a standstill.
		var drag: float = surf.wheel_drag * w.width * v_long * v_long
		apply_force(fwd * -signf(v_long) * minf(drag, absf(v_long) * stop_long), at)
	# Pushing the way it rolls = drive (squat); against it = brakes and drag (dive).
	var long_height: float = drive_force_height if f_long * v_long > 0.0 else long_force_height
	if is_equal_approx(tyre_force_height, long_height):
		apply_force(fwd * f_long + side * f_lat, at + rise * tyre_force_height)
	else:
		apply_force(side * f_lat, at + rise * tyre_force_height)
		apply_force(fwd * f_long, at + rise * long_height)


## Cab details that follow the controls: the steering wheel turns, the gauge needles sweep
## (0..160 km/h, idle..redline over 240 degrees) and the driver's right foot moves from the
## gas to the brake pedal.
func _update_cockpit() -> void:
	if _steering_wheel:
		_steering_wheel.transform.basis = _steering_rest * Basis(Vector3.UP, steer_angle * steering_wheel_ratio)
	if _speedo:
		_speedo.rotation.y = deg_to_rad(120.0) - deg_to_rad(240.0) * clampf(absf(speed_forward) * 3.6 / 160.0, 0.0, 1.0)
	if _tacho:
		_tacho.rotation.y = deg_to_rad(120.0) - deg_to_rad(240.0) * clampf(rpm / config.redline_rpm, 0.0, 1.0)
	if _foot_r and _foot_gas and _foot_brake:
		_foot_r.position = _foot_gas.position.lerp(_foot_brake.position, clampf(brake_pressure * 1.5, 0.0, 1.0))


## Yaw control. Stability: when the vehicle turns faster than the steering asks for
## (v tan(steer) / wheelbase, within what the grip allows) a yaw torque takes the extra
## rotation away, so a light rear under braking does not swing round. Turn assist (arcade
## feel, `config.turn_assist`): while it turns less than asked, or still the other way after
## the steering has swung across, a torque helps it round, so it answers the bars at once
## instead of waiting for the tyres to build up; it fades out as the rear tyres reach their
## grip, so it never slides them. Without turn assist a wrong-way turn is
## only taken out.
func _yaw_assist(up: Vector3) -> void:
	if (config.yaw_assist <= 0.0 and config.turn_assist <= 0.0) or contacts == 0 or absf(speed_forward) < 2.0:
		return
	var wanted: float = speed_forward * tan(steer_angle) / wheelbase
	var limit: float = ground_grip * steer_ground_share * gravity_strength * maxf(config.steer_grip_limit, 0.5) / absf(speed_forward)
	wanted = clampf(wanted, -limit, limit)
	var yaw_rate: float = angular_velocity.dot(up)
	var yaw_inertia: float = 1.0 / maxf(up.dot(_inv_inertia * up), 1e-6)
	var over: bool = signf(yaw_rate) == signf(wanted) and absf(yaw_rate) > absf(wanted)
	if over or absf(wanted) < 0.01:
		if config.yaw_assist > 0.0:
			apply_torque(up * -config.yaw_assist * yaw_inertia * (yaw_rate - wanted))
		return
	if config.turn_assist > 0.0:
		# Only while the rear tyres have grip to spare: it fades out as their slip nears the
		# peak, so it sharpens the turn-in but never slides the rear at the limit.
		var rear_slip: float = 0.0
		for w: VehicleWheel in wheels:
			if not w.steer:
				# A rear tyre off the ground (a bump) has no grip to spare either.
				rear_slip = maxf(rear_slip, w.slip_angle_deg if w.in_contact else INF)
		var peak: float = config.peak_slip_deg()
		var margin: float = clampf((peak * 0.85 - rear_slip) / (peak * 0.45), 0.0, 1.0)
		apply_torque(up * -config.turn_assist * margin * yaw_inertia * (yaw_rate - wanted))
	elif signf(yaw_rate) != signf(wanted) and config.yaw_assist > 0.0:
		apply_torque(up * -config.yaw_assist * yaw_inertia * yaw_rate)  # turning the wrong way: take it out


## Mass a force along `dir` really moves, for the tyre at `r_contact` pushed at `r_apply`
## (both from the centre of mass): 1 / (1/m + (r x d) . I^-1 (r x d)), using the larger
## lever of the two, divided between the wheels on the ground.
func _stop_mass(r_contact: Vector3, r_apply: Vector3, dir: Vector3) -> float:
	var kc: Vector3 = r_contact.cross(dir)
	var ka: Vector3 = r_apply.cross(dir)
	var turn: float = maxf(kc.dot(_inv_inertia * kc), ka.dot(_inv_inertia * ka))
	return 1.0 / ((1.0 / mass + turn) * maxi(contacts, 1))


## Anti-roll bars: the more compressed wheel of an axle is pushed up, the other pulled down.
func _anti_roll(up: Vector3) -> void:
	if config.anti_roll <= 0.0:
		return
	for a: VehicleWheel in wheels:
		if a.side != -1:
			continue
		for b: VehicleWheel in wheels:
			if b.side == 1 and b.axle == a.axle:
				var diff: float = (a.compression - b.compression) * config.anti_roll
				if a.in_contact:
					apply_force(up * diff, a.contact_point - global_position)
				if b.in_contact:
					apply_force(-up * diff, b.contact_point - global_position)


## Share of the engine's drive force to use this tick (Motorbike: wheelie limit).
func _drive_scale() -> float:
	return 1.0


## Share of the brake force on this wheel: the rear gets `rear_brake_share` (brake balance,
## so the rear does not lock and swing round as the weight moves forward). Motorbike adds
## its stoppie limit.
func _brake_scale(wheel: VehicleWheel) -> float:
	return 1.0 if wheel.steer else config.rear_brake_share


## Runs after all wheel forces each tick (Motorbike: balance and lean).
func _after_forces(_delta: float) -> void:
	pass
