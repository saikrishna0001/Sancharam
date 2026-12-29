class_name DriveTest
extends Node
## Automated drive harness (WP2.1). Runs scripted scenarios on any VehicleBase in the lab,
## writes telemetry CSV per scenario to user://telemetry/, and fails a scenario on:
## NaN, speed over 110% of the config's max, a flip (upside down over 1 s), jitter at rest,
## or the scenario's own goal (e.g. reaching 140 km/h, holding on a slope, reversing).
## Motorbikes also get lean, wheelie and stoppie checks and a tip-over recovery run.
## Grip pads (one per surface): "brake_<surface>" brakes hard from 50 km/h and checks the
## stopping distance against the friction ideal v^2 / (2 g mu) and that the vehicle stays
## straight; "turn_<surface>" holds full lock, then brakes in the turn, and checks the body
## slip angle (how far the vehicle slides sideways) and the cornering grip actually used.
## Pass "--drive-test=grip" for only the grip pads.
## Prints "DRIVETEST <scenario> PASS|FAIL ..." per run and "DRIVETEST PASS|FAIL" at the end.
##   godot --headless --path . vehicles/test_lab/vehicle_lab.tscn -- --drive-test[=name,name]

signal finished(passed: bool)

const SCENARIOS: Array[StringName] = [&"straight", &"high_speed", &"slalom", &"bumps", &"kerbs",
	&"jump", &"slope", &"surfaces", &"figure_eight", &"reverse", &"suspension", &"tip_over",
	&"handling_30", &"handling_60", &"handling_90", &"handbrake", &"handbrake_turn", &"audio"]
## Audio (VehicleAudio): per-tick limits while idling, pulling through the gears, coasting,
## sliding, braking and sounding the horn.
const AUDIO_PITCH_STEP_MAX: float = 0.12  ## of the heard rpm per tick (a shift glides, never jumps)
const AUDIO_DB_STEP_MAX: float = 1.5  ## engine loudness change per tick
## Handling: open asphalt for full-lock turns at speed (runs towards -Z, turns right first).
const HANDLING_SPAWN := Vector3(-235.0, 0.0, -360.0)
const BIKE_ONLY: Array[StringName] = [&"tip_over"]
const GRIP_SURFACES: Array[StringName] = [&"asphalt", &"grass", &"dirt", &"gravel", &"mud", &"sand",
	&"snow", &"water", &"ice"]
const BRAKE_FROM_KMH: float = 50.0
const BRAKE_FROM_KMH_SLIPPERY: float = 30.0  ## ice and water (rear drive is slow to get going there)
const BRAKE_DISTANCE_MAX: float = 1.3  ## x the friction ideal
## Bikes cannot use all the front grip: the rear lifts first (about 1.1 g), so more margin.
const BRAKE_DISTANCE_MAX_BIKE: float = 1.5  ## front-heavy braking eases off near a stoppie (ideal uses the bike's own gravity)
const BRAKE_HEADING_MAX: float = 3.0  ## degrees of turn while braking straight
const BRAKE_DRIFT_MAX: float = 0.6  ## m sideways while braking straight
## Rear-axle slip angle limits. A tyre needs a few degrees of slip to corner at all and
## peaks near 7.5 degrees (the lateral curve); past that it is sliding.
const TURN_SLIP_MAX: float = 8.0  ## holding full lock
const TURN_BRAKE_SLIP_MAX: float = 10.0  ## braking hard in the turn
## Handling (full keyboard lock at 30/60/90 km/h): how quickly it answers the keys. Arcade
## open-world handling turns in within a fifth of a second and swaps direction within a
## third; it may grip past the tyre peak only briefly, and keeps most of its speed.
const HANDLING_TURN_IN_MAX: float = 0.22  ## s to 63% of the held yaw rate
const HANDLING_FLIP_MAX: float = 0.35  ## s from full right to 63% of full left
const HANDLING_LAT_MIN: float = 0.85  ## g held at full lock
const HANDLING_SLIP_MAX: float = 9.0  ## rear slip, degrees
const HANDLING_KEPT_MIN: float = 85.0  ## % of the entry speed left after the turns
## Handbrake (Space): locks the rear wheels. Alone it stops the vehicle firmly and stays
## nearly straight; with steering it swings the rear round (a handbrake turn).
const HANDBRAKE_FROM_KMH: float = 50.0
const HANDBRAKE_DECEL_MIN: float = 0.35  ## g, handbrake only
const HANDBRAKE_STRAIGHT_TURN_MAX: float = 25.0  ## deg of yaw on a straight handbrake stop
const HANDBRAKE_TURN_KMH: float = 40.0
const HANDBRAKE_TURN_TIME: float = 1.2  ## s of handbrake and steer
const HANDBRAKE_TURN_MIN: float = 45.0  ## deg it swings round in that time
const TURN_RADIUS: float = 9.0  ## m: the turn speed is what this radius allows on each surface
## Suspension (degrees of body pitch / roll against the parked pitch), from real vehicles:
## a pickup squats about 1 deg pulling away, dives 1.5-3 deg braking hard and rolls 3-6 deg
## at its cornering limit; a bike's forks dive it 3-7 deg, and a full-throttle launch in
## first lifts its front 3-6 deg (below the wheelie limit).
const SQUAT_RANGE := {"car": Vector2(0.3, 2.5), "bike": Vector2(0.3, 6.0)}
const DIVE_RANGE := {"car": Vector2(1.0, 4.0), "bike": Vector2(2.5, 8.0)}
const ROLL_PER_G := Vector2(3.0, 9.0)  ## pickup body roll, degrees per g of cornering
const SETTLE_MAX: float = 0.4  ## deg of pitch left 1.2 s after stopping (it settles, no bounce)
const REST_LINEAR_MAX: float = 0.05  ## m/s average while parked
const REST_ANGULAR_MAX: float = 0.05  ## rad/s average while parked

var vehicle: VehicleBase
var only: Array[StringName] = []

var _bot: BotVehicleInput
var _name: StringName
var _t: float = 0.0
var _failures: PackedStringArray = PackedStringArray()
var _stats: Dictionary = {}
var _csv: FileAccess
var _queue: Array[StringName] = []
var _all_passed: bool = true
var _start_pos: Vector3
var _phase_started: bool = false
var _phase_pos: Vector3
var _phase_fwd: Vector3
var _phase_speed: float = 0.0
var _turn_kmh: float = 30.0
var _lat_sum: float = 0.0
var _lat_n: int = 0
var _prev_vel: Vector3 = Vector3.ZERO
## Handling runs: yaw rate (rad/s, + into the turn) every tick of the first turn and of the
## swing across to the other side; speed going in / coming out; rear slip; bike lean.
var _yaw_in := PackedFloat32Array()
var _yaw_flip := PackedFloat32Array()
var _handling_speed := Vector2.ZERO
var _handling_slip: float = 0.0
var _handling_lean: float = 0.0
var _hb_on: bool = false
var _hb_from := Vector3.ZERO
var _hb_kmh: float = 0.0
var _hb_yaw: float = 0.0
var _hb_t: float = 0.0
var _hb_dist: float = 0.0
var _hb_turn: float = 0.0
var _hb_time: float = 0.0
var _hb_locked: bool = false
var _au: Dictionary = {}
var _au_weights: PackedFloat32Array = PackedFloat32Array()


func start() -> void:
	var grip: Array[StringName] = []
	for kind: String in ["brake", "turn"]:
		for surface: StringName in GRIP_SURFACES:
			grip.append(StringName("%s_%s" % [kind, surface]))
	if only == [&"grip"]:
		_queue = grip
	elif only == [&"handling"]:
		_queue = [&"handling_30", &"handling_60", &"handling_90"]
	elif not only.is_empty():
		_queue = only.duplicate()
	else:
		_queue = SCENARIOS.duplicate()
		_queue.append_array(grip)
	if not vehicle is Motorbike:
		for n: StringName in BIKE_ONLY:
			_queue.erase(n)
	print("DRIVETEST vehicle %s" % vehicle.name)
	DirAccess.make_dir_recursive_absolute("user://telemetry")
	vehicle.debug_draw = false
	_next()


func _next() -> void:
	if _queue.is_empty():
		print("DRIVETEST %s" % ("PASS" if _all_passed else "FAIL"))
		finished.emit(_all_passed)
		set_physics_process(false)
		return
	_name = _queue.pop_front()
	_t = 0.0
	_failures = PackedStringArray()
	_stats = {"max_kmh": 0.0, "max_roll": 0.0, "max_pitch": 0.0, "min_contacts_time": 0.0,
		"max_slip": 0.0, "rest_lin": 0.0, "rest_ang": 0.0, "rest_n": 0, "hold_drift": 0.0,
		"t100": -1.0, "min_speed_fwd": 0.0, "max_comp": 0.0, "max_y": -INF,
		"max_lean": 0.0, "max_visual_lean": 0.0, "max_wheelie": 0.0, "max_stoppie": 0.0, "t_upright": -1.0,
		"beta_turn": 0.0, "beta_brake": 0.0, "heading": 0.0, "drift": 0.0, "stop_dist": 0.0,
		"rest_pitch": 0.0, "rest_pitch_n": 0, "squat": 0.0, "dive": 0.0, "settle": 0.0, "roll_sum": 0.0,
		"roll_n": 0, "fork": 0.0, "rest_front": 0.0, "roll_lat": 0.0, "shock": 0.0, "rest_rear": 0.0}
	_phase_started = false
	_prev_vel = Vector3.ZERO
	_lat_sum = 0.0
	_lat_n = 0
	var surface: StringName = _pad_surface(_name)
	if surface != &"":
		var mu: float = vehicle.config.grip * SurfaceType.lookup(surface).grip_at(5.0)
		_turn_kmh = minf(30.0, sqrt(TURN_RADIUS * 0.9 * mu * 9.8) * 3.6)
	var spawn: Vector3 = VehicleLabBuilder.pad_spawn(surface) if surface != &"" else \
			(VehicleLabBuilder.pad_spawn(&"asphalt") if _name == &"suspension" else \
			(HANDLING_SPAWN if _handling_kmh() > 0.0 or String(_name).begins_with("handbrake") or _name == &"audio" \
			else VehicleLabBuilder.SPAWNS[_name]))
	_yaw_in.clear()
	_yaw_flip.clear()
	_handling_speed = Vector2.ZERO
	_handling_slip = 0.0
	_handling_lean = 0.0
	_hb_on = false
	_hb_dist = 0.0
	_hb_turn = 0.0
	_hb_time = 0.0
	_hb_locked = false
	_au = {}
	if String(_name).begins_with("turn_"):
		spawn.x -= 7.0  # the right-hand circle then stays on the 26 m pad
	if _name == &"tip_over":
		# Lying on its right side, dropped from a little height.
		vehicle.teleport(Transform3D(Basis(Vector3.FORWARD, deg_to_rad(80.0)), spawn + Vector3(0, 0.7, 0)))
	else:
		vehicle.teleport(Transform3D(Basis.IDENTITY, spawn + Vector3(0, 0.05, 0)))
	vehicle.gearbox.gear = 1
	_start_pos = spawn
	_bot = BotVehicleInput.new(_steps(_name))
	vehicle.input = _bot
	_csv = FileAccess.open("user://telemetry/%s_%s.csv" % [String(vehicle.name).to_snake_case(), _name], FileAccess.WRITE)
	if _csv:
		_csv.store_line("t,kmh,speed_fwd,gear,rpm,throttle,brake,steer,roll,pitch,contacts,max_comp,max_slip,x,y,z,lean,visual_lean,ground_pitch")


## The script for each scenario. Every run starts with 1.5 s parked to settle.
func _steps(name: StringName) -> Array[Dictionary]:
	var settle: Dictionary = {"time": 1.5}
	match name:
		&"straight":
			return [settle, {"time": 16.0, "throttle": 1.0}, {"time": 6.0, "brake": 1.0, "until_stopped": true},
				{"time": 3.0, "rest": true}]
		&"high_speed":
			return [settle, {"time": 19.0, "cruise_kmh": 142.0}, {"time": 6.0, "brake": 1.0, "until_stopped": true}]
		&"slalom":
			return [settle, {"time": 4.0, "cruise_kmh": 50.0}, {"time": 14.0, "cruise_kmh": 50.0, "slalom": 0.45, "period": 3.0},
				{"time": 4.0, "brake": 1.0, "until_stopped": true}]
		&"bumps":
			return [settle, {"time": 16.0, "cruise_kmh": 35.0}, {"time": 3.0, "brake": 1.0, "until_stopped": true}]
		&"kerbs":
			return [settle, {"time": 12.0, "cruise_kmh": 30.0}, {"time": 3.0, "brake": 1.0, "until_stopped": true}]
		&"jump":
			return [settle, {"time": 9.0, "cruise_kmh": 55.0}, {"time": 4.0, "brake": 1.0, "until_stopped": true}]
		&"slope":
			return [settle, {"time": 9.0, "cruise_kmh": 14.0}, {"time": 1.5, "brake": 1.0, "until_stopped": true},
				{"time": 4.0, "rest": true}]
		&"surfaces":
			return [settle, {"time": 14.0, "cruise_kmh": 40.0, "slalom": 0.25, "period": 2.5}, {"time": 4.0, "brake": 1.0, "until_stopped": true}]
		&"figure_eight":
			return [settle, {"time": 12.0, "cruise_kmh": 40.0, "steer": 0.55}, {"time": 12.0, "cruise_kmh": 40.0, "steer": -0.55},
				{"time": 4.0, "brake": 1.0, "until_stopped": true}]
		&"reverse":
			return [settle, {"time": 5.0, "brake": 1.0}, {"time": 2.0, "throttle": 0.0}]
		&"tip_over":
			return [{"time": 6.0}, {"time": 2.0, "rest": true}]
		&"audio":
			# 0 settle, 1 idle, 2 pull through the gears, 3 coast, 4 handbrake turn (slide),
			# 5 brake to a stop, 6 horn, 7 quiet.
			return [settle, {"time": 2.0}, {"time": 9.0, "throttle": 1.0}, {"time": 2.5},
				{"time": 1.5, "handbrake": true, "steer": 1.0}, {"time": 5.0, "brake": 1.0, "until_stopped": true},
				{"time": 1.0, "horn": true}, {"time": 1.0}]
		&"handbrake":
			# 0 settle, 1 speed up, 2 handbrake only to a stop, 3 parked.
			return [settle, {"time": 14.0, "throttle": 1.0, "until_kmh": HANDBRAKE_FROM_KMH},
				{"time": 10.0, "handbrake": true, "until_stopped": true}, {"time": 2.0, "rest": true}]
		&"handbrake_turn":
			# 0 settle, 1 speed up, 2 handbrake and steer (a handbrake turn), 3 stop.
			return [settle, {"time": 14.0, "throttle": 1.0, "until_kmh": HANDBRAKE_TURN_KMH},
				{"time": HANDBRAKE_TURN_TIME, "steer": 0.7, "handbrake": true},
				{"time": 6.0, "brake": 1.0, "until_stopped": true}]
		&"suspension":
			# 0 settle, 1 launch (squat), 2 cruise, 3 brake (dive), 4 parked (settle),
			# 5 pull away, 6 steady circle (roll), 7 stop.
			return [settle, {"time": 2.5, "throttle": 1.0}, {"time": 3.0, "cruise_kmh": 40.0},
				{"time": 8.0, "brake": 1.0, "until_stopped": true}, {"time": 2.5},
				{"time": 8.0, "throttle": 1.0, "until_kmh": 30.0}, {"time": 5.0, "cruise_kmh": 30.0, "steer": 0.6},
				{"time": 6.0, "brake": 1.0, "until_stopped": true}]
	var kmh: float = _handling_kmh()
	if kmh > 0.0:
		# 0 settle, 1 speed up, 2 straight, 3 full right (keyboard), 4 full left, 5 straighten, 6 stop.
		return [settle, {"time": 14.0, "throttle": 1.0, "until_kmh": kmh}, {"time": 1.5, "cruise_kmh": kmh},
			{"time": 3.0, "cruise_kmh": kmh, "steer": 1.0, "keyboard_steer": true},
			{"time": 3.0, "cruise_kmh": kmh, "steer": -1.0, "keyboard_steer": true},
			{"time": 1.0, "cruise_kmh": kmh, "steer": 0.0, "keyboard_steer": true},
			{"time": 8.0, "brake": 1.0, "until_stopped": true}]
	if String(name).begins_with("brake_"):
		return [settle, {"time": 20.0, "throttle": 1.0, "until_kmh": _brake_kmh()},
			{"time": 14.0, "brake": 1.0, "until_stopped": true}, {"time": 2.0, "rest": true}]
	if String(name).begins_with("turn_"):
		return [settle, {"time": 12.0, "throttle": 1.0, "until_kmh": _turn_kmh},
			{"time": 5.0, "cruise_kmh": _turn_kmh, "steer": 1.0},
			{"time": 8.0, "brake": 1.0, "steer": 1.0, "until_stopped": true}]
	return [settle]


## Handbrake runs: step 2 is the handbrake. Records where it went on, then the stop / turn.
func _measure_handbrake(v: VehicleBase, p: Vector3) -> void:
	var yaw: float = v.global_basis.get_euler().y
	if _bot.index == 2:
		if not _hb_on:
			_hb_on = true
			_hb_from = p
			_hb_kmh = v.speed_kmh()
			_hb_yaw = yaw
			_hb_t = _t
		_hb_dist = Vector2(p.x - _hb_from.x, p.z - _hb_from.z).length()
		_hb_turn = maxf(_hb_turn, absf(rad_to_deg(angle_difference(_hb_yaw, yaw))))
		_hb_time = _t - _hb_t
		for w: VehicleWheel in v.wheels:
			if w.handbrake and w.in_contact and absf(v.speed_forward) > 1.0:
				_hb_locked = _hb_locked or w.sliding


func _measure_audio(v: VehicleBase) -> void:
	var a: VehicleAudio = v.audio
	if a == null:
		return
	if _au.is_empty():
		_au = {"rpm": a.heard_rpm, "db": a.loudness_db, "pitch_step": 0.0, "db_step": 0.0, "power_err": 0.0,
			"gear": v.gearbox.gear, "shifts": 0, "level": 0.0, "coast_load": 1.0, "squeal": 0.0, "air": 0.0,
			"horn_on": 0.0, "horn_off": 1.0}
		_au_weights.resize(a.sounds.engine_rpm.size())
	var i: int = _bot.index
	if a.engine_level >= 0.999:
		_au["pitch_step"] = maxf(_au["pitch_step"], absf(log(a.heard_rpm / float(_au["rpm"]))))
		_au["db_step"] = maxf(_au["db_step"], absf(a.loudness_db - float(_au["db"])))
		AudioSet.band_weights(a.heard_rpm, a.sounds.engine_rpm, _au_weights)
		var power: float = 0.0
		for w: float in _au_weights:
			power += w * w
		_au["power_err"] = maxf(_au["power_err"], absf(power - 1.0))
	_au["rpm"] = a.heard_rpm
	_au["db"] = a.loudness_db
	if v.gearbox.gear != int(_au["gear"]):
		_au["gear"] = v.gearbox.gear
		_au["shifts"] += 1
	if i == 1:
		_au["level"] = a.engine_level
	elif i == 3:
		_au["coast_load"] = a.load_share
	if i == 4 or i == 5:
		_au["squeal"] = maxf(_au["squeal"], a.squeal_gain)
	_au["air"] = maxf(_au["air"], a.air_gain)
	if i == 6:
		_au["horn_on"] = maxf(_au["horn_on"], a.horn_gain)
	elif i == 7:
		_au["horn_off"] = a.horn_gain


func _audio_verdict() -> String:
	if _au.is_empty():
		_fail("no VehicleAudio")
		return ""
	var u: Dictionary = _au
	if u["level"] < 0.99:
		_fail("engine not running while idling (level %.2f)" % u["level"])
	if u["pitch_step"] > AUDIO_PITCH_STEP_MAX:
		_fail("engine pitch jumped %.0f%% in one tick" % (float(u["pitch_step"]) * 100.0))
	if u["db_step"] > AUDIO_DB_STEP_MAX:
		_fail("engine loudness jumped %.1f dB in one tick" % u["db_step"])
	if u["power_err"] > 0.001:
		_fail("band crossfade off by %.4f" % u["power_err"])
	if u["shifts"] < 2:
		_fail("only %d gear changes heard" % u["shifts"])
	if u["coast_load"] > 0.15:
		_fail("still on the throttle layer coasting (%.2f)" % u["coast_load"])
	if u["squeal"] < 0.2:
		_fail("tyres silent while sliding (%.2f)" % u["squeal"])
	if u["air"] < 0.2:
		_fail("no rushing air at speed (%.2f)" % u["air"])
	if u["horn_on"] < 0.99 or u["horn_off"] > 0.01:
		_fail("horn did not follow the button (%.2f / %.2f)" % [u["horn_on"], u["horn_off"]])
	return " audio: pitch_step=%.1f%% db_step=%.2f shifts=%d coast_load=%.2f squeal=%.2f air=%.2f horn=%.2f/%.2f" % [
		float(u["pitch_step"]) * 100.0, u["db_step"], u["shifts"], u["coast_load"], u["squeal"], u["air"],
		u["horn_on"], u["horn_off"]]


func _handbrake_verdict() -> String:
	var line: String = " from=%.0fkmh dist=%.1fm t=%.1fs turn=%.0fdeg locked=%s" % [_hb_kmh, _hb_dist, _hb_time,
		_hb_turn, _hb_locked]
	if _name == &"handbrake":
		var decel: float = (_hb_kmh / 3.6) / maxf(_hb_time, 0.01) / 9.8
		line += " decel=%.2fg" % decel
		if absf(vehicle.speed_forward) > 0.3:
			_fail("handbrake alone did not stop it")
		elif decel < HANDBRAKE_DECEL_MIN:
			_fail("handbrake too weak (%.2f g)" % decel)
		if _hb_turn > HANDBRAKE_STRAIGHT_TURN_MAX:
			_fail("spun %.0f deg on a straight handbrake stop" % _hb_turn)
	elif _hb_turn < HANDBRAKE_TURN_MIN:
		_fail("handbrake turn only %.0f deg" % _hb_turn)
	if not _hb_locked:
		_fail("rear wheels kept turning on the handbrake")
	return line


## "handling_60" -> 60.0; other scenarios -> 0.
func _handling_kmh() -> float:
	var n: String = String(_name)
	return float(n.trim_prefix("handling_")) if n.begins_with("handling_") else 0.0


## Slip angle at the rear axle (degrees): the centre of mass slips sideways in any tight turn
## just from the geometry, but the unsteered axle only does when its tyres slide.
func _rear_slip(v: VehicleBase) -> float:
	var b: Basis = v.global_basis
	var fwd: Vector3 = Vector3(-b.z.x, 0.0, -b.z.z).normalized()
	var right: Vector3 = Vector3(b.x.x, 0.0, b.x.z).normalized()
	var rear := Vector3.ZERO
	var n: int = 0
	for w: VehicleWheel in v.wheels:
		if not w.steer:
			rear += w.global_position
			n += 1
	rear /= maxi(n, 1)
	var v_rear: Vector3 = v.linear_velocity + v.angular_velocity.cross(rear - (v.global_transform * v.center_of_mass))
	if Vector2(v_rear.x, v_rear.z).length() <= 2.0:
		return 0.0
	return absf(rad_to_deg(atan2(v_rear.dot(right), v_rear.dot(fwd))))


## Handling run: yaw rate through the first turn and the swing across.
func _measure_handling(v: VehicleBase) -> void:
	var yaw: float = v.angular_velocity.dot(v.global_basis.y)
	match _bot.index:
		3:
			if _bot.elapsed < get_physics_process_delta_time() * 1.5:
				_handling_speed.x = v.speed_kmh()
			_yaw_in.append(-yaw)  # right turn: yaw is negative
			_handling_slip = maxf(_handling_slip, _rear_slip(v))
			var bike := v as Motorbike
			if bike:
				_handling_lean = maxf(_handling_lean, absf(rad_to_deg(bike.visual_lean)))
		4:
			if _yaw_flip.is_empty():
				_handling_speed.y = v.speed_kmh()
			_yaw_flip.append(yaw)
			_handling_slip = maxf(_handling_slip, _rear_slip(v))


## Seconds until `samples` first reach 63 % of their mean over the last second (the steady turn).
static func _rise_time(samples: PackedFloat32Array, dt: float) -> Vector2:
	var n: int = samples.size()
	var tail: int = mini(n, int(round(1.0 / dt)))
	if n == 0 or tail == 0:
		return Vector2(-1.0, 0.0)
	var steady: float = 0.0
	for i: int in range(n - tail, n):
		steady += samples[i]
	steady /= tail
	for i: int in n:
		if samples[i] >= steady * 0.63:
			return Vector2(i * dt, steady)
	return Vector2(-1.0, steady)


func _handling_verdict() -> String:
	var dt: float = get_physics_process_delta_time()
	var turn_in: Vector2 = _rise_time(_yaw_in, dt)
	var flip: Vector2 = _rise_time(_yaw_flip, dt)
	var v_ms: float = _handling_kmh() / 3.6
	var lat_g: float = v_ms * turn_in.y / 9.8
	var radius: float = v_ms / maxf(turn_in.y, 0.001)
	var kept: float = _handling_speed.y / maxf(_handling_speed.x, 0.1) * 100.0
	if turn_in.x > HANDLING_TURN_IN_MAX:
		_fail("slow to turn in (%.2f s)" % turn_in.x)
	if flip.x > HANDLING_FLIP_MAX:
		_fail("slow to change direction (%.2f s)" % flip.x)
	if lat_g < HANDLING_LAT_MIN:
		_fail("turns wide (%.2f g)" % lat_g)
	if _handling_slip > HANDLING_SLIP_MAX:
		_fail("rear slides %.1f deg at full lock" % _handling_slip)
	if kept < HANDLING_KEPT_MIN:
		_fail("scrubs speed in the turns (%.0f%% kept)" % kept)
	var line: String = " in=%.2fs yaw=%.0fdeg/s lat=%.2fg R=%.0fm flip=%.2fs slip=%.1f kept=%.0f%%" % [turn_in.x,
		rad_to_deg(turn_in.y), lat_g, radius, flip.x, _handling_slip, kept]
	if vehicle is Motorbike:
		line += " lean=%.0f" % _handling_lean
	return line


func _brake_kmh() -> float:
	return BRAKE_FROM_KMH_SLIPPERY if _pad_surface(_name) in [&"ice", &"water"] else BRAKE_FROM_KMH


## "brake_mud" -> &"mud"; other scenarios -> &"".
func _pad_surface(name: StringName) -> StringName:
	var n: String = String(name)
	for prefix: String in ["brake_", "turn_"]:
		if n.begins_with(prefix):
			return StringName(n.trim_prefix(prefix))
	return &""


## Grip-pad measurements: body slip angle, and for braking the distance, heading change and
## sideways drift from where the brakes went on.
func _measure_grip(v: VehicleBase, p: Vector3) -> void:
	var b: Basis = v.global_basis
	var fwd: Vector3 = Vector3(-b.z.x, 0.0, -b.z.z).normalized()
	var right: Vector3 = Vector3(b.x.x, 0.0, b.x.z).normalized()
	var vel: Vector3 = v.linear_velocity
	# Slip at the rear axle: the centre of mass slips sideways in any tight turn just from
	# the geometry, but the unsteered axle only does when its tyres slide.
	var rear := Vector3.ZERO
	var n: int = 0
	for w: VehicleWheel in v.wheels:
		if not w.steer:
			rear += w.global_position
			n += 1
	rear /= maxi(n, 1)
	var v_rear: Vector3 = vel + v.angular_velocity.cross(rear - (v.global_transform * v.center_of_mass))
	var beta: float = 0.0
	if Vector2(v_rear.x, v_rear.z).length() > 2.0:
		beta = absf(rad_to_deg(atan2(v_rear.dot(right), v_rear.dot(fwd))))
	# Lateral acceleration: how fast the velocity turns (v x its turn rate), smoothed.
	var lat_now: float = 0.0
	if _prev_vel.length_squared() > 1.0 and vel.length_squared() > 1.0:
		var flat_prev := Vector2(_prev_vel.x, _prev_vel.z)
		var flat := Vector2(vel.x, vel.z)
		lat_now = absf(flat_prev.angle_to(flat)) / get_physics_process_delta_time() * flat.length()
	_prev_vel = vel
	var braking: bool = String(_name).begins_with("brake_")
	var phase_step: int = 2 if braking else 3
	if not braking and _bot.index == 2:
		_stats["beta_turn"] = maxf(_stats["beta_turn"], beta)
		if _bot.elapsed > 2.5:  # steady part of the turn
			_lat_sum += lat_now
			_lat_n += 1
	if _bot.index != phase_step:
		return
	if not _phase_started:
		_phase_started = true
		_phase_pos = p
		_phase_fwd = fwd
		_phase_speed = vel.length()
	if braking:
		_stats["heading"] = maxf(_stats["heading"], rad_to_deg(_phase_fwd.angle_to(fwd)))
		var moved: Vector3 = p - _phase_pos
		_stats["drift"] = maxf(_stats["drift"], absf(moved.dot(_phase_fwd.cross(Vector3.UP))))
		_stats["stop_dist"] = maxf(_stats["stop_dist"], moved.dot(_phase_fwd))
	else:
		_stats["beta_brake"] = maxf(_stats["beta_brake"], beta)


## Pass/fail and the result line for a grip-pad run.
func _grip_verdict(surface: StringName) -> String:
	var s: Dictionary = _stats
	var surf: SurfaceType = SurfaceType.lookup(surface)
	if String(_name).begins_with("brake_"):
		var mu: float = vehicle.config.grip * surf.grip_at(_phase_speed * 0.5)
		# The vehicle's own gravity (config.gravity_scale): its tyres are loaded by that.
		var ideal: float = _phase_speed * _phase_speed / (2.0 * vehicle.gravity_strength * mu)
		var ratio: float = s["stop_dist"] / maxf(ideal, 0.01)
		# Soft ground and ice limit how fast a rear-driven vehicle gets going on a 240 m pad;
		# the stop is judged from whatever speed it reached.
		if _phase_speed * 3.6 < _brake_kmh() * 0.6:
			_fail("only reached %.0f km/h" % (_phase_speed * 3.6))
		if ratio > (BRAKE_DISTANCE_MAX_BIKE if vehicle is Motorbike else BRAKE_DISTANCE_MAX):
			_fail("stopping distance %.0f%% of the friction ideal" % (ratio * 100.0))
		if s["heading"] > BRAKE_HEADING_MAX:
			_fail("turned %.1f deg while braking straight" % s["heading"])
		if s["drift"] > BRAKE_DRIFT_MAX:
			_fail("drifted %.2f m sideways while braking" % s["drift"])
		return " from=%.0fkmh stop=%.1fm ideal=%.1fm (%.0f%%) decel=%.2fg heading=%.1f drift=%.2fm" % [
			_phase_speed * 3.6, s["stop_dist"], ideal, ratio * 100.0,
			_phase_speed * _phase_speed / (2.0 * 9.8 * maxf(s["stop_dist"], 0.01)), s["heading"], s["drift"]]
	var mu_t: float = vehicle.config.grip * surf.grip_at(_turn_kmh / 3.6)
	var lat_g: float = _lat_sum / maxi(_lat_n, 1) / 9.8
	if s["beta_turn"] > TURN_SLIP_MAX:
		_fail("slid %.1f deg sideways holding the turn" % s["beta_turn"])
	if s["beta_brake"] > TURN_BRAKE_SLIP_MAX:
		_fail("slid %.1f deg sideways braking in the turn" % s["beta_brake"])
	if lat_g < 0.55 * mu_t:
		_fail("only %.2f g of the %.2f g grip used in the turn (ploughs on)" % [lat_g, mu_t])
	return " at=%.0fkmh lat=%.2fg of mu=%.2f slip_turn=%.1f slip_brake=%.1f" % [
		_turn_kmh, lat_g, mu_t, s["beta_turn"], s["beta_brake"]]


func _physics_process(delta: float) -> void:
	if _bot == null or vehicle == null:
		return
	_t += delta
	var v: VehicleBase = vehicle
	var p: Vector3 = v.global_position
	if not (p.is_finite() and v.linear_velocity.is_finite() and v.angular_velocity.is_finite()):
		_fail("NaN in the vehicle state")
		_end()
		return
	var kmh: float = v.speed_kmh()
	_stats["max_kmh"] = maxf(_stats["max_kmh"], kmh)
	if kmh > v.config.max_speed_kmh * 1.1:
		_fail("speed over the %.0f km/h cap" % v.config.max_speed_kmh)
	if v.upside_down_time > 1.0 and _name != &"tip_over":
		_fail("flipped")
		_end()
		return
	var settled: bool = _t > 1.5
	if settled:
		_stats["max_roll"] = maxf(_stats["max_roll"], absf(v.roll_deg()))
		_stats["max_pitch"] = maxf(_stats["max_pitch"], absf(v.pitch_deg()))
		_stats["min_speed_fwd"] = minf(_stats["min_speed_fwd"], v.speed_forward)
		_stats["max_y"] = maxf(_stats["max_y"], p.y)
	if _stats["t100"] < 0.0 and kmh >= 100.0:
		_stats["t100"] = _t - 1.5
	var max_comp: float = 0.0
	var max_slip: float = 0.0
	for w: VehicleWheel in v.wheels:
		max_comp = maxf(max_comp, w.compression)
		if w.in_contact:
			max_slip = maxf(max_slip, w.slip_angle_deg if absf(v.speed_forward) > 2.0 else 0.0)
	_stats["max_comp"] = maxf(_stats["max_comp"], max_comp)
	var bike := v as Motorbike
	if bike and settled:
		_stats["max_lean"] = maxf(_stats["max_lean"], absf(rad_to_deg(bike.lean)))
		_stats["max_visual_lean"] = maxf(_stats["max_visual_lean"], absf(rad_to_deg(bike.visual_lean)))
		_stats["max_wheelie"] = maxf(_stats["max_wheelie"], rad_to_deg(bike.ground_pitch))
		_stats["max_stoppie"] = maxf(_stats["max_stoppie"], -rad_to_deg(bike.ground_pitch))
	if bike and _name == &"tip_over" and _stats["t_upright"] < 0.0 and absf(rad_to_deg(bike.lean)) < 10.0 \
			and bike.contacts == 2:
		_stats["t_upright"] = _t
	_stats["max_slip"] = maxf(_stats["max_slip"], max_slip)
	if _pad_surface(_name) != &"" and settled:
		_measure_grip(v, p)
	if _name == &"suspension":
		_measure_suspension(v)
	if _handling_kmh() > 0.0:
		_measure_handling(v)
	if String(_name).begins_with("handbrake"):
		_measure_handbrake(v, p)
	if _name == &"audio":
		_measure_audio(v)
	# Parked phases (settle after the first half second, and "rest" steps): measure jitter.
	var step: Dictionary = _bot.steps[mini(_bot.index, _bot.steps.size() - 1)]
	var resting: bool = (_bot.index == 0 and _t > 0.7 and _name != &"tip_over") or bool(step.get("rest", false)) and _bot.elapsed > 1.0
	if resting:
		_stats["rest_lin"] += v.linear_velocity.length()
		_stats["rest_ang"] += v.angular_velocity.length()
		_stats["rest_n"] += 1
		if _name == &"slope" and bool(step.get("rest", false)):
			_stats["hold_drift"] = maxf(_stats["hold_drift"], p.distance_to(_hold_anchor(p)))
	if _csv:
		_csv.store_line("%.3f,%.2f,%.3f,%d,%.0f,%.2f,%.2f,%.2f,%.2f,%.2f,%d,%.3f,%.2f,%.2f,%.3f,%.2f,%.1f,%.1f,%.1f" % [
			_t, kmh, v.speed_forward, v.gearbox.gear, v.rpm, _bot.throttle, _bot.brake, _bot.steer,
			v.roll_deg(), v.pitch_deg(), v.contacts, max_comp, max_slip, p.x, p.y, p.z,
			rad_to_deg(bike.lean) if bike else 0.0, rad_to_deg(bike.visual_lean) if bike else 0.0,
			rad_to_deg(bike.ground_pitch) if bike else 0.0])
	if _bot.finished():
		_end()


var _anchor_set: bool = false
var _anchor: Vector3


func _hold_anchor(p: Vector3) -> Vector3:
	if not _anchor_set:
		_anchor = p
		_anchor_set = true
	return _anchor


## Body pitch against the parked pitch through launch, braking and parking; roll in the circle.
func _measure_suspension(v: VehicleBase) -> void:
	var s: Dictionary = _stats
	var pitch: float = v.pitch_deg()
	var front: float = 0.0
	var rear: float = 0.0
	for w: VehicleWheel in v.wheels:
		if w.steer:
			front = maxf(front, w.compression)
		else:
			rear = maxf(rear, w.compression)
	match _bot.index:
		0:
			if _bot.elapsed > 1.0:
				s["rest_pitch"] += pitch
				s["rest_pitch_n"] += 1
				s["rest_front"] = front
				s["rest_rear"] = rear
		1:
			s["squat"] = maxf(s["squat"], pitch - _rest_pitch())
			s["shock"] = maxf(s["shock"], (rear - float(s["rest_rear"])) * v.config.rest_length)
		3:
			s["dive"] = maxf(s["dive"], _rest_pitch() - pitch)
			s["fork"] = maxf(s["fork"], (front - float(s["rest_front"])) * v.config.rest_length)
		4:
			if _bot.elapsed > 1.2:
				s["settle"] = maxf(s["settle"], absf(pitch - _rest_pitch()))
		6:
			if _bot.elapsed > 2.0:
				s["roll_sum"] += absf(v.roll_deg())
				s["roll_lat"] += absf(v.speed_forward * v.angular_velocity.y) / 9.8
				s["roll_n"] += 1


func _rest_pitch() -> float:
	return float(_stats["rest_pitch"]) / maxi(int(_stats["rest_pitch_n"]), 1)


func _suspension_verdict() -> String:
	var s: Dictionary = _stats
	var kind: String = "bike" if vehicle is Motorbike else "car"
	var squat: Vector2 = SQUAT_RANGE[kind]
	var dive: Vector2 = DIVE_RANGE[kind]
	var roll: float = float(s["roll_sum"]) / maxi(int(s["roll_n"]), 1)
	var lat_g: float = float(s["roll_lat"]) / maxi(int(s["roll_n"]), 1)
	var per_g: float = roll / maxf(lat_g, 0.01)
	if s["squat"] < squat.x or s["squat"] > squat.y:
		_fail("squat %.1f deg pulling away (want %.1f-%.1f)" % [s["squat"], squat.x, squat.y])
	if s["dive"] < dive.x or s["dive"] > dive.y:
		_fail("dive %.1f deg braking (want %.1f-%.1f)" % [s["dive"], dive.x, dive.y])
	if s["settle"] > SETTLE_MAX:
		_fail("still pitching %.1f deg after stopping" % s["settle"])
	if kind == "car" and (per_g < ROLL_PER_G.x or per_g > ROLL_PER_G.y):
		_fail("body roll %.1f deg/g in the circle (want %.0f-%.0f)" % [per_g, ROLL_PER_G.x, ROLL_PER_G.y])
	return " squat=%.1f dive=%.1f settle=%.2f roll=%.1fdeg at %.2fg (%.1f/g) front=%.0fmm rear=%.0fmm" % [s["squat"],
		s["dive"], s["settle"], roll, lat_g, per_g, float(s["fork"]) * 1000.0, float(s["shock"]) * 1000.0]


func _end() -> void:
	var s: Dictionary = _stats
	var n: int = maxi(s["rest_n"], 1)
	var rest_lin: float = s["rest_lin"] / n
	var rest_ang: float = s["rest_ang"] / n
	if rest_lin > REST_LINEAR_MAX or rest_ang > REST_ANGULAR_MAX:
		_fail("jitter at rest (%.3f m/s, %.3f rad/s)" % [rest_lin, rest_ang])
	match _name:
		&"straight":
			if s["max_kmh"] < minf(120.0, vehicle.config.max_speed_kmh * 0.8):
				_fail("top speed only %.0f km/h" % s["max_kmh"])
			if absf(vehicle.speed_forward) > 0.3:
				_fail("did not stop")
		&"high_speed":
			if s["max_kmh"] < 138.0:
				_fail("never reached 140 km/h (%.0f)" % s["max_kmh"])
		&"slope":
			if s["max_y"] < 1.0:
				_fail("could not climb the 15 degree slope")
			if s["hold_drift"] > 0.25:
				_fail("rolled %.2f m while parked on the slope" % s["hold_drift"])
		&"reverse":
			if s["min_speed_fwd"] > -minf(1.5, vehicle.config.max_reverse_kmh / 3.6 * 0.6):
				_fail("did not reverse")
			if -s["min_speed_fwd"] * 3.6 > vehicle.config.max_reverse_kmh * 1.15:
				_fail("reversed too fast (%.1f km/h)" % (-s["min_speed_fwd"] * 3.6))
		&"jump":
			if s["max_y"] < 1.2:
				_fail("never left the ground on the ramp")
	var bike := vehicle as Motorbike
	if bike:
		var c: VehicleConfig = bike.config
		if s["max_wheelie"] > c.wheelie_max_deg + 4.0:
			_fail("wheelie past the limit (%.0f deg)" % s["max_wheelie"])
		if s["max_stoppie"] > c.stoppie_max_deg + 4.0 and _name != &"tip_over":
			_fail("stoppie past the limit (%.0f deg)" % s["max_stoppie"])
		if s["max_lean"] > c.lean_max_deg * c.physical_lean_share + 10.0 and _name != &"tip_over":
			_fail("body rolled %.0f deg" % s["max_lean"])
		if _name in [&"slalom", &"figure_eight"] and s["max_visual_lean"] < 12.0:
			_fail("hardly leans in turns (%.0f deg)" % s["max_visual_lean"])
		if _name == &"tip_over" and (s["t_upright"] < 0.0 or s["t_upright"] > 4.0):
			_fail("did not stand back up within 4 s")
	var surface: StringName = _pad_surface(_name)
	var grip_line: String = _grip_verdict(surface) if surface != &"" else ""
	if _name == &"suspension":
		grip_line += _suspension_verdict()
	if _handling_kmh() > 0.0:
		grip_line += _handling_verdict()
	if String(_name).begins_with("handbrake"):
		grip_line += _handbrake_verdict()
	if _name == &"audio":
		grip_line += _audio_verdict()
	var line: String = "DRIVETEST %s %s max=%.0fkmh 0-100=%.1fs roll=%.0f pitch=%.0f slip=%.0f comp=%.2f rest=%.3f/%.3f" % [
		_name, "PASS" if _failures.is_empty() else "FAIL", s["max_kmh"], s["t100"], s["max_roll"],
		s["max_pitch"], s["max_slip"], s["max_comp"], rest_lin, rest_ang]
	if _name == &"slope":
		line += " hold_drift=%.3fm" % s["hold_drift"]
	if bike:
		line += " lean=%.0f/%.0f wheelie=%.0f stoppie=%.0f" % [s["max_lean"], s["max_visual_lean"], s["max_wheelie"], s["max_stoppie"]]
		if _name == &"tip_over":
			line += " upright_at=%.1fs" % s["t_upright"]
	line += grip_line
	if not _failures.is_empty():
		line += " :: " + "; ".join(_failures)
		_all_passed = false
	print(line)
	if _csv:
		_csv.close()
		_csv = null
	_anchor_set = false
	_bot = null
	_next.call_deferred()


func _fail(message: String) -> void:
	if not message in _failures:
		_failures.append(message)
