class_name VehicleInput
extends RefCounted
## What a driver asks of a vehicle this tick. VehicleBase calls update() once per physics
## tick and reads the fields. Subclasses: PlayerVehicleInput (keys and gamepad),
## BotVehicleInput (scripted runs for the drive harness); AI drivers later.

var throttle: float = 0.0  ## 0..1
var brake: float = 0.0  ## 0..1 (held when stopped: reverse)
var steer: float = 0.0  ## -1 left .. 1 right
var handbrake: bool = false
var lean: float = 0.0  ## -1..1, rider lean (motorbike, WP2.3)


func update(_delta: float, _vehicle: Node3D) -> void:
	pass


func clear() -> void:
	throttle = 0.0
	brake = 0.0
	steer = 0.0
	handbrake = false
	lean = 0.0
