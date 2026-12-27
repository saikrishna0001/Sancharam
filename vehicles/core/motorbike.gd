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
## - In reverse the rider walks it backwards: both feet on the ground (`reverse_walk`), each
##   planted where it lands while the bike rolls back past it, then lifted and put down again
##   near the peg, one foot at a time; the bike stands upright between them.
## Optional child "Body/Steer" turns with the front wheel (forks, bars, headlight).
## Suspension parts follow the wheels every tick: fork sliders ("Body/Steer/ForkSliderL/R")
## ride up the fork tubes with the front axle, the swingarm ("Body/Swingarm") pivots to the
## rear axle and the twin coil-over shocks ("Body/ShockL/R") stretch between the frame and
## the swingarm: the shaft slides out of the damper and the coil rings close up or open.

const PARK_DELAY: float = 1.5  ## s at rest before leaning onto the kickstand
## Kickstand leg directions in the bike's frame (the leg hangs along -Y of "Body/Kickstand").
const STAND_DOWN := Vector3(-0.177, -0.254, 0.08)  ## reaches the ground at the kickstand lean
const STAND_UP := Vector3(-0.04, 0.06, 1.0)  ## folded back along the frame

## Lean onto the rider's foot when stopped with the rider on (left, degrees).
@export var foot_down_lean_deg: float = 8.0
## Below this speed (m/s) with no throttle the rider puts a foot down.
@export var foot_down_speed: float = 1.2
## Walking backwards: feet this far out from the centre line, planted this far behind the
## bike's centre (+Z, behind the hips) and lifted again once the bike has rolled back until
## the foot is at `walk_lift_z` (ahead of the hips); a step takes `step_time` seconds. The
## stride sits around the hips so the legs reach the ground at their own length.
@export var walk_foot_out: float = 0.26
## Ankle height while walking it: on tiptoe, as a rider on a tall seat is with the bike upright.
@export var walk_ankle_height: float = 0.13
## Toes down this much (degrees) while walking it, so the ball of the foot is on the ground.
@export var walk_toe_pitch_deg: float = 20.0
@export var walk_plant_z: float = 0.44
@export var walk_lift_z: float = 0.04
@export var step_time: float = 0.24
@export var step_height: float = 0.08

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
var _ik_foot_r: Node3D
var _peg_r: Node3D
var reverse_walk: float = 0.0  ## 0 riding .. 1 both feet down walking it backwards
var reverse_steps: int = 0  ## steps taken walking backwards (tests)
var _feet_world: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO]  ## planted spots
var _step_t: PackedFloat32Array = [-1.0, -1.0]  ## -1 planted, else 0..1 through a step
var _step_from: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO]  ## local, where a step began
var _walking: bool = false
var _ground_ray: PhysicsRayQueryParameters3D
var _sliders: Array[Node3D] = []
var _slider_half: float = 0.15
var _swingarm: Node3D
var _swingarm_length: float = 0.5
var _shocks: Array[Node3D] = []
var _shock_tops: PackedVector3Array = []
var _shock_rods: Array[Node3D] = []
var _shock_coils: Array[Node3D] = []  ## all coil rings, shock by shock
var _coils_per_shock: int = 0
## Where the shocks' lower mounts sit along the swingarm (share of its length).
@export var shock_foot: float = 0.85


func _ready() -> void:
	super()
	tyre_force_height = 1.0
	long_force_height = 0.0  # brakes dive the forks fully (no anti-dive)
	drive_force_height = 0.0  # drive pitches it fully too: the front lifts on a hard launch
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
	_ik_foot_r = get_node_or_null(^"Body/IkFootR") as Node3D
	_peg_r = get_node_or_null(^"Body/PegR") as Node3D
	_ground_ray = PhysicsRayQueryParameters3D.new()
	_ground_ray.collision_mask = 1
	for n: String in ["ForkSliderL", "ForkSliderR"]:
		var slider := get_node_or_null(NodePath("Body/Steer/" + n)) as MeshInstance3D
		if slider:
			_sliders.append(slider)
			var box := slider.mesh as BoxMesh
			if box:
				_slider_half = box.size.y * 0.5
	_swingarm = get_node_or_null(^"Body/Swingarm") as Node3D
	var arm := get_node_or_null(^"Body/Swingarm/ArmL") as MeshInstance3D
	if arm and arm.mesh is BoxMesh:
		_swingarm_length = (arm.mesh as BoxMesh).size.z
	for n: String in ["ShockL", "ShockR"]:
		var shock := get_node_or_null(NodePath("Body/" + n)) as Node3D
		var rod := get_node_or_null(NodePath("Body/%s/Rod" % n)) as Node3D
		if shock == null or rod == null:
			continue
		_shocks.append(shock)
		_shock_tops.append(shock.position)
		_shock_rods.append(rod)
		var coils: int = 0
		while shock.has_node(NodePath("Coil%d" % coils)):
			_shock_coils.append(shock.get_node(NodePath("Coil%d" % coils)) as Node3D)
			coils += 1
		_coils_per_shock = coils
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
		show = lerpf(lean_target, -deg_to_rad(foot_down_lean_deg), foot_down) * (1.0 - reverse_walk)
	visual_lean = lerpf(visual_lean, show, 1.0 - exp(-6.0 * delta))
	_apply_visual_lean(visual_lean - lean)
	# The stand swings down once parked, folds away as soon as someone gets on or it rolls.
	var stand_target: float = 1.0 if not occupied and absf(v) < 0.3 else 0.0
	stand_out = move_toward(stand_out, stand_target, delta * 5.0)
	var walking: bool = occupied and gearbox.gear < 0 and contacts > 0
	reverse_walk = move_toward(reverse_walk, 1.0 if walking else 0.0, delta * 4.0)
	if walking and not _walking:
		_start_walk()
	_walking = walking
	if reverse_walk > 0.0:
		_walk_feet(delta)
	var w_ease: float = smoothstep(0.0, 1.0, reverse_walk)
	if _ik_foot_l and _peg_l and _foot_down_l:
		var eased: float = smoothstep(0.0, 1.0, foot_down)
		var normal: Vector3 = _peg_l.global_position.lerp(_foot_down_l.global_position, eased)
		_ik_foot_l.global_position = normal.lerp(_foot_world(0), w_ease) if reverse_walk > 0.0 else normal
	if _ik_foot_r and _peg_r:
		_ik_foot_r.global_position = _peg_r.global_position.lerp(_foot_world(1), w_ease) \
				if reverse_walk > 0.0 else _peg_r.global_position
	_plant_feet(w_ease)
	if _stand:
		_stand.visible = stand_out > 0.02
		_stand.transform.basis = _stand_up.slerp(_stand_down, stand_out)


## Walking it, the feet turn toes-forward and a little down (the rider's grip modifier reads
## the markers' "plant" meta and orientation); riding, they keep their pose on the pegs.
func _plant_feet(weight: float) -> void:
	var toes: Basis = global_basis.orthonormalized() * Basis(Vector3.RIGHT, -deg_to_rad(walk_toe_pitch_deg))
	_plant_foot(_ik_foot_l, weight, toes)
	_plant_foot(_ik_foot_r, weight, toes)


func _plant_foot(foot: Node3D, weight: float, toes: Basis) -> void:
	if foot == null:
		return
	foot.set_meta(HandGripModifier.PLANT_META, weight)
	if weight > 0.0:
		foot.global_basis = toes


## Both feet down for walking backwards: left behind the hips, right a little ahead, so they
## take turns.
func _start_walk() -> void:
	for i: int in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		var z: float = walk_plant_z if i == 0 else lerpf(walk_plant_z, walk_lift_z, 0.5)
		_feet_world[i] = _ground_at(global_transform * Vector3(sx * walk_foot_out, 0.0, z))
		_step_t[i] = -1.0


## Each planted foot stays where it is on the ground; once the bike has rolled back past it
## (or it ended up off to one side), it steps to its spot behind the hips, if the other foot
## is planted.
func _walk_feet(delta: float) -> void:
	var inv: Transform3D = global_transform.affine_inverse()
	for i: int in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		var spot := Vector3(sx * walk_foot_out, 0.0, walk_plant_z)
		if _step_t[i] < 0.0:
			var local: Vector3 = inv * _feet_world[i]
			var off: bool = local.z < walk_lift_z or local.z > walk_plant_z + 0.25 \
					or absf(local.x - spot.x) > 0.25
			if off and _step_t[1 - i] < 0.0:
				_step_t[i] = 0.0
				_step_from[i] = local
		else:
			_step_t[i] += delta / step_time
			if _step_t[i] >= 1.0:
				_step_t[i] = -1.0
				_feet_world[i] = _ground_at(global_transform * spot)
				reverse_steps += 1


## Where foot `i` is now (world): planted, or partway through a step (lifted at mid-step).
func _foot_world(i: int) -> Vector3:
	if _step_t[i] < 0.0:
		return _feet_world[i]
	var sx: float = -1.0 if i == 0 else 1.0
	var t: float = smoothstep(0.0, 1.0, _step_t[i])
	var to: Vector3 = Vector3(sx * walk_foot_out, _step_from[i].y, walk_plant_z)
	var local: Vector3 = _step_from[i].lerp(to, t) + Vector3.UP * sin(PI * _step_t[i]) * step_height
	return global_transform * local


## The ankle's spot on the ground below `at` (one ray, only when a foot is put down).
func _ground_at(at: Vector3) -> Vector3:
	var ankle: float = walk_ankle_height
	var up: Vector3 = global_basis.y
	if is_inside_tree():
		_ground_ray.from = at + up * 0.6
		_ground_ray.to = at - up * 0.6
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ground_ray)
		if not hit.is_empty():
			return (hit["position"] as Vector3) + up * ankle
	return at + up * ankle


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
	_update_suspension_parts()


## Fork sliders to the front axle, swingarm to the rear axle, shock between its mounts.
func _update_suspension_parts() -> void:
	if _steer_node and _front and _front.visual and not _sliders.is_empty():
		var axle: Vector3 = _steer_node.global_transform.affine_inverse() * _front.visual.global_position
		for slider: Node3D in _sliders:
			slider.position.y = axle.y + _slider_half
	if _swingarm and _rear and _rear.visual and _body_visual:
		var rear_axle: Vector3 = _body_visual.global_transform.affine_inverse() * _rear.visual.global_position
		var to: Vector3 = rear_axle - _swingarm.position
		_swingarm.rotation = Vector3(atan2(-to.y, to.z), 0.0, 0.0)
		for i: int in _shocks.size():
			_place_shock(i)


## Shock `i` from its top mount to its foot on the swingarm: the shaft slides out of the
## damper body and the coil rings spread evenly between the mounts.
func _place_shock(i: int) -> void:
	var top: Vector3 = _shock_tops[i]
	var foot: Vector3 = _swingarm.transform * Vector3(top.x, 0.02, _swingarm_length * shock_foot)
	var along: Vector3 = top - foot
	var length: float = along.length()
	if length < 0.05:
		return
	_shocks[i].transform = Transform3D(Basis(Quaternion(Vector3.UP, along / length)), top)
	_shock_rods[i].position = Vector3(0.0, -length + 0.11, 0.0)
	if _coils_per_shock > 1:
		var step: float = (length - 0.1) / float(_coils_per_shock - 1)
		for c: int in _coils_per_shock:
			_shock_coils[i * _coils_per_shock + c].position = Vector3(0.0, -0.05 - c * step, 0.0)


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
