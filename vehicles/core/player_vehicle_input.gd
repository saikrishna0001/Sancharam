class_name PlayerVehicleInput
extends VehicleInput
## Keyboard and gamepad driving. Keys are digital, so steering eases in and back
## (`steer_rate`); the gamepad stick and triggers are analogue and pass straight through.

var steer_rate: float = 4.0  ## per second, keyboard only
var _key_steer: float = 0.0


func update(delta: float, _vehicle: Node3D) -> void:
	throttle = Input.get_action_strength("vehicle_throttle")
	brake = Input.get_action_strength("vehicle_brake")
	handbrake = Input.is_action_pressed("vehicle_handbrake")
	var target: float = Input.get_axis("vehicle_steer_left", "vehicle_steer_right")
	if absf(target) > 0.0 and absf(target) < 0.999:
		_key_steer = target  # analogue stick
	else:
		_key_steer = move_toward(_key_steer, target, steer_rate * delta)
	steer = _key_steer
