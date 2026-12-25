extends "res://tests/test_case.gd"
## Unit tests for player/player_movement.gd.

const PM = preload("res://player/player_movement.gd")


func test_camera_relative_forward_at_zero_yaw_is_minus_z() -> void:
	check_vec_near(PM.camera_relative(Vector2(0, -1), 0.0), Vector3(0, 0, -1))


func test_camera_relative_follows_camera_yaw() -> void:
	# Camera turned 90 degrees left (yaw +PI/2): forward input moves towards -X.
	check_vec_near(PM.camera_relative(Vector2(0, -1), PI * 0.5), Vector3(-1, 0, 0))


func test_camera_relative_caps_diagonal_at_one() -> void:
	check_near(PM.camera_relative(Vector2(1, -1), 0.3).length(), 1.0)


func test_camera_relative_keeps_analog_magnitude() -> void:
	check_near(PM.camera_relative(Vector2(0, -0.5), 1.0).length(), 0.5)


func test_approach_moves_by_max_delta() -> void:
	check_vec_near(PM.approach(Vector2.ZERO, Vector2(10, 0), 2.0), Vector2(2, 0))


func test_approach_does_not_overshoot() -> void:
	check_vec_near(PM.approach(Vector2(9.5, 0), Vector2(10, 0), 2.0), Vector2(10, 0))


func test_approach_zero_distance_is_stable() -> void:
	check_vec_near(PM.approach(Vector2(1, 1), Vector2(1, 1), 0.5), Vector2(1, 1))


func test_jump_velocity_reaches_height() -> void:
	var g: float = 9.8
	var v: float = PM.jump_velocity(1.1, g)
	check_near(v * v / (2.0 * g), 1.1, 0.0001, "apex height")


func test_jump_velocity_negative_height_is_zero() -> void:
	check_near(PM.jump_velocity(-1.0, 9.8), 0.0)


func test_smoothing_is_frame_rate_independent() -> void:
	# Two 1/120 s steps must equal one 1/60 s step.
	var one: float = PM.smoothing(10.0, 1.0 / 60.0)
	var half: float = PM.smoothing(10.0, 1.0 / 120.0)
	var two_steps: float = 1.0 - (1.0 - half) * (1.0 - half)
	check_near(two_steps, one, 0.000001)


func test_facing_yaw_for_minus_z_is_zero() -> void:
	check_near(PM.facing_yaw(Vector2(0, -1)), 0.0)


func test_facing_yaw_for_plus_x() -> void:
	# Moving +X: a -Z-facing model must turn -90 degrees.
	check_near(PM.facing_yaw(Vector2(1, 0)), -PI * 0.5)


func test_target_speed_walk_run_and_analog() -> void:
	check_near(PM.target_speed(1.0, 2.2, 5.5, false), 2.2)
	check_near(PM.target_speed(1.0, 2.2, 5.5, true), 5.5)
	check_near(PM.target_speed(0.5, 2.2, 5.5, false), 1.1)
	check_near(PM.target_speed(3.0, 2.2, 5.5, true), 5.5, 0.0001, "clamped")


func test_stride_length_interpolates_and_clamps() -> void:
	check_near(PM.stride_length(2.2, 2.2, 5.5, 1.3, 1.9), 1.3)
	check_near(PM.stride_length(5.5, 2.2, 5.5, 1.3, 1.9), 1.9)
	check_near(PM.stride_length(0.5, 2.2, 5.5, 1.3, 1.9), 1.3, 0.0001, "below walk")
	check_near(PM.stride_length(9.0, 2.2, 5.5, 1.3, 1.9), 1.9, 0.0001, "above run")
