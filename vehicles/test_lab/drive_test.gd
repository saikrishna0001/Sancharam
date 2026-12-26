class_name DriveTest
extends Node
## Automated drive harness (WP2.1). Runs scripted scenarios on any VehicleBase in the lab,
## writes telemetry CSV per scenario to user://telemetry/, and fails a scenario on:
## NaN, speed over 110% of the config's max, a flip (upside down over 1 s), jitter at rest,
## or the scenario's own goal (e.g. reaching 140 km/h, holding on a slope, reversing).
## Motorbikes also get lean, wheelie and stoppie checks and a tip-over recovery run.
## Prints "DRIVETEST <scenario> PASS|FAIL ..." per run and "DRIVETEST PASS|FAIL" at the end.
##   godot --headless --path . vehicles/test_lab/vehicle_lab.tscn -- --drive-test[=name,name]

signal finished(passed: bool)

const SCENARIOS: Array[StringName] = [&"straight", &"high_speed", &"slalom", &"bumps", &"kerbs",
	&"jump", &"slope", &"surfaces", &"figure_eight", &"reverse", &"tip_over"]
const BIKE_ONLY: Array[StringName] = [&"tip_over"]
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


func start() -> void:
	_queue = only.duplicate() if not only.is_empty() else SCENARIOS.duplicate()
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
		"max_lean": 0.0, "max_visual_lean": 0.0, "max_wheelie": 0.0, "max_stoppie": 0.0, "t_upright": -1.0}
	var spawn: Vector3 = VehicleLabBuilder.SPAWNS[_name]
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
	return [settle]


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
				_fail("reversed too fast (%.0f km/h)" % (-s["min_speed_fwd"] * 3.6))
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
	var line: String = "DRIVETEST %s %s max=%.0fkmh 0-100=%.1fs roll=%.0f pitch=%.0f slip=%.0f comp=%.2f rest=%.3f/%.3f" % [
		_name, "PASS" if _failures.is_empty() else "FAIL", s["max_kmh"], s["t100"], s["max_roll"],
		s["max_pitch"], s["max_slip"], s["max_comp"], rest_lin, rest_ang]
	if _name == &"slope":
		line += " hold_drift=%.3fm" % s["hold_drift"]
	if bike:
		line += " lean=%.0f/%.0f wheelie=%.0f stoppie=%.0f" % [s["max_lean"], s["max_visual_lean"], s["max_wheelie"], s["max_stoppie"]]
		if _name == &"tip_over":
			line += " upright_at=%.1fs" % s["t_upright"]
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
