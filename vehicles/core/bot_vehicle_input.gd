class_name BotVehicleInput
extends VehicleInput
## Scripted driving for the drive harness: a list of steps, each held for a time.
## A step is a Dictionary: {"time": s, "throttle": 0..1, "brake": 0..1, "steer": -1..1,
## "handbrake": bool, "slalom": amplitude (steer = amplitude * sin), "period": s,
## "cruise_kmh": target speed (throttle and brake hold it), "until_stopped": the step also
## ends once the vehicle is below 1 km/h (so a held brake never turns into reverse),
## "until_kmh": the step also ends once the vehicle reaches this speed, "aim": Vector3 world
## point to steer towards (overrides "steer"), "keyboard_steer": ease the steer value in and
## out the way the keyboard does (PlayerVehicleInput.ease_key)}.

var steps: Array[Dictionary] = []
var elapsed: float = 0.0  ## time in the current step
var total: float = 0.0
var index: int = 0


func _init(script_steps: Array[Dictionary] = []) -> void:
	steps = script_steps


func finished() -> bool:
	return index >= steps.size()


func update(delta: float, vehicle: Node3D) -> void:
	if finished():
		clear()
		brake = 1.0
		return
	var s: Dictionary = steps[index]
	throttle = float(s.get("throttle", 0.0))
	brake = float(s.get("brake", 0.0))
	var was_steer: float = steer
	steer = float(s.get("steer", 0.0))
	if bool(s.get("keyboard_steer", false)):
		steer = PlayerVehicleInput.ease_key(was_steer, steer, delta)  # as a player's keys would
	handbrake = bool(s.get("handbrake", false))
	horn = bool(s.get("horn", false))
	if s.has("aim"):
		# Steer towards a world point (keeps a line over bumps).
		var body := vehicle as Node3D
		var to: Vector3 = (s["aim"] as Vector3) - body.global_position
		var fwd: Vector3 = -body.global_basis.z
		var angle: float = atan2(fwd.cross(to).y, fwd.dot(to))  # + = target to the left
		steer = clampf(-angle * 2.5, -1.0, 1.0)
	if s.has("slalom"):
		steer = float(s["slalom"]) * sin(TAU * total / float(s.get("period", 3.0)))
	if s.has("cruise_kmh") and vehicle.has_method(&"speed_kmh"):
		var err: float = float(s["cruise_kmh"]) - float(vehicle.call(&"speed_kmh"))
		throttle = clampf(err * 0.15, 0.0, 1.0)
		brake = clampf(-err * 0.1, 0.0, 1.0)
	elapsed += delta
	total += delta
	var stopped: bool = bool(s.get("until_stopped", false)) and elapsed > 0.3 \
			and vehicle.has_method(&"speed_kmh") and float(vehicle.call(&"speed_kmh")) < 1.0
	var reached: bool = s.has("until_kmh") and vehicle.has_method(&"speed_kmh") \
			and float(vehicle.call(&"speed_kmh")) >= float(s["until_kmh"])
	if stopped or reached or elapsed >= float(s.get("time", 1.0)):
		elapsed = 0.0
		index += 1
