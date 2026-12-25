class_name PlaceholderAnimator
extends CharacterAnimator
## Procedural animation for the primitive placeholder character
## (player/placeholder_character.tscn): legs and arms swing around hip and shoulder pivots,
## the upper body bobs, and landings squash briefly. Replaced by a rigged model in WP1.7.

const UPPER_PARTS: Array[StringName] = [&"Torso", &"Head", &"Hair", &"Scarf", &"Backpack", &"ArmLeft", &"ArmRight"]

@export var rig: Node3D
@export var hip_height: float = 0.84
@export var shoulder_height: float = 1.41
@export var walk_stride: float = 1.3  ## metres per step at walk speed (match Player)
@export var run_stride: float = 1.9
@export var walk_speed: float = 2.2
@export var run_speed: float = 5.5
@export var max_leg_swing: float = 0.75  ## radians at run speed
@export var max_arm_swing: float = 0.6
@export var bob_height: float = 0.05
@export var land_squash: float = 0.12

var _rest: Dictionary = {}  # StringName -> Transform3D
var _parts: Dictionary = {}  # StringName -> Node3D
var _phase: float = 0.0
var _swing: float = 0.0
var _squash: float = 0.0
var _idle_time: float = 0.0
var _last_cos: float = 1.0
var _air_pose: float = 0.0


func _ready() -> void:
	if rig == null:
		push_warning("PlaceholderAnimator: no rig assigned")
		return
	for child: Node in rig.get_children():
		var n := child as Node3D
		if n:
			_parts[n.name] = n
			_rest[n.name] = n.transform


func update_motion(speed: float, speed_ratio: float, _state: int, on_floor: bool, delta: float) -> void:
	if _parts.is_empty():
		return
	var moving: bool = on_floor and speed > 0.15
	# Swing amplitude eases in and out so starts and stops are smooth.
	var target_swing: float = clampf(speed_ratio, 0.0, 1.0) if moving else 0.0
	_swing = lerpf(_swing, target_swing, PlayerMovement.smoothing(10.0, delta))
	_air_pose = lerpf(_air_pose, 0.0 if on_floor else 1.0, PlayerMovement.smoothing(12.0, delta))
	if moving:
		var stride: float = PlayerMovement.stride_length(speed, walk_speed, run_speed, walk_stride, run_stride)
		# One full cycle = two steps.
		_phase = fmod(_phase + speed / stride * PI * delta, TAU)
	else:
		_phase = lerp_angle(_phase, 0.0, PlayerMovement.smoothing(6.0, delta))
	var s: float = sin(_phase)
	var c: float = cos(_phase)
	# A foot plants when the legs are furthest apart (cos crosses zero); the forward leg plants.
	if moving and signf(c) != signf(_last_cos) and _swing > 0.15:
		foot_planted.emit(LEFT if s > 0.0 else RIGHT)
	_last_cos = c
	_idle_time += delta
	_squash = lerpf(_squash, 0.0, PlayerMovement.smoothing(9.0, delta))

	var leg_amp: float = lerpf(0.35, max_leg_swing, _swing) * _swing
	var arm_amp: float = lerpf(0.3, max_arm_swing, _swing) * _swing
	var leg_l: float = s * leg_amp + _air_pose * 0.45
	var leg_r: float = -s * leg_amp - _air_pose * 0.25
	var arm: float = s * arm_amp
	var bob: float = -absf(s) * bob_height * _swing  # lowest when the legs are spread
	var breathe: float = sin(_idle_time * 1.8) * 0.006 * (1.0 - _swing)
	var lean: float = -0.12 * _swing  # lean into motion (forward is -Z: negative X rotation)
	var upper_offset := Vector3(0.0, bob + breathe - _squash, 0.0)

	_pivot(&"LegLeft", hip_height, leg_l, Vector3.ZERO)
	_pivot(&"ShoeLeft", hip_height, leg_l, Vector3.ZERO)
	_pivot(&"LegRight", hip_height, leg_r, Vector3.ZERO)
	_pivot(&"ShoeRight", hip_height, leg_r, Vector3.ZERO)
	for part: StringName in UPPER_PARTS:
		var angle: float = lean
		if part == &"ArmLeft":
			angle += -arm - _air_pose * 0.5
		elif part == &"ArmRight":
			angle += arm - _air_pose * 0.5
		var pivot_y: float = shoulder_height if part == &"ArmLeft" or part == &"ArmRight" else hip_height
		_pivot(part, pivot_y, angle, upper_offset)


func on_landed(impact: float) -> void:
	_squash = land_squash * clampf(impact, 0.0, 1.0)


## Rotates a part about the X axis through a pivot at height `pivot_y`, then offsets it.
func _pivot(part: StringName, pivot_y: float, angle: float, offset: Vector3) -> void:
	var node: Node3D = _parts.get(part)
	if node == null:
		return
	var rest: Transform3D = _rest[part]
	var pivot := Vector3(rest.origin.x, pivot_y, 0.0)
	var rot := Basis(Vector3.RIGHT, angle)
	var origin: Vector3 = pivot + rot * (rest.origin - pivot) + offset
	node.transform = Transform3D(rot * rest.basis, origin)
