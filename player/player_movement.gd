class_name PlayerMovement
extends RefCounted
## Pure movement maths for the player. No node access, so it is unit-tested
## (tests/test_player_movement.gd).


## Turns stick or WASD input (x = right, y = back, as from Input.get_vector) into a world-space
## direction on the XZ plane, relative to the camera's yaw (radians). Keeps analog magnitude,
## capped at 1.
static func camera_relative(input: Vector2, camera_yaw: float) -> Vector3:
	var v := Vector3(input.x, 0.0, input.y)
	if v.length_squared() > 1.0:
		v = v.normalized()
	return v.rotated(Vector3.UP, camera_yaw)


## Moves `current` towards `target` by at most `max_delta` (length), without overshoot.
static func approach(current: Vector2, target: Vector2, max_delta: float) -> Vector2:
	var diff: Vector2 = target - current
	var dist: float = diff.length()
	if dist <= max_delta or dist < 0.000001:
		return target
	return current + diff / dist * max_delta


## Initial upward speed that reaches `height` metres under `gravity` (m/s², positive).
static func jump_velocity(height: float, gravity: float) -> float:
	return sqrt(2.0 * gravity * maxf(height, 0.0))


## Frame-rate independent smoothing factor for lerp: 1 - e^(-rate * delta).
static func smoothing(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)


## Yaw (radians) that points a model whose front is -Z along `planar_velocity` (x, z).
static func facing_yaw(planar_velocity: Vector2) -> float:
	return atan2(-planar_velocity.x, -planar_velocity.y)


## Target ground speed for an input magnitude in 0..1. Analog sticks scale the speed;
## `running` switches the top speed from walk to run.
static func target_speed(input_strength: float, walk_speed: float, run_speed: float, running: bool) -> float:
	var top: float = run_speed if running else walk_speed
	return top * clampf(input_strength, 0.0, 1.0)


## Distance between footsteps at a given speed: longer strides when running.
static func stride_length(speed: float, walk_speed: float, run_speed: float,
		walk_stride: float, run_stride: float) -> float:
	var t: float = inverse_lerp(walk_speed, run_speed, speed)
	return lerpf(walk_stride, run_stride, clampf(t, 0.0, 1.0))
