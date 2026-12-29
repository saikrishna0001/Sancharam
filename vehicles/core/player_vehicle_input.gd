class_name PlayerVehicleInput
extends VehicleInput
## Keyboard and gamepad driving. Keys are digital, so steering eases in and back
## (`steer_rate`); the gamepad stick and triggers are analogue and pass straight through.

## Keyboard steering: how fast the steer value winds on (per second), and how fast it
## comes back to the centre or swings across to the other side.
const KEY_STEER_RATE: float = 6.5  ## full lock in 0.15 s
const KEY_RETURN_RATE: float = 11.0  ## back to centre in 0.09 s, across in 0.18 s

var _key_steer: float = 0.0


## Keyboard steer value after `delta` from `current` towards `target` (-1, 0 or 1).
static func ease_key(current: float, target: float, delta: float) -> float:
	var returning: bool = current != 0.0 and (absf(target) < absf(current) or signf(target) != signf(current))
	return move_toward(current, target, (KEY_RETURN_RATE if returning else KEY_STEER_RATE) * delta)


func update(delta: float, _vehicle: Node3D) -> void:
	throttle = Input.get_action_strength("vehicle_throttle")
	brake = Input.get_action_strength("vehicle_brake")
	handbrake = Input.is_action_pressed("vehicle_handbrake")
	horn = Input.is_action_pressed("vehicle_horn")
	lights_pressed = Input.is_action_just_pressed("vehicle_lights")
	indicator_left_pressed = Input.is_action_just_pressed("vehicle_indicator_left")
	indicator_right_pressed = Input.is_action_just_pressed("vehicle_indicator_right")
	hazard_pressed = Input.is_action_just_pressed("vehicle_hazard")
	var target: float = Input.get_axis("vehicle_steer_left", "vehicle_steer_right")
	if absf(target) > 0.0 and absf(target) < 0.999:
		_key_steer = target  # analogue stick
	else:
		_key_steer = ease_key(_key_steer, target, delta)
	steer = _key_steer
